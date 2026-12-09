-- Mermaid diagrams drawn inline (kitty graphics placeholders: kitty, ghostty, cmux, Rex),
-- themed from the colorscheme, redrawn as you type, errors as diagnostics, and a
-- zoom/pan viewer. Renderer: mmdr (mise global config); mmdc is the slow fallback.
-- Source: local/mermaid.nvim. Tests: `mise run test:nvim-mermaid` from the repo root.

-- snacks.image draws ```mermaid fences too (through mmdc). Drop its mermaid
-- pattern from the markdown "images" query so each diagram is drawn once;
-- the rest of the query (math) stays.
local function drop_snacks_mermaid()
  local parts = {}
  for _, file in ipairs(vim.treesitter.query.get_files("markdown", "images")) do
    local f = io.open(file)
    if f then
      local text = f:read("*a"):gsub(";+%s*extends[^\n]*\n", "")
      f:close()
      for chunk in (text .. "\n\n"):gmatch("(.-)\n%s*\n") do
        if chunk:find("%S") and not chunk:find('"mermaid"', 1, true) then
          parts[#parts + 1] = chunk
        end
      end
    end
  end
  pcall(vim.treesitter.query.set, "markdown", "images", table.concat(parts, "\n\n"))
end

return {
  {
    dir = vim.fn.stdpath("config") .. "/local/mermaid.nvim",
    name = "mermaid.nvim",
    ft = { "markdown", "mermaid" },
    cmd = "Mermaid",
    init = function()
      vim.filetype.add({ extension = { mmd = "mermaid", mermaid = "mermaid" } })
      vim.api.nvim_create_autocmd("FileType", {
        pattern = "markdown",
        once = true,
        callback = drop_snacks_mermaid,
      })
    end,
    opts = {},
    config = function(_, opts)
      require("mermaid").setup(opts)
    end,
    keys = {
      { "<leader>mv", "<cmd>Mermaid view<cr>", ft = { "markdown", "mermaid" }, desc = "Mermaid: view diagram" },
      { "<leader>mt", "<cmd>Mermaid toggle<cr>", ft = { "markdown", "mermaid" }, desc = "Mermaid: toggle inline" },
    },
  },
}
