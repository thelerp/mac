# LerpLock

LerpLock is the lock screen, run as its **own Quickshell process** (`qs -c LerpLock`). It is
deliberately not part of Lerp: a shell crash must never take the session lock with it. A
launcher watchdog keeps it alive while a lock is owed. Each lock process exits after unlock,
and the helper starts a fresh one next time, because a Wayland session-lock object should not
be reused.

Paths honour `XDG_CONFIG_HOME` and `XDG_DATA_HOME` through `configHome`/`dataHome` in
`shell.qml` and `LockScreen.qml`. Password checks use PAM and `/etc/pam.d/hyprlock`, which is
external to this repo.

## Install

`install.sh` installs this directory to `$XDG_CONFIG_HOME/quickshell/LerpLock/`. A manual copy
must keep `shell.qml` at the root of that directory.

To lock before suspend (including lid close):

```sh
sh "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/LerpLock/enable-sleep-lock.sh"
```

The Lerp Hyprland module runs this at compositor startup. The helper adds LerpLock to
Hypridle's `before_sleep_cmd`, keeps existing Hypridle settings and any pre-sleep command,
creates a one-time `.lerp-backup`, and restarts Hypridle when installed. Lid close is only
covered when logind's policy actually suspends on lid close.

LerpLock has no idle policy of its own. Lerp's `services/Idle.qml` owns idle auto-lock,
display blanking and suspend. Hypridle is needed only for the pre-sleep hook. Without it there
is no automatic pre-sleep lock, but the shell's idle timer still locks while it runs.

In the Lua Hyprland config the lock key (`SUPER + L`) is bound by Lerp's Hyprland module via
`Paths.config("quickshell/LerpLock/lock-via-ipc.sh")`. Change the key if it conflicts.

## Direct IPC

`lock-via-ipc.sh` uses the **one-shot** locker. If LerpLock is already running it sends
`lockscreen lock`; otherwise it starts `lock-watchdog.sh`, which launches `qs -c LerpLock`.
That instance locks immediately and exits after unlock. Pass `--wait` when the caller must know
the lock is up (the in-shell suspend timer does):

```sh
sh lock-via-ipc.sh --wait                  # lock and wait until busy
qs -c LerpLock ipc call lockscreen state    # ready | busy | stopping
```

The watchdog watches the `lerp-lock/locked` sentinel inside the first safe runtime directory in
the fallback cascade: `$XDG_RUNTIME_DIR`, then `/run/user/$(id -u)`, then
`${XDG_STATE_HOME:-$HOME/.local/state}/lerp/run` (never bare `/tmp`; if none is safe, crash
recovery is disabled and the lock runs directly). LerpLock removes the sentinel on a clean unlock;
after a crash it stays and the watchdog starts a fresh locker (up to five restarts). A locker that
is running but stops answering `lockscreen state` is probed with a bounded timeout, logged as
wedged, terminated and replaced within the same budget. Tune with `LERP_LOCK_IPC_TIMEOUT`
(launcher IPC timeout in seconds, default 3), `LERP_LOCK_WATCHDOG_CHECK_INTERVAL` (seconds,
default 15), and `LERP_LOCK_WATCHDOG_IPC_TIMEOUT` (seconds, default 5). Log:
`$XDG_STATE_HOME/lerp/lock.log`. For live compositor and VT verification steps, see
`docs/lock-live-test.md` in the `lerp` repository.

`LERP_LOCK_DEBUG=1 LERP_LOCK_DAEMON=1 qs -c LerpLock` is an **optional manual/debug mode**: the
process starts unlocked and waits for `ipc call lockscreen lock`. `LERP_LOCK_DAEMON=1` alone is
ignored without `LERP_LOCK_DEBUG=1`. The shipped helper does not use it.

## Appearance variant

LerpLock reads the global `appearance.variant` from `$XDG_CONFIG_HOME/lerp/config.json` and
loads the Mac token pack at lock start. `mac` uses the pack directly. `lerp` is
design-pending and reuses the Mac tokens until the Lerp design exists. Explicit lock-clock settings still win. The lock never
writes `config.json`; since it is one-shot, a variant switch applies on the next lock.

## Media

Artwork, track metadata and playback controls come strictly from MPRIS and local files. LerpLock
makes no network requests.

## Preview

```sh
LERP_LOCK_DEBUG=1 LERP_LOCK_PREVIEW=1 qs -c LerpLock
```

Draws the visual lock without requesting a real session lock. Preview and the other debug
variables are ignored unless `LERP_LOCK_DEBUG` is exactly `1`, so an inherited preview variable
cannot turn a real lock into a preview. `LERP_LOCK_CLOCK`, `LERP_LOCK_NP` and
`LERP_LOCK_ART` are preview/tuning overrides.
