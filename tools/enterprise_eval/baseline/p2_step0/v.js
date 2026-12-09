const fs=require('fs');const dir=process.argv[2];
const med=a=>{if(!a.length)return 0;const b=[...a].sort((x,y)=>x-y);return b[Math.floor(b.length/2)]};
const q=(a,p)=>{const b=[...a].sort((x,y)=>x-y);return b[Math.min(b.length-1,Math.floor(p*b.length))]};
const E=c=>Math.round(c/100);
for(const tag of ['s','f']){console.log('######',tag=='s'?'D-181 (prima)':'D-181a (dopo)');
const agg={};
for(const s of [1,2,3]){const d=JSON.parse(fs.readFileSync(`${dir}/${tag}${s}.json`));
 const end=Math.max(...d.firms.map(f=>f.opened+7*(f.book.weeks||0)));
 for(const kind of ['prod','serv']){const F=d.firms.filter(f=>kind=='prod'?f.prod:!f.prod);
  const R=F.map(f=>{const b=f.book;const cash=b.sales-b.materials-b.tools-b.wages;const econ=cash-Math.round((b.hours||0)*(b.weeks||0)*d.hour*100);
   const cashEnd=f.capital+cash-b.owners;const burn=(b.materials+b.tools)/Math.max(b.weeks,1);
   return {f,cash,econ,rec:cash>=0,cashEnd,burn,life:b.weeks||0}});
  const open=R.filter(r=>r.f.state=='open');
  const alive=y=>F.filter(f=>f.opened<=y*364&&(f.closed<0||f.closed>y*364)).length;
  const started=y=>F.filter(f=>f.opened<=y*364).length;
  console.log(`seme ${s} ${kind=='prod'?'PRODUTTORI':'SERVIZI'} n=${F.length}`);
  console.log(`  utile di cassa mediano ${E(med(R.map(r=>r.cash)))} € (p10 ${E(q(R.map(r=>r.cash),.1))}, p90 ${E(q(R.map(r=>r.cash),.9))}); utile dopo lavoro dei titolari mediano ${E(med(R.map(r=>r.econ)))} €; in utile di cassa ${R.filter(r=>r.cash>0).length}, in pari ${R.filter(r=>r.cash==0).length}, in perdita ${R.filter(r=>r.cash<0).length}; somma ${E(R.reduce((a,r)=>a+r.cash,0))} €`);
  console.log(`  recuperano il capitale ${R.filter(r=>r.rec).length}/${R.length} (${Math.round(100*R.filter(r=>r.rec).length/Math.max(R.length,1))}%)`);
  console.log(`  attive a fine anno 1/3/5: ${alive(1)}/${started(1)}, ${alive(3)}/${started(3)}, ${alive(5)}/${started(5)}; durata mediana ${med(R.map(r=>r.life))} sett`);
  console.log(`  aperte a fine ${open.length}: a rischio (cassa < 4 sett di spese o < 0) ${open.filter(r=>r.cashEnd<4*r.burn||r.cashEnd<0).length}; ${open.map(r=>E(r.cashEnd)+'€/'+r.life+'s/'+E(r.cash)+'€').join(' ')}`);
  if(kind=='prod'){const by={},cat={};let tot=0,n=0;
   for(const p of Object.values(d.products))for(const h of p.history)if(h[1]=='venduto'){const c=p.fn=='replace'?'replace:'+p.kind:p.fn;(cat[c]??={n:0,v:0});cat[c].n++;cat[c].v+=h[2];by[p.firm]=(by[p.firm]||0)+h[2];tot+=h[2];n++;}
   const sh=Object.values(by).map(v=>v/tot).sort((a,b)=>b-a);
   console.log(`  vendite ${n} pz ${E(tot)} €: `+Object.entries(cat).sort((a,b)=>b[1].v-a[1].v).map(([k,v])=>`${k} ${v.n}pz ${E(v.v)}€ ${Math.round(100*v.v/tot)}%`).join('; '));
   console.log(`  concentrazione: venditori ${sh.length}, primo ${Math.round(100*sh[0])}%, primi 3 ${Math.round(100*(sh[0]+(sh[1]||0)+(sh[2]||0)))}%, HHI ${Math.round(10000*sh.reduce((a,x)=>a+x*x,0))}`);}
 }}}
