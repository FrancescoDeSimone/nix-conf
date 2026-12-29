{
  lib,
  stdenv,
  fetchFromGitHub,
  makeWrapper,
  gopass,
  rofi,
  wl-clipboard,
  wtype,
  libnotify,
  qrencode,
  coreutils,
  findutils,
  gawk,
  gnugrep,
  gnused,
  util-linuxMinimal,
  xdg-utils,
}:
stdenv.mkDerivation {
  pname = "rofi-gopass";
  version = "unstable";

  src = fetchFromGitHub {
    owner = "dermorz";
    repo = "rofi-gopass-wayland";
    rev = "db59217265570867b8d6fedbdcea7708088779bf";
    hash = "sha256-fwQK34tnOQP1DOOPEmYHogi3K0+b5lzApEjnucwJ+hk=";
  };

  nativeBuildInputs = [makeWrapper];

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 rofi-gopass "$out/bin/rofi-gopass"
    install -Dm644 config.example "$out/share/doc/rofi-gopass/config.example"
    runHook postInstall
  '';

  postFixup = ''
    patchShebangs "$out/bin"

    substituteInPlace "$out/bin/rofi-gopass" \
      --replace-fail ${lib.escapeShellArg ''gopass "$passentry"''} ${lib.escapeShellArg ''gopass show -- "$passentry"''} \
      --replace-fail ${lib.escapeShellArg ''gopass generate --clip --in-place "$@"''} ${lib.escapeShellArg ''gopass generate --clip --force "$@"''} \
      --replace-fail ${lib.escapeShellArg ''args+=("--length" "$length")''} "" \
      --replace-fail ${lib.escapeShellArg ''args+=("--lang" "$gen_lang")''} ${lib.escapeShellArg ''args+=("--xkcd-lang" "$gen_lang")''} \
      --replace-fail ${lib.escapeShellArg ''args+=("--sep" "$gen_separator")''} ${lib.escapeShellArg ''args+=("--xkcd-sep" "$gen_separator")''} \
      --replace-fail ${lib.escapeShellArg ''[ "$gen_capitalize" != "true" ] && args+=("--no-capitalize")''} ${lib.escapeShellArg ''[ "$gen_capitalize" == "true" ] && args+=("--xkcd-capitalize")''} \
      --replace-fail ${lib.escapeShellArg ''[ "$gen_number" != "true" ] && args+=("--no-numerals")''} ${lib.escapeShellArg ''[ "$gen_number" == "true" ] && args+=("--xkcd-numbers")''} \
      --replace-fail ${lib.escapeShellArg ''[ "$usesymbols" == "no" ] && args+=("-n")''} ${lib.escapeShellArg ''[ "$usesymbols" != "no" ] && args+=("--symbols")''} \
      --replace-fail ${lib.escapeShellArg ''_val="configured"''} ${lib.escapeShellArg ''_val=$(gopass otp -- "$passentry" 2>/dev/null | head -n1); [[ -n "$_val" ]] || _val="configured"''} \
      --replace-fail ${lib.escapeShellArg ''*) _copy "$field" ;;''} ${lib.escapeShellArg ''*) _copy "$field" "$passentry" ;;''} \
      --replace-fail ${lib.escapeShellArg ''OTP) _get_otp -c "$passentry" ;;''} ${lib.escapeShellArg ''OTP) otp=$(_get_otp "$passentry") && printf '%s' "$otp" | wl-copy && _notify "OTP: $otp (copied)" ;;''} \
      --replace-fail ${lib.escapeShellArg "printf '%s\\n' \"\${pass_content[@]}\" | gopass insert -m \"\${path}\" >/dev/null &"} ${lib.escapeShellArg "if printf '%s\\n' \"\${pass_content[@]}\" | gopass insert --force -- \"\${path}\" >/dev/null; then"} \
      --replace-fail ${lib.escapeShellArg "if [ $? == 0 ]; then"} "" \
      --replace-fail ${lib.escapeShellArg ''gopass rm --force "$path" &''} ${lib.escapeShellArg ''gopass rm --force -- "$path"''}

    wrapProgram "$out/bin/rofi-gopass" \
      --prefix PATH : ${lib.makeBinPath [
      gopass
      rofi
      wl-clipboard
      wtype
      libnotify
      qrencode
      coreutils
      findutils
      gawk
      gnugrep
      gnused
      util-linuxMinimal
      xdg-utils
    ]}
  '';

  meta = {
    description = "Rofi frontend for gopass on Wayland";
    homepage = "https://github.com/dermorz/rofi-gopass-wayland";
    license = lib.licenses.gpl3Plus;
    mainProgram = "rofi-gopass";
    platforms = lib.platforms.linux;
  };
}
