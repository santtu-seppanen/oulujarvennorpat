extends Node
## Asetukset, autoload "Settings": tallentuu user://settings.cfg. Yleiset asetukset (ikkuna, v-sync,
## äänet, renderöintiskaala) otetaan käyttöön täällä; pelikohtaiset (laatu, FOV) signaalilla.

signal changed

const PATH := "user://settings.cfg"
const QUALITY := ["Erittäin matala", "Matala", "Keski", "Korkea"]
## Näkyvyysetäisyys (m): kameran kaukoraja ja usva. Lyhyt etäisyys karsii kaukaisen maiseman piirtämisen kokonaan
## (maasto, talot, 700 000 puuta), mikä keventää eniten heikoilla näytönohjaimilla; usva peittää rajan.
const VIEW_NAMES := ["Lyhyt (800 m)", "Keski (1,6 km)", "Pitkä (3 km)", "Täysi (9 km)"]
const VIEW_DIST := [800.0, 1600.0, 3000.0, 9000.0]
## Grafiikkamoottori valitaan ennen kuin skriptit ajetaan, joten se tallennetaan user://override.cfg:hen
## (project.godot: application/config/project_settings_override) ja vaihtuu uudelleenkäynnistyksessä.
const OVERRIDE := "user://override.cfg"
const RENDERERS := ["Paras (Forward+)", "Yhteensopiva (OpenGL)"]
const RENDER_METHODS := ["forward_plus", "gl_compatibility"]

var values := {
	"fullscreen": false,
	"vsync": true,
	"quality": 3,  # 0 erittäin matala (ei auringon varjoja), 1 matala, 2 keski, 3 korkea
	"render_scale": 1.0,
	"view_distance": 3,  # VIEW_NAMES-indeksi
	"auto_quality": true,  # selaimessa: tarkkuus ja varjot joustavat, jos ruudunpäivitys hidastuu (_saada)
	"fov": 70.0,
	"show_fps": false,
	"show_guides": false,  # leijuvat paikkojen ja hahmojen nimet (B.guide)
	"vol_master": 0.9,
	"vol_sfx": 0.9,
	"vol_ambience": 0.8,
	"vol_music": 0.8,
	"tts": true,  # käsikirjoitetut repliikit ääneen: valmiit nauhoitteet (puhe.gd)
	"vol_speech": 0.8,
	"voice_mic": true,  # moninpelin äänilinkki: oma mikki käyttöön (aanilinkki.gd), N mykistää
	"vol_voice": 0.9,  # muiden pelaajien puhe äänilinkissä
	"mouse_sens": 1.0,
	"invert_y": false,
	"auto_recenter": true,
	"mouse_look": true,
}
## Tosi, jos tämä käynnistys tallensi yhteensopivan grafiikan pysyväksi (Windowsin varakäynnistin).
var renderer_auto_saved := false

## Selaimessa sujuvuus menee grafiikan edelle: WebGL-piirto ja yksi säie. Oletukset ovat kevyemmät (WEB), kolmiulotteinen kuva
## lasketaan enintään ikkunan pisteinä (ei Retina-tarkkuudella), puiden tarkat latvukset ulottuvat lyhyemmälle (trees.gd), vesi
## piirretään ilman ruutukopiota (lake_kevyt.gdshader), eikä kasvoille tehdä ilmeitä matalalla laadulla (character.gd).
## Työpöydällä saman saa valitsimella -- --selain (yhdessä --rendering-method gl_compatibility kanssa).
const WEB := {"quality": 1, "view_distance": 1, "render_scale": 0.85}
const WEB_VERSION := 1
const MIN_RIVIT := 600.0
static var _kevyt = null
var _pudotus := 0  # automaattisen säädön askel (0 = ei pudotettu)
var _mitta_t := 0.0
var _mitta_n := 0


static func kevyt() -> bool:
	if _kevyt == null:
		_kevyt = OS.has_feature("web") or "--selain" in OS.get_cmdline_user_args()
	return _kevyt


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().size_changed.connect(_skaalaa)
	# Nuolet, tähdet ja muut merkit, jotka puuttuvat oletusfontista: selaimessa ne olisivat laatikoita (tools/merkkifontti.py).
	var f := ThemeDB.fallback_font
	var merkit: Font = load("res://assets/fonts/merkit.ttf")
	if f != null and merkit != null and not f.fallbacks.has(merkit):
		f.fallbacks = [merkit]
	# Väylät lisätään bus_countilla eikä add_bus():lla: selaimen näytetoistossa (Web Audio) add_bus() lisää väylän
	# väärään kohtaan, jolloin väylien järjestys menee sekaisin ja esim. musiikki ei kuulu lainkaan.
	for bus in ["SFX", "Ambience", "Music"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.bus_count += 1
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	if kevyt():
		values.merge(WEB, true)
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for k in values:
			# Ennen kevyitä oletuksia tallennetut selaimen grafiikka-arvot ohitetaan kerran.
			if kevyt() and WEB.has(k) and int(cfg.get_value("settings", "web_version", 0)) < WEB_VERSION:
				continue
			values[k] = cfg.get_value("settings", k, values[k])
		# Vanha kolmiportainen laatu (0 matala – 2 korkea): siirretään asteikolle, jonka alussa on erittäin matala.
		if cfg.has_section_key("settings", "quality") and not cfg.has_section_key("settings", "quality_levels") and not kevyt():
			values.quality = mini(values.quality + 1, QUALITY.size() - 1)
	# Windowsin varakäynnistin (Normipaiva (yhteensopiva).bat) käynnistää OpenGL:llä: muistetaan valinta,
	# jotta jatkossa myös pelkkä Normipaiva.exe toimii koneilla, joilla Vulkan kaatuu.
	if OS.get_name() == "Windows" and renderer_current() == 1 and renderer_saved() != 1:
		set_renderer(1)
		renderer_auto_saved = true
	apply()


## Käytössä oleva grafiikkamoottori (RENDERERS-indeksi).
func renderer_current() -> int:
	return 1 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0


## Seuraavalla käynnistyksellä käytettävä grafiikkamoottori.
func renderer_saved() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(OVERRIDE) != OK:
		return 0
	return maxi(0, RENDER_METHODS.find(cfg.get_value("rendering", "renderer/rendering_method", "forward_plus")))


func set_renderer(i: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load(OVERRIDE)
	cfg.set_value("rendering", "renderer/rendering_method", RENDER_METHODS[i])
	cfg.save(OVERRIDE)


func get_v(key: String) -> Variant:
	return values[key]


func set_v(key: String, v: Variant) -> void:
	values[key] = v
	if key in ["quality", "view_distance", "render_scale", "auto_quality"]:
		_pudotus = 0  # pelaajan oma valinta: säätö alkaa siitä
	apply()
	save()


func save() -> void:
	var cfg := ConfigFile.new()
	for k in values:
		cfg.set_value("settings", k, values[k])
	cfg.set_value("settings", "quality_levels", QUALITY.size())
	if kevyt():
		cfg.set_value("settings", "web_version", WEB_VERSION)
	cfg.save(PATH)


## Kameran kaukoraja valitulle näkyvyysetäisyydelle.
func view_far() -> float:
	return VIEW_DIST[clampi(int(values.view_distance), 0, VIEW_DIST.size() - 1)]


## 3D-kuvan tarkkuus: asetus ja selaimessa kevennykset. Myös ikkunan koon muuttuessa.
func _skaalaa() -> void:
	var win := get_window()
	var scale: float = values.render_scale
	if kevyt():
		# Retina-näytöllä ikkunan pisteinä, mutta vähintään MIN_RIVIT korkea kuva: pienessä ikkunassa ja puhelimessa kyltit
		# eivät muuten erotu (#38).
		var rivit := float(win.size.y)
		scale = maxf(scale / maxf(1.0, DisplayServer.screen_get_scale()), minf(scale, MIN_RIVIT / maxf(rivit, 1.0)))
		scale *= [1.0, 0.85, 0.7, 0.7, 0.55][_pudotus]
	win.scaling_3d_scale = scale


func apply() -> void:
	var win := get_window()
	if not Engine.is_editor_hint() and DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if values.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
	_skaalaa()
	win.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][values.quality]
	for b in BUSES:
		_apply_bus(b)
	changed.emit()


## Todellinen grafiikkataso: valittu laatu, tai kevyempi, jos automaattinen säätö on pudottanut varjot.
func taso() -> int:
	return 0 if _pudotus >= 3 else int(values.quality)


## Selaimessa: jos ruudunpäivitys jää neljän sekunnin ajan alle 40:n, kuvan tarkkuus laskee askeleen, sitten varjot jäävät pois.
## Pitkiä ruutuja (lataus, välilehti taustalla) ei lasketa. Säätöä ei tallenneta eikä perutta kesken pelin (ei edestakaista vaihtelua).
func _process(delta: float) -> void:
	if not kevyt() or not values.auto_quality or _pudotus >= 4 or get_tree().paused or delta > 0.25:
		_mitta_t = 0.0
		_mitta_n = 0
		return
	_mitta_t += delta
	_mitta_n += 1
	if _mitta_t < 4.0:
		return
	var fps := _mitta_n / _mitta_t
	_mitta_t = 0.0
	_mitta_n = 0
	if fps < 40.0:
		_pudotus += 1
		apply()


const BUSES := {"Master": "vol_master", "SFX": "vol_sfx", "Ambience": "vol_ambience", "Music": "vol_music"}
## Kiinteä tasonsäätö (dB) asetuksen päälle: taustaäänet ja efektit hieman hiljemmalle, jotta puhe ja musiikki
## erottuvat. Ei muutu pelin aikana.
const BUS_TRIM := {"SFX": -4.0, "Ambience": -4.0}


## Väylän voimakkuus: asetus ja kiinteä tasonsäätö. Väyläefektejä ei käytetä, koska selaimen näytetoisto
## (Godotin oletus selaimessa) ei tue niitä.
func _apply_bus(bus: String) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		var v: float = values[BUSES[bus]]
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)) + BUS_TRIM.get(bus, 0.0))
		AudioServer.set_bus_mute(i, v <= 0.001)


## Toiminnon näppäin hakasulkeissa ohjeisiin, esim. "[E]".
func cap(action: String, extra := "") -> String:
	var k := ""
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				k = OS.get_keycode_string((ev as InputEventKey).physical_keycode)
				break
	return "[%s]" % (k + (" / " + extra if extra != "" else ""))


## Kahden toiminnon pari ohjeisiin, esim. "[W/S]".
func pair(a: String, b: String) -> String:
	return "[%s/%s]" % [cap(a).trim_prefix("[").trim_suffix("]"), cap(b).trim_prefix("[").trim_suffix("]")]
