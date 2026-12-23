extends SceneTree
## Ylämökin sisätilan testi: godot --headless --fixed-fps 60 --path . -s tools/testit/ylamokkitesti.gd
##   kuvat: godot --fixed-fps 60 --path . -s tools/testit/ylamokkitesti.gd -- <kansio>
## - Ovesta kävellään sisään (oviaukko auki, seinät törmäävät), ja sisällä katto piiloutuu kameran tieltä.
## - Oven edessä ei enää nukuta eikä vaihdeta vaatteita; vaatekaapilla E pukee ja riisuu.
## - Sängyn vieressä E: päikkärit (klo 15–18), välianimaatio, ja herätään sängyn vierestä sisältä.
## - Huonekalut törmäävät (sänkyyn ei kävele sisään).

var main: Node3D
var Mokki: GDScript
var fails := 0
var step := 0
var clock := 0.0
var ts := 0.0
var out := ""
var cam: Camera3D
var shots_done := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
		DirAccess.make_dir_recursive_absolute(out)
	load("res://scripts/main.gd").skip_menu = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	root.size = Vector2i(1280, 720)
	Mokki = load("res://scripts/mokki.gd")


func check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "VIKA ") + what)
	if not ok:
		fails += 1


func shot(name: String) -> void:
	if out != "":
		root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
		print("kuva ", name)


func next() -> void:
	step += 1
	ts = clock


## Pelaaja kävelee kohti pistettä (ohjaus suoraan: kääntö ja kaasu).
func walk_to(p: CharacterBody3D, to: Vector3) -> float:
	var d := Vector3(to.x - p.global_position.x, 0, to.z - p.global_position.z)
	p.rotation.y = atan2(-d.x, -d.z)
	if d.length() > 0.2:
		Input.action_press("forward")
	else:
		Input.action_release("forward")
	return d.length()


func _process(delta: float) -> bool:
	clock += delta
	if main == null or main.get_script() == null:
		print("VIKA peli ei käynnisty")
		quit(1)
		return true
	var t := clock - ts
	var p: CharacterBody3D = main.player
	match step:
		0:
			if clock > 2.0:
				main.sun.t_utc = main.sun._local_to_utc(2026, 7, 10, 16, 0)  # perjantai klo 16: päikkäriaika
				main.sun._update(true)
				var d: Vector3 = Mokki.cabin_door()
				var w: Vector2 = Mokki.cw((Mokki.CABIN_DOOR.x + Mokki.CABIN_DOOR.y) * 0.5, -Mokki.CABIN_HV - 1.1)
				p.global_position = Vector3(w.x, d.y + 0.05, w.y)
				p.velocity = Vector3.ZERO
				next()
		1:
			if t > 0.5:
				check(not Mokki.in_cabin(p.global_position), "alussa ulkona tasanteella")
				check(not main._interaction().get("text", "").contains("päikkär"), "oven edessä ei nukuta")
				shot("1_ovella")
				next()
		2:
			# Sisään oviaukosta ja vaatekaapille.
			var target: Vector3 = Mokki.cabin_point(Vector2((Mokki.CABIN_DOOR.x + Mokki.CABIN_DOOR.y) * 0.5, -0.9))
			if walk_to(p, target) < 0.25 or t > 8.0:
				Input.action_release("forward")
				check(Mokki.in_cabin(p.global_position), "ovesta käveltiin sisään (%.1f s)" % t)
				next()
		3:
			if walk_to(p, Mokki.cabin_point(Mokki.CABIN_WARDROBE_SPOT)) < 0.25 or t > 6.0:
				Input.action_release("forward")
				next()
		4:
			if t > 0.6:
				var it: Dictionary = main._interaction()
				check(String(it.get("text", "")).contains("vaatekaappi") and it.has("cb"), "vaatekaapilla: %s" % it.get("text", ""))
				var hidden := 0
				for r in main.world.mokki.roofs:
					if r.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
						hidden += 1
				check(hidden >= 1, "sisällä katto piiloutuu kameran tieltä (%d)" % hidden)
				shot("2_vaatekaappi")
				var was: bool = p.dressed
				it.cb.call()
				check(p.dressed != was, "vaatekaappi vaihtaa vaatteet")
				next()
		5:
			if t > 1.0:
				shot("3_puettuna")
				main._interaction().cb.call()
				check(not p.dressed, "vaatekaappi riisuu takaisin")
				next()
		6:
			# Suoraan sänkyä kohti: sänky törmää, pelaaja ei mene sen sisään.
			var bed: Vector3 = Mokki.cabin_point(Vector2(1.25, 0.8))
			walk_to(p, bed)
			if t > 3.0:
				Input.action_release("forward")
				var q: Vector2 = Mokki.cabin_local(p.global_position)
				check(not (q.x > 0.7 and q.x < 1.8 and q.y > -0.15 and q.y < 1.7), "sänky törmää (pelaaja %.2f, %.2f)" % [q.x, q.y])
				next()
		7:
			if walk_to(p, Mokki.cabin_point(Mokki.CABIN_BED_SPOT)) < 0.25 or t > 6.0:
				Input.action_release("forward")
				next()
		8:
			if t > 0.6:
				var it: Dictionary = main._interaction()
				check(String(it.get("text", "")).contains("sänkyyn") and it.has("cb"), "sängyn vieressä: %s" % it.get("text", ""))
				shot("4_sanky")
				it.cb.call()
				next()
		9:
			if t > 2.0 and not shots_done:
				shots_done = true
				check(main._nap_scene.cam.current and main._nap_scene.sleepers.size() == 3, "päikkärit: välianimaatio ja nukkujat")
				shot("5_paikkarit")
			if t > 2.2:
				main._wake()
				next()
		10:
			if t > 1.0:
				check(Mokki.in_cabin(p.global_position) and Mokki.at_cabin_bed(p.global_position), "herättiin sängyn vierestä")
				var sl: Array = main._nap_scene.sleepers
				check(sl.all(func(s: Node3D) -> bool: return not s.is_visible_in_tree()), "nukkujat piiloon herätessä")
				shot("6_herasi")
				next()
		11:
			# Ulos oviaukosta.
			var w: Vector2 = Mokki.cw((Mokki.CABIN_DOOR.x + Mokki.CABIN_DOOR.y) * 0.5, -Mokki.CABIN_HV - 0.9)
			var fy: float = Mokki.floor_y()
			if walk_to(p, Vector3(w.x, fy, w.y)) < 0.3 or t > 8.0:
				Input.action_release("forward")
				check(not Mokki.in_cabin(p.global_position) and absf(p.global_position.y - fy) < 0.3, "ulos tasanteelle (%.1f s)" % t)
				next()
		12:
			print("Ylämökkitesti valmis, virheitä: %d" % fails)
			quit(1 if fails > 0 else 0)
	if clock > 120.0:
		check(false, "aikaraja (vaihe %d)" % step)
		print("Ylämökkitesti valmis, virheitä: %d" % fails)
		quit(1)
	return false
