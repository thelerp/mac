// LerpLock consumes the shared appearance variant and keeps lock-screen media
// network lookups opt-in. No Quickshell process is started: this checks the
// pure parser/resolver modules and source contracts.
const fs = require('fs');
const path = require('path');
const { resolveAsset } = require('./_siblings');
const vm = require('vm');

const shellRoot = path.join(__dirname, '..');
const lockRoot = path.join(shellRoot, '..', 'lock');
const read = p => fs.readFileSync(p, 'utf8');
const readShell = p => read(resolveAsset(p, shellRoot));
const readLock = p => read(path.join(lockRoot, p));

let bad = 0;
const ok = (cond, msg) => { if (!cond) { console.error(msg); bad++; } };

function loadLibrary(file, sandbox = {}) {
  const src = read(file).replace(/^\.(?:pragma|import)\b.*$/gm, '');
  vm.createContext(sandbox);
  vm.runInContext(src, sandbox);
  return sandbox;
}

const variant = loadLibrary(path.join(lockRoot, 'LockVariant.js'));
const settings = loadLibrary(path.join(lockRoot, 'LockSettings.js'));
const mac = JSON.parse(readShell('variants/mac/tokens.json'));
const defaults = JSON.parse(readShell('settings/schema/defaults.json')).defaults;
const schema = JSON.parse(readShell('settings/schema/schema.json')).sections;
const shell = readLock('shell.qml');
const screen = readLock('LockScreen.qml');

// ── variant mapping mirrors the shell contract ─────────────────────────────
const macResolved = variant.resolve('mac');
ok(macResolved.requestedId === 'mac' && macResolved.packId === 'mac',
   'mac does not resolve to the Mac pack');
ok(macResolved.pending === false, 'mac is marked design-pending');
ok(macResolved.name === 'Mac', 'mac has the wrong display name');

const lerpResolved = variant.resolve('lerp');
ok(lerpResolved.requestedId === 'lerp', 'lerp is not kept as the requested id');
ok(lerpResolved.packId === 'mac', 'lerp does not reuse the Mac pack');
ok(lerpResolved.pending === true, 'lerp is not marked design-pending');
ok(lerpResolved.name === 'Lerp', 'lerp has the wrong display name');

for (const unknown of ['', '   ', 'nonsense', undefined, null]) {
  const r = variant.resolve(unknown);
  ok(r.requestedId === 'mac' && r.packId === 'mac' && r.pending === false,
     'unknown id ' + JSON.stringify(unknown) + ' does not fall back to Mac');
}

// ── token lookup follows the Mac pack ──────────────────────────────────────
ok(variant.token(mac, 'fontFamily', 'x') === 'Open Runde',
   'the pack font is not exposed through token()');
ok(variant.token(mac, 'missing', 'fallback') === 'fallback',
   'token() does not honour its fallback');
const chrome = variant.token(mac, 'chrome', {});
ok(chrome.lockClockFont === 'rounded' && chrome.lockClockMaterial === 'glass' && chrome.lockClockTint === '#FFFFFF',
   'Mac lock chrome is missing its font, material or tint');

// ── settings probe parser ──────────────────────────────────────────────────
const fixture = [
  'Test User',
  '/tmp/face ',
  '80',
  'eth',
  'bottom',
  'snd',
  'false',
  'false',
  'de_DE',
  '{"f":"serif","w":600}',
  'lerp',
  '{"fontFamily":"Open Runde","chrome":{"lockClockFont":"rounded"}}'
].join('\n');
const parsed = settings.parseSettings(fixture);
ok(parsed.userName === 'Test User', 'probe: user name is wrong');
ok(parsed.avatar === '/tmp/face ', 'probe: avatar path lost a trailing space');
ok(parsed.wifiLevel === 3, 'probe: wifi level is wrong');
ok(parsed.ethernet === true, 'probe: ethernet is wrong');
ok(parsed.mediaSlot === 'bottom', 'probe: media slot is wrong');
ok(parsed.sounds === true, 'probe: sound flag is wrong');
ok(parsed.artBg === false, 'probe: album background flag is wrong');
ok(parsed.use24h === false, 'probe: 24-hour flag is wrong');
ok(parsed.uiLanguage === 'de_DE', 'probe: UI language is wrong');
ok(parsed.clockCfg.f === 'serif' && parsed.clockCfg.w === 600, 'probe: clock preset is wrong');
ok(parsed.variant === 'lerp', 'probe: variant is wrong');
ok(parsed.tokens.fontFamily === 'Open Runde', 'probe: token pack is wrong');

const empty = settings.parseSettings('');
ok(empty.variant === 'mac', 'empty probe does not default to mac');
ok(empty.mediaSlot === 'top' && empty.artBg === true && empty.use24h === true,
   'empty probe does not use the lock defaults');
ok(empty.clockCfg && Object.keys(empty.clockCfg).length === 0,
   'empty probe does not default the clock preset to an object');
ok(empty.tokens && Object.keys(empty.tokens).length === 0,
   'empty probe does not default the token pack to an object');

const offline = settings.parseSettings(['u', '', '0', '-', 'top', '-', 'true', 'true', 'auto', '{bad', 'mac', '{bad'].join('\n'));
ok(offline.wifiLevel === 0, 'probe: 0 wifi signal should stay 0');
ok(offline.variant === 'mac', 'probe: variant fallback is wrong');
ok(Object.keys(offline.clockCfg).length === 0 && Object.keys(offline.tokens).length === 0,
   'probe: malformed JSON is not ignored');

const wallpaper = settings.parseWallpaper('/tmp/wall.png \n/tmp/wall.mp4 \n');
ok(wallpaper.wallpaper === '/tmp/wall.png ' && wallpaper.video === '/tmp/wall.mp4 ',
   'wallpaper probe parser is wrong');
const noWallpaper = settings.parseWallpaper('');
ok(noWallpaper.wallpaper === '' && noWallpaper.video === '',
   'empty wallpaper probe parser is wrong');

// Inherited object properties are not translation keys.
const Qt = { uiLanguage: '', locale: (name = 'ru_RU') => ({ name }) };
const shellI18n = loadLibrary(resolveAsset('ui/I18n.js', shellRoot), {
  Qt,
  Ru: loadLibrary(resolveAsset('ui/lang/ru.js', shellRoot)),
  Es: loadLibrary(resolveAsset('ui/lang/es.js', shellRoot))
});
const lockI18n = loadLibrary(path.join(shellRoot, '..', 'surface', 'SurfaceI18n.js'), { Qt });
ok(shellI18n.tr('About This Linux') === 'Об этом компьютере', 'shell translation did not use the system locale');
ok(lockI18n.tr('Enter Password') === 'Введите пароль', 'lock translation did not use the system locale');
for (const i18n of [shellI18n, lockI18n]) {
  ok(i18n.tr('toString') === 'toString', 'unknown translation returned an inherited object property');
}
Qt.uiLanguage = 'es';
ok(shellI18n.tr('About This Linux') === 'Acerca de este Linux', 'shell translation ignored the configured locale');
ok(lockI18n.tr('Enter Password') === 'Enter Password', 'lock translation did not fall back for an unsupported locale');

// ── the lock reads config.json and the Mac pack in its probe ──────────────
ok(/LockSettings\.parseSettings\(text\)/.test(shell),
   'shell.qml does not use the tested settings parser');
ok(/LockSettings\.parseWallpaper\(text\)/.test(shell),
   'shell.qml does not use the tested wallpaper parser');
ok(/appearance\.variant/.test(shell) && /lerp\/config\.json/.test(shell),
   'shell.qml does not read appearance.variant from config.json');
ok(/variants\/mac\/tokens\.json/.test(shell),
   'shell.qml does not read the Mac token pack');
ok(/LockAppearance\s*\{\s*id:\s*lockAppearance\s*\}/.test(shell),
   'shell.qml has no LockAppearance facade');
ok(/lockAppearance\.requestedId\s*=\s*s\.variant/.test(shell) &&
   /lockAppearance\.tokens\s*=\s*s\.tokens/.test(shell) &&
   /appearance:\s*lockAppearance/.test(shell),
   'shell.qml does not pass the resolved variant to the lock screen');

// ── the visible presentation follows the pack ──────────────────────────────
ok(/ls\.appearance\.fontFamily/.test(screen) &&
   /readonly property string fam:/.test(screen),
   'LockScreen does not take its UI font from the pack');
ok(/ls\.lockChrome\.lockClockFont/.test(screen) &&
   /ls\.lockChrome\.lockClockMaterial/.test(screen) &&
   /ls\.lockChrome\.lockClockTint/.test(screen),
   'LockScreen clock chrome does not follow the pack');

// ── lock screen stays strictly offline ─────────────────────────────────────
ok(!/import\s+LerpMedia/.test(screen), 'LockScreen still imports LerpMedia');
ok(!/SpotifyCanvas|Lyrics\.fetch|curl\s/.test(screen),
   'LockScreen still contains network media helpers');
ok(!/\.py\b/.test(screen), 'LockScreen still references a Python helper');

if (bad) process.exit(1);
console.log('lock-variant: ok');
