extends "res://scripts/pallopeli.gd"
## Spartan-rantatennis ylämökin edessä ruohokentällä: koko porukka pelaa yhdessä isoilla puumailoilla, eikä
## vastakkain. Pallo pidetään ilmassa ja lyönnit lasketaan, kunnes pallo osuu maahan (pallopeli.gd).
## Kenttä tasataan ja raivataan (terraform, clears_tree); nurmi ilman rajoja ja kylttejä.
## Lyönnit lasketaan pallon radasta (Normipäivä-Vaalan pihapingiksen tapaan, docs/pihapingis.md siellä): laji
## osumakohdan mukaan (kämmen pallon ollessa oikealla, rysty vasemmalla, ylälyönti korkealta), mailakäsi kulkee
## taka-asennosta pallon kohdalle ja saattoon (käden IK hahmon avaruudessa), ja vartalo kiertyy mukana. E aloittaa
## lyöntiliikkeen, ja osuma ratkeaa vasta, kun maila ehtii palloon (ETEEN s): myöhässä painettu lyönti menee ohi.
## Pallon tullessa maila nousee valmiiksi taka-asentoon oikealle puolelle. Ulottuvuus mitataan jaloista, joten
## hypyllä (välilyönti) yltää korkeisiin palloihin; tietokone ennakoi lyönnin samalla tavalla ja hyppää korkeille.

## Kenttä ylämökin kehyksessä (x pitkin järven puoleista seinää, v järvelle): mökin maanpuoleinen sivu.
const Ote := preload("res://scripts/ote.gd")
const FIELD_C := Vector2(-2.5, -11.0)
const FIELD_H := Vector2(7.0, 4.5)  # puolikkaat leveydet
## Pelipaikat kentän kehyksessä (x, v): salmiakki, naapuriin n. 4,6 m.
const SPOTS := [Vector2(-3.8, 0.0), Vector2(0.0, 2.6), Vector2(3.8, 0.0), Vector2(0.0, -2.6)]

var _sign: Label3D


## Lyöntiliike: E:stä osumaan (s), saatto ja paluu valmiusasentoon.
const ETEEN := 0.17
const SAATTO := 0.2
const PALUU := 0.25
const PREP := 0.55  # s ennen pallon tuloa maila taka-asentoon
const YLA := 1.72  # osumakorkeus jaloista, josta lyödään ylhäältä
const ARM := 0.62  # käden ulottuvuus olkapäästä

## Lyönnit käynnissä: hahmo -> {t: aika aloituksesta, kind, contact (maailma), dir (lyönnin suunta maailmassa), hit: tehty}
var _strokes := {}
var _prep := {}  # hahmo -> 0..1 taka-asennon paino (pallo tulossa)


func _init() -> void:
	title = "Spartan pinkiponki"
	msg = "tn"
	section = "rantatennis"
	save_path = "user://rantatennis.cfg"
	swing_amp = 0.0  # mailakäsi liikkuu IK:lla (_arm), ei olkavarren heilautuksena


# --- Kenttä ---------------------------------------------------------------------------------------------------

## Kentän kehyksestä (x, v) maailmaan (x, z).
static func fw(x: float, v: float) -> Vector2:
	return Mokki.cw(FIELD_C.x + x, FIELD_C.y + v)


static func local(p: Vector2) -> Vector2:
	return Mokki.wc(p) - FIELD_C


static func in_field(p: Vector3, m := 0.0) -> bool:
	var q := local(Vector2(p.x, p.z))
	return absf(q.x) <= FIELD_H.x + m and absf(q.y) <= FIELD_H.y + m


## Kenttä tasaiseksi (keskikorkeuteen) ja ruohoksi ennen kuin world.gd rakentaa maaston; reunoilla 2 m siirtymä.
static func terraform() -> void:
	var g := Terrain.near
	if g == null:
		return
	var c := fw(0.0, 0.0)
	var r := FIELD_H.length() + 4.0
	var sum := 0.0
	var n := 0
	var nodes := []
	var cls := g.classes.duplicate()
	for j in range(int((c.y - r + g.half) / g.step), int((c.y + r + g.half) / g.step) + 1):
		for i in range(int((c.x - r + g.half) / g.step), int((c.x + r + g.half) / g.step) + 1):
			var p := Vector2(-g.half + i * g.step, -g.half + j * g.step)
			var q := local(p)
			var out := maxf(absf(q.x) - FIELD_H.x, absf(q.y) - FIELD_H.y)
			if out < 3.0:
				nodes.append([j * g.n + i, out])
			if out < 0.0:
				sum += g.heights[j * g.n + i]
				n += 1
			if out < 0.8 and i < g.n - 1 and j < g.n - 1:
				cls[j * (g.n - 1) + i] = Terrain.YARD
	g.classes = cls
	if n == 0:
		return
	var flat := sum / n
	var hs := g.heights
	for e in nodes:
		hs[e[0]] = lerpf(flat, hs[e[0]], smoothstep(1.0, 3.0, e[1]))
	g.heights = hs


## Puut pois kentältä ja sen reunoilta.
static func clears_tree(x: float, z: float) -> bool:
	var c := fw(0.0, 0.0)
	if absf(x - c.x) > 14.0 or absf(z - c.y) > 14.0:
		return false
	return in_field(Vector3(x, 0.0, z), 2.0)


func _ready() -> void:
	super._ready()
	_build_field()


func _spot_pos(k: int) -> Vector3:
	var q: Vector2 = SPOTS[k] if k >= 0 else Vector2.ZERO
	var w := fw(q.x, q.y)
	return Vector3(w.x, Terrain.h(w.x, w.y), w.y)


func in_area(p: Vector3, m := 0.0) -> bool:
	return in_field(p, m)


func can_start(p: Vector3) -> bool:
	return not active and in_field(p, 0.5) and absf(p.y - Terrain.h(p.x, p.z)) < 0.6


func _on_record() -> void:
	_update_sign()


## Kenttä on pelkkää nurmea ilman rajoja ja kylttejä: ennätys näkyy pelin kehotteessa (prompt).
func _build_field() -> void:
	pass


func _update_sign() -> void:
	pass


## Alhaalta pihasta ja saunalta portaita ylös ylämökin terassille, oven edustan tasanteelta portaat alas kentälle.
func _route_to(b: CharacterBody3D) -> Array:
	var p := b.global_position
	var q := local(Vector2(p.x, p.z))
	if p.y > Mokki.floor_y() - 1.5 and q.length() < 30.0:
		return []
	var m: Node3D = game.world.mokki
	var path: Array = m.route(p, "ylamokki_ovi")
	path.append(Mokki.cabin_steps_foot())
	return path


## Iso puinen Spartan-maila oikeaan käteen: varsi kämmenestä käsivarren suuntaan, lapa kasvot eteenpäin.
func _give_item(b: CharacterBody3D) -> Node3D:
	var r := Node3D.new()
	var wood := B.mat(Color(0.74, 0.56, 0.34))
	var face := MeshInstance3D.new()
	face.mesh = B.cyl(0.15, 0.15, 0.014, 20)
	face.material_override = wood
	face.basis = Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3(1.0, 1.15, 1.0))
	face.position = Vector3(0, 0.29, 0)
	r.add_child(face)
	var paint := MeshInstance3D.new()
	paint.mesh = B.cyl(0.1, 0.1, 0.016, 20)
	paint.material_override = B.mat(Color(0.1, 0.35, 0.7) if b.get_index() % 2 == 0 else Color(0.75, 0.15, 0.1))
	paint.basis = face.basis
	paint.position = face.position
	r.add_child(paint)
	var grip := MeshInstance3D.new()
	grip.mesh = B.boxm(Vector3(0.035, 0.18, 0.028))
	grip.material_override = B.mat(Color(0.25, 0.18, 0.12))
	grip.position = Vector3(0, 0.06, 0)
	r.add_child(grip)
	var holder := Node3D.new()
	holder.add_child(r)
	# Varsi (+Y) peukalon puolelle, ote varren keskeltä (grip y = 0,06).
	Ote.hold(b.body(), "_r", holder, 0.018, Vector3(0, 0.04, 0))
	return holder


# --- Lyöntiliike pallon radasta -------------------------------------------------------------------------------

## Jalat: hahmon oma korkeus (hypätessä ylempänä), ei maanpinta: hypyllä yltää korkeampiin palloihin.
func _feet(b: CharacterBody3D) -> float:
	return maxf(b.global_position.y, Terrain.h(b.global_position.x, b.global_position.z))


## Pallon paikka t sekunnin päästä (sama rata kuin lennossa).
func _ball_at(t: float) -> Vector3:
	return _pos + _vel * t + Vector3.DOWN * 0.5 * G * t * t


## Lyöntilaji osumakohdan mukaan: ylä (korkealla), kämmen (oikealla) tai rysty (vasemmalla).
func _kind(b: CharacterBody3D, at: Vector3) -> String:
	if at.y - _feet(b) > YLA:
		return "yla"
	var loc := b.to_local(at)
	return "kammen" if loc.x >= -0.05 else "rysty"


## E: syöttö (idle) tai lyöntiliikkeen aloitus; osuma ratkeaa ETEEN s myöhemmin.
func act() -> void:
	if not active or _cool > 0.0:
		return
	var me := _me()
	if me.is_empty():
		return
	if _state == "idle":
		super.act()
		_begin_stroke(me.body, _pos, true)
		return
	if _state != "fly" or _strokes.has(me.body):
		return
	_cool = 0.3
	_begin_stroke(me.body, _ball_at(ETEEN), false)


func _begin_stroke(b: CharacterBody3D, contact: Vector3, done: bool) -> void:
	var f := -b.global_transform.basis.z
	_strokes[b] = {"t": 0.0 if not done else ETEEN, "kind": _kind(b, contact), "contact": contact, "dir": f, "hit": done}
	Sfx.play_on(b, "whoosh", -14.0, 1.3)


## Tietokone ennakoi: lyöntiliike alkaa, kun pallo on ETEEN s päästä ulottuvilla; korkealle pallolle hyppy.
func _ai_try(tb: CharacterBody3D) -> void:
	if _strokes.has(tb):
		return
	var at := _ball_at(ETEEN)
	if _vel.y + -G * ETEEN >= 0.0:
		return  # pallo vielä nousee osumahetkellä
	var br: Brain = _brains.get(_target_i)
	if br != null and at.y - _feet(tb) > high - 0.15 and tb.is_on_floor():
		br.jump = true  # ylälyönti hypystä
	var q := _quality_at(tb, at)
	if q > 0.0 and at.y - _feet(tb) < hit_h + 0.25:
		if _will_hit:
			_begin_stroke(tb, at, false)
		elif at.y - _feet(tb) < low + 0.15:
			_begin_stroke(tb, at, false)  # myöhästynyt yritys: ohi


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not session:
		for b in _strokes.keys():
			_clear_arm(b)
		_strokes.clear()
		_prep.clear()
		return
	# Lyönnit: osuma ETEEN s aloituksesta, jos pallo on silloin ulottuvilla ja menossa tälle.
	for b: CharacterBody3D in _strokes.keys():
		var st: Dictionary = _strokes[b]
		st.t = float(st.t) + delta
		if not st.hit and st.t >= ETEEN:
			st.hit = true
			var pl := _player_of(b)
			if _state == "fly" and not pl.is_empty() and pl.i == _target_i and _owns(pl.i):
				var q := _quality(b)
				if q > 0.0:
					st.contact = _pos
					_hit(pl, q)
				elif _human(pl.i):
					game.toast("Ohi! Lyönti lähti liian aikaisin tai myöhään.", 1.5)
		if st.t > ETEEN + SAATTO + PALUU:
			_strokes.erase(b)
			_clear_arm(b)
	# Valmistautuminen: pallon kohde nostaa mailan taka-asentoon, kun pallo on tulossa.
	for pl in players:
		var b: CharacterBody3D = pl.body
		var want := 0.0
		if _state == "fly" and pl.i == _target_i and not _strokes.has(b):
			var land := _landing()
			var tt := Vector2(land.x - _pos.x, land.z - _pos.z).length() / maxf(0.5, Vector2(_vel.x, _vel.z).length())
			want = 1.0 - smoothstep(0.0, PREP * 2.0, tt - PREP)
		_prep[b] = move_toward(float(_prep.get(b, 0.0)), want, delta * 3.0)
		_arm(b)


func _player_of(b: CharacterBody3D) -> Dictionary:
	for pl in players:
		if pl.body == b:
			return pl
	return {}


func _drop(pl: Dictionary) -> void:
	_clear_arm(pl.body)
	_strokes.erase(pl.body)
	_prep.erase(pl.body)
	super._drop(pl)


func _clear_arm(b: CharacterBody3D) -> void:
	var ch: Node3D = b.body()
	ch.release_arm("_r")
	for bone: String in ["spine_02", "spine_03"]:
		ch.set_override(bone, Vector3.UP, 0.0)


## Käden kohdat hahmon avaruudessa (eteen -Z, oikea +X, y jaloista) lajeittain: taka-asento ja saatto.
func _back_pos(kind: String, y: float) -> Vector3:
	match kind:
		"yla":
			return Vector3(0.3, 2.05, 0.25)
		"rysty":
			return Vector3(-0.45, y, 0.15)
	return Vector3(0.55, y, 0.3)


func _follow_pos(kind: String, y: float) -> Vector3:
	match kind:
		"yla":
			return Vector3(-0.2, 1.0, -0.45)
		"rysty":
			return Vector3(0.5, y + 0.25, -0.35)
	return Vector3(-0.35, y + 0.3, -0.45)


## Mailakäsi: taka-asento (valmistautuminen), lyöntiliike taka-asennosta osumakohtaan ja saattoon, sitten paluu.
## Hartiat kiertyvät lajin mukaan (taakse viedessä poispäin, saatossa yli).
func _arm(b: CharacterBody3D) -> void:
	var ch: Node3D = b.body()
	var sh: Vector3 = b.to_local(ch.to_global(ch.bone_position("upperarm_r")))
	var hand := Vector3.ZERO
	var twist := 0.0
	var w := 0.0
	if _strokes.has(b):
		var st: Dictionary = _strokes[b]
		var t: float = st.t
		var kind: String = st.kind
		var c: Vector3 = b.to_local(st.contact)
		# Osumakohta käden ulottuville olkapäästä.
		var off := c - sh
		if off.length() > ARM:
			c = sh + off.normalized() * ARM
		var back := _back_pos(kind, clampf(c.y, 0.6, 1.8))
		var fol := _follow_pos(kind, clampf(c.y, 0.6, 1.8))
		var side := -1.0 if kind == "rysty" else 1.0
		if t < ETEEN:
			var u := smoothstep(0.0, 1.0, t / ETEEN)
			hand = back.lerp(c, u)
			twist = lerpf(0.55 * side, 0.0, u)
		elif t < ETEEN + SAATTO:
			var u := smoothstep(0.0, 1.0, (t - ETEEN) / SAATTO)
			hand = c.lerp(fol, u)
			twist = lerpf(0.0, -0.5 * side, u)
		else:
			var u := smoothstep(0.0, 1.0, (t - ETEEN - SAATTO) / PALUU)
			hand = fol
			twist = -0.5 * side
			w = 1.0 - u
			_apply_arm(b, hand, twist, w)
			return
		w = 1.0
	else:
		var pw: float = _prep.get(b, 0.0)
		if pw <= 0.001:
			_clear_arm(b)
			return
		var at := _landing()
		var kind := _kind(b, Vector3(at.x, _feet(b) + hit_h, at.z))
		hand = _back_pos(kind, 1.05)
		twist = 0.55 * (-1.0 if kind == "rysty" else 1.0)
		w = pw
	_apply_arm(b, hand, twist, w)


## Käsi kohteeseen painolla w (0 = animaation käsi); kyynärpää alas ja ulos.
func _apply_arm(b: CharacterBody3D, hand_local: Vector3, twist: float, w: float) -> void:
	var ch: Node3D = b.body()
	if w <= 0.001:
		_clear_arm(b)
		return
	# Lepoasento olkapään alla (ei luettu kädestä: edellisen ruudun IK kiertäisi takaisin itseensä).
	var sh: Vector3 = b.to_local(ch.to_global(ch.bone_position("upperarm_r")))
	var rest := sh + Vector3(0.12, -0.55, -0.12)
	var target := rest.lerp(hand_local, w)
	var pole := target + Vector3(0.35, -0.45, 0.25)
	ch.set_ik("arm_r", "upperarm_r", "lowerarm_r", "hand_r", ch.to_local(b.to_global(target)), ch.to_local(b.to_global(pole)))
	ch.set_override("spine_02", Vector3.UP, twist * 0.45 * w)
	ch.set_override("spine_03", Vector3.UP, twist * 0.35 * w)


## Lyönti verkosta (toisen koneen pelaaja) tai syöttö: liike näytetään osumasta saattoon.
func _start_swing(b: CharacterBody3D) -> void:
	super._start_swing(b)
	if session and not _strokes.has(b):
		_begin_stroke(b, _pos if _state == "fly" else b.global_position + Vector3.UP * hit_h, true)
