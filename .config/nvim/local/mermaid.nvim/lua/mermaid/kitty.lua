-- Kitty graphics protocol, drawn through Unicode placeholders.
--
-- An image is sent once and given a virtual placement of `cols` x `rows` cells.
-- The terminal draws it wherever the text contains placeholder cells (U+10EEEE)
-- whose foreground color is the image id and whose two combining marks name the
-- cell's row and column. Neovim treats those cells as plain text, so scrolling,
-- splits, folds and floats need no special handling. Pan and zoom in the viewer
-- are just a matter of which cells get drawn.
local M = {}

M.PLACEHOLDER = vim.fn.nr2char(0x10EEEE)

-- Row/column marks, from kitty's rowcolumn-diacritics.txt. Index 1 is row/column 0.
-- stylua: ignore
local DIACRITICS = {
  0x0305, 0x030D, 0x030E, 0x0310, 0x0312, 0x033D, 0x033E, 0x033F, 0x0346, 0x034A, 0x034B, 0x034C, 0x0350, 0x0351,
  0x0352, 0x0357, 0x035B, 0x0363, 0x0364, 0x0365, 0x0366, 0x0367, 0x0368, 0x0369, 0x036A, 0x036B, 0x036C, 0x036D,
  0x036E, 0x036F, 0x0483, 0x0484, 0x0485, 0x0486, 0x0487, 0x0592, 0x0593, 0x0594, 0x0595, 0x0597, 0x0598, 0x0599,
  0x059C, 0x059D, 0x059E, 0x059F, 0x05A0, 0x05A1, 0x05A8, 0x05A9, 0x05AB, 0x05AC, 0x05AF, 0x05C4, 0x0610, 0x0611,
  0x0612, 0x0613, 0x0614, 0x0615, 0x0616, 0x0617, 0x0657, 0x0658, 0x0659, 0x065A, 0x065B, 0x065D, 0x065E, 0x06D6,
  0x06D7, 0x06D8, 0x06D9, 0x06DA, 0x06DB, 0x06DC, 0x06DF, 0x06E0, 0x06E1, 0x06E2, 0x06E4, 0x06E7, 0x06E8, 0x06EB,
  0x06EC, 0x0730, 0x0732, 0x0733, 0x0735, 0x0736, 0x073A, 0x073D, 0x073F, 0x0740, 0x0741, 0x0743, 0x0745, 0x0747,
  0x0749, 0x074A, 0x07EB, 0x07EC, 0x07ED, 0x07EE, 0x07EF, 0x07F0, 0x07F1, 0x07F3, 0x0816, 0x0817, 0x0818, 0x0819,
  0x081B, 0x081C, 0x081D, 0x081E, 0x081F, 0x0820, 0x0821, 0x0822, 0x0823, 0x0825, 0x0826, 0x0827, 0x0829, 0x082A,
  0x082B, 0x082C, 0x082D, 0x0951, 0x0953, 0x0954, 0x0F82, 0x0F83, 0x0F86, 0x0F87, 0x135D, 0x135E, 0x135F, 0x17DD,
  0x193A, 0x1A17, 0x1A75, 0x1A76, 0x1A77, 0x1A78, 0x1A79, 0x1A7A, 0x1A7B, 0x1A7C, 0x1B6B, 0x1B6D, 0x1B6E, 0x1B6F,
  0x1B70, 0x1B71, 0x1B72, 0x1B73, 0x1CD0, 0x1CD1, 0x1CD2, 0x1CDA, 0x1CDB, 0x1CE0, 0x1DC0, 0x1DC1, 0x1DC3, 0x1DC4,
  0x1DC5, 0x1DC6, 0x1DC7, 0x1DC8, 0x1DC9, 0x1DCB, 0x1DCC, 0x1DD1, 0x1DD2, 0x1DD3, 0x1DD4, 0x1DD5, 0x1DD6, 0x1DD7,
  0x1DD8, 0x1DD9, 0x1DDA, 0x1DDB, 0x1DDC, 0x1DDD, 0x1DDE, 0x1DDF, 0x1DE0, 0x1DE1, 0x1DE2, 0x1DE3, 0x1DE4, 0x1DE5,
  0x1DE6, 0x1DFE, 0x20D0, 0x20D1, 0x20D4, 0x20D5, 0x20D6, 0x20D7, 0x20DB, 0x20DC, 0x20E1, 0x20E7, 0x20E9, 0x20F0,
  0x2CEF, 0x2CF0, 0x2CF1, 0x2DE0, 0x2DE1, 0x2DE2, 0x2DE3, 0x2DE4, 0x2DE5, 0x2DE6, 0x2DE7, 0x2DE8, 0x2DE9, 0x2DEA,
  0x2DEB, 0x2DEC, 0x2DED, 0x2DEE, 0x2DEF, 0x2DF0, 0x2DF1, 0x2DF2, 0x2DF3, 0x2DF4, 0x2DF5, 0x2DF6, 0x2DF7, 0x2DF8,
  0x2DF9, 0x2DFA, 0x2DFB, 0x2DFC, 0x2DFD, 0x2DFE, 0x2DFF, 0xA66F, 0xA67C, 0xA67D, 0xA6F0, 0xA6F1, 0xA8E0, 0xA8E1,
  0xA8E2, 0xA8E3, 0xA8E4, 0xA8E5, 0xA8E6, 0xA8E7, 0xA8E8, 0xA8E9, 0xA8EA, 0xA8EB, 0xA8EC, 0xA8ED, 0xA8EE, 0xA8EF,
  0xA8F0, 0xA8F1, 0xAAB0, 0xAAB2, 0xAAB3, 0xAAB7, 0xAAB8, 0xAABE, 0xAABF, 0xAAC1, 0xFE20, 0xFE21, 0xFE22, 0xFE23,
  0xFE24, 0xFE25, 0xFE26, 0x10A0F, 0x10A38, 0x1D185, 0x1D186, 0x1D187, 0x1D188, 0x1D189, 0x1D1AA, 0x1D1AB, 0x1D1AC,
  0x1D1AD, 0x1D242, 0x1D243, 0x1D244,
}
local marks = {}
for i, cp in ipairs(DIACRITICS) do
  marks[i] = vim.fn.nr2char(cp)
end

--- Largest placement, in cells, that the marks can address.
M.MAX_CELLS = #marks

--- Terminals known to draw Unicode placeholders. WezTerm speaks the protocol
--- but not placeholders, so it is left out.
---@return boolean
function M.supported()
  if not vim.o.termguicolors then
    return false -- the image id travels as a 24-bit foreground color
  end
  local term = (vim.env.TERM or ""):lower()
  local program = (vim.env.TERM_PROGRAM or ""):lower()
  return vim.env.KITTY_WINDOW_ID ~= nil
    or vim.env.GHOSTTY_RESOURCES_DIR ~= nil
    or term:find("kitty", 1, true) ~= nil
    or term:find("ghostty", 1, true) ~= nil
    or program == "ghostty"
    or program == "rex" -- libghostty core
end

local function write(data)
  if vim.env.TMUX then
    -- Needs `set -g allow-passthrough on` in tmux.
    data = "\27Ptmux;" .. data:gsub("\27", "\27\27") .. "\27\\"
  end
  if vim.api.nvim_ui_send then
    vim.api.nvim_ui_send(data)
  else
    io.stdout:write(data)
  end
end

---@param keys table<string, string|integer>
---@param payload? string
local function command(keys, payload)
  local parts = {}
  for k, v in pairs(keys) do
    parts[#parts + 1] = k .. "=" .. v
  end
  table.sort(parts)
  write("\27_G" .. table.concat(parts, ",") .. (payload and (";" .. payload) or "") .. "\27\\")
end

-- Ids live in the low 24 bits (the foreground color). Start somewhere tied to
-- this process so two Neovims in one pane don't trample each other's images.
local next_id = 0x400000 + (vim.uv.os_getpid() % 0x3FF) * 0x1000
local live = {} ---@type table<integer, true>

---@return integer
function M.new_id()
  next_id = next_id + 1
  if next_id > 0xFFFFFF then
    next_id = 0x400000
  end
  return next_id
end

--- Highlight group that tags placeholder cells with an image id.
---@param id integer
---@return string
function M.hl(id)
  local name = "MermaidImage" .. id
  vim.api.nvim_set_hl(0, name, { fg = id, nocombine = true })
  return name
end

--- `:colorscheme` clears every highlight group, ours included.
function M.restore_hl()
  for id in pairs(live) do
    M.hl(id)
  end
end

--- Send a PNG and give it a virtual placement of cols x rows cells.
---@param id integer
---@param png string raw file contents
---@param cols integer
---@param rows integer
function M.show(id, png, cols, rows)
  local data = vim.base64.encode(png)
  local size = 4096
  local n = math.ceil(#data / size)
  for i = 1, n do
    local keys = { m = i < n and 1 or 0, q = 2 }
    if i == 1 then
      keys.a, keys.f, keys.t, keys.i = "t", 100, "d", id
    end
    command(keys, data:sub((i - 1) * size + 1, i * size))
  end
  command({ a = "p", U = 1, i = id, p = 1, c = cols, r = rows, C = 1, q = 2 })
  live[id] = true
  M.hl(id)
end

---@param id integer
function M.delete(id)
  if live[id] then
    command({ a = "d", d = "I", i = id, q = 2 })
    live[id] = nil
  end
end

function M.delete_all()
  for id in pairs(live) do
    M.delete(id)
  end
end

--- Placeholder text for part of a placement: rows r0..r0+h-1, cols c0..c0+w-1 (0-based).
---@param r0 integer
---@param c0 integer
---@param h integer
---@param w integer
---@return string[]
function M.grid(r0, c0, h, w)
  local lines = {}
  for r = r0, r0 + h - 1 do
    local cells = {}
    for c = c0, c0 + w - 1 do
      cells[#cells + 1] = M.PLACEHOLDER .. marks[r + 1] .. marks[c + 1]
    end
    lines[#lines + 1] = table.concat(cells)
  end
  return lines
end

local cell ---@type {width: number, height: number}?

--- Size of one terminal cell in pixels, as the terminal reports it.
---@return {width: number, height: number}
function M.cell_size()
  if cell then
    return cell
  end
  cell = { width = 8, height = 16 }
  pcall(function()
    local ffi = require("ffi")
    pcall(ffi.cdef, "typedef struct { unsigned short row, col, xpixel, ypixel; } mermaid_winsize;")
    pcall(ffi.cdef, "int ioctl(int, int, ...);")
    local TIOCGWINSZ = vim.fn.has("linux") == 1 and 0x5413 or 0x40087468
    local ws = ffi.new("mermaid_winsize")
    if ffi.C.ioctl(1, TIOCGWINSZ, ws) == 0 and ws.col > 0 and ws.row > 0 and ws.xpixel > 0 then
      cell = { width = ws.xpixel / ws.col, height = ws.ypixel / ws.row }
    end
  end)
  return cell
end

function M.reset_cell_size()
  cell = nil
end

return M
