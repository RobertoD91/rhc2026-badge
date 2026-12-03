# Il display sotto Tasmota: come si e' arrivati a farlo funzionare

> ## ⚠ `DisplayModel` riavvia il badge
>
> Prima di tutto il resto, perche' e' la cosa che fa perdere piu' tempo: in
> Tasmota il comando **`DisplayModel` fa ripartire il dispositivo**, perche'
> quell'impostazione si applica solo all'avvio. Lo fa anche quando il valore
> e' gia' quello giusto.
>
> Quindi un `Backlog` che lo contiene **non esegue niente di quello che viene
> dopo**: il badge riparte a meta' sequenza. Il sintomo e' "incollo i comandi
> e si riavvia", e la causa non e' il display ma quella riga.
>
> `DisplayModel 17` va dato **una volta sola**, da solo, e poi dimenticato:
> l'impostazione e' salvata. Nelle sequenze non va messo.
>
> Comandi che invece **non** riavviano: `DisplayText`, `DisplayDimmer`,
> `DisplayRotate`, `DisplayMode`, `Power`.

## Dove siamo

**Il display funziona**: orizzontale 320x240, immagine dritta, colori giusti.
Il descrittore buono e' [`display.ini`](display.ini). Questo file racconta
come ci si e' arrivati, perche' le trappole sono state tre e nessuna era
dove sembrava.

**1. Il pannello rimesso in reset.** `aw9523.be` scriveva `OUTPUT_P1 = 0x00`
all'avvio, e cosi' **rimetteva in reset il pannello** ~150 ms dopo che
uDisplay l'aveva inizializzato. E `DisplayText [i]`, che doveva rimediare, su
un TFT non rimanda la sequenza di inizializzazione: fa solo rotazione, colori
e `fillScreen` (`uDisplay::DisplayInit`, ramo non-epaper). Il pannello
restava bianco, con il log che diceva "ILI9341 initialized" e tutti i comandi
di disegno accettati. Corretto: `aw9523.be` ora non tocca mai il reset del
pannello, e `autoexec.be` dopo un avvio a freddo riavvia una volta, cosi' i
driver ritrovano l'expander gia' pronto.

**2. I colori a 24 bit.** `DisplayText` vuole i colori in RGB565 decimale
(rosso `63488`, non `16711680`). Con il valore sbagliato si disegna lo stesso,
ma non del colore che ci si aspetta, e la prova "schermo tutto rosso" sembra
fallita.

**3. L'orientamento**, qui sotto.

Tutti i comandi si danno dalla **Consolle** di Tasmota.

## L'orientamento

### Il sintomo

Con il primo descrittore il pannello disegnava, ma l'immagine era girata di
90°: origine in alto a destra, testo ruotato in senso orario, una barra
"orizzontale" che scendeva dall'alto. Il descrittore era quello canonico di
Tasmota, con il MADCTL (registro `0x36`) a `48` nella sequenza di avvio
`:I`, piu' la rotazione 3 (`E8`) mandata subito dopo con `:r,3`.

Una prima prova a caldo con `DisplayRotate 0..3` (`prova-rotazioni.be`, ora
tolta: e' nella storia git) aveva dato rotazioni 0, 1 e 2 tutte uguali e la 3
nera. Da li' l'ipotesi: **il MADCTL mandato dopo la sequenza di avvio non
conta, conta solo quello dentro `:I`**. L'ipotesi era giusta **solo a
meta'**: vale per `DisplayRotate` a caldo, non per la rotazione scelta
all'avvio. Vedi sotto.

### La prova che ha deciso

Il descrittore si legge solo all'avvio, quindi ogni ipotesi costa un
riavvio. [`prova-varianti.be`](prova-varianti.be) li fa da sola, in fila, con
le quattro varianti di [`varianti-display/`](varianti-display/), e i LED blu
come contatore del passo.

La figura e' sempre la stessa: quadrato bianco nell'origine, barra bianca
orizzontale a y=100, **quadrato rosso nell'angolo opposto** (x=290, y=210) e
la scritta `V1`..`V4`. Giusta vuol dire: bianco in alto a sinistra, rosso in
basso a destra, barra orizzontale, scritta dritta.

| LED blu | Variante | Cosa cambia | Cosa si e' visto |
|---|---|---|---|
| 1 | V1 | MADCTL `E8` **nella sequenza di avvio**, pannello dichiarato 320x240, nessun MADCTL dopo | **dritta** |
| 2 | V2 | come V1, ma `28` | capovolta di 180°: rosso in alto a sinistra, `V2` sottosopra |
| 3 | V3 | sequenza di avvio con `48`, poi `E8` mandato **dopo**, con la rotazione 1 | **dritta**, identica alla V1 |
| 4 | V4 | come V3, ma dopo manda `28` | capovolta, identica alla V2 |
| 5 | V1 | di nuovo la V1, che resta caricata | dritta |

### Cosa vuol dire

- **`E8` e' il valore giusto**, come in ESPHome e come dice il devicetree.
- **Il MADCTL della rotazione scelta all'avvio arriva**: V3 e V4 hanno la
  stessa sequenza di avvio del vecchio descrittore, e l'immagine la decide il
  valore della rotazione `:r,1`, mandato subito dopo.
- Le due strade danno lo stesso risultato. Il `display.ini` definitivo le usa
  entrambe: `E8` nella sequenza di avvio **e** nella rotazione 0, con il
  pannello dichiarato 320x240 e `:r,0`. Cosi' la rotazione d'uso e' la 0, e
  resta dritta anche se in Settings e' rimasta salvata un'altra rotazione da
  prove precedenti (sul badge era `3`).

### `DisplayRotate` a caldo non funziona

Con il descrittore definitivo e' stata rifatta la prova a caldo: figura
disegnata dopo ogni `DisplayRotate`, 15 secondi per passo. Foto alla mano:

| Passo | Comando | Cosa si e' visto |
|---|---|---|
| 1 | `DisplayRotate 0` | dritta |
| 2 | `DisplayRotate 1` | **dritta, identica alla 0**, e un filo rosso sul bordo basso |
| 3 | `DisplayRotate 2` | **dritta, identica alla 0** |
| 4 | `DisplayRotate 3` | **non cambia niente**: resta la figura del passo 3, compresa la scritta `R2` |
| 5 | `DisplayRotate 0` | dritta |

Quindi a caldo il pannello **non cambia orientamento**, mentre uDisplay
cambia le sue dimensioni logiche: con la 1 pensa di essere 240x320, e il
quadrato rosso che per lui sta a y=290 finisce fuori dallo schermo,
lasciando solo quel filo rosso. Con la 3 non disegna piu' niente finche' non
si torna alla 0. E' lo stesso comportamento della prima prova, che quindi
aveva visto giusto: sbagliata era solo l'estensione all'avvio.

Il percorso nel sorgente e' lo stesso dell'avvio (`DisplayRotate` ->
`DisplayInit` -> `uDisplay::setRotation` -> `SPIPanel::setRotation`, che
manda `0x36` e il valore), quindi la differenza non sta nel codice di
rotazione. Il sospetto, **non verificato**, e' il bus condiviso: a caldo il
lettore NFC sullo stesso SPI2 viene interrogato ogni secondo, all'avvio
ancora no.

In pratica: **l'orientamento si sceglie nel descrittore**, con `:r,N`
(provati `:r,0` con `E8` e `:r,1` con `E8` e `28`) o con il MADCTL della
sequenza di avvio, e serve un riavvio. `DisplayRotate` non va usato. La
rotazione 3 meglio evitarla anche all'avvio: con il vecchio descrittore, che
partiva con `:r,3`, lo schermo restava nero e la scritta `PREMI B` non si
vedeva.

Per rilanciare la prova delle varianti, ad esempio per provare un'altra
modifica al descrittore: carica nel filesystem `prova-varianti.be`,
`autoexec.be` e i quattro file di `varianti-display/` con i nomi
`v1.ini`..`v4.ini`, poi in consolle

```
Br load("prova-varianti.be")
```

I LED diventano gialli tenui e lo schermo dice `PREMI B`: da quel momento va
avanti da sola, un passo ogni ~35 secondi riavvio compreso. La scritta si
legge solo se il `display.ini` di partenza gia' disegna dritto: la prima
volta, con il vecchio descrittore e la sua rotazione 3, lo schermo era nero e
dell'attesa restavano solo i LED gialli. A fine giro
`display.ini` resta la V1 e i file della prova si cancellano da soli. Per
fermarla prima: `Br pv.ferma()`.

## Prova 0 — la rotazione

> **Superata, e non funziona su questo badge**: `DisplayRotate` a caldo non
> cambia l'orientamento del pannello, vedi
> [`DisplayRotate` a caldo non funziona](#displayrotate-a-caldo-non-funziona).
> La lascio perche' e' la prova giusta su un pannello dove funziona.

Non riavvia niente, si fa a caldo:

```
Backlog DisplayRotate 0; DisplayText [z][C65535s3x10y60]ROT 0
Backlog DisplayRotate 1; DisplayText [z][C65535s3x10y60]ROT 1
Backlog DisplayRotate 2; DisplayText [z][C65535s3x10y60]ROT 2
Backlog DisplayRotate 3; DisplayText [z][C65535s3x10y60]ROT 3
```

Sul badge l'orientamento si cambia solo nel descrittore: l'ultima riga di
`display.ini`, `:r,0`, e un riavvio.

## Prova 1 — e' la retroilluminazione o e' il pannello?

E' la prova che vale di piu', perche' separa i due guasti possibili in un
colpo solo. L'idea: smettere di chiedere al driver del display di accendere la
luce, e forzarla con un relè, che sappiamo gia' funzionare.

**Incolla questo template** in *Configurazione > Configura template*, salva,
e attiva il modulo:

```json
{"NAME":"RomHack Badge","GPIO":[32,0,6210,1376,8832,8800,4704,8864,0,800,9376,704,736,672,0,768,608,640,0,0,0,224,0,0,0,0,0,0,0,0,0,0,7808,6272,7776,7840,0,0],"FLAG":0,"BASE":1}
```

Rispetto al template normale cambiano due caselle: GPIO2 diventa `Option A3`
(e' il marcatore che accende uDisplay) e **GPIO21 diventa `Relay1`** invece di
`Backlight`.

Dopo il riavvio, in consolle — **senza `DisplayModel`**, che riavvierebbe:

```
Backlog Power1 on; DisplayMode 0; DisplayText [i]
```

poi:

```
DisplayText [x0y0C63488R320:240]
```

**Cosa vuol dire quello che vedi:**

| Esito | Conclusione |
|---|---|
| lo schermo si illumina di bianco latte **e poi diventa rosso** | tutto a posto: il problema era solo che il driver non accendeva la luce. Si rimette `Backlight` (`992`) e si indaga lì |
| si illumina di bianco latte ma **resta bianco latte** | la luce c'e', i pixel no. Il pannello non riceve i dati: vai alla prova 2 |
| **non si illumina affatto** | non e' il display: e' l'alimentazione. Controlla che `aw9523.be` sia caricato (`Power2`/`Power1` a seconda del template) e che il boost 5V sia acceso |

Ricorda che con il relè **la striscia LED slitta a `Power2`**.

## Prova 2 — il pannello riceve i dati?

Se la luce c'e' ma lo schermo resta uniforme, il sospetto e' che la sequenza di
inizializzazione non sia mai arrivata al controller. Il driver non se ne
accorgerebbe, perche' scrive senza rileggere.

Prima verifica che l'expander sia davvero caricato:

```
Status 11
```

e nella consolle Berry:

```berry
badge
```

Se risponde `nil` o da' errore, `aw9523.be` non e' stato caricato e il reset
del pannello non e' mai stato rilasciato: **e' quello il guasto**. In quel caso:

```berry
load("aw9523.be")
badge.display_reset()
```

e poi `DisplayText [i]` dalla consolle normale.

Se invece `badge` esiste, forza un ciclo di reset esplicito e reinizializza:

```berry
badge.display_reset()
```

```
DisplayText [i]
DisplayText [x0y0C2016R320:240]
```

## Prova 3 — la velocita' dello SPI

Se dopo le prime due lo schermo resta uniforme, il candidato successivo e' il
clock. Il descrittore sta a 40 MHz, ma il bus e' **condiviso con il lettore
NFC**, che ora e' attivo e lo interroga di continuo — una situazione che prima
del firmware su misura non c'era.

Prova ad abbassarlo: in `display.ini` cambia l'ultimo numero della riga `:H`

```
:H,ILI9341,240,320,16,SPI,1,*,*,*,*,*,-1,*,40
                                            ^^ metti 20
```

ricarica il file, `Restart 1`, e ripeti la prova 1.

In alternativa, per escludere del tutto il lettore dal bus, togli il suo chip
select dal template: nella casella di GPIO44 metti `None`. Se il display parte
solo cosi', il colpevole e' la contesa sul bus e non il descrittore.

## Comandi di disegno, per provare a mano

```
DisplayText [z]                                 pulisce
DisplayText [x0y0C63488R320:240]                riempie di rosso
DisplayText [x0y0C2016R320:240]                 verde
DisplayText [x0y0C31R320:240]                   blu
DisplayText [x0y0C65535R320:240]                bianco
DisplayText [x0y0C0R320:240]                    nero
DisplayText [z][C65535s4x10y90]CIAO             testo bianco grande su nero
DisplayDimmer 0      /      DisplayDimmer 100   spegne / accende la luce
```

**I colori sono RGB565 a 16 bit, in decimale** — non il classico RGB a 24
bit. Nel sorgente (`xdrv_13_display.ino`) il colore e' un `uint16_t`, quindi un
valore a 24 bit viene troncato in silenzio: `16711680` (`0xFF0000`, il "rosso"
che verrebbe spontaneo scrivere) diventa `0x0000`, cioe' **nero**. Le prime
prove di colore fatte su questo badge avevano proprio questo errore.

| Colore | RGB565 | |
|---|---|---|
| nero | `0` | `0x0000` |
| rosso | `63488` | `0xF800` |
| verde | `2016` | `0x07E0` |
| blu | `31` | `0x001F` |
| bianco | `65535` | `0xFFFF` |

Formula: `((R >> 3) << 11) | ((G >> 2) << 5) | (B >> 3)`.

Se il rosso esce **blu** (e viceversa) non e' un guasto: e' l'ordine dei colori
BGR/RGB, cioe' il bit `0x08` del registro MADCTL.

## Per tornare alla configurazione normale

```json
{"NAME":"RomHack Badge","GPIO":[32,0,6210,1376,8832,8800,4704,8864,0,800,9376,704,736,672,0,768,608,640,0,0,0,992,0,0,0,0,0,0,0,0,0,0,7808,6272,7776,7840,0,0],"FLAG":0,"BASE":1}
```

(GPIO21 torna `Backlight`, e i LED tornano su `Power1`.) E' il template di
[`romhack-badge-template.json`](romhack-badge-template.json), **provato il 3
dicembre**: con il descrittore caricato, `Backlight` accende lo schermo,
`Power2` lo spegne e lo riaccende, `DisplayDimmer` ne regola la luce.
