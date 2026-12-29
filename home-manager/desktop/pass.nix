{
  pkgs,
  config,
  lib,
  ...
}: let
  # git textconv driver: decrypts a *.age file to stdout so `git diff`
  # shows plaintext diffs. Git invokes it with a temp file containing the
  # encrypted blob (or the worktree file).
  age-diff = pkgs.writeShellScriptBin "age-diff" ''
    set -euo pipefail
    STORE="''${GOPASS_STORE:-$HOME/.local/share/gopass/stores/root}"
    SOCAT="${pkgs.socat}/bin/socat"
    BASE64="${pkgs.coreutils}/bin/base64"
    TIMEOUT="${pkgs.coreutils}/bin/timeout"
    GOPASS="${pkgs.unstable.gopass}/bin/gopass"

    runtime="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    sock="$runtime/gopass/gopass-age-agent.sock"
    if [[ ! -S "$sock" && -S "$HOME/.run/gopass/gopass-age-agent.sock" ]]; then
      sock="$HOME/.run/gopass/gopass-age-agent.sock"
    fi

    agent_decrypt() {
      [[ -S "$sock" ]] || return 1
      local payload resp
      payload=$("$BASE64" -w0 "$1")
      resp=$(printf 'decrypt %s\n' "$payload" | "$TIMEOUT" 10 "$SOCAT" - UNIX-CONNECT:"$sock" 2>/dev/null) || return 1
      case "$resp" in
        "OK "*) printf '%s' "''${resp#OK }" | "$BASE64" -d ;;
        *) return 1 ;;
      esac
    }

    if agent_decrypt "$1"; then
      exit 0
    fi

    # Agent missing or locked: start/unlock (pinentry prompt) and retry.
    "$GOPASS" age agent start >/dev/null 2>&1 || true
    "$GOPASS" age agent unlock >/dev/null 2>&1 || true
    if agent_decrypt "$1"; then
      exit 0
    fi

    # Last resort: treat the argument as a store path and use gopass show.
    target="$1"
    if [[ ! -e "$target" ]]; then
      target="$STORE/$1"
    fi
    entry="''${target#"$STORE"/}"
    entry="''${entry%.age}"
    exec "$GOPASS" show --noparsing -- "$entry"
  '';
in {
  # gopass's age backend reads ~/.gnupg/gpg-agent.conf directly (it ignores
  # GNUPGHOME), so keep the pinentry path there even though GNUPGHOME points
  # at ~/.local/share/gnupg on this system.
  home.file.".gnupg/gpg-agent.conf".text = ''
    pinentry-program ${pkgs.pinentry-rofi}/bin/pinentry-rofi
  '';

  # Git config in XDG path: user identity, sealed remote identity, and
  # readable plaintext diffs of encrypted *.age files.
  home.file.".config/git/config".text = ''
    [user]
      name = fdesi
      email = desimonefr30@gmail.com

    [sealed]
      identity = ${config.home.homeDirectory}/.config/git-remote-sealed/identity

    [diff "age"]
      textconv = ${age-diff}/bin/age-diff
  '';

  home.packages = [
    pkgs.unstable.gopass
    pkgs.age
    pkgs.gp-tui
    pkgs.gopass-securid
    pkgs.git-remote-sealed
    age-diff
  ];

  # Manual sync only: avoid background gopass pull/push prompts for the
  # git-remote-sealed identity and SSH key.
  home.activation.gopassManualSync = lib.hm.dag.entryAfter ["writeBoundary"] ''
    run ${pkgs.unstable.gopass}/bin/gopass config core.autosync false >/dev/null 2>&1 || true
    run ${pkgs.unstable.gopass}/bin/gopass config core.autopush false >/dev/null 2>&1 || true
  '';
}
