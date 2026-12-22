extends Node
## Striptease Happy Beachin lavalla (baari.gd tilat "esitys" ja "show", lava happybeach.gd:ssä). Tanssija esittää
## koreografian (MOVES) lavalla yleisöön päin: lanteiden keinunta, hiusten heilautus, kierähdys, yläosan avaus selän
## takaa, yläosan pyöritys pään yllä ja heitto yleisöön, hartioiden shimmy ja loppuposeeraus. Alaosa jää aina päälle.
## Liikkeet ovat Idle-animaation päällä luiden ohituksina ja käsien IK:na (lantion kahdeksikko kuten Normipäivä-Vaalan
## tanssiliike.gd / kaarmetanssi.gd); kohteiden välillä sulautetaan BLEND_T:n ajan.
## - Sinikan esitys (interactive = false): liikkeet peräkkäin itsestään, seurue kannustaa.
## - Pelaajan esitys (interactive = true): ennen jokaista liikettä rytmipalkki; E tai välilyönti, kun merkki on
##   vihreällä, niin liike onnistuu ja yleisö heittää seteleitä (tips, euroa). Ohi: horjahdus; LIVES horjahdusta
##   lopettaa esityksen. Humala heiluttaa merkkiä.
## F tai Esc lopettaa kesken. finished(tips, result): result "valmis", "horjui" tai "lopetti".
## Hahmon avaruus (character.gd): eteen -Z, sr = oikea sivu olkapäiden mukaan.

signal finished(tips: float, result: String)

const Ui := preload("res://scripts/ui.gd")

const MOVES := [
	{"nimi": "Lanteiden keinunta", "zone": 0.26},
	{"nimi": "Hiusten heilautus", "zone": 0.23},
	{"nimi": "Kierähdys", "zone": 0.21},
	{"nimi": "Yläosa auki", "zone": 0.19},
	{"nimi": "Yläosan heitto", "zone": 0.17},
	{"nimi": "Shimmy", "zone": 0.15},
	{"nimi": "Loppuposeeraus", "zone": 0.13},
]
const STRIP_I := 3  # liike, jonka lopussa yläosa irtoaa
const THROW_I := 4  # liike, jossa yläosa heitetään
const MOVE_T := 3.4
const BLEND_T := 0.45
const INTRO_T := 1.2
const END_T := 2.2
const SLIP_T := 1.0
const LIVES := 3
const HIP_T := 3.2  # s lantion kahdeksikko
const RELEASE := 0.72  # heiton irrotus liikkeen osuutena
const FLY_T := 0.8
const BONES := ["pelvis", "spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r", "neck_01", "Head"]
const CHEERS := ["Jee!", "Vielä!", "Ihana!", "Hyvä hyvä!", "Wuhuu!", "Happy Beach rakastaa sinua!"]
const BOOS := ["Hups!", "Melkein!", "Varovasti!", "Hahaa!"]
const SINIKKA_CHEERS := ["Mene mene!", "Tuo on minun liike!", "Hyvä, kulta!"]

var dancer: Node3D  # character.gd
var body: CharacterBody3D  # pelaajan hahmo (on_foot.gd); null, kun tanssija on pelkkä hahmo (Sinikka)
var interactive := false
var drunk := 0.0
var tips := 0.0
var top_color := Color(0.9, 0.1, 0.15)
var happy: Node3D  # happybeach.gd: kuplat ja yleisön paikka
var cam_pos := Vector3.ZERO  # yleisön kamera (maailma)
var land_pos := Vector3.ZERO  # heitetty yläosa putoaa tähän (maailma)

var _phase := "intro"  # intro, wait, move, slip, fail, end, done
var _pt := 0.0
var _t := 0.0
var _i := 0
var _lives := LIVES
var _mark := 0.5
var _mark_t := 0.0
var _yaw0 := 0.0
var _top_off := false
var _prop: MeshInstance3D
var _prop_t := -1.0  # lennon aika (s), -1 = kädessä tai ei heitetty
var _prop_from := Vector3.ZERO
var _cur := {}  # tämän ruudun kohteet: lt, rt, lp, rp
var _from := {}
var _blend := 1.0
var _sr := Vector3.RIGHT
var _sh_l := Vector3.ZERO
var _sh_r := Vector3.ZERO
var _head := Vector3.ZERO
var _pel := Vector3.ZERO
var _chest := Vector3.ZERO
var _cam: Camera3D
var _prev_cam: Camera3D
var _hud: CanvasLayer
var _label: Label
var _meter: Ui.Meter
var _say := ""
var _say_t := 0.0


func _ready() -> void:
	_yaw0 = dancer.rotation.y
	var sl: Vector3 = dancer.bone_position("upperarm_l")
	var sr: Vector3 = dancer.bone_position("upperarm_r")
	_sr = Vector3(sr.x - sl.x, 0.0, sr.z - sl.z).normalized()
	_sh_l = sl
	_sh_r = sr
	_head = dancer.bone_position("Head")
	_pel = dancer.bone_position("pelvis")
	_chest = dancer.bone_position("spine_03")
	if body != null:
		body.crawl = self  # on_foot.gd ei animoi, asento tulee tästä (crawl_pose)
		body.velocity = Vector3.ZERO
	dancer.play("Idle", 0.3)
	_cur = _rest_targets()
	_from = _cur.duplicate()
	_build_hud()
	_prev_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.fov = 50.0
	happy.add_child(_cam)
	_cam.global_position = cam_pos
	_cam.look_at(dancer.to_global(_chest), Vector3.UP)
	_cam.current = true
	_tell("Valot syttyvät lavalla..." if interactive else "Sinikka astuu lavalle. Yleisö hiljenee.")


## on_foot.gd kutsuu tätä pelaajan hahmolle tavallisen animoinnin sijaan; asento asetetaan _process:ssa.
func crawl_pose(_b: CharacterBody3D, _delta: float) -> void:
	pass


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 5
	add_child(_hud)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.position = Vector2(-300, -230)
	box.custom_minimum_size = Vector2(600, 0)
	_hud.add_child(box)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	box.add_child(_label)
	_meter = Ui.Meter.new()
	_meter.custom_minimum_size = Vector2(600, 28)
	_meter.visible = false
	box.add_child(_meter)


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


## Painallus (E / välilyönti; myös testit): rytmipalkin merkki vihreällä aloittaa liikkeen, muuten horjahdus.
func press() -> void:
	if _phase != "wait":
		return
	var half: float = MOVES[_i].zone * 0.5
	var d := absf(_mark - 0.5)
	if d <= half:
		var q := 1.0 - d / half
		var got := roundf((2.0 + 8.0 * q) * (1.0 + _i * 0.3))
		tips += got
		Sfx.play("coin", -6.0)
		_cheer("%s +%d €" % [CHEERS.pick_random(), got])
		_start_move()
	else:
		_lives -= 1
		Sfx.play("grunt", -8.0)
		_cheer(BOOS.pick_random())
		_set_phase("slip")


func _start_move() -> void:
	_set_phase("move")
	if _i == STRIP_I:
		Sfx.play("cloth", -6.0, 1.0)


func _set_phase(p: String) -> void:
	_phase = p
	_pt = 0.0
	_from = _cur.duplicate()
	_blend = 0.0
	_meter.visible = p == "wait"


func _process(delta: float) -> void:
	if _phase == "done" or not is_instance_valid(dancer):
		return
	_t += delta
	_pt += delta
	_blend = minf(1.0, _blend + delta / BLEND_T)
	_say_t -= delta
	match _phase:
		"intro":
			if _pt >= INTRO_T:
				if interactive:
					_set_phase("wait")
				else:
					_start_move()
		"wait":
			_mark_t += delta
			var spd := 2.0 + _i * 0.28
			_mark = clampf(0.5 + 0.5 * sin(_mark_t * spd) + sin(_mark_t * 7.3) * 0.06 * drunk, 0.0, 1.0)
			_meter.zones = [[0.5 - MOVES[_i].zone * 0.5, 0.5 + MOVES[_i].zone * 0.5, Color(0.2, 0.85, 0.3, 0.85)]]
			_meter.set_value(_mark)
		"slip":
			if _pt >= SLIP_T:
				if _lives <= 0:
					_tell("Yleisö buuaa. Esitys loppui kesken.")
					Sfx.play("lose", -6.0)
					_set_phase("fail")
				else:
					_set_phase("wait")
		"move":
			if _i == THROW_I and _prop_t < 0.0 and _pt >= RELEASE * MOVE_T:
				_release_prop()
			if _pt >= MOVE_T:
				if _i == STRIP_I:
					_take_top()
				_i += 1
				if _i >= MOVES.size():
					_set_phase("end")
					Sfx.play("win", -6.0)
					_cheer("Bravo! Bravo!")
				elif interactive:
					_set_phase("wait")
				else:
					_start_move()
					if randf() < 0.6:
						_cheer(CHEERS.pick_random())
		"fail":
			if _pt >= 1.4:
				finish("horjui")
				return
		"end":
			if _pt >= END_T:
				finish("valmis")
				return
	_pose(delta)
	_update_prop(delta)
	_update_text()


func _update_text() -> void:
	var t := ""
	if _phase == "wait":
		t = "Seuraava: %s · E / välilyönti, kun merkki on vihreällä" % MOVES[_i].nimi
	elif _phase == "move":
		t = MOVES[_i].nimi
	elif _say_t > 0.0:
		t = _say
	if interactive:
		t += "\nSetelit %d € · horjahduksia jäljellä %d" % [roundi(tips), _lives]
	if _say_t > 0.0 and _phase != "end":
		t = _say + "\n" + t
	_label.text = t


func _tell(t: String) -> void:
	_say = t
	_say_t = 2.5


## Yleisön huuto: pöytäseurue tai (pelaajan esityksessä) Sinikka kuplana, ja sama teksti ruudulle.
func _cheer(t: String) -> void:
	_tell(t)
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


# --- Koreografia ------------------------------------------------------------------------------------------------

## Kohteet tällä hetkellä: liikkeen tai odotuksen asento; sulautus edellisestä asennosta.
func _pose(_delta: float) -> void:
	var u := clampf(_pt / MOVE_T, 0.0, 1.0)
	var tg: Dictionary
	var k_hip := 0.6
	var shimmy := 0.0
	var roll := 0.0
	var spin := 0.0
	var back_arch := 0.0
	if _phase == "move" or (_phase == "end" and _i >= MOVES.size()):
		var i := _i if _phase == "move" else MOVES.size() - 1
		if _phase == "end":
			u = 1.0
		match i:
			0:
				k_hip = 1.0
				tg = _hips()
			1:
				k_hip = 0.8
				var up := smoothstep(0.05, 0.35, u) * (1.0 - smoothstep(0.85, 1.0, u))
				tg = _lerp_t(_hips(), _behind_head(), up)
				roll = 0.22 * sin(_t * 3.0) * up
			2:
				k_hip = 0.5
				spin = TAU * smoothstep(0.15, 0.85, u)
				var out := smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.85, 1.0, u))
				tg = _lerp_t(_hips(), _arms_out(), out)
			3:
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
			4:
				k_hip = 0.5
				var h := _hips()
				var swing := _swing(u)
				tg = {"lt": h.lt, "lp": h.lp, "rt": swing[0], "rp": swing[1]}
			5:
				k_hip = 0.4
				shimmy = smoothstep(0.05, 0.25, u) * (1.0 - smoothstep(0.85, 1.0, u))
				tg = _hips()
			6:
				k_hip = 0.25
				var v := smoothstep(0.05, 0.4, u)
				tg = _lerp_t(_hips(), _arms_up(), v)
				roll = 0.12 * v
	else:
		tg = _rest_targets()
		k_hip = 0.45 if _phase != "slip" else 0.0
	if _phase == "slip":
		var w := sin(clampf(_pt / SLIP_T, 0.0, 1.0) * PI)
		roll = 0.35 * w * sin(_pt * 14.0)
		back_arch = -0.2 * w
	# Sulautus edellisestä asennosta.
	var e := smoothstep(0.0, 1.0, _blend)
	for key: String in ["lt", "rt", "lp", "rp"]:
		_cur[key] = (_from.get(key, tg[key]) as Vector3).lerp(tg[key], e)
	var F := Vector3(0, 0, -1)
	var U := Vector3.UP
	# Lantio kahdeksikkoa ja yläkroppa vastaan (tanssiliike.gd, Normipäivä-Vaala).
	var w := TAU / HIP_T
	var hx := sin(_t * w)
	var hz := sin(_t * w * 2.0)
	var pv := (F * 0.12 * hx + _sr * 0.06 * hz)
	dancer.set_override("pelvis", pv.normalized() if pv.length() > 1e-5 else U, (0.14 * absf(hx) + 0.03) * k_hip)
	dancer.set_override("spine_02", U, 0.18 * sin(_t * w * 0.5) * k_hip)
	dancer.set_override("spine_01", F, -0.08 * hx * k_hip + roll)
	dancer.set_override("spine_03", Vector3.RIGHT, -back_arch)
	var ws := TAU * 3.2
	dancer.set_override("clavicle_l", F, 0.09 * shimmy * sin(_t * ws))
	dancer.set_override("clavicle_r", F, -0.09 * shimmy * sin(_t * ws))
	if shimmy > 0.0:
		dancer.set_override("spine_03", U, 0.1 * shimmy * sin(_t * ws))
	dancer.set_override("Head", F, roll * 0.8)
	dancer.rotation.y = _yaw0 + spin
	dancer.set_ik("arm_l", "upperarm_l", "lowerarm_l", "hand_l", _cur.lt, _cur.lp)
	dancer.set_ik("arm_r", "upperarm_r", "lowerarm_r", "hand_r", _cur.rt, _cur.rp)


static func _lerp_t(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var out := {}
	for key: String in ["lt", "rt", "lp", "rp"]:
		out[key] = (a[key] as Vector3).lerp(b[key], w)
	return out


## Odotusasento: kädet lanteilla; yläosan riisumisen jälkeen ennen heittoa oikea käsi pitää yläosaa sivulla.
func _rest_targets() -> Dictionary:
	var h := _hips()
	if _top_off and _prop_t < 0.0 and _prop != null:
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


func _arms_out() -> Dictionary:
	var F := Vector3(0, 0, -1)
	var U := Vector3.UP
	var lt := _sh_l - _sr * 0.55 + U * 0.08 + F * 0.08
	var rt := _sh_r + _sr * 0.55 + U * 0.08 + F * 0.08
	return {"lt": lt, "rt": rt, "lp": lt - U * 0.4 - F * 0.2, "rp": rt - U * 0.4 - F * 0.2}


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


# --- Yläosa -----------------------------------------------------------------------------------------------------

func _take_top() -> void:
	if _top_off:
		return
	_top_off = true
	var had: bool = dancer.top_mi != null and dancer.top_mi.visible
	dancer.set_top_visible(false)
	if not had:
		return  # ylävartalo oli jo paljas: ei heitettävää
	_prop = MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.26, 0.09, 0.025)
	_prop.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = top_color
	mat.roughness = 0.6
	_prop.material_override = mat
	happy.add_child(_prop)
	_update_prop(0.0)


func _release_prop() -> void:
	if _prop == null:
		_prop_t = 0.0
		return
	_prop_t = 0.0
	_prop_from = _prop.global_position
	Sfx.play("whoosh", -6.0, 0.9)
	_cheer("Yläosa lentää yleisöön!")


func _update_prop(delta: float) -> void:
	if _prop == null:
		return
	if _prop_t < 0.0:
		_prop.global_position = dancer.to_global(dancer.bone_position("hand_r"))
		_prop.rotation.y += delta * 9.0
		return
	if _prop_t >= FLY_T:
		return
	_prop_t = minf(FLY_T, _prop_t + delta)
	var s := _prop_t / FLY_T
	var p := _prop_from.lerp(land_pos, s)
	p.y += 1.2 * 4.0 * s * (1.0 - s) * 0.5
	_prop.global_position = p
	_prop.rotation += Vector3(7.0, 5.0, 3.0) * delta * (1.0 - s)


## Loppu: asento, kamera ja yläosa takaisin; finished-signaali.
func finish(result: String) -> void:
	if _phase == "done":
		return
	_phase = "done"
	if is_instance_valid(dancer):
		for b: String in BONES:
			dancer.set_override(b, Vector3.UP, 0.0)
		dancer.clear_ik()
		dancer.rotation.y = _yaw0
		dancer.set_top_visible(true)
	if body != null and body.crawl == self:
		body.crawl = null
	if is_instance_valid(_prop):
		_prop.queue_free()
	if is_instance_valid(_prev_cam):
		_prev_cam.current = true
	if is_instance_valid(_cam):
		_cam.queue_free()
	finished.emit(tips, result)
	queue_free()
