let
  phoenixPqKey = builtins.readFile ./phoenix-pq.pub;
  pegasusPqKey = builtins.readFile ./pegasus-pq.pub;

  keys = [
    phoenixPqKey
    pegasusPqKey
  ];
in {
  "provider.age".publicKeys = keys;
  "ddns.age".publicKeys = keys;
  "hoarder.age".publicKeys = keys;
  "slskd.age".publicKeys = keys;
  "govd.age".publicKeys = keys;
  "user-password.age".publicKeys = keys;
  "wifi.age".publicKeys = keys;
  "qui.age".publicKeys = keys;
  "lidarr.age".publicKeys = keys;
  "telegram.age".publicKeys = keys;
  "headscale-authkey.age".publicKeys = keys;
  "tailscale-exporter-api-key.age".publicKeys = keys;
  "headplane-cookie-secret.age".publicKeys = keys;
  "chatto-admin.age".publicKeys = keys;
  "microbin-admin.age".publicKeys = keys;
  "gpg-key.age".publicKeys = keys;
  "ssh-keys.age".publicKeys = keys;
  "age-keys.age".publicKeys = keys;
  "ytdl-bot.age".publicKeys = keys;
  "deemix-arl.age".publicKeys = keys;
  "adguard-admin.age".publicKeys = keys;
  "9router-admin.age".publicKeys = keys;
  "qbittorrent-api.age".publicKeys = keys;
  "owntracks-ingest.age".publicKeys = keys;
  "grafana-secret-key.age".publicKeys = keys;
  "speedtest-admin.age".publicKeys = keys;
  "nimbo-smtp.age".publicKeys = keys;
  "ssh-config-personal.age".publicKeys = keys;
  "ssh-config-work.age".publicKeys = [phoenixPqKey];
  "tdarr-server-env.age".publicKeys = keys;
  "tdarr-node-env.age".publicKeys = keys;
}
