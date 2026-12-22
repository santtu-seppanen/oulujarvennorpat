extends SceneTree
## Majavapallon kuvakaappaukset: godot --path . -s tools/testit/majavapallo_kuvat.gd -- <kansio>
## Kentän yleiskuva, konttaava hahmo sivulta, häntä takaa ja ylhäältä, syöttö, pallon pomppu, tietokoneen
## häntäläimäys ja piste.

var main: Node3D
var frames := 0
var out := "user://kuvat"
var cam: Camera3D
var M: GDScript
var phase := 0
var wait := 0
var _hits := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	load("res://scripts/main.gd").skip_menu = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	root.size = Vector2i(1600, 900)
	M = load("res://scripts/majavapallo.gd")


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


func _process(_delta: float) -> bool:
	frames += 1
	var mj: Node3D = main.majava
	var p: CharacterBody3D = main.player
	var c: Vector3 = mj._spot_pos(-1)
	if wait > 0:
		wait -= 1
		return false
	match phase:
		0:
			if frames < 30:
				return false
			main.sun.t_utc = main.sun._local_to_utc(2026, 7, 7, 15, 0)
			mj.save_path = "user://majavapallo_kuva.cfg"
			mj.ai_skill = 1.0
			p.global_position = c + Vector3.UP * 0.1
			mj.start()
			for pl in mj.players:
				var b: CharacterBody3D = pl.body
				var sp: Vector3 = mj._spot_pos(pl.spot)
				b.global_position = sp + Vector3.UP * 0.1
				b.rotation.y = atan2(c.x - sp.x, c.z - sp.z)
				if mj._brains.has(pl.i):
					mj._brains[pl.i].path = []
			phase = 1
			wait = 90
		1:
			# Yleiskuva kentän laidalta, kyltti näkyy.
			var w: Vector2 = M.fw(0.0, -M.FIELD_H.y - 4.5)
			_cam(Vector3(w.x, c.y + 3.2, w.y), c + Vector3.UP * 0.3, 60.0)
			phase = 2
			wait = 12
		2:
			_save("1_aloitus")
			var side := p.global_transform.basis.x
			_cam(p.global_position + side * 1.9 + Vector3.UP * 0.7, p.global_position + Vector3.UP * 0.4, 45.0)
			phase = 3
			wait = 8
		3:
			_save("2_konttaus_sivulta")
			var back: Vector3 = p.global_transform.basis.z
			_cam(p.global_position + back * 1.5 + Vector3.UP * 0.85 + p.global_transform.basis.x * 0.3, mj.coccyx_pos(p), 45.0)
			phase = 4
			wait = 8
		4:
			_save("3_hanta_takaa")
			_cam(p.global_position + Vector3.UP * 2.4 + p.global_transform.basis.z * 0.3, p.global_position + p.global_transform.basis.z * 0.2, 50.0)
			phase = 5
			wait = 8
		5:
			_save("4_hanta_ylhaalta")
			var side := p.global_transform.basis.x
			_cam(p.global_position + side * 1.6 + Vector3.UP * 0.6 + p.global_transform.basis.z * 0.4, mj.coccyx_pos(p), 40.0)
			mj.act()  # syöttö
			_hits = mj.hits
			phase = 6
			wait = 7
		6:
			_save("5_syotto")
			phase = 7
		7:
			if mj._bounces >= 1 and mj._state == "fly":
				var land: Vector3 = mj._pos
				_cam(land + Vector3(1.4, 0.9, 1.4), land + Vector3.UP * 0.25, 50.0)
				phase = 8
				wait = 2
		8:
			_save("6_pomppu")
			phase = 9
		9:
			# Tietokoneen häntäläimäys: kuva hetki lyönnin jälkeen lyöjän sivulta.
			if mj.hits > _hits and mj._hitter_i != main.player_index:
				var b: CharacterBody3D = main.crew[mj._hitter_i]
				_cam(b.global_position + b.global_transform.basis.x * 1.8 + Vector3.UP * 0.8 + b.global_transform.basis.z * 0.5,
					mj.coccyx_pos(b), 45.0)
				phase = 10
				wait = 3
			elif mj._state != "fly":
				_hits = mj.hits
				if mj._state == "idle" and mj._server == main.player_index:
					mj.act()
		10:
			_save("7_tietokone_laimaisee")
			mj.ai_skill = 0.0  # seuraava tietokone ei lyö: piste
			phase = 11
		11:
			if mj._state == "dead":
				var w: Vector2 = M.fw(0.0, -M.FIELD_H.y - 4.5)
				_cam(Vector3(w.x, c.y + 3.2, w.y), c + Vector3.UP * 0.3, 60.0)
				phase = 12
				wait = 6
			elif mj._state == "idle" and mj._server == main.player_index:
				mj.act()
			elif mj._state == "fly" and mj._target_i == main.player_index:
				# Pelaaja lyö omansa takaisin.
				var pr: Array = mj.predict()
				var meet: Vector3 = pr[1]
				var hb: Node3D = main.crew[mj._hitter_i]
				var back := Vector3(hb.global_position.x - meet.x, 0, hb.global_position.z - meet.z).normalized()
				var goal: Vector3 = meet - back * (M.AIM_LOCAL as Vector3).z
				p.global_position = Vector3(goal.x, goal.y + 0.05, goal.z)
				p.rotation.y = atan2(back.x, back.z)
				if mj._quality(p) > 0.0:
					mj._cool = 0.0
					mj.act()
		12:
			_save("8_piste")
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://majavapallo_kuva.cfg"))
			return true
	if frames > 6000:
		print("aikaraja, vaihe ", phase)
		return true
	return false
