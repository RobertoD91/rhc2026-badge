# ESPHome sul badge RomHack Camp 2026

`romhack-badge.yaml` e' una configurazione ESPHome completa per il badge:
display, 22 LED, tutti i tasti, batteria, audio e le quattro alimentazioni
commutate.

**Validata con `esphome config` su ESPHome 2026.6.5** (esce 0), e **provata sul
badge** su ESPHome 2026.11.1: display, tasti e LED funzionano. Quello che segue
separa cosa e' verificato sull'hardware da cosa no.

```bash
cp secrets.yaml.example secrets.yaml   # e metti la tua rete
esphome config romhack-badge.yaml      # valida, non flasha
esphome run romhack-badge.yaml         # compila e flasha
```

---

## Prima di flashare: leggi questo

**Installare ESPHome cancella il badge.** Riscrive l'intera flash: partition
table, bootloader, NVS e le due partizioni FAT. In concreto perdi:

- la chiave in `tt_secure/key`, e con essa la possibilita' di decifrare le
  password WiFi salvate (il resto del repository spiega perche');
- `tagquest.properties`, cioe' il tuo badge-id e il nickname della classifica;
- Retro-Go e gli emulatori, che vivono in tre partizioni app separate;
- musica, mappa, agenda e il WAD di Doom nella partizione `data`.

**Fai un dump completo prima**, e tienilo:

```bash
esptool read-flash 0x0 0x1000000 backup-pre-esphome.bin
```

Per tornare indietro hai due strade, entrambe complete:

```bash
# il tuo badge esattamente come era
esptool write-flash 0x0 backup-pre-esphome.bin

# oppure il firmware ufficiale, che e' anch'esso un'immagine da 16 MiB
curl -O https://badge.romhack.io/firmware/firmware.bin
esptool write-flash 0x0 firmware.bin
```

In questo repository ci sono gia' tre dump validi (`dump1.bin`,
`dump1b.bin`, `dump2-post-avvio-app.bin`), quindi il ritorno e' garantito.
Nota che riscrivere un dump rimette anche la vecchia `tt_secure/key`, quindi i
file cifrati tornano decifrabili: e' un ripristino, non una ri-inizializzazione.

---

## Cosa funziona, e con quanta fiducia

| Blocco | Stato | Note |
|---|---|---|
| ESP32-S3, PSRAM octal 80 MHz | **provato** | |
| Display ILI9341 | **provato** | funziona, reset sull'expander incluso |
| 22 LED WS2812 | **provato** | si accendono e rispondono ai comandi |
| Tasti (8 + NEXT) | **provato** | tutti rispondono |
| SPI2 condiviso display + NFC | **provato** | display e tasti continuano a funzionare con `rc522_spi` attivo |
| Retroilluminazione PWM | alta | GPIO21, 30 kHz come il devicetree |
| Batteria | media | ADC1\_CH5 = GPIO6, moltiplicatore 4.252 dal devicetree |
| Alimentazioni commutate | alta | i quattro rail sull'expander |
| MicroSD presente (card detect) | alta | P1.3, attivo basso |
| MicroSD lettura/scrittura | **provato** | serviva `spiffs` fra i componenti IDF: vedi sotto |
| Lettore NFC: risponde sullo SPI | **provato** | `VersionReg = 0x92`, loopback OK: vedi sotto |
| Lettore NFC: `rc522_spi` gira pulito | **provato** | nessun errore nel log, cioe' il polling va a buon fine |
| Lettore NFC: legge un tag | **provato** | amiibo (NTAG215) emulato da un Flipper Zero: UID letto |
| Audio: altoparlante | **provato** | suona, con il bottone *Prova altoparlante* |
| Audio: cuffie | **no**, con cuffie a microfono | il polo di massa delle cuffie non trova la massa del jack, e l'audio mono si annulla: misurato e provato, vedi sotto |

Il badge **non ha microfono**: l'ES8156 e' un DAC senza ADC, il nodo I2S del
devicetree ha solo `pin-data-out` e nella BOM non c'e' nessuna capsula. Per i
dettagli, [`docs/07`](../docs/07-hardware-e-pinout.md#il-badge-non-ha-microfono).

### L'AW9523B e' il punto fragile

Non e' un componente del core ESPHome: serve un
[external component della comunita'](https://github.com/jenscski/esphome-components).
E sull'expander stanno **tutti i tasti tranne BOOT**, il reset del display, il
rilevamento della microSD e le quattro alimentazioni. Se quel repository
sparisce o si rompe con una versione futura di ESPHome, resta in piedi meno di
meta' della configurazione.

La numerazione dei pin e' `0..7 = P0.0..P0.7`, `8..15 = P1.0..P1.7` — la stessa
convenzione del driver di Tactility, quindi i numeri del devicetree si riusano
identici.

Richiesta ufficiale ancora aperta:
[esphome/feature-requests#2263](https://github.com/esphome/feature-requests/issues/2263).

### Ordine di avvio: la cosa che piu' probabilmente ti si rompe

Il devicetree del badge dichiara le dipendenze fra alimentazioni (`supply =
<&boost5v>`), e Tactility le rispetta: accende il boost 5V, aspetta 2 ms, poi
accende il rail dei LED. ESPHome non ha quel concetto, quindi qui le
alimentazioni si accendono a mano:

- i due interruttori hanno `restore_mode: ALWAYS_ON`, che li attiva al proprio
  setup;
- piu' un `on_boot` a priorita' 600 che li riaccende nell'ordine giusto.

Il punto delicato e' il **reset del display**, che sta su P1.6 dell'expander: il
display si inizializza a una priorita' piu' alta dell'`on_boot`, quindi
dipende dal fatto che il componente `aw9523` sia gia' su. Se il display resta
nero, nell'ordine:

1. commenta `reset_pin` nel blocco `display` — l'ILI9341 ha un reset interno
   all'accensione e nella maggior parte dei casi basta;
2. se ancora niente, abbassa `data_rate` a `40MHz`;
3. controlla nel log di avvio che l'`i2c: scan: true` trovi `0x58` e `0x08`. Se
   non li trova, il problema e' l'I2C, non il display.

### I tasti sono in polling

ESPHome lo dice in chiaro quando validi: *"Pin is not an internal GPIO, falling
back to polling mode"*. L'expander non porta una linea di interrupt, quindi
ogni tasto viene letto interrogando l'AW9523 via I2C. Significa un po' di
latenza e traffico I2C costante. Non e' un difetto di questa configurazione: il
driver del badge fa esattamente lo stesso, con 50 ms di debounce.

### Avvisi sui pin di strapping

Validando vedrai quattro avvisi su GPIO0, GPIO3, GPIO45 e GPIO46. Sono reali ma
inevitabili: il badge usa quei pin per il tasto BOOT, i dati dei LED e l'I2S.
Il firmware originale fa lo stesso.

### La microSD non compila: i componenti IDF esclusi

Sintomo:

```
../src/esphome/components/sd_mmc_card/sd_mmc_card_esp_idf.cpp:7:10:
fatal error: esp_vfs_fat.h: No such file or directory
```

**Non e' un problema del componente esterno, e' una scelta di ESPHome.** Le
versioni recenti **escludono dal build i componenti IDF builtin che ESPHome non
usa**, per ridurre il binario. La lista sta in `DEFAULT_EXCLUDED_IDF_COMPONENTS`
in `esphome/components/esp32/__init__.py` — 54 voci — e fra queste ci sono
esattamente quelle che servono alla SD:

```python
"esp_driver_sdmmc",  # SD/MMC host driver - unused by ESPHome
"fatfs",             # FAT filesystem - ESPHome doesn't use filesystem storage
"sdmmc",
```

Quindi gli header non sono nell'include path. Il rimedio e' l'opzione
`include_builtin_idf_components`, piu' lo switch `disable_fatfs` che va messo a
`false`:

```yaml
esp32:
  framework:
    type: esp-idf
    advanced:
      include_builtin_idf_components:
        - fatfs
        - sdmmc
        - esp_driver_sdmmc
      disable_fatfs: false
```

#### E poi serve anche `spiffs`

Con le tre righe sopra la compilazione va avanti, arriva a `[917/960]` e si
ferma un metro piu' in la':

```
error: 'CONFIG_SPIFFS_OBJ_NAME_LEN' was not declared in this scope
   17 | static constexpr size_t FILE_PATH_MAX = ESP_VFS_PATH_MAX + CONFIG_SPIFFS_OBJ_NAME_LEN;
```

seguito da due errori a cascata (`size of array 'entry_absolut_path' is not an
integral constant-expression`), che sono lo stesso problema: `FILE_PATH_MAX` non
e' una costante perche' la macro non esiste.

Il componente **dimensiona i buffer di percorso con una macro di SPIFFS** anche
quando lavora su SD e FAT. E' una svista sua, non di ESPHome — ma `spiffs` e'
nella stessa lista di esclusi:

```python
"spiffs",  # SPIFFS filesystem - ESPHome doesn't use filesystem storage (IDF only)
```

Quindi la lista completa e' di **quattro** voci:

```yaml
      include_builtin_idf_components:
        - fatfs
        - sdmmc
        - esp_driver_sdmmc
        - spiffs          # solo per CONFIG_SPIFFS_OBJ_NAME_LEN
```

Il YAML in questo repository le ha tutte quattro, commentate.

Il metodo generale, se si ferma ancora: prendere il nome che il compilatore dice
mancante, cercare quale componente IDF lo definisce, e verificare se e' in
`DEFAULT_EXCLUDED_IDF_COMPONENTS`. Sono 54 voci e sono tutte commentate con il
motivo dell'esclusione.

**Nessuna delle due correzioni e' stata compilata da me**: passano `esphome
config`, e la prima e' confermata dal campo (ha spostato l'errore in avanti di
un file). La seconda segue la stessa logica ed e' coerente con l'errore, ma la
prova e' il tuo prossimo build.

### Audio

Il codec ES8156 e' supportato dal core ESPHome, e per una volta un default
combacia: `i2c_device_schema(0x08)`, lo stesso indirizzo che il badge ha nel
devicetree.

Due cose da sapere:

- l'amplificatore FM8002A ha lo shutdown su P0.7 **attivo basso**, e in questa
  configurazione parte spento: lo accende l'`on_play` del media player e lo
  rispegne due secondi dopo l'`on_idle`. Se non senti niente, prima di tutto
  controlla quell'interruttore;
- il `media_player` di ESPHome pretende due speaker sorgente distinti (musica e
  annunci) sommati da un `mixer`, non un singolo `speaker:`. E' il motivo del
  blocco `platform: mixer` nel YAML, che a prima vista sembra di troppo.

### Il lettore RFID: il rail va acceso

Sintomo, dal campo:

```
[W][rc522:378]: Communication with the MFRC522 might be down, reset in 7
[E][spi:024]: Device already registered
[I][rc522:274]: Soft reset
[I][rc522:282]: Device online
[W][rc522:378]: Communication with the MFRC522 might be down, reset in 10
```

**Causa: il rail dell'RFID era spento.** `sw_rfid` nasceva con
`restore_mode: ALWAYS_OFF`, perche' il firmware originale accende il lettore
solo mentre scansiona. Ma `rc522_spi` lo interroga in continuazione, quindi con
P1.4 basso ogni transceive va in timeout.

Il `Device online` e' **bugiardo**, e vale la pena capire perche'. In
`rc522.cpp` quel messaggio esce qui:

```cpp
// Expect the PowerDown bit in CommandReg to be cleared (max 3x50ms)
if ((pcd_read_register(COMMAND_REG) & (1 << 4)) == 0) {
    reset_count_ = 0;
    ESP_LOGI(TAG, "Device online");
```

Non verifica nessun registro di versione: controlla solo che un bit si legga a
zero. Un chip non alimentato legge zero, quindi passa il test. Poi ogni lettura
vera va in timeout e riparte il countdown. Se ESPHome avesse controllato il
`VersionReg` (`0x91`/`0x92` per l'MFRC522) il messaggio sarebbe stato corretto.

Il `[E][spi:024]: Device already registered` e' un effetto collaterale: dopo
dieci errori il driver richiama `setup()`, che ri-registra il device SPI. E'
cosmetico e sparisce quando il lettore risponde.

**Correzione applicata**: `sw_rfid` ora e' `ALWAYS_ON`, e l'`on_boot` lo accende
dando i 50 ms di startup che il devicetree prescrive. Costa batteria: se non
usi l'NFC, rimetti `ALWAYS_OFF` e ricommenta `rc522_spi`.

#### La diagnostica: leggere il VersionReg a mano

Nel YAML c'e' un blocco commentato che risponde a una domanda sola — **il chip
parla sul bus, si' o no?** — che `rc522_spi` non e' in grado di dire.

Usa `spi_device`, cioe' accesso SPI grezzo, e un `button` che si preme da Home
Assistant. **Scommentandolo va commentato `rc522_spi`**: due componenti non
possono possedere lo stesso chip select.

Fa tre cose:

1. legge il **VersionReg (0x37)**. `0x91` e `0x92` sono le due revisioni
   dell'MFRC522 autentico; i cloni rispondono altro (l'FM17522 e' spesso
   `0x88`). Il valore esatto identifica il chip, ma non e' quello che conta;
2. legge un contorno di registri (`CommandReg`, `Status1Reg`, `FIFOLevel`,
   `TxControl`), per distinguere un quadro coerente da un bus morto in cui
   tutto si legge uguale;
3. **la prova che conta davvero**: scrive `0xA5` e poi `0x5A` in `TReloadRegL
   (0x2D)` — R/W e innocuo a chip fermo — e li rilegge, poi rimette il valore
   di prima.

Come leggere il risultato:

| Esito | Significato |
|---|---|
| VersionReg `0x00` o `0xFF` | nessuna risposta: alimentazione, CS o cablaggio |
| loopback passa, versione `0x91`/`0x92` | MFRC522 vero: `rc522_spi` deve funzionare |
| loopback passa, versione altra | clone: i registri base rispondono, `rc522_spi` puo' inciampare piu' avanti |
| legge ma non rilegge cio' che scrive | clock troppo alto, mode SPI sbagliato, o conflitto sul bus col display |

Il protocollo, per chi vuole modificarla: byte di indirizzo
`(registro << 1) & 0x7E`, con il bit 7 a 1 per leggere e a 0 per scrivere, poi
un byte di dato (in lettura si manda `0x00`). L'MFRC522 vuole SPI mode 0 e
tollera fino a 10 MHz; la lambda sta a 1 MHz per prudenza.

#### Il risultato sul badge: `rc522_spi` va bene

Eseguita sul badge, la diagnostica ha detto:

```
[I][ci522]: VersionReg (0x37) = 0x92
[I][ci522]: CommandReg  (0x01) = 0x20
[I][ci522]: ComIEnReg   (0x02) = 0x80
[I][ci522]: Status1Reg  (0x07) = 0x21
[I][ci522]: FIFOLevel   (0x0A) = 0x00
[I][ci522]: TxControl   (0x14) = 0x80
[I][ci522]: loopback 0x2D: scritto A5 letto A5, scritto 5A letto 5A
```

Tutto quello che si poteva sperare, e c'e' una cosa che si vede solo mettendo
i sei valori accanto al datasheet dell'MFRC522:

| Registro | Letto | Valore di reset da datasheet | Significato |
|---|---|---|---|
| `CommandReg` 0x01 | `0x20` | `0x20` | bit 5 `PowerDown` alto, comando `Idle`: soft power-down |
| `ComIEnReg` 0x02 | `0x80` | `0x80` | bit 7 `IRqInv`, nessun interrupt abilitato |
| `Status1Reg` 0x07 | `0x21` | `0x21` | `LoAlert` (FIFO vuota) e `CRCReady` |
| `FIFOLevel` 0x0A | `0x00` | `0x00` | FIFO vuota |
| `TxControl` 0x14 | `0x80` | `0x80` | bit 7 `InvTx2RFOn`, driver d'antenna spenti: campo RF off |

**Sono tutti e cinque esattamente i valori di reset dichiarati nel datasheet
NXP.** Ed e' una prova piu' forte del solo `VersionReg`: la BOM dice che il
chip montato e' un `CI522` di Fudan, e un clone che si limitasse a rispondere
`0x92` sul registro di versione non avrebbe motivo di azzeccare anche lo stato
d'accensione di altri cinque registri. Questo lo azzecca. Replica la mappa dei
registri, non solo la firma — che e' il motivo per cui il firmware originale lo
pilota con `nxp_mfrc522.h`.

Il quadro e' anche **coerente con la storia**: nessuno aveva ancora inizializzato
il chip, quindi doveva trovarsi appena uscito dal reset, con il campo RF spento
e la FIFO vuota. Se avesse risposto valori sensati ma *diversi* da questi, la
domanda successiva sarebbe stata chi li ha scritti.

E **il loopback torna identico**. E' la riga che conta piu' di tutte, perche'
separa "il bus non funziona" da "il bus funziona ma il chip e' un altro": qui
il bus funziona in scrittura e in lettura, pur essendo condiviso col display.

Quindi `rc522_spi` **e' ora attivo nel YAML**, con `sw_rfid: ALWAYS_ON`, e il
blocco di diagnostica e' tornato commentato — restano utili entrambi, a patto
di non accenderli insieme.

#### Il bus condiviso regge

Prima di guardare il log, una cosa che si sarebbe potuta rompere e non si e'
rotta. Il display e il lettore NFC **stanno sullo stesso bus**, SPI2: il display
su `CS = GPIO15`, il Ci522 su `CS = GPIO44`. Sono i due chip select che il
devicetree chiama `CS0` e `CS1`.

Finche' `rc522_spi` era commentato il bus era di fatto esclusivo del display, e
la diagnostica lo toccava solo per qualche millisecondo alla pressione di un
bottone. Con `rc522_spi` attivo il lettore viene interrogato **ogni secondo**,
in mezzo ai trasferimenti del display: se le velocita' o le modalita' SPI dei
due non fossero compatibili, o se ESPHome non riportasse il bus nello stato
giusto fra un device e l'altro, il sintomo sarebbe comparso qui — schermo che
sfarfalla, righe di pixel sbagliate, o il display che si pianta del tutto.

Provato sul badge: **display e tasti continuano a funzionare normalmente**. La
condivisione regge, pur con il display a 80 MHz e il lettore a una frazione di
quella velocita' — e' ESPHome che riconfigura il bus a ogni `enable()`, e lo fa
correttamente.

Non e' un dettaglio da poco: e' anche la risposta al perche' il devicetree
insista su `GPIO46` come word select dell'I2S invece del `GPIO44` scritto nella
tabella del board. GPIO44 e' occupato, e ora si e' visto da cosa.

#### Il log

Dopo la ricompilazione il log e' **pulito**: nessun
`Communication with the MFRC522 might be down`, nessun `Soft reset`, nessun
`Device already registered`. E' una conferma a sua volta, perche' quei messaggi
non erano cosmetici: uscivano a ogni timeout, cioe' una volta al secondo. Il
loro sparire vuol dire che il ciclo di polling di `rc522_spi` arriva in fondo.

#### Legge davvero: provato con un amiibo emulato da Flipper Zero

Ultimo anello. Il log pulito diceva che il polling arriva in fondo, non che il
chip legga qualcosa: in mezzo ci sono l'accensione del campo RF e
l'anticollisione.

Provato, e funziona: `Tag NFC: <uid>` nel log e il `text_sensor` *Ultimo tag
NFC* che si aggiorna in Home Assistant.

Il bersaglio usato merita due parole, perche' dice piu' di quanto sembri. Un
**amiibo emulato da un Flipper Zero** chiude tre cose in un colpo:

- **L'amiibo e' un NTAG215, cioe' NFC Forum Type 2**, non un MIFARE Classic.
  Sono due protocolli diversi sopra lo stesso strato fisico ISO 14443-3A: il
  Classic usa Crypto1 e l'autenticazione per settore, il Type 2 e' a pagine e
  senza cifratura. Che il lettore prenda un Type 2 dice che l'anticollisione
  ISO 14443-3A funziona, che e' lo strato comune a tutti e due.
- **L'UID di un NTAG215 e' a 7 byte**, non a 4 come quello della tessera della
  Car Wash (`FCD8F942`). Un UID a 7 byte richiede il ciclo di anticollisione
  **in cascata**: il lettore manda un `SELECT` su CL1, riceve un UID parziale
  che comincia con il tag di cascata `0x88`, e deve fare un secondo giro su CL2
  per avere il resto. E' la parte dell'anticollisione piu' facile da sbagliare,
  ed e' passata.
- **Un Flipper che emula non e' una tessera passiva.** Risponde via software,
  con la sua tempistica, non con quella di un chip dedicato. Che il lettore lo
  accetti vuol dire che non e' al limite dei tempi.

Per la lezione e' una notizia utile: **chi ha un Flipper puo' fare la prova
senza possedere i tag fisici del camp**, che sono nascosti e irripetibili.

Quello che questo *non* dimostra: che il badge con il firmware originale
accetterebbe quel tag. L'amiibo non e' formattato NDEF per come il firmware se
l'aspetta, e Tactility pretende un record NDEF valido
([`docs/08`](../docs/08-prompt-injection-nfc.md)). `rc522_spi` legge l'UID e si
ferma lì, che per un test dell'hardware e' esattamente quello che serve, ma non
e' lo stesso lavoro.

Attenzione comunque: `rc522_spi` legge l'UID del tag, non i record NDEF. Per
rifare il gioco della Cyber Trivia servirebbe leggere il testo NDEF, che e'
un'altra cosa.

---

## L'audio

Due bottoni in Home Assistant, *Prova altoparlante* e *Prova cuffie*. Usano
**`rtttl`**, cioe' le suonerie monofoniche dei Nokia: una stringa di note
sintetizzate a bordo. Nessun file, nessun server HTTP, nessun TTS, niente da
installare — e' nel core di ESPHome.

Suonano una scala di do maggiore su due ottave, da do4 (262 Hz) a do6
(1047 Hz). Quindici note in salita dicono piu' di un bip: se le senti stonate o
spostate di registro, il problema e' il sample rate o il clock dell'I2S, non il
codec.

| Cosa senti | Dove e' il problema |
|---|---|
| la scala, pulita | tutto a posto |
| note stonate, o troppo gravi/acute | sample rate o clock I2S |
| fruscio ma non le note | l'MCLK su GPIO10 |
| niente | amplificatore (P0.7) o boost 5V |

**L'altoparlante funziona**, provato sul badge.

### Le cuffie: si sente piano, ed e' il progetto

Qui c'e' una storia che vale raccontare, perche' e' il terzo caso in questo
documento in cui una fonte scritta batte un'ipotesi ragionevole.

Il primo tentativo di spiegazione era: il `PJ-320D-A` ha un contatto di
commutazione, quindi forse il jack passa dall'amplificatore e serve accenderlo.
Il secondo, guardando il driver `es8156` di ESPHome, sembrava piu' solido — il
driver scrive `REG25 = 0x20`, e il suo commento dice `ENHPCOM=0`:

```cpp
// REG25 ANALOG SYSTEM: Power up analog blocks
// VMIDSEL=2 (normal VMID operation), PDN_ANA=0, ENREFR=0, ENHPCOM=0
```

cioe' l'amplificatore per cuffia interno all'ES8156 **non viene abilitato**.
Sembrava la spiegazione: HPCOM spento, cuffie mute.

Poi ho letto `hardware/SCHEMATIC.pdf`, e sono sbagliate entrambe:

```
ES8156 ROUTP (11) ──┬── C37 22uF ──► J5 pin 2   (cuffia, destra)
                    └── C44 390nF ─► FM8002A +IN  (altoparlante)
ES8156 LOUTP (15) ───── C40 22uF ──► J5 pin 4   (cuffia, sinistra)

HPCOM (10)  non collegato al jack
```

Il jack prende le uscite di linea del DAC **direttamente**, con due
condensatori di accoppiamento. Non passa dall'amplificatore (quindi P0.7 e'
irrilevante) e non usa `HPCOM` (quindi `ENHPCOM` non c'entra niente). Il
secondo indizio era credibile, pertinente e inutile: il registro che non viene
abilitato governa un pin che su questa board non va da nessuna parte.

Quindi **in cuffia si sente piano per costruzione**:

- sono uscite di livello linea, senza amplificatore per cuffia dietro;
- si usa metà della coppia differenziale (`ROUTP` senza `ROUTN`), quindi metà
  ampiezza;
- i 22 uF in serie formano un passa-alto il cui taglio dipende dalla cuffia:
  ~452 Hz con auricolari da 16 Ω, ~226 Hz con 32 Ω, ~29 Hz con 250 Ω. Con
  auricolari economici si perde il basso.

E' per questo che la scala parte da do4 e sale di due ottave: con auricolari a
bassa impedenza **le prime note si sentono piu' debolmente delle ultime, e in
altoparlante no**. La curva di taglio si sente a orecchio.

**A volume pieno, pero', non si sente ancora niente.** E questo cambia la
diagnosi: se fosse solo questione di livello, qualcosa si sentirebbe. Il
silenzio totale, con l'altoparlante che funziona sullo *stesso* segnale
(`ES_ROUTP` alimenta entrambi), dice che il segnale non arriva al padiglione.

### Il sospetto successivo: i due pin a massa

Ingrandendo il jack nello schematico si vede questo:

```
                          GND ──┬───────── 1   corpo (il rettangolo)
                                └───────── 3   contatto a molla
   ES_ROUTP ── C37 22uF ────────────────── 2   contatto a molla
   ES_LOUTP ── C40 22uF ────────────────── 4   contatto a molla, il piu' esterno
                                               J5  PJ-320D-A
```

**I pin 1 e 3 sono entrambi a massa**; il segnale sta sui pin 2 (destro) e 4
(sinistro). (Una versione precedente di questo disegno, e della tabella qui
sopra, metteva i segnali sui pin 1 e 2: era sbagliata, corretta il 3 dicembre
rileggendo lo schematico.)

Legare a massa *due* pin di un jack a quattro contatti ha senso solo se uno e'
il corpo (sleeve) e l'altro e' un **contatto di commutazione che si apre
quando si inserisce lo spinotto** — il modo classico di zittire l'uscita a
spinotto sfilato. Se invece quel secondo pin resta chiuso anche a spinotto
inserito, allora **cortocircuita a massa il segnale**: l'altoparlante continua
a funzionare, perche' prende il segnale a monte, e in cuffia non si sente
niente. E' esattamente il sintomo.

Non e' una conclusione: il pinout del `PJ-320D-A` non e' concorde fra le fonti
pubbliche — c'e' chi lo descrive come TRRS con pin 1 = tip e chi come
sleeve/tip/switch/ring — quindi questa resta un'ipotesi che si chiude solo
misurando.

**E c'e' una seconda lettura, piu' innocente.** Riguardando il simbolo (3
dicembre): il pin 1 finisce sul rettangolo del corpo, gli altri tre sono
contatti a molla tutti uguali, nell'ordine 3, 2, 4 verso la punta. E' il
disegno di un jack **TRRS**, a quattro poli: corpo (1), secondo anello (3),
primo anello (2), punta (4). Mettere a massa sia il corpo sia il secondo
anello e' un accorgimento noto: cosi' il jack accetta le cuffie normali a tre
poli, e quelle con microfono di entrambi gli standard (CTIA e OMTP, che
scambiano massa e microfono fra quei due poli). In questa lettura lo schema e'
giusto, punta = sinistro, anello = destro, e il guasto va cercato fra il
simbolo e il componente vero: un'impronta che numera i piedini diversamente
da come li numera il pezzo montato basta a mandare un segnale su un contatto
che lo spinotto mette a massa.

Le due letture portano alla stessa misura.

**Si misura con un tester, e basta la scala 200 Ω**: la risoluzione e' 0,1
ohm, e qui bisogna distinguere ~0 da 16-32. Non serve conoscere il pinout: si
misura ogni piazzola del jack verso massa.

- **La massa:** la carcassa metallica della porta USB-C, che sta subito sotto
  il jack. Nello schematico gli `SHIELD` di `J7` sono collegati direttamente a
  `GND`.
- **Le piazzole di `J5`:** il jack e' saldato sul retro della scheda. Sul
  badge se ne vedono **tre**, in fila dall'imbocco verso il fondo. Il render
  del produttore (`hardware/bottom.png`) ne disegna una quarta, piu' piccola,
  sul lato opposto verso il fondo: sul pezzo vero non e' evidente.

Procedura, a badge spento e USB scollegata:

1. puntali uniti: si legge la resistenza dei cavi (qualche decimo), da
   togliere a tutte le misure;
2. le cuffie da sole, fuori dal badge: punta ↔ corpo e anello ↔ corpo dello
   spinotto. E' l'impedenza attesa, di solito 16-32 Ω. Contare anche gli
   anelli isolanti: due vuol dire tre poli, tre vuol dire cuffie con microfono;
3. senza spinotto: le quattro piazzole verso la carcassa USB-C;
4. con le cuffie inserite fino in fondo: di nuovo le quattro piazzole.

Come si legge:

| Piazzola | Senza spinotto | Con le cuffie | Vuol dire |
|---|---|---|---|
| di massa (due su quattro) | ~0 Ω | ~0 Ω | normale |
| di segnale, sana | aperto (`1`) | l'impedenza del passo 2 | il canale arriva al padiglione |
| di segnale, **in corto** | qualsiasi | **~0 Ω** | il segnale finisce a massa: guasto hardware |
| di segnale, **scollegata** | aperto | **aperto** | il contatto non tocca lo spinotto |

Sulle piazzole di segnale la lettura puo' oscillare per un attimo prima di
fermarsi: dietro c'e' il condensatore da 22 uF che si carica.

Se entrambi i segnali misurano l'impedenza delle cuffie, il cablaggio e' sano
e il problema torna a monte. A quel punto si', serve un oscilloscopio sulle
piazzole mentre suona.

### Prima misura: senza cuffie (3 dicembre)

Badge spento, **niente spinotto**. Massa presa sulla carcassa della USB-C e
sullo schermo metallico dell'ESP32. Le tre piazzole visibili, dall'imbocco
verso il fondo:

| Piazzola | Verso massa | Lettura |
|---|---|---|
| esterna, vicino all'imbocco | **~500 kΩ, e scende di continuo** | c'e' un condensatore dietro: e' un **segnale** |
| centrale | **~0 Ω** | e' **massa** |
| interna, verso il fondo | **aperta**, anche verso le altre due | non collegata a niente, almeno a spinotto sfilato |

Cosa se ne ricava, e cosa no:

- **La piazzola esterna e' un'uscita audio.** Una resistenza che non si ferma
  e' il segno di un condensatore che il tester sta caricando: sono i 22 uF in
  serie al canale. Sulla scheda quella piazzola sta proprio accanto a `C40`,
  quindi e' probabilmente il **sinistro** (`LOUTP`, pin 4 dello schema).
  Senza spinotto **non e' in corto**: a vuoto il segnale non finisce a massa.
- **La centrale e' massa**, come due dei pin dello schema (1 e 3).
- **L'interna e' il dato strano.** Un'uscita audio, con il suo condensatore
  dietro, darebbe la stessa lettura che scende dell'esterna. Aperta verso
  tutto vuol dire che quel contatto, a spinotto sfilato, non porta ne' un
  segnale ne' la massa. Il destro (`ROUTP`, con `C37`) quindi non arriva qui:
  o va alla quarta piazzola del render, o il contatto si collega solo quando
  entra lo spinotto.

Il corto **a spinotto sfilato** e' quindi escluso. La misura che decide e' la
stessa con le cuffie infilate fino in fondo: e' li' che un contatto puo'
mettere a massa il segnale, o restare staccato.

### Seconda misura: con le cuffie inserite (3 dicembre)

Stesso badge spento, stessa massa, cuffie infilate fino in fondo:

| Fra | Lettura |
|---|---|
| massa ↔ piazzola interna | **~1,27 kΩ** |
| massa ↔ piazzola esterna | **~1,25 kΩ** |
| piazzola interna ↔ piazzola esterna | **182 Ω** |

**1. Il corto non c'e'.** Nessuna piazzola va a ~0 Ω con lo spinotto dentro.
L'ipotesi del contatto di commutazione che mette a massa il segnale e'
**smentita**.

**2. Le cuffie non arrivano a massa.** Se il ritorno comune dei due
padiglioni toccasse la massa del badge, ciascun canale leggerebbe verso massa
l'impedenza di **un** padiglione, e fra i due canali ci sarebbero **due**
padiglioni in serie: quindi meno verso massa, piu' fra loro. Succede il
contrario: 182 Ω fra i due canali, ma oltre 1,2 kΩ verso massa. Il percorso
verso massa passa per qualcosa da ~1,1 kΩ in piu' che non e' un padiglione.

**3. Quel kilo-ohm in piu' ha la faccia di un microfono.** E' il valore
tipico della capsula a elettrete delle cuffie con microfono, misurata col
tester. Lo scenario che torna con tutti e tre i numeri:

- le cuffie sono a **quattro poli** (con microfono): punta = sinistro, primo
  anello = destro, **secondo anello = massa delle cuffie**, corpo = microfono
  (standard CTIA, quello dei telefoni di oggi);
- il contatto del jack che il badge mette a massa tocca il **corpo** dello
  spinotto, cioe' il microfono, e nessun contatto a massa tocca il secondo
  anello;
- il ritorno dei padiglioni quindi resta **sospeso**, e arriva a massa solo
  attraverso il microfono.

**4. Perche' questo da' silenzio totale, e non solo un volume basso.** Con il
ritorno sospeso, la corrente gira dal canale sinistro, attraverso i due
padiglioni in serie, al canale destro: le cuffie sentono **la differenza fra
sinistro e destro**. Il badge suona in **mono, lo stesso segnale su entrambi i
canali**: la differenza e' zero. Silenzio, a qualunque volume, mentre
l'altoparlante, che prende un solo canale, suona normalmente. E' esattamente
il sintomo.

Resta un'incognita: la piazzola interna, a spinotto sfilato, era aperta, e
un'uscita con il suo condensatore dovrebbe leggere come l'esterna. Se quella
piazzola davvero non e' collegata al destro, il quadro cambia nei dettagli (il
destro arriverebbe altrove, forse alla quarta piazzola del render) ma non
nella sostanza: il ritorno delle cuffie non trova la massa.

**Come si conferma, senza altri strumenti:**

1. **contare gli anelli isolanti dello spinotto**: tre vuol dire quattro poli,
   cioe' cuffie con microfono;
2. **provare cuffie senza microfono** (spinotto con due anelli isolanti): se
   suonano, e' confermato;
3. **sfilare lo spinotto di 1-2 mm mentre suona**: spostando i poli sotto i
   contatti, il secondo anello puo' arrivare sul contatto di massa, e il suono
   compare;
4. **dal software**: silenziare **un solo canale** nel codec (`REG13`, un bit
   dei due che `mute()` imposta) e suonare. Con un canale spento la
   differenza fra i due non e' piu' zero: se le cuffie cominciano a suonare,
   la spiegazione e' giusta.

Se e' cosi', non e' un guasto del badge ma un'incompatibilita' fra il jack e
le cuffie con microfono. Il simbolo dello schematico, che mette a massa due
poli, sembra pensato proprio per evitarla; il pezzo montato, o il modo in cui
e' saldato, evidentemente no.

### La prova del software: un canale solo (3 dicembre)

Fatta sotto Tasmota, con le stesse cuffie inserite e l'**altoparlante
spento**, cosi' che ogni suono venisse dalle cuffie. Stessa melodia, quattro
volte, cambiando solo il silenziamento dei due canali nel codec (`REG13`,
bit 1 e bit 2):

| Passo | Canali | `REG13` | In cuffia |
|---|---|---|---|
| 1 | entrambi, come sempre | `0x11` | **niente** |
| 2 | solo uno (bit 1 silenziato) | `0x13` | **forte** |
| 3 | solo l'altro (bit 2 silenziato) | `0x15` | **forte**, da un lato |
| 4 | entrambi | `0x11` | **niente** |

**La spiegazione e' confermata.** Con i due canali uguali le cuffie tacciono,
con uno solo suonano forte. E' l'impronta di un ritorno sospeso: le cuffie
sentono la differenza fra i due canali, e un segnale mono ha differenza zero.
Non c'entrano livello, amplificatore o configurazione: il segnale c'e' e
arriva al padiglione.

Il lato da cui si sente non e' stato stabilito: una seconda prova, con i due
canali alternati, non ha dato una risposta chiara con quelle cuffie, e
l'abbiamo lasciata li'.

**Un rimedio da software, non provato nell'uso normale:** silenziare **un
solo** canale del codec. Le cuffie suonerebbero allora come al passo 2 o 3.
Per non perdere l'altoparlante, che prende solo il canale destro (`ROUTP`),
va silenziato il **sinistro**; quale dei due bit di `REG13` sia il sinistro
non e' ancora stato verificato (basta silenziarne uno e vedere se
l'altoparlante tace). Con cuffie senza microfono, a tre poli, il rimedio non
dovrebbe servire, ma non e' stato provato nemmeno quello.

**E l'altoparlante e' mono, dal canale destro.** L'FM8002A prende solo `ROUTP`.
Il canale sinistro non arriva all'altoparlante e ricompare in cuffia: un file
stereo suona diverso nei due casi, e non e' un bug del software.

---

## Il livello di log: perche' INFO e non DEBUG

ESPHome usa `DEBUG` di default, il YAML qui dentro sta a `INFO`. Non e' una
dimenticanza, ma e' un compromesso che conviene conoscere.

A `DEBUG` ogni componente commenta ogni ciclo. Con undici tasti in polling, il
display e il lettore NFC interrogato ogni secondo, la console scorre troppo per
leggerci qualcosa: la diagnostica del Ci522 sarebbe passata in mezzo a centinaia
di righe. A `INFO` tutti gli `ESP_LOGI` delle lambda di questo file si vedono
ancora — sono di livello INFO — e il resto tace.

**Quello che si perde** sono le righe `[D]` dei componenti, cioe' proprio quelle
che servono quando un componente non va. Qui c'e' una trappola: in ESPHome
`level` e' un **tetto**, non un default. Le righe sopra quel livello non
vengono nemmeno compilate nel binario, quindi non basta chiedere `DEBUG` per un
singolo tag. Va alzato il globale e zittiti gli altri:

```yaml
logger:
  level: DEBUG
  logs:
    rc522: DEBUG
    binary_sensor: WARN
    sensor: WARN
    display: WARN
```

Terza cosa da sapere, se ti chiedi perche' il log scorre liscio comunque: con
`api:` configurato i log non vanno solo sulla UART, vanno anche a Home
Assistant sulla rete. Il collo di bottiglia della seriale conta meno di quanto
sembri — ma la leggibilita' per un umano resta il motivo buono per stare a
INFO durante l'uso normale, e alzarlo solo quando si sta cercando un guasto.

---

## Discrepanze trovate nelle fonti

Tre, tutte risolte a favore del devicetree, che e' l'input vero della build:

| Cosa | `docs/README.md` del board | `romhack,1.0.dts` | Qui |
|---|---|---|---|
| I2S word select | `WS=44` | `pin-ws = GPIO46` | **46** |
| Clock SPI del display | `SPI2 @ 80 MHz` | `pixel-clock-hz = 60000000` | **80 MHz** |
| I2S master clock | non elencato | `pin-mclk = GPIO10` | **10** |

La prima e' un errore nella tabella del board: **GPIO44 e' il chip select del
lettore RFID**, usarlo come word select dell'I2S collide.

La seconda e' piu' sottile: lo SPI dell'ESP32-S3 divide 80 MHz per un intero, e
60 MHz non e' ottenibile. ESPHome lo dice in faccia — *"The configured SPI data
rate (60MHz) is not available for this chip - closest is 80MHz"* — mentre IDF
arrotonda in silenzio. Il firmware chiede 60 e ottiene altro.

---

## Il pinout completo

In [../docs/07-hardware-e-pinout.md](../docs/07-hardware-e-pinout.md), con le
fonti riga per riga.
