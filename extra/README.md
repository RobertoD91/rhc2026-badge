# Extra per il badge

Usi alternativi del badge

## ESPHome e Tasmota
ESPHome e Tasmota sono due firmware molto utilizzati per gli attuatori domotici.
- Tasmota ha un approccio "monolitico": vengono inseriti tutti i driver e vengono selezionali a runtime, solitamente specificando un template da usare. Non è particolarmente indicato per questo badge, poiché alcuni componenti non sono nativamente supportati e richiedono una configurazione esotica.
- ESPHome ha l'approccio opposto: viene compilato un firmware specifico per ogni esigenza, si consiglia di compilare usando l'immagine docker ufficiale, verrà esposto un webserver che consentirà anche il flash via webusb.

Entrambi sono entrambi provati sul badge.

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


## Prima di flashare: fai un backup

Entrambi **sovrascrivono tutto il firmware del badge**

Fai prima un dump completo della flash. Ad esempio con:

```bash
esptool read-flash 0x0 0x1000000 backup-badge.bin
```

Restore:

```bash
# il tuo badge esattamente com'era, chiave e badge-id compresi
esptool write-flash 0x0 backup-badge.bin

# oppure il firmware ufficiale, anch'esso un'immagine da 16 MiB
curl -O https://badge.romhack.io/firmware/firmware.bin
esptool write-flash 0x0 firmware.bin
```
