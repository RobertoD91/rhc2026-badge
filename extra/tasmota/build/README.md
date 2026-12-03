# Compilare Tasmota per il badge

Il Tasmota ufficiale non ha né l'audio I2S né il lettore NFC, quindi va
compilato con [TasmoCompiler](https://github.com/benzino77/tasmocompiler).
Qui ci sono due configurazioni pronte:

- [`tasmocompiler-payload-lvgl.json`](tasmocompiler-payload-lvgl.json): con la
  grafica LVGL, **consigliata** (circa 2,3 MB);
- [`tasmocompiler-payload.json`](tasmocompiler-payload.json): senza LVGL, più
  leggera (circa 1,7 MB).

Le due sono uguali, a parte LVGL: audio, NFC, display, Berry e microSD ci sono
in entrambe, mentre webcam, Matter, Zigbee e BLE sono stati tolti per fare
spazio. Sono state provate tutte e due sul badge.

`user_config_override.h` e `platformio_override.ini` sono gli stessi parametri
per chi compila direttamente con PlatformIO.

## Come si compila

```bash
docker run -d --name tasmocompiler -p 3000:3000 benzino77/tasmocompiler
curl http://localhost:3000/api/v1/clonerepo
curl -X POST -H 'Content-Type: application/json' \
     --data-binary @tasmocompiler-payload-lvgl.json \
     http://localhost:3000/api/v1/compile
```

Il firmware si scarica da `http://localhost:3000/download/tasmota32s3.bin`.

Due trappole:

- **tieni aperta la pagina web di TasmoCompiler** mentre lanci la
  compilazione: il server manda l'output al browser, e se non c'è nessuno
  collegato il processo va in crash;
- **usa il JSON, non l'interfaccia web**: TasmoCompiler imposta l'ESP32-S3 con
  la PSRAM quad, mentre il badge l'ha ottale, e dall'interfaccia non si può
  cambiare. Il JSON forza la board giusta, `esp32s3-qio_opi`.

Se alla fine la build risulta `FAILED` per il download del *safeboot*, non è
un problema: manca solo l'immagine per la scrittura via cavo, il firmware per
l'aggiornamento via web c'è lo stesso.

## Come si installa

Dalla pagina web di Tasmota, *Firmware Upgrade > Upgrade by file upload*. Le
impostazioni e i file restano. Su un badge da zero, installa prima il Tasmota
ufficiale nella variante `qio_opi` e poi aggiornalo così.

Per controllare che sia andato tutto bene: `Status 2` mostra
`TasmoCompiler-esp32s3`, e `I2SGain` risponde con un numero invece di
`Unknown`.
