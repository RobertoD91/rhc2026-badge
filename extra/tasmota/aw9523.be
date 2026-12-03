# ---------------------------------------------------------------------------
# AW9523B per il badge RomHack Camp 2026, in Berry
#
# PERCHE' ESISTE QUESTO FILE
#
# Tasmota non ha un driver per l'AW9523B. Ne ha per PCF8574, MCP23xxx e altri
# expander, ma non per questo. E sull'AW9523B del badge stanno:
#
#   - otto tasti su undici
#   - il reset del display
#   - il rilevamento della microSD
#   - TUTTE E QUATTRO le alimentazioni commutate
#
# L'ultima riga e' quella che conta. Senza accendere il boost 5V (P1.2), i LED
# non si illuminano, perche' il MOSFET che li alimenta (P1.7) sta a valle del
# boost. Quindi senza questo file, su Tasmota, un template da solo non accende
# nemmeno i LED.
#
# Berry e' l'interprete integrato in Tasmota: parla I2C grezzo e non richiede
# di ricompilare il firmware. E' la via piu' breve per avere l'expander.
#
# STATO: **PROVATO SUL BADGE.** I registri e la mappa dei pin vengono dal
# driver originale del badge (`Drivers/aw9523b-module/source/aw9523b.cpp`) e
# dal suo devicetree. Scritto senza poterlo eseguire, poi confermato
# sull'hardware: alimentazioni, LED, otto tasti su otto, card detect, reset
# del display, rail NFC e amplificatore audio. Vedi README.md.
#
# USO
#   1. carica questo file nel filesystem di Tasmota (Consolle > Gestione file)
#   2. crea o modifica `autoexec.be` con dentro:  load("aw9523.be")
#   3. riavvia
#
# Poi, dalla consolle Berry:
#   badge.leds_on()        accende boost 5V e rail LED, nell'ordine giusto
#   badge.display_reset()  impulso di reset al pannello
#   badge.amp(true)        accende l'amplificatore audio
#   badge.rfid(true)       alimenta il lettore NFC
#   badge.keys()           ritorna la maschera a 16 bit dei tasti premuti
# ---------------------------------------------------------------------------

var AW_ADDR = 0x58

# Registri, da aw9523b.cpp del firmware del badge.
# ATTENZIONE alla convenzione del registro di configurazione: qui
# **1 = ingresso, 0 = uscita**, che e' l'inverso della maggior parte degli
# altri expander. Chi adatta questo codice da un driver PCF8574 inverte i bit
# senza accorgersene e si ritrova con tutti i pin al contrario.
var REG_INPUT_P0  = 0x00
var REG_INPUT_P1  = 0x01
var REG_OUTPUT_P0 = 0x02
var REG_OUTPUT_P1 = 0x03
var REG_CONFIG_P0 = 0x04
var REG_CONFIG_P1 = 0x05
var REG_ID        = 0x10   # deve leggere 0x23
var REG_GCR       = 0x11   # bit 4: 0 = P0 open-drain (default), 1 = push-pull

var GCR_P0_PUSH_PULL = 0x10

# Mappa dei pin, dal devicetree del badge. Numerazione lineare:
# 0..7 = P0.0..P0.7, 8..15 = P1.0..P1.7.
#
#   P0.0  0  tasto B (ENTER/conferma)      attivo basso
#   P0.1  1  tasto PLAY                    attivo basso
#   P0.2  2  tasto DESTRA                  attivo basso
#   P0.3  3  tasto GIU                     attivo basso
#   P0.4  4  non collegato
#   P0.5  5  tasto SINISTRA                attivo basso
#   P0.6  6  tasto SU                      attivo basso
#   P0.7  7  shutdown amplificatore        USCITA, attivo basso
#   P1.0  8  tasto PREV                    attivo basso
#   P1.1  9  tasto A (indietro)            attivo basso
#   P1.2 10  abilitazione boost 5V         USCITA
#   P1.3 11  microSD presente              ingresso, basso = inserita
#   P1.4 12  alimentazione lettore NFC     USCITA, 50 ms di startup
#   P1.5 13  non usato
#   P1.6 14  reset del display             USCITA
#   P1.7 15  abilitazione rail LED         USCITA, dipende dal boost

# Configurazione: 1 = ingresso, 0 = uscita.
# P0: bit 0-6 ingressi (tasti + non collegati), bit 7 uscita (amplificatore).
var CFG_P0 = 0x7F
# P1: bit 0,1,3,5 ingressi; bit 2,4,6,7 uscite.
var CFG_P1 = 0x2B

class Badge
  var w          # oggetto I2C
  var out0       # copia locale di OUTPUT_P0: l'expander non si rilegge
  var out1       # idem per OUTPUT_P1

  def init()
    self.w = tasmota.wire_scan(AW_ADDR)
    if self.w == nil
      print("AW9523: non trovato a 0x58. Controlla che I2C sia su GPIO16/17 nel template.")
      return
    end

    var id = self.w.read(AW_ADDR, REG_ID, 1)
    if id != 0x23
      print(format("AW9523: ID inatteso 0x%02X (atteso 0x23) - continuo lo stesso", id))
    end

    # P0 esce dal reset in open-drain e cosi' non puo' pilotare un'uscita
    # attiva alta. Il driver originale lo commuta a push-pull senza condizioni,
    # e qui si fa lo stesso.
    #
    # Nota: i registri LEDMODE (0x12/0x13) NON vanno toccati. Il valore di
    # reset e' gia' la modalita' GPIO - il driver del badge non li scrive mai,
    # ed e' la prova che non serve.
    var gcr = self.w.read(AW_ADDR, REG_GCR, 1)
    self.w.write(AW_ADDR, REG_GCR, gcr | GCR_P0_PUSH_PULL, 1)

    # Stato iniziale delle uscite, PRIMA di dichiararle tali: cosi' non si
    # genera un impulso spurio nel momento in cui il pin diventa uscita.
    #
    # Si parte dal valore che il latch ha GIA', invece che da zero. Il motivo
    # e' un errore che questo file ha fatto davvero: la versione precedente
    # scriveva OUTPUT_P1 = 0x00, cioe' portava BASSO il reset del pannello
    # (P1.6) ~150 ms dopo che uDisplay l'aveva inizializzato. Il pannello
    # tornava in reset - quindi spento, in sleep - e non ne usciva piu',
    # perche' `DisplayText [i]` su un TFT NON rimanda la sequenza di
    # inizializzazione (vedi uDisplay::DisplayInit, ramo non-epaper: fa solo
    # rotazione, colori e fillScreen). Effetto: un'immagine per un istante
    # all'avvio, poi schermo spento per sempre, con il log che dice
    # "ILI9341 initialized" e tutti i comandi di disegno accettati.
    #
    # Regola: **questo file non tocca mai il reset del pannello**. P1.6 viene
    # forzato ALTO (rilasciato) e basta.
    var cur0 = self.w.read(AW_ADDR, REG_OUTPUT_P0, 1)
    var cur1 = self.w.read(AW_ADDR, REG_OUTPUT_P1, 1)
    # P0: amplificatore spento. E' attivo basso, quindi "spento" = bit a 1.
    self.out0 = cur0 | 0x80
    # P1: quello che c'e' gia', piu' il reset del pannello rilasciato.
    self.out1 = cur1 | 0x40
    self.w.write(AW_ADDR, REG_OUTPUT_P0, self.out0, 1)
    self.w.write(AW_ADDR, REG_OUTPUT_P1, self.out1, 1)

    self.w.write(AW_ADDR, REG_CONFIG_P0, CFG_P0, 1)
    self.w.write(AW_ADDR, REG_CONFIG_P1, CFG_P1, 1)

    print("AW9523: inizializzato")
  end

  # Scrive un singolo bit di P1 tenendo la copia locale allineata.
  def set1(bit, on)
    if self.w == nil return end
    if on
      self.out1 = self.out1 | (1 << bit)
    else
      self.out1 = self.out1 & (0xFF - (1 << bit))
    end
    self.w.write(AW_ADDR, REG_OUTPUT_P1, self.out1, 1)
  end

  def set0(bit, on)
    if self.w == nil return end
    if on
      self.out0 = self.out0 | (1 << bit)
    else
      self.out0 = self.out0 & (0xFF - (1 << bit))
    end
    self.w.write(AW_ADDR, REG_OUTPUT_P0, self.out0, 1)
  end

  # Boost 5V: P1.2. Il devicetree gli da' 2 ms di startup.
  def boost(on)
    self.set1(2, on)
    if on tasmota.delay(5) end
  end

  # Rail dei LED: P1.7, MOSFET a valle del boost. Accenderlo senza il boost
  # non fa niente, quindi `leds_on()` fa i due passi nell'ordine giusto.
  def leds_on()
    self.boost(true)
    self.set1(7, true)
  end

  def leds_off()
    self.set1(7, false)
  end

  # Amplificatore audio: P0.7, SHUTDOWN attivo basso. Pin basso = acceso.
  # Vuole il boost 5V, che alimenta l'FM8002A.
  def amp(on)
    if on self.boost(true) end
    self.set0(7, !on)
  end

  # Lettore NFC: P1.4. Il devicetree chiede 50 ms di startup e almeno 10 ms
  # di spegnimento fra due accensioni.
  def rfid(on)
    self.set1(4, on)
    if on tasmota.delay(50) end
  end

  # Reset del display: P1.6. Impulso basso, poi rilascio.
  # Da chiamare PRIMA di inizializzare il pannello, altrimenti l'ILI9341 resta
  # in reset e il display non parte - e' il guasto piu' probabile su Tasmota.
  def display_reset()
    self.set1(6, false)
    tasmota.delay(10)
    self.set1(6, true)
    tasmota.delay(120)
  end

  # Maschera a 16 bit dei tasti premuti. I tasti sono attivi bassi, quindi si
  # legge e si inverte; restano a 1 solo i bit premuti, con la numerazione
  # lineare della tabella qui sopra.
  def keys()
    if self.w == nil return 0 end
    var p0 = self.w.read(AW_ADDR, REG_INPUT_P0, 1)
    var p1 = self.w.read(AW_ADDR, REG_INPUT_P1, 1)
    var raw = ((0xFF - p1) << 8) | (0xFF - p0)
    # i bit che non sono tasti vanno mascherati via:
    # P0.4 e P0.7, P1.2..P1.7
    return raw & 0x036F
  end

  # microSD inserita: P1.3, basso = presente.
  def sd_present()
    if self.w == nil return false end
    var p1 = self.w.read(AW_ADDR, REG_INPUT_P1, 1)
    return (p1 & 0x08) == 0
  end
end

badge = Badge()

# All'avvio: alimentazioni su, nell'ordine che il devicetree prescrive.
#
# NON si chiama display_reset() qui. Il pannello l'ha gia' inizializzato
# uDisplay prima che questo file girasse, e resettarlo adesso lo spegnerebbe
# senza che nessuno lo riaccenda. display_reset() resta disponibile per
# chi vuole usarlo a mano, sapendo che dopo serve un riavvio.
badge.leds_on()

# ---------------------------------------------------------------------------
# Tasti come eventi Tasmota
#
# Pubblica un evento `Badge#Key=<n>` a ogni pressione, usabile dalle regole:
#   Rule1 ON Badge#Key=0 DO Power1 TOGGLE ENDON
# dove <n> e' il numero di pin lineare (0 = tasto B, 9 = tasto A, ecc).
#
# Il tasto BOOT (GPIO0, NEXT) NON passa di qui: quello e' un GPIO diretto del
# SoC e lo gestisce Tasmota come Button1, dal template.
# ---------------------------------------------------------------------------

#
# Si usa un driver con `every_100ms` e non un cron: il cron di Tasmota ha
# granularita' di un secondo, che per dei tasti vuol dire perdere la meta'
# delle pressioni.

class BadgeKeys : Driver
  var last

  def init()
    self.last = 0
  end

  def every_100ms()
    var k = badge.keys()
    if k == self.last return end
    var i = 0
    while i < 16
      var m = 1 << i
      if (k & m) && !(self.last & m)
        tasmota.publish_result(format('{"Badge":{"Key":%d}}', i), "RESULT")
      end
      i += 1
    end
    self.last = k
  end
end

badge_keys = BadgeKeys()
tasmota.add_driver(badge_keys)
