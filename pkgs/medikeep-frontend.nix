# MediKeep frontend: React/Vite PWA built to static assets (build/ -> share/medikeep/).
{
  lib,
  buildNpmPackage,
  nodejs_26,
  importNpmLock,
  inputs,
}:
buildNpmPackage {
  pname = "medikeep-frontend";
  version = "0.75.0";

  # Frontend imports ../shared/data/*.json at build time (same layout as upstream Dockerfile).
  src = inputs.medikeep;
  npmRoot = "frontend";

  nodejs = nodejs_26;

  npmDeps = importNpmLock {npmRoot = inputs.medikeep + "/frontend";};
  npmConfigHook = importNpmLock.npmConfigHook;

  npmFlags = ["--ignore-scripts"];

  buildPhase = ''
    runHook preBuild
    cd frontend
    export NODE_ENV=production
    export CI=true
    export GENERATE_SOURCEMAP=false
    export VITE_API_URL=/api/v1
    export PATH="$PWD/node_modules/.bin:$PATH"
    vite build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/medikeep
    cp -r build/* $out/share/medikeep/
    runHook postInstall
  '';

  meta = {
    description = "MediKeep frontend - personal medical records PWA";
    homepage = "https://github.com/afairgiant/MediKeep";
    license = lib.licenses.asl20;
    platforms = nodejs_26.meta.platforms;
  };
}
