# ---------------------------------------------------------------------------
# autoexec.be - eseguito da Tasmota a ogni avvio
#
# Va caricato nel filesystem flash del badge con questo nome esatto: e' quello
# che l'interprete Berry cerca all'avvio.
#
# IL PROBLEMA DI FONDO: TRE COSE ALL'AVVIO NON SONO IN ORDINE
#
# Il reset del display (P1.6) e l'alimentazione del lettore NFC (P1.4) stanno
# sull'expander AW9523B, che solo questo file sa pilotare. Ma i driver di
# Tasmota partono PRIMA di questo file. Dal log d'avvio del badge:
#
#   00:00:00.651  DSP: ILI9341 initialized
#   00:00:00.776  MFR: RC522 Rfid Reader detected ...
#   00:00:00.826  AW9523: inizializzato              <- questo file
#
# Quindi i due driver trovano l'expander com'era al giro precedente.
#
# - Su un RIAVVIO SOFTWARE va bene, perche' l'AW9523B **mantiene i registri**
#   ("The expander clears its configuration only on a power cycle", dal
#   firmware originale): il reset e' gia' rilasciato e il rail gia' acceso.
# - A CORRENTE TOLTA no: l'expander riparte da zero, e i driver sondano un
#   pannello e un lettore che non sono pronti.
#
# Ne' uDisplay ne' il driver RC522 hanno un comando per ripetere
# l'inizializzazione dall'esterno. (Per il display sembrava esserci,
# `DisplayText [i]`, ma su un TFT rifa' solo rotazione, colori e
# fillScreen: non rimanda la sequenza al controller. Verificato nel
# sorgente, uDisplay::DisplayInit.)
#
# LA SOLUZIONE: dopo un avvio a freddo, si sistema l'expander e si riavvia UNA
# volta. Al secondo giro l'expander ha gia' tutto a posto quando i driver
# partono. Dopo un riavvio software questo blocco non fa niente, quindi non
# c'e' rischio di ciclo.
#
# PROVATO il 2 dicembre: riacceso senza USB dopo ore spento, il badge ha
# riavviato una volta da solo ("Software reset CPU" a 34 s dall'avvio) e
# poi il display ha funzionato.
# ---------------------------------------------------------------------------

# L'expander: alimentazioni e tasti. NON tocca il reset del display: lo forza
# solo alto (rilasciato). Deve stare per primo.
load("aw9523.be")

# Si scrive `global.badge` e non `badge`: Berry **compila tutto il file prima
# di eseguirne la prima riga**, e in quel momento la globale `badge` non esiste
# ancora - la crea `aw9523.be`, che gira dopo. Con `badge.rfid(true)` l'avvio
# fallisce con "syntax_error - 'badge' undeclared" e non viene eseguito NIENTE
# di questo file.
import global
import string

# Alimentazione del lettore NFC, con i 50 ms di startup del devicetree.
global.badge.rfid(true)

# Avvio a freddo -> un riavvio, perche' i driver ritrovino l'expander pronto.
var motivo = ""
var st = tasmota.cmd("Status 1", true)
if isinstance(st, map) && st.contains("StatusPRM")
  motivo = st["StatusPRM"]["RestartReason"]
end
if string.find(string.tolower(motivo), "power on") >= 0
  print("BADGE: avvio a freddo (" + motivo + "), riavvio una volta per display e NFC")
  tasmota.cmd("Restart 1", true)
end

# Il codec audio, provato il 3 dicembre: scala RTTTL e voce di I2SSay si
# sentono. Serve un binario con USE_I2S_AUDIO (quello in build/ ce l'ha) e
# una volta sola `I2SConfig {"Tx":{"SlotConfig":2}}`, vedi README.md. Se il
# codec non risponde il file lo dice e basta.
load("es8156.be")

# La schermata di stato: IP, Wi-Fi, batteria, temperatura, memoria, ultimo
# tag NFC. In grafica (grafica.be) se il firmware ha LVGL, altrimenti solo
# testo (schermo.be). Facoltativa: se i file non ci sono, non succede niente.
import path
var ha_lvgl = false
try
  import lv
  ha_lvgl = true
except ..
end
if ha_lvgl && path.exists("grafica.be")
  load("grafica.be")
elif path.exists("schermo.be")
  load("schermo.be")
end

# Prova automatica dei descrittori del display (PROVA-DISPLAY.md): riparte
# da sola dopo ogni riavvio SE il file esiste nel filesystem. A fine giro si
# cancella da sola, quindi nell'uso normale questo blocco non fa niente.
if path.exists("prova-varianti.be")
  load("prova-varianti.be")
end
