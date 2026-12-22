extends SceneTree
## Happy Beachin lavan stripteasen testi (striptease.gd, baari.gd "show" ja "esitys"):
##   godot --headless --fixed-fps 60 --path . -s tools/testit/stripteasetesti.gd
##   kuvat: godot --fixed-fps 60 --path . -s tools/testit/stripteasetesti.gd -- <kansio>
## - Sinikan show: Sinikka lavalla yleisöön päin, kamera yleisössä, yläosa irtoaa liikkeen "Yläosa auki" lopussa ja
##   lentää yleisöön, alaosa pysyy; lopussa yläosa takaisin, Sinikka tiskille, luiden ohitukset nollassa.
## - Pelaajan esitys: lavan toimintopiste, rytmipalkki ennen jokaista liikettä, osumat tuovat seteleitä, seitsemän
##   liikettä loppuun ("valmis"), setelit pelimerkkeihin, pelaajan oma animointi (crawl) palaa.
## - Kolme ohi mennyttä painallusta: esitys loppuu ("horjui").

var main: Node3D
var fails := 0
var frames := 0
var step := 0
var wait := 0
var out := ""
var Hb: GDScript
var S: GDScript
var shots := {}
var tokens0 := 0
var misses := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
		DirAccess.make_dir_recursive_absolute(out)
	load("res://scripts/main.gd").skip_menu = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	root.size = Vector2i(1280, 720)
	Hb = load("res://scripts/happybeach.gd")
	S = load("res://scripts/striptease.gd")


func check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "VIKA ") + what)
	if not ok:
		fails += 1


func shot(name: String) -> void:
	if out == "" or shots.has(name):
		return
	shots[name] = true
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("kuva ", name)


func _strip() -> Node:
	return main.baari._strip


func _process(_d: float) -> bool:
	frames += 1
	if frames < 60:
		return false
	if wait > 0:
		wait -= 1
		return false
	var h: Node3D = main.world.happy
	match step:
		0:
			main.sun.t_utc = main.sun._local_to_utc(2026, 7, 11, 22, 0)
			main.sun._update(true)
			main.player.set_dressed(true)
			var e: Array = Hb.SPOTS["sinikka"]
			main.player.global_position = h.world_at(e[0], e[1])
			main.player.velocity = Vector3.ZERO
			step = 1
			wait = 5
		1:
			main.baari._force = "show"
			main.start_activity("baari")
			var s: Node = _strip()
			check(s != null and s.get_script() == S and not s.interactive and s.dancer == h.sinikka, "Sinikan show alkaa (ei pelattava)")
			var sk: Node3D = h.sinikka
			check(sk.top_mi != null and sk.top_mi.visible, "Sinikalla yläosa alussa")
			check(get_root().get_viewport().get_camera_3d() == s._cam, "kamera yleisössä")
			step = 2
		2:
			var s: Node = _strip()
			if s._phase == "move" and s._i == 1 and s._pt > 1.6:
				shot("sinikka_1_hiukset")
			if s._phase == "move" and s._i == 3 and s._pt > 1.8:
				shot("sinikka_3_solmu")
			if s._phase == "move" and s._i == 4 and s._pt > 1.2:
				shot("sinikka_4_pyoritys")
				var sk: Node3D = h.sinikka
				check(not sk.top_mi.visible and s._prop != null, "yläosa irti ja kädessä")
				var pants_on := false
				for mi in sk.skeleton.get_children():
					if mi is MeshInstance3D and String(mi.name).begins_with("Pants_") and mi.visible:
						pants_on = true
				check(pants_on, "alaosa pysyy päällä")
				step = 3
		3:
			var s: Node = _strip()
			if s._i >= 5:
				check(s._prop_t >= S.FLY_T and s._prop.global_position.distance_to(s.land_pos) < 0.05, "yläosa lensi yleisöön")
				step = 4
		4:
			var s: Node = _strip()
			if s != null and s._phase == "move" and s._i == 5 and s._pt > 1.5:
				shot("sinikka_5_shimmy")
			if s != null and s._phase == "end":
				shot("sinikka_6_loppu")
			if main.activity == "":
				var sk: Node3D = h.sinikka
				check(sk.top_mi.visible, "show loppui: yläosa takaisin")
				check(sk.position.distance_to(Vector3(-1.0, Hb.FLOOR_H, -11.1)) < 0.05, "Sinikka takaisin tiskillä")
				var zero := true
				for b: String in S.BONES:
					if sk._overrides.has(b) and absf(sk._overrides[b][1]) > 1e-6:
						zero = false
				check(zero and sk._ik.is_empty(), "ohitukset ja IK nollattu")
				step = 5
				wait = 10
		5:
			var e: Array = Hb.SPOTS["esitys"]
			main.player.global_position = h.world_at(e[0], e[1])
			main.player.velocity = Vector3.ZERO
			step = 6
			wait = 3
		6:
			check(h.spot_at(main.player.global_position).get("id", "") == "esitys", "lavan toimintopiste")
			tokens0 = main.baari._tokens
			main.start_activity("baari")
			var s: Node = _strip()
			check(s != null and s.interactive and s.body == main.player and main.player.crawl == s, "pelaajan esitys alkaa")
			check(main.player.global_position.y > h.world_at(1.5, 10.6).y + 0.25, "pelaaja lavalla")
			step = 7
		7:
			var s: Node = _strip()
			if s == null:
				step = 8
				return false
			if s._phase == "wait":
				if s._i == 0:
					shot("pelaaja_0_odotus")
				var before: float = s.tips
				s._mark = 0.5
				s.press()
				check(s._phase == "move" and s.tips > before, "liike %d osuu: setelit %d €" % [s._i, roundi(s.tips)])
			if s._phase == "move" and s._i == 4 and s._pt > 1.2:
				shot("pelaaja_4_pyoritys")
		8:
			check(main.activity == "" and main.baari._tokens > tokens0, "esitys loppuun, setelit pelimerkkeihin (%d -> %d €)" % [tokens0, main.baari._tokens])
			check(main.player.crawl == null and main.player.body().top_mi == null or main.player.body().top_mi.visible, "oma animointi ja yläosa palasivat")
			main.player.global_position = h.world_at(Hb.SPOTS["esitys"][0], Hb.SPOTS["esitys"][1])
			step = 9
			wait = 3
		9:
			check(main.world.happy.spot_at(main.player.global_position).get("id", "") == "esitys", "lavan toimintopiste uudelleen")
			main.start_activity("baari")
			step = 10
		10:
			var s: Node = _strip()
			if s == null:
				check(main.activity == "" and misses == 3, "kolme horjahdusta lopettaa esityksen (horjahduksia %d, aktiviteetti \"%s\")" % [misses, main.activity])
				step = 11
				return false
			if s._phase == "wait":
				s._mark = 0.0
				s.press()
				misses += 1
				check(s._phase == "slip", "ohi: horjahdus %d" % misses)
		11:
			print("Stripteasetesti valmis, virheitä: %d" % fails)
			quit(1 if fails > 0 else 0)
	return false
