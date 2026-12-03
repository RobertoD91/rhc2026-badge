# Il firmware Tasmota su misura per il badge

I binari ufficiali di Tasmota non hanno le due cose che servono di piu' sul
badge: **l'audio I2S** (`USE_I2S_AUDIO`) e il **lettore NFC** (`USE_RC522`).
Qui c'e' la configurazione per compilarsi un firmware che le ha, con
[TasmoCompiler](https://github.com/benzino77/tasmocompiler), in due varianti.
I binari non sono nel repository: si compilano da qui.

| | **Con LVGL (consigliata)** | Base |
|---|---|---|
| Audio I2S, lettore NFC (con lettura blocchi e tipo carta) | si' | si' |
| uDisplay, Berry, filesystem, microSD, WS2812 | si' | si' |
| LVGL e HASPmota | **si'** | no |
| Webcam, Matter, Zigbee, BLE | tolti | tolti |
| Programma, misurato | 2334 kB su 2880 | 1665 kB su 2880 |
| Configurazione | [`tasmocompiler-payload-lvgl.json`](tasmocompiler-payload-lvgl.json) | [`tasmocompiler-payload.json`](tasmocompiler-payload.json) |

Le due configurazioni differiscono solo per `"USE_LVGL"`. Lo spazio viene
dalle cose tolte: un badge senza telecamera non ha bisogno del driver della
webcam, e senza i quattro blocchi tolti la partizione da 2880 kB ha posto per
tutto il resto, LVGL compresa.

Entrambe sono state compilate e **provate sul badge**, prima la base e poi,
sopra, quella con LVGL.

| File | Cosa e' |
|---|---|
| [`tasmocompiler-payload-lvgl.json`](tasmocompiler-payload-lvgl.json) | la richiesta per l'API di TasmoCompiler, variante LVGL |
| [`tasmocompiler-payload.json`](tasmocompiler-payload.json) | la stessa, variante base |
| [`user_config_override.h`](user_config_override.h) | i `#define` che TasmoCompiler genera dal payload base, per chi compila con PlatformIO direttamente (per LVGL, al posto del blocco che fa `#undef USE_LVGL` metti `#define USE_LVGL`) |
| [`platformio_override.ini`](platformio_override.ini) | l'ambiente PlatformIO, con la board giusta |

## Compilare

Con TasmoCompiler, dalla sua API REST invece che dall'interfaccia web:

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

**Il safeboot.** Alla fine PlatformIO scarica il binario *safeboot* da
`ota.tasmota.com` per comporre anche l'immagine completa, quella per la
scrittura via cavo. Se il container non esce su Internet quel passo fallisce
e la build risulta `FAILED`, ma solo dopo
`Successfully created ESP32-S3 image`: il firmware per l'aggiornamento via web
c'e' comunque, ed e' quello che serve qui sotto.

## Installarlo

**Su un badge che ha gia' Tasmota**: *Firmware Upgrade > Upgrade by file
upload*, con il binario compilato. Il badge riavvia con impostazioni,
template e file intatti. Cosi' si passa anche da una variante all'altra.

**Da zero**, la strada provata e' in due passi:

1. installa il Tasmota **ufficiale** per ESP32-S3, nella variante
   **`qio_opi`** (flash quad, PSRAM ottale: vedi
   [`../README.md`](../README.md#quale-firmware));
2. aggiornalo via web con il binario compilato, come sopra.

L'aggiornamento via web non tocca le partizioni: il filesystem resta quello
creato dall'installazione ufficiale.

Dopo l'installazione:

- `Status 2` riporta la versione `TasmoCompiler-esp32s3`;
- `I2SGain` risponde un numero invece di `{"Command":"Unknown"}`;
- nel log d'avvio, con il template e `autoexec.be` gia' a posto, compare
  `MFR: RC522 Rfid Reader detected v2.0, VersionReg 0x92`;
- in `Status 0`, `PsrMode` dice `OPI`: la PSRAM ottale e' vista.
