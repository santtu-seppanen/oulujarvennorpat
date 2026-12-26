extends Node3D
## Oulujärven norpat: pelin juuri. Rakentaa ympäristön (taivas, aurinko), maailman (world.gd), pelaajan
## (on_foot.gd), HUD:n (kompassi, tutka, sijainti ja kunto), kartan (M) ja valikot. Aloituspaikka
## 64.432089 N, 26.886448 E, Äpätti, Vaala.

const Latausaika := preload("res://scripts/latausaika.gd")
const Lisapaketti := preload("res://scripts/lisapaketti.gd")
const B := preload("res://scripts/build.gd")
const Terrain := preload("res://scripts/terrain.gd")
const World := preload("res://scripts/world.gd")
const OnFoot := preload("res://scripts/on_foot.gd")
const Ambience := preload("res://scripts/ambience.gd")
const Compass := preload("res://scripts/compass.gd")
const Minimap := preload("res://scripts/minimap.gd")
const MapView := preload("res://scripts/map_view.gd")
const HintBar := preload("res://scripts/hint_bar.gd")
const Menu := preload("res://scripts/menu.gd")
const Sun := preload("res://scripts/sun.gd")
const Porukka := preload("res://scripts/porukka.gd")
const Ai := preload("res://scripts/ai.gd")
const Kumivene := preload("res://scripts/kumivene.gd")
const Mokki := preload("res://scripts/mokki.gd")
const Moninpeli := preload("res://scripts/moninpeli.gd")
const Sauna := preload("res://scripts/sauna.gd")
const Kokkaus := preload("res://scripts/kokkaus.gd")
const Kahvi := preload("res://scripts/kahvi.gd")
const Mustikat := preload("res://scripts/mustikat.gd")
const Paikkarit := preload("res://scripts/paikkarit.gd")
const Korttipeli := preload("res://scripts/korttipeli.gd")
const Oodi := preload("res://scripts/oodi.gd")
const Chat := preload("res://scripts/chat.gd")
const WcGame := preload("res://scripts/wc_game.gd")
const SytytysGame := preload("res://scripts/sytytys_game.gd")
const Rinnepissa := preload("res://scripts/rinnepissa.gd")
const Rantatennis := preload("res://scripts/rantatennis.gd")
const Majavapallo := preload("res://scripts/majavapallo.gd")
const Amerikanpallo := preload("res://scripts/amerikanpallo.gd")
const Frisbee := preload("res://scripts/frisbee.gd")
const Molkky := preload("res://scripts/molkky.gd")
const Kitara := preload("res://scripts/kitara.gd")
const Pelivalinta := preload("res://scripts/pelivalinta.gd")
const Tutkimusmatka := preload("res://scripts/tutkimusmatka.gd")
const Auto := preload("res://scripts/auto.gd")
const Tarina := preload("res://scripts/tarina.gd")
const Saapuminen := preload("res://scripts/saapuminen.gd")
const OmatKatkot := preload("res://scripts/omat_katkot.gd")
const Baari := preload("res://scripts/baari.gd")
const Tarjoilupoyta := preload("res://scripts/tarjoilupoyta.gd")
const Loppu := preload("res://scripts/loppu.gd")
const Grilli := preload("res://scripts/grilli.gd")
const Nuotio := preload("res://scripts/nuotio.gd")
const Pyyhkeet := preload("res://scripts/pyyhkeet.gd")
const Kalastus := preload("res://scripts/kalastus.gd")
const Makkara := preload("res://scripts/makkara.gd")
const Muistelu := preload("res://scripts/muistelu.gd")
const Ohje := preload("res://scripts/ohje.gd")
const Lautapeli := preload("res://scripts/lautapeli.gd")
const Afrikantahti := preload("res://scripts/afrikantahti.gd")
const Tyopuhelu := preload("res://scripts/tyopuhelu.gd")
const Muskelivene := preload("res://scripts/muskelivene.gd")
const Reitti := preload("res://scripts/reitti.gd")
const Happybeach := preload("res://scripts/happybeach.gd")
## Aloituspaikat pihan kehyksessä (u, v): Santtu teltalla, Marko pöydän ääressä, Jaakko etuterassilla,
## Jukka grillillä.
const SPAWNS := [Vector2(-6.9, 1.2), Vector2(-4.9, -1.05), Vector2(-2.2, 3.6), Vector2(-8.6, -1.6)]

## Aloituspisteen maantieteelliset koordinaatit ja metrit astetta kohden (GRS80, 64,43° N): HUD:n sijainti.
const START_LAT := 64.432089
const START_LON := 26.886448
const M_PER_DEG_LAT := 111483.9
const M_PER_DEG_LON := 48185.5

static var skip_menu := false

var state := "menu"
var world: Node3D
var player: CharacterBody3D
var _env: Environment
var _sun: DirectionalLight3D
var sun: Node
var _hud: CanvasLayer
var _place: Label
var _coords: Label
var _fps_label: Label
var _stamina: ProgressBar
var _compass: Control
var _map: Control
var _menu: CanvasLayer
var _start_offset := Vector3.ZERO
var crew: Array = []
var crew_modes: Array = []  # player | ai | remote (moninpelissä toisen koneen ohjaama)
var player_index := 0
var mp: Node
## Alamökin minipeli käynnissä: "" | sauna | kokkaus | kahvi | kortit (vastaava solmu: start, act, stop, prompt).
var activity := ""
var sauna: Node
var kokkaus: Node
var kahvi: Node  # Jukan aamukahvit liedellä (kahvi.gd)
var mustikat: Node3D  # mustikkamättäät metsässä: suihku paranee (mustikat.gd)
var kortit: Node
var chat: Node
var pissa: Node3D  # rinteeseen virtsaaminen pitkospuilla (rinnepissa.gd)
var wc: CanvasLayer = null  # huussin minipeli käynnissä (wc_game.gd)
var _sytytys_for := "sauna"  # mitä sytytysminipeli sytyttää: "sauna" | "nuotio"
var sytytys: CanvasLayer = null  # saunan sytytys käynnissä (sytytys_game.gd)
var tennis: Node3D  # Spartan pinkiponki ylämökin edessä (rantatennis.gd)
var majava: Node3D  # majavapallo pinkipongin kentän vieressä (majavapallo.gd)
var heittely: Node3D  # amerikanpallo: heittely vedessä (amerikanpallo.gd)
var molkky: Node3D  # mölkky pinkipongin kentällä (molkky.gd)
var kitara: Node3D  # kitara ja yhteislaulut nuotiolla (kitara.gd)
var frisbee: Node3D  # frisbee vedessä samalla alueella (frisbee.gd)
var _picker: CanvasLayer  # pelivalinta auki (pelivalinta.gd)
var ballgames: Array = []  # yhteiset pallopelit (pallopeli.gd): tennis, heittely ja majavapallo
var maine := 50  # mainepisteet 0-100: laskevat mm. liiallisesta flirttailusta Sinikan kanssa (baari.gd)
var grilli: Node  # Markon pihvit grillikatoksessa (grilli.gd)
var saapuminen: Node  # saapumiskohtaus uuden pelin alussa (saapuminen.gd)
var nuotio: Node  # nuotiopaikka rannalla (nuotio.gd)
var makkara: Node  # makkaranpaisto nuotiolla (makkara.gd)
var pyyhkeet: Node3D  # omat pyyhkeet naulakossa alamökin ulkoseinällä (pyyhkeet.gd)
var kalastus: Node3D  # vapa ja kalastus laiturilta tai kumiveneestä (kalastus.gd)
var ohje: Node  # minipelien ohjeruutu (ohje.gd)
var muistelu: Node  # "Muistatko kun" -tarinat nuotiolla (muistelu.gd)
var lautapeli: Node  # lautapelien valinta ja ysäritrivia keittiön pöydässä (lautapeli.gd)
var afrikka: Node  # Afrikan tähti -lautapeli keittiön pöydässä (afrikantahti.gd)
var tyopuhelu: Node  # Jaakon työpuhelu saunassa (tyopuhelu.gd)
var muskelivene: CharacterBody3D  # muskelivene: Äpätin satama ja Happy Beachin laituri (muskelivene.gd)
var loppu: Node  # pelin lopun cutscenet: voitto sunnuntaina, häviö maineen loppuessa (loppu.gd)
var tarjoilu: Node3D  # ulkotarjoilupöytä: kahvi ja pyttipannu (tarjoilupoyta.gd)
var baari: Node  # Happy Beachin baarirakennuksen toiminnot sisällä (baari.gd)
var omat_katkot: Node3D  # pelaajan omat kätköt lähimaastossa (omat_katkot.gd)
var retki: Node3D  # tutkimusmatka kumiveneellä viinakätkölle (tutkimusmatka.gd)
var car: CharacterBody3D  # farmariauto: ajo Happy Beachille ja takaisin (auto.gd)
var tarina: Node  # mökkiviikonlopun tehtävät torstaista sunnuntaihin (tarina.gd)
var _coffee_pending := false  # kahvikutsu odottaa kahvia tai pallopelin loppua
var _coffee_pending_day := -1
var _ride_crew: Array = []  # porukka autossa tai Happy Beachillä paikallaan (hahmojen indeksit)
var _ride_by := ""  # "auto" | "vene": millä porukka lähti (ratkaisee, milloin he palaavat pihalle)
var oodi: Node  # keskiyön oodi Oulujärvelle etuterassilla (oodi.gd)
## Päikkärit ylämökissä: jäljellä oleva uniaika ja ruudun pimennys.
## Nauhoitetut repliikit (puhe.gd): Jukan kahvihuuto ja porukan kommentit matkalla Happy Beachille.
const COFFEE_LINES := ["Kahville! Pannukahvit on valmiina.", "Herätys, kahvit on pöydässä!", "Kaffelle, pojat!"]
const RIDE_LINES_A := ["Happy Beach! Mennään baarille.", "Hieno reissu. Kuka tarjoaa ekat?", "Tänne pääsee nopeammin veneellä."]
const RIDE_LINES_B := ["Happy Beach! Mennään baarille.", "Täällä on kyllä kauniit maisemat.", "Kuka tarjoaa ekat?"]
const NAP_T := 10.0
const NIGHT_T := 16.0  # yöunien välianimaation kesto
const WAKE_HOUR := 7  # yöunilta herätään aamuseitsemältä
var _nap_t := 0.0
var _nap_len := NAP_T
var _nap_night := false  # välianimaatio on oodin jälkeinen yö, ei päiväpäikkärit
var _nap_fx: ColorRect
var _nap_scene: Node3D  # välianimaatio: norpat nukkumassa ylämökissä (paikkarit.gd)
var _nap_day := -1  # päivä, jolloin klo 16 päikkärikutsu on jo tullut
var _coffee_day := -1  # päivä, jolloin Jukka on jo huutanut kahville
var _toast: Label
var _toast_t := 0.0
var _toast_queue: Array = []  # [teksti, kesto]: jonotetut ilmoitukset (toast(..., true)) näytetään peräkkäin
var _toast_queued := false  # näkyvä ilmoitus on jonosta: tavallinen ilmoitus ei katkaise sitä
var _was_fps := false
var _drunk_label: Label
var _drunk_fx: ColorRect
var _was_out := false
## Minipeleissä katsotaan silmistä: lauteilta kiukaalle, hellalla pannuun, pöydässä kortteihin (kallistus).
const ACTIVITY_PITCH := {"sauna": -0.3, "kokkaus": -0.9, "kahvi": -0.9, "kortit": -0.42, "baari": -0.1, "grilli": -0.5,
	"makkara": -0.5, "kalastus": -0.2, "muistelu": -0.45, "kitara": -0.3, "lautapeli": -0.42, "afrikka": -0.42}
const LOOK_YAW := 1.9  # pöydässä ja lauteilla katse kääntyy näin paljon sivulle (A/D, hiiren oikea nappi)
var boat: CharacterBody3D
var _amb: Node
var _mm: Control
var _clock: Label
var _prompt: Control  # toimintovihje näppäinhattuina (hint_bar.gd)


func _ready() -> void:
	Latausaika.merkitse("main alkaa")
	_setup_input()
	_setup_environment()
	world = World.new()
	add_child(world)
	for i in Porukka.CREW.size():
		var b := OnFoot.new()
		b.world = world
		b.look = Porukka.look(i)
		b.crew_index = i
		b.display_name = Porukka.CREW[i].name
		add_child(b)
		Porukka.decorate(i, b.body())
		var w: Vector2 = Mokki.yw(SPAWNS[i].x, SPAWNS[i].y)
		b.global_position = Vector3(w.x, Mokki.DY + 0.1, w.y)
		b.rotation.y = randf() * TAU
		crew.append(b)
		crew_modes.append("")
	Latausaika.merkitse("porukka")
	player = crew[0]
	boat = Kumivene.new()
	add_child(boat)
	var bw: Vector2 = Mokki.yw(-4.6, 9.0)
	boat.global_position = Vector3(bw.x, 0.0, bw.y)
	boat.rotation.y = atan2(-Mokki.LAKE.x, -Mokki.LAKE.y) + 0.6
	car = Auto.new()
	add_child(car)
	car.game = self
	car.place(Reitti.HOME_SPOT, Reitti.ROUTE[1])
	car.arrived.connect(_car_arrived)
	_amb = Ambience.new()
	_amb.player = player
	add_child(_amb)
	_build_hud()
	choose_character(0)
	Latausaika.merkitse("HUD")
	mp = Moninpeli.new()
	mp.game = self
	add_child(mp)
	world.mokki.bodies = crew
	sauna = Sauna.new()
	sauna.game = self
	add_child(sauna)
	world.happy.game = self
	loppu = Loppu.new()
	loppu.game = self
	add_child(loppu)
	tarjoilu = Tarjoilupoyta.new()
	tarjoilu.game = self
	add_child(tarjoilu)
	kokkaus = Kokkaus.new()
	kokkaus.game = self
	add_child(kokkaus)
	kahvi = Kahvi.new()
	kahvi.game = self
	add_child(kahvi)
	Latausaika.merkitse("sauna, kokkaus, kahvi")
	grilli = Grilli.new()
	grilli.game = self
	add_child(grilli)
	nuotio = Nuotio.new()
	nuotio.game = self
	add_child(nuotio)
	pyyhkeet = Pyyhkeet.new()
	pyyhkeet.game = self
	add_child(pyyhkeet)
	kalastus = Kalastus.new()
	kalastus.game = self
	add_child(kalastus)
	makkara = Makkara.new()
	makkara.game = self
	add_child(makkara)
	kitara = Kitara.new()
	kitara.game = self
	add_child(kitara)
	muistelu = Muistelu.new()
	muistelu.game = self
	add_child(muistelu)
	ohje = Ohje.new()
	add_child(ohje)
	lautapeli = Lautapeli.new()
	lautapeli.game = self
	add_child(lautapeli)
	afrikka = Afrikantahti.new()
	afrikka.game = self
	add_child(afrikka)
	tyopuhelu = Tyopuhelu.new()
	tyopuhelu.game = self
	add_child(tyopuhelu)
	muskelivene = Muskelivene.new()
	muskelivene.game = self
	muskelivene.moorings = [world.satama.harbor, Happybeach.jetty_mooring()]
	add_child(muskelivene)
	Latausaika.merkitse("minipelit, muskelivene")
	muskelivene.place(0)
	muskelivene.docked.connect(_motorboat_docked)
	muskelivene.arrived.connect(func(idx: int) -> void: muskelivene.dock(idx))
	mustikat = Mustikat.new()
	mustikat.game = self
	add_child(mustikat)
	Latausaika.merkitse("mustikat")
	_nap_scene = Paikkarit.new()
	add_child(_nap_scene)
	Latausaika.merkitse("päikkärikohtaus")
	# Tietokoneen hahmojen puheet (esim. klo 16 "päikkäreille!") kuplina.
	world.mokki.talk.connect(func(who: String, text: String) -> void:
		for j in Porukka.CREW.size():
			if Porukka.CREW[j].name == who:
				chat.ai_say(j, text))
	world.mokki.napped.connect(_coffee_call)
	mp.on("kahvikutsu", func(_d: Dictionary, _from: int) -> void: _coffee_shout())
	mp.on("uni", func(d: Dictionary, _from: int) -> void: _remote_nap(bool(d.y)))
	mp.on("auto", func(d: Dictionary, _from: int) -> void: _remote_ride(bool(d.on)))
	mp.on("vene", func(d: Dictionary, _from: int) -> void:
		_remote_motorboat(bool(d.on), int(d.get("i", 0)), int(d.get("at", -1))))
	mp.on("vene_s", func(d: Dictionary, _from: int) -> void:
		if muskelivene.remote:
			muskelivene.net_apply(d.s))
	mp.on("auto_s", func(d: Dictionary, _from: int) -> void:
		if car.remote:
			car.net_apply(d.s))
	kortit = Korttipeli.new()
	kortit.game = self
	add_child(kortit)
	pissa = Rinnepissa.new()
	pissa.game = self
	add_child(pissa)
	tennis = Rantatennis.new()
	tennis.game = self
	add_child(tennis)
	majava = Majavapallo.new()
	majava.game = self
	add_child(majava)
	heittely = Amerikanpallo.new()
	heittely.game = self
	add_child(heittely)
	frisbee = Frisbee.new()
	frisbee.game = self
	add_child(frisbee)
	molkky = Molkky.new()
	molkky.game = self
	add_child(molkky)
	Latausaika.merkitse("korttipeli, pallopelit")
	ballgames = [tennis, heittely, majava, frisbee, molkky]
	retki = Tutkimusmatka.new()
	retki.game = self
	add_child(retki)
	Latausaika.merkitse("tutkimusmatka")
	baari = Baari.new()
	baari.game = self
	add_child(baari)
	omat_katkot = OmatKatkot.new()
	omat_katkot.game = self
	add_child(omat_katkot)
	chat = Chat.new()
	chat.game = self
	add_child(chat)
	oodi = Oodi.new()
	oodi.game = self
	add_child(oodi)
	tarina = Tarina.new()
	tarina.game = self
	add_child(tarina)
	saapuminen = Saapuminen.new()
	saapuminen.game = self
	add_child(saapuminen)
	Latausaika.merkitse("baari, oodi, tarina, saapuminen")
	_menu = Menu.new()
	_menu.game = self
	add_child(_menu)
	Latausaika.merkitse("valikko")
	Settings.changed.connect(_apply_settings)
	_apply_settings()
	Latausaika.merkitse("main valmis")
	get_tree().process_frame.connect(func() -> void:
		Latausaika.merkitse("ensimmäinen ruutu")
		var paketit := Lisapaketti.new()
		paketit.musiikki_valmis.connect(func() -> void:
			_menu.music_ready()
			saapuminen.music_ready())
		add_child(paketit), CONNECT_ONE_SHOT)
	if skip_menu:
		skip_menu = false
		_start_play()
	else:
		_menu.open_main()


func _start_play() -> void:
	state = "play"
	# Valikon sulkeva saapumiskohtaus on jo piilottanut HUDin; kohtaus palauttaa sen itse lopussa.
	_hud.visible = not in_cutscene()
	if not in_cutscene():
		player.activate_camera()


## Valikon kutsu, kun alkuvalikko suljetaan.
func start_position() -> Vector3:
	return world.start_position()


func map_sources() -> Array:
	return world.sources()


func map_open() -> bool:
	return _map.visible


## Pelaaja omalle aloituspaikalleen mökin terassille, katse järvelle.
func respawn() -> void:
	end_activity()
	_reset_ride()
	if player.boat != null:
		player.leave_boat()
	player.set_hidden_inside(false)
	player.pose = ""
	var w: Vector2 = Mokki.yw(SPAWNS[player_index].x, SPAWNS[player_index].y)
	player.global_position = Vector3(w.x, Mokki.DY + 0.1, w.y)
	player.rotation.y = atan2(-Mokki.LAKE.x, -Mokki.LAKE.y)
	player.velocity = Vector3.ZERO
	player.activate_camera()


## Pelaaja ohjaa hahmoa i, muita ohjaa tietokone.
func choose_character(i: int) -> void:
	_reset_ride()
	for j in crew.size():
		set_crew_mode(j, "player" if j == i else "ai")
	set_player(i)


## Kuka hahmoa j ohjaa: tämän koneen pelaaja, tietokone tai (moninpelissä) toinen kone.
func set_crew_mode(j: int, mode: String) -> void:
	if crew_modes[j] == mode:
		return
	crew_modes[j] = mode
	var b: CharacterBody3D = crew[j]
	if b.brain != null:
		b.brain.reset()  # vapauttaa istumapaikan
		b.brain = null
	if b.boat != null and mode == "ai":
		b.leave_boat()
	b.set_remote(mode == "remote")
	b.is_player = mode == "player"
	b.controls_enabled = true
	if mode == "player":
		CamCtl.mark_own_body(b.body())
		return
	if mode == "ai":
		b.brain = Ai.new(b, world.mokki, sun, Porukka.CREW[j].name)
	for mi in b.body().find_children("*", "VisualInstance3D", true, false):
		(mi as VisualInstance3D).layers = 1


## Kamera, HUD ja äänet seuraamaan hahmoa i.
func set_player(i: int) -> void:
	end_activity()
	if _nap_t > 0.0:
		_wake()
	if pissa != null and pissa.active:
		pissa.stop()
	for g in ballgames:
		g.stop()
	player_index = i
	player = crew[i]
	_amb.player = player
	_map.player = player
	_compass.player = player
	_mm.player = player
	player.activate_camera()


func _process(delta: float) -> void:
	if state == "menu" and not _menu.visible:
		_start_play()
	# Minipelissä A/D kääntää katsetta (hahmo istuu paikallaan), esim. pöydässä muita pelaajia kohti.
	if activity != "" and not activity in ["makkara", "muistelu", "kalastus", "kitara"] and not (activity == "baari" and baari.in_game) and not Chat.typing and not get_tree().paused:
		var turn := Input.get_axis("right", "left")
		if turn != 0.0:
			CamCtl.yaw = clampf(CamCtl.yaw + turn * 1.6 * delta, -LOOK_YAW, LOOK_YAW)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		RenderingServer.global_shader_parameter_set("lod_eye", cam.global_position)
		if world.mokki != null:
			world.mokki.update_roofs(cam.global_position, player.global_position + Vector3.UP * 1.5)
	if world.trees != null:
		world.trees.update_around(player.global_position)
	var night := 1.0 - smoothstep(-5.0, 3.0, sun.altitude)
	# Valot päivitetään vain, kun yön aste on muuttunut (hidas muutos, ei tarvetta joka frame).
	if absf(night - _night_set) > 0.002 or (night != _night_set and (night == 0.0 or night == 1.0)):
		_night_set = night
		if world.mokki != null:
			world.mokki.set_lamp(night)
		if world.happy != null:
			world.happy.set_lamp(night)
		if world.satama != null:
			world.satama.set_lamp(night)
		if car != null:
			car.set_night(night)
	if car != null:
		_ride_check()
	if _coffee_pending:
		if sun.local().day != _coffee_pending_day:
			_coffee_pending = false
		else:
			_coffee_call()
	if _nap_t > 0.0:
		_nap_t -= delta
		# Häivytys mustaan välianimaation alussa ja lopussa.
		var edge := 1.0 - minf(1.0, minf((_nap_len - _nap_t) / 1.2, _nap_t / 1.2))
		# Yöllä valo hiipuu kohtauksen kuluessa: ruutu tummuu hiljalleen.
		var dusk := 0.55 * smoothstep(0.15, 1.0, 1.0 - _nap_t / _nap_len) if _nap_night else 0.0
		_nap_fx.color.a = maxf(edge, dusk)
		if _nap_t <= 0.0:
			_wake()
	_nap_call()
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if _nap_t > 0.0 and event.is_action_pressed("interact"):
		_wake()
		return
	if state != "play" or get_tree().paused or wc != null or sytytys != null or pissa.active or _nap_t > 0.0:
		return
	if car.passenger != null or muskelivene.passenger != null:
		if event.is_action_pressed("map"):
			_map.open()
			get_viewport().set_input_as_handled()
		return
	if muskelivene.driver != null:
		# Muskeliveneessä: E telakoi satamaan, G kytkee automaattiajon, muut näppäimet (kaasu, ohjaus, V) ohjaavat venettä.
		if event.is_action_pressed("interact"):
			_leave_motorboat()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_G \
				and not Chat.typing:
			_toggle_boat_autopilot()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("map"):
			_map.open()
			get_viewport().set_input_as_handled()
		return
	if car.driver != null:
		# Ratissa: E pysäyttää ja nousee pois, G kytkee automaattiajon; muut näppäimet (ajo, torvi, V) ohjaavat autoa.
		if event.is_action_pressed("interact"):
			_leave_car()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_G \
				and not Chat.typing:
			_toggle_autopilot()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("map"):
			_map.open()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("map"):
		_map.open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		if activity == "baari" and baari.in_game:
			pass  # pajatso tai hedelmäpeli lukee E:n itse
		elif activity != "":
			_activity_node().act()
		elif _ballgame() != null:
			_ballgame().act()
		elif player.boat != null:
			player.leave_boat()
		else:
			var it := _interaction()
			if it.has("cb"):
				it.cb.call()
	elif activity == "kortit" and event.is_action_pressed("jump"):
		kortit.deal()  # välilyönti jakaa kortit
	elif _ballgame() != null and event is InputEventKey and event.pressed and event.keycode == KEY_F:
		_ballgame().stop()  # F lopettaa pallopelin
	elif activity != "" and not (activity == "baari" and baari.in_game) and _activity_node().has_method("keeps_arrows") \
			and _activity_node().keeps_arrows() and (event.is_action_pressed("forward") or event.is_action_pressed("back")):
		pass  # valikko käyttää ylös/alas-näppäimiä valintaan (muistelu.gd, lautapeli.gd, afrikantahti.gd): F lopettaa
	elif activity != "" and _activity_node().has_method("keeps_arrows") and _activity_node().keeps_arrows() \
			and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F:
		end_activity()
	elif activity != "" and not (activity == "baari" and baari.in_game) \
			and event.is_action_pressed("mount"):
		end_activity()
	elif activity != "" and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# Vapaalla kursorilla (korttipöytä) hiiren oikea nappi pohjassa katsellaan ympärille.
		CamCtl.yaw = clampf(CamCtl.yaw - event.relative.x * 0.005, -LOOK_YAW, LOOK_YAW)
		CamCtl.pitch = clampf(CamCtl.pitch - event.relative.y * 0.005, -1.1, 0.5)
	elif event.is_action_pressed("drink") and activity == "" and kalastus.can_start():
		start_activity("kalastus")  # vapa mukana laiturilla tai kumiveneessä
	elif event.is_action_pressed("drink") and activity == "" and player.boat != null:
		retki.toggle()  # veneessä Q: tutkimusmatka viinakätkölle
	elif event.is_action_pressed("drink") and activity == "" and tarjoilu.near(player.global_position):
		if tarjoilu.pihvit > 0:  # Q tarjoilupöydällä: syö pihvi tai pyttipannua
			tarjoilu.eat_steak()
		else:
			kokkaus.eat()
	elif event.is_action_pressed("drink") and activity == "" and _can_act() and nuotio.near(player.global_position):
		if not nuotio.lit:
			toast("Nuotio on sammunut. Sytytä tuli ensin (E).", 3.0)
		elif not sunset_now():
			toast("Tarinoita kerrotaan vasta auringonlaskun aikaan (tänään klo %s)." % sun.today()["set"], 4.0)
		else:
			start_activity("muistelu")
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_G and activity == "" \
			and not Chat.typing and _can_act() and nuotio.near(player.global_position):
		if nuotio.lit:
			start_activity("kitara")
		else:
			toast("Nuotio on sammunut. Sytytä tuli ensin (E).", 3.0)
	elif event.is_action_pressed("drink") and activity == "" and _can_act() and _at_kitchen_table():
		start_activity("lautapeli")
	elif event.is_action_pressed("drink") and activity == "" and _near_stash():
		_booze()
	elif event.is_action_pressed("drink") and activity == "" and _can_act() and Mokki.at_outhouse(player.global_position):
		_start_wc("kakkonen")
	elif event.is_action_pressed("drink") and activity == "" and _can_act() and Mokki.at_cabin_wardrobe(player.global_position):
		_toggle_dress()  # Q käy vaatekaapilla siinä missä E


# --- Kätköt: saunan takana rinteessä, rannan rinteessä (ranta.gd) ja tutkimusmatkan kätkö (tutkimusmatka.gd) ----

func _near_stash() -> bool:
	if player.pose == "Sammunut" or player.boat != null:
		return false
	var s: Vector3 = world.mokki.stash_pos
	var p := player.global_position
	return (Vector2(p.x - s.x, p.z - s.z).length() < 1.5 and p.y > Mokki.DY - 0.3 and p.y < Mokki.DY + 1.2) \
		or _near_beach_stash()


## Metsän kätköt: rannan rinteessä ja tutkimusmatkan kätkö.
func _near_beach_stash() -> bool:
	var s: Vector3 = world.ranta.stash_pos
	var p := player.global_position
	return (Vector2(p.x - s.x, p.z - s.z).length() < 1.6 and absf(p.y - s.y) < 1.5) or retki.near_stash(p) \
		or omat_katkot.near(p)


## Viinakätköosoitin: kompassin keltainen merkki lähimpään kätköön (saunan takana, rannan rinteessä tai
## tutkimusmatkan kätkö); tutkimusmatkalla aina matkan kätköön (paluulla taas lähimpään).
func _point_to_stash(p: Vector3) -> void:
	var best := Vector2.INF
	var list: Array = [retki.stash_pos] if retki.active and retki.state != "paluu" else [world.mokki.stash_pos, world.ranta.stash_pos, retki.stash_pos] + omat_katkot.spots
	for s: Vector3 in list:
		var q := Vector2(s.x, s.z)
		if q.distance_to(Vector2(p.x, p.z)) < best.distance_to(Vector2(p.x, p.z)):
			best = q
	_compass.cache = best
	_compass.cache_text = "kätkö %d m" % roundi(best.distance_to(Vector2(p.x, p.z)))


## Viinaa haettu tutkimusmatkan kätköltä: tehtävä, ja oman kätkön tekeminen avautuu.
func _stash_fetched() -> void:
	if not retki.near_stash(player.global_position):
		return
	tarina.complete("katkohaku")
	tarina.unlock_stash()


## Uusi kätkö lähimaastoon (E sopivassa paikassa, kun tekeminen on avattu).
func _make_stash() -> void:
	omat_katkot.build_at(player.global_position)
	Sfx.play("pickup", -6.0)
	toast("Uusi kätkö kaivettu havujen alle! Kompassi näyttää lähimmän kätkön. (E olut, Q viina)", 5.0)
	tarina.complete("uusikatko")


func _beer() -> void:
	tarina.complete("katko")
	_stash_fetched()
	player.drink(0.22)
	toast(["Kylmä olut kätköstä. Kippis!", "Tsuih! Taas yksi kylmä.", "Olutta riittää – kätkö ei tyhjene."][randi() % 3]
		+ " (%d. huikka, %.1f ‰)" % [player.drinks, player.promille])


func _booze() -> void:
	tarina.complete("katko")
	_stash_fetched()
	player.drink(0.45)
	toast(["Huikka viinaa. Polttaa!", "Viinapullo kiertää – ja kirvelee.", "Hyi saakeli, mutta hyvää."][randi() % 3]
		+ " (%d. huikka, %.1f ‰)" % [player.drinks, player.promille])


static func drunk_text(pm: float) -> String:
	if pm < 0.3:
		return ""
	if pm < 0.8:
		return "hiprakassa"
	if pm < 1.5:
		return "humalassa"
	if pm < 2.2:
		return "kännissä"
	if pm < 3.0:
		return "kaatokännissä"
	if pm < 3.6:
		return "tolkuttomassa humalassa – kävely ei onnistu"
	return "sammunut"


## Kourallinen mustikoita: suihku pitenee (rinnepissa.gd), Markolla erikoiskyvyn päälle.
func _eat_berries(k: int) -> void:
	mustikat.eat(k, player_index)
	var n: int = mustikat.eaten[player_index]
	var t := "Mustikoita! Suihku paranee (%d/%d kourallista)." % [n, Mustikat.MAX]
	if Porukka.CREW[player_index].name != "Marko" and n >= Mustikat.MAX:
		t = "Mustikkavoimaa täynnä – Markon kaareen ei silti ylletä."
	toast(t, 3.0)


## Pallopeli, jossa oma pelaaja on mukana (tai null).
func _ballgame() -> Node3D:
	for g in ballgames:
		if g.active:
			return g
	return null


# --- Päikkärit ylämökissä -------------------------------------------------------------------------------------

## Päikkärien jälkeen Jukka huutaa porukan kahville (kerran päivässä): kupit alamökin keittiön pöydässä.
## Huuto lähtee kaikille koneille (viesti "kahvikutsu"); kupit kulkevat kahvi.gd:n viestillä.
func _coffee_call() -> void:
	if kahvi.kupit <= 0 or ball_playing() or travelling():
		# Kahvia ei tule itsestään: huuto odottaa (_process), kunnes Jukka on oikeasti keittänyt (kahvi.gd).
		if not _coffee_pending:
			_coffee_pending = true
			_coffee_pending_day = sun.local().day
		return
	_coffee_pending = false
	var j := _coffee_shout()
	if j < 0:
		return
	mp.send({"t": "kahvikutsu"})


## Jukan huuto tällä koneella (kerran päivässä): kupla, puhe ja ilmoitus. Palauttaa Jukan indeksin tai -1.
func _coffee_shout() -> int:
	var day: int = sun.local().day
	if _coffee_day == day or travelling():
		return -1
	_coffee_day = day
	var j := -1
	for i in Porukka.CREW.size():
		if Porukka.CREW[i].name == "Jukka":
			j = i
	if j < 0:
		return -1
	if at_beach():
		return j  # Happy Beachilla mökin kahvihuuto ei kuulu
	chat.show_message(j, COFFEE_LINES[day % 3])
	if j != player_index:
		toast("Jukka huutaa kahville: kupit alamökin keittiön pöydässä.", 4.0)
	return j


## Klo 16 aikoihin porukka lähtee päikkäreille (ai.gd): kerran päivässä ilmoitus pelaajalle.
func _nap_call() -> void:
	var lt: Dictionary = sun.local()
	if sun.after_first_day() and lt.hour == 16 and lt.minute < 10 and _nap_day != lt.day and not travelling():
		_nap_day = lt.day
		if at_beach():
			return  # mökin päikkäriviesti ei kuulu Happy Beachille
		var t := "Kello on neljä: porukka lähtee päikkäreille ylämökkiin."
		if Porukka.CREW[player_index].name == "Jukka":
			t += " Jukka keittää sillä aikaa kahvit."
		else:
			t += " E ylämökin sängyn vieressä."
		toast(t, 5.0)


## Ylämökkiin nukkumaan: hahmo sisään, välianimaatio mökin sisältä (norpat nukkumassa). Herätessä kunto on
## täynnä ja humala laskenut.
func _nap(night := false, send := true) -> void:
	if at_beach():
		return  # Happy Beachiltä ei hypätä mökille
	end_activity()
	for g in ballgames:
		g.stop()  # kesken jäänyt pihapeli loppuu, ja tietokoneen hahmot pääsevät nukkumaan
	if send:
		mp.send({"t": "uni", "y": night})  # kaverit seuraavat mukana (kuten autossa)
	_crew_to_bed(night)
	_nap_night = night
	_nap_len = NIGHT_T if night else NAP_T
	player.controls_enabled = false
	player.velocity = Vector3.ZERO
	player.set_hidden_inside(true)
	Sfx.play("door", -6.0)
	if _nap_fx == null:
		var layer := CanvasLayer.new()
		layer.layer = 15
		add_child(layer)
		_nap_fx = ColorRect.new()
		_nap_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
		_nap_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_nap_fx.color = Color(0.02, 0.02, 0.05, 0.0)
		layer.add_child(_nap_fx)
		var l := _label(layer, 30)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40)
		_nap_fx.set_meta("label", l)
	_nap_fx.visible = true
	var nl: Label = _nap_fx.get_meta("label")
	nl.text = "Hyvää yötä… (E: herää)" if night else "Zzz… päikkärit ylämökissä (E: herää)"
	nl.visible = true
	_nap_fx.color.a = 1.0
	_hud.visible = false
	chat._ui.visible = false  # puhekupla- ja viestilista pois välianimaation ajaksi
	chat.bubbles_hidden = true
	_amb.indoor = "yo" if night else "paiva"
	_nap_scene.play(night, _nap_len)
	_nap_t = _nap_len


## Oodin jälkeen (oodi.gd) koko porukka ylämökkiin yöunille: tietokoneen hahmot kävelevät sinne, pelaaja nukkuu
## välianimaation ajan ja herää aamulla.
func go_to_bed() -> void:
	if at_beach():
		return
	if state != "play" or _nap_t > 0.0 or not _can_act() or car.passenger != null or muskelivene.passenger != null:
		_crew_to_bed(true)
		return
	_nap(true, false)  # jokainen kone aloittaa oodin lopussa itse, viestiä ei tarvita


## Pinkiponki tai amerikanpallo on käynnissä: kaikki ovat pelaamassa, joten kukaan ei tee ruokaa eikä kahvia.
func ball_playing() -> bool:
	for g in ballgames:
		if g.session:
			return true
	return false


## Pelaaja on autolla tai veneellä (kuskina tai kyydissä): mökillä ei tapahdu mitään, ennen kuin ollaan perillä.
func travelling() -> bool:
	return car.driver != null or car.passenger != null or muskelivene.driver != null or muskelivene.passenger != null \
		or player.boat != null


## Pelaaja on Happy Beachillä (alue, ravintola ja terassi): ei oodia, ei päikkäreitä eikä yöunia mökille.
func at_beach() -> bool:
	return Happybeach.in_camp(player.global_position)


## Tietokoneen hahmot ylämökkiin: yöllä kaikki (myös Jukka), päivällä kaikki paitsi Jukka.
func _crew_to_bed(night: bool) -> void:
	for j in crew.size():
		var b: CharacterBody3D = crew[j]
		if crew_modes[j] == "ai" and b.brain is Ai:  # pihapelissä oleva (pallopeli.gd Brain) jää peliin
			if night:
				b.brain.go_to_bed()
			else:
				b.brain.go_nap()


## Toinen pelaaja meni päikkäreille tai yöunille: oma pelaaja seuraa mukana, jos pystyy.
func _remote_nap(night: bool) -> void:
	if state != "play" or _nap_t > 0.0 or at_beach():
		return
	if not night and Porukka.CREW[player_index].name == "Jukka":
		_crew_to_bed(false)  # Jukka ei nuku päikkäreitä, vaan keittää kahvit
		return
	if not _can_act() or car.passenger != null or muskelivene.passenger != null:
		_crew_to_bed(night)
		return
	toast("Kaveri meni %s: mukaan!" % ("yöunille" if night else "päikkäreille"), 3.0)
	_nap(night, false)


func _wake() -> void:
	var night := _nap_night
	_nap_night = false
	_nap_t = 0.0
	_nap_fx.visible = false
	(_nap_fx.get_meta("label") as Label).visible = false
	_nap_scene.stop()
	_amb.indoor = ""
	chat._ui.visible = true
	chat.bubbles_hidden = false
	_hud.visible = true
	player.activate_camera()
	# Herätään ylämökissä sängyn vierestä, kasvot ovelle päin.
	player.global_position = Mokki.cabin_point(Mokki.CABIN_BED_SPOT) + Vector3.UP * 0.05
	player.rotation.y = atan2(Mokki.CABIN_LAKE.x, Mokki.CABIN_LAKE.y)
	player.velocity = Vector3.ZERO
	player.set_hidden_inside(false)
	player.controls_enabled = true
	player.stamina = 100.0
	player.exhausted = false
	player.promille = maxf(0.0, player.promille - 1.2)
	Sfx.play("door_close", -6.0)
	if night:
		_morning()
		return
	tarina.complete("paikkarit")
	toast("Heräsit päikkäreiltä virkeänä. Kunto täynnä" + (", ja humala on laskenut." if player.drinks > 0 else "."), 3.5)
	_coffee_call()


## Yöunien jälkeen: kello aamuseitsemään (ei verkkopelissä, jossa aika kulkee yhteisesti), muut heräävät ja
## humala on mennyt.
func _morning() -> void:
	var lt: Dictionary = sun.local()
	if not mp.online() and lt.hour < WAKE_HOUR:
		sun.t_utc = sun._local_to_utc(lt.year, lt.month, lt.day, WAKE_HOUR, 0)
	player.promille = 0.0
	for j in crew.size():
		var b: CharacterBody3D = crew[j]
		if crew_modes[j] == "ai" and b.brain is Ai:
			b.brain.wake_up()
	toast("Aamu! Nukuit hyvin: kunto täynnä ja humala poissa.", 4.0)
	_coffee_call()


# --- Huussi ja rinne ---------------------------------------------------------------------------------------------

## Pelivalinta: valikko auki, oma pelaaja paikallaan.
func _open_picker(games: Array) -> void:
	if _picker != null:
		return
	var pk := Pelivalinta.new()
	pk.game = self
	pk.games = games
	_picker = pk
	player.controls_enabled = false
	player.velocity = Vector3.ZERO
	add_child(pk)


## Valittu pallopeli alkaa: pelaaja siirtyy sen alueelle (vierekkäiset kentät), jos ei jo ole siellä.
func play_ballgame(g: Node3D) -> void:
	for o: Node3D in [tennis, molkky]:  # sama kenttä
		if g in [tennis, molkky] and o != g and o.session:
			toast("Kentällä pelataan jo: %s." % o.title, 3.0)
			return
	if not g.in_area(player.global_position, 0.5):
		var k: int = g._nearest_spot(player.global_position, [])
		player.global_position = g._spot_pos(k) + Vector3.UP * 0.1
		player.velocity = Vector3.ZERO
	g.start()


func _can_act() -> bool:
	return player.boat == null and not player.hidden_inside and not player.swimming \
		and player.pose != "Sammunut"


## Huussiin: hahmo piiloon huussin sisään ja minipeli ruudulle (ykkönen tai kakkonen).
func _start_wc(mode: String) -> void:
	end_activity()
	player.controls_enabled = false
	player.set_hidden_inside(true)
	_hud.visible = false
	Sfx.play("door", -6.0)
	wc = WcGame.new()
	wc.mode = mode
	wc.drunk = player.drunk()
	wc.finished.connect(_wc_result)
	add_child(wc)


## Huussista ulos oven eteen pitkospuille, ja tulos: sotkusta Santtu huomauttaa.
func _wc_result(mode: String, r: Dictionary) -> void:
	wc = null
	if r.done:
		tarina.complete("huussi")
	_hud.visible = true
	var d := Mokki.outhouse_door()
	player.global_position = d + Vector3.UP * 0.05
	var out := Mokki.yw(Mokki.DUCKBOARDS[1].x, Mokki.DUCKBOARDS[1].y) - Vector2(d.x, d.z)
	player.rotation.y = atan2(-out.x, -out.y)
	player.set_hidden_inside(false)
	player.controls_enabled = true
	var santtu: bool = Porukka.CREW[player_index].name == "Santtu"
	# Epäonnistunut huussikäynti (kesken jäänyt tai penkille mennyt ykkönen, kesken jäänyt kakkonen) maksaa 10 mainetta.
	if not r.done or (mode == "ykkonen" and r.accuracy < 0.6):
		lose_maine(10, "Huussireissu meni pieleen")
	if mode == "ykkonen":
		if not r.done:
			toast("Jäi kesken. Hätä palaa kyllä.", 2.5)
		elif r.accuracy >= 0.85:
			toast("Napakymppi! Ei tippaakaan ohi.", 3.0)
		elif r.accuracy >= 0.6:
			toast("Melkein kaikki reikään. Pari tippaa penkille.", 3.0)
		elif santtu:
			toast("Penkki lainehtii! Pyyhitään äkkiä, ennen kuin vieraat huomaa.", 4.0)
		else:
			toast("Penkki lainehtii! Santtu: \"Superhost huomaa kaiken. Penkki pyyhitään!\"", 4.0)
		return
	if not r.done:
		toast("Jäi kesken. Tuntuu vielä.", 2.5)
		return
	var lines: Array[String] = []
	if r.hard > 0:
		lines.append("Liian kovaa ponnistettu, peräpukamat muistuttaa.")
	if r.sheets < WcGame.PAPER_OK.x:
		lines.append("Säästeliäs paperinkäyttö. Toivottavasti riitti.")
	else:
		lines.append("Siistiä työtä. Huussin luukku kiinni.")
	toast(" ".join(lines), 3.5)


# --- Alamökin minipelit ---------------------------------------------------------------------------------------

func _activity_node() -> Node:
	return {"sauna": sauna, "kokkaus": kokkaus, "kahvi": kahvi, "kortit": kortit, "baari": baari, "grilli": grilli,
		"makkara": makkara, "kalastus": kalastus, "muistelu": muistelu, "kitara": kitara, "lautapeli": lautapeli, "afrikka": afrikka}.get(activity, null)


func start_activity(a: String) -> void:
	end_activity()
	activity = a
	if not _activity_node().start():
		activity = ""
		return
	player.controls_enabled = false
	_was_fps = CamCtl.fps
	CamCtl.fps = true
	CamCtl.yaw = 0.0
	CamCtl.pitch = ACTIVITY_PITCH[a]


func end_activity(why := "") -> void:
	if activity == "":
		return
	var n := _activity_node()
	var done := activity
	activity = ""
	player.controls_enabled = true
	CamCtl.fps = _was_fps
	CamCtl.pitch = 0.0 if _was_fps else -0.12
	n.stop(why)
	tarina.activity_ended(done)


## Mainepisteiden menetys (0 = peli hävitty, ks. loppu.gd).
func lose_maine(n: int, why: String, queue := false) -> void:
	maine = maxi(0, maine - n)
	toast("%s: mainepisteet -%d (nyt %d/100)" % [why, n, maine], 4.0, queue)
	tarina._dirty = true


## Ylämökin sängyn vieressä E: päikkärit tai yöunet. Vaatteet vaihdetaan vaatekaapilla (_toggle_dress).
func _cabin_door_interaction() -> Dictionary:
	if Porukka.CREW[player_index].name == "Jukka" and not Ai.night_hours(sun):
		return {"text": "Jukka ei nuku päikkäreitä – aamukahvit keitetään alamökin liedellä"}
	if Ai.night_hours(sun):
		return {"text": "E: sänkyyn yöunille (koko porukka seuraa, aamu klo 7)", "cb": func() -> void: _nap(true)}
	if not Ai.nap_hours(sun):
		if not sun.after_first_day():
			return {"text": "Päikkärit alkavat vasta perjantaina. Yöunet klo 0–5."}
		return {"text": "Päikkärit nukutaan klo 15–18 ja yöunet klo 0–5 (nyt klo %02d.%02d)" % [sun.local().hour, sun.local().minute]}
	return {"text": "E: sänkyyn päikkäreille", "cb": func() -> void: _nap()}


## Ylämökissä vaatteet päälle tai pois: mökillä ollaan alasti, Happy Beachille lähdetään puettuna (auto ja muskelivene).
## Tietokoneen hahmot seuraavat esimerkkiä (ai.gd change_clothes).
func _toggle_dress() -> void:
	var on: bool = not player.dressed
	player.set_dressed(on)
	Sfx.play("cloth", -6.0)
	toast("Vaatteet päälle: nyt voi lähteä Happy Beachille." if on else "Vaatteet pois: mökillä ollaan alasti.", 3.0)
	for j in crew.size():
		var b: CharacterBody3D = crew[j]
		if j != player_index and crew_modes[j] == "ai" and b.brain is Ai and b.dressed != on:
			b.brain.change_clothes(on)
	if on:
		tarina.complete("pukeudu")



## Oma pyyhe naulasta lanteille tai takaisin (pyyhkeet.gd).
func _toggle_towel() -> void:
	player.towel = not player.towel
	Sfx.play("cloth", -6.0)
	toast("Pyyhe lanteilla." if player.towel else "Pyyhe naulassa.", 2.0)


## Takaisin mökillä: tietokoneen hahmo käy ylämökissä riisuutumassa (ai.gd change_clothes).
func _undress_ai(b: CharacterBody3D) -> void:
	if b.dressed and b.brain is Ai:
		b.brain.change_clothes(false)

## Ilmoitus ruudun alareunaan. queue = true: odottaa edellisen jonotetun ilmoituksen loppuun (päivän vaihtuminen:
## rangaistukset, yhteenveto ja uuden päivän aloitus peräkkäin, eivät toistensa päälle). Tavallinen ilmoitus korvaa
## näkyvän, paitsi jonotettua, jolloin se jonotetaan lyhyenä perään.
func toast(text: String, secs := 3.0, queue := false) -> void:
	if (queue or _toast_queued) and _toast_t > 0.5:
		if queue or _toast_queue.size() < 6:
			_toast_queue.append([text, secs, queue])
		return
	_toast.text = text
	_toast_t = secs
	_toast_queued = queue


## Mitä E tekee tässä kohdassa: {text, cb} (cb puuttuu, jos pelkkä vihje).
func _interaction() -> Dictionary:
	if _near_boat():
		return {"text": "E: nouse kumiveneeseen" + (" · Q: kalasta laiturilta" if kalastus.can_start() else ""), "cb": func() -> void: player.enter_boat(boat)}
	if muskelivene.can_board(player.global_position) and player.boat == null and not player.hidden_inside:
		return {"text": "E: nouse muskeliveneeseen (ajo Happy Beachin laituriin ja takaisin Äpätin venesatamaan · G: automaattiajo)",
			"cb": _enter_motorboat}
	if _near_car():
		return {"text": "E: nouse autoon (ajo Happy Beachille ja takaisin · G: automaattiajo)", "cb": _enter_car}
	if player.hidden_inside or player.swimming or player.pose == "Sammunut":
		return {}
	var hs: Dictionary = world.happy.spot_at(player.global_position)
	if not hs.is_empty() and player.boat == null:
		if hs.id.begins_with("ovi_"):
			return {"text": hs.text, "cb": func() -> void: world.happy.leave(hs.id.trim_prefix("ovi_"))}
		return {"text": hs.text, "cb": func() -> void: start_activity("baari")}
	if world.happy.atm_near(player.global_position) and player.boat == null:
		if baari.atm_ready():
			return {"text": "E: nosta %d € pankkiautomaatilta (kerran päivässä)" % baari.ATM_SUM, "cb": baari.atm_withdraw}
		return {"text": "Pankkiautomaatti: päivän %d € on jo nostettu, uusi nosto huomenna" % baari.ATM_SUM}
	var door: String = world.happy.door_at(player.global_position)
	if door != "" and player.boat == null:
		var lt: Dictionary = sun.local()
		if not Happybeach.is_open(lt):
			return {"text": "Happy Beachin ravintola on kiinni (%s)" % Happybeach.open_text(lt)}
		return {"text": "E: sisään Happy Beachin ravintolaan (baari, karaoke, tanssi, pelit)",
			"cb": func() -> void: world.happy.enter(door)}
	if kalastus.can_start():
		return {"text": "E: kalasta laiturilta", "cb": func() -> void: start_activity("kalastus")}
	if player.boat == null and pyyhkeet.near(player.global_position, player_index):
		if player.dressed:
			return {"text": "Oma pyyhe naulassa – riisuudu ensin ylämökin vaatekaapilla"}
		return {"text": "E: ripusta pyyhe naulaan" if player.towel else "E: kiedo pyyhe lanteille", "cb": _toggle_towel}
	if kalastus.near_home(player.global_position):
		if kalastus.holder < 0:
			return {"text": "E: ota vapa (kalastus laiturilta tai kumiveneestä)", "cb": kalastus.take}
		if kalastus.has_rod():
			return {"text": "E: laita vapa takaisin paikalleen", "cb": kalastus.put_back}
	if _near_stash():
		if _near_beach_stash():
			return {"text": "Viinakätkö! E: olut · Q: huikka viinaa", "cb": _beer}
		return {"text": "E: kylmä olut · Q: huikka viinaa (ehtymätön kätkö)", "cb": _beer}
	if Mokki.at_outhouse(player.global_position):
		return {"text": "E: huussiin, ykkönen · Q: kakkonen", "cb": func() -> void: _start_wc("ykkonen")}
	if Mokki.at_pee_spot(player.global_position):
		var t := "E: virtsaa rinteeseen"
		if Porukka.CREW[player_index].name == "Marko":
			t += " (erikoiskyky: suuri kaari 5 m)"
		return {"text": t, "cb": pissa.start}
	var bush: int = mustikat.near(player.global_position)
	if bush >= 0:
		return {"text": "E: syö mustikoita (suihku paranee)", "cb": func() -> void: _eat_berries(bush)}
	if Mokki.at_cabin_wardrobe(player.global_position):
		return {"text": "E: vaatekaappi – " + ("riisuudu (mökillä ollaan alasti)" if player.dressed else "pukeudu Happy Beachille"),
			"cb": _toggle_dress}
	if Mokki.at_cabin_bed(player.global_position):
		return _cabin_door_interaction()
	if tarjoilu.near(player.global_position) and player.boat == null:
		var t := "Tarjoilupöytä"
		var opts: Array[String] = []
		if tarjoilu.pihvit > 0:
			opts.append("Q: syö grillipihvi (%d pihviä, Michelin Markon grillistä)" % tarjoilu.pihvit)
		if kokkaus.annokset > 0:
			opts.append("Q: syö pyttipannua (%d annosta, Michelin Markon aamupala)" % kokkaus.annokset)
		if opts.is_empty():
			return {"text": t + ": ei vielä tarjottavaa – Marko tekee pyttipannua klo 12 ja pihvit grillistä klo 20"}
		return {"text": opts[0]}
	if Mokki.at_grill(player.global_position) and player.boat == null:
		if Porukka.CREW[player_index].name != "Marko":
			return {"text": "Vain Marko saa grillata (pihvit tulevat grillistä klo 20)"}
		return {"text": "E: grillaa pihvit grillikatoksessa (Markon erikoisuus)", "cb": func() -> void: start_activity("grilli")}
	if nuotio.near(player.global_position) and player.boat == null:
		if not nuotio.lit:
			var held_n: int = sauna.carried.get(player_index, 0)
			if held_n > 0:
				return {"text": "E: sytytä nuotio (sylissä %d halkoa)" % held_n, "cb": func() -> void: _start_sytytys("nuotio")}
			return {"text": "Nuotio on sammunut – hae halot halkovajasta (E) ja sytytä tuli ennen makkaranpaistoa"}
		return {"text": "E: paista makkaraa nuotiolla · G: soita kitaraa · Q: \"Muistatko kun\" -tarinat (vain auringonlaskun aikaan)",
			"cb": func() -> void: start_activity("makkara")}
	# Pallopelit: ylämökin edessä nurmella pinkiponki tai majavapallo, vedessä amerikanpallo tai frisbee (pelivalinta.gd).
	if player.boat == null and _ballgame() == null:
		if tennis.can_start(player.global_position) or majava.can_start(player.global_position):
			return {"text": "E: pelaa (Spartan pinkiponki, majavapallo tai mölkky)", "cb": func() -> void: _open_picker([tennis, majava, molkky])}
		if heittely.can_start(player.global_position):
			return {"text": "E: pelaa (amerikanpallo tai frisbee)", "cb": func() -> void: _open_picker([heittely, frisbee])}
	if Mokki.at_woodshed(player.global_position):
		return {"text": "E: halot syliin saunan kiukaaseen (sauna %d °C, %s)" % [roundi(sauna.temp), sauna.fire_text()],
			"cb": func() -> void: sauna.take_logs(player_index)}
	var m: Node3D = world.mokki
	match Mokki.room_at(player.global_position):
		"loylyhuone":
			var held: int = sauna.carried.get(player_index, 0)
			var kp: Vector3 = m.kiuas_pos
			if held > 0 and Vector2(player.global_position.x - kp.x, player.global_position.z - kp.z).length() < 1.3:
				if sauna.fire < sauna.LOG_BURN:
					return {"text": "E: sytytä tuli kiukaaseen (sylissä %d halkoa · muista pelti)" % held, "cb": _start_sytytys}
				return {"text": "E: halko kiukaaseen (sylissä %d · %s)" % [held, sauna.fire_text()],
					"cb": _add_log}
			if sauna.temp < 55.0:
				return {"text": "Sauna on kylmä (%d °C): hae halot halkovajasta ja sytytä tuli kiukaaseen (E kiukaan vieressä)" % roundi(sauna.temp)}
			return {"text": "E: istu lauteille (sauna %d °C, %s)" % [roundi(sauna.temp), sauna.fire_text()],
				"cb": func() -> void: start_activity("sauna")}
		"keittio":
			if _near_coffee() and kahvi.kupit > 0:
				return {"text": "E: juo kuppi kahvia sivutasolta (%d kuppia, Barista Salosen pannukahvi)" % kahvi.kupit,
					"cb": kahvi.drink}
			if player.global_position.distance_to(m.cook_spot) < 0.75:
				match Porukka.CREW[player_index].name:
					"Marko":
						return {"text": "E: paista pyttipannua", "cb": func() -> void: start_activity("kokkaus")}
					"Jukka":
						return {"text": "E: keitä aamukahvit liedellä", "cb": func() -> void: start_activity("kahvi")}
				return {"text": "Vain Marko osaa tehdä pyttipannua ja Jukka keittää aamukahvit"}
			var t := "E: istu pöytään (ristiseiska tai tuppi) · Q: lautapelit (ysäritrivia, Afrikan tähti)"
			if kokkaus.annokset > 0:
				t += " · pöydässä %d annosta pyttipannua" % kokkaus.annokset
			if kahvi.kupit > 0:
				t += " · %d kuppia kahvia" % kahvi.kupit
			return {"text": t, "cb": func() -> void: start_activity("kortit")}
	if tarina.stash_unlocked and activity == "" and omat_katkot.can_build(player.global_position):
		return {"text": "E: tee uusi viinakätkö tähän (%d/%d)" % [omat_katkot.spots.size() + 1, omat_katkot.MAX_COUNT],
			"cb": _make_stash}
	if kalastus.has_rod():
		return {"text": "Vapa mukana: kalasta laiturilta (E) tai kumiveneestä (Q)"}
	return {}


## Sivutason kahvipannun luona: vaakaetäisyys (pannu on tasolla metrin korkeudessa, työtaso on edessä).
func _near_coffee() -> bool:
	var m: Node3D = world.mokki
	var d: Vector3 = player.global_position - m.coffee_pos
	return Vector2(d.x, d.z).length() < 1.25 and player.global_position.distance_to(m.cook_spot) >= 0.75


## Keittiön pöydän luona (ei hellalla eikä kahvipannulla).
func _at_kitchen_table() -> bool:
	var m: Node3D = world.mokki
	return Mokki.room_at(player.global_position) == "keittio" and player.global_position.distance_to(m.cook_spot) >= 0.75 \
		and not _near_coffee()


func _near_boat() -> bool:
	return boat.rower == null and player.global_position.distance_to(boat.global_position) < 2.6 \
		and not player.hidden_inside


# --- Auto: ajo Happy Beachille ja takaisin --------------------------------------------------------------------

# --- Muskelivene: Äpätin satama ja Happy Beachin laituri ----------------------------------------------------------

func _enter_motorboat() -> void:
	if retki.active:
		toast("Tutkimusmatka on kesken – lopeta se ensin (veneessä Q).", 3.0)
		return
	if not player.dressed and muskelivene.at == 0:
		toast("Mökiltä ei lähdetä Happy Beachille alasti: pukeudu ensin ylämökissä (E ylämökin vaatekaapilla).", 4.0)
		return
	end_activity()
	for g in ballgames:
		g.stop()
	muskelivene.board(player)
	_board_crew_boat(player_index)
	mp.send({"t": "vene", "on": true, "i": player_index})
	toast("Muskelivene: W/S kaasu ja peruutus · A/D ohjaa · G automaattiajo · V näkymä · E telakoi satamaan. Vene kulkee vain syvässä vedessä, ja sen voi jättää vain Äpätin venesatamaan (lahti maavallin takana) tai Happy Beachin laituriin.", 8.0)
	var other: Dictionary = muskelivene.moorings[1 - maxi(muskelivene.from_mooring, 0)]
	_map.has_target = true
	_map.target = Vector2(other.pos.x, other.pos.z)  # kompassi osoittaa toiseen satamaan


func _toggle_boat_autopilot() -> void:
	if muskelivene.autopilot:
		muskelivene.stop_autopilot()
		toast("Automaattiajo pois – ohjaat itse.", 2.5)
		return
	var idx: int = muskelivene.auto_target()
	if not muskelivene.start_autopilot(idx):
		toast("Reittiä ei löydy tästä. Aja ensin syvemmälle vedelle.", 3.0)
		return
	toast("Automaattiajo: ajetaan satamaan %s (G: pois, E: telakoi)." % muskelivene.moorings[idx].name, 4.0)


## E ajaessa: telakointi onnistuu vain satamapaikan lähellä hiljaa kulkiessa.
func _leave_motorboat() -> void:
	var idx: int = muskelivene.near_mooring()
	if idx < 0:
		var dock: Vector2 = Mokki.yw(-2.2, 14.0)
		if Vector2(muskelivene.global_position.x - dock.x, muskelivene.global_position.z - dock.y).length() < 16.0:
			toast("Mökkilaituri on liian matala muskeliveneelle. Aja Äpätin venesatamaan (tien vasemmalla puolella olevaan lahteen, maavallin taakse).", 4.0)
		else:
			toast("Muskelivenettä ei voi jättää tähän. Aja Äpätin venesatamaan (lahti maavallin takana) tai Happy Beachin laituriin.", 4.0)
		return
	if absf(muskelivene.speed) > Muskelivene.DOCK_SPEED:
		toast("Hidasta ensin (S), sitten E telakoi.", 2.5)
		return
	muskelivene.dock(idx)


func _motorboat_docked(idx: int) -> void:
	_release_crew_boat(idx)
	mp.send({"t": "vene", "on": false, "at": idx})
	_map.has_target = false
	toast("%s: vene kiinni laiturissa." % muskelivene.moorings[idx].name
		+ (" Vaatteet pois ylämökissä (E ylämökin vaatekaapilla)." if idx == 0 and player.dressed else ""), 4.0)


## Istumapaikka muskeliveneessä (1…3): hahmon j järjestys muiden kuin kuljettajan (driver_idx) joukossa; sama kaikilla
## koneilla, joten kyydissä istuvat ihmiset ja tietokoneen hahmot eivät mene päällekkäin.
func _boat_slot(j: int, driver_idx: int) -> int:
	var r := 1
	for k in crew.size():
		if k == driver_idx:
			continue
		if k == j:
			return mini(r, 3)
		r += 1
	return 1


## Tietokoneen mökkiläiset kyytiin (istuvat näkyvinä penkeille, toisin kuin autossa).
func _board_crew_boat(driver_idx: int) -> void:
	_ride_crew.clear()
	_ride_by = "vene"
	for j in crew.size():
		if j == driver_idx or crew_modes[j] != "ai":
			continue
		var b: CharacterBody3D = crew[j]
		if b.boat != null:
			continue
		if b.brain != null:
			b.brain.reset()  # vapauttaa istumapaikan
			b.brain = null
		b.pose = ""
		b.controls_enabled = false
		b.set_hidden_inside(false)
		b._seated(true)
		b.vehicle = muskelivene
		b.vehicle_seat = _boat_slot(j, driver_idx)
		b.set_dressed(true)  # ei ehtinyt ylämökkiin: puettuna kyytiin
		_ride_crew.append(j)


## Porukka ulos veneestä satamaan idx: Äpätissä takaisin omiin puuhiinsa pihalle, Happy Beachin laiturilla paikallaan
## laiturille (palaavat pihalle, kun vene on taas Äpätin satamassa).
func _release_crew_boat(idx: int) -> void:
	var m: Dictionary = muskelivene.moorings[idx]
	var k := 0
	for j: int in _ride_crew:
		var b: CharacterBody3D = crew[j]
		b.vehicle = null
		b._seated(false)
		b.set_hidden_inside(false)
		if idx == 0:
			var w: Vector2 = Mokki.yw(SPAWNS[j].x, SPAWNS[j].y)
			b.global_position = Vector3(w.x, Mokki.DY + 0.1, w.y)
			b.pose = ""
			b.controls_enabled = true
			crew_modes[j] = ""
			set_crew_mode(j, "ai")
			_undress_ai(b)
		else:
			var fwd := Vector3(-sin(m.yaw), 0, -cos(m.yaw))
			b.global_position = m.deck - fwd * (0.9 * (k + 1)) + Vector3(0, 0.2, 0)  # pelaaja nousee itse laiturin kohtaan deck
			b.rotation.y = m.yaw
			b.pose = "Idle_Talking"
			b.controls_enabled = false
			k += 1
	if idx == 0:
		_ride_crew.clear()
	elif not _ride_crew.is_empty():
		chat.ai_say(_ride_crew[0], RIDE_LINES_A[randi() % 3])


## Moninpeli: toinen pelaaja (driver_idx) ajaa muskelivenettä (on) tai telakoi sen satamaan at (ei): oma pelaaja ja
## tietokoneen hahmot istuvat kyytiin, ja ajon päätyttyä he nousevat laiturille.
func _remote_motorboat(on: bool, driver_idx: int, at: int) -> void:
	if on:
		if muskelivene.driver != null or muskelivene.remote:
			return
		muskelivene.set_remote(true)
		end_activity()
		for g in ballgames:
			g.stop()
		_board_crew_boat(driver_idx)
		if crew_modes[player_index] == "player" and player_index != driver_idx:
			player.set_dressed(true)  # kaveri ajaa: puettuna kyytiin
			muskelivene.board_passenger(player, _boat_slot(player_index, driver_idx))
		return
	if not muskelivene.remote:
		return
	muskelivene.set_remote(false)
	var idx := clampi(at, 0, muskelivene.moorings.size() - 1)
	muskelivene.place(idx)
	var m: Dictionary = muskelivene.moorings[idx]
	var fwd := Vector3(-sin(m.yaw), 0, -cos(m.yaw))
	muskelivene.leave_passenger(m.deck - fwd * (0.9 * (muskelivene.passenger_seat - 1)))
	_release_crew_boat(idx)


func _near_car() -> bool:
	return car.driver == null and car.passenger == null and not car.remote and player.global_position.distance_to(car.global_position) < 3.4 \
		and not player.hidden_inside and not player.swimming and player.boat == null and player.pose != "Sammunut"


## Rattiin: porukka kyytiin (piiloon autoon), kompassi osoittamaan toista päätä.
func _enter_car() -> void:
	if retki.active:
		toast("Tutkimusmatka on kesken – lopeta se ensin (veneessä Q).", 3.0)
		return
	if not player.dressed and not car.near_beach_end():
		toast("Mökiltä ei lähdetä Happy Beachille alasti: pukeudu ensin ylämökissä (E ylämökin vaatekaapilla).", 4.0)
		return
	end_activity()
	for g in ballgames:
		g.stop()
	_board_crew()
	car.board(player)
	world.happy.start_build()  # Happy Beach rakentuu ajon aikana (happybeach.gd, laiska rakennus)
	mp.send({"t": "auto", "on": true})
	_set_drive_target()
	toast("Auto: W/S kaasu ja jarru · A/D ohjaa · G automaattiajo · H torvi · E pois. Kompassi näyttää kohteen.", 6.0)


## Kompassin kohde: reitin toinen pää (Happy Beach, tai mökki, kun ollaan jo Happy Beachillä).
func _set_drive_target() -> void:
	_map.has_target = true
	_map.target = Reitti.HOME_SPOT if car.near_beach_end() else Reitti.K


func _leave_car() -> void:
	if absf(car.speed) > 4.0:
		toast("Pysäytä auto ensin (S tai välilyönti).", 2.5)
		return
	car.leave()
	mp.send({"t": "auto", "on": false})
	var home: bool = Vector2(car.global_position.x - Reitti.HOME_SPOT.x, car.global_position.z - Reitti.HOME_SPOT.y).length() < 60.0
	_release_crew(home)
	if home:
		toast("Perillä mökillä. Porukka hajaantuu pihalle." + (" Vaatteet pois ylämökissä (E ylämökin vaatekaapilla)." if player.dressed else ""), 4.5)
	elif Happybeach.in_camp(car.global_position):
		toast("Camping Happy Beach! Ravintola ja baari (E ovella), hiekkaranta törmän alla. Auto odottaa parkkipaikalla.", 5.0)


func _toggle_autopilot() -> void:
	if car.autopilot:
		car.stop_autopilot()
		toast("Automaattiajo pois – ohjaat itse.", 2.5)
		return
	var to_beach: bool = not car.near_beach_end()
	car.start_autopilot(to_beach)
	toast("Automaattiajo: ajetaan %s (G: pois, E: pysäytä ja nouse)." % ("Happy Beachille" if to_beach else "mökille"), 4.0)


func _car_arrived() -> void:
	toast("Perillä! E: nouse autosta.", 4.0)
	_set_drive_target()


func _board_crew() -> void:
	_ride_crew.clear()
	_ride_by = "auto"
	for j in crew.size():
		if j == player_index or crew_modes[j] != "ai":
			continue
		var b: CharacterBody3D = crew[j]
		if b.boat != null:
			continue
		if b.brain != null:
			b.brain.reset()  # vapauttaa istumapaikan
			b.brain = null
		b.pose = ""
		b.controls_enabled = false
		b.set_hidden_inside(true)
		b.set_dressed(true)  # ei ehtinyt ylämökkiin: puettuna kyytiin
		_ride_crew.append(j)


## Porukka ulos autosta: mökillä takaisin omiin puuhiinsa pihalle, muualla paikallaan auton viereen.
func _release_crew(at_home: bool) -> void:
	var k := 0
	for j: int in _ride_crew:
		var b: CharacterBody3D = crew[j]
		b.set_hidden_inside(false)
		if at_home:
			var w: Vector2 = Mokki.yw(SPAWNS[j].x, SPAWNS[j].y)
			b.global_position = Vector3(w.x, Mokki.DY + 0.1, w.y)
			b.pose = ""
			b.controls_enabled = true
			crew_modes[j] = ""
			set_crew_mode(j, "ai")
			_undress_ai(b)
		else:
			var side := -car.global_transform.basis.x
			var back := car.global_transform.basis.z
			var pos := car.global_position + side * (2.9 + 0.5 * k) + back * (0.8 * k - 0.6)
			b.global_position = Vector3(pos.x, Terrain.h(pos.x, pos.z) + 0.1, pos.z)
			var d := car.global_position - pos
			b.rotation.y = atan2(-d.x, -d.z)
			b.pose = "Idle_Talking"
			b.controls_enabled = false
			k += 1
	if at_home:
		_ride_crew.clear()
	elif not _ride_crew.is_empty() and Happybeach.in_camp(car.global_position):
		chat.ai_say(_ride_crew[0], RIDE_LINES_B[randi() % 3])


## Ajo keskeytyy (hahmon vaihto, R): kuljettaja ulos ja porukka takaisin mökin pihalle.
func _reset_ride() -> void:
	if muskelivene != null and muskelivene.driver != null:
		muskelivene.send_home()
		_release_crew_boat(0)
		mp.send({"t": "vene", "on": false, "at": 0})
		return
	if muskelivene != null and muskelivene.passenger != null:
		muskelivene.leave_passenger(muskelivene.moorings[0].deck)
	if car == null:
		return
	if car.driver != null:
		car.leave()
		mp.send({"t": "auto", "on": false})
	elif car.passenger != null:
		car.leave_passenger()
	_release_crew(true)


## Porukka seisoo auton vieressä: kun auto on jälleen mökillä, he palaavat pihalle.
func _ride_check() -> void:
	if _ride_by == "vene":
		if not _ride_crew.is_empty() and muskelivene.at == 0 and muskelivene.driver == null and muskelivene.passenger == null \
				and not muskelivene.remote:
			_release_crew_boat(0)
		return
	if _ride_crew.is_empty() or car.driver != null or car.passenger != null or car.remote:
		return
	if Vector2(car.global_position.x - Reitti.HOME_SPOT.x, car.global_position.z - Reitti.HOME_SPOT.y).length() < 60.0:
		_release_crew(true)


## Moninpeli: toinen pelaaja nousi rattiin (on) tai pois (ei): oma pelaaja ja tietokoneen hahmot imetään
## kyytiin, ja ajon päätyttyä he nousevat auton viereen (mökillä pihalle).
func _remote_ride(on: bool) -> void:
	if on:
		if car.driver != null or car.remote:
			return
		car.set_remote(true)
		end_activity()
		for g in ballgames:
			g.stop()
		_board_crew()
		if crew_modes[player_index] == "player":
			player.set_dressed(true)  # kaveri ajaa: puettuna kyytiin
			car.board_passenger(player)
		return
	if not car.remote:
		return
	car.set_remote(false)
	car.speed = 0.0
	car.leave_passenger()
	var home: bool = Vector2(car.global_position.x - Reitti.HOME_SPOT.x, car.global_position.z - Reitti.HOME_SPOT.y).length() < 60.0
	_release_crew(home)


## Auringonlaskun aika: aurinko matalalla lännessä (tarinoita kerrotaan vain silloin).
func sunset_now() -> bool:
	return sun.altitude < 8.0 and sun.azimuth > 180.0 and sun.altitude > -12.0


## Halko kiukaaseen (E kiukaan vieressä): tehtävä, jos tuli todella sai lisää.
func _add_log() -> void:
	var f0: float = sauna.fire
	sauna.add_log(player_index)
	if sauna.fire > f0:
		tarina.complete("halot")


## Sammunut kiuas sytytetään minipelillä: klapit ja syttö pesään, pelti auki ja tulitikku.
func _start_sytytys(target := "sauna") -> void:
	end_activity()
	_sytytys_for = target
	player.controls_enabled = false
	_hud.visible = false
	sytytys = SytytysGame.new()
	sytytys.logs = sauna.carried.get(player_index, 0)
	sytytys.damper = sauna.damper
	sytytys.outdoor = target == "nuotio"
	sytytys.finished.connect(_sytytys_result)
	add_child(sytytys)


func _sytytys_result(res: Dictionary) -> void:
	sytytys = null
	_hud.visible = true
	player.controls_enabled = true
	if _sytytys_for == "sauna":
		sauna.damper = res.damper
	if res.quit:
		return
	if not res.ok:
		toast(res.why, 4.5)
		return
	if _sytytys_for == "nuotio":
		sauna.carried[player_index] = maxi(0, sauna.carried.get(player_index, 0) - res.logs)
		nuotio.ignite(res.logs, res.quality, res.smoky)
		toast("Nuotio syttyi! %s." % nuotio.fire_text(), 4.0)
		return
	sauna.ignite(player_index, res.logs, res.quality, res.smoky)
	tarina.complete("halot")


# --- Syöte, ympäristö ja asetukset ----------------------------------------------------------------------------

func _setup_input() -> void:
	_add_action("forward", [KEY_W, KEY_UP])
	_add_action("back", [KEY_S, KEY_DOWN])
	_add_action("left", [KEY_A, KEY_LEFT])
	_add_action("right", [KEY_D, KEY_RIGHT])
	_add_action("jump", [KEY_SPACE])
	_add_action("interact", [KEY_E])
	_add_action("map", [KEY_M])
	_add_action("drink", [KEY_Q])
	_add_action("mount", [KEY_F])
	_add_action("kick", [KEY_K])  # pajatson tönäisy (TILT)


func _add_action(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _setup_environment() -> void:
	var sky := Sky.new()
	var sky_mat := B.shader_mat("res://shaders/sky.gdshader")
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.8
	env.ssil_enabled = true
	env.ssil_intensity = 0.6
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	# Järviusva: kauempana sininen utu, horisontti häipyy taivaaseen.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.72, 0.79, 0.87)
	env.fog_sun_scatter = 0.25
	env.fog_depth_begin = 250.0
	env.fog_depth_end = 5500.0
	env.fog_depth_curve = 1.6
	env.fog_sky_affect = 0.1
	# Auringonpaiste: ohut tilavuususva, joka sirottaa auringonvaloa eteenpäin. Puiden latvusten ja rakennusten
	# varjot näkyvät ilmassa valokiiloina, kun katsoo aurinkoa kohti, ja ilta-aurinko hehkuu kultaisena
	# (Forward+; yhteensopivassa grafiikassa ei käytössä).
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0045
	env.volumetric_fog_albedo = Color(1.0, 0.97, 0.9)
	env.volumetric_fog_anisotropy = 0.8
	env.volumetric_fog_length = 110.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# Aurinko oikeassa paikassa pelin päivämäärän ja kellonajan mukaan (sun.gd).
	var light := DirectionalLight3D.new()
	_sun = light
	light.shadow_enabled = true
	light.light_volumetric_fog_energy = 2.2  # valokiilat latvusten välistä
	light.shadow_blur = 1.5
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	light.directional_shadow_max_distance = 180.0
	light.directional_shadow_blend_splits = true
	add_child(light)
	sun = Sun.new()
	sun.light = light
	sun.env = env
	sun.sky_mat = sky_mat
	add_child(sun)


func _apply_settings() -> void:
	var q: int = Settings.taso()
	_env.ssao_enabled = q >= 2
	_env.ssil_enabled = q >= 3
	_env.glow_enabled = q >= 2
	_env.volumetric_fog_enabled = q >= 2  # auringonpaisteen valokiilat
	sun.shadows_allowed = q >= 1
	# Matalalla laadulla kaksi varjoaluetta neljän sijaan: varjojen piirtokutsut puolittuvat.
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q <= 1 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.max_shadow = [45.0, 45.0 if Settings.kevyt() else 70.0, 120.0, 180.0][q]
	_sun.shadow_blur = [0.5, 0.5, 1.0, 1.5][q]
	# Näkyvyysetäisyys: usva ja kameran kaukoraja (cam_ctl.gd) yhdessä; täydellä 9 km on entiset 250–5500 m.
	var far: float = Settings.view_far()
	# Varjokartan tarkkuus ja pehmennys laadun mukaan (kallis suurella laadulla).
	RenderingServer.directional_shadow_atlas_set_size([2048, 2048, 4096, 8192][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][q])
	_env.fog_depth_begin = 250.0 * far / 9000.0
	_env.fog_depth_end = 5500.0 * far / 9000.0
	_fps_label.visible = Settings.get_v("show_fps")
	get_tree().call_group(B.GUIDES, "set_visible", Settings.get_v("show_guides"))


# --- HUD ------------------------------------------------------------------------------------------------------

func _label(parent: Node, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	parent.add_child(l)
	return l


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.visible = false
	add_child(_hud)
	_map = MapView.new()
	_map.player = player
	_map.world = world
	_map.game = self
	_compass = Compass.new()
	_compass.player = player
	_compass.paper = _map
	# Viinakätköosoitin: kompassissa lähimmän kätkön suunta ja matka (_update_hud).
	_compass.has_cache = true
	_hud.add_child(_compass)
	var mm := Minimap.new()
	mm.player = player
	mm.map_view = _map
	mm.game = self
	_hud.add_child(mm)
	_mm = mm
	_place = _label(_hud, 26)
	_place.position = Vector2(20, 16)
	_coords = _label(_hud, 15)
	_coords.position = Vector2(20, 52)
	_clock = _label(_hud, 17)
	_clock.position = Vector2(20, 100)
	_prompt = HintBar.new()
	_prompt.compact = true
	_prompt.bottom = 66.0
	_prompt.right = Minimap.SIZE + 30.0
	_prompt.left = 12.0
	_hud.add_child(_prompt)
	_drunk_label = _label(_hud, 15)
	_drunk_label.position = Vector2(210, 76)
	_drunk_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.35))
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 0
	add_child(fx_layer)
	_drunk_fx = ColorRect.new()
	_drunk_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drunk_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drunk_fx.material = B.shader_mat("res://shaders/humala.gdshader")
	_drunk_fx.visible = false
	fx_layer.add_child(_drunk_fx)
	_toast = _label(_hud, 20)
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.anchor_top = 1.0
	_toast.anchor_bottom = 1.0
	_toast.offset_left = -420
	_toast.offset_right = 420
	_toast.offset_top = -60
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	_stamina = ProgressBar.new()
	_stamina.show_percentage = false
	_stamina.position = Vector2(20, 82)
	_stamina.size = Vector2(180, 10)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.75, 0.15)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.45)
	_stamina.add_theme_stylebox_override("fill", fill)
	_stamina.add_theme_stylebox_override("background", bg)
	_hud.add_child(_stamina)
	_fps_label = _label(_hud, 16)
	_fps_label.anchor_left = 1.0
	_fps_label.anchor_right = 1.0
	_fps_label.offset_left = -120
	_fps_label.offset_top = 64
	# Kartta omalla kerroksellaan HUD:n päällä.
	var map_layer := CanvasLayer.new()
	map_layer.layer = 30
	map_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(map_layer)
	map_layer.add_child(_map)


## Kohtaus käynnissä (saapuminen, loppu, päikkärit/yöunet): ei tehtäviä eikä kosketusnappeja.
func in_cutscene() -> bool:
	return saapuminen.active or loppu.active or _nap_t > 0.0


var _night_set := -1.0  # viimeksi valoihin asetettu yön aste
var _near_pos := Vector3(INF, INF, INF)
var _near_name := {}


func _update_hud() -> void:
	if not _hud.visible:
		return
	var p := player.global_position
	_point_to_stash(p)
	# Lähin paikannimi haetaan vasta, kun pelaaja on liikkunut muutaman metrin.
	if p.distance_squared_to(_near_pos) > 9.0:
		_near_pos = p
		_near_name = world.nearest_name(Vector2(p.x, p.z))
	var near: Dictionary = _near_name
	var where: String = near.name if near.dist < 450.0 else "Äpätti"
	if player.boat != null:
		where += " · soutamassa"
	elif player.swimming:
		where += " · uimassa"
	elif player.water_depth > 0.05:
		where += " · kahlaamassa"
	_place.text = where
	var lat := START_LAT - p.z / M_PER_DEG_LAT
	var lon := START_LON + p.x / M_PER_DEG_LON
	var depth := ""
	if player.water_depth > 0.05:
		depth = " · syvyys %.1f m" % player.water_depth
	_coords.text = "%.5f N  %.5f E · %s · %.1f m mpy%s" % [lat, lon, Terrain.SURFACE_NAMES[player.surface],
		Terrain.h(p.x, p.z) + float(world.data.meta.water_level_n2000), depth]
	_stamina.value = player.stamina
	var pm: float = player.promille
	var dt := drunk_text(pm)
	_drunk_label.text = "%.1f ‰ · %s" % [pm, dt] if dt != "" else ""
	var d: float = player.drunk()
	_drunk_fx.visible = d > 0.08 or player.pose == "Sammunut"
	if _drunk_fx.visible:
		var mat: ShaderMaterial = _drunk_fx.material
		mat.set_shader_parameter("amount", d)
		mat.set_shader_parameter("out_k", 1.0 if player.pose == "Sammunut" else 0.0)
	var out: bool = player.pose == "Sammunut"
	if out != _was_out:
		_was_out = out
		toast("Sammuit kätkön viereen… Herätys, kun humala laskee." if out else "Heräsit. Pää on kuin kiuas.", 5.0)
	_stamina.modulate = Color(1, 0.4, 0.3) if player.exhausted else Color.WHITE
	var day: Dictionary = sun.today()
	_clock.text = "%s · %s · aurinko laskee %s, nousee %s%s" % [Porukka.CREW[player_index].name, sun.clock_text(),
		day.set, day.rise, "  ▶▶ (T)" if sun.fast else ""]
	if mp.online():
		_clock.text += "\nMoninpeli: huone %s · %d pelaajaa · Enter: viesti kaikille" % [mp.room(), mp.players()]
	if pissa.active:
		_prompt.text = pissa.prompt()
	elif _ballgame() != null:
		_prompt.text = _ballgame().prompt()
	elif activity != "":
		_prompt.text = _activity_node().prompt()
	elif car.passenger != null:
		_prompt.text = "Kyydissä – kuski ajaa · %d km/h" % roundi(absf(car.speed) * 3.6)
	elif muskelivene.passenger != null:
		_prompt.text = "Veneen kyydissä – kuski ajaa · %d km/h" % roundi(absf(muskelivene.speed) * 3.6)
	elif muskelivene.driver != null:
		var mi: int = muskelivene.near_mooring()
		_prompt.text = "%d km/h · W/S kaasu · A/D ohjaa · G automaattiajo%s · V näkymä · %s" % [roundi(absf(muskelivene.speed) * 3.6),
			" (päällä)" if muskelivene.autopilot else "",
			"E: telakoi (%s)" % muskelivene.moorings[mi].name if mi >= 0 else "E: aja satamaan (Äpätin venesatama tai Happy Beach)"]
	elif car.driver != null:
		_prompt.text = "%d km/h · W/S kaasu ja jarru · A/D ohjaa · välilyönti käsijarru · G automaattiajo%s · H torvi · E pois" \
			% [roundi(absf(car.speed) * 3.6), " (päällä)" if car.autopilot else ""]
	elif player.boat != null:
		_prompt.text = "W/S soutaa · A/D kääntää · E %s · %s" % ["veneestä" if retki.active else "nouse veneestä",
			"Q kalastaa" if kalastus.can_start() else retki.prompt()]
	else:
		_prompt.text = _interaction().get("text", "")
	if _fps_label.visible:
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	if _toast_t > 0.0:
		_toast_t -= get_process_delta_time()
		_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)
		if _toast_t <= 0.5 and not _toast_queue.is_empty():
			var q: Array = _toast_queue.pop_front()
			_toast_t = 0.0
			_toast_queued = false
			toast(q[0], q[1], q[2])
