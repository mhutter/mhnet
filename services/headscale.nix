{
  config,
  lib,
  persist,
  pkgs,
  ...
}:
let
  cfg = config.services.headscale;
  tailnet = config.mhnet.tailnet;

  host = "hs.mhnet.dev";
  port = 8086;

  # Hard-coded in the upstream module, so persisted below rather than moved.
  dataDir = "/var/lib/headscale";
  dumpDir = "${persist}/var/backups/headscale";

  # rhea's public addresses, from nixos/network.nix rather than repeated here.
  publicAddress =
    family:
    (lib.head (lib.concatMap (i: i.${family}.addresses) (lib.attrValues config.networking.interfaces)))
    .address;

  # Every tailnetOnly vhost name, aliases included (modules/proxy.nix).
  tailnetOnlyNames = lib.concatLists (
    lib.mapAttrsToList (
      name: h: lib.optionals h.tailnetOnly ([ name ] ++ h.aliases)
    ) config.mhnet.proxy.hosts
  );
in
{
  age.secrets.headscale-oidc-client-secret = {
    file = ../secrets/headscale-oidc-client-secret.age;
    owner = cfg.user;
  };

  # Public on purpose: the control plane and the DERP relay must be reachable
  # without the tailnet, or no node can join or renew. Caddy passes the
  # ts2021 and /derp HTTP upgrades through as-is.
  mhnet.proxy.hosts.${host}.upstream = "127.0.0.1:${toString port}";
  mhnet.notify.units = [ "headscale.service" ];

  services.headscale = {
    enable = true;
    address = "127.0.0.1";
    inherit port;

    settings = {
      server_url = "https://${host}";
      # Caddy on the same host; without this the logged client IP is Caddy's.
      trusted_proxies = [
        "127.0.0.1/32"
        "::1/128"
      ];
      # Defaults are 127.0.0.1:9090 and :50443; moved off the common ports.
      metrics_listen_addr = "127.0.0.1:9099";

      prefixes = {
        inherit (tailnet.prefixes) v4 v6;
        allocation = "sequential";
      };

      ## Embedded DERP only
      # No Tailscale DERP map: relaying goes down together with rhea, which is
      # where nearly everything worth reaching lives anyway.
      derp = {
        urls = [ ];
        auto_update_enabled = false;
        server = {
          enabled = true;
          region_id = 999;
          region_code = "mhnet";
          region_name = "rhea";
          verify_clients = true;
          # ":" rather than upstream's 0.0.0.0, so STUN answers on IPv6 too.
          stun_listen_addr = ":3478";
          automatically_add_embedded_derp_region = true;
          ipv4 = publicAddress "ipv4";
          ipv6 = publicAddress "ipv6";
        };
      };

      ## Split DNS for tailnetOnly vhosts
      # Public records keep pointing at rhea's public address (ACME HTTP-01);
      # tailnet clients get the tailnet address instead. The split nameserver
      # makes clients route ~mhnet.app to 100.100.100.100, which answers
      # extra_records itself and forwards the rest (metrics, logs, id) — and
      # leaves every other domain to the client's own resolver, e.g. the
      # office VPN's. docs/headscale.md.
      dns = {
        magic_dns = true;
        base_domain = "ts.mhnet.dev";
        override_local_dns = false;
        nameservers.split."mhnet.app" = [
          "1.1.1.1"
          "2606:4700:4700::1111"
        ];
        extra_records = lib.concatMap (name: [
          {
            inherit name;
            type = "A";
            value = tailnet.addresses.v4;
          }
          {
            inherit name;
            type = "AAAA";
            value = tailnet.addresses.v6;
          }
        ]) tailnetOnlyNames;
      };

      ## Login through pocket-id
      # pocket-id must therefore stay public. Servers register with a pre-auth
      # key instead (docs/headscale.md), so they never depend on it.
      oidc = {
        issuer = "https://id.mhnet.app";
        client_id = "451224c4-17c6-480e-84ac-702acb458181";
        client_secret_path = config.age.secrets.headscale-oidc-client-secret.path;
        pkce.enabled = true;
      };
    };
  };

  # Only STUN; 41641 is opened by services/tailscale.nix, 443 by the proxy.
  networking.firewall.allowedUDPPorts = [ 3478 ];

  # noise and DERP private keys plus the database. Losing the noise key forces
  # every node to re-register.
  environment.persistence.${persist}.directories = [
    {
      directory = dataDir;
      user = cfg.user;
      group = cfg.group;
      mode = "0750"; # matches StateDirectoryMode=0750
    }
  ];

  ## Backup
  # The database is dumped with VACUUM INTO instead of copied live, as Grafana's
  # in services/monitoring.nix; the keys ride along with ${persist}.
  systemd.tmpfiles.rules = [ "d ${dumpDir} 0700 root root -" ];
  mhnet.backup = {
    exclude = [ "${persist}${dataDir}/db.sqlite*" ];
    prepare = ''
      rm -f ${dumpDir}/db.sqlite
      if [ -e ${cfg.settings.database.sqlite.path} ]; then
        ${pkgs.sqlite}/bin/sqlite3 -readonly -cmd '.timeout 5000' \
          ${cfg.settings.database.sqlite.path} \
          "VACUUM INTO '${dumpDir}/db.sqlite'"
      fi
    '';
  };
}
