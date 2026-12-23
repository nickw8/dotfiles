-- root.lua — the workspace root (spec D-22, docs/architecture/workspace.md).
-- Derived per action from the focused block, never stored: Rex has no session root.
-- Used by floats.lua, keys.lua (split/tab) and task.lua.

local M = {}

local terminal = "com.superlogical.terminal"
local home = os.getenv("HOME") or ""

-- Rex runs commands without the login shell's PATH.
M.PATH = home .. "/.local/share/mise/shims:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
-- The one sesh every module runs (init.lua passes it to sesh.lua): SESH_BIN, else mise's pin.
local sesh_bin = os.getenv("SESH_BIN")
M.SESH = (sesh_bin and sesh_bin ~= "") and sesh_bin or (home .. "/.local/share/mise/shims/sesh")

-- The focused block's foreground process cwd, or nil.
function M.cwd(ctx)
	if ctx.block_id == nil then
		return nil
	end
	local p = rex.block.call(terminal, "process", { block_id = ctx.block_id })
	return p and p.foreground and p.foreground.cwd or nil
end

-- The git toplevel of that cwd (a worktree gives the worktree, not the main checkout);
-- outside a repo, the cwd itself.
-- ponytail: follows a pane that cd'd into another repo; read session metadata if Rex adds it.
function M.root(ctx)
	local cwd = M.cwd(ctx)
	if cwd == nil then
		return nil
	end
	local r = rex.exec({ "git", "-C", cwd, "rev-parse", "--show-toplevel" }, { env = { PATH = M.PATH }, timeout = 5 })
	if r and r.ok then
		return (r.stdout:gsub("%s+$", ""))
	end
	return cwd
end

-- A shell block starting in dir (nil keeps Rex's default), running argv when given.
function M.shell(dir, label, argv)
	return rex.layout.block({
		flavor = terminal .. ".shell",
		label = label,
		options = { cwd = dir, command = argv },
	})
end

-- Raise err as a Rex notice when a call returned nil.
function M.check(result, err)
	if result == nil then
		error(tostring(err), 0)
	end
	return result
end

return M
