extends SceneTree
## Mökin arjen testi (headless): godot --headless --fixed-fps 60 --path . -s tools/testit/arkitesti.gd
## - Päikkärit: ylämökin ovi metsän puolella, Santtu nukkuu (kunto täyteen, humala laskee); Jukka ei nuku.
## - Jukan aamukahvit liedellä: vesi kiehuu, purut, pannu pois vaahdon noustessa -> neljä kuppia pöytään;
##   pöytään istuva juo kupin. Muut eivät osaa keittää.
## - Mustikat: metsässä mättäitä; kourallisia syömällä Santun kaari pitenee, mutta jää Markon kaaren alle.
## - Kätköosoitin: kompassi näyttää lähimmän kätkön (saunan takana tai rannan rinteessä).
## - Päikkärit vain klo 15-18 ja vasta tarinan toisena päivänä (testi ajaa 8.7.); välianimaatiossa porukan oikeat hahmot (Santtu, Marko, Jaakko) nukkumassa,
##   päikkärien jälkeen Jukka huutaa kahville, ja klo 16 porukka lähtee päikkäreille.
## - Saunan lämmitys: halot halkovajasta kiukaaseen, sammunut tuli jäähdyttää saunan, tietokone hakee haloja.

var main: Node3D
var Mokki: GDScript
var Terrain: GDScript
var fails := 0
var step := 0
var clock := 0.0
var ts := 0.0
var _lit := false
var arcs := {}


func _initialize() -> void:
	load("res://scripts/main.gd").skip_menu = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	Mokki = load("res://scripts/mokki.gd")
	Terrain = load("res://scripts/terrain.gd")


func check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "VIKA ") + what)
	if not ok:
		fails += 1


func next() -> void:
	step += 1
	ts = clock


func _put(p: CharacterBody3D, at: Vector3) -> void:
	p.global_position = at + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO


func _process(delta: float) -> bool:
	clock += delta
	if main == null or main.get_script() == null:
		print("VIKA peli ei käynnisty")
		quit(1 if fails > 0 else 0)
		return true
	var t := clock - ts
	var p: CharacterBody3D = main.player
	var m: Node3D = main.world.mokki
	match step:
		0:
			if clock > 2.0:
				for c in main.crew:
					if c != p:
						c.brain = null
						var w: Vector2 = Mokki.yw(-9.5, -2.5 + 1.2 * main.crew.find(c))
						_put(c, Vector3(w.x, Mokki.DY, w.y))
				# Ovi metsän puolella: oven edusta on järven puolta kauempana järvestä kuin mökin keskipiste.
				var d: Vector3 = Mokki.cabin_door()
				var lake_side: float = Mokki.wc(Vector2(d.x, d.z)).y
				check(lake_side < -Mokki.CABIN_HV, "ylämökin ovi metsän puolella (v %.2f)" % lake_side)
				p.promille = 1.9  # kohtalaisessa humalassa
				p.stamina = 20.0
				_put(p, Mokki.cabin_point(Mokki.CABIN_BED_SPOT))  # nukkumaan mennään sängyn vierestä
				main.sun.t_utc = main.sun._local_to_utc(2026, 7, 8, 12, 0)
				next()
		1:
			if t > 0.5:
				var early: Dictionary = main._interaction()
				check(not early.has("cb") and str(early.get("text", "")).contains("klo 15–18"), "ennen klo 15 ei päikkäreitä: %s" % early.get("text", ""))
				main.sun.t_utc = main.sun._local_to_utc(2026, 7, 8, 15, 30)
				var it: Dictionary = main._interaction()
				check(str(it.get("text", "")).contains("päikkäre"), "päikkärikehote: %s" % it.get("text", ""))
				it.cb.call()
				check(p.hidden_inside and not p.controls_enabled, "nukkumassa sisällä")
				check(main._nap_scene.visible and main._nap_scene.cam.current, "välianimaatio mökin sisältä")
				check(main._nap_scene.sleepers.size() == 3, "kolme porukan hahmoa nukkumassa")
				next()
		2:
			if t > main.NAP_T + 0.5:
				check(not p.hidden_inside and p.controls_enabled and main._nap_t <= 0.0, "heräsi päikkäreiltä")
				check(p.stamina >= 99.0 and p.promille < 0.8, "kunto täynnä, humala laskenut (%.1f ‰)" % p.promille)
				check(main.kahvi.kupit == 0 and main._coffee_pending, "ilman keitettyä kahvia Jukka ei huuda eikä kahvia ole")
				main.kahvi.add(4)  # tietokoneen Jukka keitti kahvit
				main._process(0.0)
				var called := false
				for e in main.chat._lines:
					if (e[0] as Label).text.begins_with("Jukka:"):
						called = true
				check(called and main.kahvi.kupit >= 4, "Jukka huutaa kahville, kun kupit ovat pöydässä (%d)" % main.kahvi.kupit)
				main.sun.t_utc = main.sun._local_to_utc(2026, 7, 8, 12, 0)  # loput testistä päivällä, ei päikkäreitä
				main.choose_character(3)  # Jukka
				next()
		3:
			if t > 0.5:
				p = main.player
				for c in main.crew:
					if c != p:
						c.brain = null
				_put(p, Mokki.cabin_point(Mokki.CABIN_BED_SPOT))
				next()
		4:
			if t > 0.5:
				var it: Dictionary = main._interaction()
				check(not it.has("cb") and str(it.get("text", "")).contains("Jukka ei nuku"), "Jukka ei nuku: %s" % it.get("text", ""))
				_put(p, m.cook_spot)
				next()
		5:
			if t > 0.5:
				var it: Dictionary = main._interaction()
				check(str(it.get("text", "")).contains("aamukahvit"), "kahvikehote: %s" % it.get("text", ""))
				it.cb.call()
				check(main.activity == "kahvi", "kahvinkeitto alkoi")
				main.kahvi.act()  # pannu liedelle
				next()
		6:
			if main.kahvi._p >= 0.85:
				main.kahvi.act()  # purut
				next()
			elif t > 15.0:
				check(false, "vesi ei kiehunut")
				next()
		7:
			if main.kahvi._p >= 0.75:
				var before: int = main.kahvi.kupit
				main.kahvi.act()  # pannu pois
				check(main.kahvi.kupit == before + 4, "täydellinen pannukahvi: %d kuppia" % main.kahvi.kupit)
				main.end_activity()
				next()
			elif t > 10.0:
				check(false, "vaahto ei noussut")
				next()
		8:
			if t > 0.5:
				p.promille = 1.0
				var n: int = main.kahvi.kupit
				main.kahvi.drink()
				check(main.kahvi.kupit == n - 1 and p.promille < 0.75, "kahvikupista humala laskee")
				main.choose_character(0)  # Santtu
				next()
		9:
			# Muut eivät osaa keittää.
			if t > 0.5:
				p = main.player
				_put(p, m.cook_spot)
				next()
		10:
			if t > 0.5:
				var it: Dictionary = main._interaction()
				check(not it.has("cb") and str(it.get("text", "")).contains("Jukka keittää"), "Santtu ei keitä: %s" % it.get("text", ""))
				var bushes: Array = main.mustikat.bushes
				print("mustikkamättäitä %d" % bushes.size())
				check(bushes.size() >= 25, "metsässä mustikkamättäitä")
				arcs["ennen"] = _arc(p)
				next()
		11:
			# Syödään kourallisia eri mättäistä, kunnes mustikkavoima on täynnä.
			var bushes: Array = main.mustikat.bushes
			var n: int = main.mustikat.eaten.get(0, 0)
			if n < main.Mustikat.MAX:
				for b in bushes:
					if b.t <= 0.0:
						_put(p, b.p)
						break
				if t > 0.2:
					var it: Dictionary = main._interaction()
					if str(it.get("text", "")).contains("mustikoita"):
						it.cb.call()
					ts = clock
			else:
				check(true, "söi %d kourallista mustikoita" % n)
				next()
		12:
			if t > 0.3:
				arcs["jalkeen"] = _arc(p)
				_put(p, m.points.piha)  # pois Markon suihkun tieltä
				main.choose_character(1)
				next()
		13:
			if t > 0.5:
				arcs["marko"] = _arc(main.player)
				print("kaari Santtu ennen %.2f m, mustikoiden jälkeen %.2f m, Marko %.2f m" % [arcs.ennen, arcs.jalkeen, arcs.marko])
				check(arcs.jalkeen > arcs.ennen + 0.6, "mustikat pidentävät kaarta")
				check(arcs.jalkeen < arcs.marko - 0.5, "Markon kaari on silti komein")
				main.choose_character(0)
				next()
		14:
			if t > 0.5:
				p = main.player
				_put(p, m.points.sauna_ovi)
				main._update_hud()
				var c: Vector2 = main._compass.cache
				check(c.distance_to(Vector2(m.stash_pos.x, m.stash_pos.z)) < 0.1, "osoitin saunalla: saunan takana oleva kätkö")
				var rs: Vector3 = main.world.ranta.stash_pos
				_put(p, rs + Vector3(-15, 0, 0))
				main._update_hud()
				c = main._compass.cache
				check(c.distance_to(Vector2(rs.x, rs.z)) < 0.1, "osoitin rannalla: rannan kätkö (%s)" % main._compass.cache_text)
				# Saunan kätkö: rinteessä takakulun takana, oven edustalta ei ylety.
				_put(p, m.points.sauna_ovi)
				check(not main._near_stash(), "saunan kätkö ei näy oven edustalle")
				_put(p, m.stash_pos)
				check(main._near_stash() and main._interaction().get("text", "").begins_with("E: kylmä olut"), "saunan kätkö takakulusta")
				var q: Vector2 = Mokki.wy(Vector2(m.stash_pos.x, m.stash_pos.z))
				check(q.y < Mokki.BACK, "kätkö saunan takana (v %.2f)" % q.y)
				next()
		15:
			# Saunan lämmitys: halot halkovajasta kiukaaseen.
			var sa: Node = main.sauna
			sa.fire = 0.0
			sa.temp = 40.0
			_put(p, Mokki.woodshed_spot())
			var it: Dictionary = main._interaction()
			check(str(it.get("text", "")).contains("halot syliin"), "halkovajan kehote: %s" % it.get("text", ""))
			it.cb.call()
			check(sa.carried.get(0, 0) == sa.CARRY, "halot sylissä")
			_put(p, m.kiuas_pos + Vector3(0.6, 0, 0.0) - Vector3(0, m.kiuas_pos.y - Mokki.DY, 0))
			next()
		16:
			if t > 0.3:
				var sa: Node = main.sauna
				if main.sytytys == null and not _lit:
					# Sammunut kiuas sytytetään minipelillä: pelti auki, klapit ja syttö pyramidiksi, tikku.
					var it: Dictionary = main._interaction()
					check(str(it.get("text", "")).contains("sytytä tuli"), "kiukaan kehote: %s" % it.get("text", ""))
					it.cb.call()
					check(main.sytytys != null, "sytytysminipeli aukeaa")
					_lit = true
					var g: Node = main.sytytys
					g._t = 1.0
					g.toggle_damper()
					for slot in [0, 2, 1, 3, 4]:
						g.place(slot)
					g.light()
				elif main.sytytys == null:
					check(sa.fire > 550.0 and sa.carried[0] == 0 and sa.damper, "sytytys onnistui: neljä halkoa palaa (%.0f s)" % sa.fire)
					next()
		17:
			if t > 5.0:
				var sa: Node = main.sauna
				check(sa.temp > 41.0, "sauna lämpenee (%.1f °C)" % sa.temp)
				sa.fire = 0.0
				sa.temp = 60.0
				next()
		18:
			if t > 5.0:
				var sa: Node = main.sauna
				check(sa.temp < 59.5 and sa.fire_text() == "tuli sammunut", "sammunut tuli: sauna jäähtyy (%.1f °C)" % sa.temp)
				# Tietokone hakee haloja, kun tuli on sammunut.
				main.sun.t_utc = main.sun._local_to_utc(2026, 7, 8, 13, 0)  # päivä: ei auringonlaskua eikä päikkäreitä
				var j: CharacterBody3D = main.crew[2]
				j.brain = load("res://scripts/ai.gd").new(j, m, main.sun, "Jaakko")
				j.brain._start("lammitys")
				next()
		19:
			if main.sauna.fire > 100.0:
				print("tietokoneen Jaakko lisäsi haloja %.1f s:n jälkeen" % t)
				check(true, "tietokone lämmittää saunan")
				next()
			elif t > 90.0:
				var j: CharacterBody3D = main.crew[2]
				print("Jaakko %s %s polku %d tila %s" % [Mokki.wy(Vector2(j.global_position.x, j.global_position.z)), j.brain.activity, j.brain._path.size(), j.brain._state])
				check(false, "tietokone ei lisännyt haloja")
				next()
		20:
			# Klo 16: porukka lähtee päikkäreille, Jukka keittää kahvit.
			main.sun.t_utc = main.sun._local_to_utc(2026, 7, 8, 15, 59)
			for j in [1, 2, 3]:
				var c: CharacterBody3D = main.crew[j]
				c.brain = load("res://scripts/ai.gd").new(c, m, main.sun, main.Porukka.CREW[j].name)
				c.brain._start("aurinko")  # satunnainen puuha (sauna, ruoka) ei saa estää päikkäreille lähtöä
			next()
		21:
			if t > 4.0:
				var acts := []
				for j in [1, 2, 3]:
					acts.append(main.crew[j].brain.activity)
				print("klo %s: %s" % [main.sun.clock_text(), acts])
				check(acts[0] == "paikkarit" and acts[1] == "paikkarit", "Marko ja Jaakko lähtevät päikkäreille")
				check(acts[2] == "kahvi", "Jukka keittää kahvit")
				var talked := false
				for e in main.chat._lines:
					if (e[0] as Label).text.begins_with("Marko:") or (e[0] as Label).text.begins_with("Jaakko:"):
						talked = true
				check(talked, "porukka juttelee päikkäreistä")
				print("vikoja %d" % fails)
				quit(1 if fails > 0 else 0)
				return true
	if clock > 200.0:
		check(false, "aikaraja (vaihe %d)" % step)
		quit(1 if fails > 0 else 0)
		return true
	return false


## Kaaren pituus suoraan pitkospuiden alusta alamäkeen: pissa käynnissä hetki täydellä paineella.
func _arc(p: CharacterBody3D) -> float:
	var q: Vector2 = Mokki.PEE_SPOT
	var w: Vector2 = Mokki.yw(q.x, q.y)
	p.global_position = Vector3(w.x, Mokki.duck_y(q, 2.0) + 0.1, w.y)
	var d: Vector2 = Mokki.EAST * 0.8 + Mokki.LAKE * 0.6
	p.rotation.y = atan2(-d.x, -d.y)
	p.velocity = Vector3.ZERO
	var ps: Node3D = main.pissa
	ps.start()
	ps._t = 1.0
	var best := 0.0
	for k in 60:
		ps._physics_process(1.0 / 60.0)
		best = maxf(best, ps._mine.dist)
	ps.stop()
	return best
