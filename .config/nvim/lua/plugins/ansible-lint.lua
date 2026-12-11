-- Override ansible-lint to use mise shim
return {
  {
    "mfussenegger/nvim-lint",
    opts = {
      linters = {
        ["ansible-lint"] = {
          cmd = vim.fn.expand("~/.local/share/mise/shims/ansible-lint"),
        },
      },
    },
  },
}
