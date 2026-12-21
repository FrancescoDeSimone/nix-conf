{
  config,
  pkgs,
  private,
  ...
}: let
  inherit (private.nginx) domain provider;
  ddnsScript = pkgs.writeShellScript "ddns-update" ''
    set -euo pipefail

    fetch_ip() {
      local flag="$1"
      shift
      local url raw
      for url in "$@"; do
        raw="$(${pkgs.curl}/bin/curl "$flag" -fsS --max-time 10 "$url" 2>/dev/null | ${pkgs.coreutils}/bin/tr -d '[:space:]' || true)"
        if [ "$flag" = "-4" ] && [[ "$raw" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
          printf '%s\n' "$raw"
          return 0
        fi
        if [ "$flag" = "-6" ] && [[ "$raw" == *:* && "$raw" =~ ^[0-9a-fA-F:]+$ ]]; then
          printf '%s\n' "$raw"
          return 0
        fi
      done
      return 1
    }

    update_family() {
      local flag="$1"
      local rr="$2"
      shift 2

      local current_ip old_ip="" cache_file resp
      current_ip="$(fetch_ip "$flag" "$@" || true)"
      [ -n "$current_ip" ] || return 0

      cache_file="$STATE_DIRECTORY/last-$rr"
      [ -f "$cache_file" ] && old_ip="$(${pkgs.coreutils}/bin/cat "$cache_file")"
      [ "$current_ip" = "$old_ip" ] && return 0

      if resp="$(printf 'url = "https://${provider}.net/update.php?key=%s&domain=${domain}"\n' "$DDNS_KEY" \
        | ${pkgs.curl}/bin/curl "$flag" -fsS --max-time 15 -K - | ${pkgs.coreutils}/bin/tr '\n' ' ')"; then
        printf '%s\n' "$current_ip" > "$cache_file"
        printf 'ddns %s updated: %s -> %s (%s)\n' "$rr" "''${old_ip:-none}" "$current_ip" "$resp"
      else
        printf 'ddns %s update failed for %s\n' "$rr" "$current_ip" >&2
        return 1
      fi
    }

    rc=0
    update_family -4 A https://api.ipify.org https://ifconfig.me/ip || rc=1
    update_family -6 AAAA https://api6.ipify.org https://ifconfig.me/ip || rc=1
    exit "$rc"
  '';
in {
  systemd.services.ddns-update = {
    description = "Update ${provider} dynamic DNS record";
    after = ["network-online.target"];
    wants = ["network-online.target"];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = ddnsScript;
      EnvironmentFile = config.age.secrets.ddns.path;

      DynamicUser = true;
      StateDirectory = "ddns-update";
      StateDirectoryMode = "0700";
      NoNewPrivileges = true;
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      ProtectKernelTunables = true;
      ProtectKernelModules = true;
      ProtectKernelLogs = true;
      ProtectControlGroups = true;
      ProtectClock = true;
      ProtectHostname = true;
      RestrictAddressFamilies = ["AF_INET" "AF_INET6" "AF_UNIX"];
      RestrictNamespaces = true;
      RestrictRealtime = true;
      RestrictSUIDSGID = true;
      LockPersonality = true;
      CapabilityBoundingSet = "";
      AmbientCapabilities = [];
      SystemCallArchitectures = "native";
      SystemCallFilter = ["@system-service" "~@privileged"];
    };
  };

  systemd.timers.ddns-update = {
    description = "Run ${provider} dynamic DNS update every 5 minutes";
    wantedBy = ["timers.target"];
    timerConfig = {
      OnBootSec = "30s";
      OnUnitActiveSec = "5m";
      RandomizedDelaySec = "30s";
      Unit = "ddns-update.service";
    };
  };
}
