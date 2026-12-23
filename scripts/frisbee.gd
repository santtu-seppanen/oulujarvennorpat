extends "res://scripts/amerikanpallo.gd"
## Frisbee vedessä alamökin edustalla, samalla alueella ja samoilla säännöillä kuin amerikanpallo (heittopeli.gd):
## kiekko otetaan kiinni E:llä oikealla hetkellä ja heitetään suunta- ja voimamittarilla. Kiekko liitää: lentorata
## on loivempi ja pidempi (pienempi painovoima), kiekko pyörii lennossa vaakatasossa ja kelluu pudottuaan.


func _init() -> void:
	super._init()
	title = "Frisbee"
	msg = "fb"
	section = "frisbee"
	save_path = "user://frisbee.cfg"
	unit = "heittoa"
	unit_gen = "heiton"
	fall_text = "Kiekko veteen"
	start_text = "Heitellään frisbeetä vedessä yhdessä. E ottaa kiinni; heitto suunta- ja voimamittarilla."
	catch_verb = "nappaa kiekko"
	ball_r = 0.13
	grav = 4.5  # liitää
	flight = Vector3(1.0, 0.13, 0.0)
	flight_min = 1.3
	flight_max = 2.2
	hit_sound = ["whoosh", -12.0, 1.4]
	lines_miss = ["Kiekko kaartoi!", "Tuuli vei!", "Uusiks!", "Plums!"]
	lines_good = ["Hieno liito!", "Suoraan käteen!", "Nappiin!", "Lentää kuin lokki!"]


## Oranssi muovikiekko: litteä kiekko ja korotettu reunarengas; pyörähdysakseli y.
func _make_ball() -> Node3D:
	var n := Node3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.45, 0.1)
	m.roughness = 0.35
	var disc := MeshInstance3D.new()
	disc.mesh = B.cyl(ball_r, ball_r * 0.92, 0.025, 24)
	disc.material_override = m
	n.add_child(disc)
	var rim := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = ball_r * 0.86
	t.outer_radius = ball_r
	t.rings = 24
	t.ring_segments = 6
	rim.mesh = t
	rim.material_override = m
	rim.position = Vector3(0, -0.01, 0)
	n.add_child(rim)
	var logo := MeshInstance3D.new()
	logo.mesh = B.cyl(ball_r * 0.4, ball_r * 0.4, 0.027, 16)
	logo.material_override = B.mat(Color(0.95, 0.95, 0.9))
	n.add_child(logo)
	return n


## Kiekko pyörii vaakatasossa ja kallistuu hieman lentosuuntaan.
func _orient_ball(delta: float) -> void:
	_spin += 18.0 * delta
	var tilt := 0.0
	if _vel.length() > 0.1:
		tilt = clampf(-_vel.y * 0.05, -0.25, 0.25)
	_ball.basis = Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, _spin)


## Kiekko kelluu pudottuaan litteänä.
func _dead_motion(delta: float) -> void:
	_vel = Vector3(_vel.x, 0.0, _vel.z) * pow(0.25, delta)
	_pos += _vel * delta
	_spin += delta
	_pos.y = _ground(_pos.x, _pos.z) + 0.02 + sin(_spin * 3.0) * 0.008
	_ball.basis = Basis(Vector3.UP, _spin * 0.4)
