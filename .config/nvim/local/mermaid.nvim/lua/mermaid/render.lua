-- Mermaid source -> PNG on disk, themed from the current colorscheme.
--
-- mmdr (mermaid-rs-renderer) is the default: a native binary that renders in
-- ~0.1s, fast enough to redraw while typing. It reports the diagram's natural
-- size first (--size), so the PNG can be rasterised at exactly the pixel size
-- it will be shown at. mmdc (mermaid-cli, headless Chromium, seconds per
-- diagram) is there for diagrams mmdr gets wrong; it renders at a fixed scale
-- and leaves the final scaling to the terminal.
local M = {}

M.dir = vim.fn.stdpath("cache") .. "/mermaid"

---@class mermaid.Result
---@field path string
---@field width integer PNG pixels
---@field height integer
---@field natural {width: number, height: number} diagram size in CSS pixels

---@class mermaid.Error
---@field message string
---@field line integer 0-based line within the source

local function hex(n)
  return n and string.format("#%06x", n) or nil
end

---@param ... {[1]: string, [2]: "fg"|"bg"}
local function pick(...)
  for _, spec in ipairs({ ... }) do
    local ok, h = pcall(vim.api.nvim_get_hl, 0, { name = spec[1], link = false })
    if ok and h[spec[2]] then
      return hex(h[spec[2]])
    end
  end
end

--- Mermaid themeVariables taken from highlight groups, so diagrams follow the colorscheme.
---@param config mermaid.Config
---@return table<string, string|boolean>
function M.theme_variables(config)
  local dark = vim.o.background == "dark"
  local fg = pick({ "Normal", "fg" }) or (dark and "#cdd6f4" or "#4c4f69")
  local bg = pick({ "Normal", "bg" }) or (dark and "#1e1e2e" or "#eff1f5")
  local surface = pick({ "CursorLine", "bg" }, { "Pmenu", "bg" }) or bg
  local surface2 = pick({ "Visual", "bg" }, { "PmenuSel", "bg" }) or surface
  local float = pick({ "NormalFloat", "bg" }, { "Pmenu", "bg" }) or bg
  local accent = pick({ "Function", "fg" }, { "Special", "fg" }) or fg
  local accent2 = pick({ "Keyword", "fg" }, { "Statement", "fg" }) or accent
  local muted = pick({ "Comment", "fg" }) or fg

  local v = {
    darkMode = dark,
    background = "transparent",
    textColor = fg,
    titleColor = fg,
    lineColor = muted,
    primaryColor = surface,
    primaryTextColor = fg,
    primaryBorderColor = accent,
    secondaryColor = surface2,
    secondaryTextColor = fg,
    secondaryBorderColor = accent2,
    tertiaryColor = float,
    tertiaryTextColor = fg,
    tertiaryBorderColor = muted,
    mainBkg = surface,
    nodeBorder = accent,
    nodeTextColor = fg,
    clusterBkg = float,
    clusterBorder = accent2,
    edgeLabelBackground = bg,
    noteBkgColor = surface2,
    noteTextColor = fg,
    noteBorderColor = accent2,
    actorBkg = surface,
    actorBorder = accent,
    actorTextColor = fg,
    actorLineColor = muted,
    signalColor = fg,
    signalTextColor = fg,
    labelBoxBkgColor = surface,
    labelBoxBorderColor = accent,
    labelTextColor = fg,
    loopTextColor = fg,
    sequenceNumberColor = bg,
    fontFamily = config.font,
  }
  -- Series colors (pie slices, git branches, mindmap levels) from the terminal palette.
  local series = {}
  for _, i in ipairs({ 4, 5, 2, 3, 6, 1, 12, 13, 10, 11, 14, 9 }) do
    series[#series + 1] = vim.g["terminal_color_" .. i]
  end
  for i, color in ipairs(series) do
    v["pie" .. i] = color
    v["cScale" .. (i - 1)] = color
    if i <= 8 then
      v["git" .. (i - 1)] = color
    end
  end

  local theme = config.theme
  if type(theme) == "function" then
    v = theme(v) or v
  elseif type(theme) == "table" then
    v = vim.tbl_extend("force", v, theme)
  end
  return v
end

--- JSON with sorted keys, so the same theme always hashes the same.
---@param t table<string, string|number|boolean>
local function encode_sorted(t)
  local keys = vim.tbl_keys(t)
  table.sort(keys)
  local parts = {}
  for _, k in ipairs(keys) do
    parts[#parts + 1] = vim.json.encode(k) .. ":" .. vim.json.encode(t[k])
  end
  return "{" .. table.concat(parts, ",") .. "}"
end
M._encode_sorted = encode_sorted

local function mkdir()
  vim.fn.mkdir(M.dir, "p")
end

local function exists(path)
  return vim.uv.fs_stat(path) ~= nil
end

local function write_file(path, data)
  local f = assert(io.open(path, "wb"))
  f:write(data)
  f:close()
end

--- Width and height from a PNG's IHDR chunk.
---@param path string
---@return integer?, integer?
function M.png_size(path)
  local f = io.open(path, "rb")
  if not f then
    return
  end
  local head = f:read(24)
  f:close()
  if not head or #head < 24 or head:sub(2, 4) ~= "PNG" then
    return
  end
  local function u32(i)
    local a, b, c, d = head:byte(i, i + 3)
    return ((a * 256 + b) * 256 + c) * 256 + d
  end
  return u32(17), u32(21)
end

--- Write the mermaid config for the current theme; returns its path and a key for cache names.
---@param config mermaid.Config
---@return string path, string key
function M.theme_file(config)
  local json = '{"themeVariables":' .. encode_sorted(M.theme_variables(config)) .. "}"
  local key = vim.fn.sha256(json):sub(1, 16)
  local path = M.dir .. "/theme-" .. key .. ".json"
  if not exists(path) then
    mkdir()
    write_file(path, json)
  end
  return path, key
end

--- Turn renderer stderr into a message and the source line it points at.
---@param src string
---@param stderr string
---@return mermaid.Error
function M.parse_error(src, stderr)
  local text = vim.trim((stderr or ""):gsub("\27%[[%d;]*m", ""))
  local lines = vim.split(src, "\n", { plain = true })
  -- mmdc (mermaid's own parser): "Parse error on line 3:"
  local n = tonumber(text:match("[Pp]arse error on line (%d+)"))
  if n then
    local msg = { text:match("([Pp]arse error on line %d+:?)") }
    local expecting = text:match("(Expecting [^\n]+)")
    if expecting then
      msg[#msg + 1] = expecting
    end
    return { message = table.concat(msg, " "), line = math.max(0, n - 1) }
  end
  local first = vim.split(text, "\n", { plain = true })[1] or "render failed"
  first = first:gsub("^[Ee]rror:%s*", "")
  -- mmdr: "invalid flowchart edge syntax: a -->" names the offending text
  local line = 0
  local fragment = first:match(":%s*(.-)%s*$")
  if fragment and fragment ~= "" then
    for i, l in ipairs(lines) do
      if l:find(fragment, 1, true) then
        line = i - 1
        break
      end
    end
  end
  return { message = first, line = line }
end

-- A few renders at a time, newest last; enough to keep a long document moving
-- without forking dozens of processes on open.
local running, queue = 0, {}
local function spawn(cmd, opts, cb)
  if running >= 4 then
    queue[#queue + 1] = { cmd, opts, cb }
    return
  end
  running = running + 1
  local ok, err = pcall(vim.system, cmd, opts, function(out)
    vim.schedule(function()
      running = running - 1
      cb(out)
      local next = table.remove(queue, 1)
      if next then
        spawn(unpack(next))
      end
    end)
  end)
  if not ok then
    running = running - 1
    cb({ code = -1, stderr = tostring(err), stdout = "" })
  end
end

local natural_cache = {} ---@type table<string, {width: number, height: number}>

---@param config mermaid.Config
---@return "mmdr"|"mmdc"?, string?
function M.renderer(config)
  local want = config.renderer
  local order = want == "mmdc" and { "mmdc", "mmdr" } or { "mmdr", "mmdc" }
  for _, name in ipairs(order) do
    local exe = config.cmd[name]
    if vim.fn.executable(exe) == 1 then
      return name, exe
    end
  end
end

--- Render `src`. `target(natural_w, natural_h)` returns the PNG size wanted, in pixels.
---@param src string
---@param config mermaid.Config
---@param target fun(w: number, h: number): integer, integer
---@param cb fun(err?: mermaid.Error, res?: mermaid.Result)
function M.render(src, config, target, cb)
  local name, exe = M.renderer(config)
  if not name then
    return cb({ message = "no mermaid renderer found (install mmdr or mmdc)", line = 0 })
  end
  local theme, theme_key = M.theme_file(config)
  local preset = vim.o.background == "dark" and "dark" or "default"
  local src_key = vim.fn.sha256(name .. "\0" .. theme_key .. "\0" .. src)

  if name == "mmdc" then
    local path = M.dir .. "/" .. src_key:sub(1, 32) .. "-mmdc.png"
    local scale = math.max(1, math.floor(config.scale + 0.5))
    local function done()
      local w, h = M.png_size(path)
      if not w then
        return cb({ message = "mmdc produced no image", line = 0 })
      end
      cb(nil, { path = path, width = w, height = h, natural = { width = w / scale, height = h / scale } })
    end
    if exists(path) then
      return done()
    end
    local tmp = path .. ".tmp.png"
    -- mermaid.js only honours themeVariables on its "base" theme.
    local cmd = { exe, "-i", "-", "-o", tmp, "-b", "transparent", "-t", "base", "-c", theme, "-s", tostring(scale) }
    return spawn(cmd, { stdin = src, text = true }, function(out)
      if out.code ~= 0 or not exists(tmp) then
        return cb(M.parse_error(src, out.stderr ~= "" and out.stderr or out.stdout))
      end
      vim.uv.fs_rename(tmp, path)
      done()
    end)
  end

  local function draw(natural)
    local w, h = target(natural.width, natural.height)
    local path = ("%s/%s-%dx%d.png"):format(M.dir, src_key:sub(1, 32), w, h)
    local res = { path = path, width = w, height = h, natural = natural }
    if exists(path) then
      return cb(nil, res)
    end
    local tmp = path .. ".tmp.png"
    local cmd = { exe, "-i", "-", "-o", tmp, "-e", "png", "-t", preset, "-c", theme, "-w", w, "-H", h }
    spawn(vim.tbl_map(tostring, cmd), { stdin = src, text = true }, function(out)
      if out.code ~= 0 or not exists(tmp) then
        return cb(M.parse_error(src, out.stderr))
      end
      vim.uv.fs_rename(tmp, path)
      cb(nil, res)
    end)
  end

  if natural_cache[src_key] then
    return draw(natural_cache[src_key])
  end
  mkdir()
  spawn({ exe, "-i", "-", "--size", "-t", preset, "-c", theme }, { stdin = src, text = true }, function(out)
    local ok, size = pcall(vim.json.decode, out.stdout or "")
    if out.code ~= 0 or not ok or type(size) ~= "table" or not size.width or size.width <= 0 then
      return cb(M.parse_error(src, out.stderr))
    end
    local natural = { width = size.width, height = size.height }
    natural_cache[src_key] = natural
    draw(natural)
  end)
end

--- Delete every cached PNG and theme file.
function M.clear_cache()
  natural_cache = {}
  vim.fn.delete(M.dir, "rf")
end

return M
