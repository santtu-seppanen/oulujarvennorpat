extends SceneTree
## Puiden raivauksen rajaus (trees.gd clear_areas): kaikki raivattavat puut ovat raivausalueiden sisällä, eli
## lohkoittainen läpikäynti raivaa samat puut kuin koko datan läpikäynti.
## godot --headless --path . -s tools/testit/puuraivaustesti.gd

var Trees: GDScript
var n := 0


func _initialize() -> void:
	# Koko peli ladataan, jotta maasto ja muotoilut (terraform) ovat samat kuin pelissä.
	load("res://scripts/main.gd").skip_menu = true
	root.add_child(load("res://main.tscn").instantiate())
	Trees = load("res://scripts/trees.gd")


func _process(_d: float) -> bool:
	n += 1
	if n == 2:
		_check()
	return false


func _check() -> void:
	var f := FileAccess.open(Trees.BIN, FileAccess.READ)
	f.get_buffer(4)
	var count: int = f.get_32()
	var w := f.get_32()
	var h := f.get_32()
	f.get_float()
	f.get_float()
	var nf := f.get_32()
	var nn := f.get_32()
	f.get_float()
	f.get_buffer(nf * nf * Trees.SPECIES * 2 * 4)
	f.get_buffer(nn * nn * Trees.SPECIES * 2 * 4)
	f.get_buffer(nn * nn * Trees.SPECIES * 16 * 2)
	var a := f.get_buffer(w * h * 16).to_float32_array()
	var areas: Array = Trees.clear_areas()
	var cleared := 0
	var outside := 0
	for i in count:
		var x := a[i * 4]
		var z := a[i * 4 + 2]
		if Trees.call("_clears", x, z):
			cleared += 1
			if not areas.any(func(r: Rect2) -> bool: return r.has_point(Vector2(x, z))):
				outside += 1
				print("VIKA raivattava puu alueiden ulkopuolella: (%.1f, %.1f)" % [x, z])
	print("raivattavia %d, alueiden ulkopuolella %d" % [cleared, outside])
	print("vikoja %d" % outside)
	quit(1 if outside > 0 else 0)
