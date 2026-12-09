# MediKeep backend: FastAPI + SQLAlchemy + Alembic server with OCR, PDF report
# generation, C-CDA import, and native PostgreSQL backup/restore helpers.
{
  lib,
  stdenv,
  python3,
  makeWrapper,
  poppler-utils,
  tesseract,
  postgresql_17,
  dejavu_fonts,
  noto-fonts,
  noto-fonts-cjk-sans-static,
  medikeep-frontend,
  healthrecord-bridge,
  inputs,
}: let
  pythonEnv = python3.withPackages (ps:
    with ps; [
      aiofiles
      aiohttp
      aiosqlite
      alembic
      anyio
      apprise
      apscheduler
      bcrypt
      certifi
      cffi
      charset-normalizer
      click
      colorama
      cryptography
      databases
      dnspython
      email-validator
      fastapi
      h11
      httpcore
      httptools
      httpx
      idna
      jinja2
      lxml
      mako
      markdown-it-py
      markupsafe
      matplotlib
      mdit-py-plugins
      numpy
      packaging
      pdf2image
      pdfplumber
      pillow
      psutil
      psycopg2
      pydantic
      pyjwt
      pyotp
      pytesseract
      python-dateutil
      python-dotenv
      python-json-logger
      python-multipart
      pyyaml
      reportlab
      requests
      six
      sniffio
      sqlalchemy
      starlette
      tzdata
      urllib3
      uvicorn
      watchfiles
      websockets
      yarl
      healthrecord-bridge
    ]);

  runtimePath = lib.makeBinPath [
    poppler-utils
    tesseract
    postgresql_17
  ];

  dejavuDir = "${dejavu_fonts}/share/fonts/truetype";
  notoDir = "${noto-fonts}/share/fonts/noto";
  notoCjkDir = "${noto-fonts-cjk-sans-static}/share/fonts/opentype/noto-cjk";
in
  stdenv.mkDerivation {
    pname = "medikeep";
    version = "0.75.0";

    src = inputs.medikeep;

    nativeBuildInputs = [makeWrapper];

    dontBuild = true;

    postPatch = ''
      # Point ReportLab / matplotlib Unicode font discovery at Nix store font paths
      # instead of Debian's /usr/share/fonts.
      substituteInPlace app/services/report_fonts.py \
        --replace-fail '"/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"' '"${dejavuDir}/DejaVuSans.ttf"' \
        --replace-fail '"/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"' '"${dejavuDir}/DejaVuSans-Bold.ttf"' \
        --replace-fail '"/usr/share/fonts/truetype/dejavu/DejaVuSans-Oblique.ttf"' '"${dejavuDir}/DejaVuSans-Oblique.ttf"' \
        --replace-fail '"/usr/share/fonts/truetype/dejavu/DejaVuSans-BoldOblique.ttf"' '"${dejavuDir}/DejaVuSans-BoldOblique.ttf"' \
        --replace-fail '"/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"' '"${notoCjkDir}/NotoSansCJK-Regular.ttc"' \
        --replace-fail '"/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"' '"${notoCjkDir}/NotoSansCJK-Bold.ttc"' \
        --replace-fail '"/usr/share/fonts/noto/NotoSansThai-Regular.ttf"' '"${notoDir}/NotoSansThai.ttf"' \
        --replace-fail '"/usr/share/fonts/noto/NotoSansThai-Bold.ttf"' '"${notoDir}/NotoSansThai.ttf"'
    '';

    installPhase = ''
      runHook preInstall

      siteDir="$out/lib/medikeep"
      mkdir -p "$siteDir" "$out/bin"

      cp -r app shared alembic run.py "$siteDir/"
      ln -s ${medikeep-frontend}/share/medikeep "$siteDir/static"

      # report_translations.py looks under <project_root>/frontend/build/locales for reportPdf.json.
      mkdir -p "$siteDir/frontend/build"
      ln -s ${medikeep-frontend}/share/medikeep/locales "$siteDir/frontend/build/locales"

      find "$siteDir/app/scripts" -type f -exec sed -i 's/\r$//' {} +

      cat > "$out/bin/.medikeep-unwrapped" <<EOF
      #!${stdenv.shell}
      set -euo pipefail
      cd "$siteDir"
      log_level="\''${LOG_LEVEL:-info}"
      log_level="\''${log_level,,}"
      exec ${pythonEnv}/bin/uvicorn app.main:app \
        --host "\''${HOST:-127.0.0.1}" \
        --port "\''${PORT:-8000}" \
        --workers 1 \
        --log-level "\$log_level" \
        "\$@"
      EOF
      chmod +x "$out/bin/.medikeep-unwrapped"

      makeWrapper "$out/bin/.medikeep-unwrapped" "$out/bin/medikeep" \
        --prefix PYTHONPATH : "$siteDir" \
        --prefix PATH : "${runtimePath}" \
        --set-default STATIC_DIR "${medikeep-frontend}/share/medikeep"

      for helper in \
        "medikeep-backup:app/scripts/backup_cli.py" \
        "medikeep-restore:app/scripts/restore_cli.py" \
        "medikeep-emergency-admin:app/scripts/create_emergency_admin.py" \
        "medikeep-reset-mfa:app/scripts/reset_user_mfa.py"
      do
        binName="''${helper%%:*}"
        scriptRel="''${helper#*:}"
        makeWrapper "${pythonEnv}/bin/python" "$out/bin/$binName" \
          --add-flags "$siteDir/$scriptRel" \
          --chdir "$siteDir" \
          --prefix PYTHONPATH : "$siteDir" \
          --prefix PATH : "${runtimePath}"
      done

      runHook postInstall
    '';

    meta = {
      description = "MediKeep - self-hosted personal medical information manager";
      homepage = "https://github.com/afairgiant/MediKeep";
      license = lib.licenses.asl20;
      mainProgram = "medikeep";
      platforms = lib.platforms.linux;
    };
  }
