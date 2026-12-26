extends SceneTree
## Moninpelin testi (headless, kaksi konetta): käynnistä palvelin (cd server && npx wrangler dev) ja sitten
##   godot --headless --path . -s tools/testit/moninpelitesti.gd -- --rooli=host --huone=TESTI --palvelin=ws://localhost:8787
##   godot --headless --path . -s tools/testit/moninpelitesti.gd -- --rooli=vieras --huone=TESTI --palvelin=ws://localhost:8787
## Host on Santtu ja kävelee, vieras on Marko ja soutaa kumivenettä. Kumpikin tarkistaa näkevänsä toisen liikkeet
## (host lähettää todellisen paikkansa viestillä "testi_paikka", ja vieras vertaa siihen näkemäänsä),
## vieras lisäksi, että hostin tekoälyhahmot liikkuvat, kello on sama ja hostin keskusteluviesti tuli perille.
## Äänilinkki: host "puhuu" (testisignaali mikin kehyksinä, aanilinkki.gd feed) ja vieras kuulee sen; vieras
## mykistää mikkinsä, ja host näkee sen.

class Push:
	extends RefCounted
	var throttle := 1.0
	var steer := 0.3
	var fast := false
	var jump := false

	func think(_d: float) -> void:
		pass


var main: Node3D
var role := "host"
var code := "TESTI"
var fails := 0
var t0 := 0.0
var step := 0
var start := {}
var heard_voice := false
var _feed_t := 0.0
var host_pos := Vector3.INF  # vieras: hostin ilmoittama todellinen paikka
var _pos_t := 0.0


func _initialize() -> void:
	if not Array(OS.get_cmdline_user_args()).any(func(x: String) -> bool: return x.begins_with("--rooli=")):
		push_warning("Moninpelitesti tarvitsee kaksi ajoa ja palvelimen: -- --rooli=host|vieras --huone=X --palvelin=ws://... (ks. tiedoston alku)")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rooli="):
			role = a.trim_prefix("--rooli=")
		elif a.begins_with("--huone="):
			code = a.trim_prefix("--huone=")
	load("res://scripts/main.gd").skip_menu = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_listen.call_deferred()
	t0 = Time.get_ticks_msec() / 1000.0


func _listen() -> void:
	main.mp.on("testi_paikka", func(d: Dictionary, _from: int) -> void: host_pos = Vector3(d.p[0], d.p[1], d.p[2]))


func check(ok: bool, what: String) -> void:
	print("[%s] %s%s" % [role, "OK   " if ok else "VIKA ", what])
	if not ok:
		fails += 1


## Koko testin aikaraja (s): ilman vastapuolta (toinen kone tai palvelin puuttuu) testi ei jää odottamaan loputtomiin.
const TIME_LIMIT := 240.0


func _process(_delta: float) -> bool:
	var t := Time.get_ticks_msec() / 1000.0 - t0
	var mp: Node = main.mp
	if t > TIME_LIMIT:
		check(false, "aikaraja %d s (vaihe %d): onko palvelin käynnissä ja toinen rooli ajossa?" % [TIME_LIMIT, step])
		return _end()
	match step:
		0:
			# Vieras odottaa, että host on ehtinyt huoneeseen.
			if t > (1.0 if role == "host" else 4.0):
				if role == "host":
					mp.preset = 0
					mp.net.join(code)
				else:
					mp.join(code.to_lower())
				step = 1
		1:
			if mp.online() and (role == "host" or not mp.owners.is_empty()):
				if role == "host":
					check(mp.net.room != "", "huone luotu")
				check(mp.net.is_host() == (role == "host"), "host on ensimmäinen")
				mp.claim(0 if role == "host" else 1)
				step = 2
			elif t > 20.0:
				check(false, "yhteys palvelimeen")
				return _end()
		2:
			# Host lähtee liikkeelle vasta, kun vieras on paikalla.
			if mp.mine >= 0 and (role != "host" or not mp.net.peers.is_empty()):
				var p: CharacterBody3D = main.player
				check(p == main.crew[mp.mine] and main.crew_modes[mp.mine] == "player", "oma hahmo valittu")
				if role == "host":
					p.brain = Push.new()
					p.brain.steer = 0.0
					# Aloituspaikalta järvelle päin kaide on alle puolen metrin päässä: kävellään terassin poikki toiseen suuntaan.
					p.rotation.y += PI
					main.chat.say("Moro vieras!")
				else:
					mp.voice.set_muted(true)
					p.global_position = main.boat.global_position + Vector3(0.5, 0.5, 0)
					p.enter_boat(main.boat)
					p.brain = Push.new()
				for b in main.crew:
					start[b] = b.global_position
				start["boat"] = main.boat.global_position
				start["t"] = t
				step = 3
		3:
			# Host puhuu 2-8 s: kehys 60 ms välein.
			if role == "host" and t - start.t > 2.0 and t - start.t < 8.0 and t - _feed_t >= 0.06:
				_feed_t = t
				mp.voice.feed(_speech())
			if role == "host":
				# Pysähdytään hyvissä ajoin, jotta vieras vertaa paikallaan olevaan hahmoon.
				if t - start.t > 6.0:
					main.player.brain.throttle = 0.0
				if t - _pos_t > 0.25:
					_pos_t = t
					var hp: Vector3 = main.player.global_position
					mp.send({"t": "testi_paikka", "p": [hp.x, hp.y, hp.z]})
			else:
				var pr: Dictionary = mp.voice._peers.get(mp.net.host_id, {})
				if pr.get("talk", 0.0) > 0.0 and "Santtu puhuu" in mp.voice._label.text:
					heard_voice = true
			if t - start.t > 12.0:
				_verify()
				step = 4
		4:
			# Hostin maine nollaan: yhden häviö riittää, ja koko porukka lähtee kotiin (tarina.gd _lose, viesti "tappio").
			main.tarina.active = true  # tarinatila päällä molemmilla (oikeassa pelissä aina)
			if role == "host" and not main.tarina.lost and t - start.t > 14.0:
				main.maine = 0
			if role != "host" and t - start.t > 16.0:
				check(main.tarina.lost and main.loppu.active and main.loppu.mode == "tappio", "hostin häviö lopetti pelin vieraallakin")
				check("Santtu menetti maineensa" in main.loppu._card_text, "loppukortissa kenen maine: %s" % main.loppu._card_text.replace("\n", " | "))
				return _end()
			# Host pysyy linjoilla, kunnes vieraskin on tarkistanut.
			if role == "host" and t - start.t > 22.0:
				check(main.tarina.lost and main.loppu.mode == "tappio", "oma maine nollassa: häviö")
				return _end()
	return false


func _verify() -> void:
	var mp: Node = main.mp
	var other: int = 1 if role == "host" else 0
	var o: CharacterBody3D = main.crew[other]
	check(main.crew_modes[other] == "remote", "toisen pelaajan hahmo verkosta")
	var moved: float = o.global_position.distance_to(start[o])
	print("[%s] %s liikkui %.1f m, nyt %s" % [role, o.display_name, moved, o.global_position])
	print("[%s] oma %s nyt %s" % [role, main.player.display_name, main.player.global_position])
	var bm: float = main.boat.global_position.distance_to(start.boat)
	print("[%s] vene liikkui %.1f m, nyt %s, remote %s" % [role, bm, main.boat.global_position, main.boat.remote])
	check(bm > 2.0, "kumivene liikkui")
	if role == "host":
		check("Marko · mykistetty" in mp.voice._label.text, "vieraan mykistys näkyy: %s" % mp.voice._label.text.replace("\n", " | "))
		check(o.boat == main.boat, "vieras näkyy veneessä")
		check(main.boat.remote, "veneen tila tulee soutajalta")
	else:
		check(moved > 1.0, "hostin pelaaja liikkui")
		check(o.global_position.distance_to(host_pos) < 0.2, "hostin pelaaja on oikeassa paikassa: ero %.2f m" % o.global_position.distance_to(host_pos))
		check(not main.boat.remote, "vieras soutaa itse")
		var n := 0
		for j in [2, 3]:
			var b: CharacterBody3D = main.crew[j]
			print("[%s] %s (%s) liikkui %.1f m, asento %s, sisällä %s" % [role, b.display_name, main.crew_modes[j],
				b.global_position.distance_to(start[b]), b.pose, b.hidden_inside])
			if main.crew_modes[j] == "remote" and b.brain == null:
				n += 1
		check(n == 2, "vapaat hahmot hostin tekoälyltä")
		var heard := false
		for e in main.chat._lines:
			if e[0].text == "Santtu: Moro vieras!":
				heard = true
		check(heard, "hostin viesti tuli perille")
		check(heard_voice, "hostin puhe kuului äänilinkissä")
	print("[%s] kello %s, t_utc %d" % [role, main.sun.clock_text(), int(main.sun.t_utc)])


## Testisignaali yhdeksi mikin kehykseksi (kaksi kolmioaaltoa, ylittää puhekynnyksen).
func _speech() -> PackedFloat32Array:
	var x := PackedFloat32Array()
	x.resize(main.mp.voice.FRAME)
	for k in x.size():
		x[k] = (absi((k * 37) % 4000 - 2000) - 1000) * 12 / 32767.0
	return x


func _end() -> bool:
	print("[%s] vikoja %d" % [role, fails])
	main.mp.net.leave()
	quit(1 if fails > 0 else 0)
	return true
