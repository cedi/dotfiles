-- Mermaid diagrams drawn inline under their source, through the kitty graphics protocol.
local blocks = require("mermaid.blocks")
local kitty = require("mermaid.kitty")
local render = require("mermaid.render")

local M = {}

---@class mermaid.Config
local defaults = {
  --- "mmdr" (native, ~0.1s) or "mmdc" (mermaid-cli, headless Chromium, seconds).
  --- Falls back to the other one when the chosen binary isn't installed.
  ---@type "mmdr"|"mmdc"
  renderer = "mmdr",
  cmd = { mmdr = "mmdr", mmdc = "mmdc" },
  --- Pixels rendered per terminal pixel. 2 keeps diagrams sharp on Retina screens,
  --- where terminals report cell sizes in points.
  scale = 2,
  --- Delay after the last edit before redrawing, in ms.
  debounce = 150,
  filetypes = { "markdown", "mermaid" },
  inline = {
    enabled = true,
    --- "auto" puts the diagram beside its source when that shows it at least as
    --- large as below it would be (wide windows); "beside" and "below" force one.
    ---@type "auto"|"beside"|"below"
    layout = "auto",
    --- Size limits: a fraction of the window (<= 1) or a number of cells (> 1).
    max_width = 1,
    max_height = 0.8,
    --- Diagram text is drawn about as tall as the editor's; this scales that.
    zoom = 1,
    gap = 4, -- cells between the source and a diagram beside it
  },
  viewer = {
    zoom_step = 1.25,
    pan_step = 0.25, -- fraction of the window per h/j/k/l
  },
  --- Font for diagram text (mermaid's fontFamily). nil keeps the renderer's default.
  ---@type string?
  font = nil,
  --- Overrides for the mermaid themeVariables derived from the colorscheme:
  --- a table merged over them, or a function that gets and returns them.
  ---@type table|fun(vars: table): table|nil
  theme = nil,
}

M.config = vim.deepcopy(defaults)
M.ns = vim.api.nvim_create_namespace("mermaid")

---@class mermaid.Item
---@field id integer kitty image id
---@field key string what is on screen: png path and cell size
---@field marks integer[] extmark ids

---@class mermaid.Place
---@field layout "beside"|"below"
---@field col integer window text column of the image's left edge
---@field cols integer
---@field rows integer

---@class mermaid.State
---@field enabled boolean
---@field gen integer bumped on every refresh; late results from older ones are dropped
---@field items table<integer, mermaid.Item>
---@field timer? uv.uv_timer_t
---@field attached? boolean

local state = {} ---@type table<integer, mermaid.State>

---@param buf integer
---@return mermaid.State
local function get_state(buf)
  state[buf] = state[buf] or { enabled = M.config.inline.enabled, gen = 0, items = {} }
  return state[buf]
end

local FONT_PX = 16 -- mermaid's default fontSize, in diagram pixels
local TEXT_HEIGHT = 0.75 -- a terminal font's size relative to its cell height

--- A diagram's natural size in cells: its text about as tall as the editor's.
--- Only the cell's aspect ratio matters, so it doesn't matter whether the
--- terminal reports cell sizes in points or in device pixels.
---@param nw number natural width, diagram pixels
---@param nh number
---@return number cols, number rows
function M.cells(nw, nh)
  local cell = kitty.cell_size()
  local zoom = M.config.inline.zoom * TEXT_HEIGHT * cell.height / FONT_PX
  return nw * zoom / cell.width, nh * zoom / cell.height
end

--- Diagram size in cells that fits max_cols x max_rows, never enlarged past
--- its natural size unless `grow` is set.
---@param nw number natural width, diagram pixels
---@param nh number
---@param max_cols number
---@param max_rows number
---@param grow? boolean
---@return integer cols, integer rows
function M.fit(nw, nh, max_cols, max_rows, grow)
  local cols, rows = M.cells(nw, nh)
  local f = math.min(max_cols / cols, max_rows / rows)
  if not grow then
    f = math.min(1, f)
  end
  return math.max(1, math.floor(cols * f + 0.5)), math.max(1, math.floor(rows * f + 0.5))
end

--- PNG pixel size for a diagram shown at `cols` cells wide, keeping its aspect ratio.
---@return integer, integer
function M.pixels(nw, nh, cols)
  local cw = kitty.cell_size().width
  -- Cells reported in points (~8 wide, Retina) need `scale`; device pixels don't.
  local density = cw >= 12 and 1 or M.config.scale
  local w = math.max(1, math.floor(cols * cw * density + 0.5))
  return w, math.max(1, math.floor(w * nh / nw + 0.5))
end

--- Smallest text area among the windows showing `buf`, or nil when none does.
---@param buf integer
---@return {width: integer, height: integer}?
local function text_area(buf)
  local area
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    if vim.api.nvim_win_get_config(win).relative == "" then
      local info = vim.fn.getwininfo(win)[1]
      local w, h = info.width - info.textoff, info.height
      area = area and { width = math.min(area.width, w), height = math.min(area.height, h) }
        or { width = w, height = h }
    end
  end
  return area
end

---@param value number fraction (<= 1) or cells
---@param total integer
local function limit(value, total)
  return math.max(1, value <= 1 and math.floor(total * value) or math.min(value, total))
end

local MIN_BESIDE = 20 -- narrowest diagram worth putting beside its source

--- Where and how large to draw a diagram.
---@param buf integer
---@param block mermaid.Block
---@param area {width: integer, height: integer}
---@return fun(nw: number, nh: number): mermaid.Place
function M.placer(buf, block, area)
  local opts = M.config.inline
  local max_w, max_h = limit(opts.max_width, area.width), limit(opts.max_height, area.height)
  local source = 0
  for _, line in ipairs(vim.api.nvim_buf_get_lines(buf, block.start, block.anchor + 1, false)) do
    source = math.max(source, vim.fn.strdisplaywidth(line))
  end
  local beside_col = source + opts.gap
  local beside_max = max_w - beside_col - 1
  local below_max = math.max(1, max_w - block.indent - 1)
  return function(nw, nh)
    local cols, rows = M.fit(nw, nh, below_max, max_h)
    local place = { layout = "below", col = block.indent, cols = cols, rows = rows }
    if opts.layout ~= "below" and beside_max >= MIN_BESIDE then
      local c, r = M.fit(nw, nh, beside_max, max_h)
      if opts.layout == "beside" or c >= cols then
        place = { layout = "beside", col = beside_col, cols = c, rows = r }
      end
    end
    return place
  end
end

local function read(path)
  local f = io.open(path, "rb")
  if not f then
    return
  end
  local data = f:read("*a")
  f:close()
  return data
end

---@param buf integer
---@param marks integer[]
local function del_marks(buf, marks)
  for _, mark in ipairs(marks) do
    pcall(vim.api.nvim_buf_del_extmark, buf, M.ns, mark)
  end
end

--- Beside: image rows sit to the right of the block's lines, and whatever is
--- taller than the block continues in virtual lines under it, same column.
--- Below: all rows are virtual lines under the closing fence.
---@param buf integer
---@param st mermaid.State
---@param i integer
---@param block mermaid.Block
---@param res mermaid.Result
---@param place mermaid.Place
local function show(buf, st, i, block, res, place)
  local item = st.items[i]
  local key = ("%s:%dx%d"):format(res.path, place.cols, place.rows)
  local id = item and item.id
  if not item or item.key ~= key then
    local png = read(res.path)
    if not png then
      return
    end
    id = kitty.new_id()
    kitty.show(id, png, place.cols, place.rows)
  end
  local hl = kitty.hl(id)
  local grid = kitty.grid(0, 0, place.rows, place.cols)
  if item then
    del_marks(buf, item.marks) -- same tick as the new ones, so nothing flickers
  end
  local marks = {}
  local next_row = 1
  if place.layout == "beside" then
    local n = math.min(place.rows, block.anchor - block.start + 1)
    for k = 1, n do
      marks[#marks + 1] = vim.api.nvim_buf_set_extmark(buf, M.ns, block.start + k - 1, 0, {
        virt_text = { { grid[k], hl } },
        virt_text_win_col = place.col,
      })
    end
    next_row = n + 1
  end
  if next_row <= place.rows then
    local pad = string.rep(" ", place.col)
    local virt = {}
    for k = next_row, place.rows do
      virt[#virt + 1] = { { pad }, { grid[k], hl } }
    end
    marks[#marks + 1] = vim.api.nvim_buf_set_extmark(buf, M.ns, block.anchor, 0, { virt_lines = virt })
  end
  if item and item.id ~= id then
    kitty.delete(item.id)
  end
  st.items[i] = { id = id, key = key, marks = marks }
end

---@param st mermaid.State
---@param buf integer
---@param from integer drop items from this index on
local function drop(buf, st, from)
  for i, item in pairs(st.items) do
    if i >= from then
      kitty.delete(item.id)
      del_marks(buf, item.marks)
      st.items[i] = nil
    end
  end
end

--- Re-scan `buf`, render what changed and report errors as diagnostics.
---@param buf integer
function M.refresh(buf)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  local st = get_state(buf)
  st.gen = st.gen + 1
  local gen = st.gen
  local found = blocks.find(buf)
  local area = text_area(buf)
  local draw = st.enabled and area and kitty.supported()
  if not draw then
    drop(buf, st, 1)
  else
    drop(buf, st, #found + 1)
  end

  local diagnostics = {}
  local pending = #found
  local function finish()
    vim.diagnostic.set(M.ns, buf, diagnostics)
    require("mermaid.viewer").source_changed(buf)
  end
  if pending == 0 then
    return finish()
  end

  for i, block in ipairs(found) do
    local placer = M.placer(buf, block, area or { width = 80, height = 24 })
    local place ---@type mermaid.Place
    render.render(block.text, M.config, function(nw, nh)
      place = placer(nw, nh)
      return M.pixels(nw, nh, place.cols)
    end, function(err, res)
      if st.gen ~= gen or not vim.api.nvim_buf_is_valid(buf) then
        return
      end
      if err then
        -- keep the last good image up while the source is broken
        diagnostics[#diagnostics + 1] = {
          lnum = block.row + err.line,
          col = 0,
          severity = vim.diagnostic.severity.ERROR,
          source = "mermaid",
          message = err.message,
        }
      elseif draw then
        show(buf, st, i, block, res, place)
      end
      pending = pending - 1
      if pending == 0 then
        finish()
      end
    end)
  end
end

---@param buf integer
local function schedule(buf)
  local st = get_state(buf)
  st.timer = st.timer or vim.uv.new_timer()
  st.timer:stop()
  st.timer:start(
    M.config.debounce,
    0,
    vim.schedule_wrap(function()
      M.refresh(buf)
    end)
  )
end

---@param buf integer
function M.detach(buf)
  local st = state[buf]
  if not st then
    return
  end
  if st.timer then
    st.timer:stop()
    st.timer:close()
  end
  drop(buf, st, 1)
  pcall(vim.diagnostic.reset, M.ns, buf)
  pcall(vim.api.nvim_clear_autocmds, { group = "mermaid", buffer = buf })
  state[buf] = nil
end

---@param buf integer
function M.attach(buf)
  if state[buf] and state[buf].attached then
    return
  end
  local st = get_state(buf)
  st.attached = true
  local group = vim.api.nvim_create_augroup("mermaid", { clear = false })
  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI", "BufWinEnter" }, {
    group = group,
    buffer = buf,
    callback = function()
      schedule(buf)
    end,
  })
  vim.api.nvim_create_autocmd({ "BufWipeout", "BufDelete" }, {
    group = group,
    buffer = buf,
    callback = function()
      M.detach(buf)
    end,
  })
  M.refresh(buf)
end

---@param buf? integer
function M.toggle(buf)
  buf = buf or vim.api.nvim_get_current_buf()
  local st = get_state(buf)
  st.enabled = not st.enabled
  M.attach(buf)
  M.refresh(buf)
end

local function refresh_all()
  for buf in pairs(state) do
    schedule(buf)
  end
end

---@param opts? mermaid.Config|{}
function M.setup(opts)
  M.config = vim.tbl_deep_extend("force", vim.deepcopy(defaults), opts or {})
  vim.filetype.add({ extension = { mmd = "mermaid", mermaid = "mermaid" } })

  local group = vim.api.nvim_create_augroup("mermaid.global", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = M.config.filetypes,
    callback = function(ev)
      M.attach(ev.buf)
    end,
  })
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = group,
    callback = function()
      kitty.restore_hl()
      refresh_all()
    end,
  })
  vim.api.nvim_create_autocmd({ "VimResized", "WinResized" }, {
    group = group,
    callback = function()
      kitty.reset_cell_size()
      refresh_all()
    end,
  })
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = group,
    callback = kitty.delete_all,
  })

  vim.api.nvim_create_user_command("Mermaid", function(cmd)
    local sub = cmd.fargs[1] or "view"
    if sub == "view" then
      require("mermaid.viewer").open()
    elseif sub == "toggle" then
      M.toggle()
    elseif sub == "refresh" then
      render.clear_cache()
      for buf in pairs(state) do
        drop(buf, state[buf], 1)
        M.refresh(buf)
      end
    else
      vim.notify("Mermaid: unknown subcommand " .. sub, vim.log.levels.ERROR)
    end
  end, {
    nargs = "?",
    complete = function()
      return { "view", "toggle", "refresh" }
    end,
    desc = "Mermaid diagrams: view (zoom/pan), toggle (inline), refresh (clear cache)",
  })

  -- Buffers opened before the plugin loaded (lazy-loading on ft).
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.tbl_contains(M.config.filetypes, vim.bo[buf].filetype) then
      M.attach(buf)
    end
  end
end

return M
