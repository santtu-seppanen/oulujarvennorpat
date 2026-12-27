extends CharacterBody3D
## Hahmo jalan: W/S eteen/taakse, A/D kääntyy, Shift juoksee, välilyönti hyppää. Kamera takaa (CamCtl).
## Vedessä kahlataan (hitaampi, roiskeet) ja syvässä uidaan: pää pysyy pinnalla, Shift ui nopeammin.
## Samaa hahmoa ohjaa joko pelaaja (näppäimet) tai tietokone (brain = ai.gd, samat syötteet). Hahmo voi myös
## istua penkillä (sit_at), olla sisällä saunassa tai mökissä (set_hidden_inside) ja soutaa kumivenettä (boat).

const Ote := preload("res://scripts/ote.gd")
const B := preload("res://scripts/build.gd")
const Looks := preload("res://scripts/looks.gd")
const Porukka := preload("res://scripts/porukka.gd")
const Terrain := preload("res://scripts/terrain.gd")
const Chat := preload("res://scripts/chat.gd")
const Mokki := preload("res://scripts/mokki.gd")
const Happybeach := preload("res://scripts/happybeach.gd")

const WALK := 2.3
const RUN := 5.4
## Juoksu kuluttaa kuntoa: täydellä kunnolla jaksaa juosta noin 20 s.
const RUN_DRAIN := 5.0
const TURN := 2.6
const GRAVITY := 20.0
const JUMP_SPEED := 6.5
const SWIM := 1.1
const SWIM_FAST := 1.9
const SWIM_DRAIN := 3.0
## Uidaan, kun vettä on yli tämän verran (m): silloin pelaaja kelluu niin, että pää on pinnalla.
const SWIM_DEPTH := 1.35
const FLOAT_Y := -1.25  # vartalon juuren korkeus vedenpinnasta uidessa
## Humala (promilleina): ohjaus heittelee ja raskaassa humalassa ohjaus välillä kääntyy (täysi heittely DRUNK_MAX:ssa),
## ja OUT:sta ylöspäin sammutaan, kunnes humala laskee alle DRUNK_MAX:n.
const DRUNK_MAX := 3.0
const OUT := 3.6
const SOBER_RATE := 0.004  # promillea sekunnissa (1 ‰ haihtuu noin neljässä minuutissa)

var controls_enabled := true
var world: Node3D
var look: Dictionary = Looks.PLAYER
var display_name := ""
## Porukan jäsen (Porukka.CREW-indeksi) tai -1. Porukalla vaatetus vaihtuu: mökillä alasti, Happy Beachillä puettuna.
var crew_index := -1
var dressed := false
## Konttaus (majavapallo.gd): asetettuna hahmo liikkuu nelinkontin hitaasti (CRAWL_SPEED), ei juokse eikä hyppää, ja
## ohjaaja asettaa asennon joka ruutu (crawl.crawl_pose(self, delta)). null = tavallinen kävely.
var crawl: Object = null
const CRAWL_SPEED := 1.15
var is_player := true
var brain: RefCounted = null  # ai.gd: kun asetettu, syötteet tulevat siltä
## Moninpeli: hahmoa ohjataan toisella koneella, tila tulee verkosta (net_apply) ja tässä vain näytetään.
var remote := false
var pose := ""  # tekoälyn asento paikallaan (Sitting_Idle, Idle_Talking, ...)
var airborne := false
var boat: CharacterBody3D = null
var hidden_inside := false
## Istuu ajoneuvossa (muskelivene.gd): paikka ja suunta tulevat ajoneuvolta (seat_global). Kyydissä oma törmäyskerros
## pois, ettei istuja työnnä venettä (vene törmää kerrokseen 1).
var vehicle: Node3D = null:
	set(v):
		if v != null and vehicle == null:
			_veh_layer = collision_layer
			collision_layer = 0
		elif v == null and vehicle != null:
			collision_layer = _veh_layer
		vehicle = v
var _veh_layer := 1
var vehicle_seat := 0  # istumapaikka ajoneuvossa (0 = kuljettaja)
## Oma pyyhe lanteilla (pyyhkeet.gd); vaatteet päällä ei pyyhettä.
var towel := false:
	set(v):
		towel = v and not dressed
		if _body != null:
			_body.towel = crew_index if towel else -1
var fishing := false  # kalastus.gd ohjaa kädet (vapa) myös kumiveneessä
var view_override_on := false  # minipelin kuvakulma (view_override) kameran tilalle
var view_override := Transform3D()
## Tekoäly on menossa istumaan tähän paikkaan (mokki.gd free_seat: muut eivät valitse sitä).
var claimed_seat := Vector3.INF
var surface := Terrain.FOREST
var speed := 0.0
var stamina := 100.0
var exhausted := false
var swimming := false
## Veden syvyys pelaajan kohdalla (0 = kuivalla tai laiturilla).
var water_depth := 0.0
var on_wood := false
var promille := 0.0
var drinks := 0
var _drunk_t := 0.0
var _drink_t := 0.0

var _body: Node3D
var _cam: Camera3D
var _cam_ready := false
var _step_t := 0.0
var _breath_t := 0.0
var _shape: CollisionShape3D
var _mask := 0  # törmäysmaski seistessä (istuessa 0)
var _slide := Vector3.ZERO  # vartalon liukuma paikalleen istuttaessa ja noustessa (paikallinen siirtymä)
var _label: Label3D
var _net_pos := Vector3.ZERO
var _net_rot := 0.0
var _net_throttle := 0.0
var _net_steer := 0.0


func _ready() -> void:
	collision_mask |= Terrain.COLLISION_LAYER
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.35
	_mask = collision_mask
	_shape = B.capsule_shape(0.3, 1.8)
	add_child(_shape)
	_body = Looks.make(self, look)
	_cam = Camera3D.new()
	_cam.fov = 70.0
	_cam.far = 9000.0
	_cam.top_level = true
	add_child(_cam)
	if display_name != "":
		_label = B.guide(self, display_name, Vector3(0, 2.15, 0), 48, Color(1, 0.95, 0.75))


func body() -> Node3D:
	return _body


## Vaatteet päälle (ylämökissä ennen Happy Beachille lähtöä) tai pois (takaisin mökillä): malli vaihdetaan paikallaan.
func set_dressed(on: bool) -> void:
	if crew_index < 0 or on == dressed:
		return
	dressed = on
	towel = false
	look = Porukka.dressed(crew_index) if on else Porukka.look(crew_index)
	if _body != null:
		_body.restyle(look)
		Porukka.decorate(crew_index, _body)


func activate_camera() -> void:
	_cam.current = true
	_cam_ready = false


# --- Syötteet: näppäimet tai tekoäly --------------------------------------------------------------------------

func input_throttle() -> float:
	if remote:
		return _net_throttle
	if brain != null:
		return brain.throttle
	if Chat.typing:
		return 0.0
	return Input.get_axis("back", "forward")


func input_steer() -> float:
	if remote:
		return _net_steer
	if brain != null:
		return brain.steer
	if Chat.typing:
		return 0.0
	return Input.get_axis("right", "left")


func _input_fast() -> bool:
	if brain != null:
		return brain.fast
	return Input.is_key_pressed(KEY_SHIFT) and not Chat.typing


func _input_jump() -> bool:
	if brain != null:
		return brain.jump
	return Input.is_action_just_pressed("jump") and not Chat.typing


## Kunnon kulutus ja palautuminen.
func tire(exerting: bool, resting: bool, delta: float, drain: float) -> void:
	if exerting:
		stamina = maxf(0.0, stamina - drain * delta)
		if stamina <= 0.0:
			exhausted = true
	else:
		stamina = minf(100.0, stamina + (22.0 if resting else 12.0) * delta)
		if exhausted and stamina >= 35.0:
			exhausted = false
	if exhausted and is_player:
		_breath_t -= delta
		if _breath_t <= 0.0:
			_breath_t = 0.75
			Sfx.play("whoosh", -10.0, 0.5)


func _sound(snd: String, vol: float, pitch: float) -> void:
	if is_player:
		Sfx.play(snd, vol, pitch)
	elif _cam_dist() < 25.0:
		Sfx.play_on(self, snd, vol - 4.0, pitch)


func _cam_dist() -> float:
	var cam := get_viewport().get_camera_3d()
	return cam.global_position.distance_to(global_position) if cam != null else INF


# --- Istuminen, sisällä olo ja vene ---------------------------------------------------------------------------

## Istuu penkille kohdassa seat (penkin keskikohta lattiatasolla), kasvot kohti pistettä face.
func sit_at(seat: Vector3, face: Vector3) -> void:
	var d := face - seat
	var from := global_position
	rotation.y = atan2(-d.x, -d.z)
	global_position = seat - Vector3(d.x, 0, d.z).normalized() * 0.08
	_slide_from(from)
	velocity = Vector3.ZERO
	speed = 0.0
	pose = "Sitting_Idle"
	claimed_seat = Vector3.INF
	_seated(true)


## Istuva ei itse törmää mihinkään (penkki ja lauteet saavat olla kapselin sisällä), mutta muut törmäävät
## häneen: kukaan ei kävele istuvan läpi.
func _seated(on: bool) -> void:
	if on and collision_mask != 0:
		_mask = collision_mask
		collision_mask = 0
	elif not on and collision_mask == 0:
		collision_mask = _mask


## Nousee seisomaan: penkiltä askel taaksepäin pöydästä, lauteilta (forward) eteenpäin alas. Jos siinä on joku
## tai jotain, noustaan sivulle tai pidemmälle.
func stand_up(forward := false) -> void:
	var fwd := -global_transform.basis.z
	var side := global_transform.basis.x
	var first := fwd if forward else -fwd
	var to := global_position + first * 0.45
	var found := false
	for d: Vector3 in [first, side, -side, -first]:
		for dist: float in [0.45, 0.7]:
			var q := global_position + d * dist
			if _free_at(q + Vector3.UP * 0.05):
				to = q
				found = true
				break
		if found:
			break
	var from := global_position
	global_position = to + Vector3.UP * 0.05
	_slide_from(from)
	velocity = Vector3.ZERO
	pose = ""
	_seated(false)
	_shape.disabled = hidden_inside


## Paikka vaihtui suoraan (istuminen, nousu): vartalo liukuu vanhasta paikasta uuteen eikä hyppää.
func _slide_from(from: Vector3) -> void:
	var off := global_transform.basis.inverse() * (from - global_position)
	_slide = off if off.length() < 2.5 else Vector3.ZERO


## Mahtuuko hahmo seisomaan kohtaan p (jalat): ei seinää, kalustetta eikä toista hahmoa.
func _free_at(p: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.27
	cap.height = 1.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), p + Vector3.UP * 0.85)
	q.collision_mask = _mask
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Saunassa tai mökissä: näkymätön eikä törmää.
func set_hidden_inside(on: bool) -> void:
	hidden_inside = on
	visible = not on
	_shape.disabled = on
	velocity = Vector3.ZERO


func enter_boat(b: CharacterBody3D) -> void:
	boat = b
	b.rower = self
	add_collision_exception_with(b)
	b.add_collision_exception_with(self)
	_shape.disabled = true
	pose = ""
	speed = 0.0


## Nousee veneestä sen viereen: laiturille tai rantaan, jos lähellä, muuten veteen.
func leave_boat() -> void:
	var b := boat
	if b == null:
		return
	b.rower = null
	boat = null
	_body.clear_ik()
	_body.set_override("spine_01", Vector3.RIGHT, 0.0)
	_body.rotation.y = 0.0
	_body.position = Vector3.ZERO
	var best := b.global_position + b.global_transform.basis.x * 1.1
	var space := get_world_3d().direct_space_state
	var top := -INF
	for k in 12:
		var a := TAU * k / 12.0
		var off := Vector3(cos(a), 0, sin(a)) * 1.3
		var from := b.global_position + off + Vector3.UP * 3.0
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0)
		q.exclude = [b.get_rid(), get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and hit.position.y > top:
			top = hit.position.y
			best = hit.position
	global_position = best + Vector3.UP * 0.1
	velocity = Vector3.ZERO
	_shape.disabled = false
	remove_collision_exception_with(b)
	b.remove_collision_exception_with(self)
	_sound("water", -6.0, 1.2)


## Istuu ajoneuvon penkillä (kuljettaja): ajoneuvo ohjaa paikkaa ja kameraa, hahmo vain istuu.
func _sit_in(delta: float) -> void:
	global_position = vehicle.seat_global(vehicle_seat)
	rotation.y = vehicle.rotation.y
	velocity = Vector3.ZERO
	pose = "Sitting_Idle"
	surface = Terrain.WATER
	water_depth = 0.0
	swimming = false
	_body.rotation.y = 0.0
	_body.play("Sitting_Idle", 0.3)
	tire(false, true, delta, 1.5)


func _ride(delta: float) -> void:
	var seat: Vector3 = boat.global_transform * boat.SEAT
	global_position = seat
	rotation.y = boat.rotation.y
	velocity = Vector3.ZERO
	surface = Terrain.WATER
	water_depth = 0.0
	swimming = false
	_body.rotation.y = PI  # soutaja istuu kasvot perään
	_body.play("Sitting_Idle", 0.3)
	var hull: Node3D = boat._hull
	var rowing := not fishing and (absf(input_throttle()) > 0.05 or absf(input_steer()) > 0.05)
	var ph: float = boat.phase if rowing else -1.0
	for s: float in [1.0, -1.0]:
		var h: Vector3 = hull.global_transform * boat.handle_pos(s, ph, input_steer())
		var target := _body.to_local(h)
		var side := "l" if s > 0.0 else "r"
		var pole := target + Vector3(0.45 * (1.0 if side == "l" else -1.0), -0.35, 0.1)
		if not fishing:
			# Airon varsi kämmenessä: kämmen päältä, sormet perää kohti.
			var oar: Vector3 = _body.global_transform.basis.inverse() * (hull.global_transform.basis * Vector3(boat.OARLOCK.x * s - boat.handle_pos(s, ph, input_steer()).x, 0.0, 0.0))
			Ote.tartu(_body, "_" + side, 0.022, target, oar.normalized(), Vector3.DOWN, Vector3(0, 0, -1), pole)
		# Jalat ojennettuina pohjalle perää kohti, polvet koukussa (istuma-asennon sääret menisivät pohjan läpi).
		_body.set_ik("leg_" + side, "thigh_" + side, "calf_" + side, "foot_" + side,
			_body.to_local(hull.global_transform * boat.foot_pos(s)), _body.to_local(hull.global_transform * boat.knee_pole(s)))
	_body.set_override("spine_01", Vector3.RIGHT, -boat.lean(ph, input_steer()))
	tire(rowing, not rowing, delta, 1.5)
	if is_player:
		_update_camera(delta)


# --- Fysiikka -------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if remote:
		_puppet(delta)
		return
	_drunk_t += delta
	promille = maxf(0.0, promille - SOBER_RATE * delta)
	if _drink_t > 0.0:
		_drink_t -= delta
		if _drink_t <= 0.0 and pose == "Interact":
			pose = ""
	if brain != null and controls_enabled:
		brain.think(delta)
	if vehicle != null:
		_sit_in(delta)
		return
	if boat != null:
		_ride(delta)
		return
	if hidden_inside:
		return
	# Istuessa oma törmäys on pois (sit_at); kun asento vaihtuu muuten kuin stand_up:lla, se palautetaan.
	if not pose.begins_with("Sitting"):
		_seated(false)
		_shape.disabled = false
	var p := global_position
	surface = Terrain.surface(p.x, p.z)
	var level: float = world.water_level_at(p.x, p.z) if world != null else 0.0
	var ground := Terrain.h(p.x, p.z)
	# Laiturilla ja terassilla seistään rakenteen päällä: syvyys jalkojen alta.
	if is_on_floor() and p.y > ground + 0.15:
		ground = p.y
	water_depth = maxf(0.0, level - ground) if not is_nan(level) else 0.0
	swimming = water_depth > SWIM_DEPTH

	_drunk_pose()
	var throttle := 0.0
	var steer := 0.0
	var fast := false
	var jump_pressed := false
	if controls_enabled and pose != "Sammunut":
		throttle = input_throttle()
		steer = input_steer()
		fast = _input_fast() and throttle > 0.0 and not exhausted
		jump_pressed = _input_jump() and not swimming
		if brain == null and promille > 0.3:
			var d := drunk()
			# Ohjaus heittelee ja pyörii omia aikojaan; raskaassa humalassa välillä väärään suuntaan.
			steer += (sin(_drunk_t * 1.3) * 0.6 + sin(_drunk_t * 2.9 + 1.0) * 0.4) * d * 1.3
			if absf(throttle) > 0.1:
				steer += sin(_drunk_t * 0.5 + 2.0) * d * 0.8
			if d > 0.6 and sin(_drunk_t * 0.37) > 0.8:
				steer = -steer
			throttle *= 1.0 - 0.45 * d * absf(sin(_drunk_t * 0.7))
			fast = fast and d < 0.6  # kännissä ei juosta
			jump_pressed = jump_pressed and d < 0.75
	if pose.begins_with("Sitting"):
		throttle = 0.0
		steer = 0.0
		jump_pressed = false
	if crawl != null:
		fast = false
		jump_pressed = false
	# Happy Beachin sisällä liike on maailman akseleilla kiinteän yläkameran mukaan (kuten Normipäivän Siitarissa).
	var td := _top_down()
	var td_dir := Vector3.ZERO
	if td:
		var dv := Vector2.ZERO if Chat.typing or not controls_enabled else Vector2(Input.get_axis("left", "right"), Input.get_axis("forward", "back"))
		if pose.begins_with("Sitting") or pose == "Sammunut":
			dv = Vector2.ZERO
		td_dir = Vector3(-dv.x, 0, -dv.y).limit_length(1.0)
		throttle = td_dir.length()
		steer = 0.0
		if td_dir.length() > 0.1:
			rotation.y = lerp_angle(rotation.y, B.yaw_to(td_dir), 1.0 - exp(-14.0 * delta))
	rotation.y += steer * TURN * delta
	var fwd := -global_transform.basis.z

	if swimming:
		tire(fast, false, delta, SWIM_DRAIN)
		var want := throttle * (SWIM_FAST if fast else SWIM)
		if throttle < 0.0:
			want *= 0.5
		speed = move_toward(speed, want, 3.0 * delta)
		velocity.x = fwd.x * speed
		velocity.z = fwd.z * speed
		# Kelluu: vartalo hakeutuu pinnan alle niin, että pää jää pinnalle.
		velocity.y = clampf((level + FLOAT_Y - p.y) * 4.0, -3.0, 3.0)
		move_and_slide()
		airborne = false
		_animate(delta)
		_update_camera(delta)
		return

	var running := fast
	tire(running, absf(speed) < 0.2, delta, RUN_DRAIN)
	var gmul := 1.0
	if water_depth > 0.05:
		gmul = clampf(1.0 - water_depth * 0.55, 0.35, 1.0)  # kahlaus
	elif surface == Terrain.BOG and not on_wood:
		gmul = 0.75
	elif surface == Terrain.SAND and not on_wood:
		gmul = 0.9
	var want := throttle * (RUN if running else WALK) * gmul
	if crawl != null:
		want = throttle * CRAWL_SPEED * gmul
	if throttle < 0.0:
		want *= 0.6
	speed = move_toward(speed, want, 12.0 * delta)
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	if crawl != null and brain != null and controls_enabled and "side" in brain:
		# Konttaava tietokoneen hahmo voi siirtyä sivuttain (majavapallo.gd CrawlBrain: häntä pallon kohdalle).
		var right := global_transform.basis.x
		velocity += Vector3(right.x, 0, right.z) * clampf(float(brain.side), -1.0, 1.0) * CRAWL_SPEED * 0.7
	if td and td_dir.length() > 0.1:
		velocity.x = td_dir.normalized().x * absf(speed)
		velocity.z = td_dir.normalized().z * absf(speed)
	# Humalassa horjutaan sivuttain.
	if brain == null and controls_enabled and promille > 0.3:
		var side := Vector3(-fwd.z, 0, fwd.x)
		var lurch := sin(_drunk_t * 0.9) * 0.7 + sin(_drunk_t * 2.3 + 0.5) * 0.3
		velocity += side * lurch * drunk() * (0.6 + absf(speed) * 0.35)
	if pose == "Sammunut":
		velocity.x = 0.0
		velocity.z = 0.0
	if pose.begins_with("Sitting"):
		velocity = Vector3.ZERO
	elif is_on_floor():
		velocity.y = JUMP_SPEED if jump_pressed else 0.0
		if jump_pressed:
			_sound("whoosh", -8.0, 1.4)
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	speed = Vector2(velocity.x, velocity.z).dot(Vector2(fwd.x, fwd.z))
	on_wood = false
	for i in get_slide_collision_count():
		var col := get_slide_collision(i).get_collider()
		if col != null and col.has_meta("puu"):
			on_wood = true
	airborne = not is_on_floor()
	_animate(delta)
	_update_camera(delta)


## Pelaaja kävelee Happy Beachin sisällä: kiinteä kamera ylhäältä ja liike maailman akseleilla.
func _top_down() -> bool:
	return is_player and brain == null and not remote and boat == null and Happybeach.in_building(global_position)


## Humala 0..1 (1 = täysi heittely).
func drunk() -> float:
	return clampf(promille / DRUNK_MAX, 0.0, 1.0)


## Olut tai viina: promille kasvaa, hahmo ottaa huikan.
func drink(amount: float) -> void:
	promille += amount
	drinks += 1
	if pose == "" or pose == "Interact":
		pose = "Interact"
		_drink_t = 1.1
	_sound("glass", -8.0, randf_range(0.9, 1.15))


## Humalan asento: sammuminen (ei koske istumista tai tekoälyn asentoja).
func _drunk_pose() -> void:
	if pose != "" and pose != "Sammunut" and pose != "Interact":
		return
	if promille >= OUT:
		if pose != "Sammunut":
			_sound("body_fall", -4.0, 1.0)
		pose = "Sammunut"
	elif pose == "Sammunut" and promille >= DRUNK_MAX:
		pass  # herätään vasta, kun humala on laskenut alle täyden heittelyn rajan
	elif pose == "Sammunut":
		pose = ""


## Kameran heilunta humalassa.
func drunk_shake() -> Vector3:
	var d := drunk()
	if d < 0.05 or brain != null:
		return Vector3.ZERO
	return Vector3(sin(_drunk_t * 0.8), sin(_drunk_t * 1.1) * 0.5, cos(_drunk_t * 0.7)) * 0.35 * d


## Animaatio ja askeläänet nopeuden, asennon ja pinnan mukaan: sama omalle, tekoälyn ja verkon hahmolle.
func _animate(delta: float) -> void:
	var s := absf(speed)
	if crawl != null and not swimming:
		crawl.crawl_pose(self, delta)
		return
	var lying := pose == "Sammunut" and not swimming
	_body.mood = "nukkuu" if lying else "neutraali"
	_body.rotation.x = -PI * 0.5 if lying else 0.0
	_slide = _slide.move_toward(Vector3.ZERO, delta * 3.0)
	_body.position = _slide + Vector3.UP * (0.16 if lying else 0.0)
	if swimming:
		_body.play("Swim_Fwd" if s > 0.2 else "Swim_Idle", 0.3, maxf(0.6, s / SWIM))
		_step_t += delta
		if _step_t > (0.9 if s > 0.2 else 2.2):
			_step_t = 0.0
			_sound("water", -12.0 if s > 0.2 else -18.0, randf_range(1.1, 1.4))
		return
	if pose == "Sammunut":
		_body.play("Idle", 0.5, 0.3)
		return
	if pose != "" and s < 0.2:
		_body.play(pose, 0.35)
	elif airborne and not pose.begins_with("Sitting"):
		_body.play("Jump", 0.1)
	elif s < 0.2:
		_body.play("Idle", 0.25)
	elif s < 2.8:
		_body.play("Walk", 0.2, signf(speed) * s / 1.6)
	else:
		_body.play("Sprint", 0.2, s / 6.0)
	# Askeleet pinnan mukaan; laiturilla ja terassilla puuta, vedessä loiskahdukset.
	_step_t += s * delta
	var stride := 0.75 if s < 2.8 else 1.4
	if _step_t > stride:
		_step_t = 0.0
		if water_depth > 0.05 or (surface == Terrain.BOG and not on_wood):
			_sound("water", -9.0, randf_range(1.4, 1.8))
		var step := "step_hard" if on_wood or surface in [Terrain.ROAD, Terrain.ROCK, Terrain.FILL] else "step_grass"
		_sound(step, -8.0 + (3.0 if s > 2.8 else 0.0), randf_range(0.9, 1.1))


# --- Moninpeli ------------------------------------------------------------------------------------------------

func set_remote(on: bool) -> void:
	remote = on
	_seated(false)
	_net_pos = global_position
	_net_rot = rotation.y
	_net_throttle = 0.0
	_net_steer = 0.0


## Tila verkkoon: [hahmo, x, y, z, suunta, nopeus, liput, asento, kaasu, kääntö]; liput 1 ui, 2 ilmassa,
## 4 sisällä, 8 veneessä, 16 puettuna, 32 pyyhe lanteilla.
func net_state(index: int) -> Array:
	var p := global_position
	var f := (1 if swimming else 0) | (2 if airborne else 0) | (4 if hidden_inside else 0) | (8 if boat != null else 0) | (16 if dressed else 0) | (32 if towel else 0)
	var th := input_throttle() if controls_enabled else 0.0
	var st := input_steer() if controls_enabled else 0.0
	return [index, snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(rotation.y, 0.01),
		snappedf(speed, 0.01), f, pose, snappedf(th, 0.01), snappedf(st, 0.01)]


## Toisen koneen lähettämä tila (net_state); veneeseen nousu ja siitä poistuminen hoidetaan moninpeli.gd:ssä.
func net_apply(a: Array) -> void:
	_net_pos = Vector3(a[1], a[2], a[3])
	_net_rot = a[4]
	speed = a[5]
	var f := int(a[6])
	swimming = f & 1 != 0
	airborne = f & 2 != 0
	if (f & 4 != 0) != hidden_inside:
		set_hidden_inside(f & 4 != 0)
	pose = a[7]
	set_dressed(f & 16 != 0)
	if towel != (f & 32 != 0):
		towel = f & 32 != 0
	_net_throttle = a[8]
	_net_steer = a[9]


## Verkon hahmo: liukuu kohti viimeisintä tilaa, animaatio ja äänet paikallisesti.
func _puppet(delta: float) -> void:
	if boat != null:
		_ride(delta)
		return
	if hidden_inside:
		return
	var k := 1.0 - exp(-12.0 * delta)
	if global_position.distance_to(_net_pos) > 4.0:
		global_position = _net_pos
	else:
		global_position = global_position.lerp(_net_pos, k)
	rotation.y = lerp_angle(rotation.y, _net_rot, k)
	velocity = Vector3.ZERO
	var p := global_position
	surface = Terrain.surface(p.x, p.z)
	var ground := Terrain.h(p.x, p.z)
	on_wood = p.y > ground + 0.15 and not airborne
	var level: float = world.water_level_at(p.x, p.z) if world != null else 0.0
	water_depth = maxf(0.0, level - (p.y if on_wood else ground)) if not is_nan(level) else 0.0
	_animate(delta)


func _update_camera(delta: float) -> void:
	if not is_player:
		return
	var eye: Vector3 = _body.to_global(_body.bone_position("Head")) + Vector3.UP * 0.08
	# Minipelin oma kuvakulma (esim. korttipöytä ylhäältä): liukuu paikalleen.
	if view_override_on:
		_cam.cull_mask = 0xFFFFF
		_cam.near = 0.05
		_cam.global_transform = _cam.global_transform.interpolate_with(view_override, 1.0 - exp(-6.0 * delta))
		_cam_ready = true
		return
	# Alamökin sisällä kamera katsoo jyrkästi ylhäältä katon läpi (katto piiloutuu, mokki.update_roofs);
	# ahtaassa huoneessa takaa seuraava kamera painuisi pelaajan selkään.
	if _top_down():
		# Siitarin kuvakulma: kamera ylhäältä lahden puolelta, katse kohti tietä (baaritiski ruudun yläreunassa).
		_cam.cull_mask = 0xFFFFF
		_cam.near = 0.1
		_cam.fov = 60.0
		_cam.global_position = global_position + Vector3(0, 10.0, -5.5) + drunk_shake() * 0.2
		_cam.look_at(global_position + Vector3.UP * 0.8, Vector3.UP)
		_cam_ready = true
		return
	var inside := (Mokki.room_at(global_position) != "" or Mokki.in_cabin(global_position)
		or Happybeach.in_building(global_position)) and boat == null
	CamCtl.update_camera(_cam, self, eye, 4.2 if not inside else 3.6, 2.6, absf(speed) > 0.5, delta, not _cam_ready,
		drunk_shake(), inside)
	_cam_ready = true
	return
