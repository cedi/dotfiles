-- Appearance: init.lua can't set it yet (rex.set only covers resume rules), so it
-- lives in Rex.app's settings. To match cmux/ghostty (.config/ghostty/config),
-- with Settings > General > Remote Control on, run once per machine:
--   rex -C <client> do client.theme.import path=$HOME/.config/rex/themes/catppuccin-macchiato  # dark
--   rex -C <client> do client.theme.import path=$HOME/.config/rex/themes/catppuccin-latte      # light
--   rex -C <client> do client.setting.terminal.typography.font value="FiraCode Nerd Font"
--   rex -C <client> do client.setting.terminal.colors.palette value=false   # keep exact RGB colors
--   rex -C <client> do client.setting.terminal.colors.contrast value=false  # no contrast shifting
-- The theme files are Ghostty's own copies. The non-Mono Nerd Font lets icons
-- draw wider than one cell, as in ghostty.
-- Not exposed as actions, so set by hand: Settings > Interface > Advanced
-- Customization > Enable advanced customization, then in Override Window
-- Appearance turn off "Use system appearance when inactive" (no dimmed toolbar
-- when Rex isn't focused). Window transparency and Background blur there match
-- ghostty's background-opacity = 0.9 and background-blur.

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
