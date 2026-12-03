# ESPHome sul badge RomHack Camp 2026

[`romhack-badge.yaml`](romhack-badge.yaml) e' una configurazione ESPHome
completa per il badge: display, 22 LED, tutti i tasti, batteria, microSD,
lettore NFC, audio e le quattro alimentazioni commutate, tutto esposto a Home
Assistant.

**Provata sul badge con ESPHome 2026.11.1.** Serve **ESPHome 2026.9.0 o
successivo** (`min_version` nel YAML), per la cifratura degli aggiornamenti
OTA.

```bash
cp secrets.yaml.example secrets.yaml   # rete Wi-Fi e una chiave API tua
esphome config romhack-badge.yaml      # valida, non flasha
esphome run romhack-badge.yaml         # compila e flasha (la prima volta via USB)
```

**Prima di flashare fai un backup completo della flash**: ESPHome sovrascrive
tutto, compresi la chiave del firmware originale e il badge-id. Comandi e
istruzioni per tornare indietro in [`../README.md`](../README.md#prima-di-flashare-fai-un-backup).

## Cosa funziona

| Blocco | Stato | In Home Assistant |
|---|---|---|
| Display ILI9341 | provato | — (sul display una pagina d'esempio: titolo, batteria, tasto A) |
| Retroilluminazione | provata | luce *Retroilluminazione*, regolabile |
| 22 LED WS2812 | provati | luce *LED*, con effetti |
| Tasti (8 sull'expander + NEXT) | provati | un sensore binario per tasto |
| Batteria | provata | *Tensione batteria*, *Carica batteria* |
| microSD | provata, lettura e scrittura | *MicroSD inserita* |
| Lettore NFC | provato: legge l'UID dei tag | *Ultimo tag NFC* |
| Altoparlante | provato | media player *Altoparlante*, bottone *Prova altoparlante* |
| Cuffie | mute con cuffie a microfono | bottone *Prova cuffie*; vedi [HARDWARE.md](../HARDWARE.md#le-cuffie) |
| Alimentazioni | provate | interruttori *Boost 5V*, *Alimentazione LED*, *Amplificatore*, *Alimentazione RFID* |

Il badge non ha microfono: vedi [HARDWARE.md](../HARDWARE.md#il-badge-non-ha-microfono).

`esphome config` lascia alcuni avvisi, tutti attesi:

- *"GPIOx is a strapping pin"* su GPIO0, 3, 45 e 46: e' come e' cablato il
  badge (BOOT, dati dei LED, I2S), e il firmware originale fa lo stesso;
- *"Pin is not an internal GPIO, falling back to polling mode"* sui tasti:
  l'expander non porta una linea di interrupt, quindi i tasti si leggono
  interrogandolo via I2C. Anche il firmware originale fa polling, con 50 ms
  di debounce;
- *"WiFi AP is configured but neither captive_portal nor web_server"*: l'AP
  di fallback c'e', ma senza portale non serve a configurare il Wi-Fi. Se lo
  vuoi, aggiungi `captive_portal:`;
- avvisi `register_action(...) is missing the synchronous= parameter`: vengono
  dal componente esterno della microSD, non da questa configurazione.

## Le parti che richiedono attenzione

### L'expander AW9523B, da un componente esterno

L'AW9523B non e' nel core di ESPHome: serve un
[componente della comunita'](https://github.com/jenscski/esphome-components),
dichiarato in testa al YAML. Ed e' il pezzo da cui dipende quasi tutto: otto
tasti, il reset del display, il rilevamento della microSD e le quattro
alimentazioni. Se quel repository si rompe con una versione futura di
ESPHome, resta in piedi meno di meta' della configurazione. Richiesta
ufficiale ancora aperta:
[esphome/feature-requests#2263](https://github.com/esphome/feature-requests/issues/2263).

La numerazione dei pin e' `0..7 = P0.0..P0.7`, `8..15 = P1.0..P1.7`, la stessa
del devicetree del badge.

### Le alimentazioni, nell'ordine giusto

Il devicetree dichiara che il rail dei LED e l'amplificatore dipendono dal
boost 5V. ESPHome non ha questo concetto, quindi il YAML li accende a mano:
gli interruttori hanno `restore_mode: ALWAYS_ON`, e un `on_boot` a priorita'
600 li riaccende nell'ordine giusto, boost prima e rail LED dopo.

Il punto delicato e' il **reset del display**, su P1.6 dell'expander: il
display si inizializza presto, e dipende dal fatto che il componente `aw9523`
sia gia' su. Se il display resta nero, nell'ordine:

1. commenta `reset_pin` nel blocco `display`: l'ILI9341 ha un reset interno
   all'accensione, e spesso basta;
2. se ancora niente, abbassa `data_rate` a `40MHz`;
3. controlla che la scansione I2C del log d'avvio trovi `0x58` e `0x08`: se
   no, il problema e' l'I2C, non il display.

### La microSD: componenti IDF da rimettere

Le versioni recenti di ESPHome **escludono dal build i componenti di ESP-IDF
che non usano** (`DEFAULT_EXCLUDED_IDF_COMPONENTS` in
`esphome/components/esp32/__init__.py`), e fra questi ci sono proprio quelli
della SD. Senza, la compilazione si ferma con
`fatal error: esp_vfs_fat.h: No such file or directory`, e poi con
`'CONFIG_SPIFFS_OBJ_NAME_LEN' was not declared`. Il YAML li rimette:

```yaml
esp32:
  framework:
    type: esp-idf
    advanced:
      include_builtin_idf_components:
        - fatfs
        - sdmmc
        - esp_driver_sdmmc
        - spiffs          # il componente SD usa una macro di SPIFFS
      disable_fatfs: false
```

Se in futuro si ferma ancora: prendi il nome che il compilatore dice
mancante, cerca quale componente IDF lo definisce, e controlla se e' in quella
lista di esclusi.

### Il lettore NFC: il rail va tenuto acceso

Il firmware originale alimenta il lettore (P1.4) solo mentre scansiona.
`rc522_spi` invece lo interroga di continuo, quindi qui *Alimentazione RFID*
e' `ALWAYS_ON`, e l'`on_boot` gli da' i 50 ms di avvio che il devicetree
prescrive. Con il rail spento il log mostra
`Communication with the MFRC522 might be down` a ripetizione, inframmezzato da
un `Device online` che inganna: quel controllo legge solo un bit a zero, e un
chip non alimentato legge zero.

Costa batteria: se l'NFC non ti serve, rimetti `ALWAYS_OFF` e commenta
`rc522_spi`.

`rc522_spi` legge l'**UID** del tag, non i record NDEF. Provato con un
NTAG215 (UID a 7 byte, quindi anche l'anticollisione in cascata) emulato da
un Flipper Zero: utile per provare il lettore senza i tag del camp.

In fondo al YAML c'e' un blocco **di diagnostica**, commentato: un
`spi_device` grezzo e un bottone che leggono il `VersionReg` del chip e fanno
un test di scrittura e rilettura su un registro innocuo. Risponde alla
domanda "il chip parla sul bus?", che `rc522_spi` non sa dire. Per usarlo va
commentato `rc522_spi`: due componenti non possono possedere lo stesso chip
select. Sul badge risponde `0x92`, cioe' MFRC522 v2.0.

Display e lettore condividono SPI2 (CS = GPIO15 e GPIO44), e funziona: display
e tasti restano normali con il lettore interrogato ogni secondo.

### L'audio

Il codec ES8156 e' nel core di ESPHome (`audio_dac`, indirizzo `0x08`). Il
`media_player` vuole due speaker sorgente, musica e annunci, sommati da un
`mixer`: e' il motivo del blocco `platform: mixer`, che a prima vista sembra
di troppo.

L'amplificatore ha lo spegnimento su P0.7, **attivo basso**, e parte spento:
lo accende l'`on_play` del media player e lo rispegne due secondi dopo
l'`on_idle`. Se non senti niente, controlla prima quell'interruttore.

I due bottoni *Prova altoparlante* e *Prova cuffie* suonano una scala di do
maggiore su due ottave con `rtttl`, sintetizzata a bordo, senza file:

| Cosa senti | Dove guardare |
|---|---|
| la scala, pulita | tutto a posto |
| note stonate, troppo gravi o acute | sample rate o clock I2S |
| fruscio, ma non le note | l'MCLK su GPIO10 |
| niente dall'altoparlante | amplificatore (P0.7) o boost 5V |

L'altoparlante e' mono e prende solo il canale **destro**. Le cuffie escono
dalle uscite di linea del DAC senza passare dall'amplificatore, e **con cuffie
con microfono restano mute**: e' un limite del jack, misurato e spiegato in
[HARDWARE.md](../HARDWARE.md#le-cuffie), con un possibile rimedio software
non ancora provato.

### La cifratura

L'API nativa e' cifrata con la chiave `badge_romhack2026__encryption_key` di
`secrets.yaml`. Generane una tua con il comando scritto in
[`secrets.yaml.example`](secrets.yaml.example).

Anche gli aggiornamenti OTA sono cifrati: il blocco `ota: encryption:` e'
**vuoto di proposito** e riusa la chiave dell'API, una sola per dispositivo.
Non ci va una stringa, perche' e' un blocco, ed ESPHome rifiuta una chiave OTA
diversa da quella dell'API. Gli aggiornamenti OTA cifrati non sono ancora
stati provati sul badge.

### Il livello di log

Il YAML sta a `INFO`, non a `DEBUG`: con i tasti in polling, il display e il
lettore NFC interrogato ogni secondo, a `DEBUG` il log scorre troppo per
leggerlo. Le righe `ESP_LOGI` delle lambda si vedono comunque.

In ESPHome `level` e' un **tetto**: quello che sta sopra non viene nemmeno
compilato. Per il debug di un componente va alzato il globale e zittiti gli
altri:

```yaml
logger:
  level: DEBUG
  logs:
    rc522: DEBUG
    binary_sensor: WARN
    sensor: WARN
    display: WARN
```

## Pinout e hardware

In [`../HARDWARE.md`](../HARDWARE.md), con la fonte di ogni pin e le tre
discrepanze fra devicetree e tabella del board che hanno deciso alcune righe
di questo YAML (word select dell'I2S su GPIO46, clock del display, MCLK su
GPIO10).
