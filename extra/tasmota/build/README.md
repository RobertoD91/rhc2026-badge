# Build Tasmota su misura per il badge

Firmware compilato con [TasmoCompiler](https://github.com/benzino77/tasmocompiler)
per avere sul badge le due cose che mancano nei binari ufficiali: **l'audio
I2S** e il **lettore NFC**.

| File | Cosa e' |
|---|---|
| `badge-lvgl-ota.bin` | **2334 kB** — **la variante consigliata**, con la grafica LVGL: l'immagine da caricare via web (*Firmware Upgrade*) su un badge che ha gia' Tasmota |
| `badge-lvgl-factory.bin` | **3230 kB** — la stessa, come immagine completa (bootloader + tabella partizioni + safeboot + app) per una scrittura seriale da zero |
| `badge-ota.bin` | **1665 kB** — la variante base, senza LVGL, via web |
| `badge-factory.bin` | **2561 kB** — la variante base, immagine completa per la scrittura seriale |
| `user_config_override.h` | i `#define` con cui e' stata compilata |
| `platformio_override.ini` | l'ambiente PlatformIO usato |
| `tasmocompiler-payload.json` | il JSON inviato all'API di TasmoCompiler: **rifa' la build identica** |
| `tasmocompiler-payload-lvgl.json` | lo stesso, con `"USE_LVGL": true`: rifa' la variante con LVGL |

## Cosa cambia rispetto al binario che c'era

Il badge aveva `tasmota32-s3-big`, 2846 kB su una partizione da 2880: **33 kB
liberi**, cioe' nessun margine per aggiungere niente. Questa build ne occupa
**1665**, quindi ne restano circa **1200**.

Lo spazio non e' arrivato per magia: e' stato tolto quello che sul badge non
serve.

| | Prima | Ora |
|---|---|---|
| Audio I2S (`USE_I2S_AUDIO`) | assente | **presente** |
| Lettore NFC (`USE_RC522`) | assente | **presente**, con lettura blocchi e tipo carta |
| uDisplay, Berry, filesystem, SD, WS2812 | presenti | presenti |
| LVGL | presente | **tolta** |
| Webcam, Matter, Zigbee, BLE | presenti | **tolti** |

La webcam meritava di sparire a prescindere: il badge non ha una telecamera, e
quel driver tentava di inizializzarsi a ogni avvio lasciando un `T1 Cam Not
Running Err 0x0` nella pagina principale.

Se LVGL ti serve (grafica vera sul display invece del solo testo), rimettila:
nel JSON basta cambiare `"USE_LVGL": false` in `true`. C'e' spazio.

## La variante con la grafica (consigliata): `badge-lvgl-ota.bin`

Compilata il 3 dicembre con lo **stesso sorgente** e la stessa configurazione,
piu' `"USE_LVGL": true`
([`tasmocompiler-payload-lvgl.json`](tasmocompiler-payload-lvgl.json), unica
differenza da quello base).

| | Base | Con LVGL |
|---|---|---|
| Via web | `badge-ota.bin` | `badge-lvgl-ota.bin` |
| Via cavo | `badge-factory.bin` | `badge-lvgl-factory.bin` |
| Dimensione | 1665 kB | **2334 kB** su 2880, ~545 liberi |
| Audio I2S, NFC, uDisplay, Berry | si' | si' |
| LVGL e HASPmota (pagine grafiche da un file `pages.jsonl`) | no | **si'** |

`sha256`:

```
dadc893ce7d8371491c8a9da1a3e6f329fcafbb9ade9a683a1ced6a637d4e47e  badge-lvgl-ota.bin
682bc5407ceb2c119b777b8ca5da352dae11302deadc03cba80f804ea69908a9  badge-lvgl-factory.bin
```

**L'immagine factory e' stata composta, non compilata.** Per costruirla
PlatformIO scarica il binario *safeboot* da `ota.tasmota.com`, e dal
container quel download e' fallito (proxy irraggiungibile): la build si e'
fermata dopo aver prodotto il firmware ("Successfully created ESP32-S3
image"). Ma un'immagine factory e' solo una concatenazione, e la tabella
delle partizioni lo dice:

```
nvs        0x009000    20 kB
otadata    0x00e000     8 kB
safeboot   0x010000   832 kB
app0       0x0e0000  2880 kB    <- qui il programma
spiffs     0x3b0000   320 kB
```

Quindi `badge-lvgl-factory.bin` = i primi `0xE0000` byte di
`badge-factory.bin` (bootloader, partizioni, safeboot) + `badge-lvgl-ota.bin`.
E' lecito perche' **bootloader e tabella delle partizioni della build LVGL
sono identici byte per byte** a quelli della base (verificato), e perche'
`badge-factory.bin` stesso e' fatto cosi': da `0xE0000` in poi coincide con
`badge-ota.bin`. `esptool image-info` sul programma estratto dalla nuova
immagine: checksum e hash di validazione **validi**.

Non e' ancora stata provata con una scrittura via cavo: e' l'unica parte di
questa cartella che non lo e'.

Stato: **installata sul badge il 3 dicembre**, via web, sopra la build base.
Sono rimasti tutti: template, file, configurazione I2S (`SlotConfig` 2,
guadagno 80), codec, display e schermata di stato. `Status 2` riporta
`BuildDateTime 2026-12-03T10:56:16`, `tasmota.memory()` 2334 kB di programma,
e il modulo Berry `lv` c'e'.

## Il dettaglio che TasmoCompiler sbaglia sul badge

Nella sua lista di board, l'ESP32-S3 e' definito cosi':

```js
board: 'esp32s3-qio_qspi',
```

cioe' **PSRAM quad**. Il badge ha PSRAM **ottale** — `PsrMode: OPI` nel suo
`Status 0`, `spiRamMode=OCT` nel devicetree del firmware originale. Con la
board sbagliata la PSRAM non verrebbe rilevata.

Nel payload qui accanto la board e' forzata a **`esp32s3-qio_opi`**, e il log
di build lo conferma:

```
Processing tasmota32s3 (board: esp32s3-qio_opi; framework: arduino; ...)
```

Se rifai la build dalla **interfaccia web** di TasmoCompiler invece che
dall'API, questo non puoi correggerlo: la board e' scritta nel codice del
frontend. Usa il JSON.

## Rifare la build

TasmoCompiler ha un'API REST, e usarla evita la procedura guidata:

```bash
docker run -d --name tasmocompiler -p 3000:3000 benzino77/tasmocompiler
curl http://localhost:3000/api/v1/clonerepo          # scarica il sorgente Tasmota
curl -X POST -H 'Content-Type: application/json' \
     --data-binary @tasmocompiler-payload.json \
     http://localhost:3000/api/v1/compile
# il binario finisce su http://localhost:3000/download/tasmota32s3.bin
```

**Una trappola:** il server si aspetta che un client **socket.io** sia gia'
connesso quando arriva la richiesta di compilazione — e' da lì che manda
l'output. Se compili con la sola `curl`, il processo node va in crash con
`TypeError: Cannot read properties of undefined (reading 'emit')` e non
compila niente. Basta tenere aperta la pagina web nel browser mentre si manda
la POST, oppure collegare un client socket.io a mano.

## Installarlo

**Via web** (consigliato, conserva la configurazione): *Firmware Upgrade >
Upgrade by file upload*, scegli `badge-lvgl-ota.bin` (o `badge-ota.bin` per
la variante base). Il badge riavvia con le impostazioni, il template e i file
del filesystem intatti. Cosi' si passa anche da una variante all'altra, nei
due sensi: provato il 3 dicembre, dalla base a LVGL.

**Via seriale** (da zero, cancella tutto):

```bash
esptool --chip esp32s3 write-flash 0x0 badge-lvgl-factory.bin
# oppure, la variante base:
esptool --chip esp32s3 write-flash 0x0 badge-factory.bin
```

> **Attenzione alla tabella delle partizioni.** La build usa lo schema
> predefinito: app da 2880 kB e filesystem da **320 kB**. Il badge in questo
> momento ha un FlashFS da **12,6 MB**, perche' il binario che c'era sopra
> usava uno schema diverso. Un aggiornamento via web **non tocca le
> partizioni** e quindi il filesystem grande resta; una scrittura seriale di
> un'immagine factory invece lo sostituisce con quello da 320 kB. I file del
> badge (`autoexec.be`, `aw9523.be`, `display.ini`, `es8156.be` e le due
> schermate) pesano insieme meno di 40 kB e ci stanno comunque, ma vanno
> ricaricati.

## Dopo l'aggiornamento, cosa provare

L'audio, che e' il motivo di tutto questo:

```
I2SGain
```

Se risponde un numero invece di `Unknown`, il supporto c'e'. Allora, dalla
consolle Berry:

```berry
badge.amp(true)      # accende amplificatore e boost 5V
load("es8156.be")    # configura il codec
codec.volume(70)
codec.dump()         # rilegge i registri: distingue "codec muto" da "codec assente"
```

e poi un `I2SPlay` di un file WAV dalla microSD.

E il lettore NFC, che ora e' compilato: con `RC522 CS` gia' su GPIO44 nel
template e `sw_rfid` alimentato, avvicinando un tag dovrebbe comparire nel log.

## Esiti, dopo l'installazione sul badge

Installato via web. `Status 2` conferma la build:
`16.0.0.7(TasmoCompiler-esp32s3)`.

**Lo spazio e' quello previsto:** `ProgramSize 1665 kB`, **`Free 1214 kB`**.
Contro i 33 kB di prima.

**La PSRAM e' ancora rilevata:** `PsrMode: OPI`. E' la conferma che forzare la
board a `esp32s3-qio_opi` era necessario e corretto — con la `qio_qspi` che
TasmoCompiler propone di default, qui si leggerebbe un'altra cosa.

**L'audio c'e':** `I2SGain` risponde `10` invece di `Unknown`, e `I2SPlay`
risponde `Missing filename`, cioe' il comando esiste e aspetta un file.

**E suona** (3 dicembre): con `es8156.be` caricato e
`I2SConfig {"Tx":{"SlotConfig":2,"Gain":80}}`, l'altoparlante fa sentire sia
le melodie di `I2SRtttl` sia la voce di `I2SSay`. La ricetta e la prova sono
in [`../README.md`](../README.md#laudio-funziona); la sequenza qui sopra, con
`I2SPlay` di un WAV, era la prima idea ed e' superata: `I2SPlay` suona solo
MP3.

**Il lettore NFC funziona**, e questa e' la soddisfazione piu' grande:

```
00:00:00.776 MFR: RC522 Rfid Reader detected v2.0, VersionReg 0x92
```

`0x92` e' **esattamente** il valore che era stato letto a mano mesi prima con
una lambda di SPI grezzo sotto ESPHome ([`../../docs/07`](../../docs/07-hardware-e-pinout.md)).
Due firmware diversi, due strade diverse, stesso registro, stesso valore. E
conferma una volta di piu' che il `CI522` della BOM si dichiara MFRC522.

`xsns_80` ora compare nella riga `Sensors` di `Status 0`, dove prima la
numerazione saltava da 74 a 85.

### Una corsa all'avvio da conoscere

Il primo avvio dopo l'installazione diceva invece:

```
00:00:00.784 MFR: RC522 Rfid Reader detected fail, VersionReg 0x00
00:00:00.842 AW9523: inizializzato
```

`VersionReg 0x00` e' la firma del chip **non alimentato**: il driver sonda il
lettore 58 ms prima che `aw9523.be` accenda il rail P1.4. E' la stessa corsa
del display, e si risolve allo stesso modo — `badge.rfid(true)` in
`autoexec.be` — con una differenza che conviene sapere: **per il display
esiste un comando di reinizializzazione (`DisplayText [i]`), per l'RC522 no.**
Tasmota lo sonda una volta e se fallisce rinuncia.

In pratica non e' un problema, perche' l'AW9523B mantiene i registri a riavvio
software: dal secondo avvio in poi il rail e' gia' acceso quando il driver
sonda. Solo il primo avvio dopo aver tolto corrente va a vuoto, e si recupera
con un `Restart 1`.
