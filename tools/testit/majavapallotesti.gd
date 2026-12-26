extends SceneTree
## Majavapallotesti (headless): godot --headless --fixed-fps 60 --path . -s tools/testit/majavapallotesti.gd
## - Kenttä on tasainen ja pinkipongin kentän vieressä; E aloittaa, kaikki neljä konttaavat ja häntä on takapuolessa.
## - Lentorata ilmanvastuksella osuu tähtäyspisteeseen (solve).
## - Pelaaja syöttää ja läimäisee omalle vuorolleen tulevat pallot hännällä (siirtyy niin, että häntä on pallon
##   tulokohdassa, takapuoli lyöjää kohti), tietokone lyö omansa. Lopuksi pelaaja jättää lyömättä: ralli päättyy.
## - Pelataan yhdessä: pisteitä ei ole; karannut pallo päättää rallin, ja seuraavaksi syöttää se, jolle pallo oli menossa.
## - Ylämökin edessä E avaa pelivalinnan (pinkiponki tai majavapallo); kentällä ei ole rajoja eikä kylttejä.
## - Kentältä poistuminen lopettaa: konttaus ja häntä pois, tietokoneen hahmot palaavat omiin puuhiinsa.

const AiS := preload("res://scripts/ai.gd")
const Terrain := preload("res://scripts/terrain.gd")

var main: Node3D
var M: GDScript
var fails := 0
var step := 0
var clock := 0.0
var ts := 0.0
var ai_hits := 0
var my_hits := 0
var _prev_hits := 0
var _miss_from := -1


func _initialize() -> void:
	load("res://scripts/main.gd").skip_menu = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	M = load("res://scripts/majavapallo.gd")


func check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "VIKA ") + what)
	if not ok:
		fails += 1


func next() -> void:
	step += 1
	ts = clock


func _process(delta: float) -> bool:
	clock += delta
	if main == null or main.get_script() == null:
		print("VIKA peli ei käynnisty")
		return true
	var t := clock - ts
	var p: CharacterBody3D = main.player
	var mj: Node3D = main.majava
	match step:
		0:
			if clock > 2.0:
				main.sun.t_utc = main.sun._local_to_utc(2026, 7, 7, 14, 0)
				mj.save_path = "user://majavapallo_testi_%d.cfg" % OS.get_process_id()
				mj.debug = true
				mj.ai_skill = 0.95  # humalasta riippumatta: testi mittaa asettumista, ei arpaonnea
				mj.record = 0
				var c: Vector2 = M.fw(0.0, 0.0)
				var g := Terrain.h(c.x, c.y)
				var corners := []
				for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var w: Vector2 = M.fw(s.x * M.FIELD_H.x, s.y * M.FIELD_H.y)
					corners.append(Terrain.h(w.x, w.y))
				print("kenttä (%.1f, %.1f) korkeus %.2f, kulmat %s" % [c.x, c.y, g, corners])
				check(corners.all(func(h: float) -> bool: return absf(h - g) < 0.05), "kenttä tasainen")
				var T: GDScript = load("res://scripts/rantatennis.gd")
				for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var w: Vector2 = M.fw(s.x * M.FIELD_H.x, s.y * M.FIELD_H.y)
					check(not T.in_field(Vector3(w.x, 0, w.y)), "kulma %s ei ole pinkipongin kentällä" % s)
				# Lentorata ilmanvastuksella: solve osuu tähtäyspisteeseen.
				var p0 := Vector3(0, 1, 0)
				var dest := Vector3(3.0, 0.03, 1.0)
				var v: Vector3 = M.solve(p0, dest, 1.0)
				var q := p0
				for k in 120:
					v = M.step_vel(v, M.STEP)
					q += v * M.STEP
				check(q.distance_to(dest) < 0.05, "lentorata osuu tähtäyspisteeseen (%.3f m)" % q.distance_to(dest))
				p.global_position = Vector3(c.x, g + 0.1, c.y)
				p.velocity = Vector3.ZERO
				next()
		1:
			if t > 0.5:
				var it: Dictionary = main._interaction()
				check(str(it.get("text", "")).contains("majavapallo"), "kehote: %s" % it.get("text", ""))
				it.cb.call()
				check(main._picker != null, "pelivalinta aukeaa")
				main._picker.close()
				main.play_ballgame(mj)
				check(mj.find_children("*", "Label3D", true, false).is_empty(), "kentällä ei kylttejä")
				check(mj.active and mj.players.size() == 4, "peli alkoi, mukana %d" % mj.players.size())
				# Kentän ulkopuolelta tulevat kävelevät pystyssä ja menevät kontilleen vasta kentällä.
				for pl in mj.players:
					var b: CharacterBody3D = pl.body
					var inside: bool = M.in_field(b.global_position, 0.3)
					check((b.crawl == mj) == inside and pl.item != null,
						"%s %s" % [pl.i, "konttaa kentällä" if inside else "kävelee kentälle pystyssä"])
				next()
		2:
			var ready: Array = mj.players.filter(func(pl: Dictionary) -> bool: return not mj._brains.has(pl.i) or mj._brains[pl.i].ready)
			if ready.size() == 4:
				print("kaikki paikoillaan %.1f s" % t)
				var crawling := 0
				for pl in mj.players:
					if (pl.body as CharacterBody3D).crawl == mj and (pl.item as Node3D).visible:
						crawling += 1
				check(crawling == 4, "kaikki konttaavat häntä takapuolessa (%d)" % crawling)
				check(true, "tietokoneen hahmot kentälle")
				_to_spot()
				next()
			elif t > 120.0:
				for pl in mj.players:
					print("  %s %s valmis %s" % [main.Porukka.CREW[pl.i].name, (pl.body as Node3D).global_position, not mj._brains.has(pl.i) or mj._brains[pl.i].ready])
				check(false, "kaikki eivät päässeet kentälle")
				_to_spot()
				next()
		3:
			if t > 1.0:
				# Konttausasento: lantio HIP_H:n korkeudella, vartalo kallistettu, häntä takana maan lähellä.
				var ch: Node3D = p.body()
				var pel: Vector3 = p.to_local(ch.to_global(ch.bone_position("pelvis")))
				var head: Vector3 = p.to_local(ch.to_global(ch.bone_position("Head")))
				print("lantio %s, pää %s" % [pel, head])
				check(absf(pel.y - M.HIP_H) < 0.08, "lantio polvien korkeudella (%.2f m)" % pel.y)
				check(head.y < 0.95 and head.z < pel.z - 0.4, "pää edessä matalalla (konttaus)")
				var bl: Vector3 = p.to_local(mj.blade_pos(p))
				print("lapa %s" % bl)
				check(bl.z > pel.z + 0.1 and bl.y < 0.6, "maila häntänä takapuolen takana")
				for hand in ["hand_l", "hand_r"]:
					var hp: Vector3 = p.to_local(ch.to_global(ch.bone_position(hand)))
					check(hp.y < 0.15, "%s maassa (%.2f m)" % [hand, hp.y])
				var srv: int = mj._server
				check(srv == main.player_index, "aloittaja syöttää")
				mj.act()
				check(mj.hits == 1 and mj._state == "fly" and mj._target_i != main.player_index, "syöttö hännällä")
				_prev_hits = 1
				next()
		4:
			if mj.hits > _prev_hits:
				if mj._hitter_i == main.player_index:
					my_hits += 1
				else:
					ai_hits += 1
				_prev_hits = mj.hits
			if mj._state == "fly" and mj._target_i == main.player_index:
				# Häntä pallon tulokohtaan, takapuoli lyöjää kohti (sama kuin tietokone).
				var pr: Array = mj.predict()
				var meet: Vector3 = pr[1]
				var hb: Node3D = main.crew[mj._hitter_i]
				var back := Vector3(hb.global_position.x - meet.x, 0, hb.global_position.z - meet.z).normalized()
				var coc: Vector3 = mj.coccyx_pos(p) - p.global_position
				var rb: float = Vector2(coc.x, coc.z).dot(Vector2(-back.x, -back.z) * -1.0) + M.BLADE_C * 0.8
				var goal: Vector3 = meet - back * rb
				p.global_position = Vector3(goal.x, Terrain.h(goal.x, goal.z) + 0.05, goal.z)
				p.rotation.y = atan2(back.x, back.z)  # eteen -Z = poispäin lyöjästä
				p.velocity = Vector3.ZERO
				if mj.hits >= 10:
					_miss_from = mj._hitter_i
					p.global_position += Vector3(0, 0, 2.5)  # pois pallon tieltä: jätetään lyömättä
					step = 5
					ts = clock
				elif mj._quality(p) > 0.0 and not mj._swing.has(p):
					mj._cool = 0.0
					mj.act()
			if mj._state == "dead" and step == 4:
				print("ralli päättyi %d lyöntiin" % mj.hits)
				if mj.hits < 10:
					_prev_hits = 0
					step = 6
					ts = clock
			elif t > 120.0:
				print("tila %s lyöntejä %d kohde %d lyöjä %d pallo %s" % [mj._state, mj.hits, mj._target_i, mj._hitter_i, mj._pos])
				check(false, "ralli jumissa")
				return true
		5:
			if mj._state == "dead" or mj._state == "idle":
				print("lyöntejä %d (pelaaja %d, tietokone %d), ennätys %d" % [mj.hits, my_hits, ai_hits, mj.record])
				check(ai_hits >= 5, "tietokone lyö hännällä")
				check(my_hits >= 1, "pelaaja lyö hännällä (%d)" % my_hits)  # tietokone arpoo kohteensa: lyöntien määrä vaihtelee
				check(mj.record >= 10, "pisin ralli tallentui")
				var lp: Dictionary = mj.last_point
				print("rallin loppu %s" % lp)
				check(int(lp.target) == main.player_index and mj._server == main.player_index, "lyömättä jäänyt pallo päätti rallin, pelaaja syöttää")
				var cfg := ConfigFile.new()
				check(cfg.load(mj.save_path) == OK and int(cfg.get_value("majavapallo", "ennatys", 0)) == mj.record, "ennätys tiedostossa")
				next()
			elif t > 10.0:
				check(false, "pallo ei pudonnut")
				next()
		6:
			if mj._state == "idle" and step == 6 and mj.record < 10:
				# Tietokone huti ennen tavoitetta: piste pelaajalle ja uusi syöttö.
				if mj._server == main.player_index:
					_to_spot()
					mj.act()
			# Syöttö lähti (pelaajan yllä tai tietokoneen itse): jatketaan rallia. Tarkistus myös lentotilassa, muuten tietokoneen
			# syöttö jäi huomaamatta ja testi odotti aikarajaan asti (#27).
			if mj.record < 10 and mj._state == "fly" and mj.hits >= 1:
				_prev_hits = mj.hits
				step = 4
				ts = clock
				return false
			if mj.record >= 10 and (mj._state == "idle" or mj._state == "dead") and t > 1.0:
				# Karkaava pallo päättää rallin: seuraavaksi syöttää kohde.
				var tgt := -1
				for pl in mj.players:
					if pl.i != main.player_index:
						tgt = pl.i
						break
				var c: Vector3 = mj._spot_pos(-1)
				mj._state = "idle"
				mj._launch(main.player_index, tgt, c + Vector3.UP * 0.4, Vector3(9.0, 3.0, 0.0), 1, 77)
				_miss_from = tgt
				next()
		7:
			if mj._state == "dead":
				check(String(mj.last_point.get("why", "")) in ["away", "bounce"] and mj._server == _miss_from, "karannut pallo päätti rallin, kohde syöttää (%s)" % mj.last_point)
				next()
			elif t > 6.0:
				check(false, "karkaava pallo ei päättänyt rallia (%s, pomppuja %d)" % [mj._state, mj._bounces])
				next()
		8:
			if t > 2.0:
				var w: Vector2 = M.fw(0.0, -M.FIELD_H.y - 8.0)
				p.global_position = Vector3(w.x, Terrain.h(w.x, w.y) + 0.2, w.y)
				next()
		9:
			if t > 1.0:
				check(not mj.active, "kentältä poistuminen lopettaa")
				check(p.crawl == null and p.body().transform.is_equal_approx(Transform3D.IDENTITY), "pelaaja nousi konttauksesta")
				var back := 0
				for j in main.crew.size():
					if main.crew_modes[j] == "ai" and main.crew[j].brain is AiS:
						back += 1
				check(back == 3, "tietokoneen hahmot palasivat omiin puuhiinsa")
				DirAccess.remove_absolute(ProjectSettings.globalize_path("user://majavapallo_testi_%d.cfg" % OS.get_process_id()))
				print("vikoja %d" % fails)
				quit(1 if fails > 0 else 0)
				return false
	if clock > 420.0:
		check(false, "aikaraja (vaihe %d)" % step)
		quit(1)
	return false


## Pelaaja omalle paikalleen takapuoli keskelle päin.
func _to_spot() -> void:
	var p: CharacterBody3D = main.player
	var mj: Node3D = main.majava
	var me: Dictionary = mj._me()
	var sp: Vector3 = mj._spot_pos(me.spot)
	var c: Vector3 = mj._spot_pos(-1)
	p.global_position = sp + Vector3.UP * 0.1
	p.rotation.y = atan2(c.x - sp.x, c.z - sp.z)  # eteen -Z poispäin keskeltä
	p.velocity = Vector3.ZERO
