import gzip,json,sys,re
from collections import Counter as C
for name,d in((x.upper(),x) for x in sys.argv[2:]):
    T=C();hs=[];why=C();fin=[];mx=[];pairs=[];bad=0;tr=C()
    for s in range(21,29):
        W={};E=[];prev='';L=[l for l in gzip.open(f'{sys.argv[1]}/{d}-{s}.log.gz','rt',encoding='utf8')]
        for n,l in enumerate(L):
            p=l.split(' ',3)
            if l.startswith('Z sett'):W[int(p[2])]=json.loads(p[3])
            if l.startswith('Z ev'):E.append(l.split())
            if l.startswith('Z rissa'):
                T['risse']+=1;a,b=l.split()[3:5]
                v=list(map(int,re.findall(r': (-?\d+)',l)));why['una parte <=-40' if v and min(v)<=-40 else '-39..-20' if v and min(v)<=-20 else '>-20']+=1
        a={x:{k for k,(w,al) in W[x].items() if w<=-40 and al} for x in W}
        fin.append([len(a[x]) for x in(13,26,39,52)])
        mx.append(max(max(C(k.split('>')[1] for k in a[x]).values(),default=0) for x in W))
        H=('snub','spite','provoke','argue','feud');h=C('|'.join(sorted(e[3:5])) for e in E if e[6] in H);pairs+=h.values()
        for k,(w,al) in W[52].items():T['tot']+=1;T['finite' if not al else 'attive' if w<=-40 else 'attenuate' if w<0 else 'pace']+=1
        for e in E:T['ostili' if e[6] in H[:3] else 'evita' if e[6]=='avoid' else 'litigi' if e[6] in H else 'civili']+=1
    pairs.sort(reverse=True)
    print(name,dict(T),'\n attive 3/6/9/12 mesi',fin,'\n massimo nemici insieme',mx,'\n episodi coppie',pairs[:10],'coppie',len(pairs),'totale',sum(pairs),'oltre 12:',sum(x>12 for x in pairs),'\n risse',dict(why))
