# Genera data/carte.json per Le Rovine Perdute di Arnak (base + Capi Spedizione + promo).
#
# LINGUAGGIO DEGLI EFFETTI (interpretato da scripts/motore/effetti.gd)
# Un effetto è una lista di passi eseguiti in ordine. Ogni passo è un dizionario con UNA chiave principale:
#   {"g": {"moneta":2,"bussola":1,"tavoletta":1,"freccia":1,"gioiello":1}}   guadagna risorse
#   {"paura": 1}                     prendi una carta Paura nell'area di gioco
#   {"pesca": n}                     pesca n carte (facoltativo)
#   {"pesca_fondo": n}               pesca n carte dal fondo del mazzo
#   {"esilia": n}                    puoi esiliare fino a n carte (mano o area di gioco)
#   {"brucia": 1}                    DEVI mettere una carta dalla mano nell'area di gioco senza effetto (costo)
#   {"scambio": {"paga":{...}, "poi":[passi]}}   facoltativo: paga per ottenere
#   {"o": [[passi],[passi],...]}     scegli una delle opzioni; ogni opzione può avere {"gratis":true} o {"passa":true} come primo passo
#   {"passa": true}                  devi passare (fine dei turni per il round)
#   {"migliora": 1}                  scambio: tavoletta→freccia oppure freccia→gioiello (facoltativo)
#   {"ricarica": n}                  ricarica n assistenti diversi
#   {"scava": {"sconto":["auto"], "sconto_scoperta":{"bussola":2}, "livello":"campo|1|2|qualsiasi", "gratis":true, "attiva_due":true}}
#   {"attiva": {"livello":"campo|1|2|qualsiasi", "libero":true, "occupato":true, "mio":true, "paga_se_liv2":{"bussola":2}, "quanti":2, "diversi":true}}
#   {"ricolloca": {"da":"qualsiasi|campo|1", "a":["campo","1"], "attiva":true}}
#   {"ritira": {"da":"qualsiasi|campo"}}             riporta un archeologo piazzato sulla plancia
#   {"compra": {"tipo":"artefatto|oggetto|qualsiasi", "sconto":{"bussola":3}, "cima_mazzo":true, "esilia_dopo":true}}
#   {"ottieni": {"tipo":"oggetto|artefatto", "dove":"mano|cima|fondo", "da":"fila|esilio"}}
#   {"ricerca": {"segnalino":"quaderno|lente|qualsiasi", "gratis":true, "sconto":{"gioiello":1}, "sconto_alt":[{"freccia":1},{"tavoletta":2}]}}
#   {"sconfiggi": {"gratis":true, "solo_mio_sito":true, "nessun_altro":true}}
#   {"conta": {"ris":"bussola", "per":"guardiani_tot|idoli|archeologi_piazzati", "max":3}}
#   {"viaggio": {"auto":2}}          genera simboli viaggio spendibili in questo turno (auto, barca, aereo, stivale)
#   {"assistente_rifornimento": {"lato":"argento|oro", "quanti":1}}  usa l'effetto di un assistente sulla plancia rifornimento
#   {"speciale": "nome"}             effetto con logica dedicata nel motore (descritto da "testo")
# Chiavi a livello di carta: "gratis":true (azione gratuita), "esilia_se_stessa":true.

import json, os, re

OUT = os.path.join(os.path.dirname(__file__), '..', 'data', 'carte.json')

def G(**k): return {"g": k}
M = lambda n=1: {"moneta": n}

carte = {}
def carta(id_, tipo, nome_en, nome_it, testo, eff, **kw):
    c = {"id": id_, "tipo": tipo, "en": nome_en, "nome": nome_it, "testo": testo, "effetto": eff}
    c.update(kw)
    carte[id_] = c

# ---------------- OGGETTI BASE ----------------
O = "oggetto"
carta("0101",O,"Rope","Corda","Metti in gioco una carta dalla mano senza effetto per pescare 2 carte.",[{"brucia":1},{"pesca":2}])
carta("0102",O,"Ostrich","Struzzo","Pesca 1 carta. Poi scava o scopri un sito con uno sconto di 1 Auto.",[{"pesca":1},{"scava":{"sconto":["auto"]}}])
carta("0103",O,"Watch","Orologio","Azione gratuita: guadagna 2 monete. OPPURE passa per guadagnare 3 monete.",[{"o":[[{"gratis":True},G(moneta=2)],[{"passa":True},G(moneta=3)]]}])
carta("0104",O,"Trowel","Cazzuola","Paga 1 bussola per guadagnare 1 gioiello.",[{"scambio":{"paga":{"bussola":1},"poi":[G(gioiello=1)]}}])
carta("0105",O,"Chronometer","Cronometro","Azione gratuita: guadagna 1 moneta e 1 bussola. OPPURE passa per guadagnare 3 bussole.",[{"o":[[{"gratis":True},G(moneta=1,bussola=1)],[{"passa":True},G(bussola=3)]]}])
carta("0106",O,"Carrier Pigeon","Piccione Viaggiatore","Azione gratuita: guadagna 2 tavolette.",[G(tavoletta=2)],gratis=True)
carta("0107",O,"Horse","Cavallo","Pesca 1 carta, guadagna 1 moneta e 1 bussola.",[{"pesca":1},G(moneta=1,bussola=1)])
carta("0108",O,"Binoculars","Binocolo","Attiva un qualsiasi sito di livello I.",[{"attiva":{"livello":"1"}}])
carta("0109",O,"Flask","Borraccia","Esilia questa carta per pescare 3 carte.",[{"pesca":3}],esilia_se_stessa=True)
carta("0110",O,"Journal","Diario","Esilia questa carta per far avanzare gratis il tuo quaderno.",[{"ricerca":{"segnalino":"quaderno","gratis":True}}],esilia_se_stessa=True)
carta("0111",O,"Dog","Cane","Guadagna 1 bussola. Attiva un sito di campo non occupato.",[G(bussola=1),{"attiva":{"livello":"campo","libero":True}}])
carta("0112",O,"Pickaxe","Piccone","Paga 1 bussola per guadagnare 1 tavoletta e 1 punta di freccia.",[{"scambio":{"paga":{"bussola":1},"poi":[G(tavoletta=1,freccia=1)]}}])
carta("0113",O,"Precision Compass","Bussola di Precisione","Compra un artefatto con uno sconto di 3 bussole; puoi scegliere anche la prima carta del mazzo artefatti.",[{"compra":{"tipo":"artefatto","sconto":{"bussola":3},"cima_mazzo":True}}])
carta("0114",O,"Torch","Torcia","Puoi esiliare una carta. Guadagna 1 tavoletta.",[{"esilia":1},G(tavoletta=1)])
carta("0115",O,"Pack Donkey","Asino da Soma","Pesca 2 carte.",[{"pesca":2}])
carta("0116",O,"Rough Map","Mappa Abbozzata","Esilia questa carta per guadagnare 3 bussole.",[G(bussola=3)],esilia_se_stessa=True)
carta("0117",O,"Sturdy Boots","Scarponi Robusti","Guadagna 1 bussola. Poi scava o scopri un sito con uno sconto di 2 Stivali.",[G(bussola=1),{"scava":{"sconto":["stivale","stivale"]}}])
carta("0118",O,"Airdrop","Lancio Aereo","Esilia questa carta per ottenere gratis un oggetto della fila direttamente in mano.",[{"ottieni":{"tipo":"oggetto","dove":"mano"}}],esilia_se_stessa=True)
carta("0119",O,"Gold Pan","Setaccio d'Oro","Azione gratuita: guadagna 2 monete.",[G(moneta=2)],gratis=True)
carta("0120",O,"Grappling Hook","Rampino","Metti in gioco una carta dalla mano senza effetto per pescare 1 carta; poi puoi esiliare una carta.",[{"brucia":1},{"pesca":1},{"esilia":1}])
carta("0121",O,"Large Backpack","Zaino Capiente","Guadagna 1 moneta. Pesca 1 carta dal fondo del tuo mazzo.",[G(moneta=1),{"pesca_fondo":1}])
carta("0122",O,"Sea Turtle","Tartaruga Marina","Pesca 1 carta. Poi scava o scopri un sito con uno sconto di 1 Barca.",[{"pesca":1},{"scava":{"sconto":["barca"]}}])
carta("0123",O,"Bow and Arrows","Arco e Frecce","Guadagna 1 bussola per ogni guardiano sui siti che occupi e per ogni guardiano sconfitto (massimo 3).",[{"conta":{"ris":"bussola","per":"guardiani_tot","max":3}}])
carta("0124",O,"Lantern","Lanterna","Attiva un qualsiasi sito di campo.",[{"attiva":{"livello":"campo"}}])
carta("0125",O,"Axe","Ascia","Puoi esiliare una carta. Guadagna 1 bussola.",[{"esilia":1},G(bussola=1)])
carta("0126",O,"Brush","Pennello","Guadagna 1 bussola per ogni idolo che possiedi (massimo 3).",[{"conta":{"ris":"bussola","per":"idoli","max":3}}])
carta("0127",O,"Army Knife","Coltellino Militare","Scegli due opzioni diverse: esilia una carta, 1 moneta, 1 bussola, 1 tavoletta.",[{"speciale":"due_diverse","opzioni":[[{"esilia":1}],[G(moneta=1)],[G(bussola=1)],[G(tavoletta=1)]]}])
carta("0128",O,"Theodolite","Teodolite","Guadagna 1 moneta e 1 bussola per ogni tuo archeologo già piazzato sul tabellone.",[G(moneta=1),{"conta":{"ris":"bussola","per":"archeologi_piazzati","max":9}}])
carta("0129",O,"Whip","Frusta","Esilia questa carta per comprare un artefatto con uno sconto di 4 bussole.",[{"compra":{"tipo":"artefatto","sconto":{"bussola":4}}}],esilia_se_stessa=True)
carta("0130",O,"Hat","Cappello","Azione gratuita: guadagna 1 moneta e 1 bussola.",[G(moneta=1,bussola=1)],gratis=True)
carta("0131",O,"Revolver","Rivoltella","Paga 1 bussola per sconfiggere un guardiano su un sito che occupi senza pagarne il costo.",[{"scambio":{"paga":{"bussola":1},"poi":[{"sconfiggi":{"gratis":True,"solo_mio_sito":True}}]}}])
carta("0132",O,"Automobile","Automobile","Azione gratuita: guadagna 2 bussole.",[G(bussola=2)],gratis=True)
carta("0133",O,"Steam Boat","Battello a Vapore","Azione gratuita: guadagna 2 bussole.",[G(bussola=2)],gratis=True)
carta("0134",O,"Fishing Rod","Canna da Pesca","Compra un oggetto con uno sconto di 3 monete; puoi scegliere anche la prima carta del mazzo oggetti.",[{"compra":{"tipo":"oggetto","sconto":{"moneta":3},"cima_mazzo":True}}])
carta("0135",O,"Bear Trap","Tagliola","Esilia questa carta per sconfiggere un guardiano su un sito non occupato da altri giocatori.",[{"sconfiggi":{"gratis":True,"nessun_altro":True}}],esilia_se_stessa=True)
carta("0136",O,"Tent","Tenda","Attiva un sito che occupi. Se è di livello II, devi prima pagare 2 bussole.",[{"attiva":{"livello":"qualsiasi","mio":True,"paga_se_liv2":{"bussola":2}}}])
carta("0137",O,"Hot Air Balloon","Mongolfiera","Esilia questa carta per scavare o scoprire con uno sconto di 1 Aereo; se scopri un nuovo sito hai anche uno sconto di 3 bussole.",[{"scava":{"sconto":["aereo"],"sconto_scoperta":{"bussola":3}}}],esilia_se_stessa=True)
carta("0138",O,"Parrot","Pappagallo","Metti in gioco una carta dalla mano senza effetto per guadagnare 1 gioiello.",[{"brucia":1},G(gioiello=1)])
carta("0139",O,"Machete","Machete","Puoi esiliare una carta. Guadagna 2 bussole.",[{"esilia":1},G(bussola=2)])
carta("0140",O,"Aeroplane","Aeroplano","Scava o scopri con uno sconto di 1 Aereo; se scopri un nuovo sito hai anche uno sconto di 2 bussole.",[{"scava":{"sconto":["aereo"],"sconto_scoperta":{"bussola":2}}}])

# ---------------- ARTEFATTI BASE ----------------
A = "artefatto"
carta("1208",A,"Stone Key","Chiave di Pietra","Riporta un idolo da uno spazio della tua plancia alle casse dei rifornimenti.",[{"speciale":"libera_slot_idolo"}])
carta("0201",A,"Serpent's Gold","Oro del Serpente","Prendi 1 Paura e guadagna 4 monete.",[{"paura":1},G(moneta=4)])
carta("0202",A,"Treasure Chest","Forziere","Pesca 1 carta e guadagna 1 moneta.",[{"pesca":1},G(moneta=1)])
carta("0203",A,"Ornate Hammer","Martello Decorato","Esilia l'oggetto più a destra della fila. Prendi un oggetto qualsiasi dall'esilio e mettilo in fondo al tuo mazzo.",[{"speciale":"martello_decorato"}])
carta("0204",A,"Star Charts","Mappe Stellari","Paga 1 moneta per attivare 2 diversi siti di campo.",[{"scambio":{"paga":{"moneta":1},"poi":[{"attiva":{"livello":"campo","quanti":2,"diversi":True}}]}}])
carta("0205",A,"Crystal Earring","Orecchino di Cristallo","Pesca fino a 3 carte e tienine 1. Puoi rimetterne 1 in cima al mazzo; le altre vanno in gioco senza effetto.",[{"speciale":"orecchino_cristallo"}])
carta("0206",A,"Ritual Dagger","Pugnale Rituale","Puoi esiliare una carta. Guadagna 1 punta di freccia.",[{"esilia":1},G(freccia=1)])
carta("0207",A,"Pathfinder's Staff","Bastone del Pioniere","Ricolloca un tuo archeologo piazzato su un sito di campo o di livello I e attiva quel sito.",[{"ricolloca":{"da":"qualsiasi","a":["campo","1"],"attiva":True}}])
carta("0208",A,"Runes of the Dead","Rune dei Morti","Prendi 1 Paura, guadagna 1 moneta e 3 tavolette.",[{"paura":1},G(moneta=1,tavoletta=3)])
carta("0209",A,"Pathfinder's Sandals","Sandali del Pioniere","Ricolloca un tuo archeologo piazzato su un sito di campo e attiva quel sito.",[{"ricolloca":{"da":"qualsiasi","a":["campo"],"attiva":True}}])
carta("0210",A,"War Club","Mazza da Guerra","Sconfiggi un guardiano su un sito che occupi senza pagarne il costo.",[{"sconfiggi":{"gratis":True,"solo_mio_sito":True}}])
carta("0211",A,"Tigerclaw Hairpin","Fermaglio Artiglio di Tigre","Puoi esiliare una carta. Attiva un sito di campo non occupato.",[{"esilia":1},{"attiva":{"livello":"campo","libero":True}}])
carta("0212",A,"Guardian's Ocarina","Ocarina del Guardiano","Riporta sulla plancia un archeologo piazzato. Per questo round ogni tuo simbolo viaggio vale come Aereo.",[{"ritira":{"da":"qualsiasi","facoltativo":True}},{"speciale":"tutto_aereo"}])
carta("0213",A,"Passage Shell","Conchiglia del Passaggio","Manda gratis un archeologo su un sito di campo. Puoi attivarlo due volte invece di una.",[{"scava":{"livello":"campo","gratis":True,"attiva_due":True}}])
carta("0214",A,"Trader's Scales","Bilancia del Mercante","Puoi fare uno scambio (tavoletta→freccia o freccia→gioiello). Guadagna 3 monete.",[{"migliora":1},G(moneta=3)])
carta("0215",A,"Sundial","Meridiana","Guadagna 2 tavolette. OPPURE passa per guadagnare 1 gioiello.",[{"o":[[G(tavoletta=2)],[{"passa":True},G(gioiello=1)]]}])
carta("0216",A,"Decorated Horn","Corno Decorato","Scambia un tuo assistente con uno disponibile sulla plancia rifornimento: il nuovo è dello stesso livello e pronto.",[{"speciale":"scambia_assistente"}])
carta("0217",A,"Guiding Stone","Pietra Guida","Rivela la prima tessera della pila dei siti di livello I, attivala e mettila in fondo.",[{"speciale":"attiva_pila","livello":"1"}])
carta("0218",A,"Cleansing Cauldron","Calderone Purificatore","Pesca 1 carta. Poi puoi esiliare una carta.",[{"pesca":1},{"esilia":1}])
carta("0219",A,"Trader's Coins","Monete del Mercante","Puoi fare uno scambio (tavoletta→freccia o freccia→gioiello). Guadagna 2 monete.",[{"migliora":1},G(moneta=2)])
carta("0220",A,"Guardian's Crown","Corona del Guardiano","Sposta un guardiano da un sito che occupi a un sito di campo o di livello I non occupato e senza guardiano. Attiva quel sito.",[{"speciale":"corona_guardiano"}])
carta("0221",A,"Obsidian Earring","Orecchino di Ossidiana","Pesca fino a 2 carte dal fondo del mazzo. Tienine 1, l'altra va in gioco senza effetto.",[{"speciale":"orecchino_ossidiana"}])
carta("0222",A,"Serpent Idol","Idolo del Serpente","Prendi 1 Paura e guadagna 1 gioiello.",[{"paura":1},G(gioiello=1)])
carta("0223",A,"Monkey Medallion","Medaglione della Scimmia","Ottieni gratis un oggetto della fila e mettilo in cima al tuo mazzo.",[{"ottieni":{"tipo":"oggetto","dove":"cima"}}])
carta("0224",A,"War Mask","Maschera da Guerra","Guadagna 1 punta di freccia. In questo round non prendi Paura dai guardiani.",[G(freccia=1),{"speciale":"niente_paura_guardiani"}])
carta("0225",A,"Hunting Arrows","Frecce da Caccia","Prendi 1 Paura e guadagna 2 punte di freccia.",[{"paura":1},G(freccia=2)])
carta("0226",A,"Inscribed Blade","Lama Incisa","Fai avanzare la ricerca con uno sconto di 1 freccia oppure di 2 tavolette.",[{"ricerca":{"segnalino":"qualsiasi","sconto_alt":[{"freccia":1},{"tavoletta":2}]}}])
carta("0227",A,"Guiding Skull","Teschio Guida","Paga 1 bussola per rivelare la prima tessera della pila dei siti di livello II, attivarla e metterla in fondo.",[{"scambio":{"paga":{"bussola":1},"poi":[{"speciale":"attiva_pila","livello":"2"}]}}])
carta("0228",A,"Mortar","Mortaio","Puoi esiliare una carta. Guadagna 2 monete.",[{"esilia":1},G(moneta=2)])
carta("0230",A,"Ancient Wine","Vino Antico","Guadagna 1 moneta. Usa il lato oro di un assistente disponibile sulla plancia rifornimento.",[G(moneta=1),{"assistente_rifornimento":{"lato":"oro","quanti":1}}])
carta("0231",A,"Stone Jar","Giara di Pietra","Pesca 1 carta.",[{"pesca":1}])
carta("0232",A,"Coconut Flask","Fiasca di Cocco","Guadagna 2 monete. Usa il lato argento di un assistente disponibile sulla plancia rifornimento.",[G(moneta=2),{"assistente_rifornimento":{"lato":"argento","quanti":1}}])
carta("0233",A,"Idol of Ara-Anu","Idolo di Ara-Anu","Fai avanzare la ricerca con uno sconto di 1 gioiello.",[{"ricerca":{"segnalino":"qualsiasi","sconto":{"gioiello":1}}}])
carta("0234",A,"Sacred Drum","Tamburo Sacro","Metti in gioco una carta dalla mano senza effetto per ricaricare 2 assistenti.",[{"brucia":1},{"ricarica":2}])
carta("0235",A,"Ceremonial Rattle","Sonaglio Cerimoniale","Ricarica un assistente.",[{"ricarica":1}])

# ---------------- PAURA E CARTE INIZIALI BASE ----------------
carta("0000","paura","Fear","Paura","Non ha effetto. Si può usare solo per il suo valore di viaggio. -1 punto.",[])
carta("0020","iniziale","Funding","Finanziamento","Azione gratuita: guadagna 1 moneta.",[G(moneta=1)],gratis=True)
carta("0021","iniziale","Exploration","Esplorazione","Azione gratuita: guadagna 1 bussola.",[G(bussola=1)],gratis=True)

# ---------------- OGGETTI CAPI SPEDIZIONE ----------------
carta("1101",O,"Army Belt","Cinturone Militare","Scegli due opzioni diverse: compra un oggetto con uno sconto di 2 monete, pesca 1 carta, ricarica un assistente.",[{"speciale":"due_diverse","opzioni":[[{"compra":{"tipo":"oggetto","sconto":{"moneta":2}}}],[{"pesca":1}],[{"ricarica":1}]]}])
carta("1102",O,"Parachute","Paracadute","Guadagna 1 bussola. Puoi esiliare questa carta per scavare o scoprire con uno sconto di 2 Aerei.",[G(bussola=1),{"speciale":"paracadute"}])
carta("1103",O,"Cat","Gatto","Guadagna 1 moneta. Puoi attivare un sito di campo occupato.",[G(moneta=1),{"attiva":{"livello":"campo","occupato":True,"facoltativo":True}}])
carta("1104",O,"Goat","Capra","Pesca 1 carta. Poi scava o scopri con uno sconto di 1 Stivale.",[{"pesca":1},{"scava":{"sconto":["stivale"]}}])
carta("1105",O,"Little Monkey","Scimmietta","Azione gratuita: guadagna 2 monete. Puoi esiliare un oggetto dalla fila e rimpiazzarlo.",[G(moneta=2),{"speciale":"esilia_dalla_fila","tipo":"oggetto"}],gratis=True)
carta("1106",O,"Landing Net","Guadino","Azione gratuita: guadagna 2 monete. Per il resto del round, gli oggetti che compri puoi metterli in cima al mazzo.",[G(moneta=2),{"speciale":"guadino"}],gratis=True)
carta("1107",O,"Sieve","Setaccio","Guadagna 1 moneta. Fino a due volte puoi pescare 1 carta e poi metterne in gioco una dalla mano senza effetto.",[G(moneta=1),{"speciale":"setaccio"}])
carta("1108",O,"Fountain Pen","Penna Stilografica","Azione gratuita: guadagna 1 moneta e 1 tavoletta.",[G(moneta=1,tavoletta=1)],gratis=True)
carta("1109",O,"Coffee","Caffè","Guadagna 1 bussola e ricarica un assistente.",[G(bussola=1),{"ricarica":1}])
carta("1110",O,"Hammock","Amaca","Ricolloca un tuo archeologo da un sito di livello I a un sito di campo e attivalo.",[{"ricolloca":{"da":"1","a":["campo"],"attiva":True}}])
carta("1111",O,"Camera","Macchina Fotografica","Attiva un qualsiasi sito di livello I in una fila dove hai un archeologo piazzato.",[{"speciale":"macchina_fotografica"}])
carta("1112",O,"Iron Rations","Razioni di Ferro","Ricarica un assistente. OPPURE guadagna 1 moneta e rendi di nuovo usabile il dono di un guardiano.",[{"o":[[{"ricarica":1}],[G(moneta=1),{"speciale":"ricarica_dono"}]]}])
carta("1113",O,"Shovel","Pala","Compra un artefatto con uno sconto di 2 bussole ed esilialo dopo averne risolto l'effetto.",[{"compra":{"tipo":"artefatto","sconto":{"bussola":2},"esilia_dopo":True}}])
carta("1114",O,"First Aid Kit","Kit di Pronto Soccorso","Guarda le prime 4 carte del mazzo: esiliane fino a 2 oppure tienine 1. Rimetti le altre nell'ordine che vuoi.",[{"speciale":"pronto_soccorso"}])
carta("1115",O,"Airship","Dirigibile","Azione gratuita: guadagna 2 bussole.",[G(bussola=2)],gratis=True)
carta("1116",O,"Hand Lens","Lente Portatile","Scegli 1, 2 o tutte e 3 fra: pesca 1 carta, 1 moneta, 1 tavoletta, a seconda che la tua lente sia avanzata di 2, 4 o 7 righe.",[{"speciale":"lente_portatile"}])
carta("1117",O,"Crowbar","Piede di Porco","Esilia una carta dalla fila e rimpiazzala. Poi puoi comprare un oggetto con 2 monete di sconto o un artefatto con 2 bussole di sconto.",[{"speciale":"esilia_dalla_fila","tipo":"qualsiasi"},{"o":[[{"compra":{"tipo":"oggetto","sconto":{"moneta":2}}}],[{"compra":{"tipo":"artefatto","sconto":{"bussola":2}}}],[]]}])
carta("1118",O,"Tool Box","Cassetta degli Attrezzi","Usa l'effetto di un oggetto della fila. (Se quell'oggetto dice di esiliarsi, esilia invece la Cassetta.)",[{"speciale":"cassetta_attrezzi"}])

# ---------------- ARTEFATTI CAPI SPEDIZIONE ----------------
carta("1201",A,"Divine Riders","Cavalieri Divini","Guadagna 2 tavolette. Per questo round puoi usare il dono di qualsiasi guardiano come uno scambio gratuito.",[G(tavoletta=2),{"speciale":"cavalieri_divini"}])
carta("1202",A,"One-Eyed Statue","Statua Orba","Paga 1 gioiello per guadagnare 2 tavolette e 2 punte di freccia.",[{"scambio":{"paga":{"gioiello":1},"poi":[G(tavoletta=2,freccia=2)]}}])
carta("1203",A,"Guardian's Lute","Liuto del Guardiano","Pesca 1 carta e rendi di nuovo usabile il dono di un guardiano.",[{"pesca":1},{"speciale":"ricarica_dono"}])
carta("1204",A,"Pathfinder's Hat","Cappello del Pioniere","Ricolloca un tuo archeologo da un sito di campo a un altro sito di campo e attivalo.",[{"ricolloca":{"da":"campo","a":["campo"],"attiva":True}}])
carta("1205",A,"Guardian's Fang","Zanna del Guardiano","Gira a faccia in giù un tuo guardiano col dono ancora disponibile per guadagnare 1 moneta e 1 gioiello.",[{"speciale":"zanna_guardiano"}])
carta("1206",A,"Cursed Idol","Idolo Maledetto","Prendi 1 Paura. Usa uno qualsiasi degli effetti degli spazi idolo della tua plancia.",[{"paura":1},{"speciale":"effetto_slot_idolo"}])
carta("1207",A,"Rod of Division","Verga della Separazione","Pesca 2 carte. Puoi metterne in gioco una senza effetto per esiliare una carta e guadagnare 1 moneta.",[{"pesca":2},{"speciale":"verga_separazione"}])
carta("1209",A,"Pedestal","Piedistallo","Rimuovi dal gioco un tuo idolo in uno spazio della plancia per guadagnare 3 monete.",[{"speciale":"piedistallo"}])
carta("1210",A,"Cape of Dawn","Mantello dell'Alba","Se nella tua area di gioco non c'è nessun'altra carta, pesca 2 carte. Altrimenti guadagna 3 monete.",[{"speciale":"mantello_alba"}])
carta("1211",A,"Friendship Medallion","Medaglione dell'Amicizia","Prendi un nuovo assistente e migliorane uno, in qualsiasi ordine. Devono essere due assistenti diversi.",[{"speciale":"medaglione_amicizia"}])
carta("1212",A,"Ruby Candleholder","Candeliere di Rubino","Puoi esiliare una carta e guadagni 1 moneta. OPPURE, se la giochi dalla mano, puoi esiliarla per guadagnare 1 gioiello.",[{"speciale":"candeliere_rubino"}])

# ---------------- PROMO ----------------
carta("9101",O,"Saxophone","Sassofono","Usa l'effetto del lato argento di fino a tre assistenti disponibili sulla plancia rifornimento.",[{"assistente_rifornimento":{"lato":"argento","quanti":3}}])
carta("9201",A,"Soothsayer's Runes","Rune dell'Indovino","Scegli il mazzo di un avversario, prendi una carta qualsiasi e copiane l'effetto. Poi rimettila in cima al suo mazzo.",[{"speciale":"rune_indovino"}])
carta("9102",O,"Rat","Ratto","Riporta sulla plancia un tuo archeologo piazzato su un sito di campo.",[{"ritira":{"da":"campo"}}])
carta("9202",A,"Alicorn","Corno di Unicorno","Paga 1 moneta per sconfiggere un guardiano senza pagarne il costo. Poi giralo a faccia in giù senza usarne il dono.",[{"scambio":{"paga":{"moneta":1},"poi":[{"sconfiggi":{"gratis":True,"solo_mio_sito":True,"dono_usato":True}}]}}])

# ---------------- CARTE INIZIALI DEI CAPI ----------------
I = "iniziale"
# Capitano
carta("1021",I,"Piloting","Pilotaggio","Azione gratuita: guadagna 1 bussola. OPPURE azione gratuita: paga 1 moneta per ottenere 2 Aerei.",[{"o":[[G(bussola=1)],[{"scambio":{"paga":{"moneta":1},"poi":[{"viaggio":["aereo","aereo"]}]}}]]}],gratis=True,capo="capitano")
carta("1022",I,"Transmission","Trasmissione","Azione gratuita in base agli archeologi piazzati: 1+ moneta; 2+ bussola; 3 tavoletta.",[{"speciale":"tabella","conta":"archeologi_piazzati","righe":[[1,[G(moneta=1)]],[2,[G(bussola=1)]],[3,[G(tavoletta=1)]]]}],gratis=True,capo="capitano")
carta("1023",I,"Funding","Finanziamento","Azione gratuita: guadagna 1 moneta.",[G(moneta=1)],gratis=True,capo="capitano")
carta("1024",I,"Hidden Fear","Paura Celata","Non si può giocare per l'effetto. Se viene esiliata, prendi 1 Paura e guadagna 1 bussola. -2 punti.",[],capo="capitano",paura_celata=True)
# Falconiera
carta("1001",I,"Falconry","Falconeria","Azione gratuita: guadagna 1 bussola. OPPURE azione gratuita: fai avanzare l'aquila.",[{"o":[[G(bussola=1)],[{"speciale":"avanza_aquila"}]]}],gratis=True,capo="falconiera")
carta("1002",I,"Tracking","Seguire le Tracce","Azione gratuita: guadagna 1 bussola. E se in questo turno scopri un nuovo sito, puoi pescare 2 guardiani e sceglierne 1.",[G(bussola=1),{"speciale":"tracce"}],gratis=True,capo="falconiera")
carta("1003",I,"Funding","Finanziamento","Azione gratuita: guadagna 1 moneta.",[G(moneta=1)],gratis=True,capo="falconiera")
carta("1004",I,"Animal Bond","Legame Animale","Azione gratuita in base ai guardiani sconfitti: 0+ moneta; 1+ esilia una carta; 3+ moneta e avanza l'aquila.",[{"speciale":"tabella","conta":"guardiani_sconfitti","righe":[[0,[G(moneta=1)]],[1,[{"esilia":1}]],[3,[G(moneta=1),{"speciale":"avanza_aquila"}]]]}],gratis=True,capo="falconiera")
# Baronessa
carta("1017",I,"Research Notes","Appunti di Ricerca","Azione gratuita: guadagna 1 bussola. OPPURE paga 2 monete per guadagnare 1 gioiello.",[{"o":[[{"gratis":True},G(bussola=1)],[{"scambio":{"paga":{"moneta":2},"poi":[G(gioiello=1)]}}]]}],capo="baronessa")
carta("1018",I,"Resourcefulness","Intraprendenza","Azione gratuita in base agli oggetti nella tua area di gioco: 0+ moneta; 1+ bussola; 3+ ricarica un assistente.",[{"speciale":"tabella","conta":"oggetti_in_gioco","righe":[[0,[G(moneta=1)]],[1,[G(bussola=1)]],[3,[{"ricarica":1}]]]}],gratis=True,capo="baronessa")
carta("1019",I,"Special Delivery","Consegna Speciale","Gioca questo effetto quando compri un oggetto per metterlo direttamente in mano. Torna in mano all'inizio di ogni round.",[{"speciale":"consegna_speciale"}],gratis=True,capo="baronessa",consegna=True)
carta("1020",I,"Connections","Conoscenze","Azione gratuita: guadagna 1 moneta. E puoi esiliare l'oggetto più a sinistra della fila e rimpiazzarlo.",[G(moneta=1),{"speciale":"esilia_sinistra_fila"}],gratis=True,capo="baronessa")
# Professore
carta("1009",I,"Arnakology","Arnakologia","Azione gratuita: guadagna 1 bussola. E puoi scambiare un artefatto del tuo archivio con uno della fila.",[G(bussola=1),{"speciale":"scambia_archivio"}],gratis=True,capo="professore")
carta("1010",I,"Preservation","Conservazione","Azione gratuita: guadagna 1 bussola. OPPURE azione gratuita: fai uno scambio (tavoletta→freccia o freccia→gioiello).",[{"o":[[G(bussola=1)],[{"migliora":1}]]}],gratis=True,capo="professore")
carta("1011",I,"Linguistics","Linguistica","Azione gratuita in base agli artefatti nella tua area di gioco: 0+ moneta; 1+ bussola nella valigetta; 2+ bussola e tavoletta nella valigetta.",[{"speciale":"tabella","conta":"artefatti_in_gioco","righe":[[0,[G(moneta=1)]],[1,[{"speciale":"valigetta","ris":{"bussola":1}}]],[2,[{"speciale":"valigetta","ris":{"bussola":1,"tavoletta":1}}]]]}],gratis=True,capo="professore")
carta("1012",I,"Funding","Finanziamento","Azione gratuita: guadagna 1 moneta.",[G(moneta=1)],gratis=True,capo="professore")
# Esploratrice
carta("1005",I,"Scouting","Ricognizione","Azione gratuita: guadagna 1 bussola. E se in questo turno scopri un nuovo sito, puoi pescare 2 siti e sceglierne 1.",[G(bussola=1),{"speciale":"ricognizione"}],gratis=True,capo="esploratrice")
carta("1006",I,"Hike","Escursione","Azione gratuita: guadagna 1 bussola. OPPURE usa uno spuntino per attivare un qualsiasi sito di campo.",[{"o":[[{"gratis":True},G(bussola=1)],[{"speciale":"spuntino_attiva_campo"}]]}],capo="esploratrice")
carta("1007",I,"Cartography","Cartografia","Azione gratuita: guadagna 1 moneta. OPPURE usa uno spuntino per guadagnare 1 tavoletta e attivare l'idolo scoperto di un sito non ancora scoperto.",[{"o":[[{"gratis":True},G(moneta=1)],[{"speciale":"spuntino_idolo"}]]}],capo="esploratrice")
carta("1008",I,"Funding","Finanziamento","Azione gratuita: guadagna 1 moneta.",[G(moneta=1)],gratis=True,capo="esploratrice")
# Mistico
carta("1014",I,"Blindsight","Vista Interiore","Azione gratuita: guadagna 1 bussola; se in questo turno scopri un sito puoi esiliare una carta invece dell'effetto dell'idolo. OPPURE esilia questa carta per compiere un rituale.",[{"o":[[{"gratis":True},G(bussola=1),{"speciale":"vista_interiore"}],[{"speciale":"rituale_esiliando"}]]}],capo="mistico")
carta("1013",I,"Divine Guidance","Guida Divina","Azione gratuita: guadagna 1 bussola. OPPURE azione gratuita: esilia una carta. OPPURE esilia questa carta per compiere un rituale.",[{"o":[[{"gratis":True},G(bussola=1)],[{"gratis":True},{"esilia":1}],[{"speciale":"rituale_esiliando"}]]}],capo="mistico")
carta("1016",I,"Meditation","Meditazione","Azione gratuita: guadagna 1 moneta. OPPURE azione gratuita: esilia una carta. OPPURE esilia questa carta per compiere un rituale.",[{"o":[[{"gratis":True},G(moneta=1)],[{"gratis":True},{"esilia":1}],[{"speciale":"rituale_esiliando"}]]}],capo="mistico")
carta("1015",I,"Worldly Goods","Beni Terreni","Azione gratuita: guadagna 1 moneta. OPPURE azione gratuita: pesca 1 carta. OPPURE esilia questa carta per compiere un rituale.",[{"o":[[{"gratis":True},G(moneta=1)],[{"gratis":True},{"pesca":1}],[{"speciale":"rituale_esiliando"}]]}],capo="mistico")


# ---------------- RIFORNIMENTO INASPETTATO (Surprise Shipment) ----------------
ESI = {"esilia": 1}; PES = {"pesca": 1}; MIG = {"migliora": 1}
EXTRA = {"speciale": "azione_extra"}
def dopo(lente, altro): return {"speciale": "dopo_ricerca", "lente": lente, "altro": altro}
carta("3101",O,"Buggy","Buggy","Azione gratuita: ottieni 1 Auto e guadagna 1 bussola.",[{"viaggio":["auto"]},G(bussola=1)],gratis=True)
carta("3102",O,"Calendar","Calendario","A seconda del round: I 1 moneta ed esilia; II 1 bussola ed esilia; III 1 bussola e 1 tavoletta; IV pesca e 1 tavoletta; V pesca e ricarica un dono.",[{"speciale":"calendario"}],
      per_round=[[G(moneta=1),ESI],[G(bussola=1),ESI],[G(bussola=1,tavoletta=1)],[PES,G(tavoletta=1)],[PES,{"speciale":"ricarica_dono"}]])
carta("3103",O,"Crossbow","Balestra","Per ogni guardiano sui siti che occupi e per ogni guardiano sconfitto (massimo 3): esilia una carta oppure guadagna 1 bussola.",[{"speciale":"balestra"}])
carta("3104",O,"Digging Knife","Coltello da Scavo","Azione gratuita: guadagna 1 punta di freccia.",[G(freccia=1)],gratis=True)
carta("3105",O,"Fancy Tea Set","Servizio da Tè","Rimetti in cima al mazzo una carta che hai giocato. Chi possiede questa carta vince i pareggi.",[{"in_cima":1}],vince_pareggi=True)
carta("3106",O,"Glider","Aliante","Azione gratuita: ottieni 1 Aereo e guadagna 1 bussola.",[{"viaggio":["aereo"]},G(bussola=1)],gratis=True)
carta("3107",O,"Hammer","Martello","Esilia una carta e guadagna 1 moneta.",[ESI,G(moneta=1)])
carta("3108",O,"Idol Research","Studio degli Idoli","Usa uno qualsiasi degli effetti degli spazi idolo della tua plancia.",[{"speciale":"effetto_slot_idolo","blu":True}])
carta("3109",O,"Kitty","Gattino","Attiva un sito di campo occupato.",[{"attiva":{"livello":"campo","occupato":True}}])
carta("3110",O,"Llama","Lama","Guadagna 1 moneta, pesca 1 carta e migliora una risorsa.",[G(moneta=1),PES,MIG])
carta("3111",O,"Metal Detector","Metal Detector","Azione gratuita: guadagna 3 monete. OPPURE compra un artefatto con uno sconto di 2 bussole.",[{"o":[[{"gratis":True},G(moneta=3)],[{"compra":{"tipo":"artefatto","sconto":{"bussola":2}}}]]}])
carta("3112",O,"Motorboat","Motoscafo","Azione gratuita: ottieni 1 Barca e guadagna 1 bussola.",[{"viaggio":["barca"]},G(bussola=1)],gratis=True)
carta("3113",O,"Plaster Casting","Calco in Gesso","Guadagna 1 bussola e 1 tavoletta. Per il resto del round guadagni 1 tavoletta ogni volta che sconfiggi un guardiano.",[G(bussola=1,tavoletta=1),{"speciale":"calco"}])
carta("3114",O,"Puppy","Cucciolo","Attiva un sito di campo non occupato.",[{"attiva":{"livello":"campo","libero":True}}])
carta("3115",O,"Rope Ladder","Scala di Corda","Attiva un sito nella riga subito sopra un tuo archeologo. Se è un sito di livello II, prendi 2 Paure.",[{"speciale":"scala_corda"}])
carta("3116",O,"Shipping Crate","Cassa di Spedizione","Compra un oggetto con uno sconto di 2 monete. Pesca 1 carta dal fondo del tuo mazzo.",[{"compra":{"tipo":"oggetto","sconto":{"moneta":2}}},{"pesca_fondo":1}])
carta("3117",O,"Stew Pot","Pentola","Usa l'effetto del lato oro di un assistente tuo o di un avversario.",[{"speciale":"pentola"}])
carta("3118",O,"Stone Rubbing","Ricalco su Pietra","Azione gratuita: guadagna 1 bussola e 1 tavoletta.",[G(bussola=1,tavoletta=1)],gratis=True)
carta("3119",O,"Surveyor's Set","Kit del Topografo","Scopri un sito con uno sconto di 2 bussole.",[{"scava":{"sconto_scoperta":{"bussola":2},"solo_scoperta":True}}])
carta("3120",O,"Thermometer","Termometro","Scegli secondo quante altre carte hai in gioco: 0+ pesca 1 carta; 3+ 1 bussola e migliora; 8+ 2 bussole e migliora.",[{"speciale":"termometro"}])
carta("3201",A,"Alabaster Statue","Statua d'Alabastro","Fai avanzare la ricerca con uno sconto di 2 tavolette. Poi, se hai scelto la lente, esilia una carta; altrimenti pesca 1 carta.",[{"ricerca":{"segnalino":"qualsiasi","sconto":{"tavoletta":2}}},dopo([ESI],[PES])])
carta("3202",A,"Beads of Mourning","Perle del Lutto","Prendi una Paura in mano. Migliora una risorsa per ogni Paura che hai in mano e in gioco (massimo 3).",[{"paura_mano":1},{"speciale":"lutto","per":[MIG]}])
carta("3203",A,"Charmer's Flute","Flauto dell'Incantatore","Rimetti in cima al mazzo una carta che hai giocato. OPPURE attiva un sito di livello I occupato da un altro giocatore.",[{"o":[[{"in_cima":1}],[{"attiva":{"livello":"1","altrui":True}}]]}])
carta("3204",A,"Coins of Mourning","Monete del Lutto","Prendi una Paura in mano. Guadagna 1 moneta per ogni Paura che hai in mano e in gioco (massimo 3).",[{"paura_mano":1},{"speciale":"lutto","per":[G(moneta=1)]}])
carta("3205",A,"Cursed Runes","Rune Maledette","Guadagna 2 tavolette. Puoi riprendere in mano una Paura dalla tua area di gioco.",[G(tavoletta=2),{"speciale":"paura_in_mano"}])
carta("3206",A,"Fins of Tekal","Pinne di Tekal","Ottieni 2 Barche. Fai un'altra azione principale in questo turno.",[{"viaggio":["barca","barca"]},EXTRA])
carta("3207",A,"Footprints of Artan","Impronte di Artan","Ottieni 2 Auto. Fai un'altra azione principale in questo turno.",[{"viaggio":["auto","auto"]},EXTRA])
carta("3208",A,"Grand Tribute Altar","Grande Altare dei Tributi","Guadagna 1 gioiello. Il costo di questa carta si paga con bussole e monete in qualsiasi combinazione.",[G(gioiello=1)],costo_misto=True)
carta("3209",A,"Greater Tribute Altar","Altare Maggiore dei Tributi","Guadagna 1 punta di freccia. Il costo di questa carta si paga con bussole e monete in qualsiasi combinazione.",[G(freccia=1)],costo_misto=True)
carta("3210",A,"Guardian's Maw","Fauci del Guardiano","Gira a faccia in giù il dono non usato di un tuo guardiano per guadagnare 2 punte di freccia.",[{"speciale":"spendi_dono","poi":[G(freccia=2)]}])
carta("3211",A,"Lesser Tribute Altar","Altare Minore dei Tributi","Pesca 1 carta dal fondo del tuo mazzo. Il costo di questa carta si paga con bussole e monete in qualsiasi combinazione.",[{"pesca_fondo":1}],costo_misto=True)
carta("3212",A,"Mirror Stone","Pietra Specchio","Attiva un sito di campo o di livello I occupato.",[{"attiva":{"livelli":["0","1"],"occupato":True}}])
carta("3213",A,"Obsidian Feathers","Piume d'Ossidiana","Pesca 1 carta. Metti una punta di freccia sul tuo quaderno: la guadagni dopo la prossima ricerca col quaderno.",[PES,{"speciale":"frecce_quaderno"}])
carta("3214",A,"Ominous Chalice","Calice Infausto","Guadagna 1 moneta e migliora una risorsa. Se esili questa carta, prendi una Paura e 1 moneta.",[G(moneta=1),MIG],se_esiliata=[{"paura":1},G(moneta=1)])
carta("3215",A,"Ominous Medallion","Medaglione Infausto","Esilia una carta. Se esili questa carta, prendi una Paura.",[ESI],se_esiliata=[{"paura":1}])
carta("3216",A,"Ominous Warpaint","Pittura di Guerra Infausta","Sconfiggi gratis un guardiano su un sito dove hai un archeologo. Se esili questa carta, prendi 2 Paure.",[{"sconfiggi":{"gratis":True,"solo_mio_sito":True}}],se_esiliata=[{"paura":1},{"paura":1}])
carta("3217",A,"Pathfinder's Mantle","Mantello del Pioniere","Ricolloca un tuo archeologo piazzato su un sito di livello I o II e attivalo.",[{"ricolloca":{"da":"qualsiasi","a":["1","2"],"attiva":True}}])
carta("3218",A,"Ritual Incense","Incenso Rituale","Pesca 1 carta e usa il lato argento di un assistente della riserva. OPPURE, se l'hai giocata dalla mano, esiliala per pescare 1 carta e usare il lato oro.",[{"speciale":"incenso"}])
carta("3219",A,"Ruby Pedestal","Piedistallo di Rubino","Togli dal gioco un idolo da uno dei tuoi spazi per guadagnare 1 gioiello.",[{"speciale":"togli_idolo","poi":[G(gioiello=1)]}])
carta("3220",A,"Runechime","Campanello Runico","Guadagna 1 tavoletta e ricarica il dono di un guardiano.",[G(tavoletta=1),{"speciale":"ricarica_dono"}])
carta("3221",A,"Sistrum","Sistro","Guadagna 1 punta di freccia e ricarica il dono di un guardiano.",[G(freccia=1),{"speciale":"ricarica_dono"}])
carta("3222",A,"Stones of Mourning","Pietre del Lutto","Prendi una Paura in mano. Guadagna 1 tavoletta per ogni Paura che hai in mano e in gioco (massimo 3).",[{"paura_mano":1},{"speciale":"lutto","per":[G(tavoletta=1)]}])
carta("3223",A,"Sunstone Amulet","Amuleto di Pietra Solare","Compra un artefatto con uno sconto di 3 bussole e mettilo in mano senza usarne l'effetto.",[{"compra":{"tipo":"artefatto","sconto":{"bussola":3},"mano":True}}])
carta("3224",A,"The Golden Wing","L'Ala d'Oro","Guadagna 3 monete. Per questo round un Aereo ti costa 1 moneta.",[G(moneta=3),{"speciale":"aereo_moneta"}])
carta("3225",A,"Totem of Trade","Totem del Commercio","Migliora due volte una risorsa.",[MIG,MIG])
carta("3226",A,"Turquoise Statue","Statua di Turchese","Fai avanzare la ricerca con uno sconto di 1 punta di freccia. Poi, se hai scelto la lente, esilia una carta; altrimenti pesca 1 carta.",[{"ricerca":{"segnalino":"qualsiasi","sconto":{"freccia":1}}},dopo([ESI],[PES])])
carta("3227",A,"Twin-faced Oracle","Oracolo Bifronte","Pesca 1 carta e pesca 1 carta dal fondo del tuo mazzo.",[PES,{"pesca_fondo":1}])
carta("3228",A,"Untainted Ruby","Rubino Incontaminato","Se non hai Paure nella tua area di gioco, guadagna 1 gioiello.",[{"speciale":"rubino_puro"}])
carta("3229",A,"Waystones","Pietre di Passaggio","Scambia di posto due tessere sito di livello I sulla mappa. Attivane una.",[{"speciale":"pietre_passaggio"}])
carta("3230",A,"Wings of Ara-Anu","Ali di Ara-Anu","Ottieni 2 Aerei. Fai un'altra azione principale in questo turno.",[{"viaggio":["aereo","aereo"]},EXTRA])


# ---------------- LA SPEDIZIONE SCOMPARSA (carte per la partita normale) ----------------
def EQ(*poi): return {"speciale": "esilia_questa", "poi": list(poi)}
def DM(*poi, esilia=True): return {"speciale": "se_dalla_mano", "poi": list(poi), "con_esilio": esilia}
RD = {"speciale": "ricarica_dono"}
carta("2101",O,"Cursed Coin","Moneta Maledetta","Guadagna 2 monete. Puoi riprendere in mano una Paura dalla tua area di gioco.",[G(moneta=2),{"speciale":"paura_in_mano"}])
carta("2102",O,"Well Bucket","Secchio del Pozzo","Pesca 1 carta dal fondo del tuo mazzo.",[{"pesca_fondo":1}])
carta("2103",O,"Confused Compass","Bussola Confusa","Manda gratis un archeologo su un sito di campo. Invece di attivarlo, attiva la tessera in fondo alla pila dei siti di livello I.",[{"scava":{"livello":"campo","gratis":True,"senza_attivare":True}},{"speciale":"attiva_pila","livello":"1","fondo":True}])
carta("2104",O,"Improvised Weapon","Arma Improvvisata","Esilia fino a 2 carte. OPPURE esilia questa carta per guadagnare 1 punta di freccia.",[{"o":[[{"esilia":2}],[EQ(G(freccia=1))]]}])
carta("2105",O,"Thoughtful Gift","Regalo Premuroso","Esilia questa carta e metti in gioco una carta dalla mano per prendere in mano un oggetto della fila.",[{"brucia":1},{"ottieni":{"tipo":"oggetto","dove":"mano","da":"fila"}}],esilia_se_stessa=True)
carta("2106",O,"Soda Pop","Gazzosa","Esilia questa carta per guadagnare 1 bussola e rimettere in cima al mazzo una carta che hai giocato.",[G(bussola=1),{"in_cima":1}],esilia_se_stessa=True)
carta("2107",O,"Dinghy","Gommone","Azione gratuita: guadagna 1 bussola, e un'altra se hai un archeologo su un sito che richiede una Barca.",[G(bussola=1),{"speciale":"bonus_viaggio_sito","mezzo":"barca"}],gratis=True)
carta("2108",O,"Map to the Temple","Mappa del Tempio","Esilia questa carta per pescare 1 carta dal fondo del mazzo e guadagnare 2 bussole.",[{"pesca_fondo":1},G(bussola=2)],esilia_se_stessa=True)
carta("2109",O,"Calming Extract","Estratto Calmante","Rimetti in cima al mazzo una carta giocata ed esilia una carta. OPPURE esilia questa carta per sconfiggere gratis un guardiano dove hai un archeologo.",[{"o":[[{"in_cima":1},{"esilia":1}],[EQ({"sconfiggi":{"gratis":True,"solo_mio_sito":True}})]]}])
carta("2110",O,"Notes on Guardians","Appunti sui Guardiani","Guadagna 1 tavoletta per ogni guardiano sui siti che occupi e per ogni guardiano sconfitto (massimo 3).",[{"conta":{"ris":"tavoletta","per":"guardiani_tot","max":3}}])
carta("2111",O,"Flare Gun","Pistola Lanciarazzi","Azione gratuita: esilia questa carta per esiliare una carta, guadagnare 1 bussola e ottenere 1 Aereo.",[{"esilia":1},G(bussola=1),{"viaggio":["aereo"]}],esilia_se_stessa=True,gratis=True)
carta("2112",O,"Radio Tranceiver","Ricetrasmittente","Usa il lato oro di un assistente della riserva, poi mettilo in fondo alla sua pila.",[{"speciale":"assistente_della_riserva","oro":True}])
carta("2113",O,"Prof. Kutil's Diary","Diario del Prof. Kutil","Scegli 1, 2 o tutte e 3 fra: pesca, esilia, 1 bussola, se il quaderno è avanzato di 1, 3 o 5 righe.",[{"speciale":"kutil"}])
carta("2114",O,"Motorcycle","Motocicletta","Azione gratuita: guadagna 1 bussola, e un'altra se hai un archeologo su un sito che richiede un'Auto.",[G(bussola=1),{"speciale":"bonus_viaggio_sito","mezzo":"auto"}],gratis=True)
carta("2115",O,"Saddle","Sella","Ricarica un dono ed esilia una carta. OPPURE gira a faccia in giù un dono non usato per guadagnare 3 bussole.",[{"o":[[RD,{"esilia":1}],[{"speciale":"spendi_dono","poi":[G(bussola=3)]}]]}])
carta("2116",O,"Wicker Cart","Carretto di Vimini","Scegli 1, 2, 3 o tutte e 4 fra: ricarica un dono, esilia, 1 moneta, 1 bussola, secondo quanti guardiani hai sconfitto (0, 1, 2, 3 o più).",[{"speciale":"carro"}])
carta("2117",O,"Spectacles","Occhiali","Guadagna 1 bussola e 1 tavoletta. In questo round puoi comprare anche gli artefatti esiliati.",[G(bussola=1,tavoletta=1),{"speciale":"flag","nome":"compra_esilio"}])
carta("2118",O,"Repaired Plane","Aereo Riparato","Riporta sulla plancia un tuo archeologo piazzato.",[{"ritira":{"da":"qualsiasi"}}])
carta("2119",O,"Miner's Helmet","Elmetto da Minatore","Azione gratuita: guadagna 1 moneta e 1 bussola. In questo round ignori le Paure degli effetti delle tessere sito.",[G(moneta=1,bussola=1),{"speciale":"flag","nome":"niente_paura_siti"}],gratis=True)
carta("2120",O,"Jeweler's Loupe","Lente del Gioielliere","Metti un gioiello sulla tua lente: lo guadagni dopo la prossima ricerca con la lente.",[{"speciale":"premio_segnalino","seg":"lente","ris":{"gioiello":1}}])
carta("2121",O,"Walking Stick","Bastone da Passeggio","Manda un archeologo su un sito di campo con uno sconto di 1 Stivale. Puoi attivare anche un sito di campo vicino.",[{"scava":{"livello":"campo","sconto":["stivale"]}},{"speciale":"campo_vicino"}])
carta("2201",A,"Owl Idol","Idolo del Gufo","Guadagna 3 tavolette. OPPURE migliora una risorsa per ogni tuo spazio con un idolo.",[{"o":[[G(tavoletta=3)],[{"speciale":"migliora_per_idoli"}]]}])
carta("2202",A,"Tale of the Origin","Racconto dell'Origine","Guadagna 1 gioiello. In questo round puoi usare il dono di un guardiano come azione gratuita per 1 tavoletta.",[G(gioiello=1),{"speciale":"flag","nome":"dono_tavoletta"}])
carta("2203",A,"Mantle of Dusk","Mantello del Crepuscolo","Se non hai carte in mano, pesca 2 carte. Altrimenti guadagna 1 gioiello.",[{"speciale":"mantello_crepuscolo"}])
carta("2204",A,"Dark Statuette","Statuetta Oscura","Guarda tutto il tuo mazzo. Lascia le Paure, tieni fino a 2 carte e metti in gioco le altre.",[{"speciale":"statuetta_oscura"}])
carta("2205",A,"Sacred Branch","Ramo Sacro","Gira a faccia in giù il dono di un guardiano per ottenere il suo costo: 1 bussola per ogni viaggio, pesca per una carta.",[{"speciale":"ramo_sacro"}])
carta("2206",A,"Magnetic Ore","Minerale Magnetico","Guadagna 1 punta di freccia. Puoi cambiare 1 moneta in 1 bussola fino a 3 volte.",[G(freccia=1)]+[{"scambio":{"paga":{"moneta":1},"poi":[G(bussola=1)]}}]*3)
carta("2207",A,"Guardian's Blessing","Benedizione del Guardiano","Se hai un dono non usato, guadagna 1 gioiello. Altrimenti guadagna 1 punta di freccia e ricarica un dono.",[{"speciale":"benedizione"}])
carta("2208",A,"Stone Calendar","Calendario di Pietra","Attiva un sito di campo. Puoi passare per iniziare il prossimo round con una carta in più.",[{"attiva":{"livello":"campo"}},{"speciale":"calendario_pietra"}])
carta("2209",A,"Stone Feather","Piuma di Pietra","Pesca 1 carta e guadagna 1 tavoletta. Metti una tavoletta sul quaderno: la guadagni dopo la prossima ricerca col quaderno.",[{"pesca":1},G(tavoletta=1),{"speciale":"premio_segnalino","seg":"quaderno","ris":{"tavoletta":1}}])
carta("2210",A,"Scepter of Kar-Kal","Scettro di Kar-Kal","Guadagna 1 punta di freccia. OPPURE, se l'hai giocato dalla mano, esilialo per prendere un artefatto della fila.",[{"o":[[G(freccia=1)],[DM({"ottieni":{"tipo":"artefatto","dove":"gioco","da":"fila"}})]]}])
carta("2211",A,"Guardian Hatchling","Cucciolo di Guardiano","Guadagna 2 bussole. OPPURE attiva un sito di livello I con un guardiano.",[{"o":[[G(bussola=2)],[{"attiva":{"livello":"1","con_guardiano":True}}]]}])
carta("2212",A,"Gong of Awakening","Gong del Risveglio","Guadagna 2 monete. OPPURE, se l'hai giocato dalla mano, ricarica fino a 3 doni.",[{"o":[[G(moneta=2)],[DM(RD,RD,RD,esilia=False)]]}])
carta("2213",A,"Peculiar Egg","Uovo Curioso","Nessun effetto. OPPURE, se l'hai giocato dalla mano, esilialo per guadagnare 1 moneta e sconfiggere gratis un guardiano dove hai un archeologo.",[{"o":[[],[DM(G(moneta=1),{"sconfiggi":{"gratis":True,"solo_mio_sito":True}})]]}])

# ---- metadati dal modulo TTS (viaggio, costo, punti, immagine) ----
meta = {}
for riga in open(os.path.join(os.path.dirname(__file__), 'meta.txt')):
    m = re.match(r"(\d{4}) (\w+) (.+?) (\{.*\}) (All Cards/fronte/.+\.webp)$", riga.strip())
    if not m: continue
    id_, typ, nome, dic, f = m.groups()
    meta.setdefault(id_, []).append((typ, nome, eval(dic), f))

VIAGGIO = {"boot": "stivale", "car": "auto", "boat": "barca", "plane": "aereo"}
mazzi_iniziali = {}
nuove = {}; usati = set()
for id_, lst in meta.items():
    typ, nome, dic, f = lst[0]
    if typ == "Starter" and dic.get("color"):
        # carte iniziali base: una per colore; mappa su 0020/0021 con viaggio proprio
        colore = {"Red":"rosso","Blue":"blu","Green":"verde","Yellow":"giallo"}[dic["color"]]
        base = "0020" if nome == "Funding" else "0021"
        nid = f"{base}_{colore}_{'auto' if 'car' in dic else 'barca'}"
        c = dict(carte[base]); c["id"] = nid; c["base"] = base; c["colore"] = colore
        c["viaggio"] = [VIAGGIO[k] for k in ("boot","car","boat","plane") for _ in range(dic.get(k,0))]
        c["img"] = "carte/" + os.path.basename(f)
        nuove[nid] = c
        mazzi_iniziali.setdefault(colore, []).append(nid)
        continue
    if id_ == "0229": continue
    cand = [k for k, v in carte.items() if v["en"].replace("'", "").lower() == nome.replace("'", "").lower().replace("wordly","worldly") and (typ != "Starter" or k == id_) ]
    if typ in ("Item", "Artifact"):
        cand = [k for k in cand if carte[k]["tipo"] in ("oggetto", "artefatto")]
    if not cand:
        print("SENZA EFFETTO:", id_, nome); continue
    vecchio = cand[0]
    c = dict(carte[vecchio]); c["id"] = id_; nuove[id_] = c; usati.add(vecchio)
    c["viaggio"] = [VIAGGIO[k] for k in ("boot","car","boat","plane") for _ in range(dic.get(k,0))]
    c["costo"] = dic.get("cost", 0)
    c["punti"] = dic.get("points", 0)
    c["img"] = "carte/" + os.path.basename(f)
    c["espansione"] = {"Base Game":"base","Expedition Leaders":"capi","Promo 1":"promo","Promo 2":"promo"}.get(lst[0][3] and "x", "base")
for k, v in carte.items():
    if k not in usati and k not in nuove and v["tipo"] in ("paura",): nuove[k] = v
    elif k not in usati and v["tipo"] not in ("iniziale",) and k not in ("0020","0021"): print("NON ABBINATA:", k, v["en"])
carte = nuove
for id_, c in carte.items():
    if "img" not in c and c["tipo"] not in ("iniziale",) and id_ not in ("0020","0021"):
        print("SENZA IMMAGINE:", id_, c["en"])
# espansione dall'id
for c in carte.values():
    i = c["id"]
    c["espansione"] = "promo" if i.startswith("9") else ("rifornimento" if i.startswith("3") else ("spedizione" if i.startswith("2") and i[1] in "12" else ("capi" if i.startswith("1") and i != "1208" else "base")))
# Paura: viaggio stivale
carte["0000"]["viaggio"] = ["stivale"]; carte["0000"]["punti"] = -1

json.dump({"carte": carte, "mazzi_iniziali": mazzi_iniziali}, open(OUT, "w"), ensure_ascii=False, indent=1)
print("carte:", len(carte), {t: sum(1 for c in carte.values() if c["tipo"] == t) for t in ("oggetto","artefatto","iniziale","paura")})
