-- task.lua — adopt a task workspace (spec D-20, R-2), bound to ctrl+a>t in keys.lua.
-- Renames the current session to the Sesh name of the focused block's worktree, so the
-- picker's task entry switches here. Rename only: new panes follow the focused block (D-22).
-- Sesh applies its name rules only on connect, so the name comes from a probe session.

local root = require("root")

local function session_ids()
	local ids = {}
	for _, s in ipairs(root.check(rex.call("session.list")).sessions or {}) do
		ids[s.session_id] = true
	end
	return ids
end

-- The name `sesh connect` gives dir: create it in the background, read its label, destroy it.
-- No new session means one already exists for dir (this one, on a second press).
local function sesh_name(dir)
	local before = session_ids()
	-- REX_BLOCK is how Sesh's multiplexer = "auto" detects Rex; the server has none, so
	-- pass the marker Sesh's own Rex hook uses.
	local env = { PATH = root.PATH, REX_BLOCK = "rex", TMUX = false }
	local r = root.check(rex.exec({ root.SESH, "connect", "--background", dir }, { env = env, timeout = 10 }))
	if not r.ok then
		error("Adopt task: sesh connect failed: " .. r.stderr, 0)
	end
	for _, s in ipairs(root.check(rex.call("session.list")).sessions or {}) do
		if not before[s.session_id] then
			-- destroy needs the caller attached; the action's stream is attached only to its own.
			root.check(rex.call("session.attach", { session_id = s.session_id }))
			root.check(rex.call("session.destroy", { session_id = s.session_id }))
			return s.label
		end
	end
	error("Adopt task: a session for " .. dir .. " already exists", 0)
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
		root.check(rex.session.set_label({ session_id = ctx.session_id, label = sesh_name(dir) }))
	end,
})
