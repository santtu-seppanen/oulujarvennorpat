extends SceneTree
## Mölkyn ja nuotiokitaran kuvat: godot --path . -s tools/testit/pihapeli_kuvat.gd -- <kansio> [--selain]

var main: Node3D
var f := 0
var out := "user://kuvat"
var cam: Camera3D


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else out
	DirAccess.make_dir_recursive_absolute(out)
	load("res://scripts/main.gd").skip_menu = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	root.size = Vector2i(1280, 720)


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])


func _process(_d: float) -> bool:
	f += 1
	var m: Node3D = main.molkky
	var p: CharacterBody3D = main.player
	if f == 40:
		main.sun.t_utc = main.sun._local_to_utc(2026, 7, 10, 14, 0)
		p.global_position = m.world_at(-5.0, 0.0) + Vector3.UP * 0.1
	elif f == 60:
		main._open_picker([main.tennis, main.majava, m])
	elif f == 66:
		_shot("valinta")
		main._picker.close()
		main.play_ballgame(m)
		for i in m._brains:  # muut suoraan paikoilleen
			main.crew[i].global_position = m._spot_pos(m._player(i).spot) + Vector3.UP * 0.1
			m._brains[i].path = []
	elif f == 80:
		m.act()
	elif f == 130:
		_shot("tahtays")
		m._release_player()
		m._throw_mine(0, 0.0, m.speed_for(3.05))
	elif f == 165:
		_shot("heiton_seuranta")
		cam = Camera3D.new()
		main.add_child(cam)
		cam.global_position = m.world_at(-0.6, 1.3) + Vector3.UP * 0.7
		cam.look_at(m.world_at(0.4, 0.0) + Vector3.UP * 0.1)
		cam.fov = 60.0
		cam.current = true
	elif f == 168:
		_shot("osuma")
	elif f == 200:
		_shot("kaatuneet")
	elif f == 420:
		_shot("nostettu")
		m.stop()
		p.activate_camera()
		p.global_position = main.nuotio.pos + Vector3(-2.0, 0.1, 0.0)
		main.sun.t_utc = main.sun._local_to_utc(2026, 7, 10, 22, 45)
		main.nuotio.ignite(4, 1.0, false)
	elif f == 440:
		cam.global_position = main.nuotio.pos + Vector3(0, 1.6, 0) + (main.nuotio.pos - (main.nuotio.seat(1)[0] as Vector3)).normalized() * 1.5
		cam.look_at(main.nuotio.seat(1)[0] + Vector3.UP * 0.3)
		cam.current = true
	elif f == 450:
		_shot("kitara_hirrella")
		main.start_activity("kitara")
		for j in main.nuotio.others():
			var s: Array = main.nuotio.seat(j)
			main.crew[j].global_position = s[0]
	elif f == 520:
		p.activate_camera()
	elif f == 530:
		_shot("laulut")
		main.kitara.choose(1)
	elif f > 530 and main.kitara.phase == "soitto" and main.kitara._t < 9.0:
		for n: Dictionary in main.kitara.notes:
			if n.state == "odottaa" and main.kitara._t >= float(n.t):
				main.kitara.press(n.lane)
	elif f > 530 and main.kitara._t >= 9.0:
		if not has_meta("a"):
			set_meta("a", f)
			_shot("soitto")
			var s: Array = main.nuotio.seat(main.player_index)
			cam.global_position = (s[0] as Vector3).lerp(main.nuotio.pos, 0.95) + Vector3(0.5, 1.1, 0.3)
			cam.look_at((s[0] as Vector3) + Vector3.UP * 0.75)
			cam.cull_mask = 0xFFFFF
			cam.current = true
			main.nuotio._light.light_energy = 3.0
		elif f == int(get_meta("a")) + 12:
			_shot("soittaja")
			return true
	return f > 3000
