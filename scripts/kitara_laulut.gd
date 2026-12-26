extends RefCounted
## Nuotiokitaran (kitara.gd) laulut: omat sävelet ja sanat. Rivi on 8 iskua: kaksi sointua (4 iskua kumpikin) ja sanat
## [sana, sävel puolisävelaskelina laulajan puheäänestä, kesto iskuina]. Säkeistöt laulaa yksi vuorollaan, kertosäkeen kaikki.
## Sanat on nauhoitettu sana kerrallaan jokaisen äänellä (puhe_lauseet.gd, tools/puhe/nauhoita.py) ja lauletaan sävelen
## korkeudella kuten oodi.

const LAULUT := [
	{"nimi": "Hiillos hehkuu", "bpm": 88.0, "kuvaus": "Rauhallinen iltalaulu. Hyvä ensimmäiseksi.", "rivit": [
		[["Em", "C"], [["Hiillos", 0, 2], ["hehkuu", 3, 2], ["rannalla", 5, 4]]],
		[["G", "D"], [["savu", 7, 2], ["nousee", 5, 2], ["taivaalle", 2, 4]]],
		[["Em", "C"], [["kaverit", 0, 3], ["istuu", 3, 1], ["hirsillä", 5, 4]]],
		[["G", "D"], [["eikä", 7, 1], ["kenelläkään", 5, 3], ["kiire", 2, 4]]],
		[["C", "G"], [["Laula", 5, 2], ["järvi", 7, 2], ["hiljaa", 9, 4]], true],
		[["D", "Em"], [["laula", 5, 2], ["meille", 7, 2], ["vielä", 3, 4]], true],
		[["C", "G"], [["aamuun", 5, 2], ["asti", 7, 2], ["valvotaan", 9, 4]], true],
		[["D", "G"], [["nuotion", 7, 2], ["ympärillä", 5, 2], ["näin", 0, 4]], true],
	]},
	{"nimi": "Äpätin laituri", "bpm": 104.0, "kuvaus": "Reipas laiturilaulu, kertosäkeessä tiheämpi komppi.", "rivit": [
		[["G", "C"], [["Laituri", 0, 3], ["narisee", 4, 3], ["taas", 5, 2]]],
		[["G", "D"], [["varpaat", 4, 2], ["vedessä", 2, 2], ["roikkuu", 0, 4]]],
		[["G", "C"], [["ahven", 0, 2], ["nauraa", 4, 2], ["kaislikossa", 5, 4]]],
		[["D", "G"], [["vapa", 7, 2], ["jäi", 5, 2], ["naulaan", 4, 4]]],
		[["C", "G"], [["Hei", 9, 2], ["Äpätti", 7, 3], ["hei", 4, 3]], true],
		[["D", "G"], [["täällä", 5, 2], ["on", 4, 2], ["kesä", 0, 4]], true],
		[["C", "G"], [["hei", 9, 2], ["Äpätti", 7, 3], ["hei", 4, 3]], true],
		[["D", "G"], [["kukaan", 5, 2], ["ei", 2, 2], ["lähde", 0, 4]], true],
	]},
	{"nimi": "Volvon takapenkillä", "bpm": 120.0, "kuvaus": "Nopea ajolaulu: paljon sointuja, vähän armoa.", "rivit": [
		[["Em", "G"], [["Volvo", 0, 2], ["köhii", 3, 2], ["mäkeä", 5, 2], ["ylös", 7, 2]], true],
		[["D", "Em"], [["kamat", 5, 2], ["katolla", 3, 2], ["heiluu", 2, 4]], true],
		[["Em", "G"], [["Marko", 0, 2], ["huutaa", 3, 2], ["käännä", 5, 2], ["tästä", 7, 2]], true],
		[["D", "Em"], [["Jukka", 5, 2], ["nukkuu", 3, 2], ["vaan", 0, 4]], true],
		[["C", "D"], [["Ikkunat", 5, 2], ["auki", 7, 2], ["pöly", 9, 2], ["lentää", 7, 2]], true],
		[["Em", "C"], [["mökille", 7, 2], ["on", 5, 2], ["matkaa", 3, 4]], true],
		[["C", "D"], [["sauna", 5, 2], ["odottaa", 7, 2], ["ja", 9, 2], ["järvi", 7, 2]], true],
		[["Em", "Em"], [["perillä", 5, 2], ["ollaan", 3, 2], ["pian", 0, 4]], true],
	]},
]


## Kaikki eri sanat nauhoitusta varten.
static func sanat() -> Array:
	var seen := {}
	for l: Dictionary in LAULUT:
		for r: Array in l.rivit:
			for w: Array in r[1]:
				seen[w[0]] = true
	return seen.keys()


static func rivi(r: Array) -> String:
	return " ".join((r[1] as Array).map(func(w: Array) -> String: return w[0]))
