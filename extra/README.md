# Extra: ESPHome e Tasmota sul badge

Due firmware alternativi per il badge del RomHack Camp 2026, per chi vuole
usarlo dopo il camp come scheda di sviluppo o come dispositivo di domotica.
Sono entrambi **provati sul badge**, non solo compilati.

| | [ESPHome](esphome/) | [Tasmota](tasmota/) |
|---|---|---|
| Si configura | con un file YAML, e si ricompila a ogni modifica | dalla consolle web, a caldo |
| Si integra con | Home Assistant (API nativa) | Home Assistant, MQTT, HTTP |
| Cosa serve | ESPHome 2026.9 o successivo | un firmware da compilare con TasmoCompiler (configurazione in `tasmota/build/`) e tre script Berry |
| Display | una pagina d'esempio, disegnata da una lambda nel YAML | schermata di stato pronta, in testo o in grafica (LVGL) |
| LED, tasti, microSD, batteria | si' | si' |
| Lettore NFC | si', legge l'UID | rilevato; lettura dei tag da provare |
| Altoparlante | si' | si' |
| Cuffie | vedi [HARDWARE.md](HARDWARE.md#le-cuffie) | vedi [HARDWARE.md](HARDWARE.md#le-cuffie) |

Scegli ESPHome se usi gia' Home Assistant e ti va bene ricompilare. Scegli
Tasmota se vuoi cambiare le cose dalla consolle senza ricompilare niente.

## Prima di flashare: fai un backup

Entrambi **sovrascrivono tutto il firmware del badge**: tabella delle
partizioni, NVS e filesystem. In concreto si perdono:

- la chiave in `tt_secure/key`, che serve al firmware originale per leggere
  le password Wi-Fi salvate;
- `tagquest.properties`, cioe' il badge-id e il nickname della classifica;
- Retro-Go e gli emulatori;
- musica, mappa, agenda e gli altri file della partizione `data`.

Fai un dump completo della flash prima, e tienilo:

```bash
esptool read-flash 0x0 0x1000000 backup-badge.bin
```

Per tornare indietro:

```bash
# il tuo badge esattamente com'era, chiave e badge-id compresi
esptool write-flash 0x0 backup-badge.bin

# oppure il firmware ufficiale, anch'esso un'immagine da 16 MiB
curl -O https://badge.romhack.io/firmware/firmware.bin
esptool write-flash 0x0 firmware.bin
```

## Cosa c'e' qui

| | |
|---|---|
| [`HARDWARE.md`](HARDWARE.md) | pinout completo, expander, alimentazioni, audio, discrepanze fra le fonti. Vale per qualunque firmware |
| [`esphome/`](esphome/) | configurazione ESPHome e la sua guida |
| [`tasmota/`](tasmota/) | template, script Berry, descrittore del display, build su misura e la guida |
