# ---------------------------------------------------------------------------
# schermo.be - schermata di stato per il display del badge
#
# Disegna su sfondo nero, con una barra rossa in alto:
#
#   IP        indirizzo sulla rete Wi-Fi
#   WiFi      segnale in dBm e qualita'
#   Batteria  tensione della cella, stimata dall'ADC su GPIO6
#   Temp      temperatura interna dell'ESP32 (serve `SetOption146 1`)
#   RAM       memoria libera, interna e PSRAM
#   Uptime    da quanto e' acceso
#   NFC       UID dell'ultimo tag letto, con un bip
#
# e in fondo l'ora (grande), la data (piccola) e se c'e' la microSD. Si
# aggiorna ogni 5 secondi e ridisegna solo le righe che cambiano, cosi' lo
# schermo non lampeggia.
#
# Funziona con il firmware attuale, senza LVGL: usa solo `DisplayText`.
#
# USO
#   carica il file nel filesystem e, in autoexec.be, DOPO aw9523.be:
#     load("schermo.be")
#   Dalla consolle Berry:
#     schermo.ferma()        smette di aggiornare (lo schermo resta com'e')
#     schermo.riparti()      ridisegna tutto e riprende
#
# La batteria e' una STIMA: lettura grezza a 12 bit x 3,3 V / 4095 x 4,252,
# il partitore del devicetree. Il fondo scala vero dell'ADC non e' calibrato
# (vedi README.md, "La batteria"), quindi conta piu' l'andamento della cifra.
# ---------------------------------------------------------------------------

import json
import global

class Schermo
  # Colori RGB565, in decimale come li vuole DisplayText.
  static NERO = 0
  static BIANCO = 65535
  static GIALLO = 65504
  static ROSSO = 45056       # il rosso scuro della barra
  static ROSSO_VIVO = 63488
  static VERDE = 2016
  static AZZURRO = 2047
  static GRIGIO = 33808
  static GRIGIO_SCURO = 16904

  static PERIODO = 5000
  static X_VALORE = 112      # i valori partono qui; le etichette a x = 8
  static LARGHEZZA = 17      # caratteri di un valore, a 12 pixel l'uno

  # Etichetta e riga (y) di ogni voce. Il carattere a dimensione 2 e' alto
  # 16 pixel: una riga ogni 24 lascia un po' d'aria.
  static RIGHE = [
    ["IP", 50], ["WiFi", 74], ["Batteria", 98], ["Temp", 122],
    ["RAM", 146], ["Uptime", 170], ["NFC", 194],
  ]

  var ultimi       # testo gia' disegnato per ogni voce
  var uid
  var attivo

  def init()
    self.uid = nil
    tasmota.add_rule("RC522#UID", /v -> self.tag(v))
    self.riparti()
  end

  def dt(s)
    tasmota.cmd("DisplayText " + s, true)
  end

  # La parte fissa: fondo, barra del titolo, etichette, barra in basso.
  def cornice()
    tasmota.cmd("DisplayMode 0", true)
    self.dt(format("[x0y0C%iR320:240][x0y0C%iR320:40]", self.NERO, self.ROSSO))
    self.dt(format("[s2x10y12C%i]ROMHACK CAMP 2026[s1x262y16]Tasmota", self.BIANCO))
    for r : self.RIGHE
      self.dt(format("[s2x8y%iC%i]%s", r[1], self.GIALLO, r[0]))
    end
    self.ultimi = {}
  end

  # Ridisegna una voce solo se il testo e' cambiato: prima un rettangolo
  # nero sopra il vecchio valore, poi il nuovo.
  def valore(y, testo, colore)
    testo = testo[0 .. self.LARGHEZZA - 1]
    if self.ultimi.find(y) == testo return end
    self.ultimi[y] = testo
    self.dt(format("[x%iy%iC%iR%i:16][s2x%iy%iC%i]%s",
      self.X_VALORE, y, self.NERO, 320 - self.X_VALORE, self.X_VALORE, y, colore, testo))
  end

  # Barra in basso: ora grande, data piccola accanto, microSD a destra.
  # Il carattere a dimensione 2 e' largo 12 pixel, a dimensione 1 sei.
  def piede(ora, data, sd)
    var chiave = ora + data + sd
    if self.ultimi.find("piede") == chiave return end
    self.ultimi["piede"] = chiave
    var x_sd = 320 - 8 - size(sd) * 12
    self.dt(format("[x0y216C%iR320:24][s2x8y220C%i]%s[s1x%iy228]%s[s2x%iy220]%s",
      self.GRIGIO_SCURO, self.BIANCO, ora, 8 + size(ora) * 12 + 6, data, x_sd, sd))
  end

  def aggiorna()
    if !self.attivo return end

    var w = tasmota.wifi()
    if w.find("up")
      self.valore(50, w["ip"], self.BIANCO)
      self.valore(74, format("%i dBm  %i%%", w["rssi"], w["quality"]), self.BIANCO)
    else
      self.valore(50, "non connesso", self.ROSSO_VIVO)
      self.valore(74, "-", self.GRIGIO)
    end

    var s = json.load(tasmota.read_sensors())
    if s == nil s = {} end

    var a = s.find("ANALOG")
    if a != nil && a.find("A1") != nil
      var v = a["A1"] / 4095.0 * 3.3 * 4.252
      var c = v >= 3.7 ? self.VERDE : (v >= 3.5 ? self.GIALLO : self.ROSSO_VIVO)
      self.valore(98, format("%.2f V (stima)", v), c)
    else
      self.valore(98, "-", self.GRIGIO)
    end

    var e = s.find("ESP32")
    if e != nil && e.find("Temperature") != nil
      self.valore(122, format("%.1f C (ESP32)", e["Temperature"]), self.BIANCO)
    else
      self.valore(122, "SetOption146 1", self.GRIGIO)
    end

    var m = tasmota.memory()
    self.valore(146, format("%i kB  ps %.1f MB", m["heap_free"], m.find("psram_free", 0) / 1024.0), self.BIANCO)

    var t = tasmota.millis() / 1000
    self.valore(170, format("%id %02i:%02i:%02i", t / 86400, (t / 3600) % 24, (t / 60) % 60, t % 60), self.BIANCO)

    if self.uid == nil
      self.valore(194, "avvicina un tag", self.GRIGIO)
    else
      self.valore(194, self.uid, self.AZZURRO)
    end

    var r = tasmota.rtc()
    var ora = "--:--"
    var data = ""
    if tasmota.time_dump(r["local"])["year"] > 2020
      ora = tasmota.strftime("%H:%M", r["local"])
      data = tasmota.strftime("%d/%m/%Y", r["local"])
    end
    var sd = global.contains("badge") && global.badge.sd_present()
    self.piede(ora, data, sd ? "microSD si" : "microSD no")

    tasmota.set_timer(self.PERIODO, /-> self.aggiorna())
  end

  # Evento del lettore NFC: mostra subito l'UID e fa un bip breve.
  def tag(v)
    self.uid = str(v)
    if self.attivo
      self.valore(194, self.uid, self.AZZURRO)
      tasmota.cmd("I2SRtttl bip:d=16,o=6,b=200:e7,p,a7", true)
    end
  end

  def ferma()
    self.attivo = false
  end

  def riparti()
    self.attivo = false
    self.cornice()
    self.attivo = true
    self.aggiorna()
  end
end

schermo = Schermo()
