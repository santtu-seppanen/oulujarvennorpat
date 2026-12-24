extends Node
## Selainversion lisäpaketti (lisa.pck): porukan ulkopuoliset MPFB-rungot ja niiden ihot (Happy Beachin väki,
## stripparit, Sinikka) eivät ole pääpaketissa, joten ensimmäinen lataus lyhenee n. 20 Mt. Paketti ladataan taustalla
## heti pelin käynnistyttyä (tools/lisapaketti.gd tekee sen pages.yml:ssä). Happy Beach odottaa sitä ennen
## rakentumista (happybeach.gd start_build). Työpöytäversiossa ja editorissa kaikki on jo paketissa.

## Pääpaketista pois jätetyt rungot (porukka käyttää m_norm ja m_heavy).
const KINDS := ["f_bust", "f_heavy", "f_norm", "f_old", "f_sinikka", "f_slim", "f_strippari", "m_old", "m_slim"]
const FILE := "lisa.pck"
const LOCAL := "/tmp/norpat_lisa.pck"
const Latausaika := preload("res://scripts/latausaika.gd")

signal valmistui

static var _valmis := false
static var _tarkistettu := false
var _http: HTTPRequest
var _yritys := 0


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
	_http.download_file = LOCAL
	_http.use_threads = false
	add_child(_http)
	_http.request_completed.connect(_done)
	_aloita()


func _aloita() -> void:
	_yritys += 1
	var base := str(JavaScriptBridge.eval("location.href.replace(/[?#].*$/, '').replace(/[^/]*$/, '')"))
	Latausaika.merkitse("lisäpaketti alkaa")
	var err := _http.request(base + FILE)
	if err != OK:
		_uudelleen()


func _done(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		push_warning("Lisäpaketin lataus epäonnistui (%d, HTTP %d), yritetään uudelleen" % [result, code])
		_uudelleen()
		return
	if not ProjectSettings.load_resource_pack(LOCAL, false):
		push_error("Lisäpakettia ei voitu ottaa käyttöön (%s)" % LOCAL)
		_uudelleen()
		return
	_valmis = ResourceLoader.exists("res://assets/characters/mpfb/%s.glb" % KINDS[0])
	Latausaika.merkitse("lisäpaketti valmis")
	if _valmis:
		valmistui.emit()


func _uudelleen() -> void:
	if _yritys >= 8:
		return
	get_tree().create_timer(2.0 * _yritys).timeout.connect(_aloita)
