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

-- The probe: the one session not in before whose only block's shell started in dir.
-- A session another process opened meanwhile fails that test and is never touched.
-- Also returns whether any new session exists, so the caller knows to keep waiting.
-- ponytail: a concurrent session for the same dir with one shell still passes; Rex's
-- session.list has no creator to tell them apart.
local function probe(before, dir)
	local found, any
	for _, s in ipairs(root.check(rex.call("session.list")).sessions or {}) do
		if not before[s.session_id] then
			any = true
			-- Rex answers list_blocks, block.method and destroy only for an attached stream.
			root.check(rex.call("session.attach", { session_id = s.session_id }))
			local blocks = root.check(rex.call("session.list_blocks", { session_id = s.session_id })).blocks or {}
			local p = #blocks == 1
				and rex.call("block.method", { session_id = s.session_id, block_id = blocks[1].block_id, method = "process" })
			if p and p.foreground and p.foreground.cwd == dir then
				if found then
					error("Adopt task: two new sessions in " .. dir .. "; left both alone", 0)
				end
				found = s
			end
		end
	end
	return found, any
end

-- The probe's shell starts after `sesh connect` returns: its foreground is `login` until
-- zsh has started in dir, so wait for it. No new session at all means none was created.
local function await_probe(before, dir)
	for _ = 1, 50 do
		local s, any = probe(before, dir)
		if s or not any then
			return s
		end
		rex.exec({ "/bin/sleep", "0.1" }, { timeout = 2 })
	end
	error("Adopt task: the probe session never started in " .. dir .. "; left it alone", 0)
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
	local s = await_probe(before, dir)
	if s == nil then
		error("Adopt task: a session for " .. dir .. " already exists", 0)
	end
	root.check(rex.call("session.destroy", { session_id = s.session_id }))
	return s.label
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
