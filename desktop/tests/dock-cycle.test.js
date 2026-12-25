// Dock wheel cycling: pure rules from components/DockCycle.js, plus static checks
// that Dock and DockWindow wire the wheel to them. No QML runtime needed.
const fs = require('fs');
const path = require('path');

const root = path.join(__dirname, '..');
const read = p => fs.readFileSync(path.join(root, p), 'utf8');
const D = require('../components/DockCycle.js');
let bad = 0;
const fail = msg => { console.error('dock-cycle: ' + msg); bad++; };
const eq = (actual, expected, msg) => {
  const a = JSON.stringify(actual), e = JSON.stringify(expected);
  if (a !== e) fail(msg + '\n  expected ' + e + '\n  got      ' + a);
};

const A = ['0xa1', '0xb2', '0xc3'];

// ── next / previous / wrap ────────────────────────────────────────────────
eq(D.cycleTarget(A, '0xa1', 1), '0xb2', 'next from first');
eq(D.cycleTarget(A, '0xb2', 1), '0xc3', 'next from middle');
eq(D.cycleTarget(A, '0xc3', 1), '0xa1', 'next wraps to first');
eq(D.cycleTarget(A, '0xa1', -1), '0xc3', 'previous wraps to last');
eq(D.cycleTarget(A, '0xc3', -1), '0xb2', 'previous from last');

// ── start when the focused window is not one of this app's windows ───────
eq(D.cycleTarget(A, '0xdead', 1), '0xa1', 'unknown focus starts at first (next)');
eq(D.cycleTarget(A, '', -1), '0xa1', 'no focus starts at first (previous)');

// address comparison ignores the 0x prefix and case
eq(D.cycleTarget(['0xABC', '0xdef'], 'abc', 1), '0xdef', 'address match ignores prefix and case');

// ── stable order: the result depends only on list order, not on focus history ──
// Focus has already moved around (c3 was focused last, then a1); the next step
// still follows list order a1 -> b2 -> c3.
let seq = [], cur = '0xa1';
for (let i = 0; i < 4; i++) { cur = D.cycleTarget(A, cur, 1); seq.push(cur); }
eq(seq, ['0xb2', '0xc3', '0xa1', '0xb2'], 'repeated next steps follow the stable order');

// ── 0 or 1 windows: nothing to do ─────────────────────────────────────────
eq(D.cycleTarget([], '', 1), null, 'no windows: no-op');
eq(D.cycleTarget(['0xa1'], '0xa1', 1), null, 'one window: no-op');
eq(D.cycleTarget(['0xa1'], '0xa1', -1), null, 'one window: no-op (previous)');
eq(D.cycleTarget(undefined, '', 1), null, 'missing list: no-op');
eq(D.cycleTarget(A, '0xa1', 0), null, 'zero steps: no-op');

// ── wheel units: notch vs trackpad pixels ─────────────────────────────────
eq(D.wheelUnits({ angleDelta: { y: -120 }, pixelDelta: { y: 0 } }), -120, 'notch uses angleDelta');
eq(D.wheelUnits({ angleDelta: { y: 0 }, pixelDelta: { y: 10 } }), 120, '10 px is one notch');
eq(D.wheelUnits({ angleDelta: { y: 0 }, pixelDelta: { y: 0 } }), 0, 'no movement');

// ── step accumulation and throttle ────────────────────────────────────────
// scroll down (negative angle) gives +1 (next), scroll up gives -1 (previous)
let r = D.wheelStep(D.wheelState(), -120, 1000);
eq(r.steps, 1, 'one notch down steps forward');
r = D.wheelStep(D.wheelState(), 120, 1000);
eq(r.steps, -1, 'one notch up steps back');

// A notch inside the throttle window is held until another movement.
let st = D.wheelStep(D.wheelState(), -120, 1000).state;
r = D.wheelStep(st, -120, 1050);
eq(r.steps, 0, 'second notch within 150 ms is throttled');
r = D.wheelStep(r.state, 0, 1160);
eq(r.steps, 0, 'a zero-delta event does not replay the throttled notch');
// once the interval has passed the next notch goes through
r = D.wheelStep(st, -120, 1150);
eq(r.steps, 1, 'notch after 150 ms steps');

// a fast 20-notch flick over 320 ms yields only a few steps, not 20
st = D.wheelState(); let total = 0;
for (let t = 0; t < 320; t += 16) { r = D.wheelStep(st, -120, t); st = r.state; total += r.steps; }
if (!(total >= 1 && total <= 4)) fail('flick produced ' + total + ' steps, expected 1..4');

// Five 2 px events reach one notch, with no step on the first four.
st = D.wheelState();
const pixelUnits = D.wheelUnits({ pixelDelta: { y: -2 }, angleDelta: { y: 0 } });
const pixelSteps = [];
for (let t = 0; t < 80; t += 16) {
  r = D.wheelStep(st, pixelUnits, t);
  st = r.state;
  pixelSteps.push(r.steps);
}
eq(pixelSteps, [0, 0, 0, 0, 1], 'sub-notch trackpad deltas accumulate to one step');

// reversing direction cancels the pending movement
st = D.wheelStep(D.wheelState(), -60, 0).state;
r = D.wheelStep(st, 120, 500);
eq(r.steps, 0, 'reverse scroll cancels a partial notch');

// ── static wiring ─────────────────────────────────────────────────────────
const dock = read('Dock.qml');
const win = read('components/DockWindow.qml') + '\n' + read('components/dock/DockCell.qml');
const js = read('components/DockCycle.js');
if (!/function\s+cycleTarget\s*\(/.test(js)) fail('DockCycle.js has no cycleTarget function');
if (!/import\s+"components\/DockCycle\.js"\s+as\s+DockCycle/.test(dock)) fail('Dock does not import DockCycle.js');
if (!/function\s+wheelCycle\s*\(/.test(dock)) fail('Dock has no wheelCycle handler');
if (!/DockCycle\.cycleTarget\(/.test(dock)) fail('wheelCycle does not use cycleTarget');
if (!/Hyprland\.dispatch\('hl\.dsp\.focus\(/.test(dock)) fail('wheelCycle does not focus through Hyprland.dispatch');
if (/sh\b.*-c/.test(dock.slice(dock.indexOf('function wheelCycle'), dock.indexOf('function wheelCycle') + 1500))) fail('wheelCycle spawns a shell');
if (!/onWheel:\s*wheel\s*=>\s*\{\s*wheel\.accepted\s*=\s*(?:cell\.|win\.)?host\.wheelCycle\(/.test(win)) fail('DockWindow icon MouseArea does not forward the wheel');

if (bad) process.exit(1);
console.log('dock-cycle: ok');
