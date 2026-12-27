extends Node3D
## Kalastus laiturilta tai kumiveneestä (Normipäivä-Vaalan fish_game.gd:n ja shore_fish_game.gd:n mukaan).
## Vapa haetaan ensin paikaltaan alamökin itäpuolelta halkovajan takaa (mokki.gd VAPA, E) ja kannetaan laiturille tai
## kumiveneeseen; siellä peli aukeaa (laiturilla E tai Q, veneessä Q). Pelin jälkeen vapa palautuu paikalleen, samoin jos
## sen kanssa lähdetään muualle (auto, sisätilat, muu minipeli).
##
## Pelissä A/D suuntaa, E pohjassa kerää heiton pituutta ja irrotus heittää, kohon sukeltaessa E tartuttaa, ja kala
## väsytetään: E pohjassa kelaa, irti löysää. Kireys pidetään vihreällä: liian kireä siima katkeaa ja löysällä kala
## karkaa. Syvässä vedessä uivat isommat kalat (hauki, kuha), ja kuha syö auringon ollessa matalalla. F lopettaa.
##
## Moninpeli: viesti "vapa" kertoo, kenellä vapa on ({i: hahmo tai -1, k: kalastaa}); koho näkyy vain omalla koneella.

const Ui := preload("res://scripts/ui.gd")
const Chat := preload("res://scripts/chat.gd")
const B := preload("res://scripts/build.gd")
const Terrain := preload("res://scripts/terrain.gd")
const Mokki := preload("res://scripts/mokki.gd")
const Vapa := preload("res://scripts/vapa.gd")
const Ote := preload("res://scripts/ote.gd")
const Kala := preload("res://scripts/kala3d.gd")
const Roiskeet := preload("res://scripts/roiskeet.gd")

const PICK_R := 1.3
const CAST := Vector2(4.0, 17.0)
const MIN_DEPTH := 0.25  # kohon alla vettä vähintään (m)
const GREEN := Vector2(0.35, 0.8)  # kireyden vihreä alue
const SLACK := 0.15
const SHOW_T := 3.0  # saalista näytetään siiman päässä (s)
const JUNK_CHANCE := 0.07
const JUNK := ["vanhan kumisaappaan", "ruosteisen peltitölkin", "jonkun kadonneen lippiksen", "pelkän oksankappaleen"]
const MISS := ["Kala vei syötin.", "Liian myöhään. Mato meni.", "Koho pomppasi takaisin tyhjänä."]
## laji: [taivutettu nimi, keskipaino kg, voima (rimpuilu), paino matalassa, lisä syvyysmetriä kohden]
const FISH := {
	"särki": ["särjen", 0.25, 0.25, 3.0, 0.0],
	"ahven": ["ahvenen", 0.35, 0.4, 3.0, 0.0],
	"lahna": ["lahnan", 0.9, 0.6, 0.8, 0.3],
	"made": ["mateen", 0.8, 0.65, 0.2, 0.15],
	"hauki": ["hauen", 1.8, 1.0, 0.5, 0.4],
	"kuha": ["kuhan", 1.2, 0.75, 0.2, 0.4],
}

var game: Node3D
var holder := -1  # hahmon indeksi, jolla vapa on; -1 = paikallaan
var fishing := false  # haltija kalastaa
var catch: Array = []  # koko viikonlopun saalis: [{nom, kg}]

var _state := ""  # "" | idle | charge | wait | bite | reel
var _t := 0.0
var _charge := 0.0
var _bob := Vector3.ZERO
var _bite_at := 0.0
var _fish := {}
var _dist := 0.0
var _tension := 0.0
var _slack_t := 0.0
var _surge := 0.0
var _surge_t := 0.0
var _tilt := 0.65
var _trip := 0  # tämän kalastuskerran saalis
var _msg_t := 0.0
var _shown: Node3D
var _shown_t := 0.0
var _shown_len := 0.3
var _shown_from := Vector3.ZERO
var _touch := ""

var _rod: Node3D
var _float: Node3D
var _line_mesh := ImmediateMesh.new()
var _ui: CanvasLayer
var _info: Label
var _msg: Label
var _meter: Ui.Meter


func _ready() -> void:
	_rod = Vapa.virveli(self)
	_float = Node3D.new()
	_float.visible = false
	add_child(_float)
	B.mesh(_float, B.sphere(0.06, 10), Vector3(0, 0.02, 0), Color(0.95, 0.15, 0.1))
	B.mesh(_float, B.sphere(0.045, 10), Vector3(0, 0.08, 0), Color(0.96, 0.96, 0.96))
	B.mesh(_float, B.cyl(0.007, 0.007, 0.12, 4), Vector3(0, 0.16, 0), Color(0.95, 0.88, 0.15))
	var line := MeshInstance3D.new()
	line.mesh = _line_mesh
	line.material_override = B.unshaded(Color(0.92, 0.92, 0.86, 0.85))
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)
	_ui = CanvasLayer.new()
	_ui.layer = 20
	_ui.visible = false
	add_child(_ui)
	var box := Ui.panel(_ui, "top", 480)  # kompassin alla, ettei paneeli peitä kalastajaa
	(box.get_parent() as Control).offset_top = 72
	Ui.label(box, "KALASTUS", 20, Ui.YELLOW)
	_meter = Ui.Meter.new()
	box.add_child(_meter)
	_msg = Ui.label(box, "", 18, Color(1.0, 0.92, 0.6))
	_info = Ui.label(box, "", 16)
	game.mp.on("vapa", _on_net)
	_rod.global_transform = game.world.mokki.vapa_xf


## Uusi viikonloppu (tarina.gd begin).
func reset() -> void:
	catch.clear()


# --- Vapa: haku, kantaminen ja palautus ------------------------------------------------------------------------

func has_rod() -> bool:
	return holder == game.player_index


## Pelaaja vavan paikan vieressä (halkovajan takana, ei sen seinän läpi).
func near_home(p: Vector3) -> bool:
	var h: Vector3 = game.world.mokki.vapa_pos
	return Vector2(p.x - h.x, p.z - h.z).length() < PICK_R and p.y > Mokki.DY - 0.3 and p.y < Mokki.DY + 1.2 \
		and Mokki.wy(Vector2(p.x, p.z)).x > 3.2


func take() -> void:
	if holder >= 0:
		return
	holder = game.player_index
	fishing = false
	Sfx.play("pickup", -6.0)
	game.toast("Vapa mukana. Kalasta laiturilta (E) tai kumiveneestä (Q).", 4.5)
	_send()


func put_back() -> void:
	if holder < 0:
		return
	holder = -1
	fishing = false
	_rod.global_transform = game.world.mokki.vapa_xf
	_send()


func send_state() -> void:
	_send()


func _send() -> void:
	game.mp.send({"t": "vapa", "i": holder, "k": fishing})


func _on_net(d: Dictionary, _from: int) -> void:
	var i := int(d.i)
	if has_rod() and i >= 0 and i != holder:
		if i > holder:
			return  # molemmat ehtivät ottaa vavan: se jää pienemmälle indeksille
		if game.activity == "kalastus":
			holder = -1  # stop() ei palauta toisen vapaa
			game.end_activity()
		game.toast("%s ehti ottaa vavan ensin." % game.crew[i].display_name, 3.0)
	elif has_rod():
		return
	holder = i
	fishing = bool(d.k)
	if holder < 0:
		_rod.global_transform = game.world.mokki.vapa_xf


## Vapa palaa paikalleen, kun haltija lähtee muualle (vain omalta koneelta tai tietokoneelle siirtyneeltä hahmolta).
func _must_return() -> bool:
	if game.crew_modes[holder] == "ai":
		return true
	if not has_rod():
		return false
	var p: CharacterBody3D = game.player
	return p.hidden_inside or p.vehicle != null or game.car.driver != null or game.car.passenger != null \
		or not game.activity in ["", "kalastus"] or game.wc != null or game.sytytys != null or game.pissa.active \
		or game._ballgame() != null or game.at_beach() or p.pose == "Sammunut"


# --- Peli: aloitus ja lopetus ----------------------------------------------------------------------------------

## Kalastuspaikka: laiturilla (rakenteen päällä, alla vettä) tai kumiveneessä vapa mukana.
func can_start() -> bool:
	var p: CharacterBody3D = game.player
	if not has_rod() or p.hidden_inside or p.pose == "Sammunut":
		return false
	if p.boat != null:
		return not game.retki.active
	var q := p.global_position
	return not p.swimming and p.is_on_floor() and _depth(q) > 0.0 and q.y > 0.2 and q.y < 2.5


func start() -> bool:
	if not can_start():
		return false
	var p: CharacterBody3D = game.player
	_state = "idle"
	_trip = 0
	_tilt = 0.65
	fishing = true
	p.fishing = true
	p.velocity = Vector3.ZERO
	p.speed = 0.0
	if p.boat == null:
		_face_water()
	_ui.visible = true
	_say("Kumiveneestä pääsee syvemmälle isojen kalojen luo." if p.boat != null else "Vapa kädessä laiturilla.", 3.0)
	_send()
	return true


func stop(_why := "") -> void:
	var p: CharacterBody3D = game.player
	_state = ""
	if game.ohje.is_open():
		game.ohje.close()
	p.fishing = false
	p.view_override_on = false
	p._cam_ready = false
	p.body().clear_ik()
	_ui.visible = false
	_float.visible = false
	_line_mesh.clear_surfaces()
	_drop_shown()
	if has_rod():
		put_back()
	var t := "Vapa palautui paikalleen halkovajan taakse."
	if _trip > 0:
		t = "Sait %d %s. %s" % [_trip, "kalan" if _trip == 1 else "kalaa", t]
	game.toast(t, 4.0)


## Laiturilla pelaaja kääntyy avoimelle vedelle, jos katse on rantaan tai laituria pitkin.
func _face_water() -> void:
	var p: CharacterBody3D = game.player
	var yaw0 := p.rotation.y
	for k in 12:
		var a := yaw0 + (k + 1) / 2 * (TAU / 12.0) * (1.0 if k % 2 == 1 else -1.0)
		var d := Vector3(-sin(a), 0, -cos(a))
		var ok := true
		for r: float in [CAST.x, 8.0, 13.0]:
			ok = ok and _in_water(p.global_position + d * r)
		if ok:
			p.rotation.y = a
			return


func prompt() -> String:
	match _state:
		"idle":
			return "A/D suuntaa · E pohjassa: heiton pituus, irti: heitto · J ohje · F lopeta"
		"charge":
			return "E irti: heitto (%d m)" % roundi(lerpf(CAST.x, CAST.y, _charge))
		"wait":
			return "Odota, että koho sukeltaa · E kelaa takaisin · F lopeta"
		"bite":
			return "E: TARTUTA!"
		"reel":
			return "E pohjassa kelaa, irti löysää · pidä kireys vihreällä · F lopeta"
	return ""


## E painettiin (main.gd).
func act() -> void:
	match _state:
		"idle":
			_drop_shown()
			_state = "charge"
			_charge = 0.0
		"wait":
			_reset("Kelasit kohon takaisin.")
		"bite":
			_hook()


func _unhandled_input(event: InputEvent) -> void:
	if _state == "" or Chat.typing:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_J:
		game.ohje.open("kalastus")
		get_viewport().set_input_as_handled()


# --- Kulku ----------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if holder >= 0 and _must_return():
		if game.activity == "kalastus" and has_rod():
			game.end_activity()
		else:
			var mine := has_rod()
			put_back()
			if mine:
				game.toast("Vapa palautui paikalleen halkovajan taakse.", 3.0)
	_touch_buttons()
	if _state != "" and not game.ohje.is_open():
		_play(delta)
	if holder >= 0:
		_place_rod(delta)
	if _state != "":
		_update_line()
		_update_view()


func _play(delta: float) -> void:
	_msg_t -= delta
	if _msg_t <= 0.0:
		_msg.text = ""
	_step_shown(delta)
	var held := Input.is_action_pressed("interact") and not Chat.typing
	match _state:
		"idle", "charge":
			_aim(delta)
			if _state == "charge":
				_charge = minf(_charge + delta * 0.8, 1.0)
				if not held:
					_cast()
		"wait":
			_float.position = _bob + Vector3(0, sin(_t * 2.0) * 0.015, 0)
			if _t >= _bite_at:
				_state = "bite"
				_bite_at = _t + lerpf(0.95, 0.65, game.player.drunk())
				Sfx.play("airo", -3.0, 1.3)
				_splash(0.6)
				_say("KOHO SUKELTAA! E nyt!", 1.0)
			elif fmod(_t, 2.6) < delta and randf() < 0.4:
				_float.position.y -= 0.05  # nypläys
				_splash(0.1)
		"bite":
			_float.position = _bob + Vector3(0, -0.14 + sin(_t * 30.0) * 0.04, 0)
			if _t > _bite_at:
				_reset(MISS.pick_random())
		"reel":
			_reel(delta, held)
	_refresh()


func _refresh() -> void:
	_meter.visible = _state in ["charge", "reel"]
	if _state == "charge":
		_meter.zones = [[0.0, _charge, Color(1.0, 0.75, 0.2, 0.85)]]
		_meter.set_value(_charge)
	elif _state == "reel":
		_meter.zones = [[0.0, SLACK, Color(0.35, 0.45, 0.75, 0.8)], [GREEN.x, GREEN.y, Color(0.25, 0.7, 0.3, 0.85)],
			[0.9, 1.0, Color(0.85, 0.2, 0.15, 0.9)]]
		_meter.set_value(_tension)
	if _state == "reel":
		_info.text = "Siimaa ulkona %.1f m" % maxf(_dist, 0.0)
	elif catch.is_empty():
		_info.text = "Ei vielä saalista."
	else:
		var best := biggest()
		_info.text = "Saalis %d · tällä kertaa %d · suurin %s %s kg" % [catch.size(), _trip, best.nom, _kg(best.kg)]


## A/D: laiturilla pelaaja kääntyy, kumiveneessä vene.
func _aim(delta: float) -> void:
	if Chat.typing:
		return
	var p: CharacterBody3D = game.player
	var turn := Input.get_axis("right", "left")
	if p.boat != null:
		p.boat.rotation.y += turn * 0.7 * delta
	else:
		p.rotation.y += turn * 1.2 * delta


## Suunta vedelle: laiturilla katseen suunta, veneessä perään päin (soutaja istuu kasvot perään).
func _dir() -> Vector3:
	var d: Vector3 = -game.crew[holder].body().global_transform.basis.z
	return Vector3(d.x, 0, d.z).normalized()


func _spot() -> Vector3:
	return game.player.global_position


func _depth(p: Vector3) -> float:
	return -Terrain.h(p.x, p.z) if game.world.water_level_at(p.x, p.z) == 0.0 else 0.0


## Kohon paikka: tarpeeksi vettä eikä laituria, venettä tai kiveä pinnalla.
func _in_water(p: Vector3) -> bool:
	if _depth(p) < MIN_DEPTH:
		return false
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 3.0, p.z), Vector3(p.x, 0.05, p.z), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _cast() -> void:
	var drunk: float = game.player.drunk()
	var d := lerpf(CAST.x, CAST.y, _charge) * randf_range(0.92, 1.05)
	var dir := _dir().rotated(Vector3.UP, randf_range(-0.08, 0.08) * (1.0 + 4.0 * drunk))
	Sfx.play("whoosh", -6.0, 0.8)
	var p := _spot() + dir * d
	if not _in_water(p):
		_reset("Heitto meni pieleen: siellä ei ole tarpeeksi vettä. Uusi heitto.")
		return
	_bob = Vector3(p.x, 0.0, p.z)
	_float.position = _bob
	_float.visible = true
	Sfx.play("airo", -8.0, 1.4)
	_splash(0.7)
	_state = "wait"
	_bite_at = _t + randf_range(2.5, 9.0) * (0.6 if _dusk() else 1.0)
	_fish = pick_fish(_depth(p), _dusk())


func _dusk() -> bool:
	return game.sun.altitude < 10.0


## Kala syvyyden ja valon mukaan: {nom, name, kg, power} tai {junk, power}.
static func pick_fish(depth: float, dusk: bool) -> Dictionary:
	if randf() < JUNK_CHANCE:
		return {"junk": true, "power": 0.2}
	var weights := {}
	var total := 0.0
	for k: String in FISH:
		var w: float = FISH[k][3] + FISH[k][4] * minf(depth, 6.0)
		if k == "kuha" and dusk:
			w *= 2.5
		weights[k] = w
		total += w
	var r := randf() * total
	var nom := "ahven"
	for k: String in weights:
		r -= weights[k]
		if r <= 0.0:
			nom = k
			break
	var f: Array = FISH[nom]
	var k_kg := randf_range(0.55, 1.5) * (1.0 + 0.06 * minf(depth, 6.0))
	return {"nom": nom, "name": f[0], "kg": f[1] * k_kg, "power": minf(f[2] * clampf(k_kg, 0.7, 1.3), 1.15)}


func _hook() -> void:
	_state = "reel"
	_dist = Vector2(_bob.x - _spot().x, _bob.z - _spot().z).length()
	_tension = 0.5
	_slack_t = 0.0
	_surge = 0.0
	_surge_t = 0.8
	Sfx.play("alert", -6.0, 1.5)
	_say("Tärppi! Pidä E pohjassa: kelaa. Kireys vihreällä!", 2.0)


## Väsytys: kelaus kiristää ja tuo kalaa lähemmäs, kun kireys on vihreällä; irrotus löysää. Kala rimpuilee syöksyin.
func _reel(delta: float, held: bool) -> void:
	var p: float = _fish.power
	_surge_t -= delta
	if _surge_t <= 0.0:
		_surge_t = randf_range(0.6, 2.2) / (0.5 + p)
		_surge = randf_range(0.4, 1.0) * p
		Sfx.play("airo_kova", -8.0, randf_range(1.0, 1.2))
		_splash(0.6 + _surge * 1.4)
		if _surge > 0.35:
			Sfx.play("kela", -10.0, randf_range(0.95, 1.1))  # kala vie siimaa: kelan räikkä
	_surge = move_toward(_surge, 0.0, delta * 1.2)
	var shake: float = (sin(_t * 17.0) * 0.5 + sin(_t * 7.3)) * 0.4 * game.player.drunk()
	_tension = clampf(_tension + ((0.55 if held else -0.7) + _surge * 0.9 + shake) * delta, 0.0, 1.05)
	if held and _tension >= GREEN.x and _tension <= GREEN.y:
		_dist -= (3.5 - p * 1.3) * delta
	_dist += _surge * 0.9 * delta
	_slack_t = _slack_t + delta if _tension < SLACK else 0.0
	var to_me := Vector3(_spot().x - _bob.x, 0, _spot().z - _bob.z)
	var cur := to_me.length()
	if cur > 0.01:
		_bob += to_me / cur * (cur - maxf(_dist, 1.2))
	_bob.y = 0.0
	_float.position = _bob + Vector3(sin(_t * 9.0) * 0.1 * p, -0.05, cos(_t * 11.0) * 0.1 * p)
	if _tension >= 1.0:
		Sfx.play("rattle", -4.0, 1.4)
		game.player.body().express("yllattynyt", 2.0)
		_reset("PAM! Siima katkesi. " + ("Se oli iso..." if p > 0.7 else "Liian kireällä."))
	elif _slack_t > 1.6:
		_reset("Siima löystyi ja kala karkasi.")
	elif _dist <= 1.2:
		_land()


func _land() -> void:
	_splash(1.4)
	if _fish.get("junk", false):
		Sfx.play("rattle", -4.0, 0.9)
		_reset("Vedit ylös %s. Ei syötävää." % JUNK.pick_random())
		return
	Sfx.play("win_small", -6.0)
	var record: bool = catch.is_empty() or _fish.kg > float(biggest().kg)
	catch.append({"nom": _fish.nom, "kg": _fish.kg})
	_trip += 1
	_reset("Sait %s! %s kg.%s" % [_fish.name, _kg(_fish.kg), " Viikonlopun suurin!" if record and catch.size() > 1 else ""], 4.0)
	_show_fish()
	game.player.body().express("nauru" if record else "hymy", SHOW_T)
	game.tarina.complete("kala")


func _reset(text: String, secs := 2.5) -> void:
	_say(text, secs)
	_state = "idle"
	_float.visible = false


func _say(text: String, secs: float) -> void:
	_msg.text = text
	_msg_t = secs


func biggest() -> Dictionary:
	var best := {}
	for c: Dictionary in catch:
		if best.is_empty() or c.kg > best.kg:
			best = c
	return best


static func _kg(v: float) -> String:
	return ("%.1f" % v if v >= 1.0 else "%.2f" % v).replace(".", ",")


## Viikonlopun lopputulokseen (tarina.gd).
func ending_lines() -> Array[String]:
	var out: Array[String] = []
	if not catch.is_empty():
		var b := biggest()
		out.append("Kalaa saatu: %d, suurin %s %s kg" % [catch.size(), b.nom, _kg(b.kg)])
	return out


# --- Kuva -----------------------------------------------------------------------------------------------------

## Vapa haltijan käsissä: kannettaessa pystyssä oikeassa kädessä, veneessä sivulaitaa vasten, kalastaessa kahdella
## kädellä kärki vedelle päin (heitossa taakse, väsytyksessä alas kalaa kohti).
func _place_rod(delta: float) -> void:
	var c: CharacterBody3D = game.crew[holder]
	var body: Node3D = c.body()
	var bx := body.global_transform.basis.orthonormalized()
	var o := body.global_position
	var right := bx.x
	var fwd := -bx.z
	var seated := c.boat != null
	if not fishing:
		if seated:
			var hull: Node3D = c.boat._hull
			_set_rod(hull.global_transform * Vector3(0.24, 0.08, -0.45), hull.global_transform.basis * Vector3(0.04, 0.36, 0.9), 0.0)
			return
		var grip := o + right * 0.3 + fwd * 0.28 + bx.y * 1.02
		var axis := (bx.y + fwd * 0.28 + right * 0.05).normalized()
		_set_rod(grip, axis, Vapa.OIKEA.x)
		_hand(body, "r", grip, axis, o + right * 0.6 - fwd * 0.4 + bx.y * 0.9)
		return
	var want := 0.65
	match _state if has_rod() else "":
		"charge":
			want = 0.65 + _charge * 1.5  # kärki taakse olan yli
		"wait", "bite":
			want = 0.45
		"reel":
			want = 0.85 - _tension * 0.3
		"idle":
			want = 0.95 if _shown != null else 0.65
	_tilt = lerpf(_tilt, want, 1.0 - exp(-9.0 * delta))
	var axis := (fwd * cos(_tilt) + Vector3.UP * sin(_tilt)).normalized()
	var grip := o + right * 0.08 + (fwd * 0.1 + bx.y * 0.86 if seated else fwd * 0.36 + bx.y * 1.08)
	_set_rod(grip, axis, Vapa.OIKEA.x)
	_hand(body, "r", grip, axis, o + right * 0.7 - fwd * 0.2 + bx.y * 0.7)
	_hand(body, "l", grip - axis * (Vapa.OIKEA.x - Vapa.VASEN.x), axis, o - right * 0.7 - fwd * 0.2 + bx.y * 0.7)


## Vapa niin, että kohta at (m tyvestä) on pisteessä p; vapalenkit ja kela alaspäin.
func _set_rod(p: Vector3, axis: Vector3, at: float) -> void:
	var y := axis.normalized()
	var up := Vector3.UP if absf(y.y) < 0.98 else -_dir()
	var z := (up - y * up.dot(y)).normalized()
	_rod.global_transform = Transform3D(Basis(y.cross(z), y, z), p - y * at)


## Käsi vavan kahvaan (ote.gd): kämmen painaa vartta sivulta, sormet eteen.
func _hand(body: Node3D, side: String, p: Vector3, axis: Vector3, pole: Vector3) -> void:
	var bx := body.global_transform.basis.orthonormalized()
	var inv := body.global_transform.affine_inverse()
	var sivu := -bx.x if side == "r" else bx.x
	var r: float = Vapa.OIKEA.y if side == "r" else Vapa.VASEN.y
	Ote.tartu(body, "_" + side, r, inv * p, inv.basis * axis, inv.basis * sivu, inv.basis * (-bx.z), inv * pole)


func _tip() -> Vector3:
	return _rod.to_global(Vector3(0, Vapa.PITUUS, 0))


## Siima vavan kärjestä kohoon tai saaliiseen (löysä roikkuu, kireä suoristuu).
func _update_line() -> void:
	_line_mesh.clear_surfaces()
	if not _float.visible and _shown == null:
		return
	var tip := _tip()
	var end := _shown.position if _shown != null else _float.position + Vector3(0, 0.2, 0)
	var sag := 0.0 if _shown != null else (0.5 if _state != "reel" else 0.08 + (1.0 - _tension) * 0.3)
	_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 13:
		var k := i / 12.0
		_line_mesh.surface_add_vertex(tip.lerp(end, k) - Vector3(0, sin(k * PI) * sag, 0))
	_line_mesh.surface_end()


## Kamera kalastajan takaa olan yli vedelle; saalista katsotaan läheltä edestä.
func _update_view() -> void:
	var p: CharacterBody3D = game.player
	var dir := _dir()
	var side := dir.cross(Vector3.UP)
	var o := _spot()
	var eye := o - dir * 3.0 + side * 1.3 + Vector3(0, 2.2, 0)
	var look := o + dir * 7.0 + Vector3(0, 0.4, 0)
	if _shown != null:
		var mid := _tip() - Vector3(0, 0.42 + _shown_len * 0.5, 0)
		look = mid.lerp(o + Vector3(0, 1.3, 0), 0.4)
		eye = mid + dir * (1.1 + _shown_len) + side * 1.5 + Vector3(0, 0.1, 0)
	elif _float.visible:
		look = o.lerp(_bob, 0.6) + Vector3(0, 0.5, 0)
	p.view_override = Transform3D(Basis(), eye).looking_at(look, Vector3.UP)
	p.view_override_on = true


func _splash(size: float) -> void:
	Roiskeet.polly3d(self, _bob + Vector3(0, 0.05, 0), Color(0.85, 0.93, 1.0), int(8 + size * 16), 1.2 + size, 0.03 + size * 0.012,
		false, -9.0, 0.8)


func _show_fish() -> void:
	_drop_shown()
	_shown_len = clampf(0.16 + pow(float(_fish.kg), 0.33) * 0.32, 0.2, 0.85)
	_shown = Node3D.new()
	add_child(_shown)
	var k := Kala.luo(_shown, _fish.nom, _shown_len)
	k.rotation.x = PI  # koukku suussa: pää ylös, solmun origo suussa
	k.position.y = -_shown_len
	_shown_t = 0.0
	_shown_from = _bob
	_shown.position = _bob


func _drop_shown() -> void:
	if _shown != null:
		_shown.queue_free()
		_shown = null


## Saalis nousee vedestä vavan kärkeen ja sätkii.
func _step_shown(delta: float) -> void:
	if _shown == null:
		return
	_shown_t += delta
	if _shown_t > SHOW_T:
		_drop_shown()
		return
	var flap := sin(_shown_t * 19.0) * 0.32 * (1.0 - smoothstep(0.8, 2.0, _shown_t))
	var swing := sin(_shown_t * 2.6) * 0.1 * (1.0 - _shown_t / SHOW_T)
	_shown.position = _shown_from.lerp(_tip() + Vector3(swing, -0.42, 0), smoothstep(0.0, 0.5, _shown_t))
	_shown.rotation = Vector3(flap * 0.5, B.yaw_to(_dir()) + PI * 0.5 - 0.75 + sin(_shown_t * 1.7) * 0.25, flap + swing)


## Kosketusnäytöllä omat napit: kalastuksen aloitus kumiveneessä (Q) ja lopetus (F).
func _touch_buttons() -> void:
	if not Touch.active:
		return
	var want := ""
	if _state != "":
		want = "lopeta"
	elif has_rod() and game.player.boat != null and can_start():
		want = "kalasta"
	if want != _touch:
		_touch = want
		Touch.set_extra({"": [], "lopeta": [[KEY_F, "Lopeta"]], "kalasta": [[KEY_Q, "Kalasta"]]}[want])
