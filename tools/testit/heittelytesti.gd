extends SceneTree
## Heittopelit vedessä (headless): godot --headless --fixed-fps 60 --path . -s tools/testit/heittelytesti.gd [-- frisbee]
##   kuvat: godot --fixed-fps 60 --path . -s tools/testit/heittelytesti.gd -- <amerikanpallo|frisbee> <kansio>
## - Vedessä E avaa pelivalinnan (amerikanpallo tai frisbee), valinta aloittaa pelin, ja tietokoneen hahmot kahlaavat.
## - Aloittaja pitää palloa. Heitto: E aloittaa suuntamittarin, E lukitsee, E lukitsee voiman; osumat vihreälle ja
##   merkille vievät pallon kaverille. Tietokone ottaa kiinni ja heittää tähdättyään.
## - Pelaaja ottaa omalle vuorolleen tulevat pallot kiinni E:llä oikealla hetkellä (pallo jää käteen); liian aikaisin
##   painettu E ei ota kiinni.
## - Huono heitto (suunta reunassa, voima täysillä) menee ohi: pallo veteen ja sarja päättyy, ennätys tallentuu.
## - F lopettaa pelin, ja tietokoneen hahmot palaavat omiin puuhiinsa.

const AiS := preload("res://scripts/ai.gd")
const Terrain := preload("res://scripts/terrain.gd")

var main: Node3D
var kind := "amerikanpallo"
var out := ""
var tn: Node3D
var fails := 0
var step := 0
var clock := 0.0
var ts := 0.0
var my_throws := 0
var my_catches := 0
var ai_catches := 0
var early_checked := false
var shots := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		kind = args[0]
	if args.size() > 1:
		out = args[1]
		DirAccess.make_dir_recursive_absolute(out)
	load("res://scripts/main.gd").skip_menu = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	root.size = Vector2i(1280, 720)


func check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "VIKA ") + what)
	if not ok:
		fails += 1


func shot(name: String) -> void:
	if out == "" or shots.has(name):
		return
	shots[name] = true
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, kind, name])
	print("kuva ", name)


func next() -> void:
	step += 1
	ts = clock


func _key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)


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
				tn = main.frisbee if kind == "frisbee" else main.heittely
				main.sun.t_utc = main.sun._local_to_utc(2026, 7, 7, 14, 0)
				tn.save_path = "user://%s_testi_%d.cfg" % [kind, OS.get_process_id()]  # oma tiedosto: rinnakkaiset ajot eivät sotke
				tn.record = 0
				p.global_position = tn._spot_pos(-1) + Vector3.UP * 0.1
				p.velocity = Vector3.ZERO
				next()
		1:
			if t > 0.5:
				var it: Dictionary = main._interaction()
				check(str(it.get("text", "")).contains("amerikanpallo tai frisbee"), "kehote vedessä: %s" % it.get("text", ""))
				it.cb.call()
				check(main._picker != null and not p.controls_enabled, "pelivalinta auki")
				next()
		2:
			if t > 0.3:
				shot("0_valinta")
				if kind == "frisbee":
					_key(KEY_DOWN)
				_key(KEY_E)
				next()
		3:
			if t > 0.3:
				check(main._picker == null and tn.active and tn.players.size() == 4 and p.controls_enabled, "%s alkoi, mukana %d" % [tn.title, tn.players.size()])
				check(tn._state == "hold" and tn._holder == main.player_index, "aloittaja pitää palloa")
				next()
		4:
			var ready: Array = tn.players.filter(func(pl: Dictionary) -> bool: return not tn._brains.has(pl.i) or tn._brains[pl.i].ready)
			if ready.size() == 4 or t > 90.0:
				check(ready.size() == 4, "tietokoneen hahmot paikoillaan (%.1f s)" % t)
				_to_spot()
				next()
		5:
			# Sarja: oma heitto mittareilla, kiinniotot E:llä oikealla hetkellä.
			if tn._state == "hold" and tn._holder == main.player_index:
				if tn.hits >= 8:
					next()  # huono heitto
					return false
				_face_ai()
				tn._cool = 0.0
				match tn._aim:
					"":
						tn.act()
					"dir":
						shot("1_suunta")
						if absf(tn._dir_v) < tn.DIR_ZONE * 0.4:
							tn.act()
					"pow":
						var to: Dictionary = tn._choose_target(tn._me())
						var a: Vector3 = tn._spot_aim(to)
						var need: float = tn.need_power(Vector2(a.x - p.global_position.x, a.z - p.global_position.z).length())
						shot("2_voima")
						if absf(tn._pow_v - need) < tn.POW_ZONE * 0.4:
							tn.act()
							my_throws += 1
							shot("3_heitto")
			elif tn._state == "fly" and tn._target_i == main.player_index:
				var land: Vector3 = tn._landing()
				p.global_position = Vector3(land.x, p.global_position.y, land.z)
				p.velocity = Vector3.ZERO
				var dh: float = tn._pos.y - Terrain.h(p.global_position.x, p.global_position.z)
				if not early_checked and tn._vel.y > 0.0 and tn._quality(p) == 0.0:
					early_checked = true
					tn._cool = 0.0
					tn.act()
					check(tn._state == "fly", "liian aikaisin painettu E ei ota kiinni")
				if tn._vel.y < 0.0 and tn._quality(p) > 0.0 and dh < tn.hit_h + 0.2:
					tn._cool = 0.0
					shot("4_kiinniotto")
					tn.act()
					if tn._state == "hold" and tn._holder == main.player_index:
						my_catches += 1
			elif tn._state == "fly" and tn._target_i != main.player_index and tn._hitter_i == main.player_index:
				pass
			if tn._state == "dead" and step == 5 and not shots.has("dead%d" % int(clock)):
				shots["dead%d" % int(clock)] = true
				var tb: Node3D = main.crew[tn._target_i]
				print("sarja katkesi %d:een (tietokone pudotti): kohde %d %s pallo %s, will %s, q %.2f" % [tn.hits, tn._target_i, tb.global_position, tn._pos, tn._will_hit, tn._quality(tb)])
			if t > 240.0:
				var hb: Node3D = main.crew[tn._holder]
				var br = tn._brains.get(tn._holder)
				print("pitäjä %s paikalta %s, ready %s, hold_t %.1f, path %d" % [hb.global_position, tn._spot_pos(tn._player(tn._holder).spot), br.ready if br else "-", tn._hold_t, br.path.size() if br else -1])
				check(false, "sarja jumissa (tila %s, pitäjä %d, sarja %d)" % [tn._state, tn._holder, tn.hits])
				return true
		6:
			# Huono heitto: suunta lukitaan reunaan (ohi vihreästä), voima mihin tahansa.
			_face_ai()
			tn._cool = 0.0
			if tn._aim == "":
				tn.act()
			elif tn._aim == "dir" and absf(tn._dir_v) > 0.95:
				tn.act()
			elif tn._aim == "pow" and tn._pow_v > 0.97:  # liian kova: pallo yli kaverin
				var before: int = tn.hits
				tn.act()
				print("huono heitto sarjassa %d" % before)
				next()
		7:
			if tn._state == "dead" or (tn._state == "hold" and tn.hits == 0):
				check(tn.record >= 8, "ennätys tallentui (%d)" % tn.record)
				var cfg := ConfigFile.new()
				check(cfg.load(tn.save_path) == OK and int(cfg.get_value(tn.section, "ennatys", 0)) == tn.record, "ennätys tiedostossa")
				check(my_catches >= 2 and my_throws >= 2, "pelaaja heitti %d ja otti kiinni %d" % [my_throws, my_catches])
				next()
			elif t > 20.0:  # tietokone voi saada huononkin heiton kiinni; pelaaja ei ota kiinni, joten sarja päättyy pian
				check(false, "huono heitto ei pudonnut (tila %s, kohde %d)" % [tn._state, tn._target_i])
				next()
		8:
			if t > 2.0:
				_key(KEY_F)
				next()
		9:
			if t > 1.0:
				check(not tn.active and not tn.session, "F lopettaa pelin")
				var back := 0
				for j in main.crew.size():
					if main.crew_modes[j] == "ai" and main.crew[j].brain is AiS:
						back += 1
				check(back == 3, "tietokoneen hahmot palasivat omiin puuhiinsa")
				DirAccess.remove_absolute(ProjectSettings.globalize_path(tn.save_path))
				print("vikoja %d" % fails)
				quit(1 if fails > 0 else 0)
				return true
	if clock > 420.0:
		check(false, "aikaraja (vaihe %d)" % step)
		print("vikoja %d" % fails)
		quit(1)
		return true
	return false


func _to_spot() -> void:
	var p: CharacterBody3D = main.player
	var me: Dictionary = tn._me()
	p.global_position = tn._spot_pos(me.spot) + Vector3.UP * 0.1
	p.velocity = Vector3.ZERO


## Pelaaja katsomaan lähintä tietokoneen hahmoa.
func _face_ai() -> void:
	var p: CharacterBody3D = main.player
	var best: Node3D = null
	for pl in tn.players:
		if tn._brains.has(pl.i) and (best == null or (pl.body as Node3D).global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = pl.body
	if best == null:
		return
	var d := best.global_position - p.global_position
	p.rotation.y = atan2(-d.x, -d.z)
