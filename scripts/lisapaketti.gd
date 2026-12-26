extends Node
## Selainversion taustalla ladattavat paketit (tools/lisapaketti.gd tekee ne pages.yml:ssä), järjestyksessä:
## - musiikki.pck: tunnusmusiikki (n. 4,4 Mt). Valikko ja saapumiskohtaus aloittavat sen, kun se on tullut (musiikki_valmis).
## - puhe.pck: nauhoitetut repliikit (n. 6 Mt). Ennen sen tuloa puheet näkyvät vain kuplina (puhe.gd).
## - lisa.pck: porukan ulkopuoliset MPFB-rungot ja niiden ihot (Happy Beachin väki,
## stripparit, Sinikka), n. 25 Mt. Happy Beach odottaa sitä ennen
## rakentumista (happybeach.gd start_build). Työpöytäversiossa ja editorissa kaikki on jo paketissa.

## Pääpaketista pois jätetyt rungot (porukka käyttää m_norm ja m_heavy).
const KINDS := ["f_bust", "f_heavy", "f_norm", "f_old", "f_sinikka", "f_slim", "f_strippari", "m_old", "m_slim"]
const MUSIC := "res://assets/music/oulujarven_norpat.mp3"
const PUHE := "res://assets/puhe/"
const PAKETIT := ["musiikki.pck", "puhe.pck", "lisa.pck"]
const Latausaika := preload("res://scripts/latausaika.gd")

## Paketit haetaan selaimen fetchillä, ei HTTPRequestilla: GitHub Pages lähettää ne gzipattuina ja selain purkaa ne itse, mutta
## HTTPRequest purkaisi datan uudelleen tai katkaisisi sen Content-Lengthin (pakattu koko) kohdalta (#28).
const HAKU := """window.norpatHae = function (url, valmis) {
	fetch(url).then(function (r) {
		if (!r.ok) { throw new Error('HTTP ' + r.status); }
		return r.arrayBuffer();
	}).then(function (b) { valmis('', b); }, function (e) { valmis(String(e), null); });
}"""

signal valmistui
signal musiikki_valmis

static var _valmis := false
static var _tarkistettu := false
var _haettu: JavaScriptObject  # viite pidettävä tallessa, muuten takaisinkutsu katoaa
var _yritys := 0
var _nyt := 0  # ladattava paketti (PAKETIT)


## Ovatko lisäpaketin rungot käytettävissä (lataamatta jätetty paketti: false).
static func valmis() -> bool:
	if not _tarkistettu:
		_tarkistettu = true
		_valmis = ResourceLoader.exists("res://assets/characters/mpfb/%s.glb" % KINDS[0])
	return _valmis


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # päävalikko pysäyttää puun; lataus etenee silti
	if valmis() or not OS.has_feature("web"):
		return
	JavaScriptBridge.eval(HAKU)
	_haettu = JavaScriptBridge.create_callback(_done)
	_aloita()


func _aloita() -> void:
	_yritys += 1
	var base := str(JavaScriptBridge.eval("location.href.replace(/[?#].*$/, '').replace(/[^/]*$/, '')"))
	Latausaika.merkitse("%s alkaa" % PAKETIT[_nyt])
	JavaScriptBridge.get_interface("window").norpatHae(base + PAKETIT[_nyt], _haettu)


func _local() -> String:
	return "/tmp/norpat_" + str(PAKETIT[_nyt])


## args: [virhe tai "", ArrayBuffer]
func _done(args: Array) -> void:
	if str(args[0]) != "":
		push_warning("Lisäpaketin lataus epäonnistui (%s), yritetään uudelleen" % args[0])
		_uudelleen()
		return
	var f := FileAccess.open(_local(), FileAccess.WRITE)
	if f == null:
		push_error("Lisäpakettia ei voitu tallentaa (%s)" % _local())
		_uudelleen()
		return
	f.store_buffer(JavaScriptBridge.js_buffer_to_packed_byte_array(args[1]))
	f.close()
	if not ProjectSettings.load_resource_pack(_local(), false):
		push_error("Lisäpakettia ei voitu ottaa käyttöön (%s)" % _local())
		_uudelleen()
		return
	Latausaika.merkitse("%s valmis" % PAKETIT[_nyt])
	if _nyt == 0:
		musiikki_valmis.emit()
	_seuraava()


func _seuraava() -> void:
	if _nyt < PAKETIT.size() - 1:
		_nyt += 1
		_yritys = 0
		_aloita()
		return
	_valmis = ResourceLoader.exists("res://assets/characters/mpfb/%s.glb" % KINDS[0])
	if _valmis:
		valmistui.emit()


func _uudelleen() -> void:
	if _yritys >= 8:
		if _nyt < PAKETIT.size() - 1:
			_seuraava()  # ilman musiikkia ja puhetta pärjätään, väkeä tarvitaan
		return
	get_tree().create_timer(2.0 * _yritys).timeout.connect(_aloita)
