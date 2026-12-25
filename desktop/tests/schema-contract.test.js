// Schema/defaults contract: the C++ store infers types from defaults.json and
// layers ranges/enums/global-only policy from schema.json. This test keeps the
// two artifacts and their nested token maps from drifting apart.
const fs = require('fs');
const path = require('path');
const { coreDir, resolveAsset } = require('./_siblings');

const root = path.join(__dirname, '..');
const dir = resolveAsset('settings/schema');
const defaultsDoc = JSON.parse(fs.readFileSync(path.join(dir, 'defaults.json'), 'utf8'));
const schemaDoc = JSON.parse(fs.readFileSync(path.join(dir, 'schema.json'), 'utf8'));
const defaults = defaultsDoc.defaults || {};
const sections = schemaDoc.sections || {};

let bad = 0;
const ok = (cond, msg) => { if (!cond) { console.error(msg); bad++; } };

const expectedSections = ['appearance', 'glass', 'bar', 'input', 'power', 'notifications', 'spotlight', 'system', 'accessibility', 'dock', 'widgets', 'tokens', 'plugins', 'titlebars'];
ok(JSON.stringify(Object.keys(defaults).sort()) === JSON.stringify(expectedSections.slice().sort()),
   'defaults.json sections changed: ' + Object.keys(defaults).join(', '));
ok(JSON.stringify(Object.keys(sections).sort()) === JSON.stringify(expectedSections.slice().sort()),
   'schema.json sections changed: ' + Object.keys(sections).join(', '));
ok(defaultsDoc.schemaVersion === 1,
   'defaults.json schemaVersion is not 1');
ok(!/Generated from services\/Settings\.qml/.test(defaultsDoc._comment || ''),
   'defaults.json still claims it was generated from the retired QML implementation');

function typeOk(type, value) {
  if (type === undefined) return true; // unannotated: the store infers from the default
  if (type === 'bool') return typeof value === 'boolean';
  if (type === 'string') return typeof value === 'string';
  if (type === 'number') return typeof value === 'number' && Number.isFinite(value);
  if (type === 'array') return Array.isArray(value);
  if (type === 'object') return value !== null && typeof value === 'object' && !Array.isArray(value);
  // `any` is a store-internal result for an unannotated default, never a
  // schema spelling. An unrecognized explicit type must fail, not pass.
  return false;
}
const knownTypes = new Set(['bool', 'string', 'number', 'array', 'object']);

function flatten(obj, prefix, out) {
  for (const [key, value] of Object.entries(obj)) {
    const p = prefix ? prefix + '.' + key : key;
    if (value !== null && typeof value === 'object' && !Array.isArray(value)) {
      flatten(value, p, out);
    } else {
      out.set(p, value);
    }
  }
  return out;
}

for (const section of expectedSections) {
  const spec = sections[section] || {};
  const values = defaults[section] || {};
  const fields = spec.fields || {};
  const leaves = flatten(values, '', new Map());

  for (const [fieldPath, rule] of Object.entries(fields)) {
    if (Object.prototype.hasOwnProperty.call(rule, 'type')) {
      ok(knownTypes.has(rule.type),
         section + '.' + fieldPath + ': unrecognized explicit type ' + JSON.stringify(rule.type));
    }
    ok(leaves.has(fieldPath),
       section + ': schema field ' + fieldPath + ' has no default value');
    if (!leaves.has(fieldPath)) continue;
    const value = leaves.get(fieldPath);
    ok(typeOk(rule.type, value),
       section + '.' + fieldPath + ': default does not match type ' + rule.type);
    if (Array.isArray(rule.enum)) {
      ok(rule.enum.includes(value),
         section + '.' + fieldPath + ': default is not in its enum');
    }
    if (typeof value === 'number') {
      if (typeof rule.min === 'number') ok(value >= rule.min, section + '.' + fieldPath + ': default below min');
      if (typeof rule.max === 'number') ok(value <= rule.max, section + '.' + fieldPath + ': default above max');
    }
  }

  const globalKeys = Array.isArray(spec.globalOnlyKeys) ? spec.globalOnlyKeys : [];
  if (Object.prototype.hasOwnProperty.call(spec, 'globalOnly')) {
    ok(typeof spec.globalOnly === 'boolean', section + ': globalOnly is not a boolean');
  }
  if (Object.prototype.hasOwnProperty.call(spec, 'globalOnlyKeys')) {
    ok(Array.isArray(spec.globalOnlyKeys), section + ': globalOnlyKeys is not an array');
  }
  ok(new Set(globalKeys).size === globalKeys.length, section + ': globalOnlyKeys has duplicates');
  for (const key of globalKeys) {
    ok(typeof key === 'string' && key !== '', section + ': globalOnlyKeys has a non-string key');
    ok(Object.prototype.hasOwnProperty.call(values, key),
       section + ': globalOnly key ' + key + ' has no default');
  }
  // The store's contract (Schema::isGlobalOnly/globalOnlyKeys): a section is
  // either global as a whole, or names the per-key exceptions. A section that
  // is neither would silently make every key per-monitor.
  if (spec.globalOnly !== true) {
    ok(globalKeys.length > 0, section + ': non-global section must list its global-only keys');
  }
}

// Pin the two shapes the store actually consumes, so a missing/renamed policy
// flag cannot turn a whole section per-monitor by accident.
for (const section of ['appearance', 'glass', 'input', 'power', 'notifications', 'spotlight', 'system', 'widgets', 'tokens', 'plugins', 'titlebars']) {
  ok(sections[section] && sections[section].globalOnly === true,
     'schema.json: ' + section + ' is no longer a whole global-only section');
}
for (const section of ['bar', 'dock']) {
  ok(sections[section] && sections[section].globalOnly !== true
     && Array.isArray(sections[section].globalOnlyKeys) && sections[section].globalOnlyKeys.length > 0,
     'schema.json: ' + section + ' must list its global-only keys');
}

// Unannotated fields keep the store's default-value inference; only an
// explicit `type` overrides it. Keep that behavior from being replaced by a
// requirement that every field be annotated.
const inferredFields = [];
for (const spec of Object.values(sections)) {
  for (const [fieldPath, rule] of Object.entries(spec.fields || {})) {
    if (!Object.prototype.hasOwnProperty.call(rule, 'type')) inferredFields.push(fieldPath);
  }
}
ok(inferredFields.length > 0,
   'schema.json annotates every field; store inference for unannotated defaults is no longer exercised');
const coreRoot = coreDir() || path.join(root, '..', '..', '..');
const schemaCpp = fs.readFileSync(path.join(coreRoot, 'settings-core', 'src', 'Schema.cpp'), 'utf8');
ok(/registerNestedFields\(rule, QString\(\), defaults\.section\(section\)\)/.test(schemaCpp),
   'the store no longer infers field types from defaults.json');
ok(/if \(fieldSpec\.contains\(QStringLiteral\("type"\)\)\)[\s\S]{0,120}field\.type = parseType/.test(schemaCpp),
   'an explicit schema type no longer overrides the inferred type');

// A field rule for a section that has no defaults is silently ignored by the
// C++ loader; keep that from happening by accident.
for (const section of Object.keys(sections)) {
  ok(Object.prototype.hasOwnProperty.call(defaults, section),
     'schema.json section ' + section + ' has no defaults');
}

// Nested token objects are the easiest place for a path typo to hide.
const tokenLeaves = flatten(defaults.tokens || {}, '', new Map());
for (const p of tokenLeaves.keys()) {
  ok(Object.prototype.hasOwnProperty.call((sections.tokens || {}).fields || {}, p),
     'schema.json tokens misses ' + p);
}

if (bad) process.exit(1);
console.log('schema-contract: ok');
