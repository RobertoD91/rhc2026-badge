# ---------------------------------------------------------------------------
# ES8156 per il badge RomHack Camp 2026, in Berry
#
# PERCHE' ESISTE QUESTO FILE
#
# Tasmota sa parlare I2S, ma il codec audio del badge va **configurato via
# I2C** prima di emettere un suono, e un driver ES8156 in Tasmota non c'e'.
# Finche' nessuno lo scrive, dall'I2S escono i dati e dall'altoparlante non
# esce niente. Stessa situazione dell'AW9523B, stessa soluzione: Berry.
#
# STATO: **PROVATO sul badge (dicembre 2026).** Dall'altoparlante si sentono
# le melodie di I2SRtttl e la voce di I2SSay. La sequenza di registri e'
# quella del driver `es8156` di ESPHome, ricontrollata registro per registro
# anche contro il driver Espressif (esp_codec_dev): stessi valori, stesso
# ordine.
#
# E ANCHE SE FUNZIONA, DA SOLO NON BASTA
#
# Questo file accende e configura il codec. Perche' si senta un suono
# servono altre due cose:
#
#   1. l'amplificatore acceso: `badge.amp(true)` da `aw9523.be`, che accende
#      anche il boost 5V da cui l'FM8002A dipende;
#   2. **un binario Tasmota compilato con `USE_I2S_AUDIO`**. Il binario
#      ufficiale non ce l'ha (`I2SGain` risponde `Unknown`); quello
#      compilato con la configurazione di build/ si'.
#
# USO
#   1. carica il file nel filesystem di Tasmota
#   2. in `autoexec.be`, DOPO la riga di aw9523.be:  load("es8156.be")
#   3. riavvia
#
# Lato Tasmota, una volta sola (la configurazione I2S si legge all'avvio):
#   I2SConfig {"Tx":{"SlotConfig":2,"Gain":80}}
#   Restart 1
# SlotConfig 2 e' il formato I2S "Philips", come qui. Il guadagno parte da
# 10, quasi muto, e va messo in I2SConfig: con `I2SGain 80` al riavvio torna
# 10 (provato).
# Il driver di Tasmota parla sempre I2S semplice, da master, con MCLK a
# 256 x fs sul GPIO10: il codec lo configura solo questo file.
#
# Per sentire qualcosa senza file:
#   I2SRtttl beep:d=4,o=5,b=120:a,p,a6
#   I2SSay hello
#
# Dalla consolle Berry:
#   codec.volume(80)     volume in percentuale (100 = 0 dB)
#   codec.mute(true)     silenzia / riattiva
#   codec.dump()         rilegge i registri chiave, per vedere se e' vivo
# ---------------------------------------------------------------------------

import global

var ES_ADDR = 0x08

class ES8156
  var w

  # La sequenza di avvio, registro per registro. Ogni riga ha il suo perche'
  # accanto: sono stati copiati dal driver ESPHome e valgono piu' dei numeri.
  static INIT = [
    # REG02 MODE CONFIG 1: bit 2 SOFT_MODE_SEL = 1, cioe' volume e mute si
    # controllano via I2C invece che dai piedini.
    [0x02, 0x04],
    # REG20/21/23: catena analogica, livello di bias ~120%, VMID a VDDA/2.
    [0x20, 0x2A],
    [0x21, 0x3C],
    # REG22: modalita' LINE OUT (HPSW = 0), uscita non silenziata.
    # Sul badge va bene cosi': il jack cuffie prende le uscite di linea
    # direttamente, e HPCOM non e' cablato. Vedi ../HARDWARE.md.
    [0x22, 0x00],
    # REG24: VREFBUF, HPCOM e DACVRP in bassa potenza, DAC a potenza piena.
    [0x24, 0x07],
    [0x23, 0x00],
    # REG0A/0B: transizioni veloci della macchina a stati.
    [0x0A, 0x01],
    [0x0B, 0x01],
    # REG11: formato. Bit 2:0 = 0 -> I2S, bit 6:4 = 0 -> parola da 24 bit.
    # Lo stream e' a 16 bit, che sarebbe 0x30; ESPHome lascia 0x00. Provati
    # entrambi sotto Tasmota: si sente comunque, quindi si tiene 0x00.
    [0x11, 0x00],
    # REG19: equalizzatore spento.
    [0x19, 0x20],
    # REG0D: convertitore parallelo-seriale.
    [0x0D, 0x14],
    [0x09, 0x00],
    # REG18: instradamento stereo L->L, R->R, nessuna inversione.
    # Nota per il badge: l'altoparlante prende solo ROUTP, quindi in
    # altoparlante si sente il canale DESTRO. Volendo il mono su entrambi,
    # qui va 0x20 (bit 5:4 = 2, cioe' R su tutti e due).
    [0x18, 0x00],
    # REG08: tutti i clock interni abilitati.
    [0x08, 0x3F],
    # REG00: reset digitale, poi macchina a stati accesa.
    [0x00, 0x02],
    [0x00, 0x03],
    # REG25: blocchi analogici alimentati.
    [0x25, 0x20],
  ]

  def init()
    self.w = tasmota.wire_scan(ES_ADDR)
    if self.w == nil
      print("ES8156: non trovato a 0x08. Controlla I2C su GPIO16/17 e il boost 5V.")
      return
    end
    for p : self.INIT
      self.w.write(ES_ADDR, p[0], p[1], 1)
    end
    self.volume(90)
    print("ES8156: inizializzato")
  end

  # REG14: volume digitale, 0.5 dB per passo: 0x00 = -95.5 dB (muto),
  # 0xBF = 0 dB, 0xFF = +32 dB. ESPHome mappa 0..100% su tutto 0..255, e
  # cosi' sopra il 75% aggiunge guadagno e un audio a piena scala satura.
  # Qui 100% = 0 dB e ogni punto vale 0.5 dB: 70% = -15 dB, 0 = muto.
  def volume(pct)
    if self.w == nil return end
    if pct < 0 pct = 0 end
    if pct > 100 pct = 100 end
    self.w.write(ES_ADDR, 0x14, pct == 0 ? 0 : 0x5B + pct, 1)
  end

  # REG13: i bit 1 e 2 silenziano i due canali.
  def mute(on)
    if self.w == nil return end
    var r = self.w.read(ES_ADDR, 0x13, 1)
    if on
      r = r | 0x06
    else
      r = r & 0xF9
    end
    self.w.write(ES_ADDR, 0x13, r, 1)
  end

  # Gancio del driver I2S di Tasmota: prima e dopo ogni suono (I2SPlay,
  # I2SRtttl, I2SSay...) manda a Berry l'evento "audio" con cmd "power" e
  # idx 1 o 0 (xdrv_42_0_i2s_audio_idf51.ino, I2SAudioPower). Qui accende
  # l'amplificatore solo mentre suona: acceso a vuoto consuma e fischia.
  def audio(cmd, idx, payload, raw)
    if cmd == "power" && global.contains("badge")
      global.badge.amp(idx == 1)
    end
  end

  # Rilegge qualche registro: serve a distinguere "il codec non risponde"
  # da "risponde ma non esce audio", che sono due guasti diversi.
  def dump()
    if self.w == nil
      print("ES8156: nessun dispositivo")
      return
    end
    for r : [0x00, 0x08, 0x13, 0x14, 0x22, 0x25]
      print(format("  REG%02X = 0x%02X", r, self.w.read(ES_ADDR, r, 1)))
    end
  end
end

codec = ES8156()

# Registrato come driver, cosi' riceve l'evento "audio" e accende e spegne
# l'amplificatore da solo attorno a ogni suono. Fuori dai suoni resta spento;
# a mano: `badge.amp(true)`.
tasmota.add_driver(codec)
