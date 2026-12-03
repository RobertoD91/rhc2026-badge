# Extra per il badge

Usi alternativi del badge, per quando il camp è finito.

## ESPHome e Tasmota

ESPHome e Tasmota sono due firmware molto usati per i dispositivi domotici.

- **Tasmota** ha un approccio "monolitico": il firmware contiene già tutti i
  driver, e quali usare si sceglie a runtime, di solito con un template. Per
  questo badge non è l'ideale: alcuni componenti non sono supportati e
  servono una build su misura e qualche script.
- **ESPHome** fa il contrario: si compila un firmware specifico per il proprio
  hardware. Conviene usare l'immagine Docker ufficiale, che espone una
  dashboard web da cui si può anche flashare il badge direttamente dal browser.

Sono stati provati entrambi sul badge. Se non hai preferenze, parti da ESPHome.

| | [ESPHome](esphome/) | [Tasmota](tasmota/) |
|---|---|---|
| Configurazione | file YAML, si ricompila a ogni modifica | dalla console web, al volo |
| Display, LED, tasti, microSD, batteria | sì | sì |
| Lettore NFC | sì, legge l'UID dei tag | rilevato, lettura dei tag non ancora provata |
| Altoparlante | sì | sì |
| Cuffie | vedi [HARDWARE.md](HARDWARE.md#cuffie) | vedi [HARDWARE.md](HARDWARE.md#cuffie) |

Pinout e note sull'hardware, valide per qualsiasi firmware:
[HARDWARE.md](HARDWARE.md).

## Prima di flashare: fai un backup

Entrambi **sovrascrivono tutto il firmware del badge**, compresi la chiave del
firmware originale e il tuo badge-id. Fai prima un dump completo della flash,
ad esempio con:

```bash
esptool read-flash 0x0 0x1000000 backup-badge.bin
```

Per tornare indietro:

```bash
# il tuo badge esattamente com'era, chiave e badge-id compresi
esptool write-flash 0x0 backup-badge.bin

# oppure il firmware ufficiale, anche lui un'immagine da 16 MiB
curl -O https://badge.romhack.io/firmware/firmware.bin
esptool write-flash 0x0 firmware.bin
```
