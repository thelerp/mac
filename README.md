# mac

Desktop shell for Lerp on Hyprland and Quickshell, built on [`core`](https://github.com/thelerp/core).

Ships the menu bar, dock, Spotlight, Control Center, Settings app, lock screen (`LerpLock`), and greeter frontend (`LerpGreeter`). Shared services, plugin runtime, settings schema, C++ `SettingsCore` modules, and CLI helpers live in `core`.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/desktop-dark.webp">
  <source media="(prefers-color-scheme: light)" srcset="assets/desktop-light.webp">
  <img alt="mac desktop shell" src="assets/desktop-dark.webp">
</picture>

<p align="center">
  <sub><a href="assets/desktop-dark.webp">Dark</a> · <a href="assets/desktop-light.webp">Light</a></sub>
</p>

## Layout

| Path | Contents |
| --- | --- |
| `config/quickshell/Mac/` | Main shell (`Bar`, `Dock`, `Desktop`, `ui/`, shaders, variants, tests) |
| `config/quickshell/LerpSettings/` | Standalone Settings app (`qs -c LerpSettings`) |
| `config/quickshell/LerpLock/` | Isolated lock screen (`qs -c LerpLock`, watchdog, pre-sleep hook, shaders) |
| `config/quickshell/LerpGreeter/` | `greetd` greeter UI (pairs with `greeter`'s `LerpGreeterBackend`) |
| `config/quickshell/LerpSurfaceKit/` | Shared QML primitives, shaders, and fonts for `LerpLock` and `LerpGreeter` |
| `scripts/build-shaders.sh` | Compiles `.frag`/`.vert` shaders via Qt 6 `qsb` |
| `tests/` | Offline test runner (`tests/run.sh`), lock, greeter UI, sync, and shader tests |

## Requirements

- [`core`](https://github.com/thelerp/core) (`LerpCore`, `SettingsCore` C++ modules, plugins, CLI helpers)
- Quickshell (`qs`) and Qt 6 (`qt6-base`, `qt6-declarative`, `qt6-shadertools`, `qt6-svg`, `qt6-multimedia`)
- Node.js, `jq`, POSIX `sh` for tests (`shellcheck` optional)

## Build & test

Run the test suite (uses `../core` by default or `LERP_CORE_DIR`):

```sh
sh tests/run.sh
```

Covers shell static/runtime tests, `qmllint`, shader compilation, lock screen IPC/watchdog/sleep-hook tests, greeter UI checks, and offscreen glass shader checks.

Rebuild Qt 6 `.qsb` shaders:

```sh
sh scripts/build-shaders.sh
```

## Related repos

Part of the [Lerp](https://github.com/thelerp) stack alongside [`core`](https://github.com/thelerp/core), [`lerp`](https://github.com/thelerp/lerp), [`greeter`](https://github.com/thelerp/greeter), [`hyprdecor`](https://github.com/thelerp/hyprdecor), and [`hyprlerp`](https://github.com/thelerp/hyprlerp).

Cross-repo checks look in `../` by default and accept these env overrides:

| Variable | Default | Used for |
| --- | --- | --- |
| `LERP_CORE_DIR` | `../core` | `LerpCore`, `settings-core`, schema, `bin/` |
| `LERP_DIR` | `../lerp` | Hyprland Lua config, session scripts, `manifest.toml`, `lerp-dev` |
| `HYPRDECOR_DIR` | `../hyprdecor` | Plugin option parity checks |
| `LERP_DEV` | `PATH` → `$LERP_DIR/build/tools/lerp-dev` | Native `lerp-dev` checks |

Missing sibling repos are skipped cleanly instead of failing standalone runs.

## Credits & license

`GPL-3.0-or-later`, see [`LICENSE`](LICENSE), [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md), and [`LICENSES/`](LICENSES/). Parts of the shell, settings, and lock screen derive from [MacShell](https://github.com/0-ss/MacShell) (MIT, Rickky and contributors); bundled fonts and icons keep their MIT and SIL OFL-1.1 notices.
