extends "res://scripts/pallopeli.gd"
## Mölkky ylämökin edessä nurmella (#2), samalla kentällä kuin Spartan pinkiponki. Toisin kuin pallopeleissä, tässä
## kilpaillaan: osallistujat, paikat ja moninpelin kirjanpito tulevat pallopelistä (pallopeli.gd), vuorot ja pisteet ovat omat.
## Säännöt: 12 numeroitua keilaa. Yksi kaatunut keila antaa numeronsa verran pisteitä, useampi kaatuneiden määrän. Tasan 50
## voittaa, yli menevä putoaa 25:een ja kolme hutia peräkkäin pudottaa pelistä. Kaatunut keila nostetaan pystyyn siihen,
## mihin se jäi, joten keilat leviävät pelin mittaan.
## Heitto: E asettuu heittoviivalle, A/D suuntaa, E pohjassa kerää voimaa ja irrotus heittää. Humala heiluttaa suuntaa.
## Kapula ja keilat ovat oikeita fysiikkakappaleita.
## Viikonlopun kilpailu: pelin sijoituksista 3/2/1/0 pistettä (tallentuu kuten korttipelien pisteet), ja ne lasketaan
## lopputulokseen (tarina.gd). Hävinnyt hakee halot: tietokone lähtee itse, pelaajalle jää halkovelka päivän loppuun.
## Moninpeli: heittäjän kone laskee heiton tuloksen ja lähettää tilan kaikille (mk_tila); muut näkevät saman heiton (mk_heitto).

const Rantatennis := preload("res://scripts/rantatennis.gd")
const Ui := preload("res://scripts/ui.gd")
const Chat := preload("res://scripts/chat.gd")

const TAVOITE := 50
const PUDOTUS := 25
const HUDIT := 3
## Pelin mitat: keilat ja kapula puolitoistakertaisina, jotta numerot erottuvat.
const PIN_R := 0.045
const PIN_H := 0.23
const STICK_R := 0.045
const STICK_L := 0.34
const LINE_X := -3.4  # heittoviiva kentän kehyksessä (rantatennis.gd fw)
const PIN_X := 0.1  # eturivi: 3,5 m viivalta
## Aloitusasetelma [numero, rivi, paikka rivissä]: 1 2 / 3 10 4 / 5 11 12 6 / 7 9 8.
const ASETELMA := [[1, 0, -0.5], [2, 0, 0.5], [3, 1, -1.0], [10, 1, 0.0], [4, 1, 1.0], [5, 2, -1.5], [11, 2, -0.5], [12, 2, 0.5],
	[6, 2, 1.5], [7, 3, -1.0], [9, 3, 0.0], [8, 3, 1.0]]
const ODOTUS := [Vector2(-3.7, -2.3), Vector2(-4.7, -3.1), Vector2(-3.7, 2.3), Vector2(-4.7, 3.1)]
const NOUSU := 0.245  # heiton nousukulma (rad)
const VOIMA := Vector2(4.0, 12.0)  # lähtönopeus m/s
const LAYER := 1 << 11  # omat kappaleet eivät törmää hahmoihin
const SIJAT := [3, 2, 1, 0]
const HALKO_MAINE := 5
const OHI := ["Ohi meni.", "Tuuli vei kapulan.", "Eihän tuo ollut edes lähellä.", "Kapula lipsahti."]
const OSUI := ["Napakymppi!", "Siitä vaan!", "Näin se tehdään.", "Hyvä heitto!"]

var order: Array = []  # hahmojen indeksit heittojärjestyksessä
var points := {}  # indeksi -> pisteet
var misses := {}  # indeksi -> hudit peräkkäin (HUDIT = pudonnut)
var turn := 0  # order-indeksi
var phase := ""  # "" | "vuoro" | "heitto" | "ohi"
var winner := -1
var loser := -1
var last_text := ""
var velka := false  # oma pelaaja hävisi: halot hakematta
var viikonloppu := {"pisteet": [0, 0, 0, 0], "voitot": [0, 0, 0, 0], "pelit": 0}

var _pins: Array[RigidBody3D] = []  # keila numerolla n on indeksissä n - 1
var _stick: RigidBody3D
var _root: Node3D
var _t := 0.0
var _aiming := false
var _charging := false
var _charge := 0.0
var _yaw := 0.0
var _haku := -1  # tietokoneen hahmo, joka lähtee hakemaan halot pelin päätyttyä
var _owner_throw := false
var _watch := false  # oma heitto: kamera keilojen vieressä, kunnes tulos on nähty
var _ui: CanvasLayer
var _board: Label
var _meter: Ui.Meter
var _panel: Control


func _init() -> void:
	title = "Mölkky"
	msg = "mk"
	section = "molkky"
	save_path = "user://molkky.cfg"
	start_text = "Kaada keiloja: tasan 50 pistettä voittaa, ja hävinnyt hakee halot."
	lines_miss = OHI.duplicate()
	lines_good = OSUI.duplicate()


func summary() -> String:
	return "viikonlopun pisteet %d" % int(viikonloppu.pisteet[game.player_index])


func _ready() -> void:
	super._ready()
	_root = Node3D.new()
	add_child(_root)
	for n in range(1, 13):
		_pins.append(_make_pin(n))
	_stick = RigidBody3D.new()
	_stick.mass = 1.4
	_setup_body(_stick, STICK_R, STICK_L)
	_stick.linear_damp = 0.02
	_stick.angular_damp = 3.0
	B.mesh(_stick, B.cyl(STICK_R, STICK_R, STICK_L, 14), Vector3.ZERO, Color(0.78, 0.6, 0.38))
	_ui = CanvasLayer.new()
	_ui.layer = 4
	_ui.visible = false
	add_child(_ui)
	var box := Ui.panel(_ui, "top", 250)
	_panel = box.get_parent()
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.offset_left = -270
	_panel.offset_right = -20
	_panel.offset_top = 16
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	Ui.label(box, "MÖLKKY", 20, Ui.YELLOW)
	_board = Ui.label(box, "", 17)
	_meter = Ui.Meter.new()
	box.add_child(_meter)
	_show_bodies(false)
	var mp: Node = game.mp
	mp.on("mk_tila", func(d: Dictionary, _from: int) -> void: _apply_tila(d))
	mp.on("mk_heitto", func(d: Dictionary, _from: int) -> void:
		if session:
			_release(int(d.i), Vector3(d.p[0], d.p[1], d.p[2]), Vector3(d.v[0], d.v[1], d.v[2]), false))
	mp.on("mk_uusi", func(_d: Dictionary, _from: int) -> void:
		if _host() and phase == "ohi":
			new_game()
			_send_tila())
	_load()


func _setup_body(b: RigidBody3D, r: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	b.add_child(cs)
	b.collision_layer = LAYER
	b.collision_mask = LAYER | Terrain.COLLISION_LAYER
	b.freeze = true
	b.continuous_cd = true
	b.linear_damp = 0.35
	b.angular_damp = 1.0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.75
	pm.bounce = 0.12
	b.physics_material_override = pm
	_root.add_child(b)


## Keila: vaalea puu, viisto yläpää ja numero heittäjään päin.
func _make_pin(n: int) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = 0.16
	_setup_body(b, PIN_R, PIN_H)
	B.mesh(b, B.cyl(PIN_R, PIN_R, PIN_H * 0.86, 14), Vector3(0, -PIN_H * 0.07, 0), Color(0.86, 0.7, 0.46))
	B.mesh(b, B.cyl(PIN_R * 0.55, PIN_R, PIN_H * 0.14, 14), Vector3(0, PIN_H * 0.43, 0), Color(0.93, 0.82, 0.6))
	for sd: float in [0.0, PI]:  # numero molemmin puolin
		var l := Label3D.new()
		l.text = str(n)
		l.font_size = 72
		l.pixel_size = 0.0011
		l.outline_size = 10
		l.modulate = Color(0.1, 0.07, 0.05)
		l.outline_modulate = Color(0.95, 0.88, 0.7)
		l.double_sided = false
		l.basis = Basis(Vector3.UP, sd)
		l.position = l.basis.z * (PIN_R + 0.002) + Vector3(0, PIN_H * 0.16, 0)
		b.add_child(l)
	return b


# --- Kenttä ----------------------------------------------------------------------------------------------------

static func world_at(x: float, v: float) -> Vector3:
	var w := Rantatennis.fw(x, v)
	return Vector3(w.x, Terrain.h(w.x, w.y), w.y)


## Heittosuunta kentällä (kentän +x).
static func forward() -> Vector3:
	return (world_at(1.0, 0.0) - world_at(0.0, 0.0)) * Vector3(1, 0, 1)


func _spot_pos(k: int) -> Vector3:
	return world_at(PIN_X + 0.2, 0.0) if k < 0 else world_at(ODOTUS[k].x, ODOTUS[k].y)


func throw_pos() -> Vector3:
	return world_at(LINE_X, 0.0)


func in_area(p: Vector3, m := 0.0) -> bool:
	return Rantatennis.in_field(p, m)


func can_start(p: Vector3) -> bool:
	return not active and Rantatennis.in_field(p, 0.5) and absf(p.y - Terrain.h(p.x, p.z)) < 0.6


func _route_to(b: CharacterBody3D) -> Array:
	return game.tennis._route_to(b)


func _show_bodies(on: bool) -> void:
	_root.visible = on
	if not on:
		for b: RigidBody3D in _pins + [_stick]:
			b.freeze = true


func _pin_basis() -> Basis:
	var f := -forward()  # etupuoli (+z) heittäjään
	return Basis(Vector3.UP.cross(f), Vector3.UP, f)


func _stand(n: int, x: float, z: float) -> void:
	var b := _pins[n - 1]
	b.freeze = true
	b.linear_velocity = Vector3.ZERO
	b.angular_velocity = Vector3.ZERO
	b.global_transform = Transform3D(_pin_basis(), Vector3(x, Terrain.h(x, z) + PIN_H * 0.5 + 0.002, z))


func _setup_pins() -> void:
	for a: Array in ASETELMA:
		var p := world_at(PIN_X + int(a[1]) * PIN_R * 1.85, float(a[2]) * PIN_R * 2.12)
		_stand(a[0], p.x, p.z)


# --- Säännöt ---------------------------------------------------------------------------------------------------

## Heiton pisteet kaatuneista keiloista (numerot).
static func throw_points(down: Array) -> int:
	return 0 if down.is_empty() else (int(down[0]) if down.size() == 1 else down.size())


## Nauhoitettavat repliikit (puhe_lauseet.gd).
static func new_lines() -> Array:
	return OHI + OSUI


## Uusi pistemäärä: yli 50 putoaa 25:een.
static func add_points(old: int, gained: int) -> int:
	var s := old + gained
	return s if s <= TAVOITE else PUDOTUS


func _out(i: int) -> bool:
	return int(misses.get(i, 0)) >= HUDIT


func _in_game() -> Array:
	return order.filter(func(i: int) -> bool: return not _out(i))


func thrower() -> int:
	return order[turn] if phase in ["vuoro", "heitto"] and turn < order.size() else -1


func new_game() -> void:
	order = spots.keys()
	order.sort()
	# Edellisen pelin häviäjä aloittaa, ensimmäisessä pelissä aloittaja pelaaja itse.
	var first: int = loser if order.has(loser) else game.player_index
	while order.has(first) and order[0] != first:
		order.append(order.pop_front())
	points.clear()
	misses.clear()
	for i: int in order:
		points[i] = 0
		misses[i] = 0
	turn = 0
	winner = -1
	last_text = ""
	_setup_pins()
	_begin_turn()


func _begin_turn() -> void:
	phase = "vuoro"
	_t = 0.0
	if not _watch:
		_release_player()
	_stick.freeze = true
	_stick.visible = false
	for i in _brains:
		_brains[i].ready = false
	_update_board()


func _advance() -> void:
	for k in order.size():
		turn = (turn + 1) % order.size()
		if not _out(order[turn]):
			return


## Heiton tulos (heittäjän koneella): pisteet, keilat pystyyn ja seuraava vuoro.
func _score(down: Array) -> void:
	var i: int = order[turn]
	var gained := throw_points(down)
	var who: String = Porukka.CREW[i].name
	if gained == 0:
		misses[i] = int(misses[i]) + 1
		last_text = "%s: huti (%d/%d)" % [who, misses[i], HUDIT]
		if _out(i):
			points[i] = 0
			last_text = "%s putosi pelistä kolmanteen hutiin" % who
	else:
		misses[i] = 0
		var s := add_points(int(points[i]), gained)
		last_text = "%s: %d p" % [who, gained]
		if int(points[i]) + gained > TAVOITE:
			last_text = "%s meni yli: takaisin %d pisteeseen" % [who, PUDOTUS]
		points[i] = s
	_raise_pins()
	var left := _in_game()
	if int(points[i]) == TAVOITE:
		_end_game(i)
	elif left.size() == 1 and order.size() > 1:
		_end_game(left[0])
	elif left.is_empty():
		_end_game(-1)
	else:
		_advance()
		_begin_turn()
	if not _human(i) and not down.is_empty() and gained >= 6:
		_say(_player(i), lines_good[_rng.randi() % lines_good.size()])
	elif not _human(i) and down.is_empty():
		_say(_player(i), lines_miss[_rng.randi() % lines_miss.size()])
	_send_tila()


## Kaatuneet keilat pystyyn siihen, mihin jäivät (kentän sisälle ja irti toisistaan).
func _raise_pins() -> void:
	var at: Array[Vector2] = []
	for b in _pins:
		var q := Rantatennis.local(Vector2(b.global_position.x, b.global_position.z))
		at.append(Vector2(clampf(q.x, LINE_X + 1.2, Rantatennis.FIELD_H.x - 0.3), clampf(q.y, -Rantatennis.FIELD_H.y + 0.3, Rantatennis.FIELD_H.y - 0.3)))
	for _k in 12:
		for a in 12:
			for c in range(a + 1, 12):
				var d := at[c] - at[a]
				var gap := PIN_R * 2.06 - d.length()
				if gap > 0.0:
					var n := d.normalized() if d.length() > 0.001 else Vector2.RIGHT.rotated(a + c)
					at[a] -= n * gap * 0.5
					at[c] += n * gap * 0.5
	for k in 12:
		var w := world_at(at[k].x, at[k].y)
		_stand(k + 1, w.x, w.z)


## Sijoitukset: voittaja ensin, muut pisteiden mukaan (tasatilanteessa aiemmin heittänyt parempi).
func ranking() -> Array:
	var r := order.duplicate()
	r.sort_custom(func(a: int, b: int) -> bool:
		if (a == winner) != (b == winner):
			return a == winner
		if int(points[a]) != int(points[b]):
			return int(points[a]) > int(points[b])
		return order.find(a) < order.find(b))
	return r


func _end_game(w: int) -> void:
	phase = "ohi"
	_t = 0.0
	winner = w
	var r := ranking()
	loser = r[-1] if r.size() > 1 else -1
	_release_player()
	_stick.visible = false
	_record_game(r)
	_update_board()


## Peli päättyi (jokaisella koneella): viikonlopun pisteet, tehtävä ja halkovelka.
func _record_game(r: Array) -> void:
	viikonloppu.pelit = int(viikonloppu.pelit) + 1
	if winner >= 0:
		viikonloppu.voitot[winner] = int(viikonloppu.voitot[winner]) + 1
	for k in r.size():
		viikonloppu.pisteet[r[k]] = int(viikonloppu.pisteet[r[k]]) + int(SIJAT[k])
	_save()
	var me: int = game.player_index
	if active:
		game.tarina.complete("molkky")
		var t := "%s voitti mölkyn!" % Porukka.CREW[winner].name if winner >= 0 else "Kaikki putosivat pelistä."
		if loser == me:
			velka = true
			t += " Jäit viimeiseksi: hae halot halkovajasta ennen päivän loppua."
		elif loser >= 0:
			t += " %s hakee halot." % Porukka.CREW[loser].name
		game.toast(t, 6.0)
		Sfx.play("win" if winner == me else ("lose" if loser == me else "win_small"), -6.0)
	if loser >= 0 and game.crew_modes[loser] == "ai":
		_haku = loser


## Päivä vaihtui (tarina.gd): hakematta jääneet halot maksavat mainetta.
func day_ended() -> void:
	if velka:
		velka = false
		game.lose_maine(HALKO_MAINE, "Mölkyn häviäjä jätti halot hakematta", true)


## Halkovelka ja tietokoneen halkoreissu (myös pelin jälkeen).
func _process(_delta: float) -> void:
	if velka and int(game.sauna.carried.get(game.player_index, 0)) > 0:
		velka = false
		game.maine = mini(100, game.maine + 2)
		game.tarina._dirty = true
		game.toast("Halot haettu, mölkkyvelka kuitattu (maine +2, nyt %d/100)." % game.maine, 4.0)
	if _haku >= 0 and not session:
		var b: CharacterBody3D = game.crew[_haku]
		if game.crew_modes[_haku] == "ai" and b.brain is Ai:
			b.brain.queue("lammitys")
			game.chat.ai_say(_haku, "Hävinnyt hakee halot. Mä meen.")
		_haku = -1


# --- Viikonlopun kilpailu ----------------------------------------------------------------------------------------

func reset_weekend() -> void:
	viikonloppu = {"pisteet": [0, 0, 0, 0], "voitot": [0, 0, 0, 0], "pelit": 0}
	velka = false
	loser = -1
	_save()


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(section, "viikonloppu", viikonloppu)
	cfg.save(save_path)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) == OK:
		var d: Variant = cfg.get_value(section, "viikonloppu", {})
		if d is Dictionary and d.has("pisteet") and (d.pisteet as Array).size() == 4 and (d.get("voitot", []) as Array).size() == 4:
			viikonloppu = d


func ending_lines() -> Array[String]:
	var out: Array[String] = []
	if int(viikonloppu.pelit) > 0:
		out.append("Mölkkypelejä: %d · voitot: %s" % [viikonloppu.pelit, ", ".join(range(4).map(func(p: int) -> String:
			return "%s %d" % [Porukka.CREW[p].name, viikonloppu.voitot[p]]))])
	return out


# --- Osallistujat ja verkko --------------------------------------------------------------------------------------

func _add_human(i: int) -> void:
	var was := session
	super._add_human(i)
	if not was:
		new_game()
	elif not order.has(i):
		order.append(i)
		points[i] = 0
		misses[i] = 0


func _commit() -> void:
	super._commit()
	if session:
		_send_tila()


## Osallistujat muuttuivat: poistuneet pois järjestyksestä.
func _sync_players() -> void:
	super._sync_players()
	_show_bodies(session)
	_ui.visible = active
	if not session:
		phase = ""
		_release_player()
		return
	if not active:
		_release_player()
	var cur := thrower()
	for i: int in order.duplicate():
		if not spots.has(i):
			order.erase(i)
			points.erase(i)
			misses.erase(i)
	if cur >= 0 and phase == "vuoro":
		if order.has(cur):
			turn = order.find(cur)
		elif not order.is_empty():
			turn = turn % order.size()
			if _out(order[turn]):
				_advance()
			_begin_turn()
	_update_board()


func _send_tila() -> void:
	var k := []
	for b in _pins:
		k.append_array([snappedf(b.global_position.x, 0.001), snappedf(b.global_position.z, 0.001)])
	var p := []
	var h := []
	for i: int in order:
		p.append(points[i])
		h.append(misses[i])
	game.mp.send({"t": "mk_tila", "o": order, "p": p, "h": h, "v": turn, "f": phase, "k": k, "w": winner, "l": loser, "x": last_text})


func _apply_tila(d: Dictionary) -> void:
	if not session:
		return
	var was := phase
	order.clear()
	points.clear()
	misses.clear()
	for k in (d.o as Array).size():
		var i := int(d.o[k])
		order.append(i)
		points[i] = int(d.p[k])
		misses[i] = int(d.h[k])
	turn = int(d.v)
	winner = int(d.w)
	loser = int(d.l)
	last_text = str(d.x)
	for n in 12:
		_stand(n + 1, float(d.k[n * 2]), float(d.k[n * 2 + 1]))
	if str(d.f) == "ohi":
		if was != "ohi":
			phase = "ohi"
			_t = 0.0
			_release_player()
			_stick.visible = false
			_record_game(ranking())
	elif was != "vuoro" or not _aiming:
		_begin_turn()
	_update_board()


# --- Heitto ------------------------------------------------------------------------------------------------------

## E: omalla vuorolla viivalle, sitten voiman keräys; pelin päätyttyä uusi peli.
func act() -> void:
	if not active:
		return
	match phase:
		"ohi":
			if _t < 1.0:
				return
			if _host():
				new_game()
				_send_tila()
			else:
				game.mp.send({"t": "mk_uusi", "to": game.mp.net.host_id})
		"vuoro":
			if thrower() != game.player_index:
				return
			if not _aiming:
				_aiming = true
				_yaw = 0.0
				var p: CharacterBody3D = game.player
				p.controls_enabled = false
				p.velocity = Vector3.ZERO
				p.global_position = throw_pos() + Vector3.UP * 0.05
			elif not _charging:
				_charging = true
				_charge = 0.0


func _release_player() -> void:
	if _aiming or _watch:
		_aiming = false
		_watch = false
		_charging = false
		var p: CharacterBody3D = game.player
		p.controls_enabled = game.activity == ""
		p.view_override_on = false
		p._cam_ready = false


func _dir(yaw: float) -> Vector3:
	return forward().rotated(Vector3.UP, yaw)


func _hand_pos(dir: Vector3) -> Vector3:
	return throw_pos() + dir * 0.45 + Vector3.UP * 0.6


## Lähtönopeus, jolla kapula osuu matkan d päässä keilan yläosaan (juureen osunut kapula kimpoaisi kaatamatta).
static func speed_for(d: float) -> float:
	var c := cos(NOUSU)
	return sqrt(G * d * d / (2.0 * c * c * (0.6 - PIN_H * 0.8 + d * tan(NOUSU))))


func _throw_mine(i: int, yaw: float, speed: float) -> void:
	var dir := _dir(yaw)
	var v := (dir * cos(NOUSU) + Vector3.UP * sin(NOUSU)) * speed
	var p := _hand_pos(dir)
	game.mp.send({"t": "mk_heitto", "i": i, "p": [p.x, p.y, p.z], "v": [v.x, v.y, v.z]})
	_release(i, p, v, true)
	if i == game.player_index and active:
		_watch = true
		game.player.controls_enabled = false
		var side := forward().cross(Vector3.UP)
		game.player.view_override = Transform3D(Basis(), world_at(PIN_X - 1.3, 0.0) + side * 0.9 + Vector3.UP * 1.0).looking_at(
			world_at(PIN_X + 0.2, 0.0) + Vector3.UP * 0.1, Vector3.UP)
		game.player.view_override_on = true


func _release(i: int, p: Vector3, v: Vector3, mine: bool) -> void:
	phase = "heitto"
	_t = 0.0
	_owner_throw = mine
	_charging = false
	_start_swing(game.crew[i])
	Sfx.play_on(game.crew[i], "whoosh", -8.0, 0.9)
	var side := v.cross(Vector3.UP).normalized()
	for b in _pins:
		b.freeze = false
		b.sleeping = false
	_stick.freeze = true
	_stick.global_transform = Transform3D(Basis(side.cross(Vector3.UP).normalized(), side, Vector3.UP).orthonormalized(), p)
	_stick.visible = true
	_stick.freeze = false
	_stick.linear_velocity = v
	_stick.angular_velocity = side * -4.0
	_knocked = false


var _knocked := false


func _fallen() -> Array:
	var out := []
	for n in 12:
		if _pins[n].global_transform.basis.y.normalized().dot(Vector3.UP) < 0.75:
			out.append(n + 1)
	return out


func _settled() -> bool:
	if _t < 1.4:
		return false
	if _t > 6.0:
		return true
	for b: RigidBody3D in _pins + [_stick]:
		if b.linear_velocity.length() > 0.12 or b.angular_velocity.length() > 0.8:
			return false
	return true


## Tietokoneen heitto: tasan tarvittava keila lopussa, muuten paras yksittäinen tai tihein ryhmä.
func ai_target(i: int) -> Vector3:
	var need := TAVOITE - int(points[i])
	var best := 0
	var bv := -99.0
	for a in 12:
		var near := 0
		for c in 12:
			if c != a and _pins[a].global_position.distance_to(_pins[c].global_position) < 0.22:
				near += 1
		var got := (a + 1) if near == 0 else mini(near + 1, 6)
		var val := float(got) if got <= need else -5.0
		if a + 1 == need:
			val = 20.0 - near * 4.0
		if val > bv:
			bv = val
			best = a
	return _pins[best].global_position


func _ai_throw(i: int) -> void:
	var to := ai_target(i) - throw_pos()
	var f := forward()
	var yaw := Vector2(f.x, f.z).angle_to(Vector2(to.x, to.z)) * -1.0
	var d := Vector2(to.x, to.z).length() - 0.45
	var drunk: float = (game.crew[i] as CharacterBody3D).promille
	var s := 0.0 if ai_skill >= 1.0 else 1.0
	_throw_mine(i, yaw + _rng.randfn(0.0, 0.028 + 0.02 * drunk) * s, speed_for(d) * (1.0 + _rng.randfn(0.0, 0.03 + 0.02 * drunk) * s))


# --- Kulku -------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not session:
		return
	_t += delta
	for b in _swing.keys():
		_swing[b] -= delta
		var k := clampf(1.0 - float(_swing[b]) / SWING_T, 0.0, 1.0)
		(b as CharacterBody3D).body().set_override("upperarm_r", Vector3.RIGHT, sin(k * PI) * swing_amp)
		if _swing[b] <= 0.0:
			_swing.erase(b)
	if active and not in_area(game.player.global_position, 4.0):
		stop()
		if not session:
			return
	if _host():
		_update_brains()
	var th := thrower()
	for i in _brains:
		var br: Brain = _brains[i]
		var pl := _player(i)
		if pl.is_empty():
			continue
		br.goal = throw_pos() if i == th else _spot_pos(pl.spot)
		br.face = _spot_pos(-1)
	if _watch and phase == "vuoro" and _t > 1.2:
		_release_player()
	match phase:
		"vuoro":
			if th == game.player_index and active:
				if _aiming:
					_aim(delta)
			elif _brains.has(th):
				var b: Node3D = game.crew[th]
				if (_t > 1.2 and _brains[th].ready and Vector2(b.global_position.x - throw_pos().x, b.global_position.z - throw_pos().z).length() < 0.6) \
						or _t > 25.0:
					_ai_throw(th)
		"heitto":
			if not _knocked and not _fallen().is_empty():
				_knocked = true
				Sfx.play_on(_stick, "axe", -6.0, 1.5)
			if _owner_throw and _settled():
				_score(_fallen())
			elif _t > 12.0:  # heittäjän kone katosi kesken heiton: host jatkaa
				if _host():
					_score(_fallen())


## Oma heitto: A/D suuntaa (humala vaeltaa), E pohjassa kerää voimaa edestakaisin, irrotus heittää.
func _aim(delta: float) -> void:
	var p: CharacterBody3D = game.player
	var drunk: float = p.drunk()
	if not Chat.typing:
		_yaw = clampf(_yaw + Input.get_axis("right", "left") * 0.45 * delta, -0.7, 0.7)
	var yaw := _yaw + (sin(_t * 1.7) * 0.7 + sin(_t * 3.1) * 0.3) * 0.16 * drunk
	var dir := _dir(yaw)
	p.rotation.y = atan2(-dir.x, -dir.z)
	var side := dir.cross(Vector3.UP)
	var o := throw_pos()
	p.view_override = Transform3D(Basis(), o + dir * 0.15 + side * 0.3 + Vector3.UP * 1.45).looking_at(o + dir * 3.4 + Vector3.UP * 0.25, Vector3.UP)
	p.view_override_on = true
	_stick.visible = true
	_stick.freeze = true
	_stick.global_transform = Transform3D(Basis(dir, side, Vector3.UP).orthonormalized(), _hand_pos(dir) + dir * 0.45 + side * 0.12 + Vector3.UP * 0.38)
	if _charging:
		_charge += delta * 0.75
		_meter.set_value(power())
		if not Input.is_action_pressed("interact"):
			var s := lerpf(VOIMA.x, VOIMA.y, power())
			_release_player()
			_throw_mine(game.player_index, yaw, s)


## Voima 0..1 edestakaisin.
func power() -> float:
	return pingpong(_charge, 1.0)


# --- Näyttö ------------------------------------------------------------------------------------------------------

func _update_board() -> void:
	if _board == null:
		return
	var rows: Array[String] = []
	for k in order.size():
		var i: int = order[k]
		var mark := "▸ " if phase != "ohi" and k == turn else ""
		rows.append("%s%s  %s" % [mark, Porukka.CREW[i].name, "ulkona" if _out(i) else "%d%s" % [points[i], " ·".repeat(int(misses[i]))]])
	if last_text != "":
		rows.append(last_text)
	_board.text = "\n".join(rows)
	_meter.visible = thrower() == game.player_index and phase == "vuoro"
	# Merkki eturivin kohdalla: siihen riittävä voima.
	var need := inverse_lerp(VOIMA.x, VOIMA.y, speed_for(world_at(PIN_X, 0.0).distance_to(throw_pos()) - 0.45))
	_meter.zones = [[need - 0.04, need + 0.05, Color(0.25, 0.7, 0.3, 0.85)]]
	_meter.set_value(0.0)


func prompt() -> String:
	match phase:
		"ohi":
			return "%s voitti · E: uusi peli · F: lopeta" % Porukka.CREW[winner].name if winner >= 0 else "E: uusi peli · F: lopeta"
		"vuoro":
			var i := thrower()
			if i != game.player_index:
				return "Vuorossa %s · F: lopeta" % Porukka.CREW[i].name
			if not _aiming:
				return "Sinun vuorosi · E: heittoviivalle · F: lopeta"
			return "A/D: suuntaa · E pohjassa: voima, irti: heitto · F: lopeta"
	return "Kapula lentää… · F: lopeta"
