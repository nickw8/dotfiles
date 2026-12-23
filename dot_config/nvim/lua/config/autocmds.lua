-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
-- Add any additional autocmds here

-- Restore this worktree's session (spec D-9): plain `nvim` in a git root with a saved
-- session loads it. persistence.nvim already keys sessions by cwd and branch, so each
-- worktree gets its own. This file loads on VeryLazy, after VimEnter, hence the check.
local function restore_session()
  if vim.fn.argc() > 0 or not vim.uv.fs_stat(".git") then
    return
  end
  local persistence = require("persistence")
  if vim.uv.fs_stat(persistence.current()) then
    persistence.load()
  end
end
if vim.v.vim_did_enter == 1 then
  restore_session()
else
  vim.api.nvim_create_autocmd("VimEnter", { once = true, nested = true, callback = restore_session })
end
