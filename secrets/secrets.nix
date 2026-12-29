let
  keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEBOniBU67Ms4nRqq/iF+OVLM5Oj9nGNz5GamFfrQbIz root@nixos"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJC595GzeQlQEx/GA4i10xY3VTjegjCVyHQ9Zz2xvPPx"
    # TODO(capricorn): add the capricorn recipient pubkey here once the machine
    # generates an age identity during install, then run `agenix rekey` (or the
    # repo's rekey step) so the .age files also carry capricorn's key.
  ];

  phoenixKeys = [
    "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQCKZc6GLae5vmRYjb78j1jJaHyCqMcQcTiEBJpVSIyHsjKS9UoGCDe3I8MXrkB+cdTCGexG+xifKi/ZoxgcJyIRx3dZgdTNiDwmgMsSqpxBuyhBWFMLM0GWWXcK48VCBxOADNgGepTVv28tzaCXYFNJfFpeq+pmveU84m3258JD60fAMyn4pxyokMoWanZ0KRHE+B/TIfRW4X8M+GXr//aAgAR5YVCM/zNhEfojrGMV5eGMzgPPaZLA719Z2sNqvZ/pSGUM+x8jLv4oTrUvmStNhtpicoIMDOwlHalHtxpJ4Cda6U5cggpfQiUppyhSBbhVBvyFLLH7zmUuRckmQdew47W9o2EAIHJ6KNEQ1UcbhkCrpxXkHwYE2SNnXE+We84uLR7D+HJzcIq2QD5akHSvaacOyH5GCEziRvMNNNwtHCfh7m8bUaZmSCCbvfkgpCNM6z5XOP1Zc79tLcMbXIusHTZ+wwMuugn6IW6HVZdED5upbCZTQlt6um9m+u4+zI0= fdesi@fdesi-ws"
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
  "ssh-config-work.age".publicKeys = phoenixKeys;
}
