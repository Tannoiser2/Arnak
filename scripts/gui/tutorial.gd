## Tutorial guidato: una partita contro l'IA facile in cui i primi turni sono spiegati passo passo.
## Nei passi con una mossa suggerita il tavolo accetta solo quella; gli altri passi si leggono e si va avanti.
extends RefCounted

var passi: Array = []
var indice := 0
var pannello: PanelContainer
var testo: Label
var avanti: Button
var tav = null

func _carta_base(o: Dictionary, base: String) -> bool:
	return o.get("tipo", "") == "carta" and str(o.get("carta", "")).begins_with(base)

func inizia(t) -> void:
	tav = t
	passi = [
		{"t": "Benvenuto ad Arnak! Al centro c'è il tabellone: in alto la fila delle carte da comprare, sull'isola i siti dove mandare gli archeologi, a destra il percorso di ricerca che porta al Tempio Perduto. A destra vedi gli assistenti da reclutare, la tua plancia con le risorse e la tua mano.", "avanti": true},
		{"t": "Le carte sono i comandi: toccale per usarle. Tieni premuta una carta (o passaci sopra col mouse) per vederla in grande. Gli elementi che puoi usare adesso sono bordati d'oro.", "avanti": true},
		{"t": "Gioca una carta Esplorazione: ha il lampo, quindi è un'azione gratuita e non consuma l'azione principale. Ti dà una bussola.", "cond": func(o): return _carta_base(o, "0021")},
		{"t": "Bene! Ora gioca un Finanziamento: anche questa è gratuita e ti dà una moneta.", "cond": func(o): return _carta_base(o, "0020")},
		{"t": "Adesso l'azione principale: manda un archeologo a scavare in un sito di campo, in basso sul tabellone. Tocca un sito evidenziato. Poi paga il viaggio toccando una carta con lo stivale (anche la Paura va bene).", "cond": func(o): return o.get("tipo", "") == "scava"},
		{"t": "Hai fatto l'azione principale e ricevuto l'effetto del sito. Puoi ancora usare azioni gratuite; quando hai finito tocca «Termina il turno».", "cond": func(o): return o.get("id", "") == "fine" or o.get("gratis", false)},
		{"t": "Ora gioca il Prof. Kutil. Nel tuo prossimo turno prova a comprare un oggetto dalla fila: costa monete (in basso a sinistra sulla carta) e va in fondo al tuo mazzo, così lo userai dal prossimo round.", "avanti": true},
		{"t": "Compra un oggetto toccandolo nella fila (se non hai abbastanza monete, fai un'altra azione principale: scava o gioca una carta).", "cond": func(o): return o.get("tipo", "") in ["compra", "scava", "carta", "scopri", "ricerca"]},
		{"t": "Quando avrai 3 bussole potrai scoprire un sito di livello I: prenderai l'idolo e si risveglierà un guardiano. Gli idoli valgono 3 punti e si possono mettere sulla plancia per un effetto.", "avanti": true},
		{"t": "La ricerca è la principale fonte di punti: tocca una casella evidenziata sul percorso a destra quando hai tavolette, punte di freccia e gioielli. Il quaderno ti fa prendere gli assistenti: prendine uno presto!", "avanti": true},
		{"t": "Quando hai finito le cose utili, passa. A fine round recuperi gli archeologi (una Paura per ogni guardiano sul tuo sito), rimescoli le carte giocate in fondo al mazzo e la fila avanza. Buona spedizione: da qui prosegui da solo! Il regolamento completo è nel menu.", "avanti": true, "ultimo": true},
	]
	indice = 0
	pannello = PanelContainer.new()
	pannello.add_theme_stylebox_override("panel", Stile.riquadro(Color(0.96, 0.9, 0.74, 0.97), Stile.ORO, 14, 4))
	pannello.mouse_filter = Control.MOUSE_FILTER_STOP
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	pannello.add_child(vb)
	var tit := Stile.etichetta("Tutorial", 26, Stile.INCHIOSTRO, "titolo")
	vb.add_child(tit)
	testo = Stile.etichetta("", 21, Stile.INCHIOSTRO, "medio")
	testo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	testo.custom_minimum_size = Vector2(560, 0)
	vb.add_child(testo)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	vb.add_child(h)
	avanti = Stile.pulsante("Avanti", 20)
	avanti.pressed.connect(_avanza)
	h.add_child(avanti)
	var esci := Stile.pulsante("Chiudi il tutorial", 18)
	esci.pressed.connect(func(): pannello.queue_free(); tav.tutorial = null)
	h.add_child(esci)
	t.add_child(pannello)

func _avanza() -> void:
	if indice < passi.size() and passi[indice].get("ultimo", false):
		pannello.queue_free()
		tav.tutorial = null
		return
	indice += 1
	aggiorna(tav)

func aggiorna(t) -> void:
	if not is_instance_valid(pannello) or indice >= passi.size():
		return
	var p: Dictionary = passi[indice]
	# se la mossa suggerita non è possibile, salta il passo
	if p.has("cond"):
		var r: Dictionary = t.m.richiesta()
		if not r.is_empty() and r["gestore"] == "menu" and int(r["giocatore"]) == 0:
			var possibile := false
			for o in r["opzioni"]:
				if p["cond"].call(o):
					possibile = true
			if not possibile:
				indice += 1
				aggiorna(t)
				return
	testo.text = p["t"]
	avanti.visible = p.get("avanti", false)
	pannello.reset_size()
	pannello.position = Vector2(t.vista.position.x + 20, t.size.y - pannello.size.y - 20)

func consenti(t, o: Dictionary) -> bool:
	if not is_instance_valid(pannello) or indice >= passi.size():
		return true
	var p: Dictionary = passi[indice]
	var r: Dictionary = t.m.richiesta()
	if r.is_empty() or r["gestore"] != "menu":
		return true
	if p.get("avanti", false):
		return true
	if p.has("cond"):
		if p["cond"].call(o):
			indice += 1
			return true
		testo.text = p["t"] + "\n(Segui il suggerimento per continuare.)"
		return false
	return true
