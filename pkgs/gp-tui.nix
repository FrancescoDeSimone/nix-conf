{
  lib,
  buildGoModule,
  fetchFromGitHub,
  makeWrapper,
  gopass,
  wl-clipboard,
}:
buildGoModule {
  pname = "gp-tui";
  version = "unstable";

  src = fetchFromGitHub {
    owner = "Samtroulcode";
    repo = "gp-tui";
    rev = "992e17d9f4cff5156d3e9a3bface91a16f2a90db";
    hash = "sha256-C03r11Sax4YMD2HHQ/pLTNjSynfkRItzWnlwFeA5Nfw=";
  };

  patches = [./gp-tui-otp.patch];

  vendorHash = "sha256-vj6i7Uc5LXnOF3Gi/GKy+FQ/I6eSyt2kKgZl8C5u2MM=";

  nativeBuildInputs = [makeWrapper];

  postInstall = ''
    if [ -e "$out/bin/gopass-tui" ]; then
      mv "$out/bin/gopass-tui" "$out/bin/gp-tui"
    fi
    wrapProgram "$out/bin/gp-tui" \
      --prefix PATH : ${lib.makeBinPath [gopass wl-clipboard]}
  '';

  meta = {
    description = "Terminal UI for gopass";
    homepage = "https://github.com/Samtroulcode/gp-tui";
    license = lib.licenses.mit;
    mainProgram = "gp-tui";
    platforms = lib.platforms.unix;
  };
}
