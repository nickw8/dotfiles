-- floats.lua — per-tab floating tools (spec D-8): scratch shell, quick nvim, LazyGit.
-- One toggle: find the active window's float by its block label; minimize or restore it,
-- else create it in dir, or the workspace root (root.lua) when dir is nil. Bound in keys.lua.

local root = require("root")
local home = os.getenv("HOME") or ""

local function active_window(view)
	for _, w in ipairs(view.windows or {}) do
		if w.window_id == view.active_window_id then
			return w
		end
	end
end

local function find(window, label)
	for _, layer in ipairs(window.layers or {}) do
		if layer.kind ~= "tiled" then
			for _, b in ipairs(layer.blocks or {}) do
				if b.label == label then
					return layer
				end
			end
		end
	end
end

local function toggle(label, argv, dir)
	return function(ctx)
		local view = root.check(rex.session.view({ session_id = ctx.session_id }))
		local window = active_window(view)
		if window == nil then
			error("No active tab", 0)
		end
		local layer = find(window, label)
		if layer then
			local state = layer.state == "minimized" and "normal" or "minimized"
			return root.check(rex.session.set_layer_state({
				session_id = ctx.session_id,
				layer_id = layer.layer_id,
				state = state,
				focus = state == "normal",
			}))
		end
		root.check(rex.session.new_layer({
			session_id = ctx.session_id,
			window_id = window.window_id,
			bounds = { 0.1, 0.1, 0.8, 0.8 },
			focus = true,
			layout = root.shell(dir or root.root(ctx), label, argv),
		}))
	end
end

rex.action({ name = "ws_float_scratch", title = "Toggle Scratch Shell", category = "Workspace", run = toggle("scratch") })
rex.action({ name = "ws_float_edit", title = "Toggle Quick Neovim", category = "Workspace", run = toggle("edit", { "nvim", home .. "/projects/notes.md" }, home) })
rex.action({ name = "ws_float_git", title = "Toggle LazyGit", category = "Workspace", run = toggle("git", { "lazygit" }) })
