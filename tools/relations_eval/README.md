# Antipatie: dati di confronto

Otto paesi (semi da 21 a 28), 52 giornate da una settimana, giocatore casuale senza attacchi (`PEACE=1`).

- `prima-*.log.gz`: D-172. `dopo-*.log.gz`: D-174. `risse-*.log.gz`: D-177. Solo le righe di misura.
- `results.txt`: riassunto. Si rifà con `python compare.py . prima dopo risse`.
- `fuzz.gd.txt`: il giocatore casuale. `instrument.py`: aggiunge le righe di misura a una **copia** del progetto; non va usato sul progetto vero. La partita di prova scrive il salvataggio: serve sempre un `APPDATA` finto con «fakeapp» nel nome.

Cambiato un incontro, un paese prende un'altra strada: il confronto vale sull'insieme, non persona per persona.
