extends Node
## Striptease ja tankotanssi Happy Beachin lavalla (baari.gd tilat "esitys" ja "show", lava ja tanko happybeach.gd:ssä).
## Mallina Normipäivä-Vaalan Titty Twisterin amatööri-ilta (tanko_game.gd) ja käärmetanssin riisuminen (kaarmetanssi.gd):
## tankoliikkeet (kävely tangon ympäri yhden käden otteella, keinahdus, tuulimylly, kiipeäminen ja palomiehen liuku
## kahden käden otteella, ilmassa jalat saksiotteessa) vuorottelevat lavan etuosan liikkeiden kanssa (lanteiden keinunta,
## hiusten heilautus, yläosa auki selän takaa, yläosan pyöritys pään yllä ja heitto yleisöön, housut alas kumartuen ja
## housujen heitto, shimmy, loppuposeeraus). Housujen alla on stringi (stringi.gd, Normipäivä-Vaalan munakuppistringi:
## miehillä pussi, naisilla ilman), joka jää päälle. Esityksen lopussa vaatteet takaisin ja stringi pois.
## Liikkeet ovat animaation päällä luiden ohituksina ja käsien (ilmassa myös jalkojen) IK:na.
## - Sinikan esitys (interactive = false): liikkeet peräkkäin itsestään, yleisö heittää välillä seteleitä.
## - Pelaajan esitys (interactive = true): ennen jokaista liikettä rytmipalkki (merkki kulkee edestakaisin, tahtiviivat);
##   E, välilyönti tai hiiren klikkaus, kun merkki on vihreällä, niin liike onnistuu ja yleisö heittää seteleitä lavalle
##   (tarkka osuma = enemmän). Ohi: ote lipsuu ja kamera tärähtää; kolmannella kerralla tanssija kaatuu lavalle.
## F tai Esc lopettaa kesken (setelit puoliksi). finished(tips, result): result "valmis", "horjui" tai "lopetti".
## Avaruudet: mover on lavalla liikkuva solmu (pelaajan CharacterBody3D tai Sinikan hahmo), dancer hahmo (character.gd,
## eteen -Z); tangon ja yleisön suunnat maailmassa. IK-kohteet hahmon avaruudessa.

signal finished(tips: float, result: String)

const MG := preload("res://scripts/mg_draw.gd")
const Stringi := preload("res://scripts/stringi.gd")
const Character := preload("res://scripts/character.gd")

## Liikkeet: kind "tanko" (anim, h = korkeus lavasta alussa ja lopussa, spin = kiertonopeus rad/s, r = etäisyys tangosta,
## hands 1 = oikea kylki tankoon kävellen, 2 = kasvot tankoon) tai "eteen" (pose: lavan etuosan liike yleisöön päin).
const MOVES := [
	{"nimi": "Kävely tangon ympäri", "kind": "tanko", "anim": "Walk_Formal", "h": [0.0, 0.0], "spin": 0.9, "r": 0.5, "hands": 1, "zone": 0.26},
	{"nimi": "Lanteiden keinunta", "kind": "eteen", "pose": "lanteet", "zone": 0.25},
	{"nimi": "Keinahdus", "kind": "tanko", "anim": "Idle", "h": [0.0, 0.0], "spin": 1.6, "r": 0.25, "hands": 2, "zone": 0.23},
	{"nimi": "Hiusten heilautus", "kind": "eteen", "pose": "hiukset", "zone": 0.22},
	{"nimi": "Yläosa auki", "kind": "eteen", "pose": "solmu", "zone": 0.2},
	{"nimi": "Yläosan heitto", "kind": "eteen", "pose": "heitto", "zone": 0.19},
	{"nimi": "Tuulimylly", "kind": "tanko", "anim": "Idle", "h": [0.25, 0.35], "spin": 3.2, "r": 0.25, "hands": 2, "zone": 0.17},
	{"nimi": "Kiipeäminen", "kind": "tanko", "anim": "Idle", "h": [0.3, 0.75], "spin": 0.6, "r": 0.25, "hands": 2, "zone": 0.16},
	{"nimi": "Palomiehen liuku", "kind": "tanko", "anim": "Idle", "h": [0.75, 0.05], "spin": 2.6, "r": 0.25, "hands": 2, "zone": 0.15},
	{"nimi": "Housut alas", "kind": "eteen", "pose": "housut", "zone": 0.14},
	{"nimi": "Housujen heitto", "kind": "eteen", "pose": "heitto", "zone": 0.13},
	{"nimi": "Shimmy", "kind": "eteen", "pose": "shimmy", "zone": 0.12},
	{"nimi": "Loppuposeeraus", "kind": "eteen", "pose": "loppu", "zone": 0.11},
]
const MOVE_T := 3.0
const BLEND_T := 0.45
const MOVE_IN := 0.45  # s siirtymä tangolta lavan etuosaan ja takaisin
const INTRO_T := 1.6
const END_T := 3.0
const SLIP_T := 1.2
const FALL_T := 3.0
const LIVES := 3
const HIP_T := 3.2  # s lantion kahdeksikko
const RELEASE := 0.72  # heiton irrotus liikkeen osuutena
const FLY_T := 0.8
## Tangon otteet (tanko_game.gd): kahden käden ote HAND_H lavasta, alempi käsi HAND_GAP alempana, kyynärpää sivulle,
## hieman alas ja tangosta poispäin; polvet saksiotteessa. Yhden käden otteessa vartalo ONE_HAND_YAW tankoa kohti.
const HAND_H := 1.53
const HAND_GAP := 0.3
const ELBOW_HINT := Vector3(0.6, -0.2, 0.1)
const KNEE_HINT_L := Vector3(0.3, 0.0, -0.6)
const KNEE_HINT_R := Vector3(0.6, 0.0, -0.1)
const ONE_HAND_YAW := PI / 6.0
const POLE_R := 0.025  # happybeach.gd POLE_R
const BONES := ["pelvis", "spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r", "neck_01", "Head"]
const CHEERS := ["Jee!", "Vielä!", "Ihana!", "Hyvä hyvä!", "Wuhuu!", "Happy Beach rakastaa sinua!", "Pyöri!", "Bravo!"]
const BOOS := ["Hups!", "Ote lipsuu!", "Varovasti!", "Hahaa!"]
const SINIKKA_CHEERS := ["Mene mene!", "Tuo on minun liike!", "Hyvä, kulta!"]
const STRIP_POSE := "solmu"
const PANTS_POSE := "housut"
const PANTS_OFF := 0.7  # housut irti tässä kohdassa liikettä (kädet polvissa)
const THROW_POSE := "heitto"
const STRINGI_MUSTA := Color(0.03, 0.028, 0.03)

var dancer: Node3D  # character.gd
var body: CharacterBody3D  # pelaajan hahmo (on_foot.gd); null, kun tanssija on pelkkä hahmo (Sinikka)
var interactive := false
var drunk := 0.0
var tips := 0.0
var stringi_color := STRINGI_MUSTA  # stringin sävy (Sinikalla punainen)
var happy: Node3D  # happybeach.gd: kuplat, valot ja lava
var pole_base := Vector3.ZERO  # tangon juuri lavan pinnalla (maailma)
var pole_h := 2.6
var face := Vector3(0, 0, -1)  # lavalta yleisöön (maailma, vaaka)
var land_pos := Vector3.ZERO  # heitetty yläosa putoaa tähän (maailma)
var title := "HAPPY BEACH · LAVA"

var _mover: Node3D
var _phase := "intro"  # intro, wait, move, slip, fall, end, done
var _pt := 0.0
var _t := 0.0
var _i := 0
var _lives := LIVES
var _mark := 0.5
var _mark_t := 0.0
var _hit := 0.0
var _theta := 0.0
var _place_from := Vector3.ZERO  # moverin paikka vaiheen alussa (siirtymä)
var _yaw_from := 0.0
var _top_off := false
var _pants_off := false
var _stringi: MeshInstance3D
var _prop: MeshInstance3D  # kädessä oleva tai lentävä vaatekappale
var _prop_t := -1.0  # lennon aika (s), -1 = kädessä
var _prop_from := Vector3.ZERO
var _landed: Array[MeshInstance3D] = []  # yleisöön heitetyt vaatteet lattialla
var _throws := 0
var _cur := {}  # tämän ruudun kohteet hahmon avaruudessa: lt, rt, lp, rp
var _from := {}
var _blend := 1.0
var _anim := ""
var _sr := Vector3.RIGHT
var _sh_l := Vector3.ZERO
var _sh_r := Vector3.ZERO
var _head := Vector3.ZERO
var _pel := Vector3.ZERO
var _chest := Vector3.ZERO
var _cam: Camera3D
var _cam_base := Transform3D()
var _prev_cam: Camera3D
var _shake := 0.0
var _bills: Array = []  # [solmu, mistä, mihin, t, kierto]
var _hud: CanvasLayer
var _hud_c: Control
var _say := ""
var _say_t := 0.0


func _f() -> Vector3:
	return Vector3(face.x, 0, face.z).normalized()


func _r() -> Vector3:
	return _f().cross(Vector3.UP).normalized()


## Lavan etuosan paikka: tangon edessä ja vähän sivussa, yleisöön päin.
func _front() -> Vector3:
	return pole_base + _f() * 0.6 - _r() * 0.3


static func _yaw_to(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


func _ready() -> void:
	_mover = body if body != null else dancer
	if body != null:
		body.crawl = self  # on_foot.gd ei animoi, asento tulee tästä (crawl_pose)
		body.velocity = Vector3.ZERO
	# Lepoasennon luut (hahmon avaruus) ennen ohituksia.
	var sl: Vector3 = dancer.bone_position("upperarm_l")
	var sr: Vector3 = dancer.bone_position("upperarm_r")
	_sr = Vector3(sr.x - sl.x, 0.0, sr.z - sl.z).normalized()
	_sh_l = sl
	_sh_r = sr
	_head = dancer.bone_position("Head")
	_pel = dancer.bone_position("pelvis")
	_chest = dancer.bone_position("spine_03")
	_theta = atan2(_f().z, _f().x) + 0.6
	_place_from = _mover.global_position
	_yaw_from = _mover.rotation.y
	_cur = _hips()
	_from = _cur.duplicate()
	_build_hud()
	_prev_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.fov = 55.0
	happy.add_child(_cam)
	_cam.current = true
	_frame_cam()
	happy.stage_show = true
	_tell("Valot syttyvät, ja juontaja huutaa: \"Lavalle... Äpätin oma tähti!\"" if interactive
		else "Valot syttyvät. Sinikka astuu lavalle tangon luo.")


## Kamera yleisön puolelle (tanko_game.gd): etäisyys haetaan niin, että tanko (lavalta kattoon) ja tanssija täyttävät
## ruudun: tangon latva yli 8 % ja juuri alle 76 % ruudun korkeudesta (unproject_position). Seinä rajaa etäisyyden.
func _frame_cam() -> void:
	var vp := get_viewport().get_visible_rect().size
	var look := pole_base + Vector3.UP * pole_h * 0.45 - _r() * 0.15
	var d := 1.5
	while d < 4.4:
		var pos := pole_base + _f() * d + _r() * d * 0.12 + Vector3.UP * (pole_h * 0.55)
		_cam.look_at_from_position(pos, look)
		var top := _cam.unproject_position(pole_base + Vector3.UP * pole_h).y / vp.y
		var bot := _cam.unproject_position(pole_base).y / vp.y
		if top > 0.08 and bot < 0.76:
			break
		d += 0.05
	_cam_base = _cam.global_transform


## on_foot.gd kutsuu tätä pelaajan hahmolle tavallisen animoinnin sijaan; asento asetetaan _process:ssa.
func crawl_pose(_b: CharacterBody3D, _delta: float) -> void:
	pass


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 5
	add_child(_hud)
	_hud_c = Control.new()
	_hud_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_c.mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	_hud_c.draw.connect(_draw_hud)
	_hud_c.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			press())
	_hud.add_child(_hud_c)


func _unhandled_input(event: InputEvent) -> void:
	if _phase == "done" or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: InputEventKey = event
	if k.keycode == KEY_ESCAPE or event.is_action_pressed("mount"):
		get_viewport().set_input_as_handled()
		finish("lopetti")
	elif interactive and (event.is_action_pressed("interact") or event.is_action_pressed("jump")):
		get_viewport().set_input_as_handled()
		press()


## Painallus (E / välilyönti / klikkaus; myös testit): merkki vihreällä aloittaa liikkeen, muuten ote lipsuu.
func press() -> void:
	if _phase != "wait":
		return
	var half: float = MOVES[_i].zone * 0.5
	var d := absf(_mark - 0.5)
	if d <= half:
		_hit = 1.0 - d / half
		var got := roundf((2.0 + 8.0 * _hit) * (1.0 + _i * 0.25))
		tips += got
		Sfx.play("whoosh", -6.0, randf_range(0.9, 1.1))
		Sfx.play("win_small" if _hit > 0.6 else "coin", -8.0)
		_tell("%s! %s +%d €" % [MOVES[_i].nimi, CHEERS.pick_random(), got])
		_cheer_only(CHEERS.pick_random())
		for k in 1 + int(_hit * 3.0) + _i / 3:
			_throw_bill()
		_clap_t = 1.6 + _hit
		_start_move()
	else:
		_slip()


func _start_move() -> void:
	_set_phase("move")
	if MOVES[_i].get("pose", "") in [STRIP_POSE, PANTS_POSE]:
		Sfx.play("cloth", -6.0)


func _slip() -> void:
	_lives -= 1
	_shake = 0.6
	Sfx.play("grunt", -4.0)
	if _lives > 0:
		_set_phase("slip")
		_play("Hit_Chest", 0.1)
		_tell("%s Ote lipsuu (%d jäljellä)." % [BOOS.pick_random(), _lives])
		_cheer_only(BOOS.pick_random())
	else:
		_set_phase("fall")
		dancer.clear_ik()
		_play("Death01", 0.15)
		Sfx.play("body_fall", -2.0)
		Sfx.play("lose", -8.0)
		_tell("Ote petti! Tömähdys lavalle, ja yleisö ulvoo.")


func _set_phase(p: String) -> void:
	_phase = p
	_pt = 0.0
	_from = _cur.duplicate()
	_blend = 0.0
	_place_from = _mover.global_position
	_yaw_from = _mover.rotation.y


func _play(anim: String, blend := 0.25) -> void:
	if _anim != anim:
		_anim = anim
		dancer.play(anim, blend)


func _process(delta: float) -> void:
	if _phase == "done" or not is_instance_valid(dancer):
		return
	_t += delta
	_pt += delta
	_blend = minf(1.0, _blend + delta / BLEND_T)
	_say_t -= delta
	_shake = maxf(0.0, _shake - delta * 2.5)
	var speed := 1.1 + _i * 0.12 + drunk * 0.4
	_mark_t += delta
	_mark = clampf(absf(fmod(_mark_t * speed, 2.0) - 1.0) + sin(_mark_t * 6.3) * 0.07 * drunk, 0.0, 1.0)
	match _phase:
		"intro":
			if _pt >= INTRO_T:
				if interactive:
					_set_phase("wait")
				else:
					_start_move()
		"slip":
			if _pt >= SLIP_T:
				_set_phase("wait")
		"fall":
			if _pt >= FALL_T:
				finish("horjui")
				return
		"move":
			var mv: Dictionary = MOVES[_i]
			if mv.get("pose", "") == THROW_POSE and _prop != null and _prop_t < 0.0 and _pt >= RELEASE * MOVE_T:
				_release_prop()
			if mv.get("pose", "") == PANTS_POSE and not _pants_off and _pt >= PANTS_OFF * MOVE_T:
				_take_pants()
			if _pt >= MOVE_T:
				if mv.get("pose", "") == STRIP_POSE:
					_take_top()
				_i += 1
				if _i >= MOVES.size():
					_set_phase("end")
					Sfx.play("win", -4.0)
					_tell("Kumarrus! Yleisö taputtaa, ja lavalle sataa seteleitä.")
					_clap_t = END_T
					for n in 6:
						_throw_bill()
				elif interactive:
					_set_phase("wait")
				else:
					_start_move()
					if randf() < 0.55:
						_tell(CHEERS.pick_random())
						_cheer_only(CHEERS.pick_random())
					if randf() < 0.5:
						_throw_bill()
						_clap_t = 1.5
		"end":
			if _pt >= END_T:
				finish("valmis")
				return
	if _phase != "fall":
		_pose(delta)
	_update_prop(delta)
	_update_bills(delta)
	_cam.global_transform = _cam_base
	if _shake > 0.0:
		_cam.global_position += _cam_base.basis * Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.04
	_audience_look(delta)
	_hud_c.queue_redraw()


## Yleisö katsoo esitystä: seurue, baarimikko ja (pelaajan esityksessä) Sinikka kääntävät kaulan ja pään tanssijaan
## päin (pystyakselin ympäri, enintään LOOK_MAX), pehmeästi; lopussa (finish) takaisin.
const LOOK_MAX := 1.3
var _look := {}  # katsoja -> nykyinen kulma


func _watchers() -> Array:
	var out: Array = []
	if happy == null:
		return out
	out.append_array(happy._seurue)
	if happy._bartender != null:
		out.append(happy._bartender)
	if happy.sinikka != null and happy.sinikka != dancer:
		out.append(happy.sinikka)
	return out


## Taputus: istuva seurue taputtaa onnistuneen liikkeen jälkeen _clap_t sekuntia (kädet rinnan edessä yhteen ja
## erilleen n. 3 kertaa sekunnissa, käsien IK hahmon avaruudessa). Muut katsovat vain.
var _clap_t := 0.0


func _clap(w: Node3D, on: bool) -> void:
	if not on:
		w._ik.erase("arm_l")
		w._ik.erase("arm_r")
		return
	var ch: Vector3 = w.get_meta("clap_chest") if w.has_meta("clap_chest") else w.bone_position("spine_03")
	w.set_meta("clap_chest", ch)
	var gap := 0.03 + 0.09 * absf(sin(_t * PI * 3.2))
	var c := ch + Vector3(0, 0.08, -0.32)
	var lt := c + Vector3(-gap, 0, 0)
	var rt := c + Vector3(gap, 0, 0)
	w.set_ik("arm_l", "upperarm_l", "lowerarm_l", "hand_l", lt, lt + Vector3(-0.4, -0.3, 0.1))
	w.set_ik("arm_r", "upperarm_r", "lowerarm_r", "hand_r", rt, rt + Vector3(0.4, -0.3, 0.1))


func _audience_look(delta: float) -> void:
	var target := dancer.global_position + Vector3.UP * 1.2
	_clap_t = maxf(0.0, _clap_t - delta)
	for w: Node3D in happy._seurue if happy != null else []:
		if is_instance_valid(w):
			_clap(w, _clap_t > 0.0)
	for w: Node3D in _watchers():
		if not is_instance_valid(w):
			continue
		var d := w.to_local(target)  # hahmon avaruus: eteen -Z
		var want := clampf(atan2(-d.x, -d.z), -LOOK_MAX, LOOK_MAX)
		var cur: float = _look.get(w, 0.0)
		cur = move_toward(cur, want, delta * 2.0)
		_look[w] = cur
		w.set_override("neck_01", Vector3.UP, cur * 0.45)
		w.set_override("Head", Vector3.UP, cur * 0.55)


func _audience_reset() -> void:
	for w: Node3D in happy._seurue if happy != null else []:
		if is_instance_valid(w):
			_clap(w, false)
	for w: Node3D in _look:
		if is_instance_valid(w):
			w.set_override("neck_01", Vector3.UP, 0.0)
			w.set_override("Head", Vector3.UP, 0.0)
	_look.clear()


func _tell(t: String) -> void:
	_say = t
	_say_t = 2.6


## Yleisön huuto kuplana: pöytäseurue tai (pelaajan esityksessä) välillä Sinikka.
func _cheer_only(t: String) -> void:
	if happy == null:
		return
	var who: Node3D = null
	if interactive and happy.sinikka != null and randf() < 0.4:
		who = happy.sinikka
		t = SINIKKA_CHEERS.pick_random()
	elif not happy._seurue.is_empty():
		who = happy._seurue.pick_random()
	if who != null and who != dancer:
		happy.say(who, t, 2.2)


# --- Paikka ja koreografia ------------------------------------------------------------------------------------

## Liikkeen tai odotuksen asento: moverin paikka ja suunta, hahmon korkeus, luiden ohitukset ja IK.
func _pose(delta: float) -> void:
	var u := clampf(_pt / MOVE_T, 0.0, 1.0)
	var mv: Dictionary = MOVES[mini(_i, MOVES.size() - 1)]
	var on_pole := false
	var pose := ""
	var h := 0.0
	var pole_mv: Dictionary = MOVES[0]
	match _phase:
		"move":
			if mv.kind == "tanko":
				on_pole = true
				pole_mv = mv
				h = lerpf(mv.h[0], mv.h[1], u)
				_theta += delta * float(mv.spin)
			else:
				pose = mv.pose
		"end":
			pose = "loppu"
			u = 1.0
		_:
			# Odotus: edellisen tankoliikkeen jälkeen kävellään hitaasti tangon ympäri, muuten seistään edessä lanteet
			# keinuen (yläosa kädessä, jos se on riisuttu mutta heittämättä).
			var prev: Dictionary = MOVES[_i - 1] if _i > 0 else MOVES[0]
			if prev.kind == "tanko" and _phase != "slip":
				on_pole = true
				_theta += delta * 0.7
	# Mover paikalleen: tangon ympärillä kulmassa _theta tai lavan etuosassa; siirtymä MOVE_IN:n aikana.
	var want_pos: Vector3
	var want_yaw: float
	var radial := Vector3(cos(_theta), 0, sin(_theta))
	if on_pole:
		var hands: int = pole_mv.hands
		want_pos = pole_base + radial * float(pole_mv.r)
		if hands == 1:
			want_yaw = _yaw_to(Vector3(-sin(_theta), 0, cos(_theta))) - ONE_HAND_YAW
		else:
			want_yaw = _yaw_to(-radial)
		if _phase != "slip":
			_play(String(pole_mv.anim))
	else:
		want_pos = _front()
		want_yaw = _yaw_to(_f())
		if _phase != "slip":
			_play("Idle")
	var mi := smoothstep(0.0, 1.0, minf(1.0, _pt / MOVE_IN))
	var pos := _place_from.lerp(want_pos, mi)
	if body == null:
		_mover.global_position = Vector3(pos.x, pole_base.y + h, pos.z)
	else:
		_mover.global_position = Vector3(pos.x, pole_base.y + 0.02, pos.z)
		body.velocity = Vector3.ZERO
		dancer.position.y = h
	_mover.rotation.y = lerp_angle(_yaw_from, want_yaw, mi)
	# Kohteet.
	var tg: Dictionary
	var k_hip := 0.45
	var shimmy := 0.0
	var roll := 0.0
	var back_arch := 0.0
	var bend := 0.0  # kumarrus eteen (rad, selkä)
	var legs := false
	if on_pole:
		tg = _pole_targets(pole_mv, h, radial)
		legs = int(pole_mv.hands) == 2 and h > 0.2
		k_hip = 0.25 if int(pole_mv.hands) == 2 else 0.0
	else:
		match pose:
			"lanteet":
				k_hip = 1.0
				tg = _hips()
			"hiukset":
				k_hip = 0.8
				var up := smoothstep(0.05, 0.35, u) * (1.0 - smoothstep(0.85, 1.0, u))
				tg = _lerp_t(_hips(), _behind_head(), up)
				roll = 0.22 * sin(_t * 3.0) * up
			"solmu":
				k_hip = 0.35
				var reach := smoothstep(0.1, 0.4, u)
				back_arch = 0.12 * reach
				var knot := _knot()
				var fid := Vector3(0.0, 0.015 * sin(_t * 9.0), 0.0) * smoothstep(0.4, 0.5, u)
				knot.lt += fid
				knot.rt -= fid
				tg = _lerp_t(_hips(), knot, reach)
				if u >= 0.78:
					tg = _lerp_t(knot, _hold_top(), smoothstep(0.78, 1.0, u))
			"housut":
				# Peukalot vyötärölle, housut alas kumartuen polviin asti (PANTS_OFF), sitten ylös housut kädessä.
				k_hip = 0.2
				var grab := smoothstep(0.0, 0.2, u)
				var down := smoothstep(0.2, PANTS_OFF, u) * (1.0 - smoothstep(PANTS_OFF + 0.05, 1.0, u))
				bend = 0.75 * down
				var wb := _waistband(down)
				tg = _lerp_t(_hips(), wb, grab)
				if u >= PANTS_OFF:
					tg = _lerp_t(wb, _hold_top(), smoothstep(PANTS_OFF, 1.0, u))
			"heitto":
				k_hip = 0.5
				var hp := _hips()
				var swing := _swing(u)
				tg = {"lt": hp.lt, "lp": hp.lp, "rt": swing[0], "rp": swing[1]}
			"shimmy":
				k_hip = 0.4
				shimmy = smoothstep(0.05, 0.25, u) * (1.0 - smoothstep(0.85, 1.0, u))
				tg = _hips()
			"loppu":
				k_hip = 0.25
				var v := smoothstep(0.05, 0.4, u)
				tg = _lerp_t(_hips(), _arms_up(), v)
				roll = 0.12 * v
			_:
				tg = _rest_targets()
	if _phase == "slip":
		var w := sin(clampf(_pt / SLIP_T, 0.0, 1.0) * PI)
		roll = 0.35 * w * sin(_pt * 14.0)
		back_arch = -0.2 * w
		k_hip = 0.0
	var e := smoothstep(0.0, 1.0, _blend)
	for key: String in ["lt", "rt", "lp", "rp"]:
		_cur[key] = (_from.get(key, tg[key]) as Vector3).lerp(tg[key], e)
	var F := Vector3(0, 0, -1)
	var U := Vector3.UP
	# Lantio kahdeksikkoa ja yläkroppa vastaan (Normipäivä-Vaalan tanssiliike.gd).
	var w2 := TAU / HIP_T
	var hx := sin(_t * w2)
	var hz := sin(_t * w2 * 2.0)
	var pv := (F * 0.12 * hx + _sr * 0.06 * hz)
	dancer.set_override("pelvis", pv.normalized() if pv.length() > 1e-5 else U, (0.14 * absf(hx) + 0.03) * k_hip)
	# Kumarrus eteen (+X:n ympäri negatiivinen kulma kallistaa yläkroppaa -Z:aan) yhdistetään sivukallistukseen.
	_ov("spine_01", Quaternion(F, -0.08 * hx * k_hip + roll) * Quaternion(Vector3.RIGHT, -bend * 0.6))
	_ov("spine_02", Quaternion(U, 0.18 * sin(_t * w2 * 0.5) * k_hip) * Quaternion(Vector3.RIGHT, -bend * 0.4))
	dancer.set_override("spine_03", Vector3.RIGHT, back_arch)
	var ws := TAU * 3.2
	dancer.set_override("clavicle_l", F, 0.09 * shimmy * sin(_t * ws))
	dancer.set_override("clavicle_r", F, -0.09 * shimmy * sin(_t * ws))
	if shimmy > 0.0:
		dancer.set_override("spine_03", U, 0.1 * shimmy * sin(_t * ws))
	dancer.set_override("Head", F, roll * 0.8)
	dancer.set_ik("arm_l", "upperarm_l", "lowerarm_l", "hand_l", _cur.lt, _cur.lp)
	dancer.set_ik("arm_r", "upperarm_r", "lowerarm_r", "hand_r", _cur.rt, _cur.rp)
	if legs:
		_scissor_legs(h, radial)
	else:
		dancer._ik.erase("leg_r")
		dancer._ik.erase("leg_l")


## Luun ohitus kiertona (akseli ja kulma character.gd:n set_overridelle).
func _ov(bone: String, q: Quaternion) -> void:
	var ang := q.get_angle()
	dancer.set_override(bone, q.get_axis().normalized() if ang > 1e-5 else Vector3.UP, ang)


## Kädet housujen vyötäröllä lantion sivuilla; down 0..1 liu'uttaa ne reisiä pitkin polviin (kumartuen).
func _waistband(down: float) -> Dictionary:
	var F := Vector3(0, 0, -1)
	var U := Vector3.UP
	var drop := U * (-0.5 * down) + F * (0.18 * down)
	var lt := _pel - _sr * 0.17 + U * 0.02 + drop
	var rt := _pel + _sr * 0.17 + U * 0.02 + drop
	return {"lt": lt, "rt": rt, "lp": lt - _sr * 0.4 - F * 0.2 + U * 0.25, "rp": rt + _sr * 0.4 - F * 0.2 + U * 0.25}


## Maailman piste hahmon avaruuteen (IK-kohteet).
func _ch(p: Vector3) -> Vector3:
	return dancer.to_local(p)


## Kädet tankoon (tanko_game.gd _place): kahden käden ote kasvot tankoon, yhden käden otteessa oikea käsi tangossa ja
## vasen ojennettuna sivulle.
func _pole_targets(mv: Dictionary, h: float, radial: Vector3) -> Dictionary:
	var hands: int = mv.hands
	var side_r := _mover.global_transform.basis.x.normalized()
	var to_me := radial * (POLE_R + 0.03)
	var hh := (HAND_H if hands == 2 else 1.62) + h
	var hr := pole_base + Vector3.UP * hh + to_me
	var out := {}
	if hands == 2:
		var hl := pole_base + Vector3.UP * (hh - HAND_GAP) + to_me
		out.rt = _ch(hr)
		out.rp = _ch(hr + ELBOW_HINT.x * side_r + ELBOW_HINT.y * Vector3.UP + ELBOW_HINT.z * radial)
		out.lt = _ch(hl)
		out.lp = _ch(hl - ELBOW_HINT.x * side_r + ELBOW_HINT.y * Vector3.UP + ELBOW_HINT.z * radial)
	else:
		var back := _mover.global_transform.basis.z.normalized()
		out.rt = _ch(hr)
		out.rp = _ch(hr + back * 0.5)
		var me := Vector3(_mover.global_position.x, pole_base.y, _mover.global_position.z)
		out.lt = _ch(me + radial * 0.05 + Vector3.UP * (h + 0.9) - side_r * 0.35)
		out.lp = _ch(me + Vector3.UP * (h + 1.0) - side_r * 0.8)
	return out


## Ilmassa jalat saksiotteeseen tangon ympäri: oikea jalkaterä tangon oikealla puolella ylempänä, vasen vasemmalla
## alempana, polvet ulos ja eteen (tanko_game.gd).
func _scissor_legs(h: float, radial: Vector3) -> void:
	var side_r := _mover.global_transform.basis.x.normalized()
	for sd: float in [1.0, -1.0]:
		var lr := "_r" if sd > 0.0 else "_l"
		var foot := pole_base + Vector3.UP * (h + (0.42 if sd > 0.0 else 0.22)) + side_r * sd * (POLE_R + 0.06) + radial * 0.04
		var kh := KNEE_HINT_R if sd > 0.0 else KNEE_HINT_L
		var knee := foot + kh.x * side_r * sd + kh.y * Vector3.UP + kh.z * radial
		dancer.set_ik("leg" + lr, "thigh" + lr, "calf" + lr, "foot" + lr, _ch(foot), _ch(knee))


static func _lerp_t(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var out := {}
	for key: String in ["lt", "rt", "lp", "rp"]:
		out[key] = (a[key] as Vector3).lerp(b[key], w)
	return out


## Odotusasento edessä: kädet lanteilla; riisumisen jälkeen ennen heittoa oikea käsi pitää yläosaa sivulla.
func _rest_targets() -> Dictionary:
	var h := _hips()
	if _prop != null and _prop_t < 0.0:
		var ht := _hold_top()
		h.rt = ht.rt
		h.rp = ht.rp
	return h


func _hips() -> Dictionary:
	var F := Vector3(0, 0, -1)
	var U := Vector3.UP
	var lt := _pel - _sr * 0.19 + U * 0.05 + F * 0.03
	var rt := _pel + _sr * 0.19 + U * 0.05 + F * 0.03
	return {"lt": lt, "rt": rt, "lp": lt - _sr * 0.4 - F * 0.35 + U * 0.15, "rp": rt + _sr * 0.4 - F * 0.35 + U * 0.15}


func _behind_head() -> Dictionary:
	var F := Vector3(0, 0, -1)
	var U := Vector3.UP
	var lt := _head - _sr * 0.07 + U * 0.1 - F * 0.1
	var rt := _head + _sr * 0.07 + U * 0.1 - F * 0.1
	return {"lt": lt, "rt": rt, "lp": lt - _sr * 0.5 + U * 0.05 + F * 0.1, "rp": rt + _sr * 0.5 + U * 0.05 + F * 0.1}


func _arms_up() -> Dictionary:
	var F := Vector3(0, 0, -1)
	var U := Vector3.UP
	var lt := _sh_l - _sr * 0.28 + U * 0.6 + F * 0.05
	var rt := _sh_r + _sr * 0.28 + U * 0.6 + F * 0.05
	return {"lt": lt, "rt": rt, "lp": lt - _sr * 0.4 - U * 0.2, "rp": rt + _sr * 0.4 - U * 0.2}


## Kädet selän takana yläosan solmulla (rinnan korkeudella), kyynärpäät sivuille ja taakse.
func _knot() -> Dictionary:
	var F := Vector3(0, 0, -1)
	var U := Vector3.UP
	var c := _chest - F * 0.16 - U * 0.04
	var lt := c - _sr * 0.04
	var rt := c + _sr * 0.04
	return {"lt": lt, "rt": rt, "lp": lt - _sr * 0.5 - F * 0.1 - U * 0.1, "rp": rt + _sr * 0.5 - F * 0.1 - U * 0.1}


## Oikea käsi pitää riisuttua yläosaa sivulla edessä.
func _hold_top() -> Dictionary:
	var F := Vector3(0, 0, -1)
	var U := Vector3.UP
	var h := _hips()
	var rt := _sh_r + _sr * 0.32 + F * 0.22 - U * 0.25
	return {"lt": h.lt, "lp": h.lp, "rt": rt, "rp": rt + _sr * 0.4 - U * 0.3 - F * 0.1}


## Heitto: käsi pään yli, yläosa pyörii ympyrää ja lähtee RELEASE:ssa yleisöön; käsi seuraa eteen ja palaa lanteelle.
func _swing(u: float) -> Array:
	var F := Vector3(0, 0, -1)
	var U := Vector3.UP
	var hold: Dictionary = _hold_top()
	var c := _head + U * 0.3 + _sr * 0.1
	var a := _t * TAU * 1.6
	var circ := c + (F * cos(a) + _sr * sin(a)) * 0.12
	var follow := _sh_r + F * 0.5 + U * 0.12 + _sr * 0.1
	var hips: Dictionary = _hips()
	var rt: Vector3
	if u < 0.15:
		rt = (hold.rt as Vector3).lerp(circ, smoothstep(0.0, 0.15, u))
	elif u < RELEASE:
		rt = circ
	elif u < 0.85:
		rt = circ.lerp(follow, smoothstep(RELEASE, 0.85, u))
	else:
		rt = follow.lerp(hips.rt, smoothstep(0.85, 1.0, u))
	var rp := rt + _sr * 0.45 - U * 0.15
	if u >= 0.85:
		rp = rp.lerp(hips.rp, smoothstep(0.85, 1.0, u))
	return [rt, rp]


# --- Yläosa ja setelit ------------------------------------------------------------------------------------------

func _take_top() -> void:
	if _top_off:
		return
	_top_off = true
	var had: bool = dancer.top_mi != null and dancer.top_mi.visible
	var col := Character.cloth_color(dancer.top_mi, Color(0.9, 0.1, 0.15))
	var cloth := _bake_cloth(dancer.top_mi) if had else null
	dancer.set_top_visible(false)
	if had:
		_hold_prop(Vector3(0.26, 0.09, 0.025), col, cloth)


## Housut pois: housut piiloon, stringi näkyviin (stringi.gd; miehillä pussi) ja housut käteen.
func _take_pants() -> void:
	if _pants_off:
		return
	_pants_off = true
	var had: bool = dancer.pants_mi != null and dancer.pants_mi.visible
	var col := Character.cloth_color(dancer.pants_mi, Color(0.2, 0.25, 0.4))
	var cloth := _bake_cloth(dancer.pants_mi) if had else null
	if had:
		_stringi = Stringi.pue(dancer, stringi_color, not String(dancer.get("_mpfb_kind")).begins_with("f"))
	dancer.set_pants_visible(false)
	if had:
		_hold_prop(Vector3(0.3, 0.22, 0.04), col, cloth)
		_tell("Housut alas! Stringi jää.")


## Vaatekappale oikeaan käteen (laatikko vaatteen värissä).
## Vaatteen oma verkko jäädytettynä nykyiseen asentoon (bake_mesh_from_current_skeleton_pose) ja materiaali; null, jos
## jäädytys ei onnistu (silloin laatikko).
func _bake_cloth(src: MeshInstance3D) -> MeshInstance3D:
	if src == null:
		return null
	var baked := src.bake_mesh_from_current_skeleton_pose()
	if baked == null or baked.get_surface_count() == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = baked
	mi.material_override = src.material_override
	return mi


## Vaatekappale oikeaan käteen: vaatteen oma (jäädytetty) verkko rypistettynä myttyyn (keskitetty, pienennetty ja
## litistetty), tai laatikko vaatteen värissä, jos verkkoa ei ole.
func _hold_prop(size: Vector3, col: Color, cloth: MeshInstance3D = null) -> void:
	_prop = MeshInstance3D.new()
	if cloth != null:
		var aabb := cloth.mesh.get_aabb()
		cloth.position = -aabb.get_center()
		var holder := MeshInstance3D.new()  # _prop on MeshInstance3D: tyhjä verkko, vaate lapsena
		holder.add_child(cloth)
		_prop = holder
		var k := maxf(size.x, size.y) / maxf(aabb.size.x, aabb.size.y) * 1.6
		_prop.scale = Vector3(k, k * 0.8, k * 0.6)
	else:
		var m := BoxMesh.new()
		m.size = size
		_prop.mesh = m
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = 0.6
		_prop.material_override = mat
	happy.add_child(_prop)
	_prop_t = -1.0
	_update_prop(0.0)


func _release_prop() -> void:
	_prop_t = 0.0
	_prop_from = _prop.global_position
	_throws += 1
	Sfx.play("whoosh", -6.0, 0.9)
	_cheer_only("Tänne päin!")
	_tell("Yläosa lentää yleisöön!" if _throws == 1 and not _pants_off else "Housut lentävät yleisöön!")


## Kädessä: seuraa oikeaa kättä ja pyörii; heitetty lentää kaarena yleisöön (land_pos, toinen vähän sivuun) ja jää sinne.
func _update_prop(delta: float) -> void:
	if _prop == null:
		return
	if _prop_t < 0.0:
		_prop.global_position = dancer.to_global(dancer.bone_position("hand_r"))
		_prop.rotation.y += delta * 9.0
		return
	_prop_t = minf(FLY_T, _prop_t + delta)
	var s := _prop_t / FLY_T
	var to := land_pos + _r() * 0.45 * (_throws - 1)
	var p := _prop_from.lerp(to, s)
	p.y += 0.6 * 4.0 * s * (1.0 - s)
	_prop.global_position = p
	_prop.rotation += Vector3(7.0, 5.0, 3.0) * delta * (1.0 - s)
	if _prop_t >= FLY_T:
		_landed.append(_prop)
		_prop = null


## Seteli lentää yleisöstä kaarena lavalle tangon juurelle (eurosetelit: 5, 10 ja 20).
func _throw_bill() -> void:
	var col: Color = [Color(0.7, 0.66, 0.6), Color(0.85, 0.5, 0.45), Color(0.45, 0.6, 0.85)].pick_random()
	var bill := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.004, 0.07)
	bill.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col * 0.25
	bill.material_override = m
	happy.add_child(bill)
	var from := pole_base + _f() * randf_range(2.4, 3.4) + _r() * randf_range(-1.5, 1.5) + Vector3.UP * 0.9
	var a := randf() * TAU
	var to := pole_base + Vector3(cos(a), 0, sin(a)) * randf_range(0.3, 0.9) + Vector3.UP * 0.006
	bill.global_position = from
	_bills.append([bill, from, to, 0.0, randf_range(-6.0, 6.0)])


func _update_bills(delta: float) -> void:
	for b in _bills:
		b[3] = minf(1.0, b[3] + delta * 1.4)
		var n: Node3D = b[0]
		var q: float = b[3]
		n.global_position = (b[1] as Vector3).lerp(b[2], q) + Vector3.UP * sin(q * PI) * 0.8
		n.rotation = Vector3(0, b[4] * q, (1.0 - q) * b[4] * 0.5)


# --- Ruutu ------------------------------------------------------------------------------------------------------

## Otsikkopalkki (liike, setelit, ote), kerronta ja rytmipalkki tahtiviivoineen (tanko_game.gd _draw_hud).
func _draw_hud() -> void:
	var ci := _hud_c
	var s := ci.size
	var font := ThemeDB.fallback_font
	var nm: String = MOVES[mini(_i, MOVES.size() - 1)].nimi
	var head := "%s · liike %d/%d: %s" % [title, mini(_i + 1, MOVES.size()), MOVES.size(), nm]
	if interactive:
		head += " · setelit %d € · ote %d/%d" % [roundi(tips), maxi(_lives, 0), LIVES]
	var w1 := maxf(660.0, font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 40.0)
	var x1 := (s.x - w1) / 2.0
	MG.box(ci, Rect2(x1, 14, w1, 44), Color(0.1, 0.03, 0.07, 0.85), 8, 0, Color(1.0, 0.3, 0.5), 2)
	ci.draw_string(font, Vector2(x1, 44), head, HORIZONTAL_ALIGNMENT_CENTER, w1, 18, Color(1, 0.93, 0.95))
	if _phase == "wait":
		var w := 460.0
		var r := Rect2((s.x - w) / 2.0, s.y - 140, w, 22)
		MG.box(ci, r.grow(6), Color(0.08, 0.04, 0.06, 0.85), 8)
		ci.draw_rect(r, Color(0.35, 0.1, 0.18))
		var zw: float = MOVES[_i].zone * w
		ci.draw_rect(Rect2(r.position.x + (w - zw) / 2.0, r.position.y, zw, r.size.y), Color(0.3, 0.85, 0.4))
		for bt in 9:  # tahtiviivat
			var bx := r.position.x + w * bt / 8.0
			ci.draw_line(Vector2(bx, r.position.y), Vector2(bx, r.end.y), Color(1, 1, 1, 0.15), 1.0)
		var mx := r.position.x + _mark * w
		ci.draw_rect(Rect2(mx - 4, r.position.y - 8, 8, r.size.y + 16), Color(1, 1, 1))
		ci.draw_string(font, Vector2(r.position.x - 60, r.position.y - 14),
			"RYTMI: seuraava liike %s · E / välilyönti / klikkaus" % MOVES[_i].nimi, HORIZONTAL_ALIGNMENT_CENTER, w + 120, 16,
			Color(1, 0.93, 0.95))
	if _say_t > 0.0:
		var w2 := clampf(font.get_string_size(_say, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 48.0, 620.0, s.x - 40.0)
		MG.box(ci, Rect2((s.x - w2) / 2.0, 72, w2, 46), Color(0.98, 0.93, 0.9, 0.95), 10, 4, Color(0.45, 0.1, 0.2), 2)
		ci.draw_string(font, Vector2((s.x - w2) / 2.0, 102), _say, HORIZONTAL_ALIGNMENT_CENTER, w2, 19, Color(0.25, 0.06, 0.12))


## Loppu: asento, kamera, valot ja yläosa takaisin, setelit pois; finished-signaali (kesken lopettaessa setelit puoliksi).
func finish(result: String) -> void:
	if _phase == "done":
		return
	_phase = "done"
	if is_instance_valid(dancer):
		for b: String in BONES:
			dancer.set_override(b, Vector3.UP, 0.0)
		dancer.clear_ik()
		dancer.set_top_visible(true)
		dancer.set_pants_visible(true)
		Stringi.riisu(dancer, _stringi)
		if body != null:
			dancer.position.y = 0.0
		dancer.play("Idle", 0.3)
	if body != null and body.crawl == self:
		body.crawl = null
	if happy != null:
		happy.stage_show = false
		_audience_reset()
	if is_instance_valid(_prop):
		_prop.queue_free()
	for n in _landed:
		if is_instance_valid(n):
			n.queue_free()
	for b in _bills:
		if is_instance_valid(b[0]):
			(b[0] as Node).queue_free()
	if is_instance_valid(_prev_cam):
		_prev_cam.current = true
	if is_instance_valid(_cam):
		_cam.queue_free()
	finished.emit(tips if result != "lopetti" else snappedf(tips * 0.5, 1.0), result)
	queue_free()
