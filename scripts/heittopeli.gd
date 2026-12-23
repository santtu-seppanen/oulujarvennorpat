extends "res://scripts/pallopeli.gd"
## Heittopeli vedessä (amerikanpallo.gd, frisbee.gd): pelataan yhdessä kuten muissa pallopeleissä, mutta pallo
## otetaan kiinni ja heitetään eikä lyödä:
## - Kiinniotto: E oikealla hetkellä, kun pallo on käsien ulottuvilla (keltainen rengas näyttää tulokohdan). Ohi
##   mennyt pallo putoaa veteen, ja sarja päättyy.
## - Kiinni otettu pallo jää käteen: saa kääntyä ja tähdätä rauhassa sitä kaveria kohti, jolle heittää.
## - Heitto: E käynnistää suuntamittarin (osoitin heiluu puolelta toiselle, vihreä keskellä), E pysäyttää; sitten
##   voimamittari (palkki täyttyy ja tyhjenee, merkki näyttää tarvittavan voiman matkan mukaan), E pysäyttää. Suunnan
##   virhe kääntää heittoa sivuun ja voiman virhe lyhentää tai pidentää sitä. Humala heiluttaa ja nopeuttaa osoittimia.
## - Tietokone ottaa kiinni useimmiten ja heittää hetken tähdättyään.
## Sarjan pituus on onnistuneiden kiinniottojen määrä, ja pisin sarja on yhteinen ennätys.
## Kädet (Normipäivä-Vaalan pihapingiksen tapaan liike pallon radasta): pallon kohteen kädet nousevat kohti tulevaa
## palloa, kiinniotossa ne ovat pallon kohdalla, ja pallo pidetään molemmin käsin rinnan edessä (käsien IK); heitossa
## kädet vapautuvat heittoliikkeeseen.
## Moninpeli kuten pallopeli.gd: heitot (<msg>_hit), kiinniotot (<msg>_catch: kuka pitää palloa) ja putoaminen
## (<msg>_miss) kaikille; kunkin hahmon kiinniotosta päättää sen ohjaaja.

const MG := preload("res://scripts/mg_draw.gd")
const DIR_ZONE := 0.14  # suuntamittarin vihreä alue (puolikas, osoitin välillä -1..1)
const POW_ZONE := 0.07  # voimamittarin osuma-alue merkin ympärillä
const DIR_ERR := 0.55  # rad: suunnan virhe osoittimen ääriasennossa
const AI_HOLD := Vector2(1.0, 2.0)  # s tietokoneen tähtäysaika

var grav := G  # frisbee liitää: pienempi painovoima
var catch_verb := "ota kiinni"
var _holder := -1  # kuka pitää palloa (hold-tilassa)
var _aim := ""  # oma heitto: "" (tähtää), "dir", "pow"
var _aim_t := 0.0
var _dir_v := 0.0
var _pow_v := 0.0
var _hold_t := 0.0
var _hud: CanvasLayer
var _hud_c: Control


func _ready() -> void:
	super._ready()
	game.mp.on(msg + "_catch", func(d: Dictionary, _from: int) -> void: _on_catch(d))
	_hud = CanvasLayer.new()
	_hud.layer = 4
	add_child(_hud)
	_hud_c = Control.new()
	_hud_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_c.draw.connect(_draw_meters)
	_hud.add_child(_hud_c)


## Host: ensimmäinen aloittaja pitää palloa.
func _add_human(i: int) -> void:
	var was := session
	super._add_human(i)
	if not was:
		_hold(i, 0)


func _apply_state(d: Dictionary) -> void:
	super._apply_state(d)
	if session and _holder < 0 and _state == "idle":
		for i in spots:
			_hold(i, 0)
			break


## Pallo hahmon i käteen; n = sarjan kiinniotot tähän asti.
func _hold(i: int, n: int) -> void:
	_state = "hold"
	_holder = i
	hits = n
	_aim = ""
	_hold_t = _rng.randf_range(AI_HOLD.x, AI_HOLD.y)
	_ball.visible = true
	_ring.visible = false


## Pallo kädessä rinnan edessä (vedessä kahlatessa kädet ovat pinnan alla: pallo pidetään ja heitetään rinnalta,
## muuten heitto lähtisi veden alta ja putoaisi heti).
func hold_pos(i: int) -> Vector3:
	var b: CharacterBody3D = game.crew[i]
	var f := -b.global_transform.basis.z
	var p := b.global_position + Vector3(f.x, 0, f.z).normalized() * 0.35
	p.y = maxf(b.global_position.y + 1.25, _ground(p.x, p.z) + ball_r + 0.25)
	return p


# --- Oma pelaaja: kiinniotto ja heitto ------------------------------------------------------------------------

func act() -> void:
	if not active or _cool > 0.0:
		return
	var me := _me()
	if me.is_empty():
		return
	match _state:
		"hold":
			if _holder != game.player_index:
				return
			match _aim:
				"":
					_aim = "dir"
					_aim_t = 0.0
				"dir":
					_aim = "pow"
					_aim_t = 0.0
				"pow":
					_throw_human(me)
			_cool = 0.12
		"fly":
			if _target_i != game.player_index:
				return
			_cool = 0.35
			_start_swing(me.body)
			if _quality(me.body) > 0.0:
				_catch(game.player_index)


## Mittareiden osoittimet (humala heiluttaa ja nopeuttaa).
func _meter_values() -> void:
	var drunk: float = game.player.drunk()
	if _aim == "dir":  # lukittu suunta pysyy, kun voimamittari käy
		_dir_v = clampf(sin(_aim_t * (2.6 + drunk * 1.5)) + sin(_aim_t * 9.0) * 0.08 * drunk, -1.0, 1.0)
	elif _aim == "pow":
		_pow_v = clampf(0.5 - 0.5 * cos(_aim_t * (2.2 + drunk * 1.2)) + sin(_aim_t * 7.0) * 0.04 * drunk, 0.0, 1.0)


## Tarvittava voima (0..1) matkalle: merkki voimamittarissa.
func need_power(dist: float) -> float:
	return clampf(0.25 + dist / 18.0, 0.3, 0.88)


func _throw_human(me: Dictionary) -> void:
	var to := _choose_target(me)
	var b: CharacterBody3D = me.body
	var dist := Vector2(_spot_aim(to).x - b.global_position.x, _spot_aim(to).z - b.global_position.z).length()
	var yaw_err := _dir_v * DIR_ERR if absf(_dir_v) > DIR_ZONE else _dir_v * DIR_ERR * 0.25
	var need := need_power(dist)
	var off := _pow_v - need
	var k := 1.0 + (off if absf(off) > POW_ZONE else off * 0.25) * 1.8
	_aim = ""
	_throw(me, to, yaw_err, k)


## Mihin heitetään: tietokone palaa paikalleen, ihminen siihen missä on.
func _spot_aim(to: Dictionary) -> Vector3:
	var tb: CharacterBody3D = to.body
	return tb.global_position if _human(to.i) else _spot_pos(to.spot)


## Heitto pitäjältä pl kohti to: suunta käännetään yaw_err verran ja matka kerrotaan k:lla.
func _throw(pl: Dictionary, to: Dictionary, yaw_err: float, k: float) -> void:
	var b: CharacterBody3D = pl.body
	var from := hold_pos(pl.i)
	var aim := _spot_aim(to)
	var d := Vector2(aim.x - from.x, aim.z - from.z)
	var dist := d.length()
	var dir := d.normalized().rotated(-yaw_err) if dist > 0.1 else Vector2(0, -1)
	var land := Vector2(from.x, from.z) + dir * dist * k
	var dest := Vector3(land.x, _ground(land.x, land.y) + hit_h, land.y)
	var t := clampf(flight.x + flight.y * dist * k, flight_min, flight_max)
	var v := Vector3((dest.x - from.x) / t, (dest.y - from.y + 0.5 * grav * t * t) / t, (dest.z - from.z) / t)
	var n := hits + 1
	var r := _rng.randi_range(1, 1 << 30) if hits == 0 else _rally
	_start_swing(b)
	_holder = -1
	_launch(pl.i, to.i, from, v, n, r)
	game.mp.send({"t": msg + "_hit", "r": r, "n": n, "by": pl.i, "k": to.i,
		"p": [from.x, from.y, from.z], "v": [v.x, v.y, v.z]})


## Hahmo i otti pallon kiinni (tämän koneen ratkaisu): sarja jatkuu, ja tieto kaikille.
func _catch(i: int) -> void:
	_hold(i, hits)
	Sfx.play_on(game.crew[i], "pickup", -10.0, 0.8)
	game.mp.send({"t": msg + "_catch", "r": _rally, "n": hits, "i": i})
	if hits > 1 and hits % 10 == 0:
		var pl := _player(i)
		if not pl.is_empty() and not _human(i):
			_say(pl, lines_good[hits / 10 % lines_good.size()])


func _on_catch(d: Dictionary) -> void:
	if not session or int(d.r) != _rally or _state != "fly" and _state != "wait":
		return
	_hold(int(d.i), int(d.n))


## Lennossa olevan heiton numero on hits; jos pallo putoaa, sarja on yhtä lyhyempi (heitto epäonnistui).
func _on_miss(d: Dictionary) -> void:
	if not session or int(d.r) != _rally or not _state in ["fly", "wait"]:
		return
	hits = int(d.n)
	_fall()


func _fall() -> void:
	hits = maxi(0, hits - 1)
	_drop_ball()
	_rally_over()


func _landing() -> Vector3:
	var g := Terrain.h(_pos.x, _pos.z) + hit_h
	var disc := _vel.y * _vel.y + 2.0 * grav * (_pos.y - g)
	if disc < 0.0:
		return Vector3(_pos.x, g, _pos.z)
	var t := (_vel.y + sqrt(disc)) / grav
	return Vector3(_pos.x + _vel.x * t, g, _pos.z + _vel.z * t)


# --- Kulku ----------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not session:
		_hud_c.queue_redraw()
		return
	_cool = maxf(0.0, _cool - delta)
	for b in _swing.keys():
		_swing[b] -= delta
		var s: float = _swing[b]
		var kk := clampf(1.0 - s / SWING_T, 0.0, 1.0)
		(b as CharacterBody3D).body().set_override("upperarm_r", Vector3.RIGHT, sin(kk * PI) * swing_amp)
		if s <= 0.0:
			_swing.erase(b)
	if active and not in_area(game.player.global_position, 4.0):
		stop()
		if not session:
			return
	if _host():
		_update_brains()
	match _state:
		"idle":
			if _host():
				for i in spots:
					_hold(i, 0)
					break
		"hold":
			if not spots.has(_holder):
				for i in spots:
					_hold(i, hits)
					break
			_pos = hold_pos(_holder) if spots.has(_holder) else _pos
			_vel = Vector3.ZERO
			for i in _brains:
				var pl := _player(i)
				(_brains[i] as Brain).goal = _spot_pos(pl.spot)
				(_brains[i] as Brain).face = game.crew[_holder].global_position if i != _holder else _spot_pos(-1)
			if _holder == game.player_index and _aim != "":
				_aim_t += delta
				_meter_values()
			elif _brains.has(_holder) and (_brains[_holder] as Brain).ready:
				_hold_t -= delta
				if _hold_t <= 0.0:
					var pl := _player(_holder)
					var to := _choose_target(pl)
					var hb: CharacterBody3D = pl.body
					_throw(pl, to, _rng.randfn(0.0, 0.05 + hb.promille * 0.08), _rng.randfn(1.0, 0.05 + hb.promille * 0.06))
		"fly":
			_vel.y -= grav * delta
			_pos += _vel * delta
			_orient_ball(delta)
			var land := _landing()
			for i in _brains:
				var pl := _player(i)
				var br: Brain = _brains[i]
				br.goal = land if i == _target_i else _spot_pos(pl.spot)
				br.face = _pos if i == _target_i else _pos
			_ring.visible = _target_i == game.player_index and active
			_ring.global_position = Vector3(land.x, _ground(land.x, land.z) + 0.03, land.z)
			if _brains.has(_target_i) and _vel.y < 0.0:
				var tb: CharacterBody3D = game.crew[_target_i]
				var dh := _pos.y - _feet(tb)
				if _quality(tb) > 0.0 and dh < hit_h + 0.25 and _will_hit:
					_start_swing(tb)
					_catch(_target_i)
			var g := _ground(_pos.x, _pos.z)
			if _state == "fly" and _pos.y - ball_r <= g:
				_ring.visible = false
				if _owns(_target_i) or not spots.has(_target_i):
					var n := hits
					_fall()
					game.mp.send({"t": msg + "_miss", "r": _rally, "n": n})
				else:
					_pos.y = g + ball_r
					_state = "wait"
					_dead_t = 2.5
		"wait":
			_dead_t -= delta
			if _dead_t <= 0.0:
				_fall()
		"dead":
			_dead_t -= delta
			_dead_motion(delta)
			if _dead_t <= 0.0:
				# Uusi sarja: pallon hakee se, jolle se oli menossa (tai kuka tahansa pelaaja).
				var nxt := _target_i if spots.has(_target_i) else -1
				if nxt < 0:
					for i in spots:
						nxt = i
						break
				_hold(nxt, 0)
	_ball.global_position = _pos
	var gs := _ground(_pos.x, _pos.z)
	_shadow.visible = _ball.visible and _state != "hold" and gs <= Terrain.h(_pos.x, _pos.z) + 0.01
	_shadow.global_position = Vector3(_pos.x, gs + 0.01, _pos.z)
	_hands(delta)
	_hud_c.queue_redraw()


# --- Kädet: valmistautuminen, kiinniotto ja pitely --------------------------------------------------------------

var _reach := {}  # hahmo -> 0..1 käsien paino (pallo tulossa tai kädessä)


func _hands(delta: float) -> void:
	for pl in players:
		var b: CharacterBody3D = pl.body
		var want := 0.0
		var at := Vector3.ZERO
		if _state == "hold" and pl.i == _holder:
			want = 1.0
			at = hold_pos(pl.i)
		elif _state == "fly" and pl.i == _target_i and not _swing.has(b):
			# Pallo tulossa: kädet kohti sitä kohtaa, jossa pallo on käsien korkeudella (laskeutumiskohta), lähellä
			# itse palloa kohti.
			var land := _landing()
			var dist := _pos.distance_to(b.global_position + Vector3.UP * hit_h)
			at = _pos if dist < 1.6 else land
			want = 1.0 - smoothstep(1.5, 5.0, dist)
		var w := move_toward(float(_reach.get(b, 0.0)), want, delta * (6.0 if want > 0.5 else 3.0))
		_reach[b] = w
		if w <= 0.01 or _swing.has(b):
			_clear_hands(b)
			continue
		_set_hands(b, at, w)


func _set_hands(b: CharacterBody3D, at: Vector3, w: float) -> void:
	var ch: Node3D = b.body()
	var loc := b.to_local(at)
	for sd: float in [1.0, -1.0]:
		var lr := "_r" if sd > 0.0 else "_l"
		var sh: Vector3 = b.to_local(ch.to_global(ch.bone_position("upperarm" + lr)))
		var target := loc + Vector3(sd * ball_r * 1.1, 0, 0)
		var off := target - sh
		if off.length() > 0.62:
			target = sh + off.normalized() * 0.62  # käsivarren mitta
		var rest := sh + Vector3(sd * 0.1, -0.55, -0.1)
		var t := rest.lerp(target, w)
		var pole := t + Vector3(sd * 0.4, -0.35, 0.2)
		ch.set_ik("arm" + lr, "upperarm" + lr, "lowerarm" + lr, "hand" + lr, ch.to_local(b.to_global(t)), ch.to_local(b.to_global(pole)))


func _clear_hands(b: CharacterBody3D) -> void:
	var ch: Node3D = b.body()
	ch._ik.erase("arm_r")
	ch._ik.erase("arm_l")


func _drop(pl: Dictionary) -> void:
	_clear_hands(pl.body)
	_reach.erase(pl.body)
	super._drop(pl)


# --- Mittarit ruudulla ----------------------------------------------------------------------------------------

func _draw_meters() -> void:
	if not (active and _state == "hold" and _holder == game.player_index and _aim != ""):
		return
	var ci := _hud_c
	var s := ci.size
	var font := ThemeDB.fallback_font
	var w := 420.0
	var x0 := (s.x - w) * 0.5
	# Suunta: vaakapalkki, vihreä keskellä, osoitin (tai lukittu kohta).
	var r1 := Rect2(x0, s.y - 210, w, 20)
	MG.box(ci, r1.grow(6), Color(0.06, 0.06, 0.08, 0.85), 8)
	ci.draw_rect(r1, Color(0.3, 0.12, 0.12))
	var zw := DIR_ZONE * w
	ci.draw_rect(Rect2(x0 + w * 0.5 - zw * 0.5, r1.position.y, zw, r1.size.y), Color(0.3, 0.85, 0.4))
	var dx := x0 + (_dir_v * 0.5 + 0.5) * w
	ci.draw_rect(Rect2(dx - 4, r1.position.y - 8, 8, r1.size.y + 16), Color.WHITE)
	ci.draw_string(font, Vector2(x0, r1.position.y - 14), "SUUNTA" + (" ✓" if _aim == "pow" else ": E kun osoitin on vihreällä"),
		HORIZONTAL_ALIGNMENT_CENTER, w, 16, Color(1, 0.95, 0.85))
	if _aim != "pow":
		return
	# Voima: palkki täyttyy, merkki tarvittavan voiman kohdalla.
	var me := _me()
	var to := _choose_target(me)
	var dist := Vector2(_spot_aim(to).x - game.player.global_position.x, _spot_aim(to).z - game.player.global_position.z).length()
	var need := need_power(dist)
	var r2 := Rect2(x0, s.y - 150, w, 20)
	MG.box(ci, r2.grow(6), Color(0.06, 0.06, 0.08, 0.85), 8)
	ci.draw_rect(r2, Color(0.15, 0.15, 0.2))
	ci.draw_rect(Rect2(x0, r2.position.y, w * _pow_v, r2.size.y), Color(1.0, 0.6, 0.15))
	ci.draw_rect(Rect2(x0 + w * (need - POW_ZONE), r2.position.y - 4, w * POW_ZONE * 2.0, r2.size.y + 8), Color(0.3, 0.85, 0.4, 0.55))
	ci.draw_rect(Rect2(x0 + w * need - 2, r2.position.y - 8, 4, r2.size.y + 16), Color.WHITE)
	ci.draw_string(font, Vector2(x0, r2.position.y - 14), "VOIMA: E kun palkki on merkin kohdalla (%s, %.0f m)" % [
		Porukka.CREW[to.i].name, dist], HORIZONTAL_ALIGNMENT_CENTER, w, 16, Color(1, 0.95, 0.85))


func prompt() -> String:
	var s := "%s · sarja %d · ennätys %d · " % [title, hits, record]
	var e: String = Settings.cap("interact")
	match _state:
		"hold":
			if _holder == game.player_index:
				s += {"": "%s heitä: käänny kaveria kohti ja aloita heitto" % e, "dir": "%s pysäytä suunta vihreälle" % e,
					"pow": "%s pysäytä voima merkin kohdalle" % e}[_aim]
			else:
				s += "pallo on %s:lla" % Porukka.CREW[_holder].name if _holder >= 0 else ""
		"fly":
			s += ("%s %s! Mene keltaiseen renkaaseen" % [e, catch_verb]) if _target_i == game.player_index else "pallo lennossa"
		_:
			s += fall_text.to_lower()
	return s + " · %s lopeta" % Settings.cap("mount")
