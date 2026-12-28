{
  lib,
  private,
  config,
  pkgs,
  nginxLib,
  ...
}: let
  qbuser = private.qb.user;
  qbpasswd = private.qb.passwd;
  telegramNotifyScript = pkgs.writeShellScript "qbittorrent-telegram-notify" ''
        set -eu

        secret_file=${config.age.secrets."telegram-qbittorrent".path}
        torrent_name="''${1:-unknown}"
        content_path="''${2:-unknown}"
        category="''${3:-}"
        torrent_id="''${4:-}"

        if [ ! -r "$secret_file" ]; then
          printf '%s\n' "qBittorrent Telegram secret is not readable: $secret_file" >&2
          exit 1
        fi

        . "$secret_file"
        : "''${BOT_TOKEN:?Missing BOT_TOKEN in $secret_file}"
        : "''${CHAT_ID:?Missing CHAT_ID in $secret_file}"

        message="qBittorrent download finished on ${config.networking.hostName}
    Name: $torrent_name
    Path: $content_path"

        if [ -n "$category" ]; then
          message="$message
    Category: $category"
        fi

        if [ -n "$torrent_id" ] && [ "$torrent_id" != "-" ]; then
          message="$message
    Torrent ID: $torrent_id"
        fi

        ${pkgs.curl}/bin/curl \
          --silent \
          --show-error \
          --fail \
          --max-time 10 \
          --retry 3 \
          --data-urlencode "chat_id=$CHAT_ID" \
          --data-urlencode "text=$message" \
          "https://api.telegram.org/bot$BOT_TOKEN/sendMessage" \
          > /dev/null
  '';

  qbOnFinishedScript = pkgs.writeShellScript "qbittorrent-on-finished" ''
    set -eu
    export PATH=${lib.makeBinPath [pkgs.curl pkgs.jq pkgs.coreutils pkgs.gnugrep pkgs.gnused]}:$PATH

    torrent_name="''${1:-unknown}"
    content_path="''${2:-unknown}"
    category="''${3:-}"
    infohash="''${4:-}"
    torrent_id="''${5:-}"

    QBIT_URL="http://127.0.0.1:${toString config.my.services.qbittorrent.port}"
    SONARR_URL="http://127.0.0.1:${toString config.my.services.sonarr.port}"
    SONARR_CONFIG="${config.services.sonarr.dataDir}/config.xml"
    RADARR_URL="http://127.0.0.1:${toString config.my.services.radarr.port}"
    RADARR_CONFIG="${config.services.radarr.dataDir}/config.xml"
    LIDARR_URL="http://127.0.0.1:${toString config.my.services.lidarr.port}"
    LIDARR_CONFIG="${config.services.lidarr.dataDir}/config.xml"
    QBIT_SECRET_FILE=${config.age.secrets."qbittorrent-api".path}
    QBIT_DEFAULT_USER=${lib.escapeShellArg qbuser}
    NOTIFY=${telegramNotifyScript}

    log() { printf '%s\n' "qbittorrent-on-finished: $*" >&2; }

    lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

    # Torrents added by the *arr stack (Sonarr/Radarr/Lidarr categories)
    # must contain media: video for Sonarr/Radarr, audio for Lidarr.
    # Everything else there (archives, executables, disc images, fake
    # "sample" bundles) is junk. Torrents in any other category (manual
    # downloads) are never touched.
    is_arr_category() {
      case "$(lower "$1")" in
        *sonarr* | *radarr* | *lidarr*) return 0 ;;
        *) return 1 ;;
      esac
    }

    is_audio_category() {
      case "$(lower "$1")" in
        *lidarr*) return 0 ;;
        *) return 1 ;;
      esac
    }

    # Fallback when the files API is unavailable: an arr torrent whose
    # name/content path is an archive or executable is junk.
    is_junk_path() {
      case "$(lower "$1")" in
        *.exe | *.iso | *.7z | *.zip | *.rar) return 0 ;;
        *) return 1 ;;
      esac
    }

    secret_get() {
      secret_key="$1"
      secret_line="$(grep -m1 "^''${secret_key}=" "$QBIT_SECRET_FILE" || true)"
      [ -n "$secret_line" ] || return 1
      secret_value="''${secret_line#*=}"
      case "$secret_value" in
        \"*\") secret_value="''${secret_value:1:''${#secret_value}-2}" ;;
        \'*\') secret_value="''${secret_value:1:''${#secret_value}-2}" ;;
      esac
      printf '%s' "$secret_value"
      return 0
    }

    QBIT_USER="$QBIT_DEFAULT_USER"
    QBIT_BEARER=""
    QBIT_PASS=""
    if [ -r "$QBIT_SECRET_FILE" ]; then
      secret_api_key="$(secret_get QBITTORRENT_API_KEY || true)"
      secret_password="$(secret_get QB_PASSWORD || true)"
      secret_username="$(secret_get QB_USERNAME || true)"
      if [ -n "$secret_api_key" ] && [ "$secret_api_key" != "PLACEHOLDER" ]; then
        case "$secret_api_key" in
          qbt_*) QBIT_BEARER="$secret_api_key" ;;
          *) QBIT_PASS="$secret_api_key" ;;
        esac
      fi
      if [ -n "$secret_password" ] && [ "$secret_password" != "PLACEHOLDER" ]; then
        QBIT_PASS="$secret_password"
      fi
      if [ -n "$secret_username" ]; then
        QBIT_USER="$secret_username"
      fi
    fi

    COOKIE_JAR=""
    HAVE_QBIT_AUTH="unknown"
    qbit_login() {
      COOKIE_JAR="$(mktemp /tmp/qbittorrent-cookies.XXXXXX)"
      code="$(curl --silent --show-error --max-time 10 \
        --header "Referer: $QBIT_URL" \
        --cookie-jar "$COOKIE_JAR" \
        --output /dev/null --write-out '%{http_code}' \
        --data-urlencode "username=$QBIT_USER" \
        --data-urlencode "password=$QBIT_PASS" \
        "$QBIT_URL/api/v2/auth/login" || true)"
      case "$code" in
        200|204) return 0 ;;
        *)
          rm -f "$COOKIE_JAR"
          COOKIE_JAR=""
          return 1
          ;;
      esac
    }
    ensure_qbit_auth() {
      if [ "$HAVE_QBIT_AUTH" = "yes" ]; then return 0; fi
      if [ "$HAVE_QBIT_AUTH" = "no" ]; then return 1; fi
      if [ -n "$QBIT_BEARER" ]; then
        HAVE_QBIT_AUTH="yes"
        return 0
      fi
      if [ -n "$QBIT_PASS" ]; then
        if qbit_login; then
          HAVE_QBIT_AUTH="yes"
          return 0
        fi
        log "warning: qBittorrent login failed, skipping qBittorrent API steps"
      else
        log "warning: no qBittorrent API credential in $QBIT_SECRET_FILE, skipping qBittorrent API steps"
      fi
      HAVE_QBIT_AUTH="no"
      return 1
    }
    qbit_curl() {
      if [ -n "$QBIT_BEARER" ]; then
        curl --silent --show-error \
          --header "Referer: $QBIT_URL" \
          --header "Authorization: Bearer $QBIT_BEARER" \
          "$@"
      else
        curl --silent --show-error \
          --header "Referer: $QBIT_URL" \
          --cookie "$COOKIE_JAR" --cookie-jar "$COOKIE_JAR" \
          "$@"
      fi
    }

    HASH=""
    for cand in "$infohash" "$torrent_id"; do
      case "$cand" in
        ""|"-"|"unknown"|"%I"|"%K") continue ;;
        *)
          if printf '%s' "$cand" | grep -Eq '^[A-Fa-f0-9]{32,64}$'; then
            HASH="$(lower "$cand")"
            break
          fi
          ;;
      esac
    done

    # Fast path: arr torrent whose name or content path ends with an
    # archive/executable extension (case-insensitive).
    junk_by_name=0
    if is_arr_category "$category" \
      && { is_junk_path "$torrent_name" || is_junk_path "$content_path"; }; then
      junk_by_name=1
    fi

    is_junk="$junk_by_name"

    if [ "$junk_by_name" -eq 0 ] && is_arr_category "$category" \
      && [ -n "$HASH" ] && ensure_qbit_auth; then
      files_json="$(qbit_curl --max-time 10 \
        "$QBIT_URL/api/v2/torrents/files?hash=$HASH" || true)"
      if [ -n "$files_json" ] \
        && printf '%s' "$files_json" | jq -e 'type == "array"' >/dev/null 2>&1; then
        total="$(printf '%s' "$files_json" | jq -r 'length')"
        if is_audio_category "$category"; then
          has_media="$(printf '%s' "$files_json" \
            | jq -r '[.[] | select(.name | test("\\.(flac|mp3|m4a|aac|ogg|opus|wav|alac|wv|ape|aiff|aif|dsf|dff|mpc|m4b)$"; "i"))] | length')"
        else
          has_media="$(printf '%s' "$files_json" \
            | jq -r '[.[] | select(.name | test("\\.(mkv|mp4|avi|mov|m4v|ts|m2ts|wmv|flv|webm|mpg|mpeg|vob)$"; "i"))] | length')"
        fi
        if [ "$total" -gt 0 ] && [ "$has_media" -eq 0 ]; then
          is_junk=1
        fi
      fi
    fi

    if [ "$is_junk" -eq 0 ]; then
      display_id="$torrent_id"
      if [ -z "$display_id" ] || [ "$display_id" = "-" ]; then display_id="$infohash"; fi
      exec "$NOTIFY" "$torrent_name" "$content_path" "$category" "$display_id"
    fi

    printf '%s\n' "qbittorrent-on-finished: junk release in arr category '$category' (no media files), cleaning up: $torrent_name (hash=''${HASH:-none})" >&2

    delete_hashes="$HASH"
    if [ -z "$delete_hashes" ] && ensure_qbit_auth; then
      info_json="$(qbit_curl --max-time 10 \
        "$QBIT_URL/api/v2/torrents/info" || true)"
      if [ -n "$info_json" ] \
        && printf '%s' "$info_json" | jq -e 'type == "array"' >/dev/null 2>&1; then
        delete_hashes="$(printf '%s' "$info_json" \
          | jq -r --arg n "$torrent_name" '[.[] | select(.name == $n) | .hash] | join("|")' 2>/dev/null || true)"
      fi
    fi
    if [ -z "$delete_hashes" ]; then
      log "no hash found, skipping qBittorrent delete for $torrent_name"
    elif ensure_qbit_auth; then
      qbit_curl --max-time 15 \
        --data-urlencode "hashes=$delete_hashes" \
        --data-urlencode "deleteFiles=true" \
        "$QBIT_URL/api/v2/torrents/delete" >/dev/null \
        || log "qBittorrent delete failed for $torrent_name"
    else
      log "cannot authenticate to qBittorrent API, skipping delete for $torrent_name"
    fi
    if [ -n "$COOKIE_JAR" ]; then rm -f "$COOKIE_JAR"; fi

    # remove a leftover junk file if one exists on disk.
    if is_junk_path "$content_path" && [ -e "$content_path" ]; then
      rm -f -- "$content_path" \
        || printf '%s\n' "qbittorrent-on-finished: could not rm $content_path" >&2
    fi

    # Remove the release from the matching *arr queue and blocklist it so
    # it is not grabbed again. Sonarr/Radarr speak API v3, Lidarr v1; the
    # "include unknown items" query parameter also differs per app.
    arr_cleanup() {
      arr_name="$1"
      arr_url="$2"
      arr_config="$3"
      arr_api="$4"
      arr_unknown_param="$5"
      if [ ! -r "$arr_config" ]; then
        log "$arr_name config not readable ($arr_config), skipping blacklist"
        return 0
      fi
      apikey="$(sed -n 's:.*<ApiKey>\([^<]*\)</ApiKey>.*:\1:p' "$arr_config" | head -n 1)"
      if [ -z "$apikey" ]; then
        log "no $arr_name ApiKey in $arr_config, skipping blacklist"
        return 0
      fi
      queue_json="$(curl --silent --show-error --max-time 10 \
        --header "X-Api-Key: $apikey" \
        "$arr_url/api/$arr_api/queue?page=1&pageSize=200&$arr_unknown_param=true" || true)"
      if [ -z "$queue_json" ] \
        || ! printf '%s' "$queue_json" | jq -e '.records | type == "array"' >/dev/null 2>&1; then
        log "$arr_name queue fetch failed, skipping blacklist"
        return 0
      fi
      queue_ids="$(printf '%s' "$queue_json" | jq -r \
        --arg h "$HASH" --arg n "$torrent_name" \
        '[.records[] | select(.title == $n or (($h != "") and ((.downloadId // "") != "") and ((.downloadId // "") | test("^" + $h + "$"; "i")))) | .id] | .[]' \
        2>/dev/null || true)"
      for qid in $queue_ids; do
        curl --silent --show-error --max-time 10 --request DELETE \
          --header "X-Api-Key: $apikey" \
          "$arr_url/api/$arr_api/queue/$qid?removeFromClient=true&blocklist=true" >/dev/null \
          || log "$arr_name queue delete failed for id $qid"
      done
    }

    arr_cleanup sonarr "$SONARR_URL" "$SONARR_CONFIG" v3 includeUnknownSeriesItems
    arr_cleanup radarr "$RADARR_URL" "$RADARR_CONFIG" v3 includeUnknownMovieItems
    arr_cleanup lidarr "$LIDARR_URL" "$LIDARR_CONFIG" v1 includeUnknownArtistItems

    exit 0
  '';
in {
  my.homepage.services.qbittorrent = {
    name = "qBittorrent";
    group = "Media";
    description = "Torrent downloads";
    icon = "mdi-download-network-outline";
    host = "qbittorrent.${nginxLib.internalDomain}";
  };

  services.qui = {
    enable = true;
    openFirewall = false;
    package = pkgs.unstable.qui;
    settings = {
      port = config.my.services.qui.port;
      host = "127.0.0.1";
    };
    secretFile = config.age.secrets.qui.path;
  };

  services.qbittorrent = {
    enable = true;
    user = "thinkcentre";
    group = "thinkcentre";
    profileDir = "/data/qbittorrent";
    openFirewall = false;
    webuiPort = config.my.services.qbittorrent.port;

    serverConfig = {
      AutoRun = {
        enabled = true;
        # Do NOT quote the placeholders. qBittorrent's settings loader
        # (QSettings INI reader) strips quote characters and eats whitespace
        # after a closing quote when it reloads its config file, so
        # `"%N" "%F" ...` becomes a single glued argument `%N%F...` (verified
        # on qBittorrent 5.2.2). On Linux the daemon splits the command line
        # before substituting placeholders, so bare space-separated
        # placeholders survive even with spaces in torrent names/paths.
        program = ''${qbOnFinishedScript} %N %F %L %I %K'';
      };

      LegalNotice.Accepted = true;
      Preferences = {
        WebUI = {
          Enabled = true;
          Address = "127.0.0.1";
          Port = config.my.services.qbittorrent.port;
          Username = qbuser;
          Password_PBKDF2 = qbpasswd;
          CSRFProtection = true;
          LocalHostAuth = true;
        };
        General.Locale = "en";
      };

      BitTorrent = {
        Session = {
          BandwidthSchedulerEnabled = true;
          AlternativeGlobalDLSpeedLimit = 102400;
          AlternativeGlobalUPSpeedLimit = 102400;
          GlobalDLSpeedLimit = 0;
          GlobalUPSpeedLimit = 0;
          QueueingSystemEnabled = false;
          GlobalMaxRatio = -1;
          GlobalMaxSeedingMinutes = -1;
        };
      };

      Preferences.Scheduler = {
        days = 0;
        start_time = "08:00";
        end_time = "22:00";
      };
    };
  };

  users.users.thinkcentre = {
    isNormalUser = true;
    group = "thinkcentre";
  };
  users.groups.thinkcentre = {};

  services.nginx.virtualHosts."qbittorrent.${nginxLib.internalDomain}" = nginxLib.mkTailnetProxyVhost {
    upstream = "http://127.0.0.1:${toString config.my.services.qui.port}/";
    vhostConfig = nginxLib.mkVhostConfig {
      csp = nginxLib.defaultAppCsp;
      extraConfig = nginxLib.largeTransferTimeouts;
      rules = nginxLib.sharedAppRules;
    };
    websockets = true;
    locationExtraConfig = ''
      proxy_intercept_errors off;
    '';
    tls = nginxLib.internalDomain;
  };
}
