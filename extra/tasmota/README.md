# Tasmota sul badge RomHack Camp 2026

Template e driver Berry per far girare [Tasmota](https://tasmota.github.io/docs/)
sul badge.

| File | Contenuto |
|---|---|
| [`romhack-badge-template.json`](romhack-badge-template.json) | il template dei GPIO, da incollare in *Configurazione > Configura template* |
| [`aw9523.be`](aw9523.be) | driver Berry per l'expander AW9523B, **senza il quale il template da solo non basta** |
| [`autoexec.be`](autoexec.be) | caricato da Tasmota a ogni avvio: tira su gli altri. **Non e' una comodita'**: senza, il display smette di funzionare al primo distacco dell'alimentazione |
| [`display.ini`](display.ini) | descrittore uDisplay per l'ILI9341, da caricare nel filesystem |
| [`es8156.be`](es8156.be) | driver Berry per il codec audio, che Tasmota non ha |
| [`schermo.be`](schermo.be) | facoltativo: schermata di stato sul display (IP, Wi-Fi, batteria, temperatura, memoria, ultimo tag NFC), solo testo |
| [`grafica.be`](grafica.be) | facoltativo: la stessa schermata in grafica, con LVGL; serve la build `badge-lvgl-ota.bin` |
| [`build/`](build/) | **firmware compilato su misura**, con audio I2S e lettore NFC che i binari ufficiali non hanno. Due varianti: con la grafica LVGL (consigliata) e base |
| [`PROVA-DISPLAY.md`](PROVA-DISPLAY.md) | procedura a mano per il display, **e l'avvertenza che `DisplayModel` riavvia il badge** |
| [`prova-varianti.be`](prova-varianti.be), [`varianti-display/`](varianti-display/) | **solo diagnosi**: prova da sola piu' descrittori del display, uno per riavvio. E' cosi' che si e' trovato l'orientamento giusto, vedi `PROVA-DISPLAY.md` |

I quattro file di uso normale (template a parte, che si incolla) vanno nel
**FlashFS** del badge (*Consolle > Gestione file*,
scegliendo `FlashFS` e non `SDCard`), con questi nomi esatti.

## Stato: provato sul badge

**Tasmota avvia e i LED si accendono.** Verificato sull'hardware con la
variante `qio_opi`, questo template e `aw9523.be` caricato.

E' una conferma che ne contiene parecchie, perche' per arrivare ai LED accesi
deve essere andato bene tutto quanto segue:

- la **variante del binario** e' quella giusta: `qio_opi` avvia, quindi la
  flash non e' ottale e la PSRAM lo e', come dicevano l'header del dump e
  `device.properties`;
- il **template** assegna correttamente almeno I2C (GPIO16/17) e il dato dei
  WS2812 (GPIO3), quindi anche lo scostamento degli slot regge;
- l'**AW9523B risponde a 0x58** e `tasmota.wire_scan` lo trova;
- la **mappa dei registri** presa dal driver originale del badge e' giusta,
  compreso il passaggio di P0 a push-pull;
- la **convenzione invertita** del registro di configurazione (`1` = ingresso)
  e' stata interpretata nel verso giusto, altrimenti i pin sarebbero usciti
  tutti al contrario;
- l'**ordine delle alimentazioni** funziona: boost 5V su `P1.2` prima, rail
  LED su `P1.7` dopo. Era la parte che dicevo non facoltativa, e infatti.

Il Berry era stato scritto **senza poterlo provare**, quindi questa e' la
conferma che mancava. Quello che resta non verificato e' elencato in
[Prove successive](#prove-successive).

## Leggi questo prima di cominciare

**Su questa board, Tasmota e' una scelta peggiore di ESPHome, e non di poco.**
Vale la pena dirlo prima che tu ci perda una serata.

Il motivo e' uno solo: **Tasmota non ha un driver per l'AW9523B**. Ha driver
per PCF8574, MCP23xxx, PCA9557 e altri expander, ma non per questo. E
sull'AW9523B del badge stanno:

- **otto tasti su undici** (tutti tranne BOOT, che e' un GPIO diretto);
- il **reset del display**;
- il **rilevamento della microSD**;
- **tutte e quattro le alimentazioni commutate**.

L'ultima e' quella che fa male. Il boost 5V (`P1.2`) alimenta i LED e
l'amplificatore audio, e il rail dei LED (`P1.7`) e' un MOSFET a valle del
boost. Quindi **senza l'expander i 22 LED non si accendono**, per quanto il
template dichiari correttamente il WS2812 su GPIO3: il filo dati e' giusto, ma
la striscia non ha corrente. Stessa storia per il display, che senza il
rilascio del reset su `P1.6` resta fermo, e per il lettore NFC, che senza
`P1.4` non e' alimentato.

Il file `aw9523.be` risolve questo, usando Berry — l'interprete integrato in
Tasmota, che parla I2C grezzo e non richiede di ricompilare il firmware.
E' stato scritto senza poterlo provare e poi confermato sul badge, ma resta
**codice nostro**, mentre la configurazione ESPHome in
[`../esphome/`](../esphome/) usa componenti mantenuti da altri.

Quindi: se vuoi che il badge funzioni, usa ESPHome. Se vuoi Tasmota perche' il
resto della tua casa e' su Tasmota, o perche' ti serve per un confronto
didattico, questa cartella e' il punto di partenza piu' avanzato che si possa
dare senza scrivere un driver C++.

## Quale binario: `qio_opi`

Domanda che viene subito, con una risposta che il nome rende confusa.

**Scarica la variante `tasmota32s3-qio_opi`.** Nel nome di Tasmota i due pezzi
sono `<flash>_<psram>`, in quest'ordine — quindi `qio_opi` significa *flash
QIO, PSRAM OPI*. Il badge ha esattamente questa combinazione: flash quad SPI
e PSRAM **ottale**. L'`opi` del nome si riferisce alla PSRAM, non alla flash,
ed e' il punto in cui si sbaglia.

Le tre varianti ESP32-S3 che Tasmota pubblica, dai suoi file in `boards/`:

| Variante | `memory_type` | Flash | PSRAM | Va sul badge? |
|---|---|---|---|---|
| `esp32s3-qio_qspi` | `qio_qspi` | quad | quad | no: la PSRAM non verrebbe vista |
| **`esp32s3-qio_opi`** | `qio_opi` | **quad** | **ottale** | **si'** |
| `esp32s3-opi_opi` | `opi_opi` | ottale | ottale | no: non avvia |

### Come si sa, senza fidarsi di nessuno

La PSRAM e' dichiarata dal firmware originale, in `device.properties`:

```properties
hardware.spiRam=true
hardware.spiRamMode=OCT          # ottale
hardware.spiRamSpeed=80M
hardware.flashSize=16MB
```

La flash invece si **misura**, perche' il modo sta nei primi quattro byte di
qualunque dump — e' l'header dell'immagine ESP, che la ROM legge all'avvio:

```
$ head -c4 dump1.bin | od -An -t x1
 e9 03 02 4f

  e9    magic dell'immagine ESP
  03    numero di segmenti
  02    modo flash: DIO
  4f    4 = 16MB, f = 80MHz
```

(`od` invece di `xxd` perche' c'e' ovunque, anche nei container minimi.)

Quindi: **16 MB a 80 MHz, in modo DIO**, e soprattutto **non OPI**. Una flash
ottale avrebbe un valore diverso, e `opi_opi` su questo badge non avvierebbe
proprio.

Che il firmware originale sia costruito DIO e non QIO non e' un problema: DIO
e QIO sono due modi dello *stesso* chip quad SPI — due linee dati contro
quattro — e DIO e' semplicemente il default di ESP-IDF, non una scelta del
badge (`device.properties` fissa la frequenza, `esptoolFlashFreq=80M`, ma non
il modo). Tasmota con `qio_opi` ne usera' quattro ed e' piu' veloce.

**Se per qualche motivo non avviasse**, non serve un altro binario: il byte del
modo si sovrascrive in fase di scrittura, `esptool write-flash --flash-mode dio
...`, e si torna al comportamento del firmware originale.

### I 16 MB sono usati quasi tutti, ma quasi niente e' per il codice

Qui avevo scritto una cosa sbagliata e la correggo. Dalla board generica di
Tasmota ("≥ 4M Flash, 2880k Code/OTA, 320k FS") avevo dedotto che ~9,5 MB
restassero inutilizzati. **Non e' cosi'** su questa build: misurato sul badge,

```
partizione applicativa   2879 kB   (2846 occupati, 33 liberi)
FlashFS                 12608 kB
                        -------
                        15487 kB  su 16384
```

cioe' la flash e' usata quasi per intero — ma **il filesystem si prende l'80%
dello spazio**, e per il codice restano comunque solo 2880 kB, di cui 33
liberi. Che e' il numero che conta quando si vuole aggiungere `USE_RC522` o
`USE_I2S_AUDIO`: lo spazio totale e' abbondante, quello della partizione
applicativa no.

## Cosa funziona, cosa no

| Blocco | Con il solo template | Con `aw9523.be` | Provato |
|---|---|---|---|
| Avvio di Tasmota | si' | si' | **si'** |
| 22 LED WS2812 | **no**, rail spento | si' | **si'** |
| I2C, scansione del bus | si' | si' | **si'**: `0x08` e `0x58` |
| Otto tasti sull'expander | **no** | si', come eventi `Badge#Key=<n>` | **si', tutti e otto** |
| Card detect della microSD | **no** | si' | **si'** |
| Batteria (ADC su GPIO6) | si', da calibrare | si' | **si'**, valore plausibile |
| Tasto BOOT (GPIO0) | si', come `Button1` | si' | no |
| microSD, lettura/scrittura | si' | si' | **si'**, letta e scritta |
| Retroilluminazione | solo come `Relay1` | `Backlight` con il display attivo: `Power2`, `DisplayDimmer` | **si'**: accesa, spenta, regolata |
| Display ILI9341 | **no**, resta in reset | `display.ini` + `Option A3` | **si'**: orizzontale 320x240, immagine dritta, colori giusti. [`PROVA-DISPLAY.md`](PROVA-DISPLAY.md) |
| Lettore NFC | **no**, non alimentato | con la build di [`build/`](build/) | **si'**: `detected v2.0, VersionReg 0x92` |
| Audio (altoparlante) | **no** | build di [`build/`](build/) + `es8156.be` + `I2SConfig` | **si'**: melodia RTTTL e voce di `I2SSay` |

Due voci meritano una nota.

**L'audio vuole il codec configurato da Berry.** Tasmota sa parlare I2S, ma
il codec **ES8156 va configurato via I2C** prima di emettere un suono, e
Tasmota non lo fa. Lo fa [`es8156.be`](es8156.be), come `aw9523.be` per
l'expander: vedi [L'audio](#laudio-funziona).

**Il display ha bisogno di un descrittore.** Tasmota pilota l'ILI9341 tramite
il driver universale UDisplay, che vuole un file `.ini` con la sequenza di
inizializzazione del pannello. Quello per il badge e'
[`display.ini`](display.ini), provato: vedi
[Il display](#il-display-funziona-in-orizzontale-e-dritto) piu' sotto.

## Installazione da zero, in breve

La sequenza completa che porta a un badge con display, LED, tasti, NFC e
audio. Ogni passo rimanda alla sezione che lo spiega.

### Quale firmware: con LVGL o senza

Ci sono due build, compilate dallo stesso sorgente con la stessa
configurazione; l'unica differenza e' la libreria grafica LVGL. Sono in
[`build/`](build/):

| | **Con LVGL (consigliata)** | Base |
|---|---|---|
| Aggiornamento via web | `badge-lvgl-ota.bin` | `badge-ota.bin` |
| Scrittura via cavo, da zero | `badge-lvgl-factory.bin` | `badge-factory.bin` |
| Programma | 2334 kB su 2880 | 1665 kB su 2880 |
| Audio, NFC, display, Berry, microSD | si' | si' |
| Grafica LVGL e HASPmota | **si'** | no, solo `DisplayText` |
| Schermata di stato | [`grafica.be`](grafica.be) | [`schermo.be`](schermo.be) |
| RAM interna libera, misurata | ~195 kB | ~238 kB |
| Stato | **in uso sul badge**, tutto provato | provata, poi sostituita |

**Oggi conviene quella con LVGL**: fa tutto quello che fa la base, in piu'
disegna interfacce vere, e lo spazio che costa c'e' (restano ~545 kB di
programma e quasi 6 MB di PSRAM). La base ha senso se la grafica non ti
serve e vuoi il massimo margine, per esempio per aggiungere altri driver
alla build.

Si puo' passare dall'una all'altra in qualsiasi momento con un
aggiornamento via web: impostazioni, template e file restano. Non serve
toccare altro, perche' `autoexec.be` sceglie da solo la schermata giusta.

### I passi

1. **Il firmware.**
   - Badge con Tasmota gia' sopra: *Firmware Upgrade > Upgrade by file
     upload*, con il file `-ota` della variante scelta.
   - Badge da zero, via cavo:
     `esptool --chip esp32s3 write-flash 0x0 badge-lvgl-factory.bin` (o
     `badge-factory.bin`). Attenzione: cancella tutto, e il filesystem
     torna da 320 kB; vedi [`build/README.md`](build/README.md#installarlo).

   Poi la solita configurazione del Wi-Fi di Tasmota. Il binario ufficiale
   non va bene: non ha l'audio I2S ne' il lettore NFC.
2. **Il template.** *Configurazione > Configura template*, incolla
   [`romhack-badge-template.json`](romhack-badge-template.json), salva e
   attiva il modulo (`Module 0`). Vedi [Il template](#il-template).
3. **I file.** In *Consolle > Gestione file*, su **FlashFS**, carica con
   questi nomi esatti:
   - sempre: [`autoexec.be`](autoexec.be), [`aw9523.be`](aw9523.be),
     [`display.ini`](display.ini), [`es8156.be`](es8156.be);
   - per la schermata di stato: [`grafica.be`](grafica.be) con LVGL,
     [`schermo.be`](schermo.be) con la base. Caricarli tutti e due non fa
     danni: `autoexec.be` usa la grafica se il firmware ha LVGL, altrimenti
     il testo.
4. **I comandi da dare una volta sola**, ognuno da solo nella consolle:

   ```
   DisplayModel 17
   I2SConfig {"Tx":{"SlotConfig":2,"Gain":80}}
   Pixels 22
   SetOption146 1
   Restart 1
   ```

   `DisplayModel 17` riavvia il badge da solo: aspetta che torni prima del
   comando dopo ([perche'](PROVA-DISPLAY.md)). `I2SConfig` si legge solo
   all'avvio, da cui il `Restart` finale ([perche'](#laudio-funziona)).
   `SetOption146 1` aggiunge ai sensori la temperatura interna dell'ESP32,
   che la schermata di stato mostra.
5. **La verifica.** Dopo il riavvio deve comparire la schermata di stato,
   con l'IP giusto. Poi dalla consolle:

   ```
   I2CScan
   Backlog Power1 on; Color 0000FF
   I2SRtttl prova:d=8,o=5,b=160:c,e,g,c6
   ```

   Ti aspetti: `0x08` e `0x58` sul bus I2C; i 22 LED blu; quattro note
   dall'altoparlante. Avvicinando un tag, il suo UID compare nella
   schermata con un bip. Nel log d'avvio, la riga
   `MFR: RC522 Rfid Reader detected v2.0`.

   Senza schermata di stato (nessuno dei due file caricato), il display si
   prova a mano:

   ```
   Backlog Power2 on; DisplayMode 0
   DisplayText [x0y0C0R320:240][x0y0C65535R30:30][x290y210C63488R30:30][C65535s3x40y30]Ciao
   ```

   Quadrato bianco in alto a sinistra, rosso in basso a destra, `Ciao`
   dritto. Con LVGL avviato questi comandi disegnano sotto la grafica:
   vanno usati senza `grafica.be`.

Da sapere nell'uso:

- **`Power1` sono i LED, `Power2` e' lo schermo**; `DisplayDimmer` ne regola
  la luce.
- **Dopo aver tolto corrente il badge si riavvia una volta da solo**, circa
  mezzo minuto dopo l'accensione. E' voluto: lo fa `autoexec.be`, perche'
  display e NFC ritrovino l'expander pronto.
- I tasti dell'expander arrivano come eventi `Badge#Key=<n>`, da usare nelle
  regole: vedi [Il driver Berry](#il-driver-berry).
- Per raggiungere il badge da fuori casa c'e' un controllo da conoscere:
  vedi [il controllo del referer](#raggiungere-il-badge-dallesterno-il-controllo-del-referer).

Non provato sotto Tasmota: il tasto BOOT come `Button1`. Le cuffie non suonano, ma non per colpa del firmware:
vedi [`../esphome/README.md`](../esphome/README.md#seconda-misura-con-le-cuffie-inserite-3-dicembre).

## Il template

```json
{"NAME":"RomHack Badge","GPIO":[32,0,6210,1376,8832,8800,4704,8864,0,800,9376,704,736,672,0,768,608,640,0,0,0,992,0,0,0,0,0,0,0,0,0,0,7808,6272,7776,7840,0,0],"FLAG":0,"BASE":1}
```

Si incolla in *Configurazione > Configura template*, si salva, si attiva il
modulo. E' il template **con cui tutto e' stato provato**: LED, tasti,
display, retroilluminazione, NFC e audio.

Con questo template **`Power1` sono i LED e `Power2` e' il display**, cioe'
la sua retroilluminazione. Verificato: con `Power1 off` la luce dei LED risulta
spenta, con `Power2 off` no.

### Da dove vengono questi numeri

Non sono stati copiati da un altro template ne' scritti a memoria: sono
**ricavati dal sorgente di Tasmota**. Un codice di template e' l'indice della
voce nell'`enum UserSelectablePins` di `tasmota/include/tasmota_template.h`
moltiplicato per 32 (la macro `AGPIO`, che lascia i cinque bit bassi per
l'indice di istanza — `Button1` e `Button2` differiscono solo in quelli).

Vale raccontare come e' andata, perche' e' lo stesso errore che si fa leggendo
qualunque enum C a occhio. Il primo tentativo di estrazione separava i nomi
sulle virgole e **perdeva una voce a ogni `#ifdef ESP32`**, perche' il token
fra due virgole diventava `\n#endif\n GPIO_I2S_DOUT` e non passava la
validazione. Risultato: tutti gli indici dopo la prima direttiva erano
sbagliati di uno o piu', e `GPIO_RC522_CS` risultava 192 invece di 196. Numeri
plausibili, nessun errore visibile, template che configura i pin sbagliati.

La correzione e' stata togliere le direttive del preprocessore **prima** di
dividere, delimitare l'enum fra la sua apertura e `GPIO_SENSOR_END` invece che
al primo `};` (che appartiene a un'altra struttura piu' in basso), e soprattutto
**verificare il risultato contro ancoraggi noti**: `GPIO_NONE` deve valere 0,
`GPIO_I2S_BCLK` deve seguire `GPIO_I2S_DOUT` di uno, `GPIO_I2C_SDA` deve seguire
`GPIO_I2C_SCL`. Sono relazioni che si leggono nel sorgente e che un parsing
sbagliato rompe. E' la stessa idea del plaintext noto in
[`../docs/03`](../docs/03-nvs-crypto-wifi.md): non fidarsi del proprio
strumento finche' non riproduce qualcosa che gia' si sa.

### La mappa

| GPIO | Slot | Codice | Componente | Funzione sul badge |
|---|---|---|---|---|
| 0 | 0 | 32 | `Button1` | tasto BOOT (e NEXT) |
| 2 | 2 | 6210 | `Option A3` | nessuna: e' il marcatore che accende uDisplay, il pin non va da nessuna parte |
| 3 | 3 | 1376 | `WS2812` | 22 LED indirizzabili |
| 4 | 4 | 8832 | `SDIO CLK` | microSD |
| 5 | 5 | 8800 | `SDIO CMD` | microSD |
| 6 | 6 | 4704 | `ADC Input` | batteria, ADC1 canale 5 |
| 7 | 7 | 8864 | `SDIO D0` | microSD |
| 9 | 9 | 800 | `SPI DC` | display |
| 10 | 10 | 9376 | `I2S MCLK` | audio |
| 11 | 11 | 704 | `SPI MOSI` | bus SPI2 |
| 12 | 12 | 736 | `SPI CLK` | bus SPI2 |
| 13 | 13 | 672 | `SPI MISO` | bus SPI2 |
| 15 | 15 | 768 | `SPI CS` | display |
| 16 | 16 | 608 | `I2C SCL` | AW9523B + ES8156 |
| 17 | 17 | 640 | `I2C SDA` | AW9523B + ES8156 |
| 21 | 21 | 992 | `Backlight` | retroilluminazione, in PWM |
| 43 | 32 | 7808 | `I2S BCLK` | audio |
| 44 | 33 | 6272 | `RC522 CS` | lettore NFC |
| 45 | 34 | 7776 | `I2S DOUT` | audio |
| 46 | 35 | 7840 | `I2S WS` | audio |

La colonna "slot" e' la posizione nell'array `GPIO` del template, che **non**
coincide col numero di GPIO. Sull'ESP32-S3 l'array ha 38 voci: `GPIO0..GPIO21`
nei primi 22 slot, poi `GPIO33..GPIO48`. I pin 22-32 non ci sono, perche' sul
S3 i primi non esistono e gli altri servono alla flash e alla PSRAM. Quindi
`GPIO44` finisce nello slot 33 (`44 - 11`), e sbagliare quello scostamento
sposta ogni assegnazione dal lettore NFC in poi.

## Il driver Berry

Carica [`aw9523.be`](aw9523.be) nel filesystem di Tasmota (*Consolle > Gestione
file*), poi metti in `autoexec.be`:

```berry
load("aw9523.be")
```

e riavvia. All'avvio accende il boost 5V, poi il rail dei LED, poi rilascia il
reset del display — **in quest'ordine**, che e' quello che il devicetree del
badge prescrive e che non e' facoltativo.

Dalla consolle Berry:

| | |
|---|---|
| `badge.leds_on()` | boost 5V + rail LED, nell'ordine giusto |
| `badge.display_reset()` | impulso di reset al pannello |
| `badge.amp(true)` | amplificatore audio (accende anche il boost) |
| `badge.rfid(true)` | alimenta il lettore NFC, con i 50 ms di startup |
| `badge.keys()` | maschera a 16 bit dei tasti premuti |
| `badge.sd_present()` | `true` se la microSD e' inserita |

I tasti dell'expander diventano eventi Tasmota, usabili nelle regole:

```
Rule1 ON Badge#Key=0 DO Power1 TOGGLE ENDON
```

dove il numero e' il pin lineare dell'expander: `0` e' il tasto **B**
(conferma), `9` e' il tasto **A** (indietro). La tabella completa e' nei
commenti di `aw9523.be` e in [`../docs/07`](../docs/07-hardware-e-pinout.md).

### Due trappole nel codice, segnalate perche' costano tempo

**Il registro di configurazione e' invertito** rispetto a quasi tutti gli altri
expander: sull'AW9523B **`1` significa ingresso e `0` uscita**. Chi adatta un
driver PCF8574 si ritrova tutti i pin al contrario senza un messaggio d'errore.

**`P0` esce dal reset in open-drain**, e cosi' non puo' pilotare un'uscita
attiva alta: va commutato a push-pull scrivendo il bit 4 del Global Control
Register. Lo fa anche il driver originale del badge, senza condizioni.

E una non-trappola, perche' e' il tipo di cosa che si aggiunge "per sicurezza"
e invece confonde: **i registri LEDMODE (0x12/0x13) non vanno toccati.** Il
valore di reset e' gia' la modalita' GPIO. Il driver del badge non li scrive
mai, ed e' la prova migliore che non serva.

## Prove successive

In ordine di informazione ottenuta per minuto speso. Le prime quattro non
richiedono di riflashare niente.

### 1. Scansione I2C — una riga, e conferma il codec

Nella consolle di Tasmota:

```
I2CScan
```

Devi vedere **due** indirizzi: `0x58` (l'AW9523B, che gia' sai rispondere) e
`0x08` (il codec audio **ES8156**). Il secondo e' l'informazione nuova: dice
che il codec e' alimentato e sul bus. Non vuol dire che suoni — manca comunque
il driver — ma esclude un intero ramo di problemi se un domani ci si mette
mano.

Se `0x08` non compare, la cosa da guardare e' il boost 5V, perche' l'ES8156
condivide l'alimentazione analogica con quella zona.

### 2. Tutti e 22 i LED, non solo "si accendono"

Tasmota non sa quanti LED ci sono finche' non glielo dici:

```
Pixels 22
Power1 on
Dimmer 40
Color 0000FF
```

Se si illuminano tutti e 22 in blu, la catena e' intera. **Se se ne accendono
meno, o l'ultimo sbaglia colore**, il sospetto e' il livello logico: il dato
esce a 3,3 V dal GPIO3 e i WS2812B sono alimentati a 5 V, per questo la board
ha il buffer `U3` (`SN74AHCT1G126DCKR`) in mezzo. Un errore a meta' catena
sarebbe invece una giunzione fredda.

Poi, per vedere che reggono anche in movimento:

```
Scheme 4
Speed 5
```

### 3. I tasti — ed e' la prova che vale di piu'

Dalla consolle Berry (*Consolle > Berry*):

```berry
badge.keys()
```

ritorna una maschera a 16 bit dei tasti premuti. Tieni premuto un tasto e
richiama la funzione: il bit acceso e' il numero di pin lineare dell'expander.

Questo vale piu' delle altre prove per un motivo preciso: la tabella dei tasti
in [`../docs/07`](../docs/07-hardware-e-pinout.md) **non e' mai stata misurata**
— viene dalla lettura di `romhack_keypad.cpp`, cioe' da una fonte scritta.
Premere i tasti uno a uno e annotare il bit la verifica in modo indipendente.
L'attesa e':

| Bit | Tasto | | Bit | Tasto |
|---|---|---|---|---|
| 0 | **B** (conferma) | | 5 | SINISTRA |
| 1 | PLAY | | 6 | SU |
| 2 | DESTRA | | 8 | PREV |
| 3 | GIU | | 9 | **A** (indietro) |

Se un bit non corrisponde, la tabella di `docs/07` va corretta — e sarebbe una
scoperta, non un fastidio.

Conferma anche, di passaggio, che le maschere `CFG_P0`/`CFG_P1` in `aw9523.be`
dichiarano i pin giusti come ingressi.

### 4. Il rilevamento della microSD

```berry
badge.sd_present()
```

`true` con la scheda dentro, `false` senza. Due secondi, e verifica `P1.3` e la
sua polarita' (basso = inserita), che e' l'altra cosa presa dal devicetree
senza prova.

### 5. La retroilluminazione, dichiarando GPIO21 come relè

`Backlight` (il `992` del template) serve ai driver di display: con
`DisplayModel 0`, cioe' senza un pannello configurato, **non pilota il pin**.
Provato: `DisplayDimmer 0` e `DisplayDimmer 100` accettano il comando e non
accendono niente.

Per provare il pannello subito, dichiara GPIO21 come **`Relay1`**:

```json
{"NAME":"RomHack Badge","GPIO":[32,0,0,1376,8832,8800,4704,8864,0,800,9376,704,736,672,0,768,608,640,0,0,0,224,0,0,0,0,0,0,0,0,0,0,7808,6272,7776,7840,0,0],"FLAG":0,"BASE":1}
```

(l'unica differenza e' lo slot 21: `224` al posto di `992`). Poi `Module 0`
per riavviare, e:

```
Power1 off
Power1 on
```

**Il pannello si illumina di bianco latte**, anche senza che l'ILI9341 sia mai
stato inizializzato: la retroilluminazione e' un LED a se', dietro il vetro. E'
la conferma che GPIO21 e' il pin giusto.

> **Attenzione a `PWM1`.** Il primo tentativo usava `PWM1` (codice `416`) al
> posto del relè, e **non funziona** su questo badge: con un WS2812 presente il
> sottosistema luci di Tasmota prende quello e **ignora i canali PWM**. Si vede
> dai sintomi — dopo il riavvio `Channel` resta a tre valori invece di
> diventare quattro, e i comandi `PWM` e `Power2` rispondono `Error`. Il relè
> invece e' un'uscita digitale semplice, che nessun altro componente si
> contende.

**Una conseguenza da conoscere prima di applicarlo:** aggiungendo un relè,
quello diventa `Power1` e **la striscia LED slitta a `Power2`**. Quindi con
questo template i comandi dei LED diventano `Power2 on`, non `Power1 on`. Per
tornare indietro basta rimettere `992` nello slot 21 e dare `Module 0`.

**Con il display configurato, `Backlight` funziona** (provato il 3 dicembre).
Il relè serve solo finche' uDisplay non c'e': appena c'e' il descrittore (vedi
[Il display](#il-display-funziona-in-orizzontale-e-dritto)), il driver prende
GPIO21 e lo pilota in PWM. Allora:

```
Power2 off            spegne lo schermo
Power2 on             lo riaccende
DisplayDimmer 20      luce al 20%
DisplayDimmer 100     piena
```

e i LED restano su `Power1`. Il template committato in
[`romhack-badge-template.json`](romhack-badge-template.json) e' questo, con
`992` sul 21 e `6210` sul 2. Il `224` resta utile in un caso solo: provare la
luce **senza** il driver del display.

### 6. La batteria

```
Status 10
```

e cerca la voce `ANALOG`. Tasmota riporta la lettura grezza o in volt a seconda
di come e' configurato l'ADC; il valore utile si ottiene **moltiplicando per
4.252**, il partitore dichiarato nel devicetree
([`../docs/07`](../docs/07-hardware-e-pinout.md)). Con una cella carica devi
ritrovarti intorno ai 4,1-4,2 V. Se esce un numero lontano, il sospetto non e'
l'hardware ma l'attenuazione dell'ADC, che il devicetree fissa a 2,5 dB (fondo
scala ~1,25 V).

### 7. Il lettore NFC: verifica solo se c'e'

```
Status 0
```

e guarda se il firmware include `RC522`. Nel binario standard **non c'e'**:
serve `USE_RC522`, che vuol dire compilarsi Tasmota. Vale la riga di consolle
solo per togliersi il dubbio prima di perderci tempo.

Nel frattempo il lettore si puo' almeno alimentare:

```berry
badge.rfid(true)
```

### Esiti delle prove, sul badge

Fatte tutte, e due hanno dato piu' di quanto chiedessero.

**I2C** → `Device(s) found on bus1 at 0x08 0x58`. Entrambi. Il codec ES8156 e'
alimentato e sul bus, pur senza driver che lo faccia suonare.

**I tasti** → otto su otto come previsto, e **questa e' la prova che ha pagato
di piu' dell'intera cartella**:

| Tasto | Maschera | Bit | Atteso |
|---|---|---|---|
| B | `1` | 0 | 0 |
| PLAY | `2` | 1 | 1 |
| DESTRA | `4` | 2 | 2 |
| GIU | `8` | 3 | 3 |
| SINISTRA | `32` | 5 | 5 |
| SU | `64` | 6 | 6 |
| PREV | `256` | 8 | 8 |
| A | `512` | 9 | 9 |
| NEXT | `0` | — | nessuno: e' GPIO0 |

L'OR di tutte fa `0x036F`, esattamente la maschera che `aw9523.be` usa per
filtrare i pin che non sono tasti. La tabella di
[`../docs/07`](../docs/07-hardware-e-pinout.md) era ricavata leggendo
`romhack_keypad.cpp`: ora e' **misurata**, da un firmware che di quel sorgente
non sa niente.

**microSD** → `badge.sd_present()` cambia inserendo la scheda, con la polarita'
dichiarata. `P1.3` confermato.

**Retroilluminazione** → si accende. Con GPIO21 dichiarato `Relay1`, `Power1`
la comanda e il pannello si illumina di bianco latte, pur senza nessun driver
di display: la retroilluminazione e' un LED indipendente dietro il vetro.
Cinque cicli acceso/spento per essere sicuri che non fosse un caso, e il
canale dei LED e' rimasto invariato nel frattempo, il che conferma che i due
non si toccano.

**Batteria** → `{"ANALOG":{"A1":1217}}`. E' una lettura grezza a 12 bit, quindi
la tensione di cella e':

```
V_cella = (1217 / 4095) x fondo_scala_ADC x 4.252
```

Con il fondo scala dell'ESP32 a 11 dB — nominalmente fra 3,1 e 3,3 V — escono
**fra 3,92 e 4,17 V**. Entrambi i valori sono una cella al litio in salute, e
con il badge attaccato alla USB il secondo e' il piu' probabile. Il punto pero'
non e' la cifra: e' che il numero cade **nella finestra giusta**, il che
conferma che GPIO6 e' davvero il sense della batteria e che il moltiplicatore
4.252 del devicetree e' sensato. Un pin sbagliato darebbe `0` o `4095`.

Per avere la cifra esatta serve calibrare una volta sola: misura la cella con
un tester, dividi per 1217, e hai il fattore di scala di *questo* badge. Non
cercare di riusare l'attenuazione del firmware originale: il devicetree chiede
2,5 dB (fondo scala ~1,25 V), Tasmota usa la sua, quindi **i conteggi grezzi
dei due firmware non sono confrontabili**.

**Lettore NFC** → **non c'e' nel binario**, confermato senza ambiguita'. Nel
sorgente di Tasmota il driver e' `xsns_80_mfrc522.ino` e `USE_RC522` e'
commentato di default in `my_user_config.h` (`+6k code`). Nella riga `Sensors`
di `Status 0` del badge la numerazione passa da **74 a 85**: l'80 non c'e'.
E' il modo piu' rapido di controllarlo su qualunque build — cercare `80` in
quella lista.

### Conferme arrivate da `Status 0`, che non erano fra le prove

Il `StatusMEM` del badge chiude tre questioni rimaste aperte in questo
documento:

```json
"PsrMode":"OPI", "PsrMax":5376, "PsrFree":5344,
"FlashMode":"QIO", "FlashSize":16384, "FlashFrequency":80,
"ProgramSize":2846, "Free":33
```

- **`PsrMode: OPI`** — la PSRAM ottale e' rilevata e in uso. La scelta della
  variante `qio_opi` era giusta, e ora e' misurata e non dedotta.
- **`FlashMode: QIO`** — e qui c'e' la conferma piu' soddisfacente. L'header
  dell'immagine originale diceva `DIO`, e avevo sostenuto che fosse solo il
  default di ESP-IDF e non un limite del chip. Tasmota gira **in QIO sullo
  stesso hardware**: quattro linee dati invece di due, e avvia. L'ipotesi
  regge.
- **`Free: 33`** — attenzione, questa e' una notizia scomoda. Il build "big"
  occupa 2846 KB dei 2880 della partizione: **restano 33 KB**. `USE_RC522`
  costa 6 KB e ci starebbe per un soffio, ma qualunque build piu' grande **non
  entra**, e un aggiornamento OTA che sfori fallisce. Chi vuole l'NFC su
  Tasmota si compili una build *tagliata*, non una piu' ricca.

Confermato anche `Hardware: ESP32-S3 v0.2`, che e' la stessa revisione
annotata in [`../docs/07`](../docs/07-hardware-e-pinout.md).

### Il MAC chiude il cerchio con il reversing

`Status 5` riporta il MAC WiFi del badge. Cercando quei sei byte dentro
`dump1.bin` si trovano all'offset `0x9164`, che cade nella partizione `nvs`
(0x9000–0xF000): e' **`phy/cal_mac`**, la riga da cui parte tutta la catena di
[`../docs/03`](../docs/03-nvs-crypto-wifi.md).

Due conseguenze. La prima e' prosaica: e' lo stesso badge del dump, quindi i
due filoni di lavoro parlano dello stesso oggetto. La seconda e' il punto
didattico — **meta' della chiave AES del badge e' stampata su una pagina di
stato web**, in chiaro, senza autenticazione se la pagina e' raggiungibile.
Non e' una colpa di Tasmota, che mostra il MAC come fa qualunque dispositivo di
rete: e' che quel MAC non avrebbe mai dovuto essere meta' di una chiave.

### Raggiungere il badge dall'esterno: il controllo del referer

Se esponi la consolle (ngrok o simili) e provi a usare l'API comandi
`/cm?cmnd=...`, ti rispondera' un errore invece del JSON — nel caso di ngrok un
`ERR_NGROK_3004`, perche' Tasmota chiude la connessione senza una risposta
valida.

Non e' il tunnel: e' il **controllo del referer** di Tasmota. Dal suo sorgente
(`xdrv_01_9_webserver.ino`):

```cpp
if ((referer.indexOf(hostname) == 7) || (referer.indexOf(WiFi.localIP().toString()) == 7)) {
  return true;
}
```

Pretende che il `Referer` cominci con l'hostname o l'IP **locale** del
dispositivo subito dopo `http://` — l'indice 7 e' proprio la fine di quel
prefisso. Un dominio ngrok non corrispondera' mai.

La soluzione **non** e' disattivare il controllo con `SetOption128 1`, che
toglierebbe l'unica difesa contro un sito qualunque che manda comandi al
dispositivo. Basta mandare il referer giusto, che si legge da `Status 5`:

```bash
curl --user utente:password \
     -H "Referer: http://192.168.178.82/" \
     "http://<tuo-tunnel>/cm?cmnd=I2CScan"
```

e il JSON arriva. Funziona anche con l'hostname (`http://tasmota-XXXXXX-NNNN/`).

> **E comunque:** un tunnel pubblico davanti alla consolle di Tasmota espone un
> dispositivo da cui si esegue codice Berry arbitrario e si riflasha il
> firmware. Mettici almeno la `WebPassword` oltre all'autenticazione del
> tunnel, e spegnilo quando hai finito.

## Il display: funziona, in orizzontale e dritto

[`display.ini`](display.ini) e' il descrittore uDisplay per l'ILI9341 del
badge. **Provato sul pannello**: immagine orizzontale 320x240, origine in alto
a sinistra, scritte leggibili, colori giusti. Come ci si e' arrivati, con le
foto delle prove a parole, e' in [`PROVA-DISPLAY.md`](PROVA-DISPLAY.md).

La prova che il driver e' partito e' nel log d'avvio:

```
00:00:00.116 BRY: Berry initialized, RAM used 5351 bytes
00:00:00.128 DSP: SPI Panel
00:00:00.875 DSP: ILI9341 initialized
00:00:00.906 LVG: LVGL initialized
```

e nella risposta al comando `Display`, che deve dire `"Width":320,"Height":240`.
Da notare anche `LVG: LVGL initialized` — questa build ha LVGL, quindi non e'
limitata al testo.

> **Non giudicare dal comando `DisplayModel`.** Dopo il riavvio rispondeva
> ancora `0` mentre il pannello si era gia' inizializzato: il marcatore
> `Option A3` fa partire uDisplay a prescindere dall'impostazione salvata.
> **La verita' sta nel log d'avvio**, nelle righe `DSP:`. Dare poi
> `DisplayModel 17` una volta, **da solo**, sistema anche l'impostazione — e
> riavvia il badge.

### Le differenze dal descrittore ILI9341 di Tasmota

La sequenza di inizializzazione e' quella canonica della documentazione di
Tasmota. Gli adattamenti al badge sono quattro, tutti commentati nel file.

**Il RESET e' su `-1`.** Sul badge il reset del pannello non sta su un GPIO
del SoC ma su `P1.6` dell'AW9523, che uDisplay non sa raggiungere. Lo rilascia
`aw9523.be`. Vedi l'ordine piu' sotto, perche' qui c'e' il vero punto
delicato.

**La velocita' e' 40 MHz.** Il devicetree chiede 60, che lo SPI dell'ESP32-S3
non sa generare — divide 80 per un intero, quindi i valori possibili sono 80,
40, 26,6... E' la stessa discrepanza numero 2 di
[`../docs/07`](../docs/07-hardware-e-pinout.md). Si puo' tentare 80.

**Il MADCTL nella sequenza di avvio e' `E8`, non `48`.** E' il registro che
decide l'orientamento. Il devicetree chiede `swap-xy`, `mirror-x`, `mirror-y`
e `bgr-order`, cioe' i bit `MV|MX|MY|BGR` = `0x20|0x40|0x80|0x08` = **`0xE8`**,
lo stesso valore che usa ESPHome. Con il `48` della sequenza canonica
l'immagine esce girata di 90° (origine in alto a destra, testo in senso
orario).

**Il pannello e' dichiarato 320x240, rotazione 0.** Cosi' la rotazione d'uso
e' la 0 e larghezza e altezza non vanno scambiate. La tabella `:0`..`:3`
associa a ogni rotazione il MADCTL giusto (`E8`, `48`, `28`, `88`), e `:r,0`
fa partire sempre dalla 0, qualunque valore sia rimasto salvato da prove
precedenti.

> **`DisplayRotate` a caldo non funziona su questo badge.** Il pannello non
> cambia orientamento, uDisplay invece cambia le sue dimensioni logiche, e con
> la rotazione 3 smette di disegnare. L'orientamento si sceglie solo nel
> descrittore, con `:r,N`, e richiede un riavvio. Le prove sono in
> [`PROVA-DISPLAY.md`](PROVA-DISPLAY.md).

### Procedura

**1. Il template.** uDisplay non parte da solo: vuole un GPIO libero impostato
su **`Option A3`**, che e' un marcatore, non un pin pilotato. Qui si usa GPIO2,
che sul badge non va da nessuna parte. E' gia' nel
[template](#il-template): `6210` nello slot 2, e `992` (`Backlight`) nel 21.

Il display e' stato messo a punto prima con GPIO21 dichiarato `Relay1`
(`224`), come al punto 5 qui sopra, per escludere la retroilluminazione dalle
cause di uno schermo nero. Poi si e' provato `Backlight`, e funziona:
`Power2` accende e spegne lo schermo, `DisplayDimmer` ne regola la luce, e i
LED restano su `Power1`.

**2. Il file.** Carica `display.ini` nel filesystem — *Consolle > Gestione
file* — con **esattamente quel nome**, perche' e' quello che il driver cerca.

**3. Il reset del pannello, che e' la trappola vera.**

Il driver del display si inizializza all'avvio, e a quel punto il pannello
deve essere gia' fuori dal reset — ma il reset sta su `P1.6` dell'expander, e
a rilasciarlo e' `aw9523.be`.

Durante la prova il display ha funzionato lo stesso, e il motivo merita di
essere capito perche' **nasconde un guasto che si presentera' dopo**. Nel
filesystem del badge **non c'era nessun `autoexec.be`**: `aw9523.be` era stato
caricato a mano dalla consolle Berry, in una sessione precedente. Eppure il
pannello si e' inizializzato.

La spiegazione e' il dettaglio annotato nel firmware originale:

> The expander clears its configuration only on a power cycle

**L'AW9523B mantiene lo stato dei suoi registri attraverso un riavvio
software.** Il reset era stato rilasciato ore prima e il pin e' rimasto alto
attraverso tutti i `Restart`. Quindi il display funziona *adesso* ma
**smetterebbe di funzionare al primo distacco dell'alimentazione**, perche'
nessuno rilascerebbe piu' il reset.

Per questo, perche' la cosa regga davvero, serve un `autoexec.be` nel
filesystem con dentro:

```berry
load("aw9523.be")
```

Senza, il sintomo sara': "funzionava, ho staccato la batteria, ora lo schermo
e' nero" — e si perdera' tempo sul descrittore, che non c'entra.

**4. La prova.**

```
Backlog Power2 on; DisplayDimmer 100; DisplayMode 0
DisplayText [x0y0C0R320:240][x0y0C65535R30:30][x290y210C63488R30:30][C65535s3x40y30]Ciao
```

Deve comparire, su fondo nero, un quadrato bianco in alto a sinistra, uno
rosso in basso a destra e la scritta `Ciao` dritta. I colori di `DisplayText`
sono RGB565 in decimale: bianco `65535`, rosso `63488`, verde `2016`, blu
`31`, nero `0`. Se lo schermo resta nero ma il log d'avvio dice
`DSP: ILI9341 initialized`, il pannello e' vivo e il problema e' la
retroilluminazione: con questo template e' `Power2`.

> **Prima di cominciare:** verifica che il binario abbia uDisplay compilato.
> Su una build senza `USE_UNIVERSAL_DISPLAY` non c'e' niente da fare. I binari
> ufficiali che lo includono sono quelli `-display` e `-lvgl`; la build
> `tasmota32-s3-big` usata qui ce l'ha, insieme a LVGL.

## L'audio: funziona

**Il binario ufficiale non ha l'audio**: `I2SGain` e `I2SPlay` rispondono
`{"Command":"Unknown"}`, perche' manca `USE_I2S_AUDIO`, e nessuna riga di
Berry puo' aggiungerlo. **La build su misura di [`build/`](build/) ce l'ha**
(`I2SGain` risponde), e in piu' ha il lettore NFC, in 1665 kB invece di 2846:
ne sono stati tolti webcam, LVGL, Matter, Zigbee e BLE, che su questo badge
non servono.

Perche' esca un suono servono tre cose, e solo la prima e' di Tasmota.

**1. L'I2S di Tasmota, configurato.** Il template assegna gia' i quattro pin
giusti: MCLK su GPIO10 (`9376`), BCLK su GPIO43 (`7808`), DOUT su GPIO45
(`7776`), WS su GPIO46 (`7840`). Il driver manda sempre I2S stereo a 16 bit,
da master, con MCLK a 256 volte la frequenza di campionamento. Due cose vanno
cambiate rispetto ai predefiniti, una volta sola:

```
I2SConfig {"Tx":{"SlotConfig":2,"Gain":80}}
Restart 1
```

`SlotConfig` 2 e' il formato I2S "Philips", quello in cui `es8156.be` mette il
codec; il predefinito 0 e' il "left justified", che il codec leggerebbe
sfasato di un bit. La configurazione si legge solo all'avvio, da cui il
riavvio. Il guadagno parte da 10, cioe' quasi muto.

> **Il guadagno va dentro `I2SConfig`, non con `I2SGain`.** Provato:
> `I2SGain 80` funziona subito ma al riavvio torna 10, mentre quello che passa
> da `I2SConfig` resta (finisce nel file `/.drvset042`). `I2SGain` va bene per
> cambiarlo al volo.

**2. Il codec configurato**, con [`es8156.be`](es8156.be), caricato da
`autoexec.be` a ogni avvio. Tasmota un driver ES8156 ce l'ha, ma solo dentro
il supporto per la scheda ESP32-S3-BOX, e non viene mai chiamato. La sequenza
di registri del file e' quella di ESPHome, che sullo stesso badge suona,
ricontrollata registro per registro anche contro il driver di Espressif.

**3. L'amplificatore acceso.** L'FM8002A ha il suo spegnimento su `P0.7`
dell'expander e vive sul boost 5V. `es8156.be` si registra come driver Berry e
riceve l'evento `audio` che Tasmota manda prima e dopo ogni suono: accende
l'amplificatore solo mentre suona, perche' acceso a vuoto consuma e fischia.

Per sentire qualcosa **senza file**:

```
I2SRtttl scala:d=8,o=5,b=160:c,d,e,f,g,a,b,c6
I2SSay hello
```

Con un file: `I2SPlay /nome.mp3` suona MP3 dalla radice del filesystem, che
con la microSD montata e' la scheda. Il WAV si suona solo da Berry.

Una cosa da sapere prima di dare la colpa al software: **l'altoparlante del
badge e' mono e prende solo il canale destro** (l'FM8002A riceve `ROUTP`,
vedi [`../docs/07`](../docs/07-hardware-e-pinout.md)). Un file stereo perde il
canale sinistro in altoparlante. Per avere il mono su entrambi i canali, nel
file c'e' il registro da cambiare.

### Come e' andata la prova (3 dicembre)

Una prova automatica, avviata dal tasto B, con un LED blu in piu' a ogni
passo. **Si e' sentito tutto:**

| Passo | Cosa | Esito |
|---|---|---|
| 1 | `I2SRtttl` di una scala, codec come in ESPHome, guadagno 80 | si sente |
| 2 | `I2SSay hello romhack camp` | si sente |
| 3 | la scala con il codec a parola di 16 bit (`REG11` = `0x30`) | si sente |
| 4 | la scala con codec al 100% e `I2SGain 100` | si sente, piu' forte |

Prima del suono `es8156.be` aveva gia' dato la sua conferma: rileggendo i
registri, il volume era `0xB5` (cioe' 90%, come impostato) e la parte
analogica `0x20`, alimentata. Il codec quindi risponde e prende i valori.

Poi la prova che conta per l'uso: `es8156.be` messo in `autoexec.be`, il
guadagno salvato in `I2SConfig`, un `Restart 1` e **nessun comando a mano**.
Un `I2SRtttl` di quattro note si sente subito: l'audio parte da solo a ogni
avvio.

Il passo 3 dice che il valore di `REG11` non e' critico: con `0x00` (24 bit,
come ESPHome) e con `0x30` (16 bit, come lo stream) si sente comunque. Il
file tiene `0x00`, che e' quello provato anche sotto ESPHome.

## La schermata di stato

[`schermo.be`](schermo.be) trasforma il display in un piccolo pannello:
barra rossa con il titolo, poi IP, segnale Wi-Fi, tensione della batteria,
temperatura dell'ESP32, memoria libera, uptime e **l'UID dell'ultimo tag
NFC**, che arriva con un bip. In fondo l'ora e la presenza della microSD.

Usa solo `DisplayText`, quindi va con il firmware di [`build/`](build/)
cosi' com'e', senza LVGL. Si aggiorna ogni 5 secondi e ridisegna solo le
righe cambiate: niente lampeggio.

Due avvertenze sui numeri:

- **la batteria e' una stima**: lettura grezza x 3,3 V / 4095 x 4,252. Il
  fondo scala dell'ADC non e' calibrato (vedi [La batteria](#6-la-batteria));
- **la temperatura e' quella del chip**, non dell'ambiente, e compare solo
  con `SetOption146 1`.

Si carica da `autoexec.be` se il file c'e'. Dalla consolle Berry:
`schermo.ferma()` e `schermo.riparti()`.

### In grafica, con LVGL

[`grafica.be`](grafica.be) e' la stessa schermata disegnata con LVGL:
riquadri arrotondati su fondo nero, icona del Wi-Fi colorata secondo il
segnale, IP in grande, una barra per la batteria, l'icona della microSD
nella barra del titolo (verde se c'e'), e il riquadro NFC che si illumina
quando legge un tag. Caratteri Montserrat a 10, 14, 20 e 28 pixel, gli unici
compilati nel firmware, con il simbolo dei gradi e le icone.

Serve la build con LVGL, [`build/badge-lvgl-ota.bin`](build/). `autoexec.be`
sceglie da solo: se `import lv` riesce e c'e' `grafica.be` carica quella,
altrimenti `schermo.be`. Provato il 3 dicembre: dopo un riavvio la grafica
parte da sola, e audio e codec continuano a funzionare. Dalla consolle
Berry: `grafica.ferma()` e `grafica.riparti()`.

## Confronto con ESPHome

Non per fare il tifo, ma perche' la differenza spiega *quando* conviene l'uno e
quando l'altro.

| | ESPHome | Tasmota |
|---|---|---|
| AW9523B | componente esterno della comunita' | nessuno: serve Berry, qui |
| ILI9341 | `ili9xxx`, nativo | UDisplay con descrittore da scrivere |
| ES8156 | `audio_dac`, nativo | nessuno: serve Berry, `es8156.be` |
| microSD | componente esterno | nativo |
| Lettore NFC | `rc522_spi`, nativo | `USE_RC522`, da compilare |
| WS2812 | nativo | nativo |
| Configurazione | si ricompila a ogni modifica | si cambia a caldo dalla consolle |
| Provato sul badge | **si'** | **si'**, con la build di `build/` e i driver Berry di questa cartella |

In sintesi: Tasmota vince sulla comodita' di non ricompilare, ESPHome vince su
tutto il resto **su questa board specifica**, perche' questa board e' fatta
quasi per intero di periferiche che Tasmota non conosce.
