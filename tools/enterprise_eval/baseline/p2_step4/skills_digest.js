// skills_digest.js <world.json>...: one hash of every person's skills (and the player's), for comparing two runs.
const fs = require('fs'), crypto = require('crypto');
function canon(v) { if (Array.isArray(v)) return '[' + v.map(canon).join(',') + ']'; if (v && typeof v === 'object') return '{' + Object.keys(v).sort().map(k => k + ':' + canon(v[k])).join(',') + '}'; return typeof v === 'number' ? v.toFixed(3) : String(v); }
for (const f of process.argv.slice(2)) {
  const j = JSON.parse(fs.readFileSync(f, 'utf8'));
  const rows = j.people.map(p => p.id + '=' + canon(p.skills || {})).sort();
  rows.push('player=' + canon((j.player || {}).skills || {}));
  console.log(crypto.createHash('sha256').update(rows.join('\n')).digest('hex').slice(0, 12), j.people.length, f.split('/').slice(-5, -3).join('/'));
}
