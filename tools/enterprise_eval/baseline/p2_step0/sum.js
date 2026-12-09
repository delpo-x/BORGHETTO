// node sum.js <dir with fakeappN> : economy and learning summary of each save
const fs=require('fs'),path=require('path'),crypto=require('crypto');
const W=JSON.parse(fs.readFileSync('data/definitions/simulation/skills.json')).level;
const dir=process.argv[2];const out={};
for(const s of [1,2,3,4]){const f=`${dir}/fakeapp${s}/Borghetto/saves/world.json`;if(!fs.existsSync(f))continue;
 const raw=fs.readFileSync(f);const j=JSON.parse(raw);const acc=j.economy.accounts;const cl={};
 for(const[k,v]of Object.entries(acc)){const c=k.startsWith('hh_')?'famiglie':k.startsWith('ent_')?'imprese':k.startsWith('bld_')?'negozi':k.startsWith('ditta_')?'ditte':k;cl[c]=(cl[c]||0)+v;}
 const tot=Object.values(acc).reduce((a,b)=>a+b,0);
 const ppl=(j.people||[]).filter(p=>!p.tourist&&p.skills);const lv=p=>Object.values(p.skills).map(v=>v[0]*W[0]+v[1]*W[1]+v[2]*W[2]);
 const all=ppl.flatMap(lv);const top=ppl.map(p=>Math.max(0,...lv(p)));const skilled=id=>ppl.filter(p=>p.skills[id]&&(p.skills[id][0]*W[0]+p.skills[id][1]*W[1]+p.skills[id][2]*W[2])>=50).length;
 const ids=[...new Set(ppl.flatMap(p=>Object.keys(p.skills)))];const by={};for(const id of ids){const n=skilled(id);if(n)by[id]=n;}
 const w=j.enterprise?.work||{};
 out[s]={sha256:crypto.createHash('sha256').update(raw).digest('hex').slice(0,16),totale_cent:tot,conti:Object.fromEntries(Object.entries(cl).map(([k,v])=>[k,Math.round(v/100)])),
  persone:ppl.length,livello_medio:+(all.reduce((a,b)=>a+b,0)/all.length).toFixed(2),abilita_migliore_media:+(top.reduce((a,b)=>a+b,0)/top.length).toFixed(2),persone_livello50_per_abilita:by,
  imprese_fase2:Object.keys(w.firms||{}).length,prodotti:Object.keys(w.products||{}).length,artisti:ppl.filter(p=>p.art).length};}
console.log(JSON.stringify(out,null,1));
