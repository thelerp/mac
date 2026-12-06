# Third-party notices

This file records imported or derived material, bundled assets, and runtime dependencies used
by `mac`. Full license texts live in [`LICENSES/`](LICENSES/).

`mac` is licensed under the GNU General Public License v3.0 or later (`GPL-3.0-or-later`);
see [`LICENSE`](LICENSE). Upstream MIT-licensed components and SIL OFL-1.1 fonts retain their
copyright and license notices below.

## Imported or derived material

| Component | Origin | License | Notes | Notice |
| --- | --- | --- | --- | --- |
| Shell tree (`config/quickshell/Mac`) | [`0-ss/MacShell`](https://github.com/0-ss/MacShell) | MIT, Copyright (c) 2026 Rickky (0-ss) and vSuol | Derived shell surfaces (`Dock`, `Bar`, `Desktop`, and Mac UI components) retain the MIT notice alongside Lerp-authored UI primitives and shell helpers. | `config/quickshell/Mac/LICENSE`, `LICENSES/MIT-MacShell.txt` |
| Settings app (`config/quickshell/LerpSettings`) | Adapted from the settings tree of [`0-ss/MacShell`](https://github.com/0-ss/MacShell) into a standalone app | MIT, Copyright (c) 2026 Rickky (0-ss) and contributors | Pages, panes, models (`BarModel.qml`, `DockModel.qml`), `settings/SettingsRegistry.js`, and translations retain the MIT notice alongside Lerp-authored standalone app facades and backend. | `LICENSES/MIT-MacShell.txt` |
| Lock screen (`config/quickshell/LerpLock`) | [`0-ss/MacShell`](https://github.com/0-ss/MacShell) (`MacLock/` directory) | MIT, Copyright (c) 2026 Rickky (0-ss) and contributors | `LockScreen.qml`, visual components, shaders, and translations retain the MIT notice alongside Lerp-authored lock settings, launcher, watchdog, sleep hook, and core state files. | `config/quickshell/LerpLock/LICENSE`, `LICENSES/MIT-MacShell.txt` |
| Open Runde fonts | [Open Runde](https://github.com/lauridskern/open-runde) | SIL OFL-1.1; Copyright 2023 Laurids Kern; based on Inter, Copyright (c) 2016 The Inter Project Authors | Bundled font binaries under `Mac/assets/fonts/` and `LerpLock/fonts/`. | `config/quickshell/Mac/assets/fonts/OFL.txt`, `LICENSES/OFL-1.1.txt` |
| Hugeicons | [Hugeicons](https://hugeicons.com) | MIT, Copyright (c) 2024 Halal Labs | Iconography references in shell UI components. | `LICENSES/MIT-Hugeicons.txt` |

## Runtime dependencies (not vendored)

| Dependency | License | Use |
| --- | --- | --- |
| [Quickshell](https://github.com/quickshell-mirror/quickshell) | LGPL-3.0 | Shell, Settings app, and lock screen runtime |
| Qt 6 | LGPL-3.0 / GPL-3.0 alternatives | QML, QtQuick, and `SettingsCore` C++ runtime (used under LGPL) |
| PipeWire, BlueZ, NetworkManager, UPower, PAM | Various system licenses | Desktop and lock services used over standard system interfaces |

Keep these notices with redistributed copies and do not remove copyright lines. If you
believe material here is misattributed, open an issue before redistributing.
