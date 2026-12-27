extends CharacterBody3D
## Muskelivene: punavalkoinen nopea moottorivene (7 x 2,4 m, perämoottori, huippu n. 60 km/h), toteutus Normipäivä
## Saloisissa -pelin muskeliveneestä. Vene on aina jossain satamassa (moorings): Äpätin venesatamassa niemen kärjessä
## (satama.gd) tai Happy Beachin laiturilla. Pelaaja nousee veneeseen satamassa (E) ja istuu ohjaamon oikealle penkille; W/S kaasu
## ja peruutus, A/D ohjaus, V vaihtaa kuljettajan näkymään. Vene kulkee vain riittävän syvässä vedessä (pohjan korkeus
## alle FREE_H) ja törmää laitureihin ja lohkareisiin (törmäyskerros 1). Veneen voi jättää vain satamaan: E sataman
## lähellä (alle DOCK_R) ja hiljaa kulkiessa liu'uttaa veneen laituriin, ja pelaaja nousee laiturille. Mökkilaituri
## on liian matala muskeliveneelle (kansi 0,42 m, laita 0,9 m), joten sinne ei telakoida.
## build(parent) rakentaa pelkän veneen: keula -Z, vesiraja y = 0.

signal docked(idx: int)
signal arrived(idx: int)  # automaattiajo pääsi satamaan idx

const B := preload("res://scripts/build.gd")
const Terrain := preload("res://scripts/terrain.gd")
const Chat := preload("res://scripts/chat.gd")
const Moottori := preload("res://scripts/moottori.gd")
const Malli := preload("res://scripts/muskelivene_malli.gd")
const Muoto := preload("res://scripts/muoto.gd")
const Ote := preload("res://scripts/ote.gd")

const L := 7.0              # rungon pituus
const W := 2.4              # leveys
const FREE_H := -0.30       # pohjan korkeus, jota matalammassa (syvemmässä) vedessä vene kulkee
const MAX_SPEED := 17.0     # n. 60 km/h
const REVERSE_SPEED := 3.0
const ACCEL := 6.0
const DRAG := 2.2
const TURN := 0.75
const DOCK_R := 12.0        # näin lähellä satamapaikkaa telakointi onnistuu
const DOCK_SPEED := 3.0     # telakointi vain tätä hitaammin (m/s)
const AUTO_SPEED := 13.0    # automaattiajon matkavauhti (m/s)
const SHORE_MARGIN := 4.0   # vapaata syvää vettä rungon ympärillä (m): vene ei pääse rannan lähelle jumiin
const ARRIVE_R := 16.0      # automaattiajo telakoi tätä lähempänä satamapaikkaa (veneellä on iso kääntösäde)
const HARBOR_R := 16.0      # näin lähellä satamapaikkaa ranta-esto lientyy (laituriin pitää päästä)
const HARBOR_MARGIN := 0.8
const ROUTE_CELL := 8.0     # reitinhaun ruutu (m)
const SEAT_Z := 0.6
## Kuljettajan paikka veneen avaruudessa: origo ohjaamon lattialla, lantio penkillä.
const SEAT := Vector3(0.45, 0.17, SEAT_Z - 0.04)
## Istumapaikat: 0 kuljettaja, 1 kaverin penkki, 2 ja 3 takapenkki (kasvot keulaan).
const SEATS := [SEAT, Vector3(-0.45, 0.17, SEAT_Z + 0.1), Vector3(-0.45, 0.12, 2.42), Vector3(0.45, 0.12, 2.42)]

var game: Node3D
var driver: CharacterBody3D = null
## Moninpeli: toinen kone ajaa (remote), ja tämän koneen pelaaja voi istua kyydissä (passenger, paikka passenger_seat).
var passenger: CharacterBody3D = null
var passenger_seat := 1
var remote := false
var speed := 0.0
## Satamapaikat: [{name, pos (veneen origo vedenpinnassa), yaw, deck (laiturin kohta, johon pelaaja nousee), avoid (valinnainen:
## laiturirakenteiden Rect2-alueet maailman x, z, joita automaattiajon reitti kiertää)}].
var moorings: Array = []
var at := -1  # satamapaikka, jossa vene on (-1 = vapaana vedessä)
var from_mooring := 0  # satamapaikka, josta ajo alkoi
var autopilot := false
var route: Array = []  # automaattiajon reittipisteet (x, z)

var _parts := {}
var _body: Node3D
var _cam: Camera3D
var _cam_ready := false
var _engine: AudioStreamPlayer3D
var _yank := 0.0  # humala: ratin nykäisy
var _yank_t := 4.0
var _yaw := 0.0
var _turn_v := 0.0
var _pitch := 0.0
var _roll := 0.0
var _t := 0.0
var _shake := 0.0
var _bump_cd := 0.0
var _blocked_t := 0.0
var _hist: Array = []
var _splash_t := 0.0
var _docking := false
var _throttle := 0.0
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _send_t := 0.0
var _ratti := 0.0   # ratin kulma (rad)
var _kaasu := 0.0   # kaasuvipu -1…1
var _kadet_kenella: CharacterBody3D = null
var _koydet := {}   # satamapaikka -> [köysisolmu, laiturin puoli ±1]
var _ri := 0
var _auto_to := 0


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 1
	collision_mask = 1
	add_child(B.box_shape(Vector3(W * 0.85, 1.0, L * 0.92), Vector3(0, 0.5, 0)))
	_body = Node3D.new()
	add_child(_body)
	_parts = build(_body)
	_cam = Camera3D.new()
	_cam.fov = 68.0
	_cam.far = 9000.0
	_cam.top_level = true
	add_child(_cam)
	_engine = Moottori.silmukka(self, "vene", -6.0)  # V8 kerroksina: tyhjäkäynti ja ajo (moottori.gd)
	_engine.stream_paused = true


## Veneen paikka satamapaikassa idx.
func place(idx: int) -> void:
	at = idx
	var m: Dictionary = moorings[idx]
	_tee_koydet(idx)
	global_position = m.pos
	_yaw = m.yaw
	rotation.y = _yaw
	speed = 0.0
	_turn_v = 0.0
	_hist.clear()


# ---------- Vene ----------

## Rakentaa veneen parentin alle (muskelivene_malli.gd). Palauttaa mallin liikkuvat osat sekä {spray_l, spray_r, wake}.
static func build(parent: Node3D) -> Dictionary:
	var out := Malli.rakenna(parent)
	# Kuohu perän takana ja roiskeet keulan sivuilla.
	var wake := CPUParticles3D.new()
	wake.position = Vector3(0, 0.05, L * 0.5 + 0.7)
	wake.amount = 90
	wake.lifetime = 2.6
	wake.local_coords = false
	wake.emitting = false
	wake.direction = Vector3(0, 0.15, 1)
	wake.spread = 28.0
	wake.initial_velocity_min = 0.8
	wake.initial_velocity_max = 2.4
	wake.gravity = Vector3(0, -0.6, 0)
	wake.scale_amount_min = 0.8
	wake.scale_amount_max = 2.2
	wake.mesh = _foam_mesh(0.28, Color(0.95, 0.98, 1.0, 0.55))
	parent.add_child(wake)
	var sp: Array[CPUParticles3D] = []
	for s: float in [-1.0, 1.0]:
		var p := CPUParticles3D.new()
		p.position = Vector3(s * 0.35, 0.3, -L * 0.5 + 1.2)
		p.amount = 36
		p.lifetime = 0.7
		p.local_coords = false
		p.emitting = false
		p.direction = Vector3(s * 1.0, 1.1, 0.1)
		p.spread = 22.0
		p.initial_velocity_min = 2.0
		p.initial_velocity_max = 4.2
		p.gravity = Vector3(0, -9.0, 0)
		p.mesh = _foam_mesh(0.07, Color(0.92, 0.97, 1.0, 0.85))
		parent.add_child(p)
		sp.append(p)
	out.merge({"spray_l": sp[0], "spray_r": sp[1], "wake": wake})
	return out


static func _foam_mesh(r: float, c: Color) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 6
	m.rings = 3
	m.material = B.unshaded(c)
	return m


# ---------- Kuski ja kiinnitys ----------

## Kuljettajan kädet ratille ja kaasukahvalle; kun kuljettaja lähtee, IK puretaan.
func _kadet() -> void:
	if _kadet_kenella != null and _kadet_kenella != driver:
		var vanha: Node3D = _kadet_kenella._body
		vanha.clear_ik()
		vanha.set_override("spine_01", Vector3.RIGHT, 0.0)
		vanha.set_override("spine_02", Vector3.RIGHT, 0.0)
		_kadet_kenella = null
	if driver == null:
		return
	_kadet_kenella = driver
	var d: Node3D = driver._body
	var inv := d.global_transform.affine_inverse() * _body.global_transform
	d.set_override("spine_01", Vector3.RIGHT, -0.2)  # nojaa hieman eteen: kädet ylettyvät rattiin ja kahvaan
	d.set_override("spine_02", Vector3.RIGHT, -0.14)
	var g := Malli.otteet(_ratti, _kaasu)
	var pv := inv.basis * Malli._ratti_tf().basis
	var a := deg_to_rad(-68.0) - clampf(_ratti, -0.55, 0.55)
	var sade := Vector3(sin(a), 0, -cos(a))
	Ote.tartu(d, "_l", Malli.RATTI_PAKSU, inv * g[0], pv * Vector3(cos(a), 0, sin(a)), pv * -sade * 0.55 - pv.y * 0.8,
		-pv.y + inv.basis * Vector3(0, 0.35, 0), inv * Vector3(0.0, 0.72, 0.62))
	Ote.tartu(d, "_r", Malli.KAHVA_R, inv * g[1], inv.basis * Vector3.RIGHT, inv.basis * Vector3(0, -0.85, -0.5),
		inv.basis * Vector3(0, -0.25, -1), inv * Vector3(1.25, 1.06, 0.72))


## Satamassa kuljettajatta: köydet laiturin pollareihin ja lepuuttajat laiturin puolelle. Vesillä molemmat pois.
func _kiinnitys() -> void:
	var kiinni := at >= 0 and driver == null and not remote and not _docking
	for i: int in _koydet:
		(_koydet[i][0] as Node3D).visible = kiinni and i == at
	var lep: Node3D = _parts.lepuuttajat
	lep.visible = kiinni
	if kiinni and _koydet.has(at):
		lep.scale.x = _koydet[at][1]


## Köydet satamapaikan pollareista ("bollards": kaksi pistettä maailmassa, keula ensin) veneen knaappeihin.
func _tee_koydet(idx: int) -> void:
	var m: Dictionary = moorings[idx]
	if _koydet.has(idx) or not m.has("bollards"):
		return
	var vene := Transform3D(Basis(Vector3.UP, m.yaw), m.pos + Vector3(0, 0.05, 0))
	var inv := vene.affine_inverse()
	var puoli := 1.0 if (inv * (m.deck as Vector3)).x >= 0.0 else -1.0
	var vari := B.mat(Color(0.88, 0.87, 0.8))
	var muoto := Muoto.new()
	var paikat := [inv * (m.bollards[0] as Vector3), inv * (m.bollards[1] as Vector3)]
	if paikat[0].z > paikat[1].z:  # keulan köysi ensin (keula on -Z)
		paikat.reverse()
	for k in 2:
		var p: Vector3 = paikat[k]
		var b := Malli.knaapi(puoli, k)
		var lenkki := []
		for i in 14:
			var a := TAU * i / 14.0
			lenkki.append(p + Vector3(cos(a) * 0.125, 0.012 * sin(a * 2.0), sin(a) * 0.125))
		muoto.putki(lenkki, 0.014, vari, 6, 1, true)
		var a0 := p + Vector3(b.x - p.x, 0, b.z - p.z).normalized() * 0.125
		muoto.putki([a0, a0.lerp(b, 0.35) - Vector3(0, 0.05, 0), a0.lerp(b, 0.7) - Vector3(0, 0.04, 0), b + Vector3(0, 0.012, 0)], 0.014, vari, 6, 5)
	var n := muoto.solmu(_body, "Köydet%d" % idx)
	n.visibility_range_end = 90.0
	_koydet[idx] = [n, puoli]


# ---------- Ajo ----------

func _fwd() -> Vector3:
	return Vector3(-sin(_yaw), 0, -cos(_yaw))


## Vene vapaassa vedessä: keula, perä, kyljet ja keskipiste riittävän syvässä (pohja alle FREE_H), ja rungon ympärillä
## SHORE_MARGIN:n verran syvää vettä, joten rantaan ei päästä kiinni. Satamapaikan lähellä marginaali on pieni.
func free_at(p: Vector3, yaw: float) -> bool:
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var s := Vector3(f.z, 0, -f.x)
	for q in [f * (L * 0.5), -f * (L * 0.5), s * (W * 0.5), -s * (W * 0.5), Vector3.ZERO]:
		if Terrain.h(p.x + q.x, p.z + q.z) >= FREE_H:
			return false
	var m := HARBOR_MARGIN if _in_harbor(p.x, p.z) else SHORE_MARGIN
	var fl := L * 0.5 + m
	var sw := W * 0.5 + m
	for q in [f * fl, -f * fl, s * sw, -s * sw, f * fl + s * sw, f * fl - s * sw, -f * fl + s * sw, -f * fl - s * sw]:
		if Terrain.h(p.x + q.x, p.z + q.z) >= FREE_H:
			return false
	return true


func _in_harbor(x: float, z: float) -> bool:
	for m: Dictionary in moorings:
		if Vector2(x - m.pos.x, z - m.pos.z).length() < HARBOR_R:
			return true
	return false


# ---------- Automaattiajo ----------

## Piste on laiturirakenteiden varoalueella (satamapaikan "avoid": Rect2-lista maailman x, z): reitti kiertää ne.
func _in_avoid(x: float, z: float) -> bool:
	for m: Dictionary in moorings:
		for r: Rect2 in m.get("avoid", []):
			if r.has_point(Vector2(x, z)):
				return true
	return false


## Piste p on riittävän kaukana rannasta reitille (säde r kaikkiin suuntiin syvää vettä).
func _clear_pt(x: float, z: float, r: float) -> bool:
	if _in_avoid(x, z):
		return false
	if _in_harbor(x, z):
		return Terrain.h(x, z) < FREE_H
	if Terrain.h(x, z) >= FREE_H - 0.3:
		return false
	for k in 8:
		var a := k * TAU / 8.0
		if Terrain.h(x + cos(a) * r, z + sin(a) * r) >= FREE_H:
			return false
	return true


## Satamapaikan idx lähestymispiste: laiturista poispäin, josta vene liukuu paikalleen.
func approach_point(idx: int) -> Vector2:
	var m: Dictionary = moorings[idx]
	var away := Vector2(m.pos.x - m.deck.x, m.pos.z - m.deck.z).normalized()
	return Vector2(m.pos.x, m.pos.z) + away * 8.0


## Vesireitti nykyisestä paikasta satamaan idx (A* ruudukossa, sitten suoristus). Tyhjä, jos reittiä ei löydy.
func plan_route(idx: int, from := Vector2.INF) -> Array:
	var start := Vector2(global_position.x, global_position.z) if from == Vector2.INF else from
	var goal := approach_point(idx)
	var lo := start.min(goal) - Vector2.ONE * 320.0
	var hi := start.max(goal) + Vector2.ONE * 320.0
	var i0 := floori(lo.x / ROUTE_CELL)
	var j0 := floori(lo.y / ROUTE_CELL)
	var w := ceili(hi.x / ROUTE_CELL) - i0 + 1
	var h := ceili(hi.y / ROUTE_CELL) - j0 + 1
	var g := AStarGrid2D.new()
	g.region = Rect2i(i0, j0, w, h)
	g.cell_size = Vector2.ONE * ROUTE_CELL
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	for j in h:
		for i in w:
			var c := Vector2i(i0 + i, j0 + j)
			if not _clear_pt(c.x * ROUTE_CELL, c.y * ROUTE_CELL, 6.0):
				g.set_point_solid(c, true)
	var cs := Vector2i(roundi(start.x / ROUTE_CELL), roundi(start.y / ROUTE_CELL))
	var cg := Vector2i(roundi(goal.x / ROUTE_CELL), roundi(goal.y / ROUTE_CELL))
	for c: Vector2i in [cs, cg]:
		if not g.region.has_point(c):
			return []
		g.set_point_solid(c, false)
	var path: PackedVector2Array = g.get_point_path(cs, cg)
	if path.is_empty():
		return []
	# Suoristus: hypätään pisteestä kauimmaiseen pisteeseen, jolle suora väli on riittävän syvää vettä.
	var out: Array = [start]
	var i := 0
	var pts: Array = [start]
	pts.append_array(Array(path).slice(1, path.size() - 1))
	pts.append(goal)
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not _line_clear(pts[i], pts[j]):
			j -= 1
		out.append(pts[j])
		i = j
	return out


## Liukuminen satamapaikkaan ei kulje laiturirakenteiden läpi.
func _dock_line_clear(a: Vector2, b: Vector2) -> bool:
	for k in 8:
		var q := a.lerp(b, k / 8.0)
		if _in_avoid(q.x, q.y):
			return false
	return true


func _line_clear(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 3.0))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		if not _clear_pt(p.x, p.y, 5.0):
			return false
	return true


## Käynnistää automaattiajon satamaan idx. Satamapaikasta lähdettäessä vene liukuu ensin laiturista irti lähtöpisteeseen
## (kuten telakoinnissa), koska paikallaan olevalla veneellä ei voi kääntyä laiturin kupeessa. Palauttaa false, jos
## reittiä ei löydy.
func start_autopilot(idx: int) -> bool:
	var here := near_mooring()
	var depart := here >= 0 and Vector2(global_position.x - moorings[here].pos.x, global_position.z - moorings[here].pos.z).length() < 4.0
	var sp := approach_point(here) if depart else Vector2.INF
	var r := plan_route(idx, sp)
	if r.size() < 2:
		return false
	route = r
	_ri = 1
	_auto_to = idx
	if not depart:
		autopilot = true
		return true
	_docking = true
	speed = 0.0
	_turn_v = 0.0
	var from_pos := global_position
	var from_yaw := _yaw
	var d: Vector2 = route[1] - route[0]
	var to_yaw := atan2(-d.x, -d.y)
	var to_pos := Vector3(sp.x, 0.0, sp.y)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		global_position = from_pos.lerp(to_pos, k)
		_yaw = lerp_angle(from_yaw, to_yaw, k)
		rotation.y = _yaw, 0.0, 1.0, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.finished.connect(func() -> void:
		_docking = false
		_hist.clear()
		autopilot = driver != null)
	return true


func stop_autopilot() -> void:
	autopilot = false


## Mihin automaattiajo vie: satamaan, jossa vene ei ole: lähtösatamasta toiseen, avovedeltä toiseen kuin mistä lähdettiin.
func auto_target() -> int:
	var near := near_mooring()
	if near >= 0:
		return (near + 1) % moorings.size()
	return (from_mooring + 1) % moorings.size()


## Automaattiajo: x = kaasu 0..1, y = ohjaus. Seuraa reittiä tähtäyspisteellä, hidastaa käännöksissä ja perillä.
func _autopilot_inputs() -> Vector2:
	var p := Vector2(global_position.x, global_position.z)
	var rest := p.distance_to(route[route.size() - 1])
	while _ri < route.size() - 1 and p.distance_to(route[_ri]) < 5.0:
		_ri += 1
	var look := clampf(absf(speed) * 1.6, 7.0, 22.0)  # hitaalla vauhdilla lyhyt tähtäys: ahtaassa satamassa ei oikaista
	var ti := _ri
	while ti < route.size() - 1 and p.distance_to(route[ti]) < look:
		ti += 1
	var d: Vector2 = route[ti] - p
	var err := wrapf(atan2(-d.x, -d.y) - _yaw, -PI, PI)
	var v := AUTO_SPEED * (1.0 - 0.8 * minf(absf(err) / 0.8, 1.0))
	if rest < 70.0:
		v = minf(v, maxf(3.0, rest * 0.18))
	# Perillä, kun satamapaikka on telakointietäisyydellä: telakointi liu'uttaa veneen paikalleen.
	var mp_: Dictionary = moorings[_auto_to]
	var mp2 := Vector2(mp_.pos.x, mp_.pos.z)
	if rest < 3.0 or (p.distance_to(mp2) < ARRIVE_R and _dock_line_clear(p, mp2)):
		autopilot = false
		arrived.emit(_auto_to)
		return Vector2(0.0, 0.0)
	return Vector2(clampf(v / MAX_SPEED, 0.0, 1.0) if speed < v + 0.5 else 0.0, clampf(err * 1.5, -1.0, 1.0))


## Satamapaikka, jonka luona vene on (alle DOCK_R), tai -1.
func near_mooring() -> int:
	var best := -1
	var bd := DOCK_R
	for i in moorings.size():
		var m: Dictionary = moorings[i]
		var d := Vector2(global_position.x - m.pos.x, global_position.z - m.pos.z).length()
		if d < bd:
			bd = d
			best = i
	return best


## Pelaaja veneen luona (alle 3,4 m veneen keskilinjasta): voi nousta kyytiin.
func can_board(p: Vector3) -> bool:
	if driver != null or passenger != null or remote or _docking:
		return false
	var f := _fwd()
	var a := global_position + f * (L * 0.5 - 0.5)
	var b := global_position - f * (L * 0.5 - 0.5)
	var q := Geometry3D.get_closest_point_to_segment(Vector3(p.x, 0, p.z), a, b)
	return Vector2(p.x - q.x, p.z - q.z).length() < 3.4 and absf(p.y - 0.7) < 1.6


func board(p: CharacterBody3D) -> void:
	driver = p
	autopilot = false
	from_mooring = maxi(at, 0)
	at = -1
	p.controls_enabled = false
	p._seated(true)
	p.vehicle = self
	p.vehicle_seat = 0
	p.pose = "Sitting_Idle"
	_cam.current = true
	_cam_ready = false
	# Starttimoottori ja V8 käyntiin; tyhjäkäynti häivytetään sen alta esiin.
	Sfx.play_on(self, "muskelivene_kaynnistys", -2.0)
	_engine.stream_paused = false
	_engine.volume_db = -30.0
	create_tween().tween_property(_engine, "volume_db", -6.0, 1.2).set_delay(0.8)
	_hist.clear()
	Sfx.play("cloth", -8.0)


## Telakoi satamapaikkaan idx: vene liukuu paikalleen, ja pelaaja nousee laiturille.
func dock(idx: int) -> void:
	if _docking or driver == null:
		return
	_docking = true
	speed = 0.0
	_turn_v = 0.0
	var m: Dictionary = moorings[idx]
	var from_pos := global_position
	var from_yaw := _yaw
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		global_position = from_pos.lerp(m.pos, k)
		_yaw = lerp_angle(from_yaw, m.yaw, k)
		rotation.y = _yaw, 0.0, 1.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.finished.connect(func() -> void:
		at = idx
		_tee_koydet(idx)
		_docking = false
		release(m.deck)
		docked.emit(idx))


## Istumapaikan slot paikka maailmassa (keinunta mukana): on_foot.gd _sit_in.
func seat_global(slot := 0) -> Vector3:
	return to_global(SEATS[slot] + Vector3(0, _body.position.y, 0))


func set_remote(on: bool) -> void:
	remote = on
	_net_pos = global_position
	_net_yaw = rotation.y
	_engine.stream_paused = not on and driver == null and passenger == null


## Tila verkkoon: [x, z, suunta, nopeus, kääntönopeus].
func net_state() -> Array:
	return [snappedf(global_position.x, 0.01), snappedf(global_position.z, 0.01), snappedf(_yaw, 0.01),
		snappedf(speed, 0.01), snappedf(_turn_v, 0.01)]


func net_apply(a: Array) -> void:
	_net_pos = Vector3(a[0], 0.0, a[1])
	_net_yaw = a[2]
	speed = a[3]
	_turn_v = a[4]


func _follow_net(delta: float) -> void:
	var k := 1.0 - exp(-10.0 * delta)
	var p := global_position
	if Vector2(p.x - _net_pos.x, p.z - _net_pos.z).length() > 8.0:
		k = 1.0
	global_position = Vector3(lerpf(p.x, _net_pos.x, k), 0.0, lerpf(p.z, _net_pos.z, k))
	_yaw = lerp_angle(_yaw, _net_yaw, k)
	rotation.y = _yaw
	_pitch = lerpf(_pitch, clampf(absf(speed) / MAX_SPEED, 0.0, 1.0) * 0.08, 1.0 - exp(-4.0 * delta))
	_roll = lerpf(_roll, clampf(_turn_v * speed * 0.045, -0.35, 0.35), 1.0 - exp(-4.0 * delta))


## Kyytiin toisen koneen ajamaan veneeseen paikalle slot.
func board_passenger(p: CharacterBody3D, slot: int) -> void:
	passenger = p
	passenger_seat = slot
	p.controls_enabled = false
	p._seated(true)
	p.vehicle = self
	p.vehicle_seat = slot
	p.pose = "Sitting_Idle"
	_cam.current = true
	_cam_ready = false
	_engine.stream_paused = false


## Kyydistä pois pisteeseen where (laiturille tai veneen viereen).
func leave_passenger(where: Vector3) -> void:
	var p := passenger
	passenger = null
	if p == null:
		return
	p.vehicle = null
	p._seated(false)
	p.pose = ""
	p.controls_enabled = true
	p.global_position = where + Vector3.UP * 0.2
	p.velocity = Vector3.ZERO
	p.rotation.y = _yaw
	p.activate_camera()
	_engine.stream_paused = driver == null


## Kuljettaja pois veneestä pisteeseen where (laiturille tai nollauksessa).
func release(where: Vector3) -> CharacterBody3D:
	var p := driver
	driver = null
	autopilot = false
	speed = 0.0
	_engine.stream_paused = true
	if p == null:
		return null
	p.vehicle = null
	p._seated(false)
	p.pose = ""
	p.controls_enabled = true
	p.global_position = where + Vector3.UP * 0.2
	p.velocity = Vector3.ZERO
	p.rotation.y = _yaw
	p.activate_camera()
	return p


## Ajo keskeytyy (R, hahmon vaihto): vene takaisin Äpätin satamaan ja kuljettaja laiturille.
func send_home() -> void:
	place(0)
	release(moorings[0].deck)


func _physics_process(delta: float) -> void:
	_t += delta
	_bump_cd -= delta
	if remote:
		_follow_net(delta)
		_finish(delta)
		return
	if driver == null or _docking:
		speed = move_toward(speed, 0.0, DRAG * 2.0 * delta)
		velocity = Vector3.ZERO
		_finish(delta)
		return
	var fwd_in := 0.0
	var turn_in := 0.0
	if autopilot:
		var a := _autopilot_inputs()
		fwd_in = a.x
		turn_in = a.y
	elif driver.controls_enabled == false and not Chat.typing:
		fwd_in = Input.get_axis("back", "forward")
		turn_in = Input.get_axis("right", "left")
	var drunk: float = driver.drunk()
	# Humala: ohjaus vaeltaa (kaksi aaltoa) ja välillä ratti nykäisee (kuten Normipäivän muskeliveneessä).
	var dd := clampf(drunk * 1.3, 0.0, 1.0)
	_yank_t -= delta
	if _yank_t <= 0.0:
		_yank_t = randf_range(2.0, 6.0) / (0.4 + dd)
		_yank = randf_range(0.6, 1.1) * (1.0 if randf() < 0.5 else -1.0) * dd if drunk > 0.3 and not autopilot else 0.0
	_yank = move_toward(_yank, 0.0, 1.6 * delta)
	var wob := (sin(_t * 0.8) * 0.6 + sin(_t * 1.9 + 1.1) * 0.4) * 0.6 * dd + _yank
	_throttle = fwd_in
	var target := fwd_in * (MAX_SPEED if fwd_in > 0.0 else REVERSE_SPEED)
	var rate := ACCEL if absf(fwd_in) > 0.1 else DRAG
	if fwd_in > 0.1 and speed > MAX_SPEED * 0.75:
		rate = ACCEL * 0.5  # huippuvauhdissa kiihtyvyys hiipuu
	var prev := speed
	speed = move_toward(speed, target, rate * delta)
	var accel := (speed - prev) / maxf(delta, 0.0001)
	# Ohjaus vähenee vauhdin kasvaessa vain hiukan, mutta paikallaan ei käännytä.
	var steer_k := clampf(absf(speed) / 3.0, 0.0, 1.0) * (1.0 - 0.35 * clampf(speed / MAX_SPEED, 0.0, 1.0))
	var sgn := 1.0 if speed >= -0.1 else -1.0
	_turn_v = lerpf(_turn_v, (turn_in + wob) * TURN * steer_k * sgn, 1.0 - exp(-3.5 * delta))
	var new_yaw := _yaw + _turn_v * delta
	var f := Vector3(-sin(new_yaw), 0, -cos(new_yaw))
	var new_pos := global_position + f * speed * delta
	if free_at(new_pos, new_yaw):
		_yaw = new_yaw
		rotation.y = _yaw
		velocity = f * speed
		move_and_slide()
		if get_slide_collision_count() > 0 and absf(speed) > 1.5:
			_bump("Kolahti laituriin.")
			speed *= 0.4
		_blocked_t = 0.0
		_hist.append([global_position, _yaw])
		if _hist.size() > 10:
			_hist.pop_front()
	else:
		velocity = Vector3.ZERO
		if absf(speed) > 1.5:
			_bump("Liian matalaa. Vene pysyy syvässä vedessä.")
		speed = -speed * 0.25
		_turn_v = 0.0
		_blocked_t += delta
		if _blocked_t > 4.0 and _hist.is_empty():  # ei vapaata asentoa tallessa: vene takaisin lähtösatamaan
			autopilot = false
			place(from_mooring)
			at = -1
			_blocked_t = 0.0
		elif _blocked_t > 1.5 and not _hist.is_empty():  # jumi: takaisin vanhaan vapaaseen asentoon
			var h: Array = _hist[0]
			global_position = h[0]
			_yaw = h[1]
			rotation.y = _yaw
			speed = 0.0
			_blocked_t = 0.0
	global_position.y = 0.0
	# Pitch: kiihdytyksessä keula nousee, liukutasolle päästessä laskee.
	var frac := clampf(absf(speed) / MAX_SPEED, 0.0, 1.0)
	var plane := clampf((absf(speed) - 4.0) / 9.0, 0.0, 1.0)
	var tp := clampf(accel * 0.012, -0.06, 0.12) + sin(plane * PI) * 0.1 + frac * 0.03
	_pitch = lerpf(_pitch, tp, 1.0 - exp(-4.0 * delta))
	var troll := clampf(_turn_v * speed * 0.045, -0.35, 0.35) + sin(_t * 1.3) * 0.015 * drunk
	_roll = lerpf(_roll, troll, 1.0 - exp(-4.0 * delta))
	_finish(delta)


func _bump(text: String) -> void:
	if _bump_cd > 0.0:
		return
	_bump_cd = 0.8
	_shake = clampf(absf(speed) / 10.0, 0.2, 1.0)
	Sfx.play_on(self, "body_fall", -6.0, 0.8)
	if game != null:
		game.toast(text, 2.0)


## Kuljettaja paikalleen, vene keinuu, potkuri ja ratti pyörivät, ääni ja kamera.
func _finish(delta: float) -> void:
	var bob := sin(_t * 1.6) * 0.025 * (1.0 - clampf(speed / 8.0, 0.0, 0.8))
	var lift := clampf((absf(speed) - 4.0) / 9.0, 0.0, 1.0) * 0.18
	_body.position = Vector3(0, 0.05 + bob + lift, 0)
	_body.rotation = Vector3(_pitch + sin(_t * 1.1) * 0.01, 0, _roll + sin(_t * 0.9) * 0.012)
	(_parts.prop as Node3D).rotation.z += (6.0 + absf(speed) * 3.0) * delta * 3.0
	_ratti = lerpf(_ratti, _turn_v * 2.5, 1.0 - exp(-8.0 * maxf(delta, 0.001)))
	var kaasu := 0.0
	if driver != null and not _docking:
		kaasu = _throttle
	_kaasu = lerpf(_kaasu, kaasu, 1.0 - exp(-6.0 * maxf(delta, 0.001)))
	Malli.ohjaa(_parts, _ratti, _kaasu, absf(speed) * 3.6 / 80.0)
	_kadet()
	_kiinnitys()
	var rider: CharacterBody3D = driver if driver != null else passenger
	if rider != null:
		if rider.is_player:
			_shake = maxf(0.0, _shake - delta * 2.5)
			var rs: Vector3 = SEATS[0] if rider == driver else SEATS[passenger_seat]
			var eye := to_global(Vector3(rs.x, 1.5, SEAT_Z - 0.05))
			_cam.fov = lerpf(_cam.fov, 66.0 + 12.0 * clampf(absf(speed) / MAX_SPEED, 0.0, 1.0), 1.0 - exp(-3.0 * delta))
			CamCtl.update_camera(_cam, self, eye, 9.5, 4.0, absf(speed) > 1.0, delta, not _cam_ready,
				Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.25)
			_cam_ready = true
	var sp := absf(speed)
	(_parts.wake as CPUParticles3D).emitting = sp > 1.0
	(_parts.wake as CPUParticles3D).initial_velocity_max = 1.0 + sp * 0.2
	for k in ["spray_l", "spray_r"]:
		var p: CPUParticles3D = _parts[k]
		p.emitting = sp > 5.0
		p.initial_velocity_min = 1.0 + sp * 0.12
		p.initial_velocity_max = 2.0 + sp * 0.2
	_splash_t -= delta
	if sp > 6.0 and _splash_t <= 0.0:
		_splash_t = lerpf(0.9, 0.35, clampf(sp / MAX_SPEED, 0.0, 1.0))
		Sfx.play_on(self, "airo_kova", -11.0, randf_range(0.9, 1.15))
	if driver != null and game != null and game.mp.online() and not remote:
		_send_t -= delta
		if _send_t <= 0.0:
			_send_t = 1.0 / 12.0
			game.mp.send({"t": "vene_s", "s": net_state()})
	if rider != null or remote:
		var k := clampf(sp / MAX_SPEED, 0.0, 1.0)
		Moottori.kierrokset(_engine, lerpf(_engine.pitch_scale, 1.0 + 2.1 * k + 0.45 * absf(_throttle), 1.0 - exp(-4.0 * delta)))
