{ ... }:
{
  imports = [
    ## NixOS configuration
    ./auto-upgrade.nix
    ./boot.nix
    ./configuration.nix
    ./disks.nix
    ./network.nix
    ./openssh.nix
    ./persistence.nix
    ./users.nix
    ./nix.nix

    ## Modules
    ../modules/backup.nix
    ../modules/notify.nix
    ../modules/proxy.nix
    ../modules/tailnet.nix

    ## Services
    ../services/azerothcore.nix
    ../services/docspell.nix
    ../services/headscale.nix
    ../services/immich.nix
    ../services/kx-data.nix
    ../services/languagetool.nix
    ../services/miniflux.nix
    ../services/monitoring.nix
    ../services/monitoring-agent.nix
    ../services/mysql.nix
    ../services/nix-cache-warm.nix
    ../services/nix-serve.nix
    ../services/postgresql.nix
    ../services/silverbullet.nix
    ../services/tailscale.nix
  ];
}
