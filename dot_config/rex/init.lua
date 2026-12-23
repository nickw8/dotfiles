-- init.lua — Rex config entry (docs/architecture/workspace.md, docs/usage/rex.md).
-- One concern per module. Owned by chezmoi: never let `sesh rex install` edit it.

require("floats") -- D-8 scratch / nvim / LazyGit floats
require("task") -- D-20 adopt task
require("keys") -- D-7 Ctrl+A prefix table

-- Sesh: the workspace picker (D-5), with the D-7 keys instead of its Cmd defaults. bin is
-- root.SESH, the binary task.lua runs, so both use the mise-pinned sesh.
require("sesh").setup({
	bin = require("root").SESH,
	keys = {
		picker = "ctrl+a>o",
		last = "ctrl+a>b",
		scripts = "ctrl+a>r",
	},
})

-- D-12: resume Claude only under ~/projects; no other agent's built-in rule.
rex.set("resume.trust.claude.dir", "~/projects")
for _, agent in ipairs({ "codex", "gemini", "opencode", "copilot", "crush", "pi", "vibe" }) do
	rex.set("resume.trust." .. agent, false)
end
