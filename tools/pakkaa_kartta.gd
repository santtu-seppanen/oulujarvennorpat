extends SceneTree
## Karttadatan zstd-pakatut kopiot selainversioon (pages.yml ennen exportia): assets/map/maasto.bin ja puut.bin ->
## <nimi>.zst (Godotin pakattu tiedostomuoto, Terrain.open_map lukee). Luvut pyöristetään ennen pakkausta kahden potenssin
## osiin (Q), jolloin liukulukujen lopputavut ovat nollia ja data tiivistyy: korkeudet 1/128 m (virhe alle 4 mm), puun paikka
## 1/32 m ja pituus 1/16 m. Purku ei maksa mitään. Raakana 15,3 Mt, pyöristämättä pakattuna 11,1 Mt, näin n. 6 Mt.
## Raakatiedostot jätetään selainversiosta pois (export_presets.cfg). Pakatut kopiot eivät ole versionhallinnassa (.gitignore).
## godot --headless --path . -s tools/pakkaa_kartta.gd

const FILES := ["res://assets/map/maasto.bin", "res://assets/map/puut.bin"]
const Q_H := [128.0]
const Q_TREE := [32.0, 64.0, 32.0, 16.0]  # x, y, z, pituus


static func _round(b: PackedByteArray, from: int, n: int, q: Array) -> PackedByteArray:
	var a := b.slice(from, from + n * 4).to_float32_array()
	var m := q.size()
	for i in n:
		a[i] = roundf(a[i] * q[i % m]) / q[i % m]
	return b.slice(0, from) + a.to_byte_array() + b.slice(from + n * 4)


## Pyöristys tiedoston omassa muodossa (terrain.gd _read_grid, trees.gd _ready).
static func rounded(path: String, raw: PackedByteArray) -> PackedByteArray:
	var b := raw.duplicate()
	if path.ends_with("maasto.bin"):
		var o := 4
		for _g in 2:
			var n := b.decode_u32(o)
			b = _round(b, o + 12, n * n, Q_H)
			o += 12 + n * n * 4 + (n - 1) * (n - 1)
	else:
		var w := b.decode_u32(8)
		var h := b.decode_u32(12)
		var nf := b.decode_u32(24)
		var nn := b.decode_u32(28)
		b = _round(b, 36 + nf * nf * 40 + nn * nn * 40 + nn * nn * 160, w * h * 4, Q_TREE)
	return b


func _initialize() -> void:
	var fails := 0
	for path: String in FILES:
		var raw := FileAccess.get_file_as_bytes(path)
		if raw.is_empty():
			push_error("Ei löydy: %s" % path)
			fails += 1
			continue
		raw = rounded(path, raw)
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
