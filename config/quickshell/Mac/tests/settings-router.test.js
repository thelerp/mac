// Settings route registry invariants.
//
// The registry is the single hierarchy for the Settings window. This test keeps
// it honest without a Wayland session: unique ids, real parents, every existing
// pane covered, no route pointing at a missing QML file, and search results that
// resolve back to a route.
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const root = path.join(__dirname, '..');
const settings = path.join(root, '..', 'LerpSettings', 'settings');
const read = p => fs.readFileSync(p, 'utf8');
let bad = 0;
function fail(msg) { console.error(msg); bad++; }
function ok(cond, msg) { if (!cond) fail(msg); }
function eq(actual, expected, msg) {
  if (actual !== expected) fail(msg + ' (got ' + JSON.stringify(actual) + ', expected ' + JSON.stringify(expected) + ')');
}

// Load the registry as plain JS. QML-specific pragma/import lines are removed;
// the registry itself is dependency-free.
const registryPath = path.join(settings, 'SettingsRegistry.js');
const registrySrc = read(registryPath)
  .split('\n')
  .filter(line => !/^\s*\.(pragma|import)\b/.test(line))
  .join('\n');
const sandbox = {};
vm.runInNewContext(registrySrc, sandbox, { filename: registryPath });
const routes = sandbox.routes;
const children = sandbox.children;
const find = sandbox.find;
const search = sandbox.search;
const sourceFor = sandbox.sourceFor;
const sections = sandbox.sections;
const navigation = sandbox.navigation;
const landing = sandbox.landing;
const isHub = sandbox.isHub;

ok(Array.isArray(routes) && routes.length > 0, 'registry has no routes array');
ok(typeof children === 'function'
   && typeof find === 'function' && typeof search === 'function'
   && typeof sourceFor === 'function' && typeof sections === 'function'
   && typeof navigation === 'function'
   && typeof landing === 'function' && typeof isHub === 'function',
   'registry does not export children/find/search/sourceFor/sections/navigation/landing/isHub');

// Graph / id invariants.
const byId = new Map();
for (const r of routes) {
  ok(/^[a-z][a-z0-9-]*$/.test(r.id), `route id is not a slug: ${JSON.stringify(r.id)}`);
  ok(!byId.has(r.id), `duplicate route id: ${r.id}`);
  byId.set(r.id, r);
  ok(typeof r.title === 'string' && r.title.trim() !== '', `route ${r.id} has no title`);
  ok(typeof r.section === 'string' && r.section !== '', `route ${r.id} has no section`);
  ok(typeof r.parent === 'string', `route ${r.id} has no parent field`);
  ok(typeof r.component === 'string', `route ${r.id} has no component field`);
  ok(typeof r.keywords === 'string', `route ${r.id} has no keywords`);
  ok(r.group === true || r.group === false, `route ${r.id} must mark group explicitly`);
  if (r.parent !== '') ok(byId.has(r.parent) || routes.some(x => x.id === r.parent),
    `route ${r.id} points at missing parent ${r.parent}`);
}

const tops = routes.filter(r => r.parent === '');
// The System Settings sidebar: about two dozen top-level panes.
ok(Array.isArray(tops) && tops.length >= 20 && tops.length <= 32,
   'expected the System Settings sidebar (~25 panes), found ' + (tops ? tops.length : 0));
for (const r of tops) eq(r.parent, '', `top-level route ${r.id} has a parent`);

// The sidebar is flat: every real page is navigable, and container groups or
// hidden detail pages never appear as sidebar destinations.
const nav = navigation();
ok(nav.length >= 20, 'sidebar navigation has too few destinations: ' + nav.length);
for (const r of nav) {
  ok(r.group !== true || isHub(r.id), `sparse group route ${r.id} appears in the sidebar`);
  ok(r.hidden !== true, `hidden route ${r.id} appears in the sidebar`);
  ok(sourceFor(r) !== '', `sidebar route ${r.id} has no loadable source`);
}
// System Settings order, Apple-only panes dropped.
const expectedOrder = ['wifi', 'bluetooth', 'network', 'vpn', 'battery',
  'general', 'accessibility', 'appearance', 'dock', 'displays', 'menubar', 'spotlight', 'wallpaper',
  'notifications', 'sound', 'focus',
  'lockscreen', 'privacy', 'password', 'users',
  'keyboard', 'mouse', 'trackpad', 'printers', 'plugins'];
eq(nav.map(r => r.id).join(','), expectedOrder.join(','), 'sidebar order no longer follows System Settings');
// The real hubs are General and Accessibility; their children leave the sidebar.
const hubs = nav.filter(r => r.group);
eq(hubs.map(r => r.id).join(','), 'general,accessibility', 'expected General and Accessibility as the hubs');
for (const hub of ['general', 'accessibility']) {
  ok(children(hub).length >= 4, `${hub} hub has too few child pages`);
  for (const child of children(hub)) {
    if (child.hidden !== true)
      ok(!nav.some(x => x.id === child.id), `${hub} child ${child.id} duplicated in sidebar`);
  }
  eq(landing(hub), hub, `${hub} hub deep link was flattened`);
}
ok(typeof sandbox.home === 'function' && sandbox.home() && sandbox.home().id === 'general',
   "registry home() must be the General page shell.qml opens at startup");
// Retired ids from older shells and scripts still land somewhere sensible.
for (const [old, now] of [['connectivity', 'wifi'], ['desktop', 'dock'], ['notifications-focus', 'notifications'],
                          ['keyboard-input', 'keyboard'], ['users-security', 'users'], ['apps-plugins', 'plugins']]) {
  eq(landing(old), now, `retired route ${old} no longer lands on ${now}`);
}
for (const group of tops.filter(r => r.group && !isHub(r.id))) {
  const target = landing(group.id);
  ok(target !== '' && find(target) !== null, `group ${group.id} has no landing page`);
  ok(group.id !== target, `sparse group ${group.id} lands on itself`);
}

const expectedTopTitles = ['Wi-Fi', 'Bluetooth', 'Network', 'VPN', 'Battery', 'General', 'Accessibility',
  'Appearance', 'Desktop & Dock', 'Displays', 'Menu Bar', 'Spotlight', 'Wallpaper', 'Notifications', 'Sound',
  'Focus', 'Lock Screen', 'Privacy & Security', 'Users & Groups', 'Keyboard', 'Trackpad', 'Printers & Scanners'];
const topTitles = new Set(tops.map(r => r.title));
for (const title of expectedTopTitles) ok(topTitles.has(title), 'missing top-level pane: ' + title);

// Every route is reachable from a top-level route.
const seen = new Set();
function walk(r) {
  if (seen.has(r.id)) return;
  seen.add(r.id);
  for (const child of children(r.id)) walk(child);
}
for (const r of tops) walk(r);
for (const r of routes) ok(seen.has(r.id), `route ${r.id} is not reachable from a top-level route`);

// Sidebar sections own every top-level route and every route has a known section.
const sectionIds = new Set(sections().map(s => s.id));
for (const r of routes) ok(sectionIds.has(r.section), `route ${r.id} has unknown section ${r.section}`);
for (const r of tops) {
  ok(sections().some(s => s.id === r.section), `top-level ${r.id} is not in a declared section`);
}

// Parent/child symmetry.
for (const r of routes) {
  for (const child of children(r.id)) eq(child.parent, r.id, `child ${child.id} has the wrong parent`);
  if (r.parent !== '') ok(children(r.parent).some(x => x.id === r.id),
    `route ${r.id} is not in its parent's child list`);
}

// Only the two shared subpanes remain under settings/panes. Every other
// route uses a native page under settings/pages.
const paneFiles = fs.readdirSync(path.join(settings, 'panes')).filter(f => f.endsWith('.qml')).sort();
ok(JSON.stringify(paneFiles) === JSON.stringify(['BehaviorPane.qml', 'DockPane.qml']),
   'settings/panes must only contain the two shared subpanes');
for (const id of ['wifi', 'network', 'bluetooth', 'sound', 'displays', 'printers', 'keyboard', 'mouse', 'trackpad', 'notifications', 'focus', 'battery', 'controlcenter', 'users', 'apps', 'general', 'appearance', 'plugins', 'about', 'lockscreen', 'wallpaper', 'menubar', 'dock', 'dock-appearance', 'dock-behavior']) {
  const r = find(id);
  ok(r !== null, `route ${id} is missing`);
  // General is a hub (GroupPage); its old page now hosts Language & Region.
  if (r && id !== 'general') ok(r.component !== '', `route ${id} has no native page`);
}

// Every route resolves to an existing source; groups are explicit and have
// children; component routes point at real files.
for (const r of routes) {
  const kids = children(r.id);
  if (r.group) {
    eq(r.component, '', `group route ${r.id} must not have a component`);
    ok(kids.length > 0, `group route ${r.id} has no children`);
  } else if (kids.length > 0 && r.component === '' && !kids.every(k => k.hidden === true)) {
    fail(`route ${r.id} has children but is not marked group: true`);
  }
  ok(r.component !== '' || kids.length > 0,
     `route ${r.id} has neither a component nor children`);
  if (r.component !== '') {
    ok(fs.existsSync(path.join(settings, r.component)), `route ${r.id} points at missing ${r.component}`);
  }
  const source = sourceFor(r);
  ok(source !== '', `route ${r.id} has no loadable source`);
  ok(fs.existsSync(path.join(settings, source)), `route ${r.id} source does not exist: ${source}`);
}

// Every page under pages/ is in the registry, and helper QML files are referenced by a sibling.
function qmlFiles(dir) {
  const out = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) out.push(...qmlFiles(full));
    else if (entry.name.endsWith('.qml')) out.push(full);
  }
  return out;
}
const allPageDirFiles = qmlFiles(path.join(settings, 'pages'))
  .map(f => path.relative(settings, f).split(path.sep).join('/')).sort();
const nativePages = allPageDirFiles.filter(f => f.endsWith('Page.qml'));
const pageHelpers = allPageDirFiles.filter(f => !f.endsWith('Page.qml'));
const registeredPages = [...new Set(routes.filter(r => r.component !== '').map(r => r.component))].sort();
ok(nativePages.length >= 29, 'expected at least 29 native Settings pages, found ' + nativePages.length);
for (const file of nativePages) ok(registeredPages.includes(file), 'page file is not in the registry: ' + file);
for (const file of registeredPages) ok(nativePages.includes(file), 'registry page has no file: ' + file);
for (const helper of pageHelpers) {
  const dir = path.dirname(helper);
  const typeName = path.basename(helper, '.qml');
  const typeRe = new RegExp('\\b' + typeName + '\\s*\\{');
  const siblings = allPageDirFiles.filter(f => path.dirname(f) === dir && f !== helper);
  ok(siblings.some(s => typeRe.test(read(path.join(settings, s)))),
    'page helper is not referenced by a sibling in ' + dir + ': ' + helper);
}

for (const id of ['wifi', 'bluetooth', 'network', 'general', 'appearance', 'wallpaper',
  'displays', 'battery', 'printers', 'dock', 'menubar', 'controlcenter',
  'notifications', 'sound', 'focus', 'lockscreen', 'users', 'keyboard', 'mouse',
  'trackpad', 'plugins', 'apps', 'about']) {
  ok(find(id) !== null, 'legacy page id lost from the registry: ' + id);
}
for (const shared of ['BehaviorPane', 'DockPane'])
  ok(fs.existsSync(path.join(settings, 'panes', shared + '.qml')), `shared pane ${shared}.qml is missing`);

// Search is page-level and every hit resolves.
eq(search('').length, 0, 'an empty search must not return the whole registry');
for (const query of ['wireless', 'pair headphones', 'theme dark', 'do not disturb',
  'keyboard repeat', 'mouse', 'printers', 'updates', 'gaming', 'wallpaper']) {
  const hits = search(query);
  ok(hits.length > 0, 'search returned nothing for: ' + query);
  for (const hit of hits) {
    ok(find(hit.id) !== null, `search hit does not resolve: ${hit.id}`);
    ok(typeof hit.title === 'string' && hit.title !== '', `search hit has no title: ${hit.id}`);
  }
}
ok(search('wireless').some(r => r.id === 'wifi'), '"wireless" does not find Wi-Fi');
ok(search('pair headphones').some(r => r.id === 'bluetooth'), '"pair headphones" does not find Bluetooth');
ok(search('do not disturb').some(r => r.id === 'focus'), '"do not disturb" does not find Focus');

// ── row-level search index ───────────────────────────────────────────────
const indexPath = path.join(settings, 'SettingsSearchIndex.js');
const indexSrc = read(indexPath)
  .split('\n')
  .filter(line => !/^\s*\.(pragma|import)\b/.test(line))
  .join('\n');
const indexSandbox = {};
vm.runInNewContext(indexSrc, indexSandbox, { filename: indexPath });
const rows = indexSandbox.rows;
const searchRows = indexSandbox.search;
ok(Array.isArray(rows) && rows.length >= 60, 'search index is too small');
const rowIds = new Set();
for (const r of rows) {
  ok(/^[a-z][a-z0-9.-]*$/.test(r.id), `search row id is not a slug: ${JSON.stringify(r.id)}`);
  ok(!rowIds.has(r.id), `duplicate search row id: ${r.id}`);
  rowIds.add(r.id);
  ok(typeof r.title === 'string' && r.title !== '', `search row ${r.id} has no title`);
  ok(typeof r.subtitle === 'string', `search row ${r.id} has no subtitle field`);
  ok(typeof r.keywords === 'string', `search row ${r.id} has no keywords field`);
  ok(find(r.route) !== null, `search row ${r.id} points at missing route ${r.route}`);
}
eq(searchRows('').length, 0, 'an empty row search must return nothing');
for (const q of ['ip address', 'output volume', 'night shift', 'accent colour',
  'dock magnification', 'lock after', 'forget', 'refresh rate', 'microphone']) {
  const hits = searchRows(q);
  ok(hits.length > 0, 'row search returned nothing for: ' + q);
  for (const hit of hits) ok(find(hit.route) !== null, `row search hit ${hit.id} does not resolve`);
}

// ── shell integration ────────────────────────────────────────────────────
const router = read(path.join(settings, 'SettingsRouter.qml'));
for (const needle of ['function push(', 'function pop(', 'function back(', 'function forward(',
  'function reset(', 'function closeSearch(', 'Registry.sourceFor(route)', 'setSource(',
  'asynchronous: true', 'Loader {']) {
  ok(router.includes(needle), 'SettingsRouter is missing ' + needle);
}
ok(/Registry\.find\(current\.id\)/.test(router), 'SettingsRouter does not resolve the current route');
ok(/stack\.length\s*>\s*1/.test(router), 'SettingsRouter canBack does not use the stack');
ok(/forwardStack/.test(router), 'SettingsRouter has no forward history');

const group = read(path.join(settings, 'GroupPage.qml'));
ok(/Registry\.children\(groupPage\.route\.id\)/.test(group), 'GroupPage does not list registry children');
ok(/ctx\.push\(id\)/.test(group), 'GroupPage rows do not navigate with ctx.push');
ok(/\bPageBase\s*\{/.test(group), 'GroupPage is not wrapped in PageBase');
// System Settings hub rows: a card row with an icon tile and a chevron.
ok(/\bField\s*\{/.test(group), 'GroupPage rows are not Field rows');
ok(/chevron:\s*true/.test(group), 'GroupPage rows have no chevron');

const pageBase = read(path.join(settings, 'PageBase.qml'));
for (const needle of ['property string title', 'property string description',
  'property real contentWidth', 'default property alias content', 'ScrollArea {']) {
  ok(pageBase.includes(needle), 'PageBase is missing ' + needle);
}
ok(!/\bIconButton\s*\{/.test(pageBase), 'PageBase still has a back button');
ok(!/ctx\.pop\(\)/.test(pageBase), 'PageBase still renders back navigation');
ok(!/backBtn/.test(pageBase), 'PageBase still draws a page header/back button');
ok(!/\btitleLabel\b/.test(pageBase), 'PageBase still draws a page title');

const win = read(path.join(settings, 'SettingsWindow.qml'));
ok(/SettingsRegistry\.js/.test(win), 'SettingsWindow does not import the registry');
ok(/SettingsSearchIndex\.js/.test(win), 'SettingsWindow does not import the row search index');
ok(/searchRowItem\(/.test(win), 'SettingsWindow does not render row results');
ok(/openRoute\(modelData\.id, modelData\.focus\)/.test(win), 'SettingsWindow search rows do not pass a focus id');
ok(/Registry\.navigation\(/.test(win) && /Registry\.search\(/.test(win),
   'SettingsWindow does not use navigation/search');
ok(/Registry\.landing\(/.test(win), 'SettingsWindow does not resolve group deep links through landing()');
ok(/SettingsRouter\s*\{/.test(win), 'SettingsWindow does not host SettingsRouter');
ok(/SettingsContext\s*\{/.test(win) && /router:\s*navRouter/.test(win),
   'SettingsContext is not connected to the router');
ok(!/paneLoader|paneFiles/.test(win), 'SettingsWindow still contains the old flat pane loader');
ok(!/readonly\s+property\s+var\s+panes:|function\s+go\(i\)/.test(win),
   'SettingsWindow still carries the unused indexed pane adapter');

// The context exposes only the navigation pages and the window use: push/pop
// and routeId. Detail data travels as PageBase.routeProps and search state
// lives on SettingsRouter, so the old router pass-throughs must stay gone.
const ctx = read(path.join(settings, 'SettingsContext.qml'));
for (const needle of ['property var router', 'readonly property string routeId',
  'function push(', 'function pop(']) {
  ok(ctx.includes(needle), 'SettingsContext is missing ' + needle);
}
for (const dead of ['readonly property var route:', 'readonly property var routeProps',
  'readonly property string searchQuery', 'readonly property bool canBack',
  'function back(', 'function forward(', 'function openSearch(', 'function closeSearch(']) {
  ok(!ctx.includes(dead), 'SettingsContext still exposes legacy router member ' + dead);
}

if (bad) process.exit(1);
console.log('settings-router: ok');
