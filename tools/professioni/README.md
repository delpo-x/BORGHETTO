# Archivio delle professioni

Base di conoscenza per le imprese libere (`docs/IMPRESE_LIBERE.md`). **Non è collegato al gioco** e non limita ciò che il motore può generare.

- `fonti/istat_cp2021.json`: classificazione ufficiale, 813 unità con descrizione. Fonte: ISTAT, <https://www.istat.it/wp-content/uploads/2011/03/CP2021.xlsx>, licenza Creative Commons Attribuzione secondo le note legali del sito. Modifiche: formato e caratteri accentati.
- `fonti/committente_*.csv`: i due file forniti dal committente, invariati.
- `professioni.json`: archivio unico, creato da `build.py`. Non modificarlo a mano.

I codici di `committente_contemporanee.csv` spesso non corrispondono a quelli ufficiali: le sue voci sono collegate per significato e il codice originale resta solo come riferimento. 76 collegamenti sono automatici per nome, 123 scelti leggendo le voci (`collegamenti.py`): molte riuniscono più professioni ufficiali. Nessuna voce è stata scartata.

I mestieri storici restano voci separate; `affini_oggi` indica le professioni attuali che fanno un lavoro simile.

`contesto_oggi` dei mestieri storici è una valutazione, non un dato della fonte. `non_praticabile` significa: non nella forma originale, perché illecito, pericoloso, basato sul lavoro minorile o su risorse scomparse.

Mancano ancora mansioni eseguibili, competenze, strumenti, formazione e titoli: si aggiungono dopo la fase 2, quando esistono le capacità del motore.
