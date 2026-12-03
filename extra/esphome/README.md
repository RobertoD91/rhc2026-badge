# ESPHome sul badge

[`romhack-badge.yaml`](romhack-badge.yaml) è una configurazione ESPHome
completa: display, LED, tasti, batteria, microSD, lettore NFC e altoparlante,
tutto visibile in Home Assistant. Provata sul badge con ESPHome 2026.11.1;
serve almeno la 2026.9.

Prima di flashare, **fai un backup**: vedi [`../README.md`](../README.md).

## Come si compila

Copia `secrets.yaml.example` in `secrets.yaml` e mettici la tua rete Wi-Fi e
una chiave API generata da te (il comando è nel file).

Il modo più comodo è la dashboard di ESPHome in Docker:

```bash
docker run --rm -p 6052:6052 -v "$PWD":/config ghcr.io/esphome/esphome dashboard /config
```

Poi apri `http://localhost:6052` con Chrome o Edge: da *Install* puoi
flashare il badge collegato via USB direttamente dal browser. Le volte dopo
si aggiorna via Wi-Fi.

Da riga di comando:

```bash
docker run --rm -it -v "$PWD":/config --device /dev/ttyACM0 \
  ghcr.io/esphome/esphome run romhack-badge.yaml
```

## Cosa c'è in Home Assistant

- luci *LED* (con qualche effetto) e *Retroilluminazione*;
- un sensore per ogni tasto, *MicroSD inserita*, *Tensione batteria*,
  *Carica batteria*;
- *Ultimo tag NFC*, con l'UID dell'ultimo tag letto;
- il media player *Altoparlante* e due bottoni, *Prova altoparlante* e *Prova
  cuffie*, che suonano una scala;
- gli interruttori delle alimentazioni: *Boost 5V*, *Alimentazione LED*,
  *Amplificatore*, *Alimentazione RFID*.

Sul display c'è una pagina d'esempio, da cambiare a piacere nella lambda del
blocco `display`.

## Cose da sapere

**L'expander AW9523B non è nel core di ESPHome.** Viene da un
[componente della comunità](https://github.com/jenscski/esphome-components),
ed è quello da cui dipendono tasti, alimentazioni e reset del display.
C'è una [richiesta aperta](https://github.com/esphome/feature-requests/issues/2263)
per averlo ufficiale.

**Le alimentazioni si accendono all'avvio, in ordine**: prima il boost 5V, poi
LED e lettore NFC. Se il display resta nero, prova a commentare `reset_pin`
nel blocco `display` o ad abbassare `data_rate` a `40MHz`.

**La microSD** ha bisogno di alcuni componenti di ESP-IDF che ESPHome di solito
esclude: sono già rimessi nel blocco `esp32:` del YAML (`fatfs`, `sdmmc`,
`esp_driver_sdmmc` e `spiffs`).

**Il lettore NFC** resta sempre alimentato, perché `rc522_spi` lo interroga di
continuo. Legge l'UID dei tag, non i dati NDEF. Se non ti serve, metti
`ALWAYS_OFF` su `sw_rfid`, commenta `rc522_spi` e risparmi batteria. In fondo
al YAML c'è un blocco di diagnostica, commentato, che legge i registri del
chip: utile se il lettore non risponde.

**L'audio**: l'amplificatore si accende da solo quando suona qualcosa.
L'altoparlante è mono e prende solo il canale destro. Con le cuffie con
microfono non si sente niente: è un limite del jack, spiegato in
[HARDWARE.md](../HARDWARE.md#cuffie).

**Gli aggiornamenti OTA** sono cifrati con la stessa chiave dell'API: per
questo `ota: encryption:` è vuoto. Non sono ancora stati provati sul badge.

**Il log** è a livello `INFO`, perché a `DEBUG` scorre troppo veloce per
leggerlo. Se ti serve il debug di un componente, alza il livello globale e
abbassa gli altri nel blocco `logger`.

A ogni compilazione ESPHome mostra qualche avviso (pin di strapping, tasti in
polling, l'AP di fallback senza `captive_portal`): sono normali.
