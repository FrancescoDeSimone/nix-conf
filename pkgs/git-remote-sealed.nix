{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:
rustPlatform.buildRustPackage {
  pname = "git-remote-sealed";
  version = "0.4.0";

  src = fetchFromGitHub {
    owner = "hibariya";
    repo = "git-remote-sealed";
    rev = "a7231c74667b83d5c7c38111d97f1c462bfb035e";
    hash = "sha256-oZucEvA4/MyAhqNS+M7XgRNy/Z0ziQ6ro82LfLIrZSA=";
  };

  cargoHash = "sha256-59QrP/Mk4ozVijlCou1rdquoBigExWwnYn+L2eBm8fQ=";

  doCheck = false;

  meta = {
    description = "An end-to-end encrypted git remote";
    homepage = "https://github.com/hibariya/git-remote-sealed";
    license = lib.licenses.mit;
    mainProgram = "git-remote-sealed";
    platforms = lib.platforms.unix;
  };
}
