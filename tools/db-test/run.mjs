// Runs supabase/migrations and supabase/tests/database/*.sql (pgTAP) inside
// PGlite: real Postgres compiled to WebAssembly, no Docker needed.
//
//   cd tools/db-test && npm install && npm test
//
// The same test files run unchanged against the real local stack with
// `supabase test db`; this runner is for machines without Docker.

import { PGlite } from '@electric-sql/pglite';
import { pgtap } from '@electric-sql/pglite-pgtap';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '../../supabase');
const only = process.argv[2]; // optional substring filter for test files

const sqlFiles = (dir) =>
  fs.readdirSync(dir).filter((f) => f.endsWith('.sql')).sort().map((f) => path.join(dir, f));

const db = await PGlite.create({ extensions: { pgtap } });
await db.exec('set search_path to public, extensions');
await db.exec(fs.readFileSync(path.join(here, 'supabase-shim.sql'), 'utf8'));

for (const file of sqlFiles(path.join(root, 'migrations'))) {
  try {
    await db.exec(fs.readFileSync(file, 'utf8'));
  } catch (err) {
    console.error(`✗ migration ${path.basename(file)}: ${err.message}`);
    if (err.position) console.error(`  at position ${err.position}`);
    process.exit(1);
  }
}
console.log('✓ migrations applied\n');

let passed = 0;
let failed = 0;
for (const file of sqlFiles(path.join(root, 'tests', 'database'))) {
  const name = path.basename(file);
  if (only && !name.includes(only) && !name.startsWith('00000')) continue;
  let lines = [];
  // pg_prove gives every file a fresh connection; emulate that (pgTAP keeps its plan in temp tables).
  await db.exec('discard all');
  await db.exec('set search_path to public, extensions');
  try {
    const results = await db.exec(fs.readFileSync(file, 'utf8'));
    for (const r of results) for (const row of r.rows) {
      const v = Object.values(row)[0];
      if (typeof v === 'string') lines.push(...v.split('\n'));
    }
  } catch (err) {
    console.log(`✗ ${name}: aborted: ${err.message}`);
    failed++;
    await db.exec('rollback').catch(() => {});
    continue;
  }
  const oks = lines.filter((l) => /^ok \d+/.test(l)).length;
  const notOks = lines.filter((l) => /^not ok \d+/.test(l));
  const plan = lines.find((l) => /^1\.\.\d+/.test(l));
  const planned = plan ? Number(plan.split('..')[1]) : NaN;
  const ok = notOks.length === 0 && oks === planned;
  console.log(`${ok ? '✓' : '✗'} ${name}: ${oks}/${planned} passed`);
  if (!ok) {
    for (let i = 0; i < lines.length; i++) {
      if (/^not ok/.test(lines[i])) {
        console.log('   ' + lines[i]);
        for (let j = i + 1; j < lines.length && lines[j].startsWith('#'); j++) console.log('   ' + lines[j]);
      }
    }
    if (oks + notOks.length !== planned) {
      const tail = lines.filter((l) => l.startsWith('#')).slice(-4);
      tail.forEach((l) => console.log('   ' + l));
    }
  }
  passed += oks;
  failed += notOks.length + (ok ? 0 : notOks.length ? 0 : 1);
}

console.log(`\n${failed ? '✗' : '✓'} ${passed} assertions passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
