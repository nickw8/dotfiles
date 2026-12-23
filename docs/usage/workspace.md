# Workspace: Rex, Sesh and task worktrees

## Upgrade and rollback

**Pins.** Sesh is pinned exactly in `dot_config/mise/config.toml.tmpl`
(`"aqua:joshmedeski/sesh" = "2.39.0"`). To upgrade, change the pin, `chezmoi apply`, then
`zsh tests/workspace/check.zsh discovery registry`. Rex auto-updates (accepted risk,
`docs/architecture/debt.md`). The last known-good build is **Rex 1.0.1 (build 2429)**.
Verify runs `rex config check` on the rendered config, so an update that breaks it shows
up there.

**Roll back the config.** chezmoi does not delete the targets of removed sources, so the
files go by hand:

```sh
git revert <sha>…          # the branch's commits
chezmoi apply
rm -r ~/.config/rex ~/.config/sesh
mise uninstall aqua:joshmedeski/sesh
```

Rex without `~/.config/rex/init.lua` falls back to its defaults. To go back to an older
Rex, reinstall the recorded build above. To pin an older Sesh instead, `mise install` the
previous pin.

**Roll back the app preferences** (only if you want Rex's defaults back; the revert stops
chezmoi writing them but leaves the values):

```sh
for k in appearance darkThemeID lightThemeID customThemes interfaceStyle \
  windowTransparencyPercent paneDensity tabStyle tabBarEdge tabIconTintMode \
  toolbarBehavior sidebarCollapsed terminalFontPointSize terminalCursorRounded \
  terminalSmoothCursorMovement terminalSmoothScrolling terminalClipboardReadAccess \
  terminalCustomSchemeLinks cursorShader cursorShadersEnabled quickTerminalStyle \
  usesAdvancedCustomization experiments.isAdvancedAppearanceEnabled activityGrouping; do
  defaults delete com.superlogical.rex "Workspace.$k"
done
for k in SUAutomaticallyUpdate SUEnableAutomaticChecks rex.agents.names-sessions \
  rex.server.automatic-restart-enabled rex.developer-mode-enabled; do
  defaults delete com.superlogical.rex "$k"
done
```

Restart Rex afterwards.

**Revert the app settings** (Rex › Settings, not in defaults):

- Integrations › "Integrate with available agents" off. This removes Rex's skill and hook
  from `~/.claude`.
- Remote Control off. Sesh's Rex backend stops working, which no longer matters.
- Notifications back to their defaults.

`zsh tests/workspace/check.zsh rollback` rehearses the file steps in a sandbox HOME.
