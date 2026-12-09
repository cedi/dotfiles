-- LazyVim auto-loads this file. Anything here runs after LazyVim's defaults.

-- Neovim never rotates the LSP log, and servers such as terraform-ls write all
-- their stderr into it at ERROR level, so it grows without bound (it reached
-- 2 GB, which makes Neovim warn on every start). Keep one previous log of up to
-- 50 MB. Runs before any language server starts.
do
  local log = vim.fs.joinpath(vim.fn.stdpath("log"), "lsp.log")
  local stat = vim.uv.fs_stat(log)
  if stat and stat.size > 50 * 1024 * 1024 then
    vim.uv.fs_rename(log, log .. ".1")
  end
end
