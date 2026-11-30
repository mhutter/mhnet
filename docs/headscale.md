# Headscale

Self-hosted Tailscale control server on rhea, `services/headscale.nix`. The
tailnet carries SSH to rhea and every `tailnetOnly` web app; the Hetzner Robot
firewall keeps SSH off the internet.

| Piece            | Where                                                      |
| ---------------- | ---------------------------------------------------------- |
| Control plane    | `https://hs.mhnet.dev`, public, behind Caddy               |
| DERP relay       | embedded, same endpoint (`/derp`), STUN on UDP 3478        |
| Login            | OIDC via pocket-id (`id.mhnet.app`); servers: pre-auth key |
| MagicDNS names   | `<node>.ts.mhnet.dev`                                      |
| State            | `/var/lib/headscale` → `${persist}`, sqlite + keys         |
| rhea's own node  | `services/tailscale.nix`, `--accept-dns=false`             |
| Shared constants | `modules/tailnet.nix` (`mhnet.tailnet`)                    |

## Dependencies — keep these public

- **`hs.mhnet.dev`** — a node that cannot reach it cannot join, re-login or pick
  up ACL changes. Never `tailnetOnly`.
- **pocket-id** — OIDC login runs through it. Tailnet-only pocket-id would lock
  out every new device.

Existing connections survive a Headscale outage on their cached netmap. The
relay does not: there is no Tailscale DERP map, so peers without a direct path
lose each other while rhea is down.

## DNS: tailnet-only apps

Public DNS keeps pointing at rhea's public address, so Caddy's HTTP-01 keeps
working. For every `mhnet.proxy.hosts` entry with `tailnetOnly = true`, Headscale
pushes an `A`/`AAAA` record with rhea's tailnet address (`dns.extra_records`),
and Caddy answers anything outside the tailnet ranges with 403.

The split nameserver for `mhnet.app` makes clients route only that domain to
`100.100.100.100`; it answers the extra records itself and forwards the rest
(`metrics`, `logs`, `id`) to Cloudflare. Every other domain stays with the
client's own resolver — the office VPN included.

### Client requirement

The OS must do per-domain DNS routing. On Linux that means systemd-resolved:
with openresolv, tailscale cannot do split DNS and fights other VPNs over
`/etc/resolv.conf`. NixOS with NetworkManager:

```nix
services.resolved.enable = true;
networking.networkmanager.dns = "systemd-resolved";
```

Check with `resolvectl status`: `tailscale0` carries `~mhnet.app`, a full-tunnel
VPN such as the office one keeps `~.`, and the more specific domain wins.

```sh
resolvectl query feeds.mhnet.app   # 100.64.x.y / fd7a:… on the tailnet
resolvectl query metrics.mhnet.app # public address
```

Android and iOS handle split DNS natively.

## Registering nodes

Workstations and phones, through pocket-id:

```sh
tailscale up --login-server https://hs.mhnet.dev
```

Servers, with a pre-auth key — no dependency on pocket-id:

```sh
# on rhea
sudo headscale users create <user>      # once
sudo headscale user list                # numeric ID in the first column
sudo headscale preauthkeys create --user <id> --expiration 1h
# on the server
sudo tailscale up --login-server https://hs.mhnet.dev --auth-key <key>
```

`headscale nodes list` shows addresses and expiry. Node keys do not expire by
default (`node.expiry: 0`); a client's requested expiry still wins — check that
rhea's own node shows none.

### rhea itself

Register over **public** SSH, never over the tailnet session the re-login is
about to cut:

```sh
sudo tailscale up --login-server https://hs.mhnet.dev --force-reauth \
  --accept-dns=false --auth-key <key>
```

Then put its addresses into `mhnet.tailnet.addresses` (`services/tailscale.nix`)
— `tailnetOnly` refuses to evaluate until they are set.

## Hetzner Robot firewall

Inbound only, stateless: replies to outbound traffic need their own rules.
Anything unmatched is dropped.

| #   | Name              | Proto | Dst port    | TCP flags | Purpose                                     |
| --- | ----------------- | ----- | ----------- | --------- | ------------------------------------------- |
| 1   | `icmp`            | ICMP  | –           | –         | ping, PMTU discovery; ICMPv6 needed on IPv6 |
| 2   | `tcp-established` | TCP   | 32768-65535 | `ack`     | replies to outbound TCP                     |
| 3   | `udp-replies`     | UDP   | 32768-65535 | –         | replies to outbound UDP (DNS, NTP)          |
| 4   | `http`            | TCP   | 80          | –         | ACME HTTP-01, redirect to HTTPS             |
| 5   | `https`           | TCP   | 443         | –         | Caddy: control plane, DERP, apps            |
| 6   | `http3`           | UDP   | 443         | –         | Caddy HTTP/3 (optional)                     |
| 7   | `derp-stun`       | UDP   | 3478        | –         | STUN for the embedded DERP                  |
| 8   | `tailscale-wg`    | UDP   | 41641       | –         | direct WireGuard connections to rhea        |
| 9   | `ssh-breakglass`  | TCP   | 50642       | –         | emergency only, source = own IP/32          |

### Break-glass

SSH normally goes over the tailnet. If that is broken (Headscale, tailscaled,
the client): add `ssh-breakglass` with the current public IP as source, connect
to `rhea.mhnet.dev:50642`, fix, remove the rule. Without even that, the Hetzner
rescue system and KVM console remain.

## Backup

`db.sqlite` is dumped with `VACUUM INTO` to `${persist}/var/backups/headscale`
before each run and excluded live; the noise and DERP keys are backed up with
`${persist}`. Losing the noise key forces every node to re-register.

## Updates

Headscale has broken config and database compatibility between minor versions
before. A config that no longer evaluates stops `system.autoUpgrade` without
activating anything; a failed migration at start pushes a Telegram alert
(`mhnet.notify`). Read the release notes before bumping across a minor version.
