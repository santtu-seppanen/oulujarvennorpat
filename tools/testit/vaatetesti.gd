extends SceneTree
## Vaatetesti (headless): godot --headless --fixed-fps 60 --path . -s tools/testit/vaatetesti.gd
## - Mökillä koko porukka on alasti (MPFB: ei housuja, sukuelimet ja paljaat jalkaterät).
## - Alasti ei lähdetä Happy Beachille: autoon nousu estetään ilmoituksella.
## - Ylämökin vaatekaapilla Q pukee: pelaajalle t-paita, farkut ja kengät, ja tietokoneen hahmot käyvät ylämökissä pukeutumassa.
## - Puettuna autoon pääsee, ja tila kulkee verkossa (net_state lippu 16).
## - Takaisin mökillä tietokoneen hahmot käyvät riisuutumassa, ja ylämökin vaatekaappi riisuu pelaajan.

const Terrain := preload("res://scripts/terrain.gd")

var main: Node3D
var Mokki: GDScript
var fails := 0
var step := 0
var clock := 0.0
var ts := 0.0


func _initialize() -> void:
	load("res://scripts/main.gd").skip_menu = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	Mokki = load("res://scripts/mokki.gd")


func check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "VIKA ") + what)
	if not ok:
		fails += 1


func next() -> void:
	step += 1
	ts = clock


func _naked(b: CharacterBody3D) -> bool:
	var ch: Node3D = b.body()
	return not b.dressed and ch.get("naked") == true and ch.skeleton.get_node_or_null("Genitals") != null \
		and ch.skeleton.get_node_or_null("Feet") != null


func _ai() -> Array:
	var out := []
	for j in main.crew.size():
		if main.crew_modes[j] == "ai":
			out.append(main.crew[j])
	return out


func _process(delta: float) -> bool:
	clock += delta
	if main == null or main.get_script() == null:
		print("VIKA peli ei käynnisty")
		return true
	var t := clock - ts
	var p: CharacterBody3D = main.player
	match step:
		0:
			if clock > 2.0:
				main.sun.t_utc = main.sun._local_to_utc(2026, 7, 11, 13, 0)
				var naked := 0
				for b in main.crew:
					if _naked(b):
						naked += 1
				check(naked == 4, "mökillä kaikki alasti (%d/4)" % naked)
				# Autoon alasti: estetään.
				var car: CharacterBody3D = main.car
				p.global_position = car.global_position + Vector3(-2.0, 0.3, 0.0)
				p.velocity = Vector3.ZERO
				next()
		1:
			if t > 0.5:
				var car: CharacterBody3D = main.car
				main._enter_car()
				check(car.driver == null, "alasti ei lähdetä autolla")
				check(String(main._toast.text).contains("pukeudu"), "ilmoitus: %s" % main._toast.text)
				p.global_position = Mokki.cabin_point(Mokki.CABIN_WARDROBE_SPOT) + Vector3.UP * 0.1
				p.velocity = Vector3.ZERO
				next()
		2:
			if t > 0.5:
				check(Mokki.at_cabin_wardrobe(p.global_position), "pelaaja ylämökin vaatekaapilla")
				var it: Dictionary = main._interaction()
				check(String(it.get("text", "")).contains("pukeudu"), "kehote: %s" % it.get("text", ""))
				var ev := InputEventAction.new()
				ev.action = "drink"
				ev.pressed = true
				Input.parse_input_event(ev)
				next()
		3:
			if t > 0.3:
				var ev := InputEventAction.new()
				ev.action = "drink"
				ev.pressed = false
				Input.parse_input_event(ev)
				check(p.dressed and not _naked(p), "Q vaatekaapilla pukee pelaajan")
				var ch: Node3D = p.body()
				check(ch.skeleton.get_node_or_null("Genitals") == null, "puettuna ei sukuelimiä näkyvissä")
				var f: int = p.net_state(main.player_index)[6]
				check(f & 16 != 0, "puettu-lippu verkkotilassa")
				var going := 0
				for b in _ai():
					if b.brain != null and b.brain.activity == "vaatteet":
						going += 1
				check(going == 3, "tietokoneen hahmot lähtevät ylämökkiin pukeutumaan (%d)" % going)
				next()
		4:
			var done := _ai().filter(func(b: CharacterBody3D) -> bool: return b.dressed).size()
			if done == 3:
				print("pukeutuivat %.1f s:ssa" % t)
				check(true, "tietokoneen hahmot pukeutuivat ylämökissä")
				next()
			elif t > 150.0:
				for b in _ai():
					print("  %s %s %s %s" % [b.display_name, b.brain.activity if b.brain != null else "-", b.global_position, b.dressed])
				check(false, "tietokoneen hahmot eivät pukeutuneet (%d/3)" % done)
				next()
		5:
			# Verkon toinen pää: lippu 16 pukee kopion.
			var copy: CharacterBody3D = main.crew[1]
			var st: Array = copy.net_state(1)
			copy.set_dressed(false)
			copy.net_apply(st)
			check(copy.dressed, "verkosta tullut tila pukee hahmon")
			var car: CharacterBody3D = main.car
			p.global_position = car.global_position + Vector3(-2.0, 0.3, 0.0)
			p.velocity = Vector3.ZERO
			next()
		6:
			if t > 0.5:
				var car: CharacterBody3D = main.car
				main._enter_car()
				check(car.driver == p, "puettuna autoon")
				# Takaisin pihalle: auto pysäytetään ja porukka nousee mökillä.
				main._leave_car()
				next()
		7:
			if t > 1.0:
				var undressing := 0
				for b in _ai():
					if b.brain != null and b.brain.activity == "vaatteet":
						undressing += 1
				check(undressing == 3, "mökillä tietokoneen hahmot lähtevät riisuutumaan (%d)" % undressing)
				p.global_position = Mokki.cabin_point(Mokki.CABIN_WARDROBE_SPOT) + Vector3.UP * 0.1
				p.velocity = Vector3.ZERO
				next()
		8:
			if t > 0.5:
				main._toggle_dress()
				check(not p.dressed and _naked(p), "vaatekaappi riisuu pelaajan")
				next()
		9:
			var naked := _ai().filter(func(b: CharacterBody3D) -> bool: return not b.dressed).size()
			if naked == 3:
				check(true, "tietokoneen hahmot riisuutuivat ylämökissä (%.1f s)" % t)
				print("vikoja %d" % fails)
				quit(1 if fails > 0 else 0)
				return false
			elif t > 150.0:
				check(false, "tietokoneen hahmot eivät riisuutuneet (%d/3)" % naked)
				quit(1)
				return false
	if clock > 500.0:
		check(false, "aikaraja (vaihe %d)" % step)
		quit(1)
	return false
