// BarGlyph kinds: BarGlyphItem's C++ `allKinds()` list is the single source
// for the string surface. Every literal kind at a BarGlyph call site and every
// paint branch in BarGlyphItem.cpp must exist, and a dynamic kind outside the
// list must warn once instead of painting a silent blank icon.
const fs = require('fs');
const path = require('path');

const root = path.join(__dirname, '..');
const glyphPath = path.join(root, 'components/BarGlyph.qml');
const glyph = fs.readFileSync(glyphPath, 'utf8');
const coreDir = process.env.LERP_CORE_DIR || path.resolve(root, '../../lerp/core');
const cppPath = path.join(coreDir, 'settings-core/src/BarGlyphItem.cpp');
const cpp = fs.readFileSync(cppPath, 'utf8');
let bad = 0;
const ok = (cond, msg) => { if (!cond) { console.error(msg); bad++; } };

ok(/\bBarGlyphItem\s*\{/.test(glyph), 'BarGlyph.qml must wrap native C++ BarGlyphItem');

const listMatch = /BarGlyphItem::allKinds\(\)[\s\S]*?const QStringList list\s*=\s*\{([\s\S]*?)\};/.exec(cpp);
ok(listMatch, 'BarGlyphItem.cpp has no allKinds() list');
const kinds = listMatch ? [...listMatch[1].matchAll(/QStringLiteral\("([^"]*)"\)/g)].map(m => m[1]) : [];
ok(kinds.length > 0, 'BarGlyphItem allKinds() list is empty');
ok(new Set(kinds).size === kinds.length, 'BarGlyphItem allKinds() list has duplicates');

// Source side: every paint branch uses a listed kind, and every listed kind
// has an explicit paint branch in BarGlyphItem::renderGlyph.
const drawn = [...cpp.matchAll(/k == QLatin1String\("([^"]+)"\)/g)].map(m => m[1]);
for (const k of drawn) ok(kinds.includes(k), 'BarGlyphItem paints "' + k + '" but does not list it');
const covered = new Set(drawn);
for (const k of kinds) {
  ok(covered.has(k), 'BarGlyphItem lists "' + k + '" but no paint branch draws it');
}

// Call sites: collect the literal kinds in every BarGlyph { } block. Comparison
// strings (modelData.type === "vpn") are stripped; only result values remain.
function blocks(src) {
  const out = [];
  const re = /(^|[^\w.])BarGlyph\s*\{/g;
  let m;
  while ((m = re.exec(src)) !== null) {
    const start = m.index + m[0].length - 1;
    let depth = 0, quote = null;
    for (let i = start; i < src.length; i++) {
      const c = src[i];
      if (quote) { if (c === '\\') i++; else if (c === quote) quote = null; continue; }
      if (c === '"' || c === "'" || c === '`') { quote = c; continue; }
      if (c === '/' && src[i + 1] === '/') { i = src.indexOf('\n', i); if (i < 0) break; continue; }
      if (c === '{') depth++;
      else if (c === '}' && --depth === 0) { out.push(src.slice(start, i + 1)); break; }
    }
  }
  return out;
}
function kindExpressions(block) {
  // `kind:` is a property anywhere in the block body, not only at the start of
  // a line: 21 BarGlyph call sites are one-line delegates (`BarGlyph { ...; kind:
  // "speaker"; ... }`), and a line-leading match skipped every one of them.
  const out = [];
  const re = /(?:^|[\n;{])([ \t]*)kind\s*:\s*/g;
  let m;
  while ((m = re.exec(block)) !== null) {
    const indent = m[1].length;
    const start = m.index + m[0].length;
    let i = start, depth = 0, quote = null, end = block.length;
    for (; i < block.length; i++) {
      const c = block[i];
      if (quote) { if (c === '\\') i++; else if (c === quote) quote = null; continue; }
      if (c === '"' || c === "'" || c === '`') { quote = c; continue; }
      if (c === '(' || c === '[' || c === '{') depth++;
      else if (c === ')' || c === ']' || c === '}') { if (depth === 0) { end = i; break; } depth--; }
      else if (c === ';' && depth === 0) { end = i; break; }
    }
    const lines = block.slice(start, end).split('\n');
    if (lines.length > 1) {
      const keep = [lines[0]];
      for (let j = 1; j < lines.length; j++) {
        const line = lines[j];
        if (line.trim() && /^\s*/.exec(line)[0].length <= indent) break;
        keep.push(line);
      }
      out.push(keep.join('\n'));
    } else out.push(lines[0]);
  }
  return out;
}
// The extractor must read a one-line delegate and stop at its semicolon.
{
  const probe = kindExpressions('{ anchors.centerIn: parent; kind: "speaker"; color: "c" }');
  ok(probe.length === 1 && /"speaker"/.test(probe[0]) && !/color/.test(probe[0]),
     'kind extraction does not isolate a one-line `kind:` value');
}
const qmlFiles = [];
(function walk(dir) {
  for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
    if (ent.name.startsWith('.') || ent.name === 'tests' || ent.name === '__pycache__') continue;
    const p = path.join(dir, ent.name);
    if (ent.isDirectory()) walk(p);
    else if (ent.name.endsWith('.qml')) qmlFiles.push(p);
  }
})(root);

let siteKinds = 0;
for (const file of qmlFiles) {
  const src = fs.readFileSync(file, 'utf8');
  for (const block of blocks(src)) {
    for (let expr of kindExpressions(block)) {
      // A one-line delegate may put the next property after a semicolon.
      let quote = null, cut = -1;
      for (let i = 0; i < expr.length; i++) {
        const c = expr[i];
        if (quote) { if (c === '\\') i++; else if (c === quote) quote = null; continue; }
        if (c === '"' || c === "'" || c === '`') quote = c;
        else if (c === ';') { cut = i; break; }
      }
      if (cut >= 0) expr = expr.slice(0, cut);
      expr = expr
        .replace(/(?:===|!==|==|!=)\s*"[^"]*"/g, ' ')
        .replace(/"[^"]*"\s*(?:===|!==|==|!=)/g, ' ');
      for (const lit of expr.matchAll(/"([^"]+)"/g)) {
        siteKinds++;
        const rel = path.relative(root, file);
        ok(kinds.includes(lit[1]), rel + ' uses BarGlyph kind "' + lit[1] + '", which BarGlyph does not list');
      }
    }
  }
}
ok(siteKinds >= 15, 'the call-site scan found too few literal BarGlyph kinds; it is not testing anything');

// Dynamic surface: an unknown kind warns once and still paints the same blank
// icon; known kinds and the empty string stay silent.
const handler = /onKindChanged:\s*\{([\s\S]*?)\n    \}/.exec(glyph);
ok(handler, 'BarGlyph has no onKindChanged warn handler');
if (handler) {
  const run = new Function('kind', 'knownKind', 'warnedKinds', 'requestPaint', 'console', handler[1]);
  const warns = [];
  const warnedKinds = [];
  const paint = () => {};
  const logger = { warn: (...a) => warns.push(a.join(' ')) };
  const fire = (kind, known) => run.call(null, kind, known, warnedKinds, paint, logger);
  fire('mouse', false); fire('mouse', false); fire('arch', true); fire('', false);
  ok(warnedKinds.join(',') === 'mouse', 'an unknown kind is not warned exactly once');
  ok(warns.length === 1 && /unknown kind.*mouse/.test(warns[0]), 'the unknown-kind warning text changed');
}

if (bad) process.exit(1);
console.log('bar-glyph-kinds: ok');
