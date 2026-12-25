// Plugin platform rules that can be checked without Quickshell.
// The placement and registry rules live in pure JS (plugins/Placement.js and
// plugins/Registry.js) so the bar, the settings page and these tests share one
// implementation.
const fs = require('fs'), path = require('path'), vm = require('vm');
const { resolveAsset } = require('./_siblings');
const { spawnSync } = require('child_process'), os = require('os');
const root = path.join(__dirname, '..');
const repo = path.join(root, '..', '..', '..');
const read = p => fs.readFileSync(resolveAsset(p), 'utf8');
const repoRead = p => fs.readFileSync(path.join(repo, p), 'utf8');
let bad = 0;
function fail(msg) { console.error(msg); bad++; }

function loadLibrary(file, extra) {
  const code = read(file).replace(/^\.(?:pragma|import)\b.*$/gm, '');
  const sandbox = Object.assign({ console }, extra);
  vm.createContext(sandbox);
  vm.runInContext(code, sandbox);
  return sandbox;
}

const Placement = loadLibrary('plugins/Placement.js');
const Registry = loadLibrary('plugins/Registry.js', { Placement });
const Manifest = loadLibrary('plugins/Manifest.js', { Placement });

function eq(actual, expected, what) {
  if (JSON.stringify(actual) !== JSON.stringify(expected))
    fail(what + ': expected ' + JSON.stringify(expected) + ', got ' + JSON.stringify(actual));
}
function ok(value, what) { if (!value) fail(what); }

// placement normalisation
eq(Placement.normalizeSection('left'), 'left', 'left section');
eq(Placement.normalizeSection(' LEFT '), 'left', 'left section is case/space tolerant');
eq(Placement.normalizeSection('right'), 'right', 'right section');
eq(Placement.normalizeSection('centre'), 'center', 'centre alias');
eq(Placement.normalizeSection('center-begin'), 'centerBegin', 'center-begin alias');
eq(Placement.normalizeSection('CenterEnd'), 'centerEnd', 'CenterEnd alias');
eq(Placement.normalizeSection('center_end'), 'centerEnd', 'center_end alias');
eq(Placement.normalizeSection('centrebegin'), 'centerBegin', 'centrebegin alias');
eq(Placement.normalizeSection('right-begin'), 'rightBegin', 'right-begin alias');
eq(Placement.normalizeSection('tray'), 'rightBegin', 'tray alias maps to rightBegin');
eq(Placement.normalizeSection('nope', 'right'), 'right', 'invalid section falls back');
eq(Placement.normalizeSection('nope'), null, 'invalid section with no fallback');
eq(Placement.normalizeIndex(2.6), 3, 'index rounds');
eq(Placement.normalizeIndex('2'), 0, 'non-number index becomes 0');
eq(Placement.normalizeIndex(Infinity), 0, 'infinite index becomes 0');

// effective order and dedupe
function widget(id, section) {
  return { id: id, name: id, error: '', builtin: false,
           manifest: { barWidget: { defaultSection: section || 'right' } } };
}
const a = widget('org.a', 'right'), b = widget('org.b', 'right'), c = widget('org.c', 'left');
const defaults = { 'org.a': 'right', 'org.b': 'right', 'org.c': 'left' };
let resolved = Placement.resolve([
  { id: 'org.a', section: 'left', index: 1 },
  { id: 'org.b', section: 'right', index: 0 },
  { id: 'org.a', section: 'right', index: 5 },       // duplicate placement: first wins
  { id: 'org.c', section: 'bogus', index: 9 },       // invalid section: manifest default
  null, 'junk'
], [a, b, c, a], defaults);
eq(resolved.map(r => [r.id, r.section, r.index]), [
  ['org.b', 'right', 0], ['org.c', 'left', 0], ['org.a', 'left', 1]
], 'resolve order/dedupe/default');
eq(resolved.map(r => r.descriptor.id), ['org.b', 'org.c', 'org.a'], 'duplicate descriptor id is ignored');

// index then lexical id, independent of localeCompare.
const same = Placement.resolve([], [widget('org.b'), widget('org.a'), widget('org.c')], {});
eq(same.map(r => r.id), ['org.a', 'org.b', 'org.c'], 'same index sorts by id');

// Section filters: every canonical section is exact (the bar has a centre slot).
let centered = Placement.resolve([{ id: 'org.a', section: 'centerEnd', index: 0 }], [a], defaults);
eq(Placement.forSection(centered, 'centerEnd').map(d => d.id), ['org.a'], 'exact centerEnd section');
eq(Placement.forSection(centered, 'centre-end').map(d => d.id), ['org.a'], 'section alias in forSection');
eq(Placement.forSection(centered, 'centerEnd').map(d => d.id), ['org.a'], 'centerEnd has its own section');

// setPlacement
let sp = Placement.setPlacement([
  { id: 'org.a', section: 'left', index: 0 },
  { id: 'org.a', section: 'right', index: 3 },       // stale duplicate
  { id: 'org.b', section: 'left', index: 1 }
], 'org.a', 'right', 2.4);
ok(sp.ok, 'setPlacement succeeds');
eq(sp.section, 'right', 'setPlacement normalises section');
eq(sp.index, 2, 'setPlacement rounds index');
eq(sp.placements, [
  { id: 'org.a', section: 'right', index: 2 },
  { id: 'org.b', section: 'left', index: 1 }
], 'setPlacement replaces in place and dedupes');

sp = Placement.setPlacement([{ id: 'org.b', section: 'left', index: 1 }], 'org.a', 'centre', 0);
eq(sp.placements, [
  { id: 'org.b', section: 'left', index: 1 },
  { id: 'org.a', section: 'center', index: 0 }
], 'setPlacement appends a new id');
eq(Placement.setPlacement([], '', 'left', 0).ok, false, 'empty id is rejected');
eq(Placement.setPlacement([], 'org.a', 'nope', 0).ok, false, 'invalid section is rejected');
// §7 rejects an empty id; null/undefined must not be stringified to "null"
// or "undefined" and must leave the caller's list alone.
for (const absent of [null, undefined]) {
  const rejected = Placement.setPlacement([], absent, 'right', 0);
  eq(rejected.ok, false, 'setPlacement rejects a ' + String(absent) + ' id');
  eq(rejected.placements, [], 'a ' + String(absent) + ' id produces an empty placement list');
}
const otherPlacements = [
  { id: 'org.b', section: 'bogus', index: 1 },
  { id: 'org.b', section: 'left', index: 2 }
];
sp = Placement.setPlacement(otherPlacements, 'org.a', 'right', 0);
eq(sp.placements.slice(0, 2), otherPlacements, 'moving a plugin preserves unrelated rows');
eq(Placement.placementFor(sp.placements, 'org.b'), { section: 'left', index: 2 },
   'moving another plugin preserves the first valid placement');

// Effective placement for the settings UI and `plugins place`: an installed
// descriptor with no explicit entry uses the manifest default, not null.
eq(Placement.effectiveFor([], 'org.c', 'left'), { section: 'left', index: 0 },
   'effective placement falls back to the manifest default');
eq(Placement.effectiveFor([{ id: 'org.c', section: 'centerEnd', index: 4 }], 'org.c', 'left'),
   { section: 'centerEnd', index: 4 }, 'effective placement prefers an explicit entry');
eq(Placement.effectiveFor([], 'org.c', 'bogus'), { section: 'right', index: 0 },
   'effective placement falls back to right for an unknown default');

// defaultIndex keeps e.g. lerp.clock rightmost in 'right' even when another widget sorts after it lexically
const withDefIdx = Placement.resolve(
  [],
  [widget('lerp.clock', 'right'), widget('org.example.widget', 'right')],
  { 'lerp.clock': 'right', 'org.example.widget': 'right' },
  { 'lerp.clock': 1000, 'org.example.widget': 0 }
);
eq(withDefIdx.map(r => r.id), ['org.example.widget', 'lerp.clock'], 'defaultIndex orders clock after lower-index widgets');
eq(Placement.effectiveFor([], 'lerp.clock', 'right', 1000), { section: 'right', index: 1000 },
   'effectiveFor uses defaultIndex when no explicit placement exists');

// duplicate manifest ids
function desc(id, builtin, err, dir) {
  return { id: id, builtin: builtin === true, error: err || '', dir: dir || id,
           manifest: {}, warnings: [] };
}
let dup = Registry.resolveDuplicates([
  desc('org.same', false, '', '/user/org.same'),
  desc('org.same', true, '', '/builtin/org.same')
]);
eq(dup.plugins.length, 1, 'user/builtin duplicate yields one contribution');
eq(dup.plugins[0].builtin, false, 'user plugin wins over builtin');
eq(dup.plugins[0].warnings.length, 1, 'winner carries a duplicate warning');
ok(dup.plugins[0].warnings[0].indexOf('/builtin/org.same') >= 0, 'warning names the ignored dir');

dup = Registry.resolveDuplicates([
  desc('org.same', false, '', '/user/a'),
  desc('org.same', false, '', '/user/b')
]);
eq(dup.plugins[0].dir, '/user/a', 'two user dirs: deterministic first wins');

dup = Registry.resolveDuplicates([
  desc('org.same', false, 'bad manifest', '/user/broken'),
  desc('org.same', true, '', '/builtin/good')
]);
eq(dup.plugins.length, 1, 'invalid duplicate yields one entry');
eq(dup.plugins[0].dir, '/builtin/good', 'valid builtin beats invalid user');

dup = Registry.resolveDuplicates([
  desc('org.same', true, 'bad manifest', '/builtin/broken'),
  desc('org.same', false, '', '/user/good')
]);
eq(dup.plugins[0].dir, '/user/good', 'valid user beats invalid builtin');

dup = Registry.resolveDuplicates([
  desc('org.same', true, '', '/builtin/x'),
  desc('org.other', false, '', '/user/y'),
  desc('org.same', false, '', '/user/x')
]);
eq(dup.plugins.map(d => d.dir), ['/user/x', '/user/y'], 'winner replaces the earlier slot');
dup = Registry.resolveDuplicates([
  desc('constructor', false, 'invalid id', '/user/one'),
  desc('__proto__', false, 'invalid id', '/user/two'),
  desc('constructor', false, 'invalid id', '/user/three')
]);
eq(dup.plugins.map(d => d.dir), ['/user/one', '/user/two'], 'invalid ids remain visible for diagnostics');
eq(dup.duplicates.map(d => d.dir), ['/user/three'], 'only a real matching descriptor is a duplicate');
// §5.5 resolves descriptors, which are objects (§3). A non-object row never
// reaches the host, so its handling is not pinned here.

// first-party trust provenance
// A clonedFrom marker is never sufficient by itself: user plugins must also be
// recorded in shell-owned trustedClones (written only by `lerp plugin clone`)
// and reference an installed built-in source.
let trust = [
  { id: 'lerp.clock', builtin: true, manifest: {} },
  { id: 'alice.clock', builtin: false, manifest: { clonedFrom: 'lerp.clock' } },
  { id: 'spoof.clock', builtin: false, manifest: { clonedFrom: 'lerp.clock' } },
  { id: 'bob.clock', builtin: false, manifest: { clonedFrom: 'lerp.missing' } },
  { id: 'org.third', builtin: false, manifest: {} }
];
Registry.resolveTrust(trust, ['alice.clock', 'bob.clock']);
eq(trust.map(d => d.trusted), [true, true, false, false, false], 'clone trust requires shell-owned trustedClones and installed built-in source');
trust = [{ id: 'alice.clock', builtin: false, manifest: { clonedFrom: 'lerp.clock' } }];
Registry.resolveTrust(trust, ['alice.clock']);
eq(trust[0].trusted, false, 'a clone without its source installed is not trusted');
trust = [{ id: 'alice.clock', builtin: false, manifest: { clonedFrom: 'lerp.clock' } }];
Registry.resolveTrust(trust);
eq(trust[0].trusted, false, 'self-declared clonedFrom without trustedClones is never trusted');
trust = [{ id: 'org.a', builtin: false, manifest: { clonedFrom: 42 } }];
Registry.resolveTrust(trust, ['org.a']);
eq(trust[0].trusted, false, 'non-string clonedFrom is not provenance');

// enabled default semantics and list mutations
const userOn = desc('org.user', false);
const builtinOn = desc('lerp.on', true);
const builtinOff = desc('lerp.off', true);
builtinOff.manifest = { defaultEnabled: false };
ok(!Registry.isEnabled(userOn, {}), 'user plugin is off by default');
ok(Registry.isEnabled(userOn, { enabled: ['org.user'] }), 'enabled list turns a user plugin on');
ok(Registry.isEnabled(builtinOn, {}), 'builtin plugin is on by default');
ok(!Registry.isEnabled(builtinOn, { disabled: ['lerp.on'] }), 'disabled list turns a builtin off');
ok(!Registry.isEnabled(builtinOff, {}), 'defaultEnabled:false builtin is off');
ok(Registry.isEnabled(builtinOff, { enabled: ['lerp.off'] }), 'enabled list turns defaultEnabled:false on');
ok(!Registry.isEnabled(desc('org.bad', false, 'invalid'), { enabled: ['org.bad'] }), 'invalid plugin stays off');
// §6: only the literal boolean false selects the default-off branch; other
// types are not validated and leave a built-in in its default-on branch.
const builtinStringFalse = desc('lerp.str', true);
builtinStringFalse.manifest = { defaultEnabled: 'false' };
ok(Registry.isEnabled(builtinStringFalse, {}), 'defaultEnabled string is not the false literal');
ok(!Registry.isEnabled(builtinStringFalse, { disabled: ['lerp.str'] }),
   'defaultEnabled string still honours the disabled list');
const builtinZero = desc('lerp.zero', true);
builtinZero.manifest = { defaultEnabled: 0 };
ok(Registry.isEnabled(builtinZero, {}), 'defaultEnabled 0 is not the false literal');

eq(Registry.setEnabledState({}, builtinOn, false), { enabled: [], disabled: ['lerp.on'] }, 'builtin off writes disabled');
eq(Registry.setEnabledState({}, builtinOn, true), { enabled: [], disabled: [] }, 'builtin on clears disabled');
eq(Registry.setEnabledState({}, builtinOff, true), { enabled: ['lerp.off'], disabled: [] }, 'default-off builtin on writes enabled');
eq(Registry.setEnabledState({}, builtinOff, false), { enabled: [], disabled: [] }, 'default-off builtin off writes nothing');
eq(Registry.setEnabledState({}, userOn, true), { enabled: ['org.user'], disabled: [] }, 'user on writes enabled');
eq(Registry.setEnabledState({}, userOn, false), { enabled: [], disabled: [] }, 'user off writes nothing');
eq(Registry.setEnabledState({ enabled: ['org.user', 'org.user', 'x'], disabled: ['org.user', 'y', 'y'] }, userOn, true),
   { enabled: ['x', 'org.user'], disabled: ['y'] }, 'toggle removes the other list and dedupes');

// keepLoaded / service manifests
function manifest(over) {
  return Object.assign({
    schemaVersion: 1, apiVersion: 1, id: 'org.example.weather', name: 'Weather',
    version: '1.0.0', kinds: ['panel'], entryPoints: { panel: 'Panel.qml' }
  }, over || {});
}
ok(Manifest.validate(manifest({ keepLoaded: true }), '', false).ok, 'keepLoaded true is valid');
ok(Manifest.validate(manifest({ keepLoaded: false }), '', false).ok, 'keepLoaded false is valid');
ok(!Manifest.validate(manifest({ keepLoaded: 'yes' }), '', false).ok, 'keepLoaded string is invalid');
ok(!Manifest.validate(manifest({ keepLoaded: 1 }), '', false).ok, 'keepLoaded number is invalid');
ok(Manifest.validate(manifest({ kinds: ['service'], entryPoints: { service: 'Service.qml' } }), '', false).ok,
   'service without keepLoaded still validates');
ok(!Manifest.validate(manifest({ id: 'lerp.clock' }), '', false).ok, 'user plugin cannot use lerp.*');
ok(Manifest.validate(manifest({ id: 'lerp.clock', kinds: ['service'], entryPoints: { service: 'Service.qml' } }), '', true).ok,
   'builtin lerp.* id is valid');

// A malformed settings schema must be a validation error, never an exception:
// validation runs inside the discovery loop, so one bad manifest would take
// the whole scan down.
let threw = false;
try {
  Manifest.validate(manifest({ settings: { schema: [null] } }), '', false);
} catch (e) { threw = true; }
ok(!threw, 'validate() throws on a null settings option');
ok(!Manifest.validate(manifest({ settings: { schema: [null] } }), '', false).ok,
   'null settings option must be rejected');
ok(!Manifest.validate(manifest({ apiVersion: 1.5 }), '', false).ok,
   'apiVersion must be an integer');
eq(Manifest.settingType({ settings: { schema: [{ key: 'on', type: 'bool' }] } }, 'on'), 'boolean',
   'schema bool without a default');
eq(Manifest.settingType({ settings: { schema: [{ key: 'level', type: 'int' }] } }, 'level'), 'number',
   'schema int without a default');
eq(Manifest.coerceSetting({ settings: { defaults: { on: true } } }, 'on', 'false'), false,
   'bool setting coerces a string');
eq(Manifest.coerceSetting({ settings: { schema: [{ key: 'level', type: 'int' }] } }, 'level', '12'), 12,
   'number setting coerces a string');
eq(Manifest.coerceSetting({ settings: { schema: [{ key: 'level', type: 'int' }] } }, 'level', 'nope'), undefined,
   'unparsable number is not written');
eq(Manifest.coerceSetting({ settings: { schema: [{ key: 'level', type: 'int' }] } }, 'level', ' '), undefined,
   'an empty number is not written as zero');


const pluginsQml = read('services/Plugins.qml');
const registryXml = read('services/PluginSettingsRegistry.qml');

// Behaviour of the release path: release() drops the map entry, destroys the
// store object, and the registry publication releases exactly the ids that
// disappeared.
function functionBlock(source, name) {
  const start = source.indexOf('function ' + name + '(');
  ok(start >= 0, name + ' missing');
  if (start < 0) return '';
  let depth = 1, i = source.indexOf('{', start) + 1;
  while (i < source.length && depth) {
    if (source[i] === '{') depth++;
    else if (source[i] === '}') depth--;
    i++;
  }
  return source.slice(start, i);
}
{
  const destroyed = [], released = [];
  const sandbox = {
    stores: { keep: { destroy() {} }, gone: { destroy() { destroyed.push('gone'); } } },
    root: {
      _refs: Object.create(null),
      _retired: Object.create(null),
      revision: 0,
      settingsRegistry: {
        stores: { keep: {}, gone: {} },
        release(id) { released.push(id); return true; }
      }
    }
  };
  vm.createContext(sandbox);
  vm.runInContext(functionBlock(registryXml, 'release'), sandbox);
  ok(sandbox.release('gone') === true, 'release() did not drop the store');
  ok(!('gone' in sandbox.stores) && ('keep' in sandbox.stores), 'release() dropped the wrong entry');
  eq(destroyed.length, 1, 'release() left the store object alive');
  ok(sandbox.release('missing') === false, 'release() reports success for an unknown id');
  vm.runInContext(functionBlock(pluginsQml, 'releaseRemovedStores'), sandbox);
  sandbox.releaseRemovedStores([{ id: 'keep' }]);
  eq(released.join(','), 'gone', 'releaseRemovedStores released the wrong ids');
}

// Behaviour of the command host: list() is JSON-safe and run() resolves by
// plugin/command id, forwarding a throwing plugin to the log instead of the
// IPC caller. A failed Loader simply contributes no entries; the host is a
// data source and has no error row (Spotlight and `plugins commands` show the
// commands that loaded).
{
  const cmdSrc = read('services/PluginCommands.qml');
  const ran = [];
  const loaders = [
    { descriptor: { id: 'p1' }, item: { commands: () => [
      { id: 'a', title: 'Alpha', subtitle: 'sub', icon: 'i', run: () => ran.push('a') },
      { id: 'b' }
    ] } },
    { descriptor: { id: 'p2' }, item: { commands: () => { throw new Error('boom'); } } },
    { descriptor: { id: 'p3' }, item: {} }
  ];
  const box = { console, host: { count: loaders.length, itemAt: i => loaders[i] } };
  vm.createContext(box);
  vm.runInContext(['entries', 'commandsOf', 'list', 'run']
    .map(name => functionBlock(cmdSrc, name)).join('\n'), box);
  const rows = box.list();
  eq(rows.map(r => r.id), ['a', 'b'], 'command list dropped a command or kept a failed loader');
  eq(rows[0], { id: 'a', pluginId: 'p1', title: 'Alpha', subtitle: 'sub', icon: 'i' },
     'command list is not JSON-safe');
  eq(rows[1], { id: 'b', pluginId: 'p1', title: 'b', subtitle: '', icon: '' },
     'command title fallback');
  box.run('p1', 'a');
  eq(ran.join(','), 'a', 'command run did not call the plugin function');
  box.run('p1', 'b');
  box.run('missing', 'a');
  eq(ran.join(','), 'a', 'a missing/throwing command ran anyway');
}

// Behaviour of the service host status/list: a failed load or start is visible
// in the report instead of claiming a healthy mount, and "running" means
// mounted for a service without that property.
{
  const svcSrc = read('services/PluginService.qml');
  const loader = { item: null };
  const box = { console,
                entry: { loadFailed: false, startFailed: false, descriptor: { id: 's' },
                         get mountedItem() { return loader.item; } },
                loader };
  vm.createContext(box);
  vm.runInContext(functionBlock(svcSrc, 'statusText'), box);
  eq(box.statusText(), 'loading', 'unloaded service status');
  box.entry.loadFailed = true;
  eq(box.statusText(), 'error: failed to load', 'failed service load status');
  box.entry.loadFailed = false;
  box.loader.item = {};
  eq(box.statusText(), 'mounted', 'service without running/status');
  box.loader.item = { running: false };
  eq(box.statusText(), 'stopped', 'stopped service status');
  box.loader.item = { status: () => 'custom' };
  eq(box.statusText(), 'custom', 'service status() is not reported');
  box.loader.item = { status: () => { throw new Error('boom'); } };
  eq(box.statusText(), 'error', 'throwing service status()');
  box.entry.startFailed = true;
  box.loader.item = { running: true };
  eq(box.statusText(), 'error: start() failed', 'failed service start is hidden');

  const listBox = { console, host: { count: 3, itemAt: i => [
    { descriptor: { id: 'on' }, serviceItem: () => ({ running: true }), statusText: () => 'running' },
    { descriptor: { id: 'mounted' }, serviceItem: () => ({}), statusText: () => 'mounted' },
    { descriptor: { id: 'failed' }, serviceItem: () => null, statusText: () => 'error: failed to load' }
  ][i] } };
  vm.createContext(listBox);
  vm.runInContext(functionBlock(svcSrc, 'list'), listBox);
  eq(listBox.list(), [
    { id: 'on', running: true, status: 'running' },
    { id: 'mounted', running: true, status: 'mounted' },
    { id: 'failed', running: false, status: 'error: failed to load' }
  ], 'service list shape');
}

// Behaviour of the themes report fallback: the persisted selection may name a
// disabled/removed theme; the report must name the effective one and flag the
// substitution, or `plugins themes` claims a missing id is active.
{
  const box = { root: {
    themeSelection: 'gone',
    themes: [{ id: 'a', name: 'A', version: '1', builtin: false },
             { id: 'b', name: 'B', version: '2', builtin: true }]
  } };
  vm.createContext(box);
  vm.runInContext(functionBlock(pluginsQml, 'themesReport'), box);
  let report = JSON.parse(box.themesReport());
  eq([report.selected, report.requested, report.fellBack],
     ['a', 'gone', true], 'missing theme selection did not fall back explicitly');
  eq(report.themes.map(t => t.selected), [true, false], 'fallback theme row is not selected');
  box.root.themeSelection = 'b';
  report = JSON.parse(box.themesReport());
  eq([report.selected, report.fellBack], ['b', false], 'matching theme selection is reported as a fallback');
  box.root.themeSelection = '';
  report = JSON.parse(box.themesReport());
  eq([report.selected, report.fellBack], ['', false], 'empty theme selection is not the shell default');
  box.root.themeSelection = 'gone';
  box.root.themes = [];
  report = JSON.parse(box.themesReport());
  eq([report.selected, report.fellBack], ['', true], 'no enabled theme did not fall back to the shell defaults');
}

for (const file of ['services/PluginOverlay.qml', 'services/PluginMenu.qml']) {
  const src = read(file);
  ok(!/WidgetScreens\.primary/.test(src),
     file + ' still reads the non-singleton WidgetScreens.primary');
  if (file === 'services/PluginOverlay.qml') {
    ok(/\bscreen:\s*scope\.activeScreen\b/.test(src)
       && /\bHyprland\.focusedMonitor\b/.test(src)
       && /\bDisplayService\.primaryScreen\(\)/.test(src),
       file + ' does not resolve activeScreen via focused monitor with DisplayService.primaryScreen() fallback');
  } else {
    ok(/\bscreen:\s*DisplayService\.primaryScreen\(\)/.test(src),
       file + ' does not resolve the primary via DisplayService.primaryScreen()');
  }
}
{
  const box = { Quickshell: { screens: [] }, monitorPrimary: '' };
  vm.createContext(box);
  vm.runInContext(functionBlock(read('services/DisplayService.qml'), 'primaryScreen'), box);
  const edp = { name: 'eDP-1' }, hdmi = { name: 'HDMI-1' };
  box.Quickshell.screens = [edp, hdmi];
  box.monitorPrimary = 'HDMI-1';
  ok(box.primaryScreen() === hdmi, 'DisplayService.primaryScreen() does not resolve the configured primary output');
  box.monitorPrimary = 'missing';
  ok(box.primaryScreen() === edp, 'DisplayService.primaryScreen() does not fall back to the first output');
  box.monitorPrimary = '';
  ok(box.primaryScreen() === edp, 'DisplayService.primaryScreen() has no first-output fallback without a primary');
  box.Quickshell.screens = [];
  ok(box.primaryScreen() === null, 'DisplayService.primaryScreen() returns a screen when none exist');
}

if (bad) process.exit(1);
console.log('plugins: ok');
