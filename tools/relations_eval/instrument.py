def r(p,o,n):
    t=open(p,encoding='utf8').read(); assert t.count(o)==1,(p,o,t.count(o)); open(p,'w',encoding='utf8').write(t.replace(o,n))
N='scripts/social/npc_interactions.gd';W='scripts/world/world.gd'
r(N,'	var kind := _pick(a, b, l, people, absi(h), day)\n','''	var kind := _pick(a, b, l, people, absi(h), day)
	var was: Dictionary = l["warmth"].duplicate()
	if int(was[a["id"]]) <= -40:
		print("Z ev ", day, " ", a["id"], " ", b["id"], " ", Feelings.style(a), " ", kind.get("id", "avoid"), " ", was[a["id"]])
''')
r(N,'	var entries: Array = l["log"]\n','''	for z: String in was:
		if int(was[z]) > -40 and int(l["warmth"][z]) <= -40:
			print("Z in ", day, " ", z, " ", b["id"] if z == a["id"] else a["id"], " ", kind["id"], " ", was[z])
	var entries: Array = l["log"]
''')
t=open(W,encoding='utf8').read(); i=t.index('func _brawl(who'); line=t[i:t.index('\n',i)]
r(W,line+'\n',line+'\n	print("Z rissa ", clock.day(), " ", who[0], " ", who[1], " ", links.get(NpcInteractions.key(who[0], who[1]), {}).get("warmth", {}))\n')
r(W,'	l["warmth"][viewer] = clampi(int(l["warmth"][viewer]) - Feelings.blame(l, viewer, kind, sid, _gossip.drop(seen)), -100, 100)\n','''	var z := Feelings.blame(l, viewer, kind, sid, _gossip.drop(seen))
	print("Z giu ", clock.day(), " ", viewer, " ", culprit, " ", z, " ", kind)
	l["warmth"][viewer] = clampi(int(l["warmth"][viewer]) - z, -100, 100)
''')
open(W,'a',encoding='utf8').write('\n\nfunc is_alive_z(id: String) -> bool:\n\treturn people_by_id.has(id) and Lifecycle.is_alive(people_by_id[id])\n')
