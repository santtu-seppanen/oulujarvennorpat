extends SceneTree
## Mökkipihan reittien testi (headless): godot --headless --fixed-fps 60 --path . -s tools/testit/reittitesti.gd
## Tietokoneen hahmojen reittivälit eivät kulje kaiteiden, tolppien tai seinien läpi, ja auringonlaskun katselupaikat ovat
## esteettä reitin päässä (#32: hahmot jäivät kiinni portaiden kaiteeseen ja hyppivät sen yli).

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


## Este pisteiden välillä vyötärön korkeudella (hahmot eivät lasketa esteiksi), tai "".
func _este(a: Vector3, b: Vector3) -> String:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP * 0.6, b + Vector3.UP * 0.6)
	var ex: Array[RID] = []
	for c: CharacterBody3D in main.crew:
		ex.append(c.get_rid())
	q.exclude = ex
	var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return ""
	var at: Vector2 = main.world.mokki.wy(Vector2(hit.position.x, hit.position.z))
	return "%s kohdassa (%.1f, %.1f)" % [hit.collider.name, at.x, at.y]


func _process(_d: float) -> bool:
	frames += 1
	if frames < 60:
		return false
	var m: Node3D = main.world.mokki
	var dy: float = m.DY
	var n := 0
	var viat := []
	for l: Array in m.links:
		var a: Vector3 = m.points[l[0]]
		var b: Vector3 = m.points[l[1]]
		if absf(a.y - dy) > 0.3 or absf(b.y - dy) > 0.3:
			continue  # portaat, ranta ja vesi: säde ei kulje pinnan mukaan
		n += 1
		var e := _este(a, b)
		if e != "":
			viat.append("%s–%s: %s" % [l[0], l[1], e])
	check(viat.is_empty(), "terassin %d reittiväliä ovat esteettömiä %s" % [n, ", ".join(viat)])
	var p: Dictionary = m.points
	check(_este(p.portaat_ala, p.portaat_alku) == "", "portaisiin pääsee suoraan alapäästä")
	for v: Vector3 in m.views:
		var goal := "laituri_paa" if v.y < dy - 0.3 else "etuterassi"
		check(_este(p[goal], v) == "", "katselupaikalle esteetön matka (%s) %s" % [goal, _este(p[goal], v)])
	var ranta: Vector2 = m.yw(-5.0, 4.5)
	check(absf((p[m.nearest_point(Vector3(ranta.x, 0.2, ranta.y))] as Vector3).y - dy) > 0.05, "rannalta ei lähdetä terassin pisteestä")
	print("Reittitesti valmis, virheitä: %d" % fails)
	quit(1 if fails > 0 else 0)
	return true
