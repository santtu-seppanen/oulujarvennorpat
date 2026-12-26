extends SceneTree
## Pyyhkeiden testi: godot --headless --fixed-fps 60 --path . -s tools/testit/pyyhetesti.gd
## Oma pyyhe naulasta lanteille ja takaisin, ei sisältä seinän läpi eikä puettuna, pukeutuessa takaisin naulaan, verkkotila.

var main: Node3D
var fails := 0
var frames := 0


func _initialize() -> void:
	load("res://scripts/main.gd").skip_menu = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "VIKA ") + what)
	if not ok:
		fails += 1


func put(u: float, v: float) -> void:
	var M: GDScript = load("res://scripts/mokki.gd")
	var w: Vector2 = M.yw(u, v)
	main.player.global_position = Vector3(w.x, M.DY + 0.05, w.y)
	main.player.velocity = Vector3.ZERO


func _process(_d: float) -> bool:
	frames += 1
	if frames < 60:
		return false
	var p: CharacterBody3D = main.player
	var t: Node3D = main.pyyhkeet
	match frames:
		60:
			put(-2.6, t.KOUKUT_V[0])
		70:
			var it: Dictionary = main._interaction()
			check(str(it.get("text", "")).contains("pyyhe lanteille"), "kehote naulakolla: %s" % it.get("text", ""))
			it.cb.call()
			check(p.towel and p.body().towel == 0, "pyyhe lanteilla")
			check(int(p.net_state(0)[6]) & 32 != 0, "pyyhe kulkee verkkotilassa")
		75:
			check(not t._hung[0].visible and t._hung[1].visible, "vain oma pyyhe on poissa naulasta")
			main._interaction().cb.call()
			check(not p.towel, "pyyhe takaisin naulaan")
			main._toggle_towel()
			p.set_dressed(true)
			check(not p.towel, "pukeutuessa pyyhe palaa naulaan")
			check(not main._interaction().has("cb"), "puettuna ei pyyhettä: %s" % main._interaction().text)
			p.set_dressed(false)
			put(-1.3, -1.2)
			check(not t.near(p.global_position, 0), "keittiöstä ei yllä seinän läpi")
			put(-7.0, 3.0)
			check(not t.near(p.global_position, 0), "kaukaa ei yllä")
			print("--- %d virhettä" % fails)
			quit(1 if fails > 0 else 0)
			return true
	return false
