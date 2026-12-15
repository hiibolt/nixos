{ pkgs, ... }:
    let
        user = "hiibolt";
        clientId = "1484970925475627219";

        presence = pkgs.writers.writePython3Bin "tmux-discord-presence" { }
            (builtins.readFile ./tmux-presence.py);
    in
{
    systemd.user.services.tmux-discord-presence = {
        description = "Discord rich presence for tmux";
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        unitConfig.ConditionUser = user;
        path = [ pkgs.tmux ];
        environment = {
            TMUX_PRESENCE_CLIENT_ID = clientId;
            TMUX_TMPDIR = "%t";
        };
        serviceConfig = {
            ExecStart = "${presence}/bin/tmux-discord-presence";
            Restart = "always";
            RestartSec = 10;
        };
    };
}
