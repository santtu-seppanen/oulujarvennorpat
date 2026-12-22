extends RefCounted
## Moottoriäänet kerroksina: sama ajoneuvo äänitettynä tyhjäkäynnillä, ajossa ja kovilla kierroksilla. Kerrokset soivat
## yhtä aikaa samassa soittimessa (AudioStreamSynchronized), ja kierrosten mukaan kuuluu niistä sopivin, joten ääni ei
## vingu nopeutettuna tyhjäkäyntinä. Tiedostot on hidastettu valmiiksi peruskierroksille (rakenna_efektit.py `hidas`):
## pitch_scale 1,0 = tyhjäkäynti ja kaikki kerrokset nousevat samalla kertoimella.
##
## Käyttö: `var p := Moottori.silmukka(node, "vene", -4.0)` (3D) ja joka ruutu `Moottori.kierrokset(p, r)` tai
## `Moottori.aja(p, nopeus, kaasu, delta)`. Normipäivästä (normipaiva-vaala/scripts/moottori.gd); täällä vain muskelivene.

## laji -> [[ääni, kierrokset suhteessa tyhjäkäyntiin, joilla se on äänitetty], ...]
const KERROKSET := {
	"vene": [["muskelivene_tyhja", 1.0], ["muskelivene_ajo", 2.58]],
}
## Vaihteisto: nopeudet (m/s), joilla vaihdetaan ylös, ja kierrokset vaihtohetkellä.
const VAIHTEET := {
	"vene": [[14.0], 3.0],
}
const VAIHTO_ALAS := 0.62  # alas, kun nopeus putoaa tähän osaan edellisen vaihteen rajasta


static func virta(laji: String) -> AudioStream:
	var st := AudioStreamSynchronized.new()
	var k: Array = KERROKSET[laji]
	st.stream_count = k.size()
	for i in k.size():
		st.set_sync_stream(i, Sfx.stream(k[i][0]))
	_kerrokset(st, laji, 1.0)
	return st


## Sijainnillinen moottori solmussa, soi heti (kuten Sfx.loop_on).
static func silmukka(node: Node3D, laji: String, volume_db := 0.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = "SFX"
	p.stream = virta(laji)
	p.volume_db = volume_db
	p.unit_size = 12.0
	p.max_distance = 120.0
	p.set_meta("moottori", laji)
	node.add_child(p)
	p.play()
	return p


## Kierrokset r suhteessa tyhjäkäyntiin (1 = tyhjäkäynti): sävelkorkeus ja kerrosten voimakkuudet.
static func kierrokset(p: Node, r: float) -> void:
	r = maxf(r, 0.4)
	p.pitch_scale = r
	_kerrokset(p.stream, p.get_meta("moottori"), r)


## Kierrokset nopeudesta (m/s) ja kaasusta (0..1) vaihteiston läpi: ylös kiihdytettäessä, pykälä alas hidastettaessa.
## Palauttaa kierrokset (testit ja mittarit).
static func aja(p: Node, nopeus: float, kaasu: float, delta: float) -> float:
	var vl: Array = VAIHTEET[p.get_meta("moottori")]
	var rajat: Array = vl[0]
	var v := absf(nopeus)
	var g: int = p.get_meta("vaihde", 0)
	if g < rajat.size() - 1 and v > float(rajat[g]):
		g += 1
	elif g > 0 and v < float(rajat[g - 1]) * VAIHTO_ALAS:
		g -= 1
	p.set_meta("vaihde", g)
	var kohde := maxf(1.0 + 0.35 * kaasu, float(vl[1]) * v / float(rajat[g]) * lerpf(0.92, 1.0, kaasu)) if v > 0.4 else 1.0 + 0.5 * kaasu
	var r: float = p.get_meta("r", 1.0)
	r = lerpf(r, kohde, 1.0 - exp(-(9.0 if kohde > r else 6.0) * delta))
	p.set_meta("r", r)
	kierrokset(p, r)
	return r


## Kerrosten voimakkuudet: kahden lähimmän äänityksen välillä tehon säilyttävä häivytys kierrosten logaritmin mukaan.
static func _kerrokset(st: AudioStream, laji: String, r: float) -> void:
	var k: Array = KERROKSET[laji]
	for i in k.size():
		var w := 1.0
		if i > 0 and r < float(k[i][1]):
			w = clampf(log(r / float(k[i - 1][1])) / log(float(k[i][1]) / float(k[i - 1][1])), 0.0, 1.0)
		elif i < k.size() - 1 and r > float(k[i][1]):
			w = clampf(log(float(k[i + 1][1]) / r) / log(float(k[i + 1][1]) / float(k[i][1])), 0.0, 1.0)
		_teho(st, i, sin(w * PI / 2.0))


static func _teho(st: AudioStream, i: int, v: float) -> void:
	(st as AudioStreamSynchronized).set_sync_stream_volume(i, linear_to_db(maxf(v, 0.0001)))
