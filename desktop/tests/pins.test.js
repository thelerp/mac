// Dock pin-state regression tests. The QML helpers are pure functions, so we
// extract them from Dock.qml and run them in a small VM with a fake
// DesktopEntries singleton. No Quickshell/QML runtime is needed.
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const root = path.join(__dirname, '..');
const src = fs.readFileSync(path.join(root, 'components/dock/DockPinStore.qml'), 'utf8')
  + '\n' + fs.readFileSync(path.join(root, 'Dock.qml'), 'utf8');
const dockUi = fs.readFileSync(path.join(root, 'components/DockWindow.qml'), 'utf8')
  + '\n' + fs.readFileSync(path.join(root, 'components/dock/DockListModel.qml'), 'utf8')
  + '\n' + fs.readFileSync(path.join(root, 'components/dock/DockCell.qml'), 'utf8');
let bad = 0;
function fail(msg) { console.error('pins: ' + msg); bad++; }
function eq(actual, expected, msg) {
  const a = JSON.stringify(actual), e = JSON.stringify(expected);
  if (a !== e) fail(msg + '\n  expected ' + e + '\n  got      ' + a);
}
function ok(cond, msg) { if (!cond) fail(msg); }

// ── balanced function extraction (string/comment aware) ──────────────────
function skipString(s, i) {
  const q = s[i];
  for (i++; i < s.length; i++) {
    if (s[i] === '\\') { i++; continue; }
    if (s[i] === q) return i + 1;
  }
  return i;
}
function skipLineComment(s, i) { while (i < s.length && s[i] !== '\n') i++; return i; }
function skipBlockComment(s, i) {
  const end = s.indexOf('*/', i + 2);
  return end < 0 ? s.length : end + 2;
}
function fn(name) {
  const m = new RegExp('function\\s+' + name + '\\s*\\(').exec(src);
  if (!m) { fail('missing function ' + name); return ''; }
  const start = src.indexOf('{', m.index);
  if (start < 0) { fail('missing body for ' + name); return ''; }
  let depth = 0;
  for (let i = start; i < src.length; i++) {
    const c = src[i];
    if (c === '"' || c === "'" || c === '`') { i = skipString(src, i) - 1; continue; }
    if (c === '/' && src[i + 1] === '/') { i = skipLineComment(src, i + 2) - 1; continue; }
    if (c === '/' && src[i + 1] === '*') { i = skipBlockComment(src, i + 2) - 1; continue; }
    if (c === '{') depth++;
    else if (c === '}' && --depth === 0) return src.slice(m.index, i + 1);
  }
  fail('unbalanced body for ' + name);
  return '';
}

// ── fake desktop database ────────────────────────────────────────────────
const apps = [
  { id: 'Alacritty' },
  { id: 'firefox' },
  { id: 'org.gnome.Nautilus' },
  { id: 'code' }
];
const DesktopEntries = {
  byId: id => apps.find(e => e.id === id) || null,
  applications: { values: apps }
};

const sandbox = { DesktopEntries, console };
vm.createContext(sandbox);
vm.runInContext([
  fn('pinKey'), fn('dedupePins'), fn('pinEntry'), fn('canonicalPins'),
  fn('togglePin'), fn('reorderPinned'), fn('resetAppsSlot'), fn('pinApp'), fn('setDockDropRect'), fn('canPinAt'),
  'var pinned = [];',
  'var items = [];',
  'var dockDropRects = ({});',
  'var lastPersist = null;',
  'function persistPins(list) { lastPersist = list; }'
].join('\n'), sandbox);
const run = code => vm.runInContext(code, sandbox);

// ── pinKey / dedupe / canonical ──────────────────────────────────────────
eq(run('pinKey("Firefox.Desktop")'), 'firefox', 'pinKey strips .desktop case-insensitively');
eq(run('pinKey("org.gnome.Nautilus")'), 'org.gnome.nautilus', 'pinKey lowercases');
eq(run('dedupePins(["Firefox","firefox.desktop","Alacritty","alacritty.desktop"])'),
   ['Firefox', 'Alacritty'], 'dedupePins collapses suffix/case duplicates, first wins');
eq(run('pinEntry("alacritty").id'), 'Alacritty', 'pinEntry resolves wrong-case ids');
eq(run('pinEntry("Firefox.desktop").id'), 'firefox', 'pinEntry resolves suffixed ids');
eq(run('pinEntry("does-not-exist")'), null, 'pinEntry rejects unknown ids');
eq(run('canonicalPins(["alacritty.desktop","Firefox","ghost.desktop"])'),
   ['Alacritty', 'firefox', 'ghost.desktop'],
   'canonicalPins canonicalises installed ids and keeps unknown ids');
eq(run('canonicalPins(["__APPS","a","__apps"])'), ['__apps', 'a'],
   'canonicalPins normalises the Apps sentinel once');

// ── togglePin (context menu + Settings > Apps) ───────────────────────────
run('pinned = ["Firefox","firefox.desktop","Alacritty"]; lastPersist = null;');
run('togglePin({ key: "firefox", entry: { id: "firefox" } })');
eq(sandbox.lastPersist, ['Alacritty'], 'togglePin removes a pinned app and every duplicate');

run('pinned = ["Alacritty"]; lastPersist = null;');
run('togglePin({ key: "firefox", entry: { id: "firefox" } })');
eq(sandbox.lastPersist, ['Alacritty', 'firefox'], 'togglePin adds an unpinned app exactly once');

run('pinned = ["Alacritty"]; lastPersist = null;');
run('togglePin({ key: "code", entry: null })');
eq(sandbox.lastPersist, ['Alacritty'], 'togglePin refuses running-only apps without a desktop entry');

run('pinned = ["Firefox"]; lastPersist = null;');
run('togglePin({ key: "firefox", entry: { id: "firefox" } })');
eq(sandbox.lastPersist, [], 'togglePin on the only pinned running app removes it');

// ── drag-to-pin helper (Spotlight app dropped on the Dock) ──────────────
run('pinned = []; lastPersist = null;');
eq(run('pinApp({ id: "firefox" })'), true, 'pinApp refuses a valid desktop entry');
eq(sandbox.lastPersist, ['firefox'], 'pinApp appends an unpinned entry once');
run('pinned = ["firefox"]; lastPersist = null;');
eq(run('pinApp({ id: "Firefox" })'), true, 'pinApp returns true for an already-pinned entry');
eq(sandbox.lastPersist, null, 'pinApp does not rewrite an existing pin');
run('pinned = ["a", "b"]; lastPersist = null;');
eq(run('pinApp({ id: "mid" }, 1)'), true, 'pinApp accepts an insertion index');
eq(sandbox.lastPersist, ['a', 'mid', 'b'], 'pinApp inserts the entry at the requested pinned position');
run('setDockDropRect("DP-1", { x: 0, y: 1000, width: 1920, height: 80 });');
eq(run('canPinAt("DP-1", 10, 1010)'), true, 'the Dock drop strip accepts a point inside it');
eq(run('canPinAt("DP-1", 10, 900)'), false, 'the Dock drop strip rejects a point above it');
eq(run('canPinAt("DP-2", 10, 1010)'), false, 'the Dock drop strip is per screen');

// ── reorderPinned ────────────────────────────────────────────────────────
const appItem = id => ({ kind: 'app', key: id, pinned: true, entry: { id } });
// DockWindow calls the three-argument form with its window-local item list
// (`host.reorderPinned(win.localItems, from, to)`). Keep a global `items` list
// that differs from the source argument so ignoring it cannot pass.
function reorder(pinned, local, from, to, globalItems) {
  run('pinned = ' + JSON.stringify(pinned) + '; items = ' + JSON.stringify(globalItems || []) + '; lastPersist = null;');
  run('reorderPinned(' + JSON.stringify(local) + ', ' + from + ', ' + to + ')');
  return sandbox.lastPersist;
}
const decoy = [appItem('d'), appItem('c'), appItem('b'), appItem('a')];
eq(reorder(['a','b','__apps','c','d'], [
  appItem('a'), appItem('b'),
  { kind: 'app', key: '__apps', pinned: true, special: 'apps' },
  appItem('c'), appItem('d')
], 0, 3, decoy),
   ['b', '__apps', 'c', 'a', 'd'],
   'reorderPinned moves a pinned app around Apps without losing ids');

eq(reorder(['a','b','ghost'], [
  appItem('a'), appItem('b'),
  { kind: 'sep', key: 'sep:win' },
  { kind: 'app', key: 'run', pinned: false, entry: { id: 'run' } }
], 1, 0, [appItem('x'), appItem('y')]),
   ['b', 'a', 'ghost'],
   'reorderPinned keeps unknown pins and ignores running-only cells');

eq(reorder(['a','b'], [
  appItem('a'), appItem('b'),
  { kind: 'sep', key: 'sep:win' },
  { kind: 'app', key: '__apps', pinned: false, special: 'apps' }
], 3, 1, [appItem('b'), appItem('a')]),
   ['a', '__apps', 'b'],
   'reorderPinned moves Apps out of its default tail into the pinned block');

eq(reorder(['a','a.desktop','b'], [appItem('a'), appItem('b')], 0, 1, [appItem('b'), appItem('a')]),
   ['b', 'a'], 'reorderPinned does not duplicate alias pins');

// The source argument is the window-local list, not the global dock model: a
// different global order must not change the move, and global-only pins stay
// in the tail.
eq(reorder(['a','b','c','d'], [appItem('b'), appItem('a'), appItem('c')], 0, 2, decoy),
   ['a', 'c', 'b', 'd'],
   'reorderPinned ignores the global items list for the window-local source');

// The two-argument form remains a test/helper shim: source = the global list.
run('pinned = ["a","b"]; items = [' + JSON.stringify(appItem('a')) + ',' + JSON.stringify(appItem('b')) + ']; lastPersist = null;');
run('reorderPinned(0, 1)');
eq(sandbox.lastPersist, ['b', 'a'], 'the two-argument reorderPinned form still uses the global items list');

run('pinned = ["__apps","a"]; lastPersist = null;');
run('resetAppsSlot()');
eq(sandbox.lastPersist, ['a'], 'resetAppsSlot removes the Apps slot');

// Enumerated drag cases: every non-empty subset, Apps absent or at each slot,
// an optional ghost pin and an alias; every valid from/to pair. The same
// explicit local source as DockWindow is passed, with a different global list.
const pool = ['a', 'b', 'c', 'd'];
const decoyItems = [appItem('x'), appItem('y')];
for (let mask = 1; mask < (1 << pool.length); mask++) {
  const base = pool.filter((_, i) => mask & (1 << i));
  for (let appsAt = -1; appsAt <= base.length; appsAt++) {
    for (const ghost of [false, true]) {
      for (const alias of [false, true]) {
        const chosen = base.slice();
        if (appsAt >= 0) chosen.splice(appsAt, 0, '__apps');
        if (alias) chosen.push(base[0] + '.desktop');
        if (ghost) chosen.push('ghost');
        const visible = [];
        const seen = new Set();
        for (const id of chosen) {
          if (id === '__apps') visible.push({ kind: 'app', key: '__apps', pinned: true, special: 'apps' });
          else if (pool.includes(id) && !seen.has(id)) { seen.add(id); visible.push(appItem(id)); }
        }
        const local = visible.concat([{ kind: 'sep', key: 'sep:run' },
                                      { kind: 'app', key: 'run', pinned: false, entry: { id: 'run' } }]);
        const want = [...new Set(chosen.map(k => run('pinKey(' + JSON.stringify(k) + ')')))];
        for (let from = 0; from < visible.length; from++) {
          for (let to = 0; to <= visible.length; to++) {
            const got = reorder(chosen, local, from, to, decoyItems);
            ok(Array.isArray(got), 'enumerated reorder did not persist a list');
            if (!Array.isArray(got)) continue;
            const keys = got.map(k => run('pinKey(' + JSON.stringify(k) + ')'));
            eq([...keys].sort(), [...want].sort(), 'enumerated reorder lost or duplicated a pin key');
            eq(new Set(keys).size, keys.length, 'enumerated reorder produced a duplicate');
          }
        }
      }
    }
  }
}

// ── source-level guards (behaviour that lives in QML signals) ────────────
ok(/root\.pinned\.slice\(\)/.test(src) && /if \(!have\) out\.push\(e\.id\)/.test(src),
   'dock.pin() is additive (no toggle)');
ok(/function pin\(id: string\)[\s\S]*?root\.pinEntry\(id\)/.test(src),
   'dock.pin() resolves ids case-insensitively');
ok(/function unpin\(id: string\)[\s\S]*?pinKey\(root\.pinned\[i\]\) !== key/.test(src),
   'dock.unpin() removes every matching id');
ok(/sig\.push\([^\n]*it\.pinned/.test(dockUi),
   'dock item signature includes pinned, so Settings > Apps refreshes after a removal');
ok(/canonicalPins\(a\)/.test(src) && /pinReloadPending/.test(src) && /onSaveFailed/.test(src),
   'FileView load/write guard canonicalises and recovers from a stale echo');
ok(/function pinApp\(entry, at\)[\s\S]{0,500}out\.splice\(pos, 0, entry\.id\)[\s\S]{0,100}persistPins\(out\)/.test(src),
   'pinApp is additive, inserts at the requested index and does not toggle an existing pin');
ok(/setDockDropRect\(screenInfo\.name, dockDropRect\)/.test(dockUi),
   'DockWindow publishes its drop strip');
ok(/property real pinGap: pinGapTarget\s*\n\s*Behavior on pinGap \{/.test(dockUi) &&
   /width: row\.width \+ (?:win\.)?host\.hPad \* 2 \+ win\.dDockPluginsRoom \+ win\.pinGap\b/.test(dockUi) &&
   /horizontalCenterOffset: -win\.dDockPluginsRoom \/ 2 - win\.pinGap \/ 2/.test(dockUi) &&
   /readonly property real pinShift: (?:cell\.)?pinSide \* (?:cell\.)?dockWindow\.pinGap/.test(dockUi) &&
   /Translate \{ x: cell\.dx \+ cell\.pinShift \}/.test(dockUi) &&
   /onPinGapChanged: if \(pinGap <= 0 && !gapWanted\) pinGapIndex = -1/.test(dockUi) &&
   !/pinGapW|pinSettle|Behavior on width|__pinGap/.test(dockUi),
   'drag-to-pin: one animated pinGap drives glass width, row centre and cell shift (no sideways drift), index latched while closing');
ok(/onDropped:[\s\S]{0,260}drop\.accept\(Qt\.CopyAction\)[\s\S]{0,400}if \(!(?:cell\.)?dockWindow\.gapWanted\) \{[^}]*(?:cell\.)?host\.openDroppedFiles\(cell\.cellData, drop\.urls\)/.test(dockUi),
   'the Dock drops files onto the app cell that accepted them');
ok(/onEntered:[\s\S]{0,400}dropSpring\.restart\(\)/.test(dockUi) &&
   /onTriggered: if \(!(?:cell\.)?dockWindow\.gapWanted\) (?:cell\.)?host\.springApp\(cell\.cellData/.test(dockUi),
   'a file held over an app spring-loads it (but not over the pinned-paths gap)');
ok(/var tail = \[\];\s*for \(var pf = 0; pf < pinnedFolders\.length; pf\+\+\)/.test(src) &&
   !/prefix\.push\(\{ kind: isFile/.test(src),
   'pinned folders/files live right of the separator, before Apps and Trash');
ok(/function onDockChanged\(\)\s*\{[\s\S]*?if \(saveTimer\.running\)[\s\S]*?saveTimer\.stop\(\);[\s\S]*?root\.saveSettings\(\);[\s\S]*?root\.applyFromStore\(\);/.test(src),
   'a store reload writes pending local Dock edits first, so a fresh pin is never reverted');
const spotlight = fs.readFileSync(path.join(root, 'components/SpotlightWindow.qml'), 'utf8');
ok(/dragGhostLoader\.startAppPin\(cell\.e/.test(spotlight) && /appPinGhost\.start\(entry/.test(spotlight) &&
   /(?:spotWin\.)?dock\.dropPin\((?:spotWin\.)?screenInfo\.name\)/.test(spotlight) &&
   /(?:spotWin\.)?dock\.beginPinDrag\((?:spotWin\.)?screenInfo\.name/.test(spotlight) &&
   /readonly property var dock: host && host\.hub \? host\.hub\.dock : null/.test(spotlight),
   'Spotlight drags Applications through the shared hub Dock and pins at the live insertion index');
ok(/page\.dock\.togglePin\(appRow\.modelData\)/.test(
     fs.readFileSync(path.join(root, '..', 'settings', 'settings/pages/apps/ApplicationsPage.qml'), 'utf8')),
   'Settings > Apps removes through togglePin');

// ── persistence normalises once and never applies a stale echo ───────────
eq(run('canonicalPins([""])'), [], 'canonicalPins drops empty ids');
eq(run('canonicalPins(["ghost.desktop", "ghost"])'), ['ghost.desktop'],
   'canonicalPins dedupes an uninstalled id by its pin key, first wins');
ok(/function persistPins\(list\)\s*\{\s*var out = canonicalPins\(list\)/.test(src),
   'persistPins writes uncanonicalised ids');
ok(/writingPins = true;[\s\S]{0,120}pinWriteTimer\.restart\(\);[\s\S]{0,120}store\.setText\(json\)/.test(src),
   'persistPins does not arm the write guard before setText');
ok(/if \(root\.writingPins\)[\s\S]{0,500}pinReloadPending = true/.test(src),
   'a stale pin read during a write is applied instead of deferred');
ok(/var changed = JSON\.stringify\(d\) !== JSON\.stringify\(root\.pinned\);[\s\S]{0,120}var dirty = JSON\.stringify\(d\) !== JSON\.stringify\(a\);[\s\S]{0,120}if \(!changed && !dirty\) return;[\s\S]{0,220}if \(dirty\) root\.persistPins\(d\); else root\.rebuild\(\);/.test(src),
   'a loaded pin file is not normalised exactly once');
ok(/function pin\(id: string\): void \{[\s\S]{0,420}if \(!have\) out\.push\(e\.id\)/.test(src),
   'dock.pin is not idempotent');

// ── drag-to-pin from a file manager ──────────────────────────────────────
{
  const dropCtx = { pinnedFolders: ['/home/user/Downloads'], pinnedApps: [],
    pinEntry: id => { const k = String(id).replace(/\.desktop$/i, '').toLowerCase(); return apps.find(e => e.id.toLowerCase() === k) || null; },
    pinApp: e => { dropCtx.pinnedApps.push(e.id); return true; } };
  // declared functions become properties of the context and read pinnedFolders/pinEntry/pinApp as its globals
  vm.runInNewContext(fn('urlToPath') + '\n' + fn('pinDroppedUrls'), dropCtx);
  eq(dropCtx.urlToPath('file:///home/user/My%20Docs/'), '/home/user/My Docs', 'file URL decodes and drops the trailing slash');
  eq(dropCtx.urlToPath('https://example.com/a'), '', 'non-file URLs are ignored');
  const pinnedSomething = dropCtx.pinDroppedUrls(['file:///home/user/Downloads', 'file:///home/user/report.pdf',
    'file:///home/user/report.pdf', 'file:///usr/share/applications/firefox.desktop', 'file:///tmp/unknown.desktop']);
  ok(pinnedSomething, 'pinDroppedUrls reports that it pinned something');
  eq(dropCtx.pinnedFolders, ['/home/user/Downloads', '/home/user/report.pdf', '/tmp/unknown.desktop'],
     'dropped paths are appended once; a known .desktop file pins its app instead');
  eq(dropCtx.pinnedApps, ['firefox'], 'a dropped .desktop file pins the matching app');
  ok(!dropCtx.pinDroppedUrls(['file:///home/user/Downloads']), 'dropping an already pinned path changes nothing');
  dropCtx.pinDroppedUrls(['file:///home/user/Music'], 1);
  eq(dropCtx.pinnedFolders, ['/home/user/Downloads', '/home/user/Music', '/home/user/report.pdf', '/tmp/unknown.desktop'],
     'a drop at the gap inserts at that position');
}
ok(/function fileDragEnter\(drag, xInUi\) \{\s*drag\.accept\(Qt\.CopyAction\)/.test(dockUi) &&
   /DropArea \{\s*id: fileDrop[\s\S]{0,600}ui\.fileDragEnter\(drag/.test(dockUi) &&
   /function fileDropPin\(drop\) \{[\s\S]{0,200}(?:win\.)?host\.beginDropCommit\(\);\s*ui\.fileDrag = false;\s*var ok = (?:win\.)?host\.pinDroppedUrls\(drop\.urls, inZone \? at : undefined\);\s*(?:win\.)?host\.endDropCommit\(\);/.test(dockUi) &&
   /!tearing && !fileDrag/.test(dockUi),
   'the whole Dock accepts file-manager drops as Copy, reveals an auto-hidden Dock and swaps the gap for the new cell in one update');
ok(/var mode = pinHere \? "app" : \(ui\.fileDrag \? "path" : ""\)/.test(dockUi) &&
   /readonly property real pinGapTarget: gapWanted \?/.test(dockUi) &&
   /pinGapIndex = gapAt >= 0 \? gapAt : \(afterIdx >= 0 \? afterIdx : lastIdx \+ 1\)/.test(dockUi),
   'a file-manager drag opens the same animated gap among the pinned folders and files');
ok(/kind: isFile \? "file" : "folder"/.test(src) && /cell\.cellData\.kind === "file"\) \{\s*(?:cell\.)?host\.openPinnedFile/.test(dockUi),
   'pinned plain files become "file" cells that open with xdg-open');

ok(/^import Lerp.Files$/m.test(src) && /PathInfo\.info\(p\)/.test(src) && /target: PathInfo/.test(src) && !/python/.test(src),
   'pinned paths are described natively (LerpFiles.PathInfo), with no Python helper');

// ── spring-loading & file drop onto dock items ───────────────────────────
{
  const activated = [], execs = [], dispatches = [], launched = [];
  const winA = { activated: true, activate() { activated.push('A'); } };
  const winB = { activated: false, activate() { activated.push('B'); } };
  const winMin = { activated: false, activate() { activated.push('MIN'); } };
  const springCtx = {
    launching: {},
    pruneTimer: { restart() {} },
    Quickshell: { execDetached(args) { execs.push(args); } },
    Hyprland: { dispatch(cmd) { dispatches.push(cmd); } },
    Paths: { bin(n) { return '/bin/' + n; } },
    pinKey: s => String(s || '').replace(/\.desktop$/i, '').toLowerCase(),
    hyprFor: tl => tl === winMin ? { address: '0x123', minimized: true } : null,
    windowsFor: k => k === 'nautilus' ? [winA, winB] : (k === 'firefox' ? [winB] : []),
    orderWindows: list => list.slice(),
    lookup: id => id === 'firefox' ? { id: 'firefox', command: ['firefox', '%U'] } : null,
    launchDesktopEntry: de => launched.push(de.id),
    appOf: () => '',
  };
  vm.runInNewContext(
    fn('urlToPath') + '\n' + fn('raiseWindow') + '\n' + fn('springApp') + '\n' + fn('openDroppedFiles'),
    springCtx
  );
  springCtx.springApp({ kind: 'app', key: 'firefox', entry: { id: 'firefox' } }, 'DP-1');
  eq(activated, ['B'], 'springApp raises the running window of a docked app cell');
  springCtx.springApp({ kind: 'app', key: 'nautilus', entry: { id: 'nautilus' } }, 'DP-1');
  eq(activated, ['B', 'B'], 'springApp switches to another window when the first window of that app is already active');
  springCtx.springApp({ kind: 'win', tl: winMin }, 'DP-1');
  eq(dispatches[0], 'hl.dsp.focus({ window = "address:0x123" })', 'springApp restores a minimized window tile via Hyprland.dispatch');
  eq(execs.length, 0, 'springApp restores a minimized window without spawning a subprocess');
  springCtx.springApp({ kind: 'app', key: 'kitty', entry: { id: 'kitty' } }, 'DP-1');
  eq(launched, ['kitty'], 'springApp launches an unlaunched app cell using its desktop entry');
  springCtx.openDroppedFiles({ kind: 'app', key: 'firefox', entry: { id: 'firefox' } }, ['file:///tmp/a.pdf']);
  eq(execs[0], ['firefox', '/tmp/a.pdf'], 'openDroppedFiles unwraps the dock cell desktop entry');
}

if (bad) { console.error('pins: ' + bad + ' failure(s)'); process.exit(1); }
console.log('pins: ok');
