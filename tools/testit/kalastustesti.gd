extends SceneTree
## Kalastuksen testi: godot --headless --fixed-fps 60 --path . -s tools/testit/kalastustesti.gd
## - Vapa haetaan halkovajan takaa, ilman sitä kalastus ei aukea; laiturilla ja kumiveneessä aukeaa.
## - Heitto, tärppi, väsytys (pidetään kireys vihreällä) ja saalis; tarinatehtävä "kala".
## - Pelin jälkeen vapa palautuu paikalleen, samoin autoon tai toiseen minipeliin lähtiessä.
## - Kuvat (ikkunallisena ilman --headless): ... -s tools/testit/kalastustesti.gd -- <kansio>

var main: Node3D
var k: Node3D
var M: GDScript
var fails := 0
var step := 0
var frames := 0
var f0 := 0
var out := ""
var shots := {}
var casts := 0


func _initialize() -> void:
	seed(4)
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
		DirAccess.make_dir_recursive_absolute(out)
	load("res://scripts/main.gd").skip_menu = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	M = load("res://scripts/mokki.gd")


func check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "VIKA ") + what)
	if not ok:
		fails += 1


func next() -> void:
	step += 1
	f0 = frames


func put(u: float, v: float, y: float, du: float, dv: float) -> void:
	var p: CharacterBody3D = main.player
	var w: Vector2 = M.yw(u, v)
	p.global_position = Vector3(w.x, y, w.y)
	p.velocity = Vector3.ZERO
	var d: Vector2 = M.EAST * du + M.LAKE * dv
	p.rotation.y = atan2(-d.x, -d.y)


func shot(name: String) -> void:
	if out == "" or shots.has(name):
		return
	shots[name] = true
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))


## Pelaa: E pohjassa vain, kun kireys on alle vihreän ylärajan. Palauttaa true, kun saalis on saatu.
func fish(tag: String) -> bool:
	var n: int = k.catch.size()
	match k._state:
		"idle":
			Input.action_release("interact")
			if k._shown == null:
				k.act()
				Input.action_press("interact")
				casts += 1
		"charge":
			if k._charge > 0.55:
				shot(tag + "_heitto")
				Input.action_release("interact")
		"wait":
			if k._t > k._bite_at - 0.5:
				shot(tag + "_odotus")
		"bite":
			k.act()
		"reel":
			if k._dist < 5.0:
				shot(tag + "_vasytys")
			if k._tension < 0.62:
				Input.action_press("interact")
			else:
				Input.action_release("interact")
	return n > 0


func _process(_d: float) -> bool:
	frames += 1
	if frames > 40000:
		print("AIKAKATKAISU vaiheessa %d (%s)" % [step, k._state if k != null else ""])
		quit(1)
		return true
	if frames < 60:
		return false
	var t := frames - f0
	var p: CharacterBody3D = main.player
	match step:
		0:
			k = main.kalastus
			main.sun.t_utc = main.sun._local_to_utc(2026, 7, 10, 14, 0)
			main.sun._update(true)
			put(-2.2, 12.6, 0.5, 0.0, 1.0)
			next()
		1:
			if t == 20:
				check(k.holder == -1 and not k.can_start(), "ilman vapaa ei kalasteta")
				main.start_activity("kalastus")
				check(main.activity == "", "peli ei aukea ilman vapaa")
				put(3.75, -0.9, M.DY + 0.05, 0.0, -1.0)
			if t == 60:
				shot("vapa_paikallaan")
				var it: Dictionary = main._interaction()
				check(str(it.get("text", "")).contains("ota vapa"), "kehote vavan luona: %s" % it.get("text", ""))
				it.cb.call()
				check(k.has_rod(), "vapa mukana")
				check(k.near_home(p.global_position) and str(main._interaction().text).contains("takaisin"), "vavan saa laittaa takaisin")
				put(2.6, -1.7, M.DY + 0.05, 1.0, 0.0)
				check(not k.near_home(p.global_position), "vapaan ei yllä halkovajan seinän läpi")
				put(-3.0, 3.6, M.DY + 0.05, 0.0, 1.0)
			if t == 100:
				shot("kantaminen")
				check(not k.can_start(), "terassilla ei kalasteta")
				check(k._rod.global_position.distance_to(p.global_position) < 1.5, "vapa kulkee pelaajan mukana")
				put(-2.2, 13.0, 0.5, 0.0, -1.0)  # katse rantaan: peli kääntää vedelle
			if t == 130:
				var it: Dictionary = main._interaction()
				check(str(it.get("text", "")).contains("kalasta"), "laiturilla: %s (syvyys %.2f m)" % [it.get("text", ""), k._depth(p.global_position)])
				it.cb.call()
				check(main.activity == "kalastus" and k._state == "idle", "peli aukeaa laiturilla")
				next()
		2:
			if t == 60:
				shot("laituri_alku")
			if t > 60 and fish("laituri"):
				check(true, "kala laiturilta: %s %.2f kg (%d heittoa)" % [k.catch[0].nom, k.catch[0].kg, casts])
				next()
		3:
			Input.action_release("interact")
			if t == 45:
				shot("laituri_saalis")
			if t == 60:
				main.end_activity()
				check(k.holder == -1 and k._rod.global_transform.is_equal_approx(main.world.mokki.vapa_xf), "vapa palautui paikalleen")
				check(not p.view_override_on and p.controls_enabled and p.body()._ik.is_empty(), "ohjaus ja kamera palautuivat")
				# Kumivene: vapa uudelleen ja veneeseen.
				k.take()
				var w: Vector2 = M.yw(-8.0, 32.0)
				main.boat.global_position = Vector3(w.x, 0.0, w.y)
				p.enter_boat(main.boat)
			if t == 90:
				shot("vene_kyydissa")
				check(k.can_start(), "kumiveneessä voi kalastaa (syvyys %.2f m)" % k._depth(p.global_position))
				k.catch.clear()
				casts = 0
				main.start_activity("kalastus")
				check(main.activity == "kalastus", "peli aukeaa kumiveneessä")
				next()
		4:
			if t == 60:
				shot("vene_alku")
			if t > 60 and fish("vene"):
				check(true, "kala kumiveneestä: %s %.2f kg (%d heittoa)" % [k.catch[0].nom, k.catch[0].kg, casts])
				next()
		5:
			Input.action_release("interact")
			if t == 45:
				shot("vene_saalis")
			if t == 60:
				main.end_activity()
				check(k.holder == -1 and p.boat != null, "vapa paikallaan, pelaaja jää veneeseen")
				p.leave_boat()
				# Muu minipeli tai auto: vapa palautuu itsestään.
				k.take()
				put(-4.0, 0.0, M.DY + 0.05, 0.0, 1.0)
				p.set_hidden_inside(true)
			if t == 63:
				check(k.holder == -1, "sisälle mennessä vapa palautuu")
				p.set_hidden_inside(false)
				k.take()
				main.choose_character(1)
			if t == 66:
				check(k.holder == -1, "hahmon vaihto palauttaa vavan")
				# Moninpelin viesti: vapa toisella, sitten takaisin.
				k._on_net({"i": 0, "k": false}, 2)
				check(k.holder == 0, "vapa toisella pelaajalla")
				k.take()
				check(k.holder == 0, "varattua vapaa ei saa")
				k._on_net({"i": -1, "k": false}, 2)
				check(k.holder == -1, "toinen palautti vavan")
				# Lajit: syvässä isommat.
				var iso := [0, 0]
				for i in 4000:
					for s in 2:
						if k.pick_fish([0.5, 5.0][s], false).get("nom", "") in ["hauki", "kuha"]:
							iso[s] += 1
				check(iso[1] > iso[0] * 1.5, "syvässä enemmän haukia ja kuhia (%d / %d)" % [iso[0], iso[1]])
				check(not k.ending_lines().is_empty(), "lopputulos: %s" % [k.ending_lines()])
				print("--- %d virhettä" % fails)
				quit(1 if fails > 0 else 0)
				return true
	return false
