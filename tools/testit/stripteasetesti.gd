extends SceneTree
## Happy Beachin lavan stripteasen testi (striptease.gd, baari.gd "show" ja "esitys"):
##   godot --headless --fixed-fps 60 --path . -s tools/testit/stripteasetesti.gd
##   kuvat: godot --fixed-fps 60 --path . -s tools/testit/stripteasetesti.gd -- <kansio>
## - Sinikan show: Sinikka lavalla yleisöön päin, kamera yleisössä, yläosa irtoaa liikkeen "Yläosa auki" lopussa ja
##   lentää yleisöön; housut alas, stringi (stringi.gd) näkyviin ja housut yleisöön; lopussa vaatteet takaisin, stringi
##   pois ja iho ennallaan, Sinikka tiskille, luiden ohitukset nollassa.
## - Pelaajan esitys: lavan toimintopiste, rytmipalkki ennen jokaista liikettä, osumat tuovat seteleitä, seitsemän
##   liikettä loppuun ("valmis"), setelit pelimerkkeihin, pelaajan oma animointi (crawl) palaa.
## - Tankoliikkeet: keinahdus tangon vieressä, kiipeäminen nostaa tanssijan tangossa; setelit lentävät lavalle.
## - Kolme ohi mennyttä painallusta: ote lipsuu kahdesti, kolmannella kaatuminen ja esitys loppuu ("horjui").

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


## Kuva kerran (kansio annettu); palauttaa true ensimmäisellä kerralla, jolloin samaan kohtaan liittyvät tarkistukset
## ajetaan kerran.
func shot(name: String) -> bool:
	if shots.has(name):
		return false
	shots[name] = true
	if out != "":
		root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
		print("kuva ", name)
	return true


func _strip() -> Node:
	return main.baari._strip


## Liikkeen indeksi nimellä (striptease.gd MOVES).
func _mi(nimi: String) -> int:
	for i in S.MOVES.size():
		if S.MOVES[i].nimi == nimi:
			return i
	return -1


## Liike käynnissä ja vähintään t sekuntia kulunut.
func _at(s: Node, nimi: String, t: float) -> bool:
	return s != null and s._phase == "move" and s._i == _mi(nimi) and s._pt > t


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
			if s == null:
				step = 11
				return false
			var sk: Node3D = h.sinikka
			check(sk.top_mi != null and sk.top_mi.visible, "Sinikalla yläosa alussa")
			check(get_root().get_viewport().get_camera_3d() == s._cam, "kamera yleisössä")
			step = 2
		2:
			var s: Node = _strip()
			if _at(s, "Kävely tangon ympäri", 1.5):
				shot("sinikka_0_kavely")
			if _at(s, "Keinahdus", 1.5):
				if shot("sinikka_2_keinahdus"):
					check(s._mover.global_position.distance_to(s.pole_base) < 0.35, "keinahdus tangon vieressä")
			if _at(s, "Hiusten heilautus", 1.6):
				shot("sinikka_3_hiukset")
			if _at(s, "Yläosa auki", 1.8):
				shot("sinikka_4_solmu")
			if _at(s, "Yläosan heitto", 1.2):
				shot("sinikka_5_pyoritys")
				var sk: Node3D = h.sinikka
				check(not sk.top_mi.visible and s._prop != null, "yläosa irti ja kädessä")
				var pants_on := false
				for mi in sk.skeleton.get_children():
					if mi is MeshInstance3D and String(mi.name).begins_with("Pants_") and mi.visible:
						pants_on = true
				check(pants_on, "housut vielä jalassa")
				step = 3
		3:
			var s: Node = _strip()
			if s._i > _mi("Yläosan heitto"):
				check(s._landed.size() == 1 and s._landed[0].global_position.distance_to(s.land_pos) < 0.05, "yläosa lensi yleisöön")
				step = 4
		4:
			var s: Node = _strip()
			if _at(s, "Tuulimylly", 1.5):
				shot("sinikka_6_tuulimylly")
			if _at(s, "Kiipeäminen", 2.8):
				if shot("sinikka_7_kiipeaminen"):
					check(s.dancer.global_position.y > s.pole_base.y + 0.6, "kiipeäminen nostaa tanssijan tangossa")
			if _at(s, "Housut alas", 1.2):
				shot("sinikka_9_housut")
			if _at(s, "Housujen heitto", 1.2):
				if shot("sinikka_10_housuheitto"):
					var sk: Node3D = h.sinikka
					check(not sk.pants_mi.visible and is_instance_valid(s._stringi) and s._stringi.visible and s._prop != null,
						"housut pois: stringi näkyy, housut kädessä")
					check(sk.has_meta("stringi_iho") and sk.body_mi.mesh != sk.get_meta("stringi_iho"), "iho painettu stringin alla")
			if _at(s, "Shimmy", 1.5):
				if shot("sinikka_11_shimmy"):
					check(s._landed.size() == 2, "housut lensivät yleisöön")
			if s != null and s._phase == "end":
				shot("sinikka_12_loppu")
			if main.activity == "":
				var sk: Node3D = h.sinikka
				check(sk.top_mi.visible and sk.pants_mi.visible, "show loppui: yläosa ja housut takaisin")
				check(not sk.has_meta("stringi_iho") and sk.skeleton.get_node_or_null("Stringi") == null, "stringi pois, iho ennallaan")
				check(sk.position.distance_to(Vector3(-1.0, Hb.FLOOR_H, -11.1)) < 0.05, "Sinikka takaisin tiskillä")
				var zero := true
				for b: String in S.BONES:
					if sk._overrides.has(b) and absf(sk._overrides[b][1]) > 1e-6:
						zero = false
				check(zero and sk._ik.is_empty(), "ohitukset ja IK nollattu")
				check(not h._seurue[0]._ik.has("arm_l"), "taputus loppui esityksen jälkeen")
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
			if _at(s, "Yläosan heitto", 1.2):
				shot("pelaaja_5_pyoritys")
			if _at(s, "Kiipeäminen", 2.8):
				shot("pelaaja_7_kiipeaminen")
			if s._phase == "move" and s._pt > 0.3 and s._clap_t > 0.5 and not shots.has("taputus"):
				shot("taputus")
				var sr: Node3D = main.world.happy._seurue[0]
				check(sr._ik.has("arm_l") and sr._ik.has("arm_r"), "seurue taputtaa onnistuneen liikkeen jälkeen")
			if _at(s, "Housujen heitto", 0.8):
				if shot("pelaaja_10_housuheitto"):
					check(is_instance_valid(s._stringi) and s._stringi.visible, "pelaajalla stringi housujen alla")
			if s._phase == "move" and s._i == 2 and not shots.has("setelit"):
				shots["setelit"] = true
				check(s._bills.size() > 0, "setelit lentävät lavalle (%d)" % s._bills.size())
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
				if misses < 3:
					check(s._phase == "slip", "ohi: ote lipsuu %d" % misses)
				else:
					check(s._phase == "fall", "kolmas ohi: tanssija kaatuu lavalle")
		11:
			print("Stripteasetesti valmis, virheitä: %d" % fails)
			quit(1 if fails > 0 else 0)
	return false
