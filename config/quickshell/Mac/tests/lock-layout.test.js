// Layout and scaling checks for LerpLock across common monitor sizes and scale factors.
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const shellRoot = path.join(__dirname, '..');
const lockRoot = path.join(shellRoot, '..', 'LerpLock');
const greeterRoot = path.join(shellRoot, '..', 'LerpGreeter');
const read = p => fs.readFileSync(p, 'utf8');

let bad = 0;
const ok = (cond, msg) => { if (!cond) { console.error(msg); bad++; } };

function loadLibrary(file, sandbox = {}) {
  const src = read(file).replace(/^\.(?:pragma|import)\b.*$/gm, '');
  vm.createContext(sandbox);
  vm.runInContext(src, sandbox);
  return sandbox;
}

const layout = loadLibrary(path.join(lockRoot, 'LockLayout.js'));
const settings = loadLibrary(path.join(lockRoot, 'LockSettings.js'));
const lockScreen = read(path.join(lockRoot, 'LockScreen.qml'));
const greeterScreen = read(path.join(greeterRoot, 'GreeterScreen.qml'));
const lockShell = read(path.join(lockRoot, 'shell.qml'));

const standardScreens = [
  ['4K @ 100%', 3840, 2160],
  ['UWQHD @ 100%', 3440, 1440],
  ['4K @ 150% / 1440p', 2560, 1440],
  ['4K @ 200% / 1080p', 1920, 1080],
  ['1080p @ 125%', 1536, 864],
  ['16:10 laptop', 1440, 900],
  ['768p laptop', 1366, 768],
  ['1080p @ 150% / 720p', 1280, 720],
  ['portrait 1080p', 1080, 1920],
  ['1024x600', 1024, 600],
];

for (const [label, w, h] of standardScreens) {
  const u = layout.uiScale(w, h, true, 1.0);
  ok(u === 1.0, label + ': expected uiScale 1.0, got ' + u);
}

const u800 = layout.uiScale(800, 600, true, 1.0);
ok(Math.abs(u800 - 800 / 1024) < 1e-6, '800x600 auto scale mismatch: ' + u800);
ok(layout.uiScale(640, 480, true, 1.0) === 0.7, '640x480 did not clamp auto scale to 0.7');
ok(layout.uiScale(800, 600, false, 1.0) === 1.0, 'uiScaleAuto=false still applied auto scale');

ok(layout.uiScale(1920, 1080, true, 1.15) === 1.15, 'manual scale 1.15 ignored');
ok(layout.uiScale(1920, 1080, true, 2.0) === 1.25, 'manual scale upper clamp failed');
ok(layout.uiScale(1920, 1080, true, 0.2) === 0.5, 'manual scale lower clamp failed');

// Clock, media card, expanded cover art, and login cluster must not overlap.
const allCases = [
  ...standardScreens.map(([l, w, h]) => [l + ' @ 1.0x', w, h, 1.0]),
  ['800x600 @ 1.0x', 800, 600, 1.0],
  ['1080p @ 1.25x', 1920, 1080, 1.25],
  ['1440p @ 1.25x', 2560, 1440, 1.25],
  ['1080p @ 0.8x', 1920, 1080, 0.8],
];

for (const [label, w, h, manual] of allCases) {
  const u = layout.uiScale(w, h, true, manual);
  const clockTop = layout.clockTopY(h, u);
  const loginBottom = layout.loginBottomMargin(h, u);
  const gapTop = layout.mediaGapTop(h, u);
  const gapBottom = layout.mediaGapBottom(h, u);
  const artGap = layout.artGap(h, u);
  const basePx = layout.clockBasePx(w, h, u, 176);
  const squashedPx = basePx * 0.54;
  const dateH = 32 * u;
  const loginH = 172 * u;
  const mediaW = layout.mediaWidth(w, u);
  const mediaNormalH = 150 * u;
  const mediaExpandedH = 138 * u;

  const normalClockBottom = clockTop + (dateH - 14 * u + basePx * 1.32);
  const loginTop = h - loginBottom - loginH;
  const normalSlotTop = normalClockBottom + gapTop;
  const normalSlotBottom = loginTop - mediaNormalH - gapBottom;
  ok(normalSlotTop <= normalSlotBottom + 1,
     label + ': normal media overlaps clock/login (slotTop=' + normalSlotTop.toFixed(1) + ', slotBottom=' + normalSlotBottom.toFixed(1) + ')');

  const bigArt = layout.bigArtSize(h, u, mediaW, clockTop, dateH, squashedPx, loginH, loginBottom, mediaExpandedH);
  ok(bigArt >= 72 * u - 1e-6 && bigArt <= mediaW + 1e-6,
     label + ': bigArt out of range: ' + bigArt);
  const squashedClockBottom = clockTop + (dateH - 14 * u + squashedPx * 1.35);
  const artSlotTop = squashedClockBottom + gapTop + bigArt + artGap;
  const artSlotBottom = loginTop - mediaExpandedH - gapBottom;
  ok(artSlotTop <= artSlotBottom + 2,
     label + ': expanded art overlaps clock/login (slotTop=' + artSlotTop.toFixed(1) + ', slotBottom=' + artSlotBottom.toFixed(1) + ', bigArt=' + bigArt.toFixed(1) + ')');

  const rightW = layout.rightColWidth(w, u);
  ok(mediaW <= w - 32 * u + 1, label + ': mediaWidth overflows viewport');
  ok(rightW <= w - 32 * u + 1, label + ': rightColWidth overflows viewport');
}

ok(layout.rightColCollidesClock(1080, 460, 340, 1.0) === true,
   'portrait 1080p should detect rightCol/clock horizontal collision');
ok(layout.rightColCollidesClock(1920, 460, 340, 1.0) === false,
   '1080p landscape should not collide rightCol with clock');
ok(layout.rightColCollidesClock(2560, 460, 340, 1.0) === false,
   '1440p landscape should not collide rightCol with clock');

const withScale = settings.parseSettings([
  'User', '', '80', '-', 'top', 'snd', 'true', 'true', 'auto', '{}', 'mac', '{}', 'false', '1.15'
].join('\n'));
ok(withScale.uiScaleAuto === false, 'parseSettings did not read uiScaleAuto=false');
ok(Math.abs(withScale.uiScaleManual - 1.15) < 1e-6, 'parseSettings did not read uiScaleManual=1.15');

const legacy = settings.parseSettings([
  'User', '', '80', '-', 'top', 'snd', 'true', 'true', 'auto', '{}', 'mac', '{}'
].join('\n'));
ok(legacy.uiScaleAuto === true && legacy.uiScaleManual === 1.0,
   'parseSettings did not default missing uiScale fields to auto=true, manual=1.0');

ok(!/height\s*\/\s*1200/.test(lockScreen), 'LockScreen.qml still uses height / 1200');
ok(!/height\s*\/\s*1200/.test(greeterScreen), 'GreeterScreen.qml still uses height / 1200');
ok(/import "LockLayout\.js" as LockLayout/.test(lockScreen), 'LockScreen.qml does not import LockLayout.js');
ok(/uiScaleAuto/.test(lockShell) && /uiScaleManual/.test(lockShell), 'shell.qml does not read bar.uiScale settings');

if (bad) process.exit(1);
console.log('lock-layout: ok');
