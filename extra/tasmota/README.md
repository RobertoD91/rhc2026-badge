# Tasmota sul badge RomHack Camp 2026

⚠️ Alcuni componenti de badge non sono nativamente supportati nelle build di Tasmota. Si consiglia di partire da ESPHome.⚠️

Tutto il necessario per far girare [Tasmota](https://tasmota.github.io/docs/)
sul badge: un template dei GPIO, tre script Berry, il descrittore del display
e un firmware compilato su misura. **Provato sul badge**: funziona tutto quello
che c'e' nella tabella qui sotto.

| Blocco | Stato |
|---|---|
| 22 LED WS2812 | provati |
| Otto tasti sull'expander | provati, come eventi `Badge#Key=<n>` |
| Display ILI9341 | provato: 320x240 in orizzontale, immagine dritta, colori giusti |
| Retroilluminazione | provata: accesa, spenta e regolabile |
| Audio dall'altoparlante | provato: melodie RTTTL e voce sintetica (`I2SSay`) |
| Lettore NFC | rilevato e alimentato (`VersionReg 0x92`); la lettura di un tag sotto Tasmota non e' ancora stata provata |
| microSD | provata, lettura e scrittura, con il rilevamento della scheda |
| Batteria | provata, come stima (ADC non calibrato) |
| Schermata di stato | provata, in testo o in grafica |
| Avvio dopo aver tolto corrente | provato |
| Tasto BOOT come `Button1` | non provato |
| Cuffie | mute con cuffie a microfono: e' un limite del jack, vedi [HARDWARE.md](../HARDWARE.md#le-cuffie) |

Un'avvertenza prima di cominciare. **Tasmota non ha un driver per l'AW9523B**,
l'expander da cui dipendono otto tasti, il reset del display, il rilevamento
della microSD e tutte le alimentazioni. Qui lo sostituisce uno script Berry,
[`aw9523.be`](aw9523.be): funziona, ma e' codice scritto per questo badge, non
un driver mantenuto da altri. Se usi gia' Home Assistant e non ti pesa
ricompilare, [ESPHome](../esphome/) e' la strada piu' semplice.

## I file

| File | Cosa e' |
|---|---|
| [`romhack-badge-template.json`](romhack-badge-template.json) | il template dei GPIO |
| [`aw9523.be`](aw9523.be) | driver Berry dell'expander: alimentazioni, tasti, reset del display, microSD |
| [`es8156.be`](es8156.be) | driver Berry del codec audio, che Tasmota non configura da solo |
| [`autoexec.be`](autoexec.be) | eseguito a ogni avvio: carica gli altri e gestisce l'avvio dopo aver tolto corrente |
| [`display.ini`](display.ini) | il descrittore uDisplay dell'ILI9341 |
| [`grafica.be`](grafica.be) | facoltativo: schermata di stato in grafica, con LVGL |
| [`schermo.be`](schermo.be) | facoltativo: la stessa schermata, solo testo, per la build senza LVGL |
| [`build/`](build/) | la configurazione per compilare il firmware su misura con TasmoCompiler |

## Installazione

### Quale firmware

**Il binario ufficiale di Tasmota non basta**: non ha l'audio I2S
(`USE_I2S_AUDIO`) ne' il lettore NFC (`USE_RC522`), e nessuno script puo'
aggiungerli. Serve un firmware compilato su misura: in [`build/`](build/) ci
sono le configurazioni per TasmoCompiler, in due varianti che differiscono
solo per LVGL. I binari non sono nel repository, si compilano da li'.

| | **Con LVGL (consigliata)** | Base |
|---|---|---|
| Programma | 2334 kB su 2880 | 1665 kB su 2880 |
| Audio, NFC, display, Berry, microSD | si' | si' |
| Grafica LVGL e HASPmota | **si'** | no, solo `DisplayText` |
| Schermata di stato | [`grafica.be`](grafica.be) | [`schermo.be`](schermo.be) |
| RAM interna libera, misurata | ~195 kB | ~238 kB |

Conviene quella con LVGL: fa tutto quello che fa la base e in piu' disegna
interfacce vere, e lo spazio che costa c'e'. La base ha senso se vuoi il
massimo margine, per esempio per aggiungere altri driver. Si passa dall'una
all'altra con un aggiornamento via web, senza perdere impostazioni e file.

Entrambe sono per la variante **`qio_opi`**: flash quad SPI, PSRAM ottale,
come il badge. Il nome di Tasmota e' `<flash>_<psram>`, e l'`opi` si riferisce
alla PSRAM: e' il punto in cui ci si sbaglia. Con `qio_qspi` la PSRAM non
verrebbe vista; con `opi_opi` il badge non avvia.

### I passi

**Prima di tutto, un backup completo della flash**: vedi
[`../README.md`](../README.md#prima-di-flashare-fai-un-backup).

1. **Il firmware.** Compila la variante scelta con TasmoCompiler
   ([`build/README.md`](build/README.md)). Su un badge da zero, installa
   prima il Tasmota ufficiale per ESP32-S3 nella variante `qio_opi` e
   configura il Wi-Fi; poi, su un badge che ha gia' Tasmota, *Firmware
   Upgrade > Upgrade by file upload* con il binario compilato.
2. **Il template.** *Configurazione > Configura template*, incolla
   [`romhack-badge-template.json`](romhack-badge-template.json), salva e
   attiva il modulo (`Module 0`).
3. **I file.** In *Consolle > Gestione file*, su **FlashFS** (non sulla SD),
   carica con questi nomi esatti:
   - `autoexec.be`, `aw9523.be`, `display.ini`, `es8156.be`;
   - per la schermata di stato, `grafica.be` e/o `schermo.be`. Caricarli
     tutti e due non fa danni: `autoexec.be` usa la grafica se il firmware ha
     LVGL, altrimenti il testo.
4. **I comandi da dare una volta sola**, ognuno da solo nella consolle:

   ```
   DisplayModel 17
   I2SConfig {"Tx":{"SlotConfig":2,"Gain":80}}
   Pixels 22
   SetOption146 1
   Restart 1
   ```

   `DisplayModel 17` **riavvia il badge**, anche se il valore e' gia' quello:
   aspetta che torni prima del comando dopo, e non metterlo mai in un
   `Backlog`, perche' tutto quello che lo segue non viene eseguito.
   `I2SConfig` si legge solo all'avvio, da cui il `Restart` finale.
   `SetOption146 1` aggiunge ai sensori la temperatura interna dell'ESP32.
5. **La verifica.** Dopo il riavvio deve comparire la schermata di stato con
   l'IP giusto. Poi dalla consolle:

   ```
   I2CScan
   Backlog Power1 on; Color 0000FF
   I2SRtttl prova:d=8,o=5,b=160:c,e,g,c6
   ```

   Ti aspetti `0x08` e `0x58` sul bus I2C, i 22 LED blu e quattro note
   dall'altoparlante. Avvicinando un tag, il suo UID compare nella schermata
   con un bip. Nel log d'avvio c'e' la riga
   `MFR: RC522 Rfid Reader detected v2.0, VersionReg 0x92`.

## Nell'uso

- **`Power1` sono i LED, `Power2` e' lo schermo.** `DisplayDimmer` regola la
  luce dello schermo, `Dimmer` e `Color` quella dei LED.
- **Dopo aver tolto corrente il badge si riavvia una volta da solo**, una
  trentina di secondi dopo l'accensione. E' voluto, vedi
  [L'avvio a freddo](#lavvio-a-freddo-autoexecbe).
- **I tasti dell'expander sono eventi `Badge#Key=<n>`**, da usare nelle
  regole. `n` e' il pin dell'expander: `0` e' **B** (conferma), `9` e' **A**
  (indietro). Per esempio:

  ```
  Rule1 ON Badge#Key=0 DO Power1 TOGGLE ENDON
  Rule1 1
  ```

  | Tasto | `n` | | Tasto | `n` |
  |---|---|---|---|---|
  | B | 0 | | SINISTRA | 5 |
  | PLAY | 1 | | SU | 6 |
  | DESTRA | 2 | | PREV | 8 |
  | GIU | 3 | | A | 9 |

  NEXT non e' sull'expander: e' GPIO0, lo stesso piedino di BOOT.
- **Dalla consolle Berry** ci sono gli oggetti degli script:

  | | |
  |---|---|
  | `badge.keys()` | maschera a 16 bit dei tasti premuti |
  | `badge.sd_present()` | `true` se la microSD e' inserita |
  | `badge.leds_on()` / `badge.leds_off()` | rail dei LED, con il boost 5V nell'ordine giusto |
  | `badge.amp(true)` | amplificatore audio (accende anche il boost) |
  | `badge.rfid(true)` | alimentazione del lettore NFC |
  | `codec.volume(80)` | volume del codec in percentuale (100 = 0 dB) |
  | `codec.mute(true)` | silenzia il codec |
  | `codec.dump()` | rilegge i registri chiave del codec |
  | `grafica.ferma()`, `grafica.riparti()` | ferma e riprende la schermata grafica (`schermo.` per quella di testo) |

## Come funziona, pezzo per pezzo

### Il template

```json
{"NAME":"RomHack Badge","GPIO":[32,0,6210,1376,8832,8800,4704,8864,0,800,9376,704,736,672,0,768,608,640,0,0,0,992,0,0,0,0,0,0,0,0,0,0,7808,6272,7776,7840,0,0],"FLAG":0,"BASE":1}
```

| GPIO | Slot | Codice | Componente | Funzione sul badge |
|---|---|---|---|---|
| 0 | 0 | 32 | `Button1` | tasto BOOT (e NEXT) |
| 2 | 2 | 6210 | `Option A3` | nessuna: e' il marcatore che accende uDisplay |
| 3 | 3 | 1376 | `WS2812` | 22 LED |
| 4 | 4 | 8832 | `SDIO CLK` | microSD |
| 5 | 5 | 8800 | `SDIO CMD` | microSD |
| 6 | 6 | 4704 | `ADC Input` | batteria |
| 7 | 7 | 8864 | `SDIO D0` | microSD |
| 9 | 9 | 800 | `SPI DC` | display |
| 10 | 10 | 9376 | `I2S MCLK` | audio |
| 11 | 11 | 704 | `SPI MOSI` | SPI2 |
| 12 | 12 | 736 | `SPI CLK` | SPI2 |
| 13 | 13 | 672 | `SPI MISO` | SPI2 |
| 15 | 15 | 768 | `SPI CS` | display |
| 16 | 16 | 608 | `I2C SCL` | expander e codec |
| 17 | 17 | 640 | `I2C SDA` | expander e codec |
| 21 | 21 | 992 | `Backlight` | retroilluminazione, in PWM |
| 43 | 32 | 7808 | `I2S BCLK` | audio |
| 44 | 33 | 6272 | `RC522 CS` | lettore NFC |
| 45 | 34 | 7776 | `I2S DOUT` | audio |
| 46 | 35 | 7840 | `I2S WS` | audio |

Due cose da sapere se lo modifichi:

- **lo slot non e' il numero di GPIO.** Sull'ESP32-S3 l'array ha 38 voci:
  `GPIO0..GPIO21` nei primi 22 slot, poi `GPIO33..GPIO48`. Quindi GPIO44 sta
  nello slot 33 (44 - 11). Sbagliare questo scostamento sposta tutte le
  assegnazioni dal lettore NFC in poi;
- **i codici sono l'indice in `enum UserSelectablePins`**
  (`tasmota/include/tasmota_template.h`) **moltiplicato per 32**. Se li
  ricavi dal sorgente con uno script, attento alle direttive `#ifdef` dentro
  l'enum: un parsing ingenuo perde una voce a ogni direttiva e sbaglia tutti
  gli indici successivi, senza errori. Verifica sempre su valori noti (per
  esempio `I2C SDA` deve seguire `I2C SCL` di uno).

### L'expander: `aw9523.be`

Lo script parla con l'AW9523B via I2C grezzo (`0x58`). All'avvio accende il
boost 5V e poi il rail dei LED, **in quest'ordine**, che e' quello che il
devicetree del badge prescrive: il rail dei LED sta a valle del boost.
Interroga i tasti e li pubblica come eventi.

Le trappole dell'AW9523B sono in [HARDWARE.md](../HARDWARE.md#lexpander-aw9523b):
il registro di configurazione invertito (`1` = ingresso), P0 che esce dal
reset in open-drain, e soprattutto il fatto che **l'expander mantiene i
registri attraverso un riavvio software**. Da qui la sezione dopo.

Una regola che lo script rispetta e che vale per chiunque lo modifichi: **non
deve mai riscrivere a zero il reset del display** (P1.6). Una prima versione
scriveva `OUTPUT_P1 = 0x00` all'avvio e rimetteva in reset il pannello subito
dopo che uDisplay l'aveva inizializzato: log pulito ("ILI9341 initialized"),
comandi di disegno accettati, schermo bianco.

### L'avvio a freddo: `autoexec.be`

I driver di Tasmota (display e NFC) partono **prima** di `autoexec.be`. Ma il
reset del display e l'alimentazione del lettore NFC stanno sull'expander, che
solo lo script sa pilotare:

```
00:00:00.651  DSP: ILI9341 initialized
00:00:00.776  MFR: RC522 Rfid Reader detected ...
00:00:00.826  AW9523: inizializzato              <- aw9523.be
```

Dopo un **riavvio software** va bene, perche' l'expander ha conservato i suoi
registri dal giro prima. **Dopo aver tolto corrente** no: l'expander riparte
da zero, e i driver trovano un pannello in reset e un lettore spento. Ne'
uDisplay ne' il driver RC522 hanno un comando per rifare l'inizializzazione
dall'esterno (`DisplayText [i]` su un TFT non rimanda la sequenza al
controller).

Quindi `autoexec.be`, se il motivo del riavvio e' "Power on", sistema
l'expander e **riavvia una volta**. Al secondo giro i driver trovano tutto
pronto. Dopo un riavvio software non fa niente, quindi non c'e' rischio di
ciclo. Provato: riacceso senza USB dopo ore spento, il badge si riavvia da
solo una volta (circa 30 secondi dopo l'accensione) e poi display e NFC
funzionano.

### Il display: `display.ini`

Il descrittore parte dalla sequenza ILI9341 della documentazione di Tasmota,
con quattro adattamenti al badge, tutti commentati nel file:

- **RESET a `-1`**: il reset del pannello non e' su un GPIO del SoC ma su P1.6
  dell'expander, che uDisplay non sa raggiungere. Lo gestisce `aw9523.be`.
- **40 MHz**: il devicetree chiede 60, che lo SPI dell'ESP32-S3 non sa
  generare (divide 80 per un intero). 40 e' il valore piu' vicino in basso.
- **MADCTL a `E8`**: e' il registro dell'orientamento. Il devicetree chiede
  `swap-xy`, `mirror-x`, `mirror-y` e `bgr-order`, cioe'
  `0x20|0x40|0x80|0x08` = `0xE8`, lo stesso valore di ESPHome. Con il `48`
  della sequenza canonica l'immagine esce ruotata di 90 gradi.
- **320x240, rotazione 0**: il pannello si dichiara gia' in orizzontale.

Tre cose che fanno perdere tempo:

- **i colori di `DisplayText` sono RGB565 in decimale**: rosso `63488`, non
  `16711680`. Con un colore a 24 bit si disegna lo stesso, ma di un altro
  colore. Bianco `65535`, verde `2016`, blu `31`, nero `0`;
- **`DisplayRotate` a caldo non gira il pannello** su questo badge: cambia solo
  le dimensioni logiche di uDisplay, e con la rotazione 3 smette di disegnare.
  L'orientamento si sceglie nel descrittore, con `:r,N`, e vale dal riavvio
  dopo;
- **non giudicare dal comando `DisplayModel`**: con il marcatore `Option A3`
  uDisplay parte anche se `DisplayModel` risponde ancora `0`. La conferma e'
  nel log d'avvio (`DSP: ILI9341 initialized`) e in `Display`, che deve dire
  `"Width":320,"Height":240`.

Senza schermata di stato, il display si prova a mano (con LVGL avviato questi
comandi disegnano sotto la grafica: usali senza `grafica.be`):

```
Backlog Power2 on; DisplayMode 0
DisplayText [x0y0C0R320:240][x0y0C65535R30:30][x290y210C63488R30:30][C65535s3x40y30]Ciao
```

Quadrato bianco in alto a sinistra, rosso in basso a destra, `Ciao` dritto.

### La retroilluminazione

GPIO21 e' `Backlight` nel template: con il display configurato, uDisplay lo
pilota in PWM. `Power2` accende e spegne lo schermo, `DisplayDimmer` ne regola
la luce, e i LED restano su `Power1`.

Senza driver del display, invece, `Backlight` non pilota il pin. Per provare
la luce da sola si puo' dichiarare GPIO21 come `Relay1` (codice `224`): si
accende, ma i LED slittano su `Power2`. Non usare `PWM1`: con un WS2812
presente il sottosistema luci di Tasmota ignora i canali PWM.

### L'audio: `es8156.be` e `I2SConfig`

Servono tre cose.

**1. L'I2S di Tasmota, configurato.** I pin sono gia' nel template (MCLK 10,
BCLK 43, DOUT 45, WS 46). Il driver di Tasmota manda sempre I2S stereo a 16
bit, da master, con MCLK a 256 volte la frequenza di campionamento. Va
cambiato il formato e alzato il guadagno, una volta sola:

```
I2SConfig {"Tx":{"SlotConfig":2,"Gain":80}}
Restart 1
```

`SlotConfig` 2 e' il formato I2S "Philips", quello in cui `es8156.be` mette il
codec; il predefinito 0 e' il "left justified", sfasato di un bit. Il
guadagno parte da 10, quasi muto, e **va salvato dentro `I2SConfig`**:
`I2SGain 80` funziona subito ma al riavvio torna 10.

**2. Il codec configurato.** Tasmota ha un driver ES8156 solo dentro il
supporto per la scheda ESP32-S3-BOX, e non viene mai chiamato. `es8156.be`
manda via I2C la stessa sequenza di registri di ESPHome, ricontrollata contro
il driver di Espressif (`esp_codec_dev`).

**3. L'amplificatore acceso.** L'FM8002A si spegne da P0.7 dell'expander e
vive sul boost 5V. `es8156.be` si registra come driver Berry e riceve
l'evento `audio` che Tasmota manda prima e dopo ogni suono: accende
l'amplificatore solo mentre suona, perche' acceso a vuoto consuma e fischia.

Per sentire qualcosa:

```
I2SRtttl scala:d=8,o=5,b=160:c,d,e,f,g,a,b,c6
I2SSay hello
```

Melodie e voce sono provate. Per i file c'e' `I2SPlay /musica.mp3`, che suona
MP3 dalla radice del filesystem (con la microSD montata e' la scheda), non
ancora provato; il WAV si suona solo da Berry.

L'altoparlante e' mono e prende solo il canale **destro**. Le cuffie, con
cuffie a microfono, restano mute: vedi
[HARDWARE.md](../HARDWARE.md#le-cuffie).

### Il lettore NFC

Serve un firmware con `USE_RC522` (le configurazioni di `build/` ce l'hanno). Il chip
select e' GPIO44 (`RC522 CS` nel template), sullo stesso SPI2 del display;
l'alimentazione, P1.4 dell'expander, la accende `autoexec.be`.

Il driver sonda il lettore **una volta sola** all'avvio: se in quel momento
il lettore non e' alimentato scrive `detected fail, VersionReg 0x00` e
rinuncia fino al riavvio dopo. E' il motivo per cui `autoexec.be` riavvia una
volta dopo aver tolto corrente.

A ogni tag letto il driver pubblica `{"RC522":{"UID":"...", ...}}` fra i
sensori, utilizzabile nelle regole come `RC522#UID`; la schermata di stato lo
usa per mostrare l'ultimo UID con un bip. Sotto Tasmota il lettore e'
rilevato, ma **la lettura di un tag non e' ancora stata provata**: con ESPHome
lo stesso lettore legge l'UID dei tag.

### La schermata di stato

[`grafica.be`](grafica.be) (con LVGL) e [`schermo.be`](schermo.be) (solo
testo) trasformano il display in un pannello: IP e segnale Wi-Fi, tensione
della batteria, temperatura dell'ESP32, memoria libera, uptime, presenza della
microSD, ora, e l'UID dell'ultimo tag NFC. Si aggiornano ogni 5 secondi.

La versione grafica usa riquadri arrotondati, icone colorate secondo lo stato
(Wi-Fi, microSD), una barra per la batteria e i caratteri Montserrat a 10, 14,
20 e 28 pixel, gli unici compilati nel firmware. Quella di testo usa solo
`DisplayText` e ridisegna soltanto le righe che cambiano, cosi' non lampeggia.

### La batteria

`Status 10` riporta la lettura grezza a 12 bit dell'ADC su GPIO6
(`"ANALOG":{"A1":...}`). La tensione della cella e' circa
`A1 / 4095 x 3,3 x 4,252`, dove 4,252 e' il partitore del devicetree. E' una
**stima**: il fondo scala reale dell'ADC dipende dall'attenuazione, che
Tasmota imposta diversamente dal firmware originale. Per una cifra esatta,
misura la cella con un tester una volta e ricava il fattore di questo badge.

### Raggiungere il badge da fuori casa

Dietro un tunnel (ngrok o simili) l'API comandi `/cm?cmnd=...` risponde con un
errore invece del JSON. Non e' il tunnel: e' il **controllo del referer** di
Tasmota (`xdrv_01_9_webserver.ino`), che pretende un `Referer` che cominci
con l'hostname o l'IP **locale** del dispositivo. La soluzione non e'
disattivarlo con `SetOption128 1`, che toglierebbe l'unica difesa contro un
sito qualunque che manda comandi al badge: basta mandare il referer giusto
(l'IP locale si legge con `Status 5`).

```bash
curl --user utente:password \
     -H "Referer: http://192.168.1.50/" \
     "https://<tuo-tunnel>/cm?cmnd=I2CScan"
```

Un tunnel pubblico davanti alla consolle espone un dispositivo da cui si
esegue Berry arbitrario e si riflasha il firmware: mettici almeno una
password e spegnilo quando hai finito.

## Confronto con ESPHome

| | ESPHome | Tasmota |
|---|---|---|
| AW9523B | componente esterno della comunita' | script Berry, qui |
| ILI9341 | `ili9xxx`, nativo | uDisplay con descrittore, qui |
| ES8156 | `audio_dac`, nativo | script Berry, qui |
| Lettore NFC | `rc522_spi`, nativo | `USE_RC522`, nella build su misura |
| microSD | componente esterno | nativa |
| Configurazione | si ricompila a ogni modifica | si cambia a caldo dalla consolle |

Tasmota vince sulla comodita' di non ricompilare; ESPHome sul fatto che quasi
tutto e' nel core, mentre qui buona parte del badge e' pilotata da script
scritti apposta.
