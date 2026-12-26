extends SceneTree
## Fontin merkit (headless): godot --headless --path . -s tools/testit/merkkitesti.gd
## Jokainen skriptien teksteissä käytetty merkki löytyy pelin fontista tai varafontista (assets/fonts/merkit.ttf,
## tools/merkkifontti.py): selaimessa järjestelmän fontteja ei ole, ja puuttuva merkki näkyisi laatikkona.

func _initialize() -> void:
	var fontit: Array = [ThemeDB.fallback_font, load("res://assets/fonts/merkit.ttf")]
	var puuttuu := {}
	for n in DirAccess.get_files_at("res://scripts"):
		if not n.ends_with(".gd"):
			continue
		var no := 0
		for l in FileAccess.get_file_as_string("res://scripts/" + n).split("\n"):
			no += 1
			if l.strip_edges().begins_with("#"):
				continue
			var koodi: String = l.split("  # ")[0]
			for i in koodi.length():
				var c := koodi.unicode_at(i)
				if c > 126 and not fontit.any(func(f: Font) -> bool: return f.has_char(c)):
					puuttuu["%s (%s:%d)" % [char(c), n, no]] = true
	print(("OK   " if puuttuu.is_empty() else "VIKA ") + "kaikki tekstien merkit löytyvät fonteista %s" % [puuttuu.keys()])
	quit(0 if puuttuu.is_empty() else 1)
