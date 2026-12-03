# Hardware del badge

Pinout e note utili per chi vuole scrivere un firmware per il badge. Le fonti
sono il devicetree
([`romhack,1.0.dts`](../firmware/tactility/Devices/romhack2026-badge/romhack,1.0.dts)),
lo [schematico](../hardware/SCHEMATIC.pdf) e il codice del firmware. Dove la
[tabella del board](../firmware/tactility/Devices/romhack2026-badge/docs/README.md)
non è d'accordo, ha ragione il devicetree (vedi [in fondo](#discrepanze)).

Tutto quello che segue è stato verificato sul badge, con ESPHome o con Tasmota.

## Sistema

ESP32-S3 con 16 MB di flash quad SPI e 8 MB di PSRAM **ottale** (per Tasmota
serve quindi la variante `qio_opi`). Display ILI9341 320x240 su SPI.

## GPIO

| Pin | Funzione |
|---|---|
| GPIO0 | tasto BOOT, che fa anche da NEXT |
| GPIO3 | 22 LED WS2812 (ordine GRB) |
| GPIO4 / 5 / 7 | microSD CLK / CMD / D0 (SDMMC a 1 bit) |
| GPIO6 | batteria, ADC1 canale 5 |
| GPIO9 | display DC |
| GPIO10 | I2S MCLK |
| GPIO11 / 12 / 13 | SPI2 MOSI / SCLK / MISO |
| GPIO15 | SPI2 CS, display |
| GPIO16 / 17 | I2C SCL / SDA |
| GPIO21 | retroilluminazione, PWM |
| GPIO43 | I2S BCLK |
| GPIO44 | SPI2 CS, lettore NFC |
| GPIO45 | I2S data out |
| GPIO46 | I2S word select |

Sul bus I2C ci sono l'expander AW9523B (`0x58`) e il DAC audio ES8156
(`0x08`).

GPIO0, 3, 45 e 46 sono pin di strapping: il badge li usa comunque, e ESPHome
lo fa notare a ogni compilazione.

La batteria passa da un partitore: tensione della cella = tensione al pin x
4,252.

## L'expander AW9523B

Qui c'è quasi tutto quello che non sta sui GPIO: otto tasti, il reset del
display, il rilevamento della microSD e tutte le alimentazioni. Senza un
driver per l'expander i LED non si accendono, il display resta in reset e il
lettore NFC non è alimentato.

I pin sono numerati `0..15`: `0..7` sono P0.0..P0.7, `8..15` sono P1.0..P1.7.

| Pin | Funzione |
|---|---|
| 0 | tasto B (conferma) |
| 1 | tasto PLAY |
| 2 | tasto DESTRA |
| 3 | tasto GIÙ |
| 5 | tasto SINISTRA |
| 6 | tasto SU |
| 7 | spegnimento dell'amplificatore (attivo basso) |
| 8 | tasto PREV |
| 9 | tasto A (indietro) |
| 10 | boost 5V |
| 11 | microSD inserita (bassa = inserita) |
| 12 | alimentazione lettore NFC (50 ms per partire) |
| 14 | reset del display |
| 15 | alimentazione dei LED (serve il boost acceso) |

I tasti sono attivi bassi. I pin 4 e 13 non sono collegati.

Tre cose che fanno perdere tempo a chi scrive un driver:

- nel registro di configurazione `1` vuol dire **ingresso**, al contrario di
  quasi tutti gli altri expander;
- P0 parte in open-drain: per pilotare un'uscita va messo in push-pull (bit 4
  del registro `0x11`);
- l'expander **mantiene i registri dopo un riavvio software** e li perde solo
  togliendo corrente. Un firmware può quindi funzionare dopo un `restart` e
  non dopo aver staccato la batteria.

L'ordine delle alimentazioni conta: prima il boost 5V, poi il rail dei LED e
l'amplificatore, che ne dipendono.

## Lettore NFC

La BOM dice Ci522, ma il chip si comporta in tutto e per tutto come un NXP
MFRC522 v2.0 (`VersionReg = 0x92`). Va bene qualsiasi driver MFRC522, su SPI2
con CS su GPIO44, alimentato dal pin 12 dell'expander. Condivide il bus con il
display senza problemi.

## Audio

Il DAC ES8156 manda l'uscita destra all'amplificatore dell'altoparlante e
tutte e due le uscite al jack, direttamente, senza amplificatore per cuffie.
Quindi:

- l'altoparlante è mono e suona **solo il canale destro**;
- in cuffia si sente il livello di linea, e i condensatori da 22 uF tagliano
  un po' di bassi.

Il badge non ha microfono.

### Cuffie

Con le **cuffie con microfono** (spinotto a quattro poli) in cuffia non si
sente niente, con qualsiasi firmware.

Misurando il jack con il tester, con le cuffie inserite, il ritorno comune
delle cuffie non tocca la massa del badge: ci arriva solo passando per il
microfono (~1,2 kohm). Così le cuffie sentono la differenza fra canale
sinistro e destro, e visto che il badge suona in mono quella differenza è
zero. Infatti silenziando un solo canale nel codec, le stesse cuffie suonano
forte.

Con cuffie senza microfono dovrebbe funzionare, ma non è stato provato. Un
rimedio software possibile è silenziare il canale sinistro, così
l'altoparlante continua a funzionare.

## Discrepanze

Fra il devicetree e la tabella del board ci sono tre differenze:

- **word select dell'I2S**: la tabella dice GPIO44, ma quello è il CS del
  lettore NFC. È GPIO46;
- **clock del display**: il devicetree chiede 60 MHz, che l'ESP32-S3 non può
  generare. Funzionano 80 MHz (ESPHome) e 40 MHz (Tasmota);
- **MCLK dell'I2S**: GPIO10 manca nella tabella, ma serve.
