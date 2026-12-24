extends SceneTree
## Porukan MPFB-runkojen sovitetut animaatiokirjastot ja maskit (karvat, jalkojen sävy, parta) valmiiksi vientiversioon (mpfb_rig.gd library):
## assets/characters/mpfb/animcache/<tyyppi>.res + avain.txt (julkaisutunniste). pages.yml ajaa tämän ennen exportia,
## joten käynnistyksessä sovitusta (n. 100 ms tyyppiä kohden) ei lasketa. Vain käynnistyksessä tarvittavat rungot
## leivotaan, jotta paketti ei kasva turhaan (n. 0,9 Mt tyyppiä kohden); muut menevät pelaajan omaan välimuistiin.
## Tiedostot eivät ole versionhallinnassa (.gitignore).
## godot --headless --path . -s tools/leivo_animaatiot.gd [-- kaikki]

func _initialize() -> void:
	var M: GDScript = load("res://scripts/mpfb_rig.gd")
	var Ch: GDScript = load("res://scripts/character.gd")
	var P: GDScript = load("res://scripts/porukka.gd")
	var Pa: GDScript = load("res://scripts/parta.gd")
	var dir := ProjectSettings.globalize_path(M.LIB_BAKED)
	DirAccess.make_dir_recursive_absolute(dir)
	for vanha in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(vanha))
	var kinds: Array[String] = []
	if "kaikki" in OS.get_cmdline_user_args():
		for f in DirAccess.get_files_at(M.DIR):
			if f.ends_with(".glb") and not f.ends_with("_lisa.glb"):
				kinds.append(f.get_basename())
	else:
		for i in P.CREW.size():
			var k: String = M.kind_for(P.look(i))
			if k not in kinds:
				kinds.append(k)
	var n := 0
	var t0 := Time.get_ticks_msec()
	for kind in kinds:
		var model: Node3D = M.instantiate(kind)
		var sk: Skeleton3D = model.find_children("*", "Skeleton3D")[0]
		var lib: AnimationLibrary = M.build_library(kind, model, sk, Ch._library())
		M.compress_library(lib)
		# Runkokohtaiset maskit (lasketaan tässä, koska editorissa välimuisti on pois päältä).
		var body: MeshInstance3D = M.meshes(sk)["Body"]
		M.store_texture(kind, "karvat", M.hair_mask(kind, body), M.LIB_BAKED)
		var jalat: ImageTexture = M.foot_tone(kind, body)
		if jalat != null:
			M.store_texture(kind, "jalat", jalat, M.LIB_BAKED)
		if not kind.begins_with("f_"):
			M.store_texture(kind, "parta", Pa.mask(kind, body), M.LIB_BAKED)
		var path: String = M.LIB_BAKED + M._lib_file(kind)
		var err := ResourceSaver.save(lib, path)
		print("%s: %d animaatiota -> %s (%s)" % [kind, lib.get_animation_list().size(), path, error_string(err)])
		model.free()
		if err == OK:
			n += 1
	var key := "%d-%s" % [Time.get_unix_time_from_system(), OS.get_environment("GITHUB_SHA").left(10)]
	var f := FileAccess.open(M.LIB_BAKED + M.LIB_KEY_FILE, FileAccess.WRITE)
	f.store_string(key)
	f = null
	print("leivottu %d kirjastoa %d ms, tunniste %s" % [n, Time.get_ticks_msec() - t0, key])
	quit(0 if n == kinds.size() and n > 0 else 1)
