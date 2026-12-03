# ---------------------------------------------------------------------------
# grafica.be - schermata di stato in grafica (LVGL)
#
# La stessa idea di schermo.be, ma disegnata con LVGL: riquadri arrotondati,
# icone, una barra per la batteria, caratteri Montserrat di piu' dimensioni.
#
#   +---------------------------------------------+
#   | ROMHACK CAMP 2026            [SD]    12:01  |  barra rossa
#   +---------------------------------------------+
#   | (wifi) 192.168.178.82              -41 dBm  |
#   +--------------+--------------+---------------+
#   | BATTERIA     | ESP32        | MEMORIA       |
#   | 3.92 V       | 31.5 °C      | 196 kB        |
#   | [=======   ] | chip         | PSRAM 5.7 MB  |
#   | stima        |              | su da 1:02:33 |
#   +--------------+--------------+---------------+
#   | NFC  04:A1:B2:C3:D4:E5:F6                   |
#   +---------------------------------------------+
#
# SERVE LA BUILD CON LVGL (tasmota/build/badge-lvgl-ota.bin). Con quella
# base, che non ha LVGL, `autoexec.be` carica invece schermo.be, la
# versione solo testo.
#
# Le avvertenze sono le stesse di schermo.be: la batteria e' una STIMA
# (ADC non calibrato) e la temperatura e' quella del chip, con
# `SetOption146 1`.
#
# Dalla consolle Berry:  grafica.ferma()   grafica.riparti()
# ---------------------------------------------------------------------------

import lv
import json
import global

class Grafica
  static PERIODO = 5000

  # Colori (RGB a 24 bit: LVGL li converte da solo).
  static NERO = 0x000000
  static BIANCO = 0xFFFFFF
  static ROSSO = 0xB00000
  static ROSA = 0xFFB0B0
  static RIQUADRO = 0x1C1C1C
  static BORDO = 0x3A3A3A
  static GRIGIO = 0x9A9A9A
  static VERDE = 0x30D158
  static GIALLO = 0xFFD60A
  static ROSSO_VIVO = 0xFF453A
  static AZZURRO = 0x40C8FF

  var f10, f14, f20, f28
  var scr, st_riquadro
  var ora, sd, wifi_icona, ip, rssi
  var batt, batt_barra, temp, ram, psram, uptime
  var nfc_riquadro, nfc
  var uid, attivo

  def init()
    lv.start()
    try lv.splash_remove() except .. end
    self.f10 = lv.montserrat_font(10)
    self.f14 = lv.montserrat_font(14)
    self.f20 = lv.montserrat_font(20)
    self.f28 = lv.montserrat_font(28)
    self.scr = lv.scr_act()
    self.scr.set_style_bg_color(lv.color(self.NERO), 0)
    self.scr.remove_flag(lv.OBJ_FLAG_SCROLLABLE)

    self.st_riquadro = lv.style()
    self.st_riquadro.set_bg_color(lv.color(self.RIQUADRO))
    self.st_riquadro.set_bg_opa(lv.OPA_COVER)
    self.st_riquadro.set_radius(8)
    self.st_riquadro.set_border_width(1)
    self.st_riquadro.set_border_color(lv.color(self.BORDO))
    self.st_riquadro.set_pad_all(0)

    self.costruisci()
    self.uid = nil
    tasmota.add_rule("RC522#UID", /v -> self.tag(v))
    self.attivo = true
    self.aggiorna()
  end

  # --- mattoncini ---

  def riquadro(x, y, w, h)
    var o = lv.obj(self.scr)
    o.set_pos(x, y)
    o.set_size(w, h)
    o.add_style(self.st_riquadro, 0)
    o.remove_flag(lv.OBJ_FLAG_SCROLLABLE)
    return o
  end

  def scritta(padre, x, y, font, colore, testo)
    var l = lv.label(padre)
    l.set_style_text_font(font, 0)
    l.set_style_text_color(lv.color(colore), 0)
    l.set_pos(x, y)
    l.set_text(testo)
    return l
  end

  # --- la parte fissa ---

  def costruisci()
    # Barra del titolo
    var t = lv.obj(self.scr)
    t.set_pos(0, 0)
    t.set_size(320, 36)
    t.set_style_bg_color(lv.color(self.ROSSO), 0)
    t.set_style_bg_opa(lv.OPA_COVER, 0)
    t.set_style_radius(0, 0)
    t.set_style_border_width(0, 0)
    t.set_style_pad_all(0, 0)
    t.remove_flag(lv.OBJ_FLAG_SCROLLABLE)
    self.scritta(t, 10, 7, self.f20, self.BIANCO, "ROMHACK CAMP")
    self.scritta(t, 160, 12, self.f14, self.ROSA, "2026")
    self.sd = self.scritta(t, 222, 9, self.f14, self.GRIGIO, lv.SYMBOL_SD_CARD)
    self.ora = self.scritta(t, 250, 7, self.f20, self.BIANCO, "--:--")

    # Rete
    var r = self.riquadro(6, 42, 308, 52)
    self.wifi_icona = self.scritta(r, 10, 15, self.f20, self.GRIGIO, lv.SYMBOL_WIFI)
    self.ip = self.scritta(r, 42, 10, self.f28, self.BIANCO, "...")
    self.rssi = self.scritta(r, 242, 30, self.f10, self.GRIGIO, "")

    # Batteria
    var b = self.riquadro(6, 100, 100, 82)
    self.scritta(b, 8, 6, self.f10, self.GRIGIO, "BATTERIA")
    self.batt = self.scritta(b, 8, 20, self.f20, self.BIANCO, "-")
    self.batt_barra = lv.bar(b)
    self.batt_barra.set_pos(8, 50)
    self.batt_barra.set_size(84, 10)
    self.batt_barra.set_range(330, 420)          # centesimi di volt
    self.batt_barra.set_style_bg_color(lv.color(self.BORDO), lv.PART_MAIN)
    self.scritta(b, 8, 66, self.f10, self.GRIGIO, "stima")

    # Temperatura
    var c = self.riquadro(110, 100, 100, 82)
    self.scritta(c, 8, 6, self.f10, self.GRIGIO, "ESP32")
    self.temp = self.scritta(c, 8, 20, self.f20, self.BIANCO, "-")
    self.scritta(c, 8, 50, self.f10, self.GRIGIO, "temperatura")
    self.scritta(c, 8, 64, self.f10, self.GRIGIO, "del chip")

    # Memoria e uptime
    var m = self.riquadro(214, 100, 100, 82)
    self.scritta(m, 8, 6, self.f10, self.GRIGIO, "MEMORIA")
    self.ram = self.scritta(m, 8, 20, self.f20, self.BIANCO, "-")
    self.psram = self.scritta(m, 8, 50, self.f10, self.GRIGIO, "")
    self.uptime = self.scritta(m, 8, 64, self.f10, self.GRIGIO, "")

    # NFC
    self.nfc_riquadro = self.riquadro(6, 188, 308, 46)
    self.scritta(self.nfc_riquadro, 10, 16, self.f14, self.GRIGIO, "NFC")
    self.nfc = self.scritta(self.nfc_riquadro, 56, 12, self.f20, self.GRIGIO, "avvicina un tag")
  end

  # --- i valori ---

  def aggiorna()
    if !self.attivo return end

    var rt = tasmota.rtc()
    if tasmota.time_dump(rt["local"])["year"] > 2020
      self.ora.set_text(tasmota.strftime("%H:%M", rt["local"]))
    end
    var sd = global.contains("badge") && global.badge.sd_present()
    self.sd.set_style_text_color(lv.color(sd ? self.VERDE : self.BORDO), 0)

    var w = tasmota.wifi()
    if w.find("up")
      var q = w["rssi"]
      self.ip.set_text(w["ip"])
      self.rssi.set_text(format("%i dBm", q))
      self.wifi_icona.set_style_text_color(lv.color(q > -60 ? self.VERDE : (q > -75 ? self.GIALLO : self.ROSSO_VIVO)), 0)
    else
      self.ip.set_text("non connesso")
      self.rssi.set_text("")
      self.wifi_icona.set_style_text_color(lv.color(self.ROSSO_VIVO), 0)
    end

    var s = json.load(tasmota.read_sensors())
    if s == nil s = {} end

    var a = s.find("ANALOG")
    if a != nil && a.find("A1") != nil
      var v = a["A1"] / 4095.0 * 3.3 * 4.252
      var col = v >= 3.7 ? self.VERDE : (v >= 3.5 ? self.GIALLO : self.ROSSO_VIVO)
      self.batt.set_text(format("%.2f V", v))
      self.batt_barra.set_value(int(v * 100), lv.ANIM_OFF)
      self.batt_barra.set_style_bg_color(lv.color(col), lv.PART_INDICATOR)
    end

    var e = s.find("ESP32")
    if e != nil && e.find("Temperature") != nil
      self.temp.set_text(format("%.1f °C", e["Temperature"]))
    else
      self.temp.set_text("-")
    end

    var m = tasmota.memory()
    self.ram.set_text(format("%i kB", m["heap_free"]))
    self.psram.set_text(format("PSRAM %.1f MB", m.find("psram_free", 0) / 1024.0))
    var t = tasmota.millis() / 1000
    self.uptime.set_text(format("su da %i:%02i:%02i", t / 3600, (t / 60) % 60, t % 60))

    tasmota.set_timer(self.PERIODO, /-> self.aggiorna())
  end

  # Evento del lettore NFC: UID in azzurro, bordo acceso per due secondi, bip.
  def tag(v)
    self.uid = str(v)
    if !self.attivo return end
    self.nfc.set_text(self.uid)
    self.nfc.set_style_text_color(lv.color(self.AZZURRO), 0)
    self.nfc_riquadro.set_style_border_color(lv.color(self.AZZURRO), 0)
    self.nfc_riquadro.set_style_border_width(2, 0)
    tasmota.set_timer(2000, def ()
      self.nfc_riquadro.set_style_border_color(lv.color(self.BORDO), 0)
      self.nfc_riquadro.set_style_border_width(1, 0)
    end)
    tasmota.cmd("I2SRtttl bip:d=16,o=6,b=200:e7,p,a7", true)
  end

  def ferma()
    self.attivo = false
  end

  def riparti()
    if self.attivo return end
    self.attivo = true
    self.aggiorna()
  end
end

grafica = Grafica()
