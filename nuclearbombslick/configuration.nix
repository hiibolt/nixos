# `nuclearbombslick` - MacBook Air M2 13" (Mac14,2 / J413) on Asahi Linux
#
# Ported from `nuclearbombconsole`. Apple Silicon support (Asahi kernel,
# m1n1 + U-Boot boot chain, peripheral firmware, speaker-safe audio) comes
# from the `apple-silicon` flake input (nix-community/nixos-apple-silicon).
#
# Not available on Asahi for this Mac (yet): Touch ID, and external
# displays over USB-C (DP Alt Mode is still WIP upstream).

{ config, lib, pkgs, ... }:
{
    imports = [
        # Hardware (generated during install - see the README)
        ./hardware-configuration.nix

        # Common (users, shell, kanata, system defaults)
        ../common.nix
    ];

    # Pass this host's own (already nixos-unstable) package set as
    # `unstable-pkgs`, so `common.nix` doesn't pull in a second nixpkgs.
    _module.args.unstable-pkgs = pkgs;

    # ---- Apple Silicon ----
    hardware.asahi.enable = true;

    # Peripheral firmware (Wi-Fi, webcam, ...) is extracted from the ESP at
    # boot; that's the module's default and keeps up with "Rebuild vendor
    # firmware package" runs of the Asahi installer. Don't set
    # `hardware.asahi.peripheralFirmwareDirectory`.

    # Hardware video decode through VA-API is still experimental upstream;
    # flip this on to try it.
    # hardware.asahi.avd.vaapi-support = true;

    # Only if ` and < (or ~ and >) come out swapped on this keyboard
    # boot.extraModprobeConfig = ''
    #     options hid_apple iso_layout=0
    # '';

    # ---- Boot ----
    # systemd-boot on the ESP the Asahi installer created for this OS; it
    # also installs m1n1/boot.bin there on every rebuild. U-Boot has no EFI
    # variables, so `canTouchEfiVariables` must stay false (the module
    # forces it anyway).
    boot.loader.systemd-boot.enable = true;
    boot.loader.efi.canTouchEfiVariables = false;

    # That ESP is small (~500 MB) and systemd-boot keeps a kernel + initrd
    # per distinct generation on it
    boot.loader.systemd-boot.configurationLimit = 5;

    # Experimental kernel stack: keep a longer rollback window than the
    # 5 days `common.nix` uses on the x86 machines
    nix.gc.options = lib.mkForce "--delete-older-than 21d";

    # No swap partition on this layout; compressed RAM swap instead
    zramSwap.enable = true;

    # ---- Desktop: Hyprland ----
    hardware.graphics.enable = true;
    programs.hyprland.enable = true;
    services.displayManager.sddm = {
        enable = true;
        wayland.enable = true;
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
        ln -sf /etc/hypr/hyprpaper.conf "$dir/hyprpaper.conf"
        dir="/home/hiibolt/.config/waybar"
        mkdir -p "$dir"
        ln -sf /etc/hypr/waybar-config.json "$dir/config"
        ln -sf /etc/hypr/waybar-style.css "$dir/style.css"
        dir="/home/hiibolt/.config/mako"
        mkdir -p "$dir"
        ln -sf /etc/hypr/mako-config "$dir/config"
    '';

    # Config files managed via /etc
    environment.etc."hypr/hyprland.conf".source = ./hyprland.conf;
    environment.etc."hypr/wallpaper.jpg".source = ./wallpaper.jpg;
    environment.etc."hypr/hyprpaper.conf".text = ''
        preload = /etc/hypr/wallpaper.jpg
        wallpaper = ,/etc/hypr/wallpaper.jpg
        splash = false
    '';
    environment.etc."hypr/waybar-config.json".source = ./waybar-config.json;
    environment.etc."hypr/waybar-style.css".source = ./waybar-style.css;
    environment.etc."hypr/mako-config".source = ./mako-config;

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

    # ---- System ----
    networking = {
        hostName = "nuclearbombslick";
        networkmanager.enable = true;
        # Recommended by nixos-apple-silicon: wpa_supplicant lacks WPA3 on
        # the Broadcom Wi-Fi chips in these Macs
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

    # Docker. The Asahi kernel uses 16K pages: images whose binaries assume
    # 4K pages (some jemalloc builds) can crash on it.
    virtualisation.docker.enable = true;

    # Sound: the Apple Silicon module sets up PipeWire, WirePlumber, the
    # asahi-audio DSP and speakersafetyd (speaker protection). Don't replace
    # its PipeWire config; this just restates the parts we rely on.
    # (No `alsa.support32Bit` - that's x86_64-only.)
    services.pulseaudio.enable = false;
    security.rtkit.enable = true;
    services.pipewire = {
        enable = true;
        alsa.enable = true;
        pulse.enable = true;
    };

    # Enable `nix-ld`
    programs.nix-ld.enable = true;

    # System Packages
    environment.systemPackages = with pkgs; [
        # Basic Development
        vim
        wget

        # Web Browsing (google-chrome is x86_64-only on Linux)
        librewolf
        chromium

        # Cursor
        bibata-cursors

        # Hyprland ecosystem
        wofi
        waybar
        mako
        hyprpaper
        hyprlock
        grim
        slurp
        wl-clipboard
        nemo
        brightnessctl
        playerctl
        networkmanagerapplet
        pavucontrol
    ];

    # Set to the NixOS release you install with, then never change it
    # (nixos-generate-config prints the right value)
    system.stateVersion = "26.05";
}
