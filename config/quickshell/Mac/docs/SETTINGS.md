# Settings: standalone app → router → page → store

One Settings app, one configuration writer. The app is a separate Quickshell process
(`org.lerp.Settings`); the shell no longer hosts a Settings window.

```
config/quickshell/LerpSettings/
  shell.qml               AppId, font/token bindings, IPC, SettingsWindow
  SettingsFacade.qml      thin facade over the C++ SettingsCore store
  BarFacade.qml           store-backed bar values, PipeWire audio, live shell actions
  DockFacade.qml          store-backed Dock values, live display actions
  settings/
    SettingsWindow.qml    chrome: frame, sidebar, search, page host
    SettingsRouter.qml    route stack and Loader lifecycle
    SettingsRegistry.js   route tree (ids, parents, components)
    SettingsSearchIndex.js row-level search index and focus ids
    SettingsContext.qml   ctx facade: facades, store, router methods
    PageBase.qml          page host: scroll + gutters + optional hub hero
    GroupPage.qml         hero + child list for a real hub route
    pages/**              native pages (Network, Bluetooth, Displays, Sound, …)
    panes/**              shared Dock/Behavior subpanes
  assets/                 logo, bundled Open Runde faces, OFL
  ui/                     I18n and the font helper used by the pages
```

The settings schema lives in `core` (`qml/LerpCore/settings/schema/`):

```
defaults.json   canonical section key/value data embedded by the C++ core
schema.json     types, ranges, enums and globalOnly policy layered over those keys
```

`core/settings-core/` (`SettingsCore`, `SettingsStore`) owns loading, validation, migration,
the 450 ms debounce, atomic `QSaveFile` writes, unknown-key quarantine, diagnostics and
per-monitor overlay files. The Settings app starts its store in read-only mode and
queues writes through the shell's `config` IPC; the shell is the config file writer.
`LerpCore`'s `Settings.qml` is a thin facade; it has no file I/O and no migration
copy. Scriptable writes go through `lerp-config` → the shell `config` IPC.

## Entry points

- Desktop entry: `applications/org.lerp.Settings.desktop`
- Launcher: `lerp-settings` (`--pane <id>`, `--toggle` hides an open window)
- Shell IPC: `qs -c Lerp ipc call settings open|toggle|pane <id>`
  (handled by `LerpCore`'s `SettingsIpc.qml`, launched through `Dock.openPrefs`)
- CLI: `lerp-config open [page]`

Every path ends at `lerp-settings`, which raises the running instance through the app's
`settingsapp` IPC or starts `qs -c LerpSettings`.

## Route model

The registry is data. A route has:

```js
{
  id: "wifi", title: "Wi-Fi", section: "network", parent: "",
  group: false, component: "pages/network/WifiPage.qml",
  glyph: "", wg: "wifi", keywords: "…", description: "…"
}
```

- `component` is relative to `settings/`; the router loads it directly.
- `group: true` has no component. A group is a sidebar hub only when it has at least
  four child pages (`isHub()`); sparse groups are flattened so the sidebar shows their
  leaves directly. `GroupPage.qml` renders a hub hero and child list.
- `hidden: true` keeps detail routes out of search and the sidebar (e.g.
  `wifi-details`, `bt-device`, `display-monitor`).
- `navigation()` is the sidebar list; `landing()` resolves sparse-group deep links
  (IPC, Dock) to their first real child. `Desktop` is currently the only real hub.

There is no content toolbar: no repeated page title, no back/forward row. The sidebar
selection is the page identity. Hub pages add a hero card; leaf pages start
directly with cards. Page content uses the full pane width minus 24 px gutters.

Pages navigate with `ctx.push(id, props)`, `ctx.pop()`, `ctx.back()`,
`ctx.forward()`, `ctx.replace()`, `ctx.reset()`. A detail route receives its data in
`routeProps`:

```qml
ctx.push("wifi-details", { ssid: "Home" })
```

Routes use string ids. The shell IPC and Dock launch `lerp-settings` with a route id;
the standalone app resolves it through `SettingsRegistry`.

## The context

Pages never see the shell's `Dock`/`Bar`. They receive one object:

| Member | Meaning |
|---|---|
| `ctx.settings` | `SettingsFacade` over the C++ store |
| `ctx.bar`, `ctx.dock` | read-only `BarModel`/`DockModel` views over the facades |
| `ctx.setBar(key, value)` / `ctx.setDock(key, value)` | schema-checked write path |
| `ctx.configDir` | `$XDG_CONFIG_HOME/lerp` |
| `ctx.plugins` | plugin descriptors and manifest settings schema from shell IPC |
| `ctx.pluginThemes`, `ctx.setPluginTheme(id)` | enabled themes and live theme selection through shell IPC |
| `ctx.route`, `ctx.routeProps`, `ctx.routeId`, `ctx.canBack` | current route |
| `ctx.push/pop/back/forward/replace/reset/home` | navigation |
| `ctx.searchQuery`, `ctx.openSearch/closeSearch/setSearchQuery` | search state |
| `ctx.resetAll()` | reset the shell settings |

`BarFacade` reads audio through PipeWire and uses the shell's `live` IPC for Wi-Fi,
Bluetooth, brightness and clearing notifications. `DockFacade` uses the same IPC for
display state and actions, and the Dock IPC for application pins.
Menu bar plugin state and placement also come from the shell's plugin registry.
Manifest option edits go through the shell's shared per-plugin settings store;
plugin-provided QML settings pages are not hosted by the standalone app.
Brightness is unavailable in the UI until the shell reports a working backend. Wallpaper
listing/apply is local (reads the directory and calls
`awww`/the setwall script).

## Search

- `SettingsRegistry.search(q)` searches page title, description, keywords and parent.
- `SettingsSearchIndex.js` maps setting names to `{ route, focus }`; results open the
  page with `routeProps.focus`.
- `SettingsWindow.keySearch(q)` falls back to every key in the store defaults.
- Native pages bind `highlight: routeProps.focus === "…"` on the matching `Field`;
  `ui/Field.qml` draws the accent highlight.

## Adding a native page

1. Create `settings/pages/<section>/<Page>.qml` using `PageBase` and UI controls.
2. Add a route to `SettingsRegistry.js` with `component: "pages/…"`.
3. Add detail routes with `parent: "<page>"` and `hidden: true`; pass data in
   `ctx.push(id, props)`.
4. Add searchable rows to `SettingsSearchIndex.js`; use focus ids on the rows.
5. Run `sh tools/test.sh` and `sh tools/qmllint.sh`.

## Adding a setting

1. Add the default to `core/qml/LerpCore/settings/schema/defaults.json` and the
   type/range/enum/globalOnly policy to `schema.json`.
2. Rebuild: `settings-core/build.sh --test --prefix "$XDG_DATA_HOME/lerp/qml"` (in `core`).
3. Add the UI and, if it changes the persisted shape, a migration in `core/settings-core/`.
4. Update `docs/theming.md` and `config/lerp/config.example.json` in `lerp` for user-facing
   defaults.

Do not write `config.json` from a page or a helper. The scriptable path is
`lerp-config`, which calls the running shell's `config` IPC.
