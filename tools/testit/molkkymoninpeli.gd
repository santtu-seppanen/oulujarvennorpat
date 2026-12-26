extends SceneTree
## Mölkyn ja kitaran moninpelitesti (headless, kaksi konetta), ajetaan kuten tennismoninpeli.gd (kaikki.sh --moninpeli):
##   godot --headless --fixed-fps 60 --path . -s tools/testit/molkkymoninpeli.gd -- --rooli=host|vieras --huone=X --palvelin=ws://localhost:8787
## Host on Santtu, vieras Marko, hostin tietokone heittää Jaakon ja Jukan puolesta. Jokaisen vuoron jälkeen kumpikin kirjaa
## pisteet ja keilojen paikat: niiden pitää olla samat. Lopuksi vieras ottaa kitaran, ja se näkyy hostilla.

const HEITOT := 8

var main: Node3D
var role := "host"
var code := "MLKY"
var fails := 0
var step := 0
var clock := 0.0
var ts := 0.0
var log_own: Array = []
var log_other: Array = []
var other_done := false
var _was := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rooli="):
			role = a.trim_prefix("--rooli=")
		elif a.begins_with("--huone="):
			code = a.trim_prefix("--huone=")
	load("res://scripts/main.gd").skip_menu = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_listen.call_deferred()


func _listen() -> void:
	main.mp.on("testi_loki", func(d: Dictionary, _from: int) -> void: log_other = d.l)
	main.mp.on("testi_valmis", func(_d: Dictionary, _from: int) -> void: other_done = true)


func check(ok: bool, what: String) -> void:
	print("[%s] %s%s" % [role, "OK   " if ok else "VIKA ", what])
	if not ok:
		fails += 1


func next() -> void:
	step += 1
	ts = clock


func _end() -> bool:
	print("[%s] vikoja %d" % [role, fails])
	main.mp.net.leave()
	quit(1 if fails > 0 else 0)
	return true


func _state(m: Node3D) -> String:
	var s := ""
	for i: int in m.order:
		s += "%d:%d/%d " % [i, m.points[i], m.misses[i]]
	for b: Node3D in m._pins:
		s += "%.2f,%.2f " % [b.global_position.x, b.global_position.z]
	return s


## Samat pisteet, ja keilojen paikat 2 cm:n tarkkuudella (viestissä paikat on pyöristetty).
func _same(a: String, b: String) -> bool:
	var x := a.split(" ", false)
	var y := b.split(" ", false)
	if x.size() != y.size():
		return false
	for k in x.size():
		if x[k].contains(":"):
			if x[k] != y[k]:
				return false
		elif absf(float(x[k].get_slice(",", 0)) - float(y[k].get_slice(",", 0))) > 0.02 \
				or absf(float(x[k].get_slice(",", 1)) - float(y[k].get_slice(",", 1))) > 0.02:
			return false
	return true


func _process(delta: float) -> bool:
	clock += delta
	var t := clock - ts
	var mp: Node = main.mp
	var m: Node3D = main.molkky
	var p: CharacterBody3D = main.player
	match step:
		0:
			if clock > (1.0 if role == "host" else 4.0):
				if role == "host":
					mp.preset = 0
					mp.net.join(code)
				else:
					mp.join(code.to_lower())
				next()
		1:
			if mp.online() and (role == "host" or not mp.owners.is_empty()):
				mp.claim(0 if role == "host" else 1)
				next()
			elif t > 20.0:
				check(false, "yhteys palvelimeen")
				return _end()
		2:
			if mp.mine >= 0 and (role != "host" or not mp.net.peers.is_empty()):
				main.sun.t_utc = main.sun._local_to_utc(2026, 7, 7, 14, 0)
				p.global_position = m.world_at(-5.0, 0.0 if role == "host" else 1.5) + Vector3.UP * 0.1
				p.velocity = Vector3.ZERO
				next()
		3:
			if t > (1.0 if role == "host" else 3.0):
				main.play_ballgame(m)
				next()
		4:
			if m.active and m.order.has(0) and m.order.has(1):
				check(m.order.size() == 4, "molemmat pelaajat ja tietokoneet mukana %s" % [m.order])
				next()
			elif t > 40.0:
				check(false, "peli ei alkanut kummallakin (%s)" % [m.order])
				return _end()
		5:
			main.sun.t_utc = main.sun._local_to_utc(2026, 7, 7, 14, 0)  # ei ruoka-aikoja eikä yötä kesken testin
			if m.phase == "vuoro" and _was == "heitto":
				log_own.append(_state(m))
			_was = m.phase
			if m.phase == "vuoro" and m.thrower() == main.player_index and m._t > 0.6:
				m._ai_throw(main.player_index)
			if log_own.size() >= HEITOT:
				mp.send({"t": "testi_loki", "l": log_own})
				next()
			elif t > 200.0:
				check(false, "heitot eivät etene: %d, vaihe %s, vuorossa %d" % [log_own.size(), m.phase, m.thrower()])
				return _end()
		6:
			if not log_other.is_empty():
				var same := 0
				for k in HEITOT:
					if _same(str(log_other[k]), str(log_own[k])):
						same += 1
				check(same == HEITOT, "pisteet ja keilat samat jokaisen heiton jälkeen (%d/%d)" % [same, HEITOT])
				if same < HEITOT:
					print("  oma   ", log_own[0], "\n  toinen ", log_other[0])
				mp.send({"t": "testi_loki", "l": log_own})
				m.stop()
				next()
			elif t > 60.0:
				check(false, "toisen koneen loki ei tullut")
				return _end()
		7:
			if t > 2.0:
				check(not m.active, "oma pelaaja pois pelistä")
				main.nuotio.ignite(4, 1.0, false)
				if role == "vieras":
					p.global_position = main.nuotio.pos + Vector3(-2.0, 0.1, 0.0)
					main.start_activity("kitara")
					check(main.activity == "kitara", "vieras otti kitaran")
				next()
		8:
			if role == "host":
				if main.kitara.holder == 1:
					check(true, "kitara näkyy vieraalla")
					mp.send({"t": "testi_valmis"})
					next()
				elif t > 60.0:
					check(false, "kitara ei näy vieraalla (%d)" % main.kitara.holder)
					return _end()
			elif other_done or t > 90.0:
				check(other_done, "host näki kitaran")
				main.end_activity()
				next()
		9:
			if role == "vieras" and t > 1.0:
				return _end()
			if role == "host" and (main.kitara.holder == -1 or t > 60.0):
				check(main.kitara.holder == -1, "kitara palautui")
				return _end()
	return false
