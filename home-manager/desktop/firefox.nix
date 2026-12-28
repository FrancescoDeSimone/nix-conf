{config, pkgs, osConfig, ...}: let
  lock-false = {
    Value = false;
    Status = "locked";
  };
  lock-true = {
    Value = true;
    Status = "locked";
  };
in {
  programs.firefox = {
    # package = pkgs.librewolf;
    enable = true;
    configPath = "${config.xdg.configHome}/mozilla/firefox";
    # NixOS provides /run/opengl-driver via hardware.graphics; standalone
    # Home Manager on Ubuntu does not and needs nixpkgs Mesa for WebGL.
    package = let
      base = pkgs.firefox;
      hasSystemGl = osConfig != null && (osConfig.hardware.graphics.enable or false);
      wrapWithGl = drv:
        pkgs.symlinkJoin {
          name = "firefox-gl";
          paths = [drv];
          nativeBuildInputs = [pkgs.makeWrapper];
          postBuild = ''
            rm -f $out/bin/firefox
            makeWrapper ${drv}/bin/firefox $out/bin/firefox \
              --prefix LD_LIBRARY_PATH : ${mesa}/lib \
              --set LIBGL_DRIVERS_PATH ${mesa}/lib/dri \
              --set GBM_BACKENDS_PATH ${mesa}/lib/gbm \
              --set __EGL_VENDOR_LIBRARY_DIRS ${mesa}/share/glvnd/egl_vendor.d
          '';
        };
      mesa = pkgs.mesa;
    in
      if hasSystemGl
      then base
      else
        base
        // {
          override = pkgs.lib.mirrorFunctionArgs base.override (attrs: wrapWithGl (base.override attrs));
        };

    # ---- POLICIES ----
    # Check about:policies#documentation for options.
    policies = {
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      EnableTrackingProtection = {
        Value = true;
        Locked = true;
        Cryptomining = true;
        Fingerprinting = true;
      };
      DisablePocket = true;
      DisableFirefoxAccounts = true;
      DisableAccounts = true;
      DisableFirefoxScreenshots = true;
      Homepage = {
        URL = "http://homepage.pegasus.lan/";
        Locked = true;
        StartPage = "homepage";
      };
      OverrideFirstRunPage = "";
      OverridePostUpdatePage = "";
      DontCheckDefaultBrowser = true;
      DisplayBookmarksToolbar = "never";
      DisplayMenuBar = "default-off";
      SearchBar = "unified";
      # ---- EXTENSIONS ----
      # Check about:support for extension/add-on ID strings.
      # Valid strings for installation_mode are "allowed", "blocked",
      # "force_installed" and "normal_installed".
      ExtensionSettings = {
        # "*".installation_mode =
        #   "blocked"; # blocks all addons except the ones specified below
        "{7be2ba16-0f1e-4d93-9ebc-5164397477a9}" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/3756025/videospeed-0.6.3.3.xpi";
          installation_mode = "force_installed";
        };
        "{74145f27-f039-47ce-a470-a662b129930a}" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4064884/clearurls-1.26.1.xpi";
          installation_mode = "force_installed";
        };
        "addon@darkreader.org" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4286925/darkreader-4.9.85.xpi";
          installation_mode = "force_installed";
        };
        "sponsorBlocker@ajay.app" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4251917/sponsorblock-5.5.9.xpi";
          installation_mode = "force_installed";
        };
        "{d7742d87-e61d-4b78-b8a1-b469842139fa}" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4259790/vimium_ff-2.1.2.xpi";
          installation_mode = "force_installed";
        };
        "idcac-pub@guus.ninja" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4216095/istilldontcareaboutcookies-1.1.4.xpi";
          installation_mode = "force_installed";
        };
        "{6d0b1446-4a7c-40e9-9bcf-568a8e26d00b}" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4272427/merge_window-1.0.3resigned1.xpi";
          installation_mode = "force_installed";
        };
        "{3c078156-979c-498b-8990-85f7987dd929}" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4246774/sidebery-5.2.0.xpi";
          installation_mode = "force_installed";
        };
        "{42f2b93e-6280-464d-be04-571237816f70}" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4271920/close_duplicate_tabs_webext-0.3resigned1.xpi";
          installation_mode = "force_installed";
        };
        "uBlock0@raymondhill.net" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi";
          installation_mode = "force_installed";
        };
        # Privacy Badger:
        "jid1-MnnxcxisBPnSXQ@jetpack" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/latest/privacy-badger17/latest.xpi";
          installation_mode = "force_installed";
        };

        # OneTab:
        "extension@one-tab.com" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4175239/onetab-1.83.xpi";
          installation_mode = "force_installed";
        };

        # LibRedirect:
        "7esoorv3@alefvanoon.anonaddy.me" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/5207393/libredirect-3.5.1.xpi";
          installation_mode = "force_installed";
        };
        # Skip Google Redirect:
        "skip-google-redirect@chandrion.com" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4692171/skip_google_redirect-1.2.xpi";
          installation_mode = "force_installed";
        };
        # Amazon Cart Links to Clipboard:
        "amazon-cart-link@fdesi.local" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4942648/amazon_cart_links_to_clipboard-1.0.0.xpi";
          installation_mode = "force_installed";
        };
        # Consent-O-Matic:
        "gdpr@cavi.au.dk" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4515369/consent_o_matic-1.1.5.xpi";
          installation_mode = "force_installed";
        };
        # Port Authority:
        "{6c00218c-707a-4977-84cf-36df1cef310f}" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4516988/port_authority-2.2.0.xpi";
          installation_mode = "force_installed";
        };
        # Popupoff:
        "{154cddeb-4c8b-4627-a478-c7e5b427ffdf}" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4150911/popupoff-2.1.3.xpi";
          installation_mode = "force_installed";
        };
        # Don't Track Me Google:
        "dont-track-me-google@robwu.nl" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4998037/dont_track_me_google1-4.30.xpi";
          installation_mode = "force_installed";
        };
        # Facebook Container:
        "@contain-facebook" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/file/4451874/facebook_container-2.3.12.xpi";
          installation_mode = "force_installed";
        };
      };

      # ---- PREFERENCES ----
      # Check about:config for options.
      Preferences = {
        "privacy.resistFingerprinting" = {
          Value = true;
          Status = "locked";
        };
        # WebGL apps (MapLibre in Traccar) break under RFP; exempt the hosts
        # that need canvas/WebGL rendering.
        "privacy.resistFingerprinting.exemptedDomains" = {
          Value = "meet.google.com,traccar.internal.lan64.de";
          Status = "locked";
        };
        "webgl.force-enabled" = {
          Value = true;
          Status = "locked";
        };
        "browser.contentblocking.category" = {
          Value = "strict";
          Status = "locked";
        };
        "extensions.activeThemeID" = {
          Value = "firefox-compact-dark@mozilla.org";
        };
        "ui.systemUsesDarkTheme" = {
          Value = 1;
        };
        "extensions.pocket.enabled" = lock-false;
        "extensions.screenshots.disabled" = lock-true;
        "browser.topsites.contile.enabled" = lock-false;
        "browser.formfill.enable" = lock-false;
        "browser.search.suggest.enabled" = lock-false;
        "browser.search.suggest.enabled.private" = lock-false;
        "browser.urlbar.suggest.searches" = lock-false;
        "browser.urlbar.showSearchSuggestionsFirst" = lock-false;
        "browser.newtabpage.activity-stream.feeds.section.topstories" =
          lock-false;
        "browser.newtabpage.activity-stream.feeds.snippets" = lock-false;
        "browser.newtabpage.activity-stream.section.highlights.includePocket" =
          lock-false;
        "browser.newtabpage.activity-stream.section.highlights.includeBookmarks" =
          lock-false;
        "browser.newtabpage.activity-stream.section.highlights.includeDownloads" =
          lock-false;
        "browser.newtabpage.activity-stream.section.highlights.includeVisited" =
          lock-false;
        "browser.newtabpage.activity-stream.showSponsored" = lock-false;
        "browser.newtabpage.activity-stream.system.showSponsored" = lock-false;
        "browser.newtabpage.activity-stream.showSponsoredTopSites" = lock-false;

        # --- Privacy hardening ---
        # Disable WebRTC IP leak
        "media.peerconnection.ice.default_address_only" = lock-true;
        # Disable speculative connections
        "network.http.speculative-parallel-limit" = {
          Value = 0;
          Status = "locked";
        };
        # Disable prefetching
        "network.dns.disablePrefetch" = lock-true;
        "network.prefetch-next" = lock-false;
        # Disable Safe Browsing telemetry (downloads still checked locally)
        "browser.safebrowsing.malware.enabled" = lock-false;
        "browser.safebrowsing.phishing.enabled" = lock-false;
        # Disable beacon/ping tracking
        "beacon.enabled" = lock-false;
        # Isolate cookies to first-party (Total Cookie Protection)
        "network.cookie.cookieBehavior" = {
          Value = 5;
          Status = "locked";
        };
        # Enable HTTPS-Only mode
        "dom.security.https_only_mode" = lock-true;
        "dom.security.https_only_mode_ever_enabled" = lock-true;
        # Disable Activity Stream telemetry
        "browser.newtabpage.activity-stream.feeds.telemetry" = lock-false;
        "browser.newtabpage.activity-stream.telemetry" = lock-false;
        # Set homepage/newtab
        "browser.startup.homepage" = {
          Value = "http://homepage.pegasus.lan/";
          Status = "locked";
        };
        "browser.newtabpage.enabled" = lock-false;
      };
    };
  };
}
