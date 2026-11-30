{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  ## The Headscale tailnet, as seen by rhea's other modules
  # One source for the address ranges, so Headscale's allocation and Caddy's
  # tailnetOnly allowlist (modules/proxy.nix) cannot drift apart.
  options.mhnet.tailnet = {
    prefixes = {
      v4 = mkOption {
        type = types.str;
        default = "100.64.0.0/10";
        description = "IPv4 range Headscale allocates node addresses from.";
      };
      v6 = mkOption {
        type = types.str;
        default = "fd7a:115c:a1e0::/48";
        description = "IPv6 range Headscale allocates node addresses from.";
      };
    };

    # Assigned by Headscale when rhea registers, so they can only be filled in
    # afterwards — see docs/headscale.md.
    addresses = {
      v4 = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "100.64.0.1";
        description = "rhea's own tailnet IPv4 address, as `headscale nodes list` shows it.";
      };
      v6 = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "fd7a:115c:a1e0::1";
        description = "rhea's own tailnet IPv6 address, as `headscale nodes list` shows it.";
      };
    };
  };
}
