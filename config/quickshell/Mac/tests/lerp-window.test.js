// lerp-window minimize: native compositor state on hyprlerp. A fake hyprctl
// records the dispatches.
const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawnSync } = require('child_process');
const { resolveAsset } = require('./_siblings');

const script = resolveAsset('bin/lerp-window');
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'lerp-window-'));
let bad = 0;
const fail = m => { console.error(m); bad++; };

function run(clients, args) {
  const log = path.join(dir, 'log');
  fs.writeFileSync(log, '');
  fs.writeFileSync(path.join(dir, 'clients.json'), JSON.stringify(clients));
  fs.writeFileSync(path.join(dir, 'hyprctl'),
    '#!/bin/sh\ncase "$1" in\n  clients) cat "$FAKE_DIR/clients.json" ;;\n  dispatch) printf "%s\\n" "$2" >> "$FAKE_DIR/log" ;;\nesac\n',
    { mode: 0o755 });
  const r = spawnSync(script, args, { encoding: 'utf8', env: { ...process.env, PATH: dir + ':' + process.env.PATH, FAKE_DIR: dir } });
  if (r.status !== 0) fail('lerp-window ' + args.join(' ') + ' exited ' + r.status + ': ' + r.stderr);
  return fs.readFileSync(log, 'utf8').trim().split('\n').filter(Boolean);
}

const A = '0xabc';
const ws = { id: 2, name: '2' };

let d = run([{ address: A, workspace: ws, tags: [], minimized: false }], ['minimize', A]);
if (d.length !== 1 || !d[0].includes('window.minimize') || !d[0].includes('action = "set"') || !d[0].includes('address:' + A))
  fail('native minimize: ' + JSON.stringify(d));

d = run([{ address: A, workspace: ws, minimized: true }, { address: '0xdef', workspace: ws, minimized: false }], ['restore-minimized']);
if (d.length !== 1 || !d[0].includes('action = "unset"') || !d[0].includes(A))
  fail('native restore: ' + JSON.stringify(d));

// unpop only undoes a pop this helper made (tag is the authority): an untagged
// window, even a floating/pinned one, gets no dispatch at all.
const active = { address: A, workspace: ws, floating: true, pinned: true };
function runActive(client, args) {
  fs.writeFileSync(path.join(dir, 'active.json'), JSON.stringify(client));
  fs.writeFileSync(path.join(dir, 'hyprctl'),
    '#!/bin/sh\ncase "$1" in\n  activewindow) cat "$FAKE_DIR/active.json" ;;\n  clients) cat "$FAKE_DIR/clients.json" ;;\n  dispatch) printf "%s\\n" "$2" >> "$FAKE_DIR/log" ;;\nesac\n',
    { mode: 0o755 });
  fs.writeFileSync(path.join(dir, 'log'), '');
  fs.writeFileSync(path.join(dir, 'clients.json'), JSON.stringify([client]));
  const r = spawnSync(script, args, { encoding: 'utf8', env: { ...process.env, PATH: dir + ':' + process.env.PATH, FAKE_DIR: dir } });
  if (r.status !== 0) fail('lerp-window ' + args.join(' ') + ' exited ' + r.status + ': ' + r.stderr);
  return fs.readFileSync(path.join(dir, 'log'), 'utf8').trim().split('\n').filter(Boolean);
}

d = runActive({ ...active, tags: [] }, ['unpop']);
if (d.length !== 0) fail('unpop touched an untagged window: ' + JSON.stringify(d));

d = runActive({ ...active, tags: ['lerp-pop'] }, ['unpop']);
if (d.length !== 3 || !d[0].includes('-lerp-pop') || !d[1].includes('window.pin') || !d[2].includes('window.float'))
  fail('unpop of a tagged window: ' + JSON.stringify(d));

d = runActive({ ...active, floating: false, pinned: false, tags: [] }, ['pop']);
if (d.length !== 5 || !d[d.length - 1].includes('+lerp-pop'))
  fail('pop of an untagged window: ' + JSON.stringify(d));

fs.rmSync(dir, { recursive: true, force: true });
process.exit(bad ? 1 : 0);
