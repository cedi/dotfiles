-- Where the diagrams are: ```mermaid fences in markdown, or a whole mermaid buffer.
local M = {}

---@class mermaid.Block
---@field start integer 0-based first line of the block (the opening fence)
---@field row integer 0-based first line of the diagram source
---@field anchor integer 0-based line the image goes under (the closing fence)
---@field indent integer display columns before the fence
---@field text string

local query ---@type vim.treesitter.Query?

local function get_query()
  query = query
    or vim.treesitter.query.parse(
      "markdown",
      [[
        (fenced_code_block
          (info_string (language) @lang (#eq? @lang "mermaid"))
          (code_fence_content) @content) @block
      ]]
    )
  return query
end

---@param buf integer
---@return mermaid.Block[]
function M.find(buf)
  if vim.bo[buf].filetype == "mermaid" then
    local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    local last = #lines
    while last > 1 and lines[last]:match("^%s*$") do
      last = last - 1
    end
    local text = table.concat(lines, "\n", 1, last)
    if vim.trim(text) == "" then
      return {}
    end
    return { { start = 0, row = 0, anchor = last - 1, indent = 0, text = text } }
  end

  local ok, parser = pcall(vim.treesitter.get_parser, buf, "markdown", { error = false })
  if not ok or not parser then
    return {}
  end
  local tree = parser:parse()[1]
  if not tree then
    return {}
  end
  local q = get_query()
  local out = {} ---@type mermaid.Block[]
  for _, match in q:iter_matches(tree:root(), buf, 0, -1) do
    local block, content
    for id, nodes in pairs(match) do
      local node = type(nodes) == "table" and nodes[#nodes] or nodes
      if q.captures[id] == "block" then
        block = node
      elseif q.captures[id] == "content" then
        content = node
      end
    end
    if block and content then
      local start_row, _, end_row, end_col = block:range()
      local fence = vim.api.nvim_buf_get_lines(buf, start_row, start_row + 1, false)[1] or ""
      out[#out + 1] = {
        start = start_row,
        row = (content:range()),
        -- a node that runs to column 0 of the next line ends on the line before
        anchor = end_col == 0 and end_row - 1 or end_row,
        indent = vim.fn.strdisplaywidth(fence:match("^%s*")),
        text = (vim.treesitter.get_node_text(content, buf):gsub("\n$", "")),
      }
    end
  end
  table.sort(out, function(a, b)
    return a.row < b.row
  end)
  return out
end

--- Index of the diagram at or above the cursor line, falling back to the first one below.
---@param blocks mermaid.Block[]
---@param row integer 0-based
---@return integer?
function M.at(blocks, row)
  local best
  for i, b in ipairs(blocks) do
    if b.row - 1 <= row then
      best = i
    end
  end
  return best or (#blocks > 0 and 1 or nil)
end

return M
