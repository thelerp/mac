# Contributing to mac

Contributions are welcome when they keep the Mac shell frontend, Settings app, and
lock screen reproducible, XDG-aware, and testable offline.

## Ground rules

1. **Keep lock isolation intact.** `config/quickshell/LerpLock/` runs as its own Quickshell
   process (`qs -c LerpLock`) so a shell crash never takes down the session lock.
2. **One writer for `config.json`.** `SettingsCore` (in `core`) inside the main shell
   owns writes to `config.json`. `LerpSettings` stays read-only and routes edits through shell IPC.
3. **Use XDG paths only.** Resolve user and asset paths through `LerpCore`'s `Paths` singleton
   and standard `${XDG_*:-...}` variables; never hardcode machine-specific paths or personal data.
4. **Keep `ui/` independent.** Components under `config/quickshell/Mac/ui/` must not
   import services; pass data and callbacks via properties or signals.
5. **Respect licenses and notices.** Keep upstream MIT and SIL OFL-1.1 notices intact and
   record any new third-party asset in `THIRD_PARTY_NOTICES.md` and `LICENSES/`.

## Style

- **QML:** four spaces; use UI tokens from `ui/Theme.qml` rather than raw colours or
  hardcoded durations (`config/quickshell/Mac/docs/UI-KIT.md`).
- **Shell scripts:** POSIX `sh` where possible (`bash` only when arrays or `[[ ]]` are
  needed); keep `shellcheck --severity=warning` clean.
- **Commits:** `area: short summary` (e.g. `shell:`, `settings:`, `lock:`).

## Running tests

Before opening a pull request, run the full standalone suite (with `../core` present or `LERP_CORE_DIR` set):

```sh
sh tests/run.sh
```

To also exercise cross-repo parity checks (Hyprland config, session helpers, `lerp-dev`
tools, and window plugin option parity), point at sibling checkouts:

```sh
LERP_CORE_DIR=../core \
LERP_DIR=../lerp \
HYPRDECOR_DIR=../hyprdecor \
sh tests/run.sh
```

Narrow commands while iterating:

```sh
cd config/quickshell/Mac && sh tools/test.sh
cd config/quickshell/Mac && sh tools/qmllint.sh
sh tests/lock-core.test.sh && sh tests/lock-watchdog.test.sh
```
