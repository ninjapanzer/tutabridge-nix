# SPDX-License-Identifier: GPL-3.0-or-later
# home-manager module: TutaBridge as a systemd user service.
#
# With onDemand (the default), systemd listens on the client ports and the
# first connection starts the bridge on its own ports, with a
# systemd-socket-proxyd in front of each. A proxy exits after idleTimeout
# with no connections; once both have exited, StopWhenUnneeded stops the
# bridge. Without onDemand the bridge starts with the session and listens
# on the client ports itself.
#
# The bridge reads its ports from ~/.config/tutabridge/config.toml, which
# also holds the bridge password, so this module does not write it. With
# onDemand, set imap_port and smtp_port there to bridgePorts; without it,
# leave them at the client ports. Sign in once with `tutabridge init`
# before starting the service.
self:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.tutabridge;
  exe = lib.getExe cfg.package;
  proxyd = "${pkgs.systemd}/lib/systemd/systemd-socket-proxyd";

  # A socket on the client port and the proxy it starts, for one protocol.
  proxied = name: port: bridgePort: {
    sockets."tutabridge-${name}" = {
      Unit.Description = "TutaBridge ${lib.toUpper name} on 127.0.0.1:${toString port}, starts the bridge on demand";
      Socket.ListenStream = "127.0.0.1:${toString port}";
      Install.WantedBy = [ "sockets.target" ];
    };
    services."tutabridge-${name}" = {
      Unit = {
        Description = "TutaBridge ${lib.toUpper name} proxy to 127.0.0.1:${toString bridgePort}";
        Requires = [ "tutabridge.service" ];
        After = [ "tutabridge.service" ];
      };
      Service.ExecStart = "${proxyd} --exit-idle-time=${cfg.idleTimeout} 127.0.0.1:${toString bridgePort}";
    };
  };
in
{
  options.services.tutabridge = {
    enable = lib.mkEnableOption "TutaBridge, the local IMAP/SMTP bridge for Tuta mail";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.tutabridge-cli;
      defaultText = lib.literalExpression "tutabridge-nix.packages.\${system}.tutabridge-cli";
      description = "The TutaBridge CLI to run, e.g. tutabridge-cli-rc or tutabridge-cli-nightly.";
    };

    onDemand = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Start the bridge on the first connection and stop it when idle.";
    };

    ports = {
      imap = lib.mkOption {
        type = lib.types.port;
        default = 1143;
        description = "The IMAP port mail clients connect to.";
      };
      smtp = lib.mkOption {
        type = lib.types.port;
        default = 1025;
        description = "The SMTP port mail clients connect to.";
      };
    };

    bridgePorts = {
      imap = lib.mkOption {
        type = lib.types.port;
        default = 11143;
        description = "With onDemand, the IMAP port the bridge itself listens on (imap_port in config.toml).";
      };
      smtp = lib.mkOption {
        type = lib.types.port;
        default = 11025;
        description = "With onDemand, the SMTP port the bridge itself listens on (smtp_port in config.toml).";
      };
    };

    idleTimeout = lib.mkOption {
      type = lib.types.str;
      default = "10min";
      description = "With onDemand, how long a proxy waits with no connections before it exits.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];

    systemd.user = lib.mkMerge [
      {
        # The session is in the Secret Service keychain, which needs the
        # session D-Bus a user unit already has.
        services.tutabridge = {
          Unit = {
            Description = "TutaBridge IMAP/SMTP bridge for Tuta mail";
            StopWhenUnneeded = cfg.onDemand;
          };
          Service = {
            ExecStart = "${exe} run --wait";
            # Started only counts once both ports answer, so nothing is
            # forwarded to a bridge that is still signing in.
            ExecStartPost = "${pkgs.bash}/bin/bash -c 'for i in $(seq 120); do ${exe} health >/dev/null 2>&1 && exit 0; sleep 1; done; exit 1'";
            TimeoutStartSec = 150;
            Restart = "on-failure";
          };
          Install = lib.mkIf (!cfg.onDemand) { WantedBy = [ "default.target" ]; };
        };
      }
      (lib.mkIf cfg.onDemand (proxied "imap" cfg.ports.imap cfg.bridgePorts.imap))
      (lib.mkIf cfg.onDemand (proxied "smtp" cfg.ports.smtp cfg.bridgePorts.smtp))
    ];
  };
}
