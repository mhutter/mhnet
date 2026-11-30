{ persist, ... }:
{
  services.tailscale = {
    enable = true;
    ## UDP port 41641
    openFirewall = true;
    # rhea keeps its static Hetzner resolvers (nixos/network.nix): accepting
    # the tailnet's DNS would rewrite resolv.conf in tailscale's "direct" mode.
    extraSetFlags = [ "--accept-dns=false" ];
  };

  # rhea's node identity, assigned by Headscale at registration. Required by
  # mhnet.proxy.hosts.*.tailnetOnly — docs/headscale.md.
  mhnet.tailnet.addresses = {
    v4 = "100.64.0.1";
    v6 = "fd7a:115c:a1e0::1";
  };

  # tailscaled keeps its node key and machine identity in
  # /var/lib/tailscale/tailscaled.state (StateDirectory=tailscale in the
  # upstream systemd unit).
  environment.persistence.${persist}.directories = [
    {
      directory = "/var/lib/tailscale";
      user = "root";
      group = "root";
      mode = "0700"; # matches StateDirectoryMode=0700
    }
  ];
}
