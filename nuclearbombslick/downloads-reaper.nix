{ pkgs, ... }:
    let
        user = "hiibolt";
        generations = 4;

        reaper = pkgs.writeShellApplication {
            name = "downloads-reaper";
            runtimeInputs = with pkgs; [ coreutils findutils ];
            text = ''
                set -euo pipefail

                DOWNLOADS="$HOME/Downloads"
                STATE="''${XDG_STATE_HOME:-$HOME/.local/state}/downloads-reaper"
                GENERATIONS=${toString generations}

                mkdir -p -- "$STATE"
                mkdir -p -- "$DOWNLOADS"

                # 1. Evict the oldest generation (only if it is a real directory,
                #    never a symlink — we refuse to follow out of $STATE).
                oldest="$STATE/gen-$GENERATIONS"
                if [ -d "$oldest" ] && [ ! -L "$oldest" ]; then
                    rm -rf --one-file-system -- "$oldest"
                fi

                # 2. Shift generations: gen-(N-1) -> gen-N, ..., gen-1 -> gen-2.
                i=$((GENERATIONS - 1))
                while [ "$i" -ge 1 ]; do
                    src="$STATE/gen-$i"
                    dst="$STATE/gen-$((i + 1))"
                    if [ -d "$src" ] && [ ! -L "$src" ]; then
                        if [ -e "$dst" ] || [ -L "$dst" ]; then
                            rm -rf --one-file-system -- "$dst"
                        fi
                        mv -T -- "$src" "$dst"
                    fi
                    i=$((i - 1))
                done

                # 3. Fresh gen-1, move ~/Downloads contents (not the folder) into it.
                #    Refuse to proceed if gen-1 exists as a non-directory.
                fresh="$STATE/gen-1"
                if [ -e "$fresh" ] && { [ ! -d "$fresh" ] || [ -L "$fresh" ]; }; then
                    echo "downloads-reaper: $fresh exists but is not a plain directory; aborting" >&2
                    exit 1
                fi
                mkdir -p -- "$fresh"

                find "$DOWNLOADS" -mindepth 1 -maxdepth 1 -print0 \
                    | xargs -0 -r mv -t "$fresh" --
            '';
        };
    in
{
    systemd.user.services.downloads-reaper = {
        description = "Age and evict ~/Downloads contents (5-boot FIFO)";
        wantedBy = [ "default.target" ];
        unitConfig.ConditionUser = user;
        serviceConfig = {
            Type = "oneshot";
            ExecStart = "${reaper}/bin/downloads-reaper";
        };
    };
}
