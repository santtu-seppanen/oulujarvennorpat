extends SceneTree
## Nuotiokitaran testi (headless): godot --headless --fixed-fps 60 --path . -s tools/testit/kitaratesti.gd
## Laulujen rakenne ja nauhoitteet, täydellinen, laiska ja humalainen soitto, tunnelma ja tehtävä sekä kitaran tila verkosta.

const L := preload("res://scripts/kitara_laulut.gd")
const Puhe := preload("res://scripts/puhe.gd")
var K: GDScript  # ladataan pelin mukana: autoloadit eivät ole vielä olemassa testin latautuessa

var main: Node3D
var fails := 0
var step := 0
var clock := 0.0
var ts := 0.0


func _initialize() -> void:
	load("res://scripts/main.gd").skip_menu = true
	K = load("res://scripts/kitara.gd")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "VIKA ") + what)
	if not ok:
		fails += 1


func next() -> void:
	step += 1
	ts = clock


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e


## Soittaa laulun loppuun: hit(n) palauttaa painettavan näppäimen tai -1.
func _play(i: int, hit: Callable) -> float:
	var g: Node3D = main.kitara
	g._jono.clear()
	if g.phase == "tulos":
		g.act()
	g.choose(i)
	var guard := 0
	while g.phase == "soitto" and guard < 20000:
		g.step(1.0 / 60.0)
		for n: Dictionary in g.notes:
			if n.state == "odottaa" and g._t >= float(n.t):
				var lane: int = hit.call(n)
				if lane >= 0:
					g.press(lane)
				else:
					n.state = "ohi"
		guard += 1
	return g._score


func _process(delta: float) -> bool:
	clock += delta
	if main == null or main.get_script() == null:
		print("VIKA peli ei käynnisty")
		quit(1)
		return true
	var t := clock - ts
	var g: Node3D = main.kitara
	var p: CharacterBody3D = main.player
	match step:
		0:
			if clock > 2.0:
				for l: Dictionary in L.LAULUT:
					var ok: bool = l.rivit.size() == 8
					for r: Array in l.rivit:
						var b := 0.0
						for w: Array in r[1]:
							b += float(w[2])
						ok = ok and is_equal_approx(b, 8.0) and r[0].all(func(s: String) -> bool: return s in K.SOINNUT)
					check(ok, "%s: rivit täsmäävät tahtiin" % l.nimi)
				var puuttuu := []
				for w: String in L.sanat():
					for v: String in ["santtu", "marko", "jaakko", "jukka"]:
						if not Puhe.has(v, w):
							puuttuu.append("%s/%s" % [v, w])
				check(puuttuu.is_empty(), "laulujen sanat on nauhoitettu (%d sanaa) %s" % [L.sanat().size(), puuttuu.slice(0, 5)])
				check(K.slip_chance(0.0) == 0.0 and K.slip_chance(0.2) == 0.0 and K.slip_chance(1.0) > 0.4, "selvin päin sormet eivät lipsu")
				main.sun.t_utc = main.sun._local_to_utc(2026, 7, 9, 20, 0)
				p.global_position = main.nuotio.pos + Vector3(-2.0, 0.1, 0.0)
				p.velocity = Vector3.ZERO
				main.nuotio.douse()
				next()
		1:
			if t > 0.5:
				main._unhandled_input(_key(KEY_G))
				check(main.activity == "", "sammuneella nuotiolla ei soiteta")
				main.nuotio.ignite(4, 1.0, false)
				check(str(main._interaction().get("text", "")).contains("kitaraa"), "kehote nuotiolla")
				main._unhandled_input(_key(KEY_G))
				check(main.activity == "kitara" and g.phase == "valikko" and g.holder == main.player_index, "G: kitara syliin ja laulun valinta")
				next()
		2:
			if g._jono.is_empty():
				check(g._wav.size() == 4 and (g._wav["G"] as AudioStreamWAV).get_length() > 1.0, "neljä sointua laskettu (%.1f s)" % t)
				check(g._guitar.global_position.distance_to(p.global_position) < 1.2, "kitara sylissä")
				var day: int = main.tarina.day
				var s1 := _play(0, func(n: Dictionary) -> int: return n.lane)
				check(s1 > 0.95 and g.phase == "tulos", "tarkka soitto: %d %%" % roundi(s1 * 100.0))
				check(int(main.muistelu.evening.get(day, 0)) == 3, "upea laulu nostaa tunnelmaa +3")
				_play(1, func(n: Dictionary) -> int: return n.lane)
				check(int(main.muistelu.evening.get(day, 0)) == 3, "toistaminen ei kasvata tunnelmaa")
				var s2 := _play(1, func(_n: Dictionary) -> int: return -1)
				check(s2 == 0.0, "soittamatta 0 %")
				var s3 := _play(2, func(n: Dictionary) -> int: return (int(n.lane) + 1) % 4)
				check(s3 > 0.1 and s3 < 0.3, "väärät soinnut: %d %%" % roundi(s3 * 100.0))
				g.slip_rng.seed = 5
				p.promille = 3.0
				var s4 := _play(0, func(n: Dictionary) -> int: return n.lane)
				p.promille = 0.0
				check(s4 < s1 - 0.15 and s4 > 0.2, "humalassa sormet lipsuvat: %d %%" % roundi(s4 * 100.0))
				check(g.played == 5 and g.best > 0.95 and not g.ending_lines().is_empty(), "laulut lopputuloksessa: %s" % [g.ending_lines()])
				var maine: int = main.maine
				main.muistelu.day_ended(day)
				check(main.maine == mini(100, maine + 2), "pelkkä laulukin parantaa seuraavaa aamua")
				main.end_activity()
				check(g.holder == -1 and g._guitar.global_transform.is_equal_approx(g._home), "F: kitara takaisin hirren viereen")
				next()
		3:
			main.mp._on_message({"t": "kitara", "i": 2, "s": -1, "from": 2})
			check(g.holder == 2, "toisen pelaajan kitara näkyy hänellä")
			check(not g.start(), "varattua kitaraa ei saa")
			main.mp._on_message({"t": "kitara", "i": -1, "s": -1, "from": 2})
			check(g.holder == -1, "kitara vapautui")
			print("Kitaratesti valmis, virheitä: %d" % fails)
			quit(1 if fails > 0 else 0)
			return true
	if clock > 200.0:
		check(false, "aikaraja (vaihe %d)" % step)
		quit(1)
		return true
	return false
