-- Rex config: key bindings, plus the Rex.app settings this setup expects (see
-- "App settings" below; run "Apply Dotfiles Settings" from the palette once per
-- machine).

-- Migrated from tmux (~/.tmux.conf and the files it sources).
-- tmux prefix ctrl+b starts each sequence; ctrl+b twice sends ctrl+b to the program.
rex.bind("ctrl+b>ctrl+b", "pane.send_key", { key = "ctrl+b" })

-- ~/.config/tmux/keyremap.conf:13  bind c new-window
rex.bind("ctrl+b>c", "client.tab.new")

-- keyremap.conf:16-17  bind -n S-left prev / S-right next
rex.bind("shift+left", "client.tab.previous")
rex.bind("shift+right", "client.tab.next")

-- keyremap.conf:20-21  bind -n S-C-left/right swap-window
rex.bind("ctrl+shift+left", "client.tab.move", { direction = "backward" })
rex.bind("ctrl+shift+right", "client.tab.move", { direction = "forward" })

-- keyremap.conf:25-26  bind | split-window -h / bind - split-window -v
rex.bind("ctrl+b>shift+\\", "pane.split", { direction = "right" })
rex.bind("ctrl+b>-", "pane.split", { direction = "down" })

-- keyremap.conf:31-34  bind -n M-arrows select-pane is deliberately not carried
-- over: option+left/right is word movement in the shell. Rex's built-in
-- cmd+alt+arrows focus panes, the same keys as cmux.

-- keyremap.conf:37-40  bind-key -n C-M-arrows resize-pane
rex.bind("ctrl+alt+up", "pane.resize", { direction = "up" })
rex.bind("ctrl+alt+down", "pane.resize", { direction = "down" })
rex.bind("ctrl+alt+right", "pane.resize", { direction = "right" })
rex.bind("ctrl+alt+left", "pane.resize", { direction = "left" })

-- ============================================================================
-- App settings
-- ============================================================================
-- init.lua can't declare Rex.app's settings (rex.set only covers resume rules,
-- and rex.on doesn't run in the config file), so they are listed here and
-- applied by an action: Cmd+Shift+P > "Apply Dotfiles Settings". Run it on a
-- new machine, or after changing this list. It needs Settings > General >
-- Remote Control turned on. Each entry is a client.setting.* action and its
-- value; `rex -C <client> actions` lists them all.

-- Catppuccin, as cmux/ghostty use it (.config/ghostty/config). The files in
-- themes/ are Ghostty's own copies; a missing one is imported first.
local themes = {
	{ slot = "dark", name = "catppuccin-macchiato" },
	{ slot = "light", name = "catppuccin-latte" },
}

local settings = {
	-- Terminal. The non-Mono Nerd Font lets icons draw wider than one cell, as in
	-- ghostty. palette/contrast off: draw programs' exact RGB colors (oh-my-posh).
	{ "terminal.typography.font", "FiraCode Nerd Font" },
	{ "terminal.advanced_fonts.fallback_fonts", "Fira Code, Menlo" },
	{ "terminal.advanced_fonts.ligatures", true },
	{ "terminal.advanced_fonts.smoothing", true },
	{ "terminal.colors.palette", false },
	{ "terminal.colors.contrast", false },
	{ "terminal.cursor.style", "bar" },
	{ "terminal.cursor.shaders", false },
	{ "terminal.cursor.shader", "blaze_no_trail" },
	{ "terminal.selection.copy_on_select", true },
	{ "terminal.scrolling.smooth", true },

	-- Interface: vertical tabs on the left, panes with headers.
	{ "interface.appearance.scheme", "dark" },
	{ "interface.appearance.style", "glass" },
	{ "interface.appearance.tint", false },
	{ "interface.animation.style", "snappy" },
	{ "interface.toolbar.layout", "left" },
	{ "interface.toolbar.auto_hide_toolbar", "always_show" },
	{ "interface.window.sidebar_text_size", 13 },
	{ "interface.tabs.count", 3 },
	{ "interface.tabs.color", "always" },
	{ "interface.tabs.shell_icon_theme", "default" },
	{ "interface.tab_behavior.fill", false },
	{ "interface.panes.density", "comfortable" },
	{ "interface.panes.headers", "always_show" },
	{ "interface.active_panes.active_border", true },
	{ "interface.active_panes.active_border_animation", "fade" },
	-- the opacity actions take percent (stored as 0-1)
	{ "interface.active_panes.active_border_opacity", 30 },
	{ "interface.inactive_panes.content_opacity", 100 },
	{ "interface.inactive_panes.surface_opacity", 60 },
	{ "interface.splits_focus.focus_follows_mouse", false },
	{ "interface.app_icon.show_app_icon", "dock_only" },

	-- Program activity (agents): tabs, notifications, Dock badge, sounds.
	{ "notifications.overview.position", "top_right" },
	{ "notifications.macos.terminal_notifications", true },
	{ "notifications.activity.tab_activity", true },
	{ "notifications.activity.system_notifications", true },
	{ "notifications.activity.dock_badge", true },
	{ "notifications.activity.sounds", true },
	{ "notifications.activity.status_blocked", true },
	{ "notifications.activity.status_done", true },

	{ "developer.mode.enabled", true },
}

-- Not exposed as actions in Rex 1.0.2, so set these by hand:
--   Settings > Interface: Pane material Glass.
--   Settings > Interface > Advanced Customization: Enable advanced customization on.
--   Override Window Appearance: "Use system appearance when inactive" off (the
--     toolbar doesn't dim when Rex isn't focused), Window transparency 20%,
--     Background blur 100%, brightness 0 (ghostty: background-opacity 0.9 + blur).
--   Appearance Effects: specular highlights on.
--   Quick Terminal: custom style, 70% transparency, compact panes, toolbar always
--     shown, hides on focus loss and during screen sharing.
--   Activity grouping: priority. Update channel: Preview, automatic updates on.
--   General > Remote Control on (needed for this action and for agents).
--   Let agents name sessions: `rex skill setup --session-naming`.

rex.action({
	name = "dotfiles_apply_settings",
	title = "Apply Dotfiles Settings",
	description = "Set Rex.app's themes and settings from ~/.config/rex/init.lua",
	category = "Settings",
	run = function()
		local failed = {}
		local function perform(action, args)
			local ok, err = rex.client.perform({ action = action, args = args })
			if not ok then
				failed[#failed + 1] = action .. ": " .. tostring(err)
			end
			return ok ~= nil
		end

		local dir = os.getenv("HOME") .. "/.config/rex/themes/"
		for _, t in ipairs(themes) do
			local palette = "client.setting.themes." .. t.slot .. ".palette"
			local ok = rex.client.perform({ action = palette, args = { value = t.name } })
			if not ok and perform("client.theme.import", { path = dir .. t.name }) then
				perform(palette, { value = t.name })
			end
		end
		for _, s in ipairs(settings) do
			perform("client.setting." .. s[1], { value = s[2] })
		end

		local applied = #themes + #settings - #failed
		return #failed == 0 and ("applied %d settings"):format(applied)
			or ("applied %d, failed %d:\n%s"):format(applied, #failed, table.concat(failed, "\n"))
	end,
})

-- celai answer add-on (live test of feat/rex-answer-addon, 2026-12-11).
-- Remove with `celai addons delete rex answer`, then delete these lines.
pcall(dofile, "/Users/c.specht/Library/Application Support/celai/rex/answer.lua")
rex.bind("cmd+shift+a", "celai_answer")

-- ---------------------------------------------------------------------------
-- tmux (~/.tmux.conf and the files it sources: ~/.config/tmux/basics.conf,
-- keyremap.conf, theme/cyan.block.tmuxtheme). Migration of 2026-12-12.
-- Every key keyremap.conf binds is already bound by the section above, with
-- the same action; by my decision those lines are kept as they are.
-- keyremap.conf:31-34 (bind -n M-arrows select-pane) stay out, by my decision:
-- alt+left/right keep moving by word in the shell.
-- No new bindings.

-- ---------------------------------------------------------------------------
-- Ghostty (~/.config/ghostty/config). Migration of 2026-12-12.
-- Its one keybind (line 14, option+backspace sending \x1b\x7f) sends text and
-- has no Rex counterpart. No new bindings.

-- ---------------------------------------------------------------------------
-- Alacritty (~/.config/alacritty/alacritty.toml). Migration of 2026-12-12.
-- It has no [[keyboard.bindings]] and no tabs or splits, so Rex's defaults
-- cover it. No new bindings.
