extends SceneTree
## Selainversion taustapaketit (scripts/lisapaketti.gd PAKETIT) kansioon: musiikki.pck (tunnusmusiikki), puhe.pck (nauhoitetut repliikit) ja lisa.pck: porukan ulkopuoliset MPFB-rungot (+ _lisa) ja niiden ihot
## tuotuina (.godot/imported) ja .import-ohjauksineen pakettiin. Pääpaketista ne jätetään pois export_presets.cfg:n
## Web-esiasetuksen exclude_filterillä (pidä listat samoina; tämä tarkistaa sen).
## godot --headless --path . -s tools/lisapaketti.gd -- build/web

func _initialize() -> void:
	var L: GDScript = load("res://scripts/lisapaketti.gd")
	var args := OS.get_cmdline_user_args()
	var dir: String = args[0] if args.size() > 0 else "build/web"
	var sources: Array[String] = []
	for k: String in L.KINDS:
		sources.append("res://assets/characters/mpfb/%s.glb" % k)
		sources.append("res://assets/characters/mpfb/%s_lisa.glb" % k)
		sources.append("res://assets/characters/mpfb/tex/skin_%s.jpg" % k)
	var ok := _pack(dir.path_join(L.PAKETIT[0]), [L.MUSIC])
	var puheet: Array[String] = []
	for f in DirAccess.get_files_at(L.PUHE):
		if f.ends_with(".ogg"):
			puheet.append(L.PUHE + f)
	ok = _pack(dir.path_join(L.PAKETIT[1]), puheet) and ok
	ok = _pack(dir.path_join(L.PAKETIT[2]), sources) and ok
	quit(0 if ok else 1)


func _pack(out: String, sources: Array) -> bool:
	var cfg := ConfigFile.new()
	cfg.load("res://export_presets.cfg")
	var excl := ""
	for s in cfg.get_sections():
		if cfg.get_value(s, "name", "") == "Web":
			excl = cfg.get_value(s, "exclude_filter", "")
	var pk := PCKPacker.new()
	if pk.pck_start(out) != OK:
		push_error("Ei voi kirjoittaa: " + out)
		return false
	var n := 0
	var koko := 0
	var vika := false
	for src in sources:
		if not FileAccess.file_exists(src + ".import"):
			continue
		if not _excluded(src, excl):
			push_error("%s puuttuu Web-esiasetuksen exclude_filteristä" % src)
			vika = true
		var imp := ConfigFile.new()
		imp.load(src + ".import")
		pk.add_file(src + ".import", src + ".import")
		for dest: String in imp.get_value("deps", "dest_files", []):
			pk.add_file(dest, dest)
			koko += FileAccess.get_file_as_bytes(dest).size()
			n += 1
	pk.flush()
	print("paketti %s: %d tiedostoa, %.1f Mt" % [out, n, koko / 1048576.0])
	return n > 0 and not vika


func _excluded(src: String, filt: String) -> bool:
	var rel := src.trim_prefix("res://")
	for f in filt.split(","):
		if rel.match(f.strip_edges()):
			return true
	return false
