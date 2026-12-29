{pkgs, lib, host ? null, ...}: let
  hosts = ["phoenix" "gemini" "andromeda" "capricorn"];
  isHost = host != null && builtins.elem host hosts;
  personalSecret =
    if host == "phoenix"
    then ../../secrets/ssh-config-personal.age
    else ../../secrets/legacy/ssh-config-personal.age;
  workSecret = ../../secrets/ssh-config-work.age;
in
  lib.mkIf isHost {
    home.packages = [pkgs.age];

    home.file.".ssh/config".text = ''
      Include ~/.ssh/conf.d/personal
      Include ~/.ssh/conf.d/work/*

      Host *
        ForwardAgent no
    '';

    home.activation = {
      sshConfigPersonal = lib.hm.dag.entryAfter ["writeBoundary"] ''
        set -euo pipefail
        umask 077
        mkdir -p "$HOME/.ssh/conf.d"
        key="$HOME/.ssh/ansible"
        ${lib.optionalString (host == "phoenix") ''
          key="$HOME/.config/age/phoenix-agenix-pq-identity"
        ''}
        [ -f "$key" ] || key="$HOME/.ssh/id_rsa"
        tmp="$(mktemp "$HOME/.ssh/conf.d/.personal.XXXXXX")"
        ${pkgs.age}/bin/age --decrypt --identity "$key" ${personalSecret} > "$tmp" 2>/dev/null
        chmod 600 "$tmp"
        mv -f "$tmp" "$HOME/.ssh/conf.d/personal"
      '';
    } // lib.optionalAttrs (host == "phoenix") {
      sshConfigWork = lib.hm.dag.entryAfter ["writeBoundary"] ''
        set -euo pipefail
        umask 077
        export PATH="${pkgs.gzip}/bin:$PATH"
        mkdir -p "$HOME/.ssh"
        tmpdir="$(mktemp -d "$HOME/.ssh/.work.XXXXXX")"
        key="$HOME/.config/age/phoenix-agenix-pq-identity"
        ${pkgs.age}/bin/age --decrypt --identity "$key" ${workSecret} 2>/dev/null | ${pkgs.gnutar}/bin/tar -xzf - -C "$tmpdir"
        chmod 600 "$tmpdir"/*
        rm -rf "$HOME/.ssh/conf.d/work"
        mkdir -p "$HOME/.ssh/conf.d"
        mv "$tmpdir" "$HOME/.ssh/conf.d/work"
      '';
    };
  }
