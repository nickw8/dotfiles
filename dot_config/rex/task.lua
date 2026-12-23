-- task.lua — adopt a task workspace (spec D-20), bound to ctrl+a>t in keys.lua.
-- Renames the current session to the Sesh name of the focused block's worktree, so the
-- picker's task entry switches here. Rename only: new panes follow the focused block (D-22).

local root = require("root")

-- Sources that describe a running session; their Path follows a live cwd, so never use them.
local running = { rex = true, tmux = true, running = true }

local function tilde(path)
	local home = os.getenv("HOME") or ""
	if home ~= "" and path:sub(1, #home + 1) == home .. "/" then
		return "~" .. path:sub(#home + 1)
	end
	return path
end

local function sesh_name(dir)
	local r = root.check(rex.exec({ root.SESH, "list", "--json" }, { env = { PATH = root.PATH }, timeout = 10 }))
	if not r.ok then
		error("Adopt task: sesh list failed: " .. r.stderr, 0)
	end
	for _, row in ipairs(rex.json.decode(r.stdout) or {}) do
		if not running[row.Src] and (row.Path == dir or row.Path == tilde(dir)) then
			return row.Name
		end
	end
end

rex.action({
	name = "ws_adopt_task",
	title = "Adopt Task Workspace",
	category = "Workspace",
	run = function(ctx)
		local dir = root.root(ctx)
		if dir == nil or not dir:find("/%.claude/worktrees/[^/]+$") then
			error("Adopt task: the focused pane is not in a .claude/worktrees/ checkout", 0)
		end
		local name = sesh_name(dir)
		if name == nil then
			error("Adopt task: sesh lists no workspace for " .. dir, 0)
		end
		local list = root.check(rex.call("session.list"))
		for _, s in ipairs(list.sessions or {}) do
			if s.label == name then
				error("Adopt task: a session named " .. name .. " already exists", 0)
			end
		end
		root.check(rex.session.set_label({ session_id = ctx.session_id, label = name }))
	end,
})
