extends Node
## Selainversion taustalla ladattavat paketit (tools/lisapaketti.gd tekee ne pages.yml:ssä), järjestyksessä:
## - musiikki.pck: tunnusmusiikki (n. 4,4 Mt). Valikko ja saapumiskohtaus aloittavat sen, kun se on tullut (musiikki_valmis).
## - lisa.pck: porukan ulkopuoliset MPFB-rungot ja niiden ihot (Happy Beachin väki,
## stripparit, Sinikka), n. 25 Mt. Happy Beach odottaa sitä ennen
## rakentumista (happybeach.gd start_build). Työpöytäversiossa ja editorissa kaikki on jo paketissa.

## Pääpaketista pois jätetyt rungot (porukka käyttää m_norm ja m_heavy).
const KINDS := ["f_bust", "f_heavy", "f_norm", "f_old", "f_sinikka", "f_slim", "f_strippari", "m_old", "m_slim"]
const MUSIC := "res://assets/music/oulujarven_norpat.mp3"
const PAKETIT := ["musiikki.pck", "lisa.pck"]
const Latausaika := preload("res://scripts/latausaika.gd")

signal valmistui
signal musiikki_valmis

static var _valmis := false
static var _tarkistettu := false
var _http: HTTPRequest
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
	_http = HTTPRequest.new()
	_http.use_threads = false
	add_child(_http)
	_http.request_completed.connect(_done)
	_aloita()


func _aloita() -> void:
	_yritys += 1
	var base := str(JavaScriptBridge.eval("location.href.replace(/[?#].*$/, '').replace(/[^/]*$/, '')"))
	Latausaika.merkitse("%s alkaa" % PAKETIT[_nyt])
	_http.download_file = _local()
	var err := _http.request(base + PAKETIT[_nyt])
	if err != OK:
		_uudelleen()


func _local() -> String:
	return "/tmp/norpat_" + str(PAKETIT[_nyt])


func _done(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		push_warning("Lisäpaketin lataus epäonnistui (%d, HTTP %d), yritetään uudelleen" % [result, code])
		_uudelleen()
		return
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
		if _nyt == 0:
			_seuraava()  # ilman musiikkia pärjätään, väkeä tarvitaan
		return
	get_tree().create_timer(2.0 * _yritys).timeout.connect(_aloita)
