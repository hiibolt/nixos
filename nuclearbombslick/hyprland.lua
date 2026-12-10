-- Declarative port of hyprland.conf for Hyprland 0.57+ (lua-only).
-- Mirrors nuclearbombconsole's hyprland.conf; the eDP-1 monitor line
-- is the one Retina-scaling addition for this MacBook.

-- Monitors
hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = 1.333333 })
hl.monitor({ output = "",      mode = "preferred", position = "auto", scale = 1 })

-- Autostart
hl.on("hyprland.start", function()
    hl.exec_cmd("waybar")
    hl.exec_cmd("mako")
    hl.exec_cmd("swaybg -o eDP-1 -i /etc/hypr/wallpaper.jpg -m fill")
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")
    hl.exec_cmd("nm-applet --indicator")
end)

-- Environment
hl.env("XCURSOR_SIZE", "28")
hl.env("XCURSOR_THEME", "Bibata-Modern-Amber")
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Amber")
hl.env("HYPRCURSOR_SIZE", "28")
hl.env("QT_QPA_PLATFORMTHEME", "qt5ct")
hl.env("GTK_THEME", "adw-gtk3-dark")

-- Input
hl.config({
    input = {
        kb_layout = "us",
        follow_mouse = 1,
        sensitivity = 0,
        accel_profile = "adaptive",
        touchpad = {
            natural_scroll = true,
            tap_to_click = true,
            clickfinger_behavior = true,
            drag_lock = false,
            tap_and_drag = true,
            disable_while_typing = false,
            scroll_factor = 0.03,
        },
    },
})

hl.device({
    name = "apple-mtp-multi-touch",
    accel_profile = "custom 1.0 0.03 0.1 0.25 0.5 0.85 1.1 1.4 1.7",
})

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

-- Appearance
hl.config({
    general = {
        gaps_in = 4,
        gaps_out = 8,
        border_size = 2,
        col = {
            active_border = { colors = { "rgba(d4914aee)", "rgba(a8c8e8ee)" }, angle = 45 },
            inactive_border = "rgba(3d2a1caa)",
        },
        layout = "dwindle",
    },
    decoration = {
        rounding = 10,
        active_opacity = 0.95,
        inactive_opacity = 0.88,
        fullscreen_opacity = 1.0,
        blur = {
            enabled = false,
            size = 6,
            passes = 3,
            new_optimizations = true,
            xray = false,
        },
        shadow = {
            enabled = true,
            range = 14,
            render_power = 3,
            color = "rgba(15100aee)",
        },
    },
    animations = { enabled = true },
    dwindle = { preserve_split = true },
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo = true,
    },
    debug = {
        vfr = false,
    },
})

-- Animations (bezier + per-leaf overrides matching old .conf)
hl.curve("snappy", { type = "bezier", points = { {0.05, 0.9}, {0.1, 1.05} } })
hl.animation({ leaf = "windows",    enabled = false })
hl.animation({ leaf = "windowsOut", enabled = false })
hl.animation({ leaf = "fade",       enabled = true, speed = 4, bezier = "snappy" })
hl.animation({ leaf = "workspaces", enabled = false })

-- Keybinds
local mod = "SUPER"

hl.bind(mod .. " + T",         hl.dsp.exec_cmd("kitty"))
hl.bind(mod .. " + space",     hl.dsp.exec_cmd("wofi --show drun"))
hl.bind(mod .. " + Q",         hl.dsp.window.close())
hl.bind(mod .. " + SHIFT + Escape", hl.dsp.exit())
hl.bind(mod .. " + E",         hl.dsp.exec_cmd("nemo"))
hl.bind(mod .. " + F",         hl.dsp.window.fullscreen())
hl.bind(mod .. " + SHIFT + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + P",         hl.dsp.window.pseudo())
hl.bind(mod .. " + S",         hl.dsp.layout("togglesplit"))
hl.bind(mod .. " + L",         hl.dsp.exec_cmd("google-chrome-stable"))
hl.bind(mod .. " + V",         hl.dsp.exec_cmd("vesktop"))
hl.bind(mod .. " + SHIFT + L",         hl.dsp.exec_cmd("hyprlock"))
hl.bind(mod .. " + SHIFT + BackSpace", hl.dsp.exec_cmd("wlogout"))

-- Screenshots (MacBook keyboard has no Print key; region on SUPER+SHIFT+S)
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd([[mkdir -p ~/Pictures && f=~/Pictures/$(date +%Y%m%d_%H%M%S).png && grim -g "$(slurp)" $f && wl-copy < $f]]))

-- Volume / brightness
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"), { repeating = true, locked = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { repeating = true, locked = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set 5%+"), { repeating = true, locked = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"), { repeating = true, locked = true })

-- Media
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

-- Focus
hl.bind(mod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mod .. " + down",  hl.dsp.focus({ direction = "down" }))

-- Workspaces + move to workspace
local shifted_num = { "exclam", "at", "numbersign", "dollar", "percent", "asciicircum", "ampersand", "asterisk", "parenleft" }
for i = 1, 9 do
    hl.bind(mod .. " + " .. i,                      hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. shifted_num[i], hl.dsp.window.move({ workspace = i }))
end

-- Mouse
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Window rules
-- `hl.window_rule`'s `opacity` field takes the raw .conf-style string
-- (e.g. "1.0 override"), not a number.
hl.window_rule({ match = { class = "^(Google-chrome)$" },         opacity = "1.0 override" })
hl.window_rule({ match = { class = "^(com.obsproject.Studio)$" }, opacity = "1.0 override" })
