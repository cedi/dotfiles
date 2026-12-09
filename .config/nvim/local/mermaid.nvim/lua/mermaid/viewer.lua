-- Fullscreen float for one diagram, with zoom and pan.
--
-- Zooming re-renders the diagram at the new size (it's ~0.1s with mmdr), so it
-- stays sharp. Panning only changes which placeholder cells are drawn, so it is
-- instant. The view follows edits to the source buffer.
local blocks = require("mermaid.blocks")
local kitty = require("mermaid.kitty")
local render = require("mermaid.render")

local M = {}

local ns = vim.api.nvim_create_namespace("mermaid.viewer")

---@class mermaid.View
---@field src integer source buffer
---@field index integer which diagram in it
---@field buf integer
---@field win integer
---@field zoom number 1 = fit the window
---@field cx number view center, as a fraction of the diagram width
---@field cy number
---@field id? integer kitty image on screen
---@field key? string
---@field cols? integer placement size in cells
---@field rows? integer
---@field gen integer

local view ---@type mermaid.View?

local function config()
  return require("mermaid").config
end

local function size()
  return vim.api.nvim_win_get_width(view.win), vim.api.nvim_win_get_height(view.win)
end

--- Write the visible part of the placement into the float.
local function paint()
  local v = view
  if not v or not v.id or not vim.api.nvim_win_is_valid(v.win) then
    return
  end
  local W, H = size()
  local w, h = math.min(v.cols, W), math.min(v.rows, H)
  local c0 = math.floor(v.cx * v.cols - w / 2 + 0.5)
  local r0 = math.floor(v.cy * v.rows - h / 2 + 0.5)
  c0 = math.max(0, math.min(c0, v.cols - w))
  r0 = math.max(0, math.min(r0, v.rows - h))
  -- clamp the center too, so panning back from an edge responds at once
  v.cx, v.cy = (c0 + w / 2) / v.cols, (r0 + h / 2) / v.rows

  local top, left = math.floor((H - h) / 2), math.floor((W - w) / 2)
  local pad = string.rep(" ", left)
  local lines = {}
  for _ = 1, top do
    lines[#lines + 1] = ""
  end
  for _, line in ipairs(kitty.grid(r0, c0, h, w)) do
    lines[#lines + 1] = pad .. line
  end
  vim.bo[v.buf].modifiable = true
  vim.api.nvim_buf_set_lines(v.buf, 0, -1, false, lines)
  vim.bo[v.buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(v.buf, ns, 0, -1)
  local hl = kitty.hl(v.id)
  for row = top, #lines - 1 do
    vim.api.nvim_buf_set_extmark(v.buf, ns, row, #pad, { end_col = #lines[row + 1], hl_group = hl })
  end

  local zoom = ("%d%%"):format(math.floor(v.zoom * 100 + 0.5))
  local where = (v.cols > W or v.rows > H) and ("  %d,%d"):format(c0, r0) or ""
  vim.api.nvim_win_set_config(v.win, { footer = (" %s%s  +/- zoom  hjkl pan  0 fit  q close "):format(zoom, where) })
end

--- Render at the current zoom and swap the image in.
local function draw()
  local v = view
  if not v or not vim.api.nvim_win_is_valid(v.win) then
    return
  end
  local found = blocks.find(v.src)
  local block = found[v.index] or found[#found]
  if not block then
    return M.close()
  end
  v.gen = v.gen + 1
  local gen = v.gen
  local mermaid = require("mermaid")
  local W, H = size()
  local cols, rows
  render.render(block.text, config(), function(nw, nh)
    local fc, fr = mermaid.fit(nw, nh, W, H, true)
    -- keep the zoomed placement inside what the row/column marks can address
    local limit = math.min(kitty.MAX_CELLS / (fc * v.zoom), kitty.MAX_CELLS / (fr * v.zoom), 1)
    if limit < 1 then
      v.zoom = v.zoom * limit
    end
    cols, rows = mermaid.fit(nw, nh, fc * v.zoom, fr * v.zoom, true)
    return mermaid.pixels(nw, nh, cols)
  end, function(err, res)
    if not view or view.gen ~= gen or not vim.api.nvim_win_is_valid(v.win) then
      return
    end
    if err then
      vim.api.nvim_win_set_config(v.win, { footer = " " .. err.message .. " " })
      return
    end
    local key = ("%s:%dx%d"):format(res.path, cols, rows)
    if key ~= v.key then
      local f = io.open(res.path, "rb")
      if not f then
        return
      end
      local png = f:read("*a")
      f:close()
      local old = v.id
      v.id, v.key, v.cols, v.rows = kitty.new_id(), key, cols, rows
      kitty.show(v.id, png, cols, rows)
      paint()
      if old then
        kitty.delete(old)
      end
    else
      paint()
    end
  end)
end

function M.close()
  local v = view
  view = nil
  if not v then
    return
  end
  if v.id then
    kitty.delete(v.id)
  end
  if vim.api.nvim_win_is_valid(v.win) then
    vim.api.nvim_win_close(v.win, true)
  end
  if vim.api.nvim_buf_is_valid(v.buf) then
    vim.api.nvim_buf_delete(v.buf, { force = true })
  end
end

---@param factor number
local function zoom(factor)
  view.zoom = math.max(0.1, view.zoom * factor)
  draw()
end

---@param dx number in windows
---@param dy number
local function pan(dx, dy)
  local v = view
  if not v or not v.cols then
    return
  end
  local W, H = size()
  v.cx = v.cx + dx * W / v.cols
  v.cy = v.cy + dy * H / v.rows
  paint()
end

--- Called after the inline renderer re-scanned `buf`.
---@param buf integer
function M.source_changed(buf)
  if view and view.src == buf then
    draw()
  end
end

--- Open the diagram under the cursor (or the first one) in the viewer.
function M.open()
  if not kitty.supported() then
    return vim.notify("Mermaid: this terminal can't show kitty graphics placeholders", vim.log.levels.WARN)
  end
  local src = vim.api.nvim_get_current_buf()
  local found = blocks.find(src)
  local index = blocks.at(found, vim.api.nvim_win_get_cursor(0)[1] - 1)
  if not index then
    return vim.notify("Mermaid: no diagram in this buffer", vim.log.levels.WARN)
  end
  M.close()

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "mermaidview"
  local height = vim.o.lines - vim.o.cmdheight - (vim.o.laststatus > 0 and 1 or 0) - 2
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = 0,
    col = 0,
    width = vim.o.columns - 2,
    height = math.max(1, height),
    style = "minimal",
    border = "rounded",
    title = " mermaid ",
    title_pos = "center",
    footer = " rendering… ",
    footer_pos = "center",
    zindex = 60,
  })
  vim.wo[win].wrap = false
  vim.wo[win].cursorline = false
  view = { src = src, index = index, buf = buf, win = win, zoom = 1, cx = 0.5, cy = 0.5, gen = 0 }

  local step = config().viewer.zoom_step
  local p = config().viewer.pan_step
  local maps = {
    ["+"] = function()
      zoom(step)
    end,
    ["="] = function()
      zoom(step)
    end,
    ["-"] = function()
      zoom(1 / step)
    end,
    ["0"] = function()
      view.zoom, view.cx, view.cy = 1, 0.5, 0.5
      draw()
    end,
    h = function()
      pan(-p, 0)
    end,
    l = function()
      pan(p, 0)
    end,
    k = function()
      pan(0, -p)
    end,
    j = function()
      pan(0, p)
    end,
    H = function()
      pan(-1, 0)
    end,
    L = function()
      pan(1, 0)
    end,
    K = function()
      pan(0, -1)
    end,
    J = function()
      pan(0, 1)
    end,
    q = M.close,
    ["<Esc>"] = M.close,
  }
  maps["<Left>"], maps["<Right>"], maps["<Up>"], maps["<Down>"] = maps.h, maps.l, maps.k, maps.j
  for lhs, fn in pairs(maps) do
    vim.keymap.set("n", lhs, fn, { buffer = buf, nowait = true, silent = true })
  end

  local group = vim.api.nvim_create_augroup("mermaid.viewer", { clear = true })
  vim.api.nvim_create_autocmd("WinClosed", {
    group = group,
    pattern = tostring(win),
    once = true,
    callback = vim.schedule_wrap(M.close),
  })
  vim.api.nvim_create_autocmd("VimResized", {
    group = group,
    callback = function()
      if view and vim.api.nvim_win_is_valid(view.win) then
        local h = vim.o.lines - vim.o.cmdheight - (vim.o.laststatus > 0 and 1 or 0) - 2
        vim.api.nvim_win_set_config(view.win, {
          relative = "editor",
          row = 0,
          col = 0,
          width = vim.o.columns - 2,
          height = math.max(1, h),
        })
        draw()
      end
    end,
  })
  draw()
end

return M
