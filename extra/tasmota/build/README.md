# Il firmware Tasmota su misura per il badge

I binari ufficiali di Tasmota non hanno le due cose che servono di piu' sul
badge: **l'audio I2S** (`USE_I2S_AUDIO`) e il **lettore NFC** (`USE_RC522`).
Qui c'e' come e' stato compilato un firmware che le ha, in due varianti.

| | **Con LVGL (consigliata)** | Base |
|---|---|---|
| Audio I2S, lettore NFC (con lettura blocchi e tipo carta) | si' | si' |
| uDisplay, Berry, filesystem, microSD, WS2812 | si' | si' |
| LVGL e HASPmota | **si'** | no |
| Webcam, Matter, Zigbee, BLE | tolti | tolti |
| Programma | 2334 kB su 2880 | 1665 kB su 2880 |
| Configurazione | [`tasmocompiler-payload-lvgl.json`](tasmocompiler-payload-lvgl.json) | [`tasmocompiler-payload.json`](tasmocompiler-payload.json) |

Le due configurazioni differiscono solo per `"USE_LVGL"`. Lo spazio viene
dalle cose tolte: un badge senza telecamera non ha bisogno del driver della
webcam, e senza i quattro blocchi tolti la partizione da 2880 kB ha posto per
tutto il resto, LVGL compresa.

## I binari

Le immagini compilate **non sono nel repository**: sono allegate alle
[release del fork RobertoD91/rhc2026-badge](https://github.com/RobertoD91/rhc2026-badge/releases),
oppure si rifanno con le istruzioni piu' sotto.

| File | Dimensione | Per |
|---|---|---|
| `badge-lvgl-ota.bin` | 2334 kB | aggiornamento via web, variante LVGL |
| `badge-lvgl-factory.bin` | 3230 kB | scrittura via cavo da zero, variante LVGL |
| `badge-ota.bin` | 1665 kB | aggiornamento via web, variante base |
| `badge-factory.bin` | 2561 kB | scrittura via cavo da zero, variante base |

```
dadc893ce7d8371491c8a9da1a3e6f329fcafbb9ade9a683a1ced6a637d4e47e  badge-lvgl-ota.bin
682bc5407ceb2c119b777b8ca5da352dae11302deadc03cba80f804ea69908a9  badge-lvgl-factory.bin
3fb29aa2498b8acc8df0a0b0a60f34b317cc9811fc9b1a4c6edfe6a8c9f19f92  badge-ota.bin
97d0be22b87308a2f659255a9af48bf8d72232a7d0e618c217afb4798ba946f0  badge-factory.bin
```

Stato: entrambe le immagini OTA sono **installate e provate** sul badge, prima
la base e poi, sopra, quella con LVGL. Le immagini factory **non sono ancora
state scritte via cavo** su un badge. `badge-factory.bin` e' quella generata
dalla build; `badge-lvgl-factory.bin` invece e' stata **composta, non
compilata**: vedi [sotto](#limmagine-factory-con-lvgl).

## Installarlo

**Via web**, su un badge che ha gia' Tasmota: *Firmware Upgrade > Upgrade by
file upload*, con l'immagine `-ota`. Il badge riavvia con impostazioni,
template e file intatti. Cosi' si passa anche da una variante all'altra.

**Via cavo**, da zero (cancella tutto):

```bash
esptool --chip esp32s3 write-flash 0x0 badge-lvgl-factory.bin
# oppure, la variante base:
esptool --chip esp32s3 write-flash 0x0 badge-factory.bin
```

Le immagini factory usano lo schema di partizioni predefinito: programma da
2880 kB e filesystem da **320 kB**. I file del badge (gli script, il
descrittore del display) pesano meno di 40 kB e ci stanno, ma dopo una
scrittura via cavo vanno ricaricati. Un aggiornamento via web invece non tocca
le partizioni che ci sono.

Dopo l'installazione:

- `Status 2` riporta la versione `TasmoCompiler-esp32s3`;
- `I2SGain` risponde un numero invece di `{"Command":"Unknown"}`;
- nel log d'avvio, con il template e `autoexec.be` gia' a posto, compare
  `MFR: RC522 Rfid Reader detected v2.0, VersionReg 0x92`;
- in `Status 0`, `PsrMode` dice `OPI`: la PSRAM ottale e' vista.

## Rifare la build

Con [TasmoCompiler](https://github.com/benzino77/tasmocompiler), dalla sua
API REST invece che dall'interfaccia web:

```bash
docker run -d --name tasmocompiler -p 3000:3000 benzino77/tasmocompiler
curl http://localhost:3000/api/v1/clonerepo          # scarica il sorgente Tasmota
curl -X POST -H 'Content-Type: application/json' \
     --data-binary @tasmocompiler-payload-lvgl.json \
     http://localhost:3000/api/v1/compile
# il binario finisce su http://localhost:3000/download/tasmota32s3.bin
```

Tre cose da sapere.

**La board.** Nella sua lista, TasmoCompiler definisce l'ESP32-S3 come
`esp32s3-qio_qspi`, cioe' con PSRAM **quad**. Il badge l'ha **ottale**, e con
la board sbagliata la PSRAM non verrebbe vista. Il payload forza
`esp32s3-qio_opi`, e il log di build lo conferma:

```
Processing tasmota32s3 (board: esp32s3-qio_opi; framework: arduino; ...)
```

Dall'interfaccia web questo non si puo' correggere: la board e' scritta nel
codice del frontend. Per questo si usa il JSON.

**Il client socket.io.** Il server si aspetta che un client socket.io sia gia'
connesso quando arriva la richiesta di compilazione, perche' e' li' che manda
l'output. Con la sola `curl` il processo node va in crash
(`TypeError: Cannot read properties of undefined (reading 'emit')`) e non
compila niente. Basta tenere aperta la pagina web di TasmoCompiler mentre si
manda la POST, o collegare un client socket.io a mano.

**Il safeboot.** Per costruire l'immagine factory PlatformIO scarica il
binario *safeboot* da `ota.tasmota.com`. Se il container non esce su
Internet la build si ferma subito dopo aver prodotto il firmware
("Successfully created ESP32-S3 image"): l'immagine OTA c'e', quella factory
no.

Gli altri file di questa cartella sono quelli che TasmoCompiler genera dal
payload: [`user_config_override.h`](user_config_override.h) (i `#define`) e
[`platformio_override.ini`](platformio_override.ini) (l'ambiente, con la board
giusta), per chi compila con PlatformIO direttamente.

## L'immagine factory con LVGL

`badge-lvgl-factory.bin` e' nata dal caso del safeboot qui sopra, ed e' stata
composta a mano. Un'immagine factory e' solo una concatenazione, come dice la
tabella delle partizioni:

```
nvs        0x009000    20 kB
otadata    0x00e000     8 kB
safeboot   0x010000   832 kB
app0       0x0e0000  2880 kB    <- qui il programma
spiffs     0x3b0000   320 kB
```

Quindi e' fatta dei primi `0xE0000` byte di `badge-factory.bin` (bootloader,
tabella delle partizioni e safeboot) seguiti da `badge-lvgl-ota.bin`:

```bash
head -c $((0xE0000)) badge-factory.bin > badge-lvgl-factory.bin
cat badge-lvgl-ota.bin >> badge-lvgl-factory.bin
```

E' lecito perche' bootloader e tabella delle partizioni della build LVGL sono
**identici byte per byte** a quelli della base, e perche' `badge-factory.bin`
stessa e' fatta cosi': da `0xE0000` in poi coincide con `badge-ota.bin`.
`esptool image-info` sul programma contenuto nella nuova immagine riporta
checksum e hash di validazione corretti. Resta da provarla con una scrittura
via cavo.
