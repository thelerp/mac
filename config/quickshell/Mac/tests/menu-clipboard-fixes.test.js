const fs = require('fs');
const path = require('path');
const { resolveAsset } = require('./_siblings');
const vm = require('vm');

const root = path.join(__dirname, '..');
const read = p => fs.readFileSync(resolveAsset(p), 'utf8');

let bad = 0;
function fail(msg) { console.error('menu-clipboard-fixes: ' + msg); bad++; }
function ok(cond, msg) { if (!cond) fail(msg); }
function eq(actual, expected, msg) {
  if (JSON.stringify(actual) !== JSON.stringify(expected))
    fail(msg + ' (expected ' + JSON.stringify(expected) + ', got ' + JSON.stringify(actual) + ')');
}

function functionSource(src, name) {
  const m = new RegExp('function\\s+' + name + '\\s*\\(').exec(src);
  if (!m) return '';
  let depth = 0, quote = null;
  for (let i = m.index; i < src.length; i++) {
    const c = src[i];
    if (quote) { if (c === '\\') i++; else if (c === quote) quote = null; continue; }
    if (c === '"' || c === "'" || c === '`') { quote = c; continue; }
    if (c === '/' && src[i + 1] === '/') { while (i < src.length && src[i] !== '\n') i++; continue; }
    if (c === '{') depth++;
    else if (c === '}' && --depth === 0) return src.slice(m.index, i + 1);
  }
  return '';
}

function loadLang(relPath) {
  const src = read(relPath);
  const keys = [];
  const dups = [];
  const seen = new Set();
  const re = /^\s*"((?:[^"\\]|\\.)*)"\s*:/gm;
  let m;
  while ((m = re.exec(src)) !== null) {
    const key = JSON.parse('"' + m[1] + '"');
    if (seen.has(key)) dups.push(key);
    seen.add(key);
    keys.push(key);
  }
  const ctx = {};
  vm.runInNewContext(src.replace(/^\.pragma library\s*/, ''), ctx, { filename: relPath });
  return { strings: ctx.strings, keys, dups };
}

function loadI18n(Qt, Ru, Es) {
  const src = read('ui/I18n.js')
    .replace(/^\.pragma library\s*/m, '')
    .replace(/^\.import\s+"[^"]+"\s+as\s+\w+\s*/gm, '');
  const ctx = { Qt, Ru, Es };
  vm.runInNewContext(src, ctx, { filename: 'ui/I18n.js' });
  return ctx;
}

const menuSrc = read('services/MenuService.qml');
const clipSrc = read('services/ClipboardService.qml');

// ── #7c: prototype-colliding keys in MenuService conversion & appUsage ───────
{
  const patches = [];
  const stateSets = [];
  const sandbox = {
    I18n: { tr: s => s },
    Quickshell: { execDetached() {}, env: () => '' },
    DesktopToolsService: { fileHits: [], openPath() {} },
    Settings: { patch(section, values) { patches.push({ section, values }); } },
    Core: { State: { set(key, value) { stateSets.push({ key, value }); } } },
    State: { set(key, value) { stateSets.push({ key, value }); } },
    launchPending: null,
    launchTimer: { restart() {} },
    appUsage: { one: 2 },
    appList: [
      { id: 'toString', name: 'ToString App', genericName: '', comment: '', keywords: [] },
      { id: 'constructor', name: 'Constructor App', genericName: '', comment: '', keywords: [] }
    ]
  };
  vm.createContext(sandbox);
  for (const fn of ['needle', 'copyRow', 'conversion', 'pathItem', 'fileItems', 'searchApps', 'launchApp']) {
    const body = functionSource(menuSrc, fn);
    ok(body !== '', 'could not extract MenuService.' + fn);
    vm.runInContext(body, sandbox);
  }

  for (const q of ['1 toString to m', '1 constructor to valueOf', '1 valueOf to m', '1 __proto__ to m', '1 m to constructor']) {
    eq(sandbox.conversion(q), null, 'conversion matched prototype key for "' + q + '"');
  }
  const valid = sandbox.conversion('1 km to m');
  ok(valid && valid.title === '1000 m', 'conversion broke valid unit conversion');

  const hits = sandbox.searchApps('app');
  eq(hits.length, 2, 'searchApps dropped entries with prototype-colliding IDs');
  sandbox.launchApp({ id: 'constructor' });
  eq(stateSets.length, 1, 'launchApp did not update State');
  eq(stateSets[0].key, 'appUsage', 'launchApp did not write appUsage key');
  eq(stateSets[0].value.constructor, 1, 'launchApp produced non-1 usage for constructor ID');

  // ── #9c: MenuService.fileItems skips null/undefined/empty hits ─────────────
  sandbox.DesktopToolsService.fileHits = [null, undefined, '', { path: '' }, '/tmp/ok'];
  const files = sandbox.fileItems('');
  eq(files.length, 1, 'fileItems did not skip null/undefined/empty hits');
  eq(files[0].title, 'ok', 'fileItems returned wrong basename for valid hit');
  eq(files[0].sub, '/tmp/ok', 'fileItems returned wrong sub for valid hit');
}

// ── #10: translations in ru.js / es.js and I18n.tr usage in services ─────────
const ru = loadLang('ui/lang/ru.js');
const es = loadLang('ui/lang/es.js');
ok(ru && typeof ru.strings === 'object', 'ru.js did not export strings');
ok(es && typeof es.strings === 'object', 'es.js did not export strings');
eq(ru.dups, [], 'ru.js has duplicate keys');
eq(es.dups, [], 'es.js has duplicate keys');

const requiredKeys = [
  // ClipboardService.qml
  'Image ', 'Image • ', 'URL • ', 'Color', 'Copied ', 'Copied Yesterday, ',
  // MenuService.qml
  'Suggestions', 'Top Hits',
  'Games', 'Productivity & Finance', 'Internet & Social', 'Developer Tools',
  'Graphics & Design', 'Music & Video', 'Education & Science', 'System', 'Utilities',
  'Calculator · Return to copy',
  'About This Linux', 'Show Hidden Windows', 'Force Quit ',
  'About ', 'Class: ', 'PID: ', 'Workspace: ', 'Title: '
];

for (const key of requiredKeys) {
  ok(Object.prototype.hasOwnProperty.call(ru.strings, key) && typeof ru.strings[key] === 'string' && ru.strings[key].length > 0,
     'ru.js missing translation for ' + JSON.stringify(key));
  ok(Object.prototype.hasOwnProperty.call(es.strings, key) && typeof es.strings[key] === 'string' && es.strings[key].length > 0,
     'es.js missing translation for ' + JSON.stringify(key));
}

// Verify I18n.tr defaults to English and translates under ru/es for both services.
const Qt = {
  uiLanguage: '',
  locale: () => ({ name: 'en_US', toString: () => '1 Jan' }),
  formatDateTime: () => '12:00'
};
const i18n = loadI18n(Qt, ru, es);
eq(i18n.tr('About This Linux'), 'About This Linux', 'I18n.tr did not return English by default');

{
  const posts = [];
  const menuBox = {
    I18n: i18n,
    Quickshell: { execDetached() {} },
    AppHelpers: { sh() {} },
    NotificationService: { post(title, body) { posts.push({ title, body }); } },
    s: { aboutRequested() {}, openSettings() {}, sleepMachine() {}, logOut() {}, spotlightSearchRequested() {}, aboutActive() {}, activeWin: null, quitActive() {}, forceQuitActive() {} },
    activeAppId: 'org.test',
    appName: 'TestApp',
    hlx() {}
  };
  menuBox.s.aboutActive = (w, n) => menuBox.aboutActive(w, n);
  vm.createContext(menuBox);
  for (const fn of ['mi', 'mc', 'msep', 'ico', 'menuModelFor', 'aboutActive']) {
    vm.runInContext(functionSource(menuSrc, fn), menuBox);
  }

  Qt.uiLanguage = 'ru';
  const appleRu = menuBox.menuModelFor('system');
  eq(appleRu[0].label, ru.strings['About This Linux'], 'system menu About This Linux not translated in ru');
  const appRu = menuBox.menuModelFor('app');
  eq(appRu[3].label, ru.strings['Show Hidden Windows'], 'app menu Show Hidden Windows not translated in ru');
  eq(appRu[6].label, ru.strings['Force Quit '] + 'TestApp', 'app menu Force Quit not translated in ru');
  menuBox.aboutActive({ class: 'org.test', pid: 42, workspace: { name: '1' }, title: 'Win' }, 'TestApp');
  eq(posts[0].title, ru.strings['About '] + 'TestApp', 'aboutActive title not translated in ru');
  ok(posts[0].body.includes(ru.strings['Class: '] + 'org.test') &&
     posts[0].body.includes(ru.strings['PID: '] + '42') &&
     posts[0].body.includes(ru.strings['Workspace: '] + '1') &&
     posts[0].body.includes(ru.strings['Title: '] + 'Win'),
     'aboutActive body fields not translated in ru');

  const clipBox = {
    I18n: i18n,
    Qt,
    use24h: true,
    clipDir: '/tmp/clip'
  };
  vm.createContext(clipBox);
  for (const fn of ['clipWhen', 'formatBytes', 'clipEntry', 'clipBridgeEntry']) {
    vm.runInContext(functionSource(clipSrc, fn), clipBox);
  }

  Qt.uiLanguage = 'es';
  const imgEs = clipBox.clipBridgeEntry({ id: 1, kind: 'image', ext: 'png', bytes: 5120, dims: '10x20', path: '/tmp/clip/1.png', ts: 0 });
  eq(imgEs.title, es.strings['Image '] + '10×20', 'Clipboard image title not translated in es');
  eq(imgEs.label, es.strings['Image • '] + 'PNG • 5.0 KB', 'Clipboard image label not translated in es');
  eq(clipBox.clipEntry('1', '[[ binary data 5 KB PNG 10x20 ]]', 0).kind, 'text', 'Literal binary-data text must not spoof image kind');
  const urlEs = clipBox.clipEntry('2', 'https://example.com', 0);
  eq(urlEs.label, es.strings['URL • '] + 'example.com', 'Clipboard URL label not translated in es');
  const colorEs = clipBox.clipEntry('3', '#ffffff', 0);
  eq(colorEs.label, es.strings['Color'], 'Clipboard Color label not translated in es');

  const nowSec = Math.floor(Date.now() / 1000);
  eq(clipBox.clipWhen(nowSec), es.strings['Copied '] + '12:00', 'Clipboard Copied today not translated in es');
  const yest = new Date();
  yest.setDate(yest.getDate() - 1);
  yest.setHours(12, 0, 0, 0);
  eq(clipBox.clipWhen(Math.floor(yest.getTime() / 1000)), es.strings['Copied Yesterday, '] + '12:00',
     'Clipboard Copied Yesterday not translated in es');
}

if (bad) process.exit(1);
console.log('menu-clipboard-fixes: ok');
