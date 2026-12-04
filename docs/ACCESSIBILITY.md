# Accessibilità — Borghetto

Obiettivo: l'interfaccia del gioco rispetta le WCAG 2.2 al livello AA, per quanto i criteri si applicano a un gioco 2D (richiesta del committente del 2026-12-02).

I colori dell'interfaccia stanno tutti in `scripts/ui/a11y.gd`. Il test `tests/unit/test_accessibility.gd` li confronta con ogni tile della mappa, più il bianco e il nero puri. Se un colore nuovo scende sotto la soglia, il test fallisce.

## Criteri e come li rispettiamo

| Criterio | Cosa chiede | Nel gioco |
|---|---|---|
| 1.4.3 Contrasto (minimo) | Testo almeno 4,5:1 | Pannelli quasi opachi (92%); testo bianco, titoli giallo chiaro, errori rosa chiaro, tutti sopra 4,5:1 su qualunque terreno. Gli errori ora hanno un loro pannello. |
| 1.4.11 Contrasto non testuale | Controlli e segnali almeno 3:1 | Pulsanti con fondo scuro opaco e bordo giallo; joystick con anello chiaro e bordo scuro; segnali della mappa con contorno nero. |
| 1.4.4 Ridimensionamento del testo | Testo ingrandibile fino al 200% | Impostazione `ui.text_scale` da 1.0 a 2.0. Nessun testo sotto i 14 px. |
| 1.4.10 Ridisposizione | Niente contenuto perso su schermi piccoli | Le etichette della mappa non escono dallo schermo e non si sovrappongono; se non c'è posto resta il punto sul luogo, e un'etichetta spostata lontano è collegata al suo punto da una linea. Provato su schermi da telefono. |
| 2.1.1 Tastiera | Tutto usabile da tastiera | Movimento (WASD, frecce), interazione (E, spazio, Invio), mappa (M), chiusura della mappa (M o Esc). Nelle impostazioni ci si sposta con Tab e frecce, si conferma con Invio e si esce con Esc. |
| 2.4.7 Focus visibile | Si vede quale controllo ha il focus | Il pulsante con il focus ha un anello bianco esterno, ben distinto dal bordo giallo. |
| 2.2.1 Tempo regolabile | Nessun limite di tempo imposto | I messaggi non spariscono più dopo 6 secondi: restano finché il giocatore li tocca, interagisce di nuovo o si allontana di 3 caselle. |
| 2.3.1 Lampeggiamenti | Niente sopra i 3 lampi al secondo | L'unico elemento animato in continuo è l'alone del giocatore sulla mappa: un ciclo ogni 1,4 secondi. |
| 2.5.8 Dimensione dei bersagli | Almeno 24 × 24 px | Pulsanti da 156 × 60 px, pulsante d'azione da 260 × 100 px, joystick da 220 px. |
| 1.4.1 Uso del colore | Il colore non è l'unico segnale | Sulla mappa ogni luogo con nome ha un'etichetta scritta; i lotti si riconoscono dal testo, non solo dal colore. |

Oltre l'AA, perché costa poco: l'impostazione `ui.reduce_motion` toglie dissolvenze, ingrandimenti e pulsazioni (la posizione del giocatore resta segnata da un anello fisso).

## Impostazioni

Dal gioco: pulsante **Impostazioni** in alto a destra. Si sceglie la dimensione del testo (da 100% a 200%, a passi del 25%) e si attivano le animazioni ridotte. Le modifiche valgono subito e restano salvate in `user://config.json`.

Si possono anche impostare in `data/defaults/config.json`, sezione `ui`, oppure da riga di comando:

```powershell
godot --path . -- --set=ui.text_scale=1.5 --set=ui.reduce_motion=true
```

Un valore dato da riga di comando vale solo per quella sessione e prevale su quello salvato.

## Cosa non è coperto

- Lettori di schermo: non è verificato se e come Godot 4.7 esponga l'interfaccia agli strumenti di accessibilità del sistema operativo. Da controllare.
- Sottotitoli e audio: il gioco oggi non ha suoni.
- La grafica del mondo (tile, personaggi) non è testo e resta fuori dal criterio 1.4.3; i colori dei tile servono come sfondo peggiore nei test.
- Verifica con persone: le regole sono controllate da test automatici, non ancora da giocatori con disabilità.
