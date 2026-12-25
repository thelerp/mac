const fs = require('fs');
const path = require('path');
const vm = require('vm');

const srcPath = path.join(__dirname, '..', 'components', 'ControlCenterLayout.js');
const code = fs.readFileSync(srcPath, 'utf8').replace(/^\s*\.pragma\s+library\s*/m, '');
const sandbox = {};
vm.runInNewContext(code, sandbox, { filename: srcPath });
const L = sandbox;

let bad = 0;
const ok = (cond, msg) => { if (!cond) { console.error('controlcenter-layout: ' + msg); bad++; } };
const eq = (actual, expected, msg) => {
  const a = JSON.stringify(actual), e = JSON.stringify(expected);
  if (a !== e) ok(false, msg + '\n  expected ' + e + '\n  got      ' + a);
};

function byId(plan) {
  const m = {};
  for (const it of plan.items) m[it.id] = it;
  return m;
}

function noOverlaps(plan, label) {
  const seen = new Set();
  for (const it of plan.items) {
    ok(it.col >= 0 && it.col + it.w <= 4 && it.row >= 0, `${label}: ${it.id} out of bounds (${it.col},${it.row} ${it.w}x${it.h})`);
    for (let r = it.row; r < it.row + it.h; r++) {
      for (let c = it.col; c < it.col + it.w; c++) {
        const key = c + ',' + r;
        ok(!seen.has(key), `${label}: overlap at (${key}) for ${it.id}`);
        seen.add(key);
      }
    }
  }
}

// Default auto-packed layout remains stable and overlap-free.
const defPlan = L.layout(L.ccDefault, 64, 12, 12);
noOverlaps(defPlan, 'default');
eq(defPlan.rows, 6, 'default row count');
const defMap = byId(defPlan);
eq([defMap.wifi.col, defMap.wifi.row, defMap.wifi.w, defMap.wifi.h], [0, 0, 2, 1], 'default wifi');
eq([defMap.nowplaying.col, defMap.nowplaying.row, defMap.nowplaying.w, defMap.nowplaying.h], [2, 0, 2, 2], 'default nowplaying');
eq([defMap.bluetooth.col, defMap.bluetooth.row, defMap.bluetooth.w, defMap.bluetooth.h], [0, 1, 2, 1], 'default bluetooth');
eq([defMap.display.col, defMap.display.row, defMap.display.w, defMap.display.h], [0, 4, 4, 1], 'default display');
eq([defMap.sound.col, defMap.sound.row, defMap.sound.w, defMap.sound.h], [0, 5, 4, 1], 'default sound');

// Entry parsing and serialization keep ":" before "@" for legacy split-on-colon consumers.
eq(L.entryId('wifi:2x2@1,3'), 'wifi', 'entryId positioned');
eq(L.entryId('wifi@1,3'), 'wifi', 'entryId at-only');
const parsed = L.parseEntry('wifi:2x2@2,3');
eq([parsed.id, parsed.w, parsed.h, parsed.hasPos, parsed.col, parsed.row], ['wifi', 2, 2, true, 2, 3], 'parse positioned');
const clamped = L.parseEntry('wifi:2x1@3,0');
eq(clamped.col, 2, 'parse clamps col to COLS - w');
const invalidSize = L.parseEntry('wifi:4x2@0,0');
eq([invalidSize.w, invalidSize.h], [2, 1], 'invalid size falls back to default');
eq(L.formatEntry('airplane', 2, 2, 1, 4, true), 'airplane:2x2@1,4', 'format positioned');
ok(L.formatEntry('airplane', 1, 1, 0, 2, true).indexOf(':') > 0, 'positioned format includes colon');

// Moving into empty bottom row leaves horizontal gaps intact and keeps other tiles stationary.
const movedBottom = L.moveTo(L.ccDefault, 'airplane', 2, 6);
const mbPlan = L.layout(movedBottom, 64, 12, 12);
noOverlaps(mbPlan, 'movedBottom');
const mbMap = byId(mbPlan);
eq([mbMap.airplane.col, mbMap.airplane.row], [2, 6], 'airplane lands in requested bottom row slot');
eq([mbMap.wifi.col, mbMap.wifi.row], [0, 0], 'wifi stays stationary');
eq([mbMap.sound.col, mbMap.sound.row], [0, 5], 'sound stays stationary');

// Moving onto an equal-sized tile swaps cleanly.
const swapped = L.moveTo(L.ccDefault, 'wifi', 0, 1);
const swPlan = L.layout(swapped, 64, 12, 12);
noOverlaps(swPlan, 'swapped');
const swMap = byId(swPlan);
eq([swMap.wifi.col, swMap.wifi.row], [0, 1], 'wifi moved to bluetooth slot');
eq([swMap.bluetooth.col, swMap.bluetooth.row], [0, 0], 'bluetooth swapped to wifi slot');
eq([swMap.nowplaying.col, swMap.nowplaying.row], [2, 0], 'nowplaying untouched on swap');

// Resizing a right-edge 1x1 toggle to 2x1 shifts left cleanly and resolves collisions.
const grown = L.setSize(L.ccDefault, 'keepawake', 2, 1);
const gPlan = L.layout(grown, 64, 12, 12);
noOverlaps(gPlan, 'grown');
const gMap = byId(gPlan);
eq([gMap.keepawake.col, gMap.keepawake.row, gMap.keepawake.w, gMap.keepawake.h], [2, 2, 2, 1], 'right-edge grow shifts to col 2');

// All toggle tiles support small (1x1), medium (2x1), large (2x2).
const largeAir = L.setSize(L.ccDefault, 'airplane', 2, 2);
const laPlan = L.layout(largeAir, 64, 12, 12);
noOverlaps(laPlan, 'largeAir');
eq([byId(laPlan).airplane.w, byId(laPlan).airplane.h], [2, 2], 'airplane resizes to 2x2');

// Sliders support 4x1, 2x1, and tall 1x2; nowplaying supports 2x2, 4x1, 4x2.
eq(L.nearestSize('display', 1.1, 1.9), [1, 2], 'nearestSize display -> 1x2');
eq(L.nearestSize('display', 2.2, 1.0), [2, 1], 'nearestSize display -> 2x1');
eq(L.nearestSize('display', 3.6, 1.0), [4, 1], 'nearestSize display -> 4x1');
eq(L.nearestSize('nowplaying', 3.5, 1.1), [4, 1], 'nearestSize nowplaying -> 4x1');
eq(L.nearestSize('nowplaying', 3.5, 1.9), [4, 2], 'nearestSize nowplaying -> 4x2');
eq(L.nearestSize('nowplaying', 2.0, 1.8), [2, 2], 'nearestSize nowplaying -> 2x2');

const tallSound = L.setSize(L.ccDefault, 'sound', 1, 2);
const tsPlan = L.layout(tallSound, 64, 12, 12);
noOverlaps(tsPlan, 'tallSound');
eq([byId(tsPlan).sound.w, byId(tsPlan).sound.h], [1, 2], 'sound resizes to 1x2');

// Cycle resize advances through sizes.
const cycled1 = L.resize(['airplane'], 'airplane');
eq(L.parseEntry(cycled1[0]).w, 2, 'airplane cycles 1x1 -> 2x1');
const cycled2 = L.resize(cycled1, 'airplane');
eq([L.parseEntry(cycled2[0]).w, L.parseEntry(cycled2[0]).h], [2, 2], 'airplane cycles 2x1 -> 2x2');
const cycled3 = L.resize(cycled2, 'airplane');
eq([L.parseEntry(cycled3[0]).w, L.parseEntry(cycled3[0]).h], [1, 1], 'airplane cycles 2x2 -> 1x1');

// Add at explicit grid slot, remove, and compact empty rows.
const addedAt = L.addAt(L.ccDefault, 'gaming', 2, 6);
const aaPlan = L.layout(addedAt, 64, 12, 12);
noOverlaps(aaPlan, 'addedAt');
eq([byId(aaPlan).gaming.col, byId(aaPlan).gaming.row], [2, 6], 'addAt places new control at target slot');

const removedRow = L.remove(['wifi:2x1@0,0', 'display:4x1@0,1', 'sound:4x1@0,2'], 'display');
const rrPlan = L.layout(removedRow, 64, 12, 12);
noOverlaps(rrPlan, 'removedRow');
eq([byId(rrPlan).sound.col, byId(rrPlan).sound.row], [0, 1], 'removing sole row occupant compacts empty row');

// Hidden hardware controls are preserved across moves and resizes.
const noBt = id => id !== 'bluetooth';
const movedHidden = L.moveTo(L.ccDefault, 'airplane', 0, 1, noBt);
ok(L.indexOf(movedHidden, 'bluetooth') >= 0, 'hidden bluetooth entry preserved across move');

// Plugin control tiles are optional catalog items (never auto-added to defaults) and support full add/move/resize/remove.
const vpnSpec = L.makePluginSpec({ pluginId: 'proton-vpn', title: 'Proton VPN', size: '2x1', kind: 'toggle', icon: 'shield' });
eq(vpnSpec.id, 'plugin/proton-vpn', 'plugin control id');
eq(vpnSpec.category, 'plugins', 'plugin category');
ok(L.indexOf(L.ccDefault, vpnSpec.id) < 0, 'plugin control is not auto-added to ccDefault');
const fullCatalog = L.catalog().concat([vpnSpec]);
const withVpn = L.addAt(L.ccDefault, vpnSpec.id, 0, 6, null, fullCatalog);
const vpnPlan = L.layout(withVpn, 64, 12, 12, fullCatalog);
noOverlaps(vpnPlan, 'withVpn');
eq([byId(vpnPlan)[vpnSpec.id].col, byId(vpnPlan)[vpnSpec.id].row, byId(vpnPlan)[vpnSpec.id].w, byId(vpnPlan)[vpnSpec.id].h], [0, 6, 2, 1], 'plugin added at explicit slot');
const largeVpn = L.setSize(withVpn, vpnSpec.id, 2, 2, null, fullCatalog);
const lvPlan = L.layout(largeVpn, 64, 12, 12, fullCatalog);
noOverlaps(lvPlan, 'largeVpn');
eq([byId(lvPlan)[vpnSpec.id].w, byId(lvPlan)[vpnSpec.id].h], [2, 2], 'plugin resizes to 2x2');
const removedVpn = L.remove(largeVpn, vpnSpec.id, null, fullCatalog);
ok(L.indexOf(removedVpn, vpnSpec.id) < 0, 'plugin removed cleanly');

if (bad) process.exit(1);
console.log('controlcenter-layout: ok');
