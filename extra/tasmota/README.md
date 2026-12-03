# Tasmota sul badge

⚠️ Alcuni componenti del badge non sono supportati nativamente da Tasmota:
servono una build su misura e qualche script Berry. Se non hai motivi per
preferire Tasmota, parti da [ESPHome](../esphome/). ⚠️

Detto questo, funziona: LED, tasti, display (anche in grafica), audio
dall'altoparlante, microSD e batteria. Il lettore NFC viene rilevato, ma la
lettura dei tag non è ancora stata provata. Il tasto BOOT non è stato provato.

## Cosa c'è

- [`romhack-badge-template.json`](romhack-badge-template.json): il template dei GPIO;
- [`aw9523.be`](aw9523.be): driver per l'expander (tasti, alimentazioni, reset del display, microSD);
- [`es8156.be`](es8156.be): configura il DAC audio, che Tasmota da solo non sa gestire;
- [`autoexec.be`](autoexec.be): parte all'avvio e carica tutto il resto;
- [`display.ini`](display.ini): il descrittore del display;
- [`grafica.be`](grafica.be) e [`schermo.be`](schermo.be): una schermata di stato, in grafica o solo testo (facoltative);
- [`build/`](build/): la configurazione per compilare il firmware.

## Installazione

Prima di tutto, **fai un backup** della flash: vedi [`../README.md`](../README.md).

1. **Il firmware.** Quello ufficiale non ha né l'audio né il lettore NFC: va
   compilato con TasmoCompiler, come spiegato in [`build/`](build/). Su un
   badge da zero, installa prima il Tasmota ufficiale per ESP32-S3 nella
   variante `qio_opi` e poi aggiornalo con il binario compilato
   (*Firmware Upgrade*).
2. **Il template.** In *Configurazione > Configura template* incolla il
   contenuto di `romhack-badge-template.json`, salva e attiva il modulo.
3. **I file.** Da *Console > Gestione file*, sulla FlashFS, carica
   `autoexec.be`, `aw9523.be`, `display.ini`, `es8156.be` e, se vuoi la
   schermata di stato, `grafica.be` e `schermo.be`. `autoexec.be` usa la
   grafica se il firmware ha LVGL, altrimenti il testo.
4. **Una volta sola**, nella console, un comando alla volta:

   ```
   DisplayModel 17
   I2SConfig {"Tx":{"SlotConfig":2,"Gain":80}}
   Pixels 22
   SetOption146 1
   Restart 1
   ```

   `DisplayModel 17` riavvia il badge: aspetta che torni prima di dare il
   comando successivo, e non metterlo in un `Backlog`.

Dopo il riavvio dovresti vedere la schermata di stato con l'IP del badge. Per
una prova veloce:

```
Backlog Power1 on; Color 0000FF
I2SRtttl prova:d=8,o=5,b=160:c,e,g,c6
```

LED blu e quattro note dall'altoparlante.

## Nell'uso

- `Power1` sono i LED, `Power2` lo schermo; `DisplayDimmer` regola la luce
  dello schermo.
- I tasti arrivano come eventi `Badge#Key=<n>`, da usare nelle regole. `n` è il
  pin dell'expander: 0 = B, 1 = PLAY, 2 = DESTRA, 3 = GIÙ, 5 = SINISTRA,
  6 = SU, 8 = PREV, 9 = A. Ad esempio:

  ```
  Rule1 ON Badge#Key=0 DO Power1 TOGGLE ENDON
  Rule1 1
  ```

- Dalla console Berry: `badge.keys()`, `badge.sd_present()`, `badge.amp(true)`,
  `codec.volume(80)`, `codec.mute(true)`.
- Dopo aver tolto corrente, il badge **si riavvia una volta da solo** dopo una
  trentina di secondi. È voluto: vedi sotto.

## Note

**Il riavvio all'accensione.** Display e lettore NFC dipendono dall'expander,
ma i loro driver partono prima degli script. Dopo un riavvio normale non è un
problema, perché l'expander ricorda lo stato; dopo aver tolto corrente invece
riparte da zero. Per questo `autoexec.be`, quando il badge si accende da
spento, sistema l'expander e riavvia una volta.

**Il display.** `display.ini` parte dal descrittore ILI9341 di Tasmota, con il
reset disattivato (lo gestisce `aw9523.be`), il clock a 40 MHz e
l'orientamento giusto per il badge (MADCTL `0xE8`). Due cose da sapere:
`DisplayRotate` non funziona, perché l'orientamento si sceglie solo nel
descrittore; e i colori di `DisplayText` vanno in RGB565 decimale (rosso
`63488`, bianco `65535`).

**L'audio.** Il guadagno va salvato con `I2SConfig`: con `I2SGain` torna a 10
(quasi muto) al riavvio. L'amplificatore si accende da solo quando suona
qualcosa. Per le cuffie vedi [HARDWARE.md](../HARDWARE.md#cuffie).

**Il lettore NFC.** Tasmota lo cerca una volta sola all'avvio: se in quel
momento non è alimentato, rinuncia fino al riavvio successivo. È l'altro
motivo del riavvio all'accensione.

**La batteria.** La tensione mostrata è una stima (lettura dell'ADC x 3,3 /
4095 x 4,252): per un valore preciso va calibrata con un tester.

**Usare il badge da remoto.** Dietro un tunnel (ngrok e simili) i comandi
`/cm?cmnd=...` vengono rifiutati per il controllo del referer di Tasmota. Non
serve disattivarlo: basta mandare come `Referer` l'indirizzo locale del
badge.

```bash
curl --user utente:password -H "Referer: http://192.168.1.50/" \
     "https://<tuo-tunnel>/cm?cmnd=I2CScan"
```
