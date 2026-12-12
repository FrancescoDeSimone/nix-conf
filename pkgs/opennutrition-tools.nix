# openNutrition tools: the repo's TypeScript migration, seed and import scripts,
# with the dev dependencies they need (tsx, drizzle-kit) and the bundled seed
# data. The app package only carries the built Next.js standalone server.
{
  lib,
  buildNpmPackage,
  nodejs_22,
  makeWrapper,
  importNpmLock,
  inputs,
}:
buildNpmPackage rec {
  pname = "opennutrition-tools";
  version = (builtins.fromJSON (builtins.readFile "${inputs.openNutrition}/package.json")).version;

  src = inputs.openNutrition;

  nodejs = nodejs_22;

  npmDeps = importNpmLock {npmRoot = src;};
  npmConfigHook = importNpmLock.npmConfigHook;

  dontNpmBuild = true;

  nativeBuildInputs = [makeWrapper];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/opennutrition-tools
    cp -r src scripts drizzle seed package.json tsconfig.json $out/lib/opennutrition-tools/
    cp -r node_modules $out/lib/opennutrition-tools/
    cp ${./opennutrition-pglite-import.ts} $out/lib/opennutrition-tools/scripts/pglite-import.ts

    mkdir -p $out/bin
    # seed.ts reads ./seed and /drizzle from its working directory.
    makeWrapper ${nodejs_22}/bin/node $out/bin/opennutrition-seed \
      --run "cd $out/lib/opennutrition-tools" \
      --add-flags "$out/lib/opennutrition-tools/node_modules/tsx/dist/cli.mjs" \
      --add-flags "$out/lib/opennutrition-tools/scripts/seed.ts" \
      --set NODE_ENV production

    makeWrapper ${nodejs_22}/bin/node $out/bin/opennutrition-pglite-import \
      --run "cd $out/lib/opennutrition-tools" \
      --add-flags "$out/lib/opennutrition-tools/node_modules/tsx/dist/cli.mjs" \
      --add-flags "$out/lib/opennutrition-tools/scripts/pglite-import.ts" \
      --set NODE_ENV production
    runHook postInstall
  '';

  meta = {
    description = "openNutrition seed and import tools";
    homepage = "https://github.com/DuarteSantos8/openNutrition";
    license = lib.licenses.agpl3Plus;
    platforms = nodejs_22.meta.platforms;
  };
}
