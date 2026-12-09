# Updates

Unattended, scheduled so the risky moment happens when someone is awake
(`nixos/auto-upgrade.nix`).

| When                      | What                                                                                                                                                         |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Tue 04:00 UTC             | GitHub Actions `update-lock`: `nix flake update` of all but the AzerothCore inputs, build, push `flake: bump inputs` to `main`                               |
| Wed 06:00 UTC (+0–10 min) | `nixos-upgrade`: `nixos-rebuild boot` from `github:mhutter/mhnet`, then `switch`, or reboot if the kernel changed; on failure retried 3× at 10 min intervals |
| Thu 02:00 UTC (+0–30 min) | `nix-gc --delete-older-than 90d`                                                                                                                             |

`nixpkgs` follows a release branch, so updates are backports and security
fixes. The day between bump and deploy leaves time to revert a bad bump.

**`main` is the source of truth.** `just` deploys the working tree;
`nixos-upgrade` deploys `main`. Anything not committed **and pushed** is
reverted at the next upgrade.

**AzerothCore is updated by hand.** Its inputs (`azerothcore`,
`azerothcore-src`, `mod-playerbots-src`, `mod-*`) are left out of the weekly
bump: new commits bring schema changes the worldserver applies to its databases
on start, which a rollback does not undo. Take a snapshot first, then bump and
deploy while watching:

```sh
ssh -p 50642 rhea sudo snapshot-acore-dbs
nix flake update azerothcore azerothcore-src mod-playerbots-src \
  mod-ah-bot-plus mod-individual-progression
just switch
```

A new flake input is bumped only once it is added to the list in
`update-lock.yml`.

## Alerting

| Signal                 | Channel                                                             |
| ---------------------- | ------------------------------------------------------------------- |
| A wired unit failed    | Telegram message, with the last 30 journal lines                    |
| A wired unit succeeded | Telegram message, silent, with the last 5 journal lines             |
| The system is degraded | the heartbeat pings Healthchecks' `/fail`, listing the failed units |
| The host is gone       | no heartbeat; Healthchecks alerts after its grace period            |

Wire a unit with `mhnet.notify.units = [ "myservice.service" ];`
(`modules/notify.nix`), and for a success receipt with
`mhnet.notify.successUnits` (rhea: `nixos-upgrade.service`). The heartbeat
runs every 5 minutes (`mhnet.notify.interval`) and must stay out of `units` —
its failure is the silence. It is also the only reason an unattended reboot is
acceptable.

Setup, once — the flake does not evaluate without both secrets:

```sh
agenix -e secrets/telegram-env.age      # TELEGRAM_BOT_TOKEN=…, TELEGRAM_CHAT_ID=…
agenix -e secrets/healthchecks-url.age  # https://hc-ping.com/<uuid>
```

The bot token comes from `@BotFather`; the chat ID from
`https://api.telegram.org/bot<token>/getUpdates` after messaging the bot. A
failed send logs Telegram's error body in `journalctl -u 'notify-*'`. In
Healthchecks, set a period above the ping interval and a grace that covers a
reboot. The workflow needs only the default `GITHUB_TOKEN`.

## When it goes wrong

- **Did not come back up.** Robot → Rescue, or KVM for the boot menu, and pick
  the generation below the newest (10 kept; `editor = false`, so the menu is the
  only lever). See `docs/bootstrap.md`.
- **Activation failed, host up.** `journalctl -u nixos-upgrade`, then
  `nixos-rebuild switch --rollback`, or fix and `just switch`.
- **Pause updates.** `systemctl stop nixos-upgrade.timer` lasts until the next
  activation or reboot; for longer, `system.autoUpgrade.enable = false` and
  deploy.
- **Release upgrade** (26.05 → 26.11) is never automatic: bump `nixpkgs.url`,
  read the release notes, `just dry`, deploy and watch.
- **`switch`/`boot` hangs** ("waiting for exclusive access to the Nix store",
  or a root `nix-*` process stuck on `/nix/var/nix/db/big-lock`). A newer Nix
  migrating the store database needs an exclusive lock; each nix-serve worker
  keeps a nix-daemon connection open, and its daemon worker holds a shared lock
  for as long as it lives. `systemctl stop nix-serve` releases them and the
  rebuild continues; start it again afterwards. Seen on 26.05 → 26.11 (Nix
  2.34 → 2.35); rare, and mostly with a release upgrade, but `nixos-upgrade`
  would hang on it unattended.

## Garbage collection

One generation a week and 90 days of retention keep about thirteen — more than
the ten boot entries, so every entry has a closure behind it. The store is
deduplicated by `auto-optimise-store`.

`keep-outputs` (`nixos/nix.nix`) keeps the build inputs of live paths. Sources of
locally built packages (Docspell, AzerothCore) survive GC, so a rebuild after a
nixpkgs bump doesn't fetch them from GitHub again.
