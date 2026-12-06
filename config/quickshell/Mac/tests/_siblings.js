'use strict';
const fs = require('fs');
const path = require('path');

const REPO_ROOT = path.resolve(__dirname, '../../../..');
const SHELL_ROOT = path.resolve(__dirname, '..');

function isShellDir(dir) {
  return fs.existsSync(path.join(dir, 'plugins/builtin')) ||
    fs.existsSync(path.join(dir, 'shell.qml'));
}

function resolveSibling(envVar, siblingName, marker, legacyEnvVar) {
  let raw = process.env[envVar];
  if (raw && envVar === 'LERP_DIR' && isShellDir(path.resolve(raw))) raw = '';
  if (!raw && legacyEnvVar) raw = process.env[legacyEnvVar];
  const dir = raw ? path.resolve(raw) : path.resolve(REPO_ROOT, '..', siblingName);
  return fs.existsSync(marker ? path.join(dir, marker) : dir) ? dir : null;
}

function coreDir() {
  return resolveSibling('LERP_CORE_DIR', 'core', 'qml/LerpCore');
}

function coreQmlDir() {
  const dir = coreDir();
  return dir ? path.join(dir, 'qml/LerpCore') : null;
}

function corePath(rel) {
  const core = coreDir();
  const qml = coreQmlDir();
  if (!core || !qml) return path.join(SHELL_ROOT, rel);
  const norm = rel.replace(/^\.?\//, '');
  if (norm === 'services') return qml;
  if (norm.startsWith('services/')) return path.join(qml, norm.slice('services/'.length));
  if (norm === 'bin' || norm.startsWith('bin/')) return path.join(core, norm);
  if (norm === 'ui/EmojiData.js') return path.join(qml, 'lib/EmojiData.js');
  if (norm === 'ui/CaptureGate.js') return path.join(qml, 'lib/CaptureGate.js');
  if (norm === 'ui/Recording.js') return path.join(qml, 'lib/Recording.js');
  if (norm === 'ui/SettingsSig.js') return path.join(qml, 'lib/SettingsSig.js');
  if (norm === 'components/ToneMap.js') return path.join(qml, 'lib/ToneMap.js');
  if (norm === 'ui/I18n.js') return path.join(qml, 'lib/I18n.js');
  if (norm.startsWith('ui/lang/')) return path.join(qml, 'lib', norm.slice('ui/'.length));
  return path.join(qml, norm);
}

function resolveAsset(rel, root = SHELL_ROOT) {
  const local = path.join(root, rel);
  if (fs.existsSync(local)) return local;
  return corePath(rel);
}

function lerpDir() {
  return resolveSibling('LERP_DIR', 'lerp', 'config/hypr/hyprland.lua', 'LERP_ROOT');
}

function sessionDir() {
  return lerpDir();
}

function windowsDir() {
  return resolveSibling('HYPRDECOR_DIR', 'hyprdecor', 'src');
}

function pluginDir() {
  return windowsDir();
}

function docsDir() {
  return resolveSibling('LERP_DIR', 'lerp', 'docs');
}

function skipSibling(testName, siblingName, envVar) {
  console.log(`SKIP: ${testName}: ${siblingName} absent (set ${envVar})`);
}

module.exports = { REPO_ROOT, SHELL_ROOT, resolveSibling, coreDir, coreQmlDir, corePath, resolveAsset, lerpDir, sessionDir, windowsDir, pluginDir, docsDir, skipSibling };
