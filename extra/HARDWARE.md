# Hardware e pinout del badge

Riferimento per chi scrive un firmware per il badge, o deve mettere una sonda
su un pin. Vale per ESPHome, Tasmota e qualunque altra cosa.

Le fonti, in ordine di autorita':

1. [`firmware/tactility/Devices/romhack2026-badge/romhack,1.0.dts`](../firmware/tactility/Devices/romhack2026-badge/romhack,1.0.dts):
   il devicetree, cioe' l'input vero della build. Dove le fonti si
   contraddicono, vince questo.
2. [`firmware/tactility/Devices/romhack2026-badge/docs/README.md`](../firmware/tactility/Devices/romhack2026-badge/docs/README.md):
   tabella di riepilogo, comoda ma con un errore (vedi
   [in fondo](#discrepanze-fra-le-fonti)).
3. il codice: i pin dei tasti e dei LED non stanno nel devicetree, stanno nei
   sorgenti (`romhack_keypad.cpp`, `NeoPixel.cpp`).
4. [`hardware/SCHEMATIC.pdf`](../hardware/SCHEMATIC.pdf) e la BOM, per tutto
   quello che e' elettrico.

La colonna "Verificato" dice cosa e' stato confermato sul badge, con ESPHome
o con Tasmota, e non solo letto nelle fonti.

## Sistema

| | |
|---|---|
| SoC | ESP32-S3 (rev. v0.2 sull'esemplare provato) |
| Flash | 16 MB, quad SPI, 80 MHz |
| PSRAM | 8 MB **octal**, 80 MHz |
| Display | ILI9341 320x240, SPI2 |
| Radio | Wi-Fi + BLE |

Il PSRAM ottale conta quando si sceglie un binario: per Tasmota la variante
giusta e' `qio_opi` (flash quad, PSRAM ottale), vedi
[`tasmota/README.md`](tasmota/README.md).

## GPIO diretti dell'ESP32-S3

| Pin | Funzione | Fonte | Verificato |
|---|---|---|---|
| GPIO0 | tasto BOOT, che fa anche da NEXT; attivo basso | `romhack_keypad.cpp` | si' |
| GPIO3 | dati dei 22 WS2812 | `NeoPixel.cpp` | si' |
| GPIO4 | microSD CLK | dts | si' |
| GPIO5 | microSD CMD | dts | si' |
| GPIO6 | batteria, ADC1 canale 5 | dts | si' |
| GPIO7 | microSD D0 | dts | si' |
| GPIO9 | display DC | dts | si' |
| GPIO10 | I2S MCLK | dts | si' |
| GPIO11 | SPI2 MOSI | dts | si' |
| GPIO12 | SPI2 SCLK | dts | si' |
| GPIO13 | SPI2 MISO | dts | si' |
| GPIO15 | SPI2 CS0, display | dts | si' |
| GPIO16 | I2C0 SCL | dts | si' |
| GPIO17 | I2C0 SDA | dts | si' |
| GPIO21 | retroilluminazione, PWM | dts | si' |
| GPIO43 | I2S BCLK | dts | si' |
| GPIO44 | SPI2 CS1, lettore NFC | dts | si' |
| GPIO45 | I2S data out | dts | si' |
| GPIO46 | I2S word select (LRCLK) | dts | si' |

GPIO0, 3, 45 e 46 sono pin di **strapping**. Il badge li usa comunque, e
ESPHome lo segnala a ogni validazione: e' atteso.

**La batteria.** `ADC_CHANNEL_5` di ADC1 e' GPIO6. Il devicetree dichiara un
partitore con `multiplier = 4252`, cioe' tensione di cella = tensione al pin x
**4,252**, e un'attenuazione di 2,5 dB (fondo scala ~1,25 V). Altri firmware
usano un'attenuazione diversa, quindi le letture grezze non si confrontano
fra firmware: si calibra una volta con un tester.

## I2C

Bus `I2C_NUM_0`, SDA = GPIO17, SCL = GPIO16, 400 kHz.

| Indirizzo | Dispositivo |
|---|---|
| `0x58` | AW9523B, expander a 16 bit |
| `0x08` | ES8156, DAC audio |

Una scansione deve trovarli tutti e due.

## L'expander AW9523B

Tutto quello che non stava nei GPIO del SoC e' qui: otto tasti su undici, il
reset del display, il rilevamento della microSD e **tutte le alimentazioni
commutate**. Senza un driver per l'expander i LED non si accendono, il display
resta in reset e il lettore NFC non e' alimentato.

La numerazione e' **lineare**: `0..7` sono `P0.0..P0.7`, `8..15` sono
`P1.0..P1.7`. E' quella del devicetree e del driver di Tactility, ed e' la
stessa che usano qui ESPHome e lo script Berry di Tasmota.

| Pin | Numero | Funzione | Note | Verificato |
|---|---|---|---|---|
| P0.0 | 0 | tasto **B** (conferma) | attivo basso | si' |
| P0.1 | 1 | tasto **PLAY** | attivo basso | si' |
| P0.2 | 2 | tasto **DESTRA** | attivo basso | si' |
| P0.3 | 3 | tasto **GIU** | attivo basso | si' |
| P0.4 | 4 | — | non collegato | si' |
| P0.5 | 5 | tasto **SINISTRA** | attivo basso | si' |
| P0.6 | 6 | tasto **SU** | attivo basso | si' |
| P0.7 | 7 | shutdown dell'amplificatore FM8002A | uscita, **attivo basso** | si' |
| P1.0 | 8 | tasto **PREV** | attivo basso | si' |
| P1.1 | 9 | tasto **A** (indietro) | attivo basso | si' |
| P1.2 | 10 | abilitazione boost 5V | uscita | si' |
| P1.3 | 11 | microSD presente | ingresso, basso = inserita | si' |
| P1.4 | 12 | alimentazione lettore NFC | uscita, 50 ms di startup | si' |
| P1.5 | 13 | — | non usato | si' |
| P1.6 | 14 | reset del display | uscita | si' |
| P1.7 | 15 | abilitazione rail LED (MOSFET) | uscita, dipende dal boost | si' |

La mappa dei tasti e' stata misurata premendoli uno alla volta: l'OR di tutte
le maschere fa `0x036F`, esattamente i bit che il devicetree assegna a dei
tasti. NEXT non compare perche' non sta sull'expander: e' GPIO0, lo stesso
piedino di BOOT (`if (gpio0_pressed) return 0x20002;` in
`romhack_keypad.cpp`). Tenere premuto NEXT durante un reset manda quindi il
chip in bootloader, che e' anche il modo di flashare il badge.

Nel firmware originale **A e' "indietro" e B e' "conferma"**: chi li etichetta
solo A e B in una propria interfaccia rischia di invertirli.

Tre dettagli che costano tempo a chi scrive un driver:

- **il registro di configurazione e' invertito** rispetto a quasi tutti gli
  altri expander: `1` vuol dire *ingresso*, `0` *uscita*. Chi adatta codice
  per un PCF8574 si ritrova tutti i pin al contrario, senza errori;
- **P0 esce dal reset in open-drain**, e non puo' pilotare un'uscita attiva
  alta finche' non lo si passa a push-pull con il bit 4 del Global Control
  Register;
- **l'expander mantiene i registri attraverso un riavvio software** e li
  perde solo togliendo corrente. Lo dice anche un commento nel driver del
  badge. Un firmware che funziona dopo un `restart` puo' quindi non
  funzionare dopo aver staccato la batteria, se qualcuno usa l'expander prima
  che il driver lo configuri.

I registri `LEDMODE` (`0x12`/`0x13`) invece non vanno toccati: il valore di
reset e' gia' la modalita' GPIO, e il driver del badge non li scrive mai.

## Le alimentazioni

Il devicetree modella le dipendenze, e l'ordine conta:

```
boost5v         P1.2   startup 2 ms
  ├── neopixel  P1.7   MOSFET sulla striscia LED
  └── speaker   P0.7   attivo basso
rfid_power      P1.4   startup 50 ms, almeno 10 ms di spento fra due accensioni
```

Accendere il rail dei LED senza il boost 5V non fa niente. Un firmware
alternativo deve rifare quest'ordine a mano.

## Il lettore NFC

La BOM dice `U4 = CI522`, un front-end NFC di Fudan; il devicetree usa il
driver dell'**NXP MFRC522**. Hanno ragione entrambi: letto sul badge, il chip
risponde `VersionReg (0x37) = 0x92`, la firma dell'MFRC522 v2.0, e altri
cinque registri (`CommandReg 0x20`, `ComIEnReg 0x80`, `Status1Reg 0x21`,
`FIFOLevel 0x00`, `TxControl 0x80`) hanno esattamente i valori di reset del
datasheet NXP. Il Ci522 ne replica la mappa dei registri.

In pratica: va il driver MFRC522 di qualunque firmware (`rc522_spi` in
ESPHome, `USE_RC522` in Tasmota), su SPI2 con CS = GPIO44, alimentato da
P1.4. Il quarzo `Y1` da 27,12 MHz e' il suo clock.

Display e lettore **condividono SPI2**, e funziona: provato con il lettore
interrogato ogni secondo mentre il display aggiorna.

## I LED

GPIO3, **22 WS2812**, ordine colori **GRB**. Il pezzo e' un
`XL-1615RGBC-2812B-S`, un WS2812B in package 1,6 x 1,5 mm. Il dato passa per
`U3`, un `SN74AHCT1G126DCKR`: e' il traslatore di livello da 3,3 a 5 V.

Il firmware originale riserva 192 simboli RMT alla striscia, e il commento
spiega perche': con meno, la ISR di refill non ce la fa con 22 LED.

## L'audio

| | |
|---|---|
| DAC | ES8156, I2C `0x08` |
| Amplificatore | FM8002A, shutdown su P0.7 attivo basso, vive sul boost 5V |
| Jack | `J5`, PJ-320D-A, 3,5 mm |
| I2S | `I2S_NUM_0`: MCLK = 10, BCLK = 43, WS = 46, DATA_OUT = 45 |

Dallo schematico:

```
ES8156 (U5)
  ROUTP (11) ──┬── C37 22uF ──────────────► J5 pin 2   (cuffia, destra)
               └── C44 390nF ─┬─ R33 20k ─► FM8002A +IN
                              └─ R34 20k ─► FM8002A -IN
  LOUTP (15) ───── C40 22uF ──────────────► J5 pin 4   (cuffia, sinistra)

  J5 pin 1 e pin 3          a GND
  ROUTN (12), LOUTN (14)    non collegati
  HPCOM (10)                non collegato

FM8002A (U6)
  SHUTDOWN ◄── P0.7 dell'expander, attivo basso
  VO1 / VO2 ──► l'altoparlante
```

Conseguenze:

- **l'altoparlante e' mono, e prende solo il canale destro**: un file stereo
  perde il sinistro in altoparlante;
- **il jack non passa dall'amplificatore**: prende le uscite di linea del DAC
  direttamente, con due condensatori da 22 uF. Lo stato di P0.7 non conta per
  le cuffie;
- **in cuffia il livello e' quello di linea**, senza amplificatore per cuffia,
  e i 22 uF in serie fanno un passa-alto: taglio a ~452 Hz con auricolari da
  16 ohm, ~226 Hz con 32 ohm, ~29 Hz con 250 ohm.

### Le cuffie

**Con cuffie con microfono** (spinotto a quattro poli) **in cuffia non si
sente niente**, a qualunque volume, mentre l'altoparlante funziona. Non e' un
problema di firmware: succede uguale con ESPHome e con Tasmota.

Misurato con un tester, badge spento, massa presa sulla carcassa della USB-C:

| | Senza spinotto | Con le cuffie inserite |
|---|---|---|
| piazzola esterna di `J5` (vicino all'imbocco) ↔ massa | ~500 kohm che scendono di continuo: dietro c'e' un condensatore, e' un'uscita audio | ~1,25 kohm |
| piazzola centrale ↔ massa | ~0 ohm: e' massa | — |
| piazzola interna ↔ massa | aperta | ~1,27 kohm |
| piazzola interna ↔ esterna | — | 182 ohm |

Nessun corto a massa. Ma i due canali si vedono fra loro attraverso i due
padiglioni in serie (182 ohm), e verso massa passano per ~1,1 kohm in piu':
il valore tipico della capsula microfonica. Cioe' **il ritorno comune dei
padiglioni non tocca la massa del badge**, e arriva a massa solo attraverso il
microfono. Con il ritorno sospeso le cuffie sentono la **differenza fra
sinistro e destro**; il badge suona in mono, lo stesso segnale sui due
canali, e la differenza e' zero.

Confermato dal software: con il codec che silenzia **un solo canale**
(registro `0x13` dell'ES8156, bit 1 o bit 2) le stesse cuffie suonano forte;
con i due canali attivi, niente.

Quindi:

- con cuffie **senza** microfono (spinotto a tre poli) dovrebbe funzionare,
  ma non e' stato provato;
- con cuffie con microfono, un rimedio software possibile e' silenziare il
  canale **sinistro** del codec: le cuffie suonano, e l'altoparlante, che
  prende il destro, resta acceso. Quale dei due bit sia il sinistro non e'
  ancora stato verificato.

Lo schematico mette a massa due poli del jack (1 e 3), che e' proprio
l'accorgimento per accettare le cuffie con microfono. Sul pezzo montato
evidentemente non funziona: il sospetto e' un'impronta che numera i piedini in
modo diverso dal componente.

### Il badge non ha microfono

L'ES8156 e' solo DAC, senza ADC; il nodo I2S del devicetree ha `pin-data-out`
e nessun `pin-data-in`; nella BOM non c'e' nessuna capsula. Che Tactility
mostri una sezione "Microphone" nelle impostazioni non cambia niente: la
mostra solo se il codec dichiara un ingresso.

## microSD

`SDMMC_HOST_SLOT_1`, **1 bit**: CLK = 4, CMD = 5, D0 = 7. Card detect su P1.3
dell'expander, basso = inserita. Il devicetree chiede i pull-up.

## Display

| | |
|---|---|
| Controller | ILI9341, 320x240 |
| Bus | SPI2: MOSI = 11, MISO = 13, SCLK = 12, CS = 15 |
| DC | GPIO9 |
| Reset | P1.6 dell'expander, non un GPIO del SoC |
| Retroilluminazione | GPIO21, PWM ~30 kHz |
| Orientamento | `swap-xy`, `mirror-x`, `mirror-y`, `bgr-order`: MADCTL `0xE8` |
| Clock | 60 MHz richiesti dal devicetree, non ottenibili (vedi sotto) |

## Gli altri componenti, dalla BOM

| Designatore | Pezzo | Cosa fa |
|---|---|---|
| `U1` | modulo ESP32-S3 | Wi-Fi + BLE |
| `U2` | AW9523 | expander, I2C `0x58` |
| `U3` | SN74AHCT1G126DCKR | traslatore di livello per i LED |
| `U4` | CI522 | front-end NFC, compatibile MFRC522 |
| `U5` | ES8156 | DAC audio, I2C `0x08` |
| `U6` | FM8002A | amplificatore dell'altoparlante |
| `U7` | TP4056 | caricabatteria litio |
| `U8` | USBLC6-2SC6 | protezione ESD sulla USB |
| `U9` | AP2112K-3.3 | LDO 3,3 V |
| `U10` | TPS61023 | boost: il rail 5 V acceso da P1.2 |
| `Q2`..`Q5` | AO3401A | MOSFET P che commutano i rail |
| `Y1` | quarzo 27,12 MHz | clock del front-end NFC |
| `J3`, `J4` | U.FL | due connettori per antenna esterna |
| `J5` | PJ-320D-A | jack cuffie 3,5 mm |
| `J7` | USB Type-C | alimentazione e dati |
| `SD1` | micro SD | lettore |
| `FPC1` | connettore a 50 vie | il display |

I connettori U.FL sono due, ma l'ESP32-S3 ha una sola uscita d'antenna: dove
vada il secondo e' una domanda ancora aperta, da risolvere sullo schematico.

## Discrepanze fra le fonti

**1. Il word select dell'I2S.** La tabella del board dice `WS = 44`, il
devicetree `GPIO46`. Vince il devicetree: **GPIO44 e' il chip select del
lettore NFC**, sullo stesso SPI del display.

**2. Il clock del display.** La tabella dice "SPI2 @ 80 MHz", il devicetree
`pixel-clock-hz = 60000000`. Lo SPI dell'ESP32-S3 divide 80 MHz per un intero,
quindi 60 MHz non e' ottenibile: IDF arrotonda in silenzio, ESPHome lo dice
("closest is 80MHz"). Sul badge funzionano sia 80 MHz (ESPHome) sia 40 MHz
(Tasmota).

**3. Il master clock dell'I2S.** GPIO10 c'e' nel devicetree e manca nella
tabella. Senza MCLK l'ES8156 non ha il suo riferimento.
