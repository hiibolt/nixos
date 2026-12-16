{
    config,
    lib,
    pkgs,
    inputs,
    unstable-pkgs,
    claude-code-nix,
    enable_vscode ? true,
    keyboard ? { device = ""; },
    ...
}:
    let
        primary_users = [ "hiibolt" ];

        # Some packages and tweaks only exist (or only make sense) on x86_64
        isx86 = pkgs.stdenv.hostPlatform.isx86_64;

        # Kanata keyboard remapping
        #
        # Either pin a device (`keyboard.device = "by-path/..."`), or set
        # `keyboard.autodetect = true` to let kanata grab every keyboard
        # (used on Apple Silicon, where the internal keyboard's path isn't
        # known until first boot).
        keyboardDevice = keyboard.device or "";
        hasKeyboard = keyboardDevice != "" || (keyboard.autodetect or false);
        # On Apple keyboards the physical order right of space is Cmd then
        # Opt, so KEY_RIGHTMETA is in the ralt-position on a PC and vice
        # versa. Hosts with `keyboard.swapRight = true` get a semimak bottom
        # row that maps rmet->rshift (and ralt->rmet), preserving "the key
        # right of space acts as Shift" on Mac hardware.
        swapRight = keyboard.swapRight or false;
        semimakBottomRow =
            if swapRight
            then "lctl lmet lalt           spc            rmet rshift rctl"
            else "lctl lmet lalt           spc            rshift rmet rctl";
        kanataConfig = ''
            (defcfg
            ${lib.optionalString (keyboardDevice != "") "linux-dev /dev/input/${keyboardDevice}"}
            )

            (defsrc
            grv  1    2    3    4    5    6    7    8    9    0    -    =    bspc
            tab  q    w    e    r    t    y    u    i    o    p    [    ]    \
            caps a    s    d    f    g    h    j    k    l    ;    '    ret
            lsft z    x    c    v    b    n    m    ,    .    /    rsft
            lctl lmet lalt           spc            ralt rmet rctl
            )

            (deflayer semimak
            grv  XX  XX    [    ]   XX   XX   XX   XX   XX    -    =    (layer-switch qwerty)    bspc
            tab  f    l    h    v    z    XX    q    w    u    o    y    @scd    ;
            caps  s    r    n    t    k    XX    c    d    e    a    i    ret
            x      '    b    m    j    XX   XX    p    g    ,    .    rsft
            ${semimakBottomRow}
            )
            (defalias
            scd  (layer-toggle secondlayer)
            )
            (deflayer secondlayer
            _    _    _    _    _    _    _    _    _    _    _    _    _    _
            _    1    2    3    4    f3    _    S-f5    f5   up   C-S-f9    _    _    _
            _    5    6    7    8    esc    _    f9    left    down    rght    _    _
            _    \    /    9    0    _    _    C-grv    _    _    _    _
            _    _    _              _              _    _    _
            )

            (deflayer qwerty
            grv  1    2    3    4    5    6    7    8    9    0    - (layer-switch semimak)        bspc
            tab  q    w    e    r    t    y    u    i    o    p    [    ]    \
            caps a    s    d    f    g    h    j    k    l    ;    '    ret
            lsft z    x    c    v    b    n    m    ,    .    /    rsft
            lctl lmet lalt           spc            ralt rmet rctl
            )
        '';
        kanataFile = pkgs.writeText "semimak-kbd" kanataConfig;
    in
    {
        # Set your time zone.
        time.timeZone = "America/Chicago";

        # Add system fonts
        fonts.packages = [
            pkgs.nerd-fonts.mononoki
            pkgs.nerd-fonts.symbols-only
        ];

        # Select internationalisation properties.
        i18n = {
            defaultLocale = "en_US.UTF-8";
            extraLocaleSettings = {
            LC_ADDRESS = "en_US.UTF-8";
            LC_IDENTIFICATION = "en_US.UTF-8";
            LC_MEASUREMENT = "en_US.UTF-8";
            LC_MONETARY = "en_US.UTF-8";
            LC_NAME = "en_US.UTF-8";
            LC_NUMERIC = "en_US.UTF-8";
            LC_PAPER = "en_US.UTF-8";
            LC_TELEPHONE = "en_US.UTF-8";
            LC_TIME = "en_US.UTF-8";
            };
        };

        # Allow unfree packages and enable Nix Flakes
        nixpkgs.config.allowUnfree = true;
        nix.settings.experimental-features = [ "nix-command" "flakes" ];

        # Tailscale + SSH
        services.openssh.enable = true;
        services.tailscale = {
            enable = true;
            package = unstable-pkgs.tailscale;
        };

        # Disable NVME Write Cache, additional NVME utils
        #  (x86 only - Apple Silicon's NVMe controller is not a standard one)
        services.udev.extraRules =
            lib.optionalString isx86 ''
            ACTION=="add", KERNEL=="nvme*", RUN+="${pkgs.nvme-cli}/bin/nvme set-feature -f 6 -V 0 %N"
            ''
            + lib.optionalString hasKeyboard ''
            KERNEL=="uinput", MODE="0660", GROUP="uinput", OPTIONS+="static_node=uinput"
            '';

        environment.systemPackages = with pkgs; [
            nvme-cli
            mdadm

            # Shell
            kitty

            # Zsh plugins
            zsh-powerlevel10k
            zsh-autosuggestions
            zsh-syntax-highlighting
        ] ++ lib.optionals hasKeyboard [
            kanata
        ];

        environment.shells = with pkgs; [ zsh ];

        # Automatically clean the Nix store
        nix.settings.auto-optimise-store = true;

        # Automate garbage collection for old generations
        nix.gc = {
            automatic = true;
            dates = "weekly";
            options = "--delete-older-than 5d";
        };

        # Groups
        users.groups = {
            docker.members = primary_users;
            nix-editor.members = primary_users;
            libvirtd.members = primary_users;
            uinput.members = primary_users;
            input.members = primary_users;
        };

        # Root user
        users.users.root.initialPassword = "1234";

        # Insecure packages and overlays
        nixpkgs.config.permittedInsecurePackages = [
            "electron-27.3.11"
        ];
        nixpkgs.overlays = [ inputs.rust-overlay.overlays.default ];

        # Create our primary user (`hiibolt`)
        users.users.hiibolt = {
            isNormalUser = true;
            description = "hiibolt";
            initialPassword = "1234";
            extraGroups = [ "wheel" "docker" "vboxusers" ];
            packages = with pkgs; [
            # Development
            gh
            git
            postman
            skopeo
            racket
            jq

            # Kubernetes
            argocd
            kubernetes-helm
            kubectl
            talosctl
            yq-go
            inputs.kdiff.defaultPackage.${pkgs.stdenv.hostPlatform.system}

            # System Utilities
            fastfetch
            lsof
            sysstat
            nmap
            dnsutils
            inetutils
            tcpdump
            ethtool
            mtr
            droidcam
            caligula
            exiftool
            unzip
            libsecret
            libglvnd

            # Dev Environment
            claude-code-nix.packages.${pkgs.stdenv.hostPlatform.system}.claude-code
            (unstable-pkgs.code-cursor.override { commandLineArgs = "--password-store=gnome-libsecret"; })
            unstable-pkgs.cursor-cli
            dconf
            rustup
            gcc
            pkg-config
            openssl.dev
            clang
            cmake
            mpi
            bun
            nodejs
            pest-ide-tools

            # Neovim extras
            code-minimap
            unstable-pkgs.rust-analyzer

            # Games / Media
            (unstable-pkgs.prismlauncher.override {
                jdks = with pkgs; [
                temurin-bin-21
                temurin-bin-17
                (zulu8.override { gtkSupport = false; })
                ];
            })
            ] ++ lib.optionals isx86 [
            # x86_64-only (prebuilt binaries / Windows emulation)
            winbox4
            wineWow64Packages.stable
            winetricks
            unstable-pkgs.osu-lazer-bin
            ] ++ lib.optionals (!isx86) [
            # Source-built osu! (osu-lazer-bin is x86_64-only)
            unstable-pkgs.osu-lazer
            ] ++ lib.optionals enable_vscode [
            # Web & Office
            librewolf
            (pkgs.wrapOBS {
                plugins = with pkgs.obs-studio-plugins; [
                obs-backgroundremoval
                obs-composite-blur
                droidcam-obs
                ];
            })

            # Note-taking
            anki
            ] ++ lib.optionals (enable_vscode && isx86) [
            # x86_64-only (no aarch64-linux builds upstream)
            zoom-us
            ] ++ lib.optionals (enable_vscode && !isx86) [
            # `zoom-us` has no aarch64-linux build; wrap the Zoom web client
            # (requires a Chromium-based browser providing `google-chrome-stable`)
            (pkgs.makeDesktopItem {
                name = "zoom-web";
                desktopName = "Zoom";
                comment = "Zoom web client";
                exec = "google-chrome-stable --app=https://app.zoom.us/wc %U";
                icon = "Zoom";
                categories = [ "Network" "VideoConference" ];
            })
            ];
        };

        # Shell configuration
        programs.zsh = {
            enable = true;
            autosuggestions.enable = true;
            syntaxHighlighting.enable = true;
            shellAliases = {
            # Claude Code
            cc = "claude";
            code = "cursor";

            # `uv`
            ur = "uv run mypy src && uv run src/main.py";

            # Kanata
            ka = "systemctl start kanata.service";
            kd = "systemctl stop kanata.service";

            # Fastfetch
            ff = "fastfetch";

            # Kubernetes
            k = "kubectl";
            kgp = "kubectl get pods";
            kgpa = "kubectl get pods --all-namespaces";
            kgd = "kubectl get deployments";
            kgs = "kubectl get services";
            kgn = "kubectl get nodes";
            kgns = "kubectl get namespaces";
            kdp = "kubectl describe pod";
            kdd = "kubectl describe deployment";
            kds = "kubectl describe service";
            kdn = "kubectl describe node";
            kdelp = "kubectl delete pod";
            kdeld = "kubectl delete deployment";
            kdels = "kubectl delete service";
            kl = "kubectl logs";
            klf = "kubectl logs -f";
            ksc = "kubectl config set-context --current --namespace";
            kex = "kubectl exec -it";
            ktop = "kubectl top nodes";
            ktopp = "kubectl top pods";

            # Talos
            t = "talosctl";
            tap = "talosctl apply-config";

            # NixOS
            rb-s = "sudo nixos-rebuild switch --flake /etc/nixos#$(hostname) --show-trace";
            rb-b = "sudo nixos-rebuild boot --flake /etc/nixos#$(hostname) --show-trace";
            };
            interactiveShellInit = ''
            # Auto-start tmux in Kitty
            if [[ "$TERM" == "xterm-kitty" ]] && [[ -z "$TMUX" ]]; then
                exec tmux new-session
            fi

            # Powerlevel10k
            source ${pkgs.zsh-powerlevel10k}/share/zsh-powerlevel10k/powerlevel10k.zsh-theme
            [[ -f ~/.p10k.zsh ]] && source ~/.p10k.zsh

            # PATH
            export PATH="$HOME/.cargo/bin:$HOME/.bun/bin:$PATH"

            # Direnv
            eval "$(direnv hook zsh)"

            # Completions
            source <(kubectl completion zsh)
            source <(talosctl completion zsh)

            # Word navigation
            bindkey '^[[1;5D' backward-word   # Ctrl+Left
            bindkey '^[[1;5C' forward-word    # Ctrl+Right

            # Boilerplate function
            boilerplate() {
                if [[ "$1" == "-L" || "$1" == "--list" ]]; then
                git clone -q https://github.com/boltr6/nix-templates
                echo "Available boilerplates:"
                ls "$PWD/nix-templates"
                rm -rf nix-templates
                else
                git clone -q https://github.com/boltr6/nix-templates
                echo "Grabbing the following files:"
                ls -A "$PWD/nix-templates/$1"
                mv -n "$PWD/nix-templates/$1/"* "$PWD/nix-templates/$1/".* "$PWD" 2>/dev/null
                rm -rf nix-templates
                echo "Done"
                fi
            }

            '';
        };

        users.defaultUserShell = pkgs.zsh;

        programs.tmux = {
            enable = true;
            extraConfig = ''
            set -g mouse on
            setw -g xterm-keys on
            set -g destroy-unattached on
            set -g set-clipboard on

            set -g status-position bottom
            set -g status-style 'bg=#1f140b fg=#f5e9d9'
            set -g status-left ' ✿ #S  '
            set -g status-left-length 24
            set -g status-left-style 'fg=#d4914a bold'
            set -g status-right '%I:%M %p   %a %b %-d '
            set -g status-right-length 40
            set -g status-right-style 'fg=#c8b8a4'
            set -g window-status-format ' #I·#W '
            set -g window-status-style 'fg=#8a6f5a'
            set -g window-status-current-format ' #I·#W '
            set -g window-status-current-style 'fg=#e8b06b bold'
            set -g pane-border-style 'fg=#3d2a1c'
            set -g pane-active-border-style 'fg=#d4914a'
            set -g message-style 'bg=#3d2a1c fg=#e8b06b'
            set -g message-command-style 'bg=#3d2a1c fg=#e8b06b'
            set -g mode-style 'bg=#d4914a fg=#1f140b'
            set -g copy-mode-match-style 'bg=#d4914a fg=#1f140b'
            set -g copy-mode-current-match-style 'bg=#e8b06b fg=#1f140b'
            set -g clock-mode-colour '#d4914a'
            set -g display-panes-colour '#8a6f5a'
            set -g display-panes-active-colour '#d4914a'

            bind -T copy-mode MouseDragEnd1Pane send-keys -X copy-pipe-and-cancel 'wl-copy'
            bind J run-shell "for i in $(tmux list-windows -F '#{window_index}' | grep -v $(tmux display -p '#{window_index}')); do tmux join-pane -s :\$i -h; done; tmux select-layout tiled"
            '';
        };

        programs.direnv = {
            enable = true;
            silent = true;
        };

        environment.etc."gitconfig".text = ''
            [user]
            name = hiibolt
            email = me@hiibolt.com
        '';

        environment.etc."cursor/settings.json".source = ./cursor-settings.json;

        system.userActivationScripts.cursor-config.text = ''
            dir="/home/hiibolt/.config/Cursor/User"
            mkdir -p "$dir"
            install -m 644 /etc/cursor/settings.json "$dir/settings.json"
        '';

        # Kanata keyboard remapping (conditional)
        hardware.uinput.enable = hasKeyboard;
    } // lib.optionalAttrs hasKeyboard {
        systemd.services.kanata = {
            path = [ pkgs.kanata ];
            wantedBy = [ "multi-user.target" ];
            script = ''kanata -c ${kanataFile}'';
            enable = true;
        };
    }
