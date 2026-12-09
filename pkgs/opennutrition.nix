# openNutrition: Next.js 16 standalone server (nutrition tracking, passkeys,
# PGlite/Postgres). Built the way its Dockerfile builds the "app" target: npm ci,
# next build, then ship .next/standalone plus static/, public/ and the Drizzle
# migrations, which the server reads from cwd at runtime.
{
  lib,
  buildNpmPackage,
  nodejs_22,
  makeWrapper,
  importNpmLock,
  inputs,
}:
buildNpmPackage rec {
  pname = "opennutrition";
  version = (builtins.fromJSON (builtins.readFile "${inputs.openNutrition}/package.json")).version;

  src = inputs.openNutrition;

  nodejs = nodejs_22;

  npmDeps = importNpmLock {npmRoot = src;};
  npmConfigHook = importNpmLock.npmConfigHook;

  env = {
    NEXT_TELEMETRY_DISABLED = "1";
  };

  nativeBuildInputs = [makeWrapper];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/opennutrition
    cp -r .next/standalone/. $out/lib/opennutrition/
    cp -r .next/static $out/lib/opennutrition/.next/static
    cp -r public $out/lib/opennutrition/public
    # AUTO_MIGRATE reads ./drizzle from the server's working directory.
    cp -r drizzle $out/lib/opennutrition/drizzle

    mkdir -p $out/bin
    makeWrapper ${nodejs_22}/bin/node $out/bin/opennutrition \
      --run "cd $out/lib/opennutrition" \
      --add-flags "$out/lib/opennutrition/server.js" \
      --set NODE_ENV production
    runHook postInstall
  '';

  meta = {
    description = "openNutrition — self-hosted nutrition, supplement and body-weight tracker";
    homepage = "https://github.com/DuarteSantos8/openNutrition";
    license = lib.licenses.agpl3Plus;
    platforms = nodejs_22.meta.platforms;
  };
}
