// The settings store is the single writer. This test locks the schema to what
// the running surfaces actually persist and apply, and keeps every settings
// page on the ctx facade (no live Bar/Dock reach-through).
const fs = require('fs');
const path = require('path');
const { coreDir, resolveAsset } = require('./_siblings');
const vm = require('vm');

const root = path.join(__dirname, '..');
const read = p => fs.readFileSync(resolveAsset(p), 'utf8');
// The UI (window, context, plugin list) lives in the standalone Settings app.
const appSettings = path.join(root, '..', 'settings', 'settings');
const readApp = p => fs.readFileSync(path.join(appSettings, p), 'utf8');
let bad = 0;
function fail(msg) { console.error(msg); bad++; }

// small source scanners (string/comment aware)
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
function extractBalanced(s, from, open = '{', close = '}') {
  const start = s.indexOf(open, from);
  if (start < 0) return null;
  let depth = 0;
  for (let i = start; i < s.length; i++) {
    const c = s[i];
    if (c === '"' || c === "'" || c === '`') { i = skipString(s, i) - 1; continue; }
    if (c === '/' && s[i + 1] === '/') { i = skipLineComment(s, i + 2) - 1; continue; }
    if (c === '/' && s[i + 1] === '*') { i = skipBlockComment(s, i) - 1; continue; }
    if (c === open) depth++;
    else if (c === close && --depth === 0) return s.slice(start, i + 1);
  }
  return null;
}
function afterFunction(s, name) {
  const m = new RegExp('function\\s+' + name + '\\s*\\(').exec(s);
  return m ? m.index + m[0].length : -1;
}
function evalArray(text) { return vm.runInNewContext('(' + text + ')'); }
function evalObject(text) { return vm.runInNewContext('(' + text + ')'); }

// Remove string literals and comments so keyword scans cannot match user-facing
// text (e.g. I18n.tr("Settings")) or comments.
function stripStringsAndComments(s) {
  let out = '';
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"' || c === "'" || c === '`') { i = skipString(s, i) - 1; out += ' '; continue; }
    if (c === '/' && s[i + 1] === '/') { i = skipLineComment(s, i + 2) - 1; continue; }
    if (c === '/' && s[i + 1] === '*') { i = skipBlockComment(s, i) - 1; continue; }
    out += c;
  }
  return out;
}

// Find the block that declares `id: <id>` (for MultiEffect source / mask audits).
function itemBlockById(src, id) {
  const at = new RegExp('\\bid\\s*:\\s*' + id + '\\b').exec(src);
  if (!at) return null;
  const decl = /\b(Item|Rectangle|Image|Loader|ShaderEffectSource|MultiEffect|AnimatedImage|TextInput|Text|Column|Row|Flickable|GridView)\s*\{/g;
  let start = -1, type = '', m;
  while ((m = decl.exec(src)) && m.index < at.index) { start = m.index; type = m[1]; }
  if (start < 0) return null;
  const block = extractBalanced(src, src.indexOf('{', start));
  return block ? { type, block } : null;
}

// Root-level property declarations and their default expressions. Used both to
// check that a written key is a live property and that Settings' defaults really
// mirror the surface's own defaults.
function rootPropertyLiterals(src) {
  const out = new Map();
  const lines = src.split('\n');
  const re = /^ {4}(?:readonly\s+|default\s+)?property\s+([A-Za-z_]\w*)(?:\s*<[^>]*>)?\s+(\w+)\s*:\s*(.*)$/;
  const scan = (line) => {
    let depth = 0, quote = null;
    for (let j = 0; j < line.length; j++) {
      const c = line[j];
      if (quote) { if (c === '\\') j++; else if (c === quote) quote = null; continue; }
      if (c === '"' || c === "'" || c === '`') { quote = c; continue; }
      if (c === '/' && line[j + 1] === '/') break;
      if (c === '/' && line[j + 1] === '*') {
        const end = line.indexOf('*/', j + 2);
        if (end < 0) { j = line.length; } else j = end + 1;
        continue;
      }
      if ('([{'.includes(c)) depth++;
      else if (')]}'.includes(c)) depth--;
    }
    return depth;
  };
  for (let i = 0; i < lines.length; i++) {
    const m = re.exec(lines[i]);
    if (!m) continue;
    let expr = m[3];
    let depth = scan(expr);
    let k = i + 1;
    while (depth > 0 && k < lines.length) { expr += '\n' + lines[k]; depth = scan(lines[k]); k++; }
    let value, ok = false;
    try { value = vm.runInNewContext('(' + expr + '\n)'); ok = true; } catch (e) { /* computed binding */ }
    out.set(m[2], { type: m[1], value, ok });
  }
  return out;
}


// Declared QML properties and functions (the live surface's API).
function qmlMembers(src) {
  const props = new Set(), fns = new Set();
  const prop = /^\s*(?:readonly\s+|default\s+)?property\s+(?:var|bool|int|real|double|string|color|url|list|alias|[A-Z]\w*(?:<[^>]*>)?)\s+(\w+)/gm;
  let m;
  while ((m = prop.exec(src))) props.add(m[1]);
  const fn = /\bfunction\s+(\w+)\s*\(/g;
  while ((m = fn.exec(src))) fns.add(m[1]);
  return { props, fns };
}
// A model facade: explicit members only (`readonly property var x`, `function x`).
function modelMembers(src) {
  const props = new Set(), fns = new Set();
  const prop = /readonly\s+property\s+var\s+(\w+)/g;
  let m;
  while ((m = prop.exec(src))) props.add(m[1]);
  const fn = /\bfunction\s+(\w+)\s*\(/g;
  while ((m = fn.exec(src))) fns.add(m[1]);
  return { props, fns };
}

// the canonical defaults
const settingsSrc = read('services/Settings.qml');
const coreRoot = coreDir() || path.join(root, '..', '..', '..');
const coreSrc = fs.readFileSync(path.join(coreRoot, 'settings-core/src/SettingsStore.cpp'), 'utf8');
const defaultsDoc = JSON.parse(read('settings/schema/defaults.json'));
if (defaultsDoc.defaults.bar.fontFamily !== 'Inter') {
  fail('defaults.json: the default UI font is not Inter');
}
for (const dedup of ['darkMode', 'appearanceMode', 'accent', 'fontFamily', 'wallpaperPath']) {
  if (Object.prototype.hasOwnProperty.call(defaultsDoc.defaults.dock, dedup)) {
    fail('defaults.json: dock still duplicates canonical bar key: ' + dedup);
  }
}
const allDefaults = defaultsDoc.defaults;
function defaultsOf(name) {
  const sectionOf = {
    defaultsBar: 'bar', defaultsDock: 'dock', defaultsWidgets: 'widgets',
    defaultGlass: 'glass', defaultTokens: 'tokens', defaultsPlugins: 'plugins',
    defaultsTitlebars: 'titlebars', defaultsInput: 'input', defaultsPower: 'power',
    defaultsNotifications: 'notifications', defaultsSpotlight: 'spotlight',
    defaultsSystem: 'system'
  };
  const section = sectionOf[name];
  if (!section || !allDefaults[section]) {
    fail('settings/schema/defaults.json: missing section for ' + name + '()');
    return {};
  }
  return JSON.parse(JSON.stringify(allDefaults[section]));
}
const defaultsBar = defaultsOf('defaultsBar');
const defaultsDock = defaultsOf('defaultsDock');
const defaultsWidgets = defaultsOf('defaultsWidgets');
const defaultsGlass = defaultsOf('defaultGlass');

// A store default must have the same type and (when the surface declares a
// literal default) the same value as the live property it mirrors.
function checkDefaultsMatch(section, defaults, surfaceSrcs, surfaceName, exempt = new Set()) {
  const srcs = Array.isArray(surfaceSrcs) ? surfaceSrcs : [surfaceSrcs];
  const decls = new Map();
  for (const src of srcs) {
    for (const [k, v] of rootPropertyLiterals(src)) {
      if (!decls.has(k)) decls.set(k, v);
    }
  }
  const typeOf = { bool: 'boolean', int: 'number', real: 'number', double: 'number', string: 'string', color: 'string', url: 'string' };
  for (const [key, value] of Object.entries(defaults)) {
    const d = decls.get(key);
    if (!d) {
      if (!exempt.has(key)) fail(`${surfaceName}: no root property for defaults${section}.${key}`);
      continue;
    }
    const want = typeOf[d.type];
    if (want && typeof value !== want) {
      fail(`Settings.defaults${section}.${key} is ${typeof value}, but ${surfaceName} declares ${d.type}`);
    }
    if (d.ok) {
      const a = JSON.stringify(d.value), b = JSON.stringify(value);
      if (a !== b) fail(`Settings.defaults${section}.${key} is ${b}, but ${surfaceName} defaults to ${a}`);
    }
  }
}

// Bar reads Settings.bar reactively (no local settingKeys mirror) and forwards shared services.
const shellBarSrc = read('Bar.qml');
const barFacadeSrc = readApp('../BarFacade.qml');
const barOwnerSrcs = [
  shellBarSrc,
  barFacadeSrc,
  read('services/AppearanceService.qml'),
  read('services/GamingService.qml'),
  read('services/HyprConfigService.qml')
];
for (const gone of ['settingKeys', 'saveTimer', 'applyFromStore']) {
  if (new RegExp('\\b' + gone + '\\b').test(shellBarSrc)) {
    fail('Bar.qml still carries removed mirror member: ' + gone);
  }
}
const barOwnApi = qmlMembers(shellBarSrc);
const barApi = { props: new Set(barOwnApi.props), fns: new Set(barOwnApi.fns) };
for (let i = 1; i < barOwnerSrcs.length; i++) {
  const extra = qmlMembers(barOwnerSrcs[i]);
  for (const p of extra.props) barApi.props.add(p);
  for (const f of extra.fns) barApi.fns.add(f);
}

// Dock: _dockKeys / dirty-key saveSettings() / applySettings() and live API
const shellDockSrc = read('Dock.qml');
function dockKeyList() {
  const m = /readonly\s+property\s+var\s+_dockKeys\s*:\s*/.exec(shellDockSrc);
  if (!m) { fail('Dock.qml: missing _dockKeys'); return []; }
  const arr = extractBalanced(shellDockSrc, m.index + m[0].length, '[', ']');
  if (!arr) { fail('Dock.qml: cannot parse _dockKeys'); return []; }
  try { return evalArray(arr); } catch (e) { fail('Dock.qml: _dockKeys is not valid JS'); return []; }
}
const dockSaved = dockKeyList();
const dockApplied = dockSaved;
if (!/function\s+saveSettings\s*\([\s\S]*?_dirtyKeys[\s\S]*?Settings\.patch\("dock",\s*o\)/.test(shellDockSrc)) {
  fail('Dock.qml: saveSettings() must patch only _dirtyKeys');
}
if (!/function\s+applySettings\s*\([\s\S]*?_dockKeys/.test(shellDockSrc)) {
  fail('Dock.qml: applySettings() must iterate _dockKeys');
}
const dockApi = qmlMembers(shellDockSrc);
for (const k of dockSaved) {
  if (!Object.prototype.hasOwnProperty.call(defaultsDock, k)) fail('Settings.defaultsDock misses a Dock key: ' + k);
  if (!dockApi.props.has(k)) fail('Dock key is not a live property: ' + k);
}
// The policy-affected values stay user-owned: saveSettings()/applySettings()
// always carry them, while the effective policy is applied on read.
for (const k of ['desktopIcons', 'showThumbs', 'windowCapture', 'magnificationEnabled', 'bounceOnLaunch']) {
  if (!dockSaved.includes(k)) fail('Dock._dockKeys no longer persists user-owned ' + k);
}

// defaults mirror the live surfaces
// wpPairLight/wpPairDark are persisted wallpaper-pair state consumed directly
// by WallpaperService; serif/mono/icon/cursor keys are mirrored in defaults.bar
// for the appearance domain and are not rendered on the bar surface.
checkDefaultsMatch('Bar', defaultsBar, barOwnerSrcs, 'Bar.qml',
                   new Set(['wpPairLight', 'wpPairDark',
                            'serifFontFamily', 'monoFontFamily',
                            'iconTheme', 'cursorTheme', 'cursorSize']));
checkDefaultsMatch('Dock', defaultsDock, shellDockSrc, 'Dock.qml');

// one Liquid Glass policy, no per-surface duplicates
// Retired per-surface style/quality keys must not reappear in a persisted
// schema, or two surfaces could disagree again.
const retiredGlass = ['barStyle', 'barGlass', 'glassOpacity', 'glassRim', 'glassGrain',
  'glassLiquid', 'glassBlur', 'barBgOpacity', 'glassRealtime', 'liveWallGlass',
  'glassDebug', 'wallGlass', 'material', 'reduceTransparency'];
const retiredDockGlass = ['dockStyle', 'glassOpacity', 'glassRim', 'glassGrain',
  'glassLiquid', 'glassBlur', 'glassDebug', 'glassLive'];
for (const k of retiredGlass) {
  if (Object.prototype.hasOwnProperty.call(defaultsBar, k)) fail('Settings.defaultsBar still exposes retired glass key: ' + k);
}
for (const k of retiredDockGlass) {
  if (Object.prototype.hasOwnProperty.call(defaultsDock, k)) fail('Settings.defaultsDock still exposes retired glass key: ' + k);
  if (dockSaved.includes(k)) fail('Dock.saveSettings() still persists retired glass key: ' + k);
  if (dockApplied.includes(k)) fail('Dock.applySettings() still applies retired glass key: ' + k);
}
if (!Object.prototype.hasOwnProperty.call(defaultsGlass, 'enabled')) fail('Settings.defaultGlass has no enabled master');
if (defaultsGlass.enabled !== true) fail('Liquid Glass must default to on');
if (defaultsGlass.reduceTransparency !== false) fail('defaultGlass.reduceTransparency must default to false');
if (defaultsDoc.schemaVersion !== 1) {
  fail('settings/schema/defaults.json schemaVersion is not 1');
}
const hasLegacyPersist = /QJsonObject SettingsStore::buildObject\(\) const[\s\S]*?_version[\s\S]*?Defaults::instance\(\)\.schemaVersion\(\)/.test(coreSrc);
const hasGlassGetter = /QVariantMap SettingsStore::glass\(\) const[\s\S]*?LerpSchema::Glass::Section/.test(coreSrc)
  || (/X\(\s*glass\s*,\s*Glass\s*\)/.test(coreSrc)
      && /QVariantMap SettingsStore::name\(\) const[\s\S]*?LerpSchema::Pascal::Section/.test(coreSrc));
const hasDaemonGlass = /int SettingsStore::schemaVersion\(\) const[\s\S]*?Defaults::instance\(\)\.schemaVersion\(\)/.test(coreSrc)
  && hasGlassGetter;
if (!hasLegacyPersist && !hasDaemonGlass) {
  fail('the C++ SettingsStore does not expose the glass section with schemaVersion');
}
if (!Object.prototype.hasOwnProperty.call(allDefaults, 'glass') || !/reset\(const QString &section\)[\s\S]*?Defaults::instance\(\)\.section\(section\)/.test(coreSrc)) {
  fail('the C++ SettingsStore.reset does not restore the glass section');
}
if (/\bFileView\b|saveTimer/.test(settingsSrc)) {
  fail('services/Settings.qml still owns a FileView writer; SettingsCore is the writer');
}
if (!/import Lerp.Settings/.test(settingsSrc) || !/SettingsStore\.patch\(section, obj\)/.test(settingsSrc)
    || !/SettingsStore\.reset\(section\)/.test(settingsSrc)) {
  fail('services/Settings.qml is not a facade over the SettingsCore store');
}
for (const fn of ['defaultsBar', 'defaultsDock', 'defaultGlass', 'defaultsWidgets',
  'defaultsTitlebars', 'defaultsPlugins', 'defaultTokens', 'defaultsInput',
  'defaultsPower', 'defaultsNotifications', 'defaultsSpotlight', 'defaultsSystem',
  'get', 'set', 'patch', 'reset', 'reload']) {
  if (!new RegExp('function\\s+' + fn + '\\s*\\(').test(settingsSrc)) {
    fail('Settings facade is missing ' + fn + '()');
  }
}

// derivation is behavioural, not just strings
function qmlFunction(name) {
  const at = afterFunction(settingsSrc, name);
  if (at < 0) { fail('Settings.qml: missing ' + name + '()'); return ''; }
  const body = extractBalanced(settingsSrc, at);
  if (!body) { fail('Settings.qml: cannot parse ' + name + '()'); return ''; }
  const start = settingsSrc.lastIndexOf('function', at);
  const bodyStart = settingsSrc.indexOf('{', at);
  return settingsSrc.slice(start, bodyStart + body.length);
}
const glassSandbox = {};
vm.createContext(glassSandbox);
vm.runInContext(qmlFunction('resolveGlassMode'), glassSandbox);
function modeOf(glass, profile) { glassSandbox.g = glass; glassSandbox.p = profile; return vm.runInContext('resolveGlassMode(g, p)', glassSandbox); }
function eq(got, want, what) { if (JSON.stringify(got) !== JSON.stringify(want)) fail('glass: ' + what + ' (got ' + JSON.stringify(got) + ', want ' + JSON.stringify(want) + ')'); }

eq(modeOf({ enabled: true }, 'full'), 'liquid', 'enabled + full profile must be liquid');
eq(modeOf({ enabled: true, reduceTransparency: true }, 'full'), 'frost', 'reduce transparency must be flat frost');
eq(modeOf({ enabled: true }, 'lite'), 'frost', 'the lite profile must be flat frost');
eq(modeOf({ enabled: false, reduceTransparency: true }, 'full'), 'none', 'master off must win over accessibility');
eq(modeOf(null, 'full'), 'none', 'a missing policy must not enable glass');
eq(modeOf({ enabled: true, style: 'frost' }, 'full'), 'frost', 'explicit frost style must resolve to frost');
eq(modeOf({ enabled: true, style: 'nonsense' }, 'full'), 'liquid', 'unknown styles fall back to liquid');

// Clamping and normalization are C++ store responsibilities; assert no second
// QML copy exists in Settings.qml.
for (const gone of ['clampNum', 'merge', 'normalizeGlass', 'migrateGlass']) {
  if (new RegExp('function\\s+' + gone + '\\s*\\(').test(settingsSrc)) {
    fail('Settings.qml still carries a second ' + gone + '() implementation');
  }
}

// page access audit
const paneDir = path.join(appSettings, 'panes');
const panes = fs.readdirSync(paneDir).filter(f => f.endsWith('.qml'));
const barModel = modelMembers(readApp('BarModel.qml'));
const dockModel = modelMembers(readApp('DockModel.qml'));
const modelFor = { bar: barModel, dock: dockModel };
const defaultsFor = {
  bar: defaultsBar,
  dock: defaultsDock,
  input: defaultsOf('defaultsInput'),
  power: defaultsOf('defaultsPower'),
  notifications: defaultsOf('defaultsNotifications'),
  spotlight: defaultsOf('defaultsSpotlight'),
  system: defaultsOf('defaultsSystem'),
  titlebars: defaultsOf('defaultsTitlebars')
};
// Settings pages read ctx.bar, which BarModel proxies to the standalone
// BarFacade, not the live shell Bar. Validate the proxies against the object
// they actually reach.
const barFacadeApi = qmlMembers(barFacadeSrc);
const apiFor = { bar: barFacadeApi, dock: dockApi };
const barWriteApi = {
  props: new Set([...barApi.props, ...barFacadeApi.props]),
  fns: new Set([...barApi.fns, ...barFacadeApi.fns]),
};
const setKeys = {
  bar: new Set(), dock: new Set(), input: new Set(), power: new Set(),
  notifications: new Set(), spotlight: new Set(), system: new Set(), titlebars: new Set()
};
const setterSection = {
  setBar: 'bar', setDock: 'dock', setInput: 'input', setPower: 'power',
  setNotifications: 'notifications', setSpotlight: 'spotlight',
  setSystem: 'system', setTitlebars: 'titlebars'
};

// Every facade member must reach a real property/function on the surface the
// settings app actually uses (BarFacade/DockModel); the computed helpers are the
// only exceptions. This keeps a page from reading a dead wrapper.
const modelComputed = new Set(['settingsOpen', 'closeSettings', 'pluginsAvailable']);
for (const [section, model] of [['bar', barModel], ['dock', dockModel]]) {
  for (const member of model.props) {
    if (!apiFor[section].props.has(member) && !modelComputed.has(member)) {
      fail(`${section === 'bar' ? 'BarModel' : 'DockModel'}.${member} is not a live ${section === 'bar' ? 'Bar' : 'Dock'} property`);
    }
  }
  for (const member of model.fns) {
    if (!apiFor[section].fns.has(member) && !modelComputed.has(member)) {
      fail(`${section === 'bar' ? 'BarModel' : 'DockModel'}.${member}() is not a live ${section === 'bar' ? 'Bar' : 'Dock'} function`);
    }
  }
}

function qmlFiles(dir, base) {
  const out = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) out.push(...qmlFiles(full, path.join(base, entry.name)));
    else if (entry.name.endsWith('.qml')) out.push({ rel: path.join(base, entry.name), full });
  }
  return out;
}
const nativePages = qmlFiles(path.join(appSettings, 'pages'), 'pages');
const audited = panes.map(file => ({
  label: 'pane ' + file, file,
  src: fs.readFileSync(path.join(paneDir, file), 'utf8')
})).concat(nativePages.map(p => ({
  label: 'page ' + p.rel, file: path.basename(p.rel),
  src: fs.readFileSync(p.full, 'utf8')
})));

for (const entry of audited) {
  const file = entry.file;
  const src = entry.src;

  // Every write/read goes through the facade.
  const setRe = /ctx\.(setBar|setDock|setInput|setPower|setNotifications|setSpotlight|setSystem|setTitlebars|setState)\s*\(\s*(?!["'])/g;
  if (setRe.test(src)) fail(`${entry.label}: ctx.set* called with a non-literal key`);
  for (const m of src.matchAll(/ctx\.(setBar|setDock|setInput|setPower|setNotifications|setSpotlight|setSystem|setTitlebars)\s*\(\s*["']([^"']+)["']/g)) {
    setKeys[setterSection[m[1]]].add(m[2]);
  }
  // setLook() writes canonical bar look properties (accent/fontFamily).
  for (const m of src.matchAll(/ctx\.dock\.setLook\(\s*["']([^"']+)["']/g)) setKeys.bar.add(m[1]);
  if (/ctx\.dock\.setLook\(\s*(?!["'])/.test(src)) fail(`${entry.label}: ctx.dock.setLook called with a non-literal key`);
  for (const m of src.matchAll(/ctx\.(bar|dock)\.([A-Za-z_]\w*)/g)) {
    const section = m[1], member = m[2];
    if (!modelFor[section].props.has(member) && !modelFor[section].fns.has(member)) {
      fail(`${entry.label}: ctx.${section}.${member} is not in ${section === 'bar' ? 'BarModel' : 'DockModel'}`);
    }
  }
  // No write into a live surface, not even through a nested model member.
  if (/ctx\.(bar|dock)\.[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*\s*=(?!=)/.test(src)) {
    fail(`${entry.label}: writes a read-only model/surface; use a ctx method`);
  }
  if (/\bMac(Bar|Dock|Widgets)\b/.test(src)) fail(`${entry.label}: references a live Bar/Dock/Widgets`);

  // Pages talk to the host only through ctx: no services import, no direct
  // registry/store access, and no poking the Settings window.
  const code = stripStringsAndComments(src);
  if (/^\s*import\s+["'][^"']*\/services["']/m.test(src)) fail(`${entry.label}: imports services directly`);
  if (/\bPlugins\b/.test(code)) fail(`${entry.label}: references the plugin registry directly`);
  if (/\bSettings\b/.test(code)) fail(`${entry.label}: references the Settings singleton directly`);
  if (/ctx\.(bar|dock)\.settingsWindow/.test(code)) fail(`${entry.label}: touches settingsWindow; use ctx.dock.closeSettings()`);
  if (/settingsWindow\s*(?:\.\w+)?\s*=(?!=)/.test(code)) fail(`${entry.label}: writes settingsWindow state`);

  // MultiEffect re-draws its source: the source must be hidden (or the page
  // gets a double image with square corners), and a mask must be a real
  // texture provider (ShaderEffectSource / Image / layered item).
  for (const m of src.matchAll(/\bMultiEffect\s*\{/g)) {
    const block = extractBalanced(src, m.index + m[0].length - 1);
    if (!block) continue;
    const line = src.slice(0, m.index).split('\n').length;
    const source = /\bsource\s*:\s*([A-Za-z_]\w*)/.exec(block);
    if (!source) { fail(`${entry.label}:${line}: MultiEffect has no source`); continue; }
    const sourceItem = itemBlockById(src, source[1]);
    if (!sourceItem) { fail(`${entry.label}:${line}: MultiEffect source ${source[1]} not found`); continue; }
    if (!/\bvisible\s*:\s*false\b/.test(sourceItem.block) && !/\bopacity\s*:\s*0(?:\.0*)?\b/.test(sourceItem.block)) {
      fail(`${entry.label}:${line}: MultiEffect source ${source[1]} is visible (double draw)`);
    }
    const mask = /\bmaskSource\s*:\s*([A-Za-z_]\w*)/.exec(block);
    if (mask) {
      const maskItem = itemBlockById(src, mask[1]);
      if (!maskItem) fail(`${entry.label}:${line}: maskSource ${mask[1]} not found`);
      else if (!['ShaderEffectSource', 'Image'].includes(maskItem.type) && !/layer\.enabled\s*:\s*true/.test(maskItem.block)) {
        fail(`${entry.label}:${line}: maskSource ${mask[1]} is not a texture provider`);
      }
    }
  }

  // UI contract.
  const isNonVisualBackend = /^\s*QtObject\s*\{/m.test(code);
  if (!['DockAppearancePage.qml', 'DockBehaviorPage.qml'].includes(file) && !isNonVisualBackend && !/import UI/.test(src)) {
    fail(`${entry.label}: does not import UI`);
  }
  if (/^\s*import\s+QtQuick\.Controls/m.test(src)) fail(`${entry.label}: imports QtQuick.Controls`);
  if (/\bText\s*\{/.test(src)) fail(`${entry.label}: uses raw Text (use Label or a UI control)`);
  if (/layer\.enabled\s*:\s*true/.test(src)) fail(`${entry.label}: uses layer.enabled`);
  if (file !== 'DisplaysPage.qml' && /\bcomponent\s+[A-Z]\w*\s*:/.test(src)) {
    fail(`${entry.label}: defines an inline component`);
  }
  if (!['DockPane.qml', 'LockScreen.qml', 'LockScreenPage.qml'].includes(file) && /#[0-9a-fA-F]{6}\b/.test(src)) {
    fail(`${entry.label}: contains a raw hex colour`);
  }
  if (/\bduration\s*:\s*\d/.test(src)) fail(`${entry.label}: uses a raw duration (use Theme.fast/base/slow)`);

  // No dead controls: every kit control carries its action.
  const controls = { Toggle: 'onToggled', Slider: 'onMoved', Segmented: 'onPicked', Button: 'onClicked' };
  for (const [type, handler] of Object.entries(controls)) {
    const re = new RegExp('\\b' + type + '\\s*\\{', 'g');
    let m;
    while ((m = re.exec(src))) {
      const block = extractBalanced(src, m.index + m[0].length - 1);
      if (block && !new RegExp('\\b' + handler + '\\b').test(block)) {
        const line = src.slice(0, m.index).split('\n').length;
        fail(`${entry.label}:${line}: ${type} has no ${handler}`);
      }
    }
  }
  // Custom pointer targets must expose an Accessible role.
  for (const m of src.matchAll(/\bMouseArea\s*\{/g)) {
    const block = extractBalanced(src, m.index + m[0].length - 1);
    if (block && !/Accessible\./.test(block)) {
      const line = src.slice(0, m.index).split('\n').length;
      fail(`${entry.label}:${line}: custom MouseArea has no Accessible role`);
    }
  }
}

// Every page write has a default and (for bar/dock) a live host property.
for (const [section, keys] of Object.entries(setKeys)) {
  const cap = section.charAt(0).toUpperCase() + section.slice(1);
  for (const key of keys) {
    if (!Object.prototype.hasOwnProperty.call(defaultsFor[section], key)) {
      fail(`ctx.set${cap}("${key}") has no default in defaults.${section}`);
    }
    const writeApi = section === 'bar' ? barWriteApi : null;
    if (writeApi && !writeApi.props.has(key)) {
      fail(`ctx.set${cap}("${key}") is not a live ${cap} property`);
    }
  }
}
// No page may bring back a retired per-surface glass control.
for (const key of retiredGlass) {
  if (setKeys.bar.has(key)) fail('a settings page still writes retired menu-bar glass key: ' + key);
}
for (const key of retiredDockGlass) {
  if (setKeys.dock.has(key)) fail('a settings page still writes retired dock glass key: ' + key);
}
// The single glass engine is written through the store's global section, from Appearance only.
const appearanceGlass = readApp('pages/system/AppearancePage.qml');
if (!/settings\.set\("glass", key, value\)/.test(appearanceGlass)
    || !/setGlassStyle\(/.test(appearanceGlass)) {
  fail('Appearance has no single material control');
}
if (!/I18n\.tr\("Blur"\)/.test(appearanceGlass) || !/setGlass\("blurEnabled"/.test(appearanceGlass)) {
  fail('Appearance has no blur on/off control');
}
if (!/I18n\.tr\("Liquid Glass"\)/.test(appearanceGlass) || !/I18n\.tr\("Frost"\)/.test(appearanceGlass)) {
  fail('Appearance has no blur-type dropdown');
}
if (!/title:\s*I18n\.tr\("Frost"\)/.test(appearanceGlass) || !/setGlass\("blur", Math\.round/.test(appearanceGlass)) {
  fail('Appearance has no Frost slider');
}
// Tint, Refraction and Edge highlight came back (2026-11-22) once native
// Liquid made them compositor parameters; Refraction and Edge highlight
// show only for Liquid Glass.
for (const [label, key] of [['Tint', 'opacity'], ['Refraction', 'liquid'], ['Edge highlight', 'rim']]) {
  if (!appearanceGlass.includes('I18n.tr("' + label + '")') || !appearanceGlass.includes('setGlass("' + key + '"'))
    fail('Appearance has no ' + label + ' slider');
}
const retiredGlassUi = ['setGlass("reduceTransparency"', 'setGlass("grain"', 'setGlass("barBackground"', 'setGlass("liveWindows"',
  'setGlass("liveWallpaper"', 'I18n.tr("Transparency")', 'I18n.tr("Advanced")'];
for (const gone of retiredGlassUi) {
  if (appearanceGlass.includes(gone)) fail('Appearance still exposes retired glass control: ' + gone);
}
if (/function\s+(migrateGlass|normalizeGlass)\s*\(/.test(settingsSrc)) {
  fail('Settings facade duplicates the C++ migration/normalization');
}
if (!/glassMode\(\)/.test(settingsSrc) || !/glassBlurOn\(\)/.test(settingsSrc)) {
  fail('Settings has no glassMode/glassBlurOn derivation');
}

// terminalCommand spawns each terminal with its expected exec flags.
{
  const cp = require('child_process');
  const os = require('os');
  const helpersSrc = readApp('PageHelpers.js').split('\n').filter(l => !/^\s*\.pragma\b/.test(l)).join('\n');
  const box = {};
  vm.createContext(box);
  vm.runInContext(helpersSrc, box);
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'lerp-term-cmd-'));
  try {
    const outFile = path.join(tmp, 'argv.json');
    const sysBin = path.join(tmp, 'sys');
    fs.mkdirSync(sysBin);
    fs.symlinkSync('/bin/sh', path.join(sysBin, 'sh'));
    const stub = '#!/bin/sh\nprintf "%s\\n" "${0##*/}" "$@" > "$TERM_OUT"\n';
    for (const term of ['kitty', 'foot', 'wezterm', 'kgx']) {
      const bin = path.join(tmp, term);
      fs.writeFileSync(bin, stub, { mode: 0o755 });
    }
    const runCase = (pref) => {
      fs.rmSync(outFile, { force: true });
      const argv = box.terminalCommand(pref, 'echo ok');
      const r = cp.spawnSync(argv[0], argv.slice(1), {
        env: { PATH: tmp + ':' + sysBin, TERM_OUT: outFile },
        encoding: 'utf8',
      });
      if (r.status !== 0) return null;
      return fs.readFileSync(outFile, 'utf8').trim().split('\n');
    };
    const cases = [
      ['foot', ['foot', '--', 'sh', '-c']],
      ['wezterm', ['wezterm', 'start', '--', 'sh', '-c']],
      ['kgx', ['kgx', '--', 'sh', '-c']],
      ['kitty', ['kitty', '-e', 'sh', '-c']],
    ];
    for (const [pref, prefix] of cases) {
      const got = runCase(pref);
      if (!got || got.slice(0, prefix.length).join('\0') !== prefix.join('\0')) {
        fail(`terminalCommand(${pref}) produced wrong argv: ${JSON.stringify(got)}`);
      }
    }
    fs.unlinkSync(path.join(tmp, 'kitty'));
    fs.unlinkSync(path.join(tmp, 'foot'));
    fs.unlinkSync(path.join(tmp, 'wezterm'));
    const fallbackKgx = runCase('');
    if (!fallbackKgx || fallbackKgx.slice(0, 4).join('\0') !== ['kgx', '--', 'sh', '-c'].join('\0')) {
      fail(`terminalCommand fallback did not find kgx: ${JSON.stringify(fallbackKgx)}`);
    }
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
}


if (bad) process.exit(1);
console.log('settings: ok');
