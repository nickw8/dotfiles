-- keys.lua — the Ctrl+A prefix table (spec D-6, D-7; docs/adr/0001-workspace-keymap.md).
-- Rex's own Cmd defaults stay bound. Sesh keys (o, b, r) are set in init.lua's setup call.
-- Needs floats.lua and task.lua loaded first: they define the ws_* actions bound here.

local root = require("root")

local P = "ctrl+a>"

-- Double press sends a literal Ctrl+A (tmux send-prefix).
rex.bind(P .. "ctrl+a", "pane.send_key", { key = "ctrl+a" })

-- Splits and tabs that start in the workspace root (D-22). Native Cmd keys keep Rex's cwd.
local function split(direction)
	return function(ctx)
		root.check(rex.session.new_split({
			session_id = ctx.session_id,
			anchor_id = ctx.block_id,
			direction = direction,
			side = "after",
			focus = true,
			layout = root.shell(root.root(ctx)),
		}))
	end
end

rex.action({ name = "ws_split_right", title = "Split Right in Workspace Root", category = "Workspace", run = split("horizontal") })
rex.action({ name = "ws_split_down", title = "Split Down in Workspace Root", category = "Workspace", run = split("vertical") })
rex.action({
	name = "ws_new_tab",
	title = "New Tab in Workspace Root",
	category = "Workspace",
	run = function(ctx)
		root.check(rex.session.new_window({ session_id = ctx.session_id, focus = true, layout = root.shell(root.root(ctx)) }))
	end,
})

rex.bind(P .. "v", "ws_split_right")
rex.bind(P .. "s", "ws_split_down")
rex.bind(P .. "c", "ws_new_tab")

-- Floats and adopt.
rex.bind(P .. "p", "ws_float_scratch")
rex.bind(P .. "e", "ws_float_edit")
rex.bind(P .. "g", "ws_float_git")
rex.bind(P .. "t", "ws_adopt_task")

-- Agents and help.
-- Change Session: Rex's centered, searchable session switcher; the Activity sidebar stays on cmd+.
rex.bind(P .. "a", "session.switch")
-- Close Session; session.undo_close reopens it.
rex.bind(P .. "x", "session.close")
rex.bind(P .. "shift+/", "client.key_hints.show")

-- Panes and tabs.
local dirs = { h = "left", j = "down", k = "up", l = "right" }
for key, dir in pairs(dirs) do
	rex.bind(P .. key, "pane.focus." .. dir)
end
rex.bind(P .. "z", "pane.zoom")
rex.bind(P .. "n", "client.tab.next")
rex.bind(P .. "shift+n", "client.tab.previous")
rex.bind(P .. "[", "pane.copy_mode.enter")
rex.bind(P .. "y", "pane.copy_mode.enter")

-- Resize: prefix + H/J/K/L enters a mode where h/j/k/l repeat; Escape or Enter leaves it.
rex.mode("resize", { exclusive = true })
for key, dir in pairs(dirs) do
	rex.bind(P .. "shift+" .. key, "client.mode.enter", { name = "resize" })
	rex.bind("resize/" .. key, "pane.resize", { direction = dir })
	rex.bind("resize/shift+" .. key, "pane.resize", { direction = dir })
end
rex.bind("resize/escape", "client.mode.exit")
rex.bind("resize/enter", "client.mode.exit")
