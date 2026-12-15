{ config, lib, pkgs, ... }:
{
    imports = [
        # Hardware
        ./hardware-configuration.nix

        # Common (users, shell, kanata, system defaults)
        ../common.nix

        ./lib/downloads-reaper.nix
        ./lib/tmux-presence.nix
    ];

    _module.args.unstable-pkgs = pkgs;

    hardware.asahi.enable = true;

    boot.loader.systemd-boot.enable = true;
    boot.loader.efi.canTouchEfiVariables = false;
    boot.loader.systemd-boot.configurationLimit = 5;

    nix.gc.options = lib.mkForce "--delete-older-than 21d";

    zramSwap.enable = true;

    # Hyprland
    hardware.graphics.enable = true;
    programs.hyprland.enable = true;
    services.displayManager.sddm = {
        enable = true;
        wayland.enable = true;
        theme = "cozy-cafe";
        package = pkgs.kdePackages.sddm;
        extraPackages = with pkgs.kdePackages; [ qtsvg qtmultimedia qtvirtualkeyboard ];
    };

    # GNOME Keyring (persists NetworkManager credentials across reboots)
    services.gnome.gnome-keyring.enable = true;
    security.pam.services.sddm.enableGnomeKeyring = true;
    security.pam.services.login.enableGnomeKeyring = true;

    # Deploy Hyprland configs to hiibolt's home
    system.userActivationScripts.hyprland-config.text = ''
        dir="/home/hiibolt/.config/hypr"
        mkdir -p "$dir"
        ln -sf /etc/hypr/hyprland.conf "$dir/hyprland.conf"
        ln -sf /etc/hypr/hyprland.lua  "$dir/hyprland.lua"
        dir="/home/hiibolt/.config/waybar"
        mkdir -p "$dir"
        ln -sf /etc/hypr/waybar-config.json "$dir/config"
        ln -sf /etc/hypr/waybar-style.css "$dir/style.css"
        dir="/home/hiibolt/.config/mako"
        mkdir -p "$dir"
        ln -sf /etc/hypr/mako-config "$dir/config"
        dir="/home/hiibolt/.config/kitty"
        mkdir -p "$dir"
        ln -sf /etc/hypr/kitty.conf "$dir/kitty.conf"
        dir="/home/hiibolt/.config/hypr"
        ln -sf /etc/hypr/hyprlock.conf "$dir/hyprlock.conf"
        dir="/home/hiibolt/.config/wlogout"
        mkdir -p "$dir"
        ln -sf /etc/hypr/wlogout-layout "$dir/layout"
        ln -sf /etc/hypr/wlogout-style.css "$dir/style.css"
        for v in 3.0 4.0; do
            dir="/home/hiibolt/.config/gtk-$v"
            mkdir -p "$dir"
            ln -sf /etc/hypr/gtk-settings.ini "$dir/settings.ini"
        done
        mkdir -p /home/hiibolt/.local/share/icons
        ln -sfn /etc/hypr/firefly-icons /home/hiibolt/.local/share/icons/Firefly
        ln -sfn /etc/hypr/firefly-icons/hicolor-override /home/hiibolt/.local/share/icons/hicolor
        dir="/home/hiibolt/.config/wofi"
        mkdir -p "$dir"
        ln -sf /etc/hypr/wofi/askpass.conf "$dir/askpass.conf"
        ln -sf /etc/hypr/wofi/askpass.css "$dir/askpass.css"
        mkdir -p /home/hiibolt/.local/bin
        ln -sf /etc/hypr/wofi/askpass /home/hiibolt/.local/bin/wofi-askpass
        mkdir -p /home/hiibolt/Pictures
    '';

    # Config files managed via /etc
    environment.etc."hypr/hyprland.conf".source = ./hyprland.conf;
    environment.etc."hypr/hyprland.lua".source  = ./hyprland.lua;
    environment.etc."hypr/wallpaper.jpg".source = ./backgrounds/macOS-Big-Sur-Dynamic_7.jpg;
    environment.etc."hypr/waybar-config.json".source = ./waybar-config.json;
    environment.etc."hypr/waybar-style.css".source = ./waybar-style.css;
    environment.etc."hypr/mako-config".source = ./mako-config;
    environment.etc."hypr/kitty.conf".source = ./kitty.conf;
    environment.etc."hypr/hyprlock.conf".source = ./hyprlock.conf;
    environment.etc."hypr/wlogout-layout".source = ./wlogout-layout;
    environment.etc."hypr/wlogout-style.css".source = ./wlogout-style.css;
    environment.etc."hypr/gtk-settings.ini".source = ./gtk-settings.ini;
    environment.etc."hypr/firefly-icons".source = ./firefly-icons;
    environment.etc."hypr/wofi/askpass.conf".source = ./wofi/askpass.conf;
    environment.etc."hypr/wofi/askpass.css".source = ./wofi/askpass.css;
    environment.etc."hypr/wofi/askpass" = {
        source = ./wofi/askpass;
        mode = "0755";
    };

    # XDG portal for screen sharing etc.
    xdg.portal = {
        enable = true;
        extraPortals = [ pkgs.xdg-desktop-portal-hyprland ];
    };

    # `chown` `/etc/nixos` for `hiibolt`
    system.activationScripts.chown-nixos-hiibolt.text = ''
        chown -R hiibolt:nix-editor /etc/nixos
        chmod -R g+w /etc/nixos
    '';

    # Networking
    networking = {
        hostName = "nuclearbombslick";
        networkmanager.enable = true;
        networkmanager.wifi.backend = "iwd";
    };

    # Enable CUPS to print documents.
    services.printing.enable = true;
    services.avahi = {
        enable = true;
        nssmdns4 = true;
        openFirewall = true;
    };

    # Enable Bluetooth
    hardware.bluetooth.enable = true;

    # Enable Docker
    virtualisation.docker.enable = true;

    # Enable sound with pipewire.
    services.pulseaudio.enable = false;
    security.rtkit.enable = true;
    services.pipewire = {
        enable = true;
        alsa.enable = true;
        pulse.enable = true;
    };

    # Enable `nix-ld`
    programs.nix-ld.enable = true;

    programs.chromium = {
        enable = true;
        extraOpts = {
            DefaultSearchProviderEnabled = true;
            DefaultSearchProviderName = "Kagi";
            DefaultSearchProviderKeyword = "kagi";
            DefaultSearchProviderSearchURL = "https://kagi.com/search?q={searchTerms}";
            DefaultSearchProviderSuggestURL = "https://kagi.com/api/autosuggest?q={searchTerms}";
            DefaultSearchProviderIconURL = "https://kagi.com/favicon.ico";
        };
    };

    # System Packages
    environment.systemPackages = with pkgs; [
        swaybg

        # Basic Development
        vim
        wget

        # Web Browsing
        google-chrome

        # Cursor
        bibata-cursors

        adw-gtk3
        papirus-icon-theme

        (pkgs.runCommand "cozy-cafe-sddm" {
            baseTheme = catppuccin-sddm.override {
                flavor = "mocha";
                accent = "peach";
                font = "Mononoki Nerd Font";
                fontSize = "15";
                background = ./backgrounds/macOS-Big-Sur-Dynamic_7.jpg;
                loginBackground = true;
            };
        } ''
            mkdir -p $out/share/sddm/themes
            cp -r $baseTheme/share/sddm/themes/catppuccin-mocha-peach $out/share/sddm/themes/cozy-cafe
            chmod -R u+w $out/share/sddm/themes/cozy-cafe
            find $out/share/sddm/themes/cozy-cafe -type f \( -name "*.qml" -o -name "*.conf" -o -name "*.desktop" -o -name "*.svg" \) -print0 \
                | while IFS= read -r -d "" f; do
                    sed -i \
                        -e 's/#11111[Bb]/#0f0a05/g' \
                        -e 's/#181825/#1a1109/g' \
                        -e 's/#1[Ee]1[Ee]2[Ee]/#1f140b/g' \
                        -e 's/#313244/#2d1f14/g' \
                        -e 's/#45475[Aa]/#3d2a1c/g' \
                        -e 's/#585[Bb]70/#4d3a2c/g' \
                        -e 's/#6[Cc]7086/#6a5a4a/g' \
                        -e 's/#[Aa]6[Aa][Dd][Cc]8/#c8b8a4/g' \
                        -e 's/#[Cc][Dd][Dd]6[Ff]4/#f5e9d9/g' \
                        -e 's/#[Ff]38[Bb][Aa]8/#d47a7a/g' \
                        -e 's/#[Ff]5[Ee]0[Dd][Cc]/#f5e0cc/g' \
                        -e 's/#[Ff][Aa][Bb]387/#d4914a/g' \
                        "$f"
                done
            sed -i 's/Name=.*/Name=Cozy Café/' $out/share/sddm/themes/cozy-cafe/metadata.desktop
        '')

        # Hyprland ecosystem
        wofi
        waybar
        mako
        hyprpaper
        hyprlock
        wlogout
        grim
        slurp
        wl-clipboard
        nemo
        brightnessctl
        playerctl
        networkmanagerapplet
        pavucontrol
    ];

    fonts.packages = with pkgs; [
        quicksand
        nunito
    ];

    systemd.services.claude-code-autoupdate = {
        description = "Update claude-code-nix flake input and rebuild";
        path = with pkgs; [ nix nixos-rebuild git ];
        script = ''
            cd /etc/nixos
            nix flake update claude-code-nix
            nixos-rebuild switch --flake /etc/nixos#nuclearbombslick
        '';
        serviceConfig.Type = "oneshot";
    };

    systemd.timers.claude-code-autoupdate = {
        description = "Daily claude-code auto-update";
        wantedBy = [ "timers.target" ];
        timerConfig = {
            OnCalendar = "daily";
            Persistent = true;
            RandomizedDelaySec = "1h";
        };
    };

    system.stateVersion = "26.11";
}
