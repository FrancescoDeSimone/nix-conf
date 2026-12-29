{
  lib,
  stdenv,
  writeShellScript,
  writeShellScriptBin,
  inputs,
  gopass,
  age,
  openssl,
  util-linuxMinimal,
  wl-clipboard,
}:
let
  gopass-age-shim = writeShellScript "gopass-age-shim" ''
    set -euo pipefail
    mode=""
    out=""
    file=""
    while [[ $# -gt 0 ]]; do
      case "$1" in
        -d) mode="dec"; shift ;;
        -e) mode="enc"; shift ;;
        -i) shift 2 ;;
        -o) out="$2"; shift 2 ;;
        --) shift; break ;;
        -*) shift ;;
        *) file="$1"; shift ;;
      esac
    done
    prefix="''${PREFIX:-$HOME/.local/share/gopass/stores/root}"
    target="''${out:-$file}"
    entry="''${target#"$prefix"/}"
    entry="''${entry%.age}"
    case "$mode" in
      dec) exec ${gopass}/bin/gopass show --noparsing -- "$entry" ;;
      enc) exec ${gopass}/bin/gopass insert --force -- "$entry" ;;
      *) echo "gopass-age-shim: expected -d or -e" >&2; exit 1 ;;
    esac
  '';

  gopass-securid = writeShellScriptBin "gopass-securid" ''
    export PATH="${lib.makeBinPath [gopass age openssl util-linuxMinimal wl-clipboard]}:$PATH"

    die() { echo "$@" >&2; exit 1; }
    yesno() {
      local response
      read -r -p "$1 [y/N] " response || exit 1
      case "$response" in
        [yY]*) return 0 ;;
        *) exit 1 ;;
      esac
    }
    check_sneaky_paths() {
      local path
      for path in "$@"; do
        [[ $path =~ (^|/)\.\.($|/) ]] && die "Error: you've attempted to pass a sneaky path to pass. Go home."
      done
      return 0
    }
    set_age_recipients() { :; }
    set_git() { :; }
    git_add_file() { :; }
    clip() {
      local content="$1" message="''${2:-}"
      printf '%s' "$content" | wl-copy
      if [[ -n "$message" ]] && command -v notify-send >/dev/null 2>&1; then
        notify-send "pass" "$message" || true
      fi
      (sleep "$CLIP_TIME"; wl-copy --clear) >/dev/null 2>&1 &
    }

    PROGRAM=pass
    PASSAGE=1
    export PROGRAM PASSAGE
    PREFIX="$(gopass config mounts.path 2>/dev/null || true)"
    [[ -n "$PREFIX" ]] || PREFIX="$HOME/.local/share/gopass/stores/root"
    export PREFIX
    CLIP_TIME="''${CLIP_TIME:-45}"
    export CLIP_TIME
    GETOPT="$(command -v getopt)"
    export GETOPT
    IDENTITIES_FILE="$HOME/.config/gopass/age/identities"
    export IDENTITIES_FILE
    AGE="${gopass-age-shim}"
    PASSAGE_AGE="${gopass-age-shim}"
    export AGE PASSAGE_AGE
    AGE_RECIPIENT_ARGS=()

    source "${inputs.pass-securid}/securid.bash" "$@"
  '';

  pass-wrapper = writeShellScriptBin "pass" ''
    if [[ "$1" == "securid" ]]; then
      shift
      exec ${gopass-securid}/bin/gopass-securid "$@"
    fi
    exec ${gopass}/bin/gopass "$@"
  '';
in
stdenv.mkDerivation {
  pname = "gopass-securid";
  version = "1.0.0";

  dontUnpack = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin" "$out/libexec"
    ln -s ${gopass-securid}/bin/gopass-securid "$out/bin/gopass-securid"
    ln -s ${pass-wrapper}/bin/pass "$out/bin/pass"
    install -m 0755 ${gopass-age-shim} "$out/libexec/gopass-age-shim"
    runHook postInstall
  '';

  meta = {
    description = "A gopass adapter for managing RSA SecurID software tokens";
    homepage = "https://github.com/FrancescoDeSimone/pass-securid";
    license = lib.licenses.gpl3Plus;
    mainProgram = "pass";
    platforms = lib.platforms.unix;
  };
}
