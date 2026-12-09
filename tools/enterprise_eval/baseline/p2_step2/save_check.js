// P2 step 2, R9: node save_check.js <before world.json> <after world.json>
// Two saves are the same game when they differ only in what step 2 adds:
// enterprise.work.hours (the new register), enterprise.work.v from 2 to 3,
// and the decimals of clock_minutes (same whole minute). Anything else fails.
const fs = require('fs');
const a = JSON.parse(fs.readFileSync(process.argv[2]));
const b = JSON.parse(fs.readFileSync(process.argv[3]));
const bad = [], allowed = [];
function walk(x, y, p) {
  if (JSON.stringify(x) === JSON.stringify(y)) return;
  if (p === '.enterprise.work.hours' && x === undefined) { allowed.push(p + ': registro nuovo'); return; }
  if (p === '.enterprise.work.v' && x === 2 && y === 3) { allowed.push(p + ': 2 -> 3'); return; }
  if (p === '.clock_minutes' && typeof x === 'number' && typeof y === 'number' && Math.floor(x) === Math.floor(y)) { allowed.push(p + ': decimali'); return; }
  if (x && y && typeof x === 'object' && typeof y === 'object' && Array.isArray(x) === Array.isArray(y)) {
    for (const k of new Set([...Object.keys(x), ...Object.keys(y)])) walk(x[k], y[k], p + '.' + k);
    return;
  }
  bad.push(p + ': ' + String(JSON.stringify(x)).slice(0, 80) + ' | ' + String(JSON.stringify(y)).slice(0, 80));
}
walk(a, b, '');
console.log((bad.length ? 'DIVERSO ' : 'UGUALE ') + 'ammesse [' + allowed.join('; ') + ']' + (bad.length ? ' non ammesse ' + bad.length + ': ' + bad.slice(0, 8).join('; ') : ''));
process.exitCode = bad.length ? 1 : 0;
