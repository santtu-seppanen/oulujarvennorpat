extends SceneTree
## Mölkyn testi (headless): godot --headless --fixed-fps 60 --path . -s tools/testit/molkkytesti.gd
## Säännöt (pisteet, yli menevä 25:een, kolme hutia), pelin alku valinnasta, oma heitto, tietokoneiden peli loppuun asti,
## viikonlopun kilpailu, halkovelka ja häviäjän halkoreissu sekä tilan siirto toiselle koneelle.

var main: Node3D
var m: Node3D
var fails := 0
var step := 0
var clock := 0.0
var ts := 0.0
var seen_in := true
var throws := 0
var _was := ""


func _initialize() -> void:
	load("res://scripts/main.gd").skip_menu = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "VIKA ") + what)
	if not ok:
		fails += 1


func next() -> void:
	step += 1
	ts = clock


func _done() -> bool:
	print("Mölkkytesti valmis, virheitä: %d" % fails)
	quit(1 if fails > 0 else 0)
	return true


func _process(delta: float) -> bool:
	clock += delta
	if main == null or main.get_script() == null:
		print("VIKA peli ei käynnisty")
		quit(1)
		return true
	var t := clock - ts
	m = main.molkky
	var p: CharacterBody3D = main.player
	match step:
		0:
			if clock > 2.0:
				check(m.throw_points([]) == 0 and m.throw_points([12]) == 12 and m.throw_points([12, 3, 7]) == 3, "yksi keila numeronsa, useampi määränsä")
				check(m.add_points(44, 6) == 50 and m.add_points(48, 3) == 25, "tasan 50, yli menevä 25:een")
				main.sun.t_utc = main.sun._local_to_utc(2026, 7, 10, 13, 0)
				m.reset_weekend()
				p.global_position = m.world_at(-5.0, 0.0) + Vector3.UP * 0.1
				p.velocity = Vector3.ZERO
				next()
		1:
			if t > 0.5:
				var it: Dictionary = main._interaction()
				check(str(it.get("text", "")).contains("mölkky"), "kehote: %s" % it.get("text", ""))
				it.cb.call()
				check(main._picker != null and main._picker.games.has(m), "mölkky on pelivalinnassa")
				main._picker.close()
				main.play_ballgame(m)
				check(m.active and m.order.size() == 4 and m.phase == "vuoro" and m.thrower() == main.player_index, "peli alkoi neljällä, pelaaja aloittaa")
				main.play_ballgame(main.tennis)
				check(not main.tennis.session, "samalla kentällä ei voi aloittaa toista peliä")
				m.act()
				check(m._aiming and not p.controls_enabled, "E: heittoviivalle tähtäämään")
				next()
		2:
			if t > 0.3:
				var down: Array = m._fallen()
				check(down.is_empty(), "keilat pystyssä ennen heittoa")
				m._release_player()
				var d: float = m.world_at(m.PIN_X, 0.0).distance_to(m.throw_pos()) - 0.45
				m._throw_mine(main.player_index, 0.0, m.speed_for(d))
				check(m.phase == "heitto", "kapula lentää")
				next()
		3:
			if m.phase != "heitto" and not m._watch:  # kamera katsoo tulosta hetken heiton jälkeen
				check(int(m.points[main.player_index]) > 0, "suora heitto kaataa keiloja (%d p, %s, %.1f s)" % [m.points[main.player_index], m.last_text, t])
				check(m._fallen().is_empty(), "kaatuneet keilat nostettiin pystyyn")
				check(m.thrower() != main.player_index and p.controls_enabled, "vuoro siirtyi, ohjaus palautui")
				next()
			elif t > 10.0:
				check(false, "heitto ei päättynyt")
				return _done()
		4:
			# Peli loppuun: pelaajan puolesta heittää sama tekoäly.
			if m.phase == "heitto" and _was != "heitto":
				throws += 1
			_was = m.phase
			if m.phase == "vuoro" and m.thrower() == main.player_index:
				m._ai_throw(main.player_index)
			for b: RigidBody3D in m._pins:
				if not m.in_area(b.global_position, 0.5) and m.phase == "vuoro":
					seen_in = false
			if m.phase == "ohi":
				print("peli kesti %.0f s, %d heittoa, pisteet %s, voittaja %d, viimeinen %d" % [t, throws, m.points, m.winner, m.loser])
				check(m.winner >= 0, "pelillä on voittaja")
				check(seen_in, "keilat pysyivät kentällä")
				check(int(m.viikonloppu.pelit) == 1 and m.viikonloppu.pisteet.max() == 3 and m.viikonloppu.voitot[m.winner] == 1, "viikonlopun pisteet %s" % [m.viikonloppu.pisteet])
				check(not m.ending_lines().is_empty(), "lopputuloksessa mölkkyrivi")
				var cup: Array = main.tarina.weekend_cup()
				check(cup.size() == 4 and cup[m.winner] == cup.max(), "kokonaiskilpailu %s" % [cup])
				check(m.velka == (m.loser == main.player_index), "halkovelka vain pelaajan hävitessä")
				# Toisen koneen tila: sama asetelma ja pisteet.
				m.stop()
				check(not m.session and not main.ball_playing(), "F lopettaa pelin")
				next()
			elif t > 700.0:
				check(false, "peli ei päättynyt (%s, pisteet %s)" % [m.phase, m.points])
				return _done()
		5:
			if t > 0.5:
				if m.loser != main.player_index:
					var b: CharacterBody3D = main.crew[m.loser]
					check(b.brain._want == "lammitys" or b.brain.activity == "lammitys", "hävinnyt %s lähtee hakemaan haloja" % b.display_name)
				# Pelaajan velka: hakeminen kuittaa, unohtaminen maksaa.
				m.velka = true
				var maine: int = main.maine
				main.sauna.carried[main.player_index] = 3
				m._process(0.1)
				check(not m.velka and main.maine == mini(100, maine + 2), "halkojen haku kuittaa velan (maine +2)")
				m.velka = true
				maine = main.maine
				m.day_ended()
				check(not m.velka and main.maine == maine - m.HALKO_MAINE, "hakematta jääneet halot vievät mainetta")
				m.start()
				var k := []
				for n in 12:
					var w: Vector3 = m.world_at(1.0 + n * 0.2, 1.0)
					k.append_array([w.x, w.z])
				m._apply_tila({"o": [2, 0], "p": [17, 30], "h": [0, 2], "v": 1, "f": "vuoro", "k": k, "w": -1, "l": -1, "x": "testi"})
				next()
		6:
			check(m.order == [2, 0] and int(m.points[2]) == 17 and int(m.misses[0]) == 2 and m.thrower() == 0, "toisen koneen tila otettiin käyttöön")
			check(m._pins[0].global_position.distance_to(m.world_at(1.0, 1.0) + Vector3.UP * (m.PIN_H * 0.5 + 0.002)) < 0.05, "keilat samoille paikoille")
			# Marko kutsutaan grillille ja porukka yöunille kesken pelin (kaatui ennen, kun hahmoa ohjasi pelin oma tekoäly).
			main.tarjoilu._send_marko("grilli")
			main._crew_to_bed(true)
			check(m.session, "ruoka-aika ei keskeytä peliä")
			main._nap(true, false)
			check(not m.session and main.crew.all(func(b: CharacterBody3D) -> bool: return b.brain == null or b.brain.has_method("wake_up")), "yöunet lopettavat pelin")
			main._wake()
			return _done()
	return false
