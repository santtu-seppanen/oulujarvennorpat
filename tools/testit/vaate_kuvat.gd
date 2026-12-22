extends SceneTree
## Vaatetuksen kuvakaappaukset: godot --path . -s tools/testit/vaate_kuvat.gd -- <kansio>
## Mökin pihalla alasti, ylämökin ovella pukeutuminen ja Happy Beachillä puettuna.

var main: Node3D
var frames := 0
var out := "user://kuvat"
var cam: Camera3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	load("res://scripts/main.gd").skip_menu = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	root.size = Vector2i(1600, 900)


func _cam(from: Vector3, at: Vector3, fov := 55.0) -> void:
	if cam == null:
		cam = Camera3D.new()
		cam.far = 9000.0
		main.add_child(cam)
	cam.fov = fov
	cam.current = true
	cam.global_position = from
	cam.look_at(at, Vector3.UP)
	main.world.trees.update_around(from)


func _save(name: String) -> void:
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("kuva ", out.path_join(name + ".png"))


## Porukka riviin pisteen at ympärille katsomaan kameraa kohti.
func _line_up(at: Vector3, toward: Vector3) -> void:
	var d := (toward - at)
	d.y = 0.0
	d = d.normalized()
	var side := Vector3(-d.z, 0, d.x)
	for i in main.crew.size():
		var b: CharacterBody3D = main.crew[i]
		b.brain = null
		var p: Vector3 = at + side * (float(i) - 1.5) * 0.9
		var Terrain: GDScript = load("res://scripts/terrain.gd")
		b.global_position = Vector3(p.x, Terrain.h(p.x, p.z) + 0.1, p.z)
		b.rotation.y = atan2(-d.x, -d.z)
		b.velocity = Vector3.ZERO


func _process(_delta: float) -> bool:
	frames += 1
	var Mokki: GDScript = load("res://scripts/mokki.gd")
	match frames:
		40:
			main.sun.t_utc = main.sun._local_to_utc(2026, 7, 11, 14, 0)
			var w: Vector2 = Mokki.yw(-4.0, 3.0)
			var at := Vector3(w.x, Mokki.DY, w.y)
			var cw: Vector2 = Mokki.yw(-4.0, 8.0)
			var c := Vector3(cw.x, Mokki.DY + 1.4, cw.y)
			_line_up(at, c)
			_cam(c, at + Vector3.UP * 0.9, 50.0)
		80:
			_save("1_mokilla_alasti")
			var d: Vector3 = Mokki.cabin_door()
			var p: CharacterBody3D = main.player
			p.global_position = d + Vector3.UP * 0.1
			main._toggle_dress()
			var out_dir := (d - Vector3(Mokki.cw(0, 0).x, d.y, Mokki.cw(0, 0).y)).normalized()
			p.rotation.y = atan2(-out_dir.x, -out_dir.z)
			_cam(d + out_dir * 2.6 + Vector3.UP * 1.2, d + Vector3.UP * 0.9, 50.0)
		110:
			_save("2_ylamokissa_puettu")
			for b in main.crew:
				b.set_dressed(true)
			# Happy Beachin parkkipaikka (autoreitin pää).
			var Reitti: GDScript = load("res://scripts/reitti.gd")
			var k: Vector2 = Reitti.K
			var Terrain: GDScript = load("res://scripts/terrain.gd")
			var land := Vector3(k.x, Terrain.h(k.x, k.y), k.y)
			var cpos := land + Vector3(5.0, 0.0, 0.0)
			_line_up(land, cpos)
			_cam(cpos + Vector3(0, Terrain.h(cpos.x, cpos.z) - land.y + 1.5, 0), land + Vector3.UP * 0.9, 50.0)
		150:
			_save("3_happy_beachilla_puettuna")
			return true
	return false
