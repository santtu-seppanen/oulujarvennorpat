extends SceneTree
## Karttadatan zstd-pakatut kopiot selainversioon (pages.yml ennen exportia): assets/map/maasto.bin ja puut.bin ->
## <nimi>.zst (Godotin pakattu tiedostomuoto, Terrain.open_map lukee). Selainpaketti pienenee n. 4,6 Mt, ja raakatiedostot
## jätetään selainversiosta pois (export_presets.cfg). Pakatut kopiot eivät ole versionhallinnassa (.gitignore).
## godot --headless --path . -s tools/pakkaa_kartta.gd

const FILES := ["res://assets/map/maasto.bin", "res://assets/map/puut.bin"]


func _initialize() -> void:
	var fails := 0
	for path: String in FILES:
		var raw := FileAccess.get_file_as_bytes(path)
		if raw.is_empty():
			push_error("Ei löydy: %s" % path)
			fails += 1
			continue
		var out := FileAccess.open_compressed(path + ".zst", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
		out.store_buffer(raw)
		out.close()
		# Tarkistus: pakattu kopio purkautuu samaksi.
		var back := FileAccess.open_compressed(path + ".zst", FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		var same := back.get_buffer(raw.size()) == raw
		back.close()
		var size := FileAccess.open(path + ".zst", FileAccess.READ).get_length()
		print("%s: %d -> %d tavua, sama purettuna: %s" % [path, raw.size(), size, same])
		if not same:
			fails += 1
	quit(1 if fails > 0 else 0)
