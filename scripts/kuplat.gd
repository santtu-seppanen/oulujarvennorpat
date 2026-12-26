extends CanvasLayer
## Puhekuplat 2D-tasolla täydellä tarkkuudella (#38): kolmiulotteinen kuva piirretään selaimessa pienemmällä tarkkuudella, jolloin
## maailmassa olevat tekstit eivät erotu. Kupla (Kupla) seuraa kohdettaan, pysyy ruudun sisällä (#36) ja väistää toisia kuplia.
## Käyttäjät: chat.gd, loppu.gd ja happybeach.gd. Luoja poistaa kuplan (queue_free) ja säätää sen kohdetta, korkeutta ja näkyvyyttä.

const MARGIN := 14.0
const TOP := 56.0  # kellon ja otsikoiden alle
const MAX_W := 340.0
const NEAR := 4.0  # tätä lähempänä kupla on täysikokoinen (m)


class Kupla:
	extends Label
	var kohde: Node3D
	var korkeus := 2.1  # kohteen yläpuolella (m)
	var nayta := true  # luojan näkyvyys; ruudulla näkyy vain, jos kohde on kameran edessä

	func _init(who: Node3D, t: String, col: Color) -> void:
		kohde = who
		horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_theme_font_size_override("font_size", 22)
		add_theme_color_override("font_color", col)
		add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.95))
		add_theme_constant_override("outline_size", 8)
		visible = false
		aseta(t)

	func aseta(t: String) -> void:
		text = t
		var w := get_theme_font("font").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 12.0
		custom_minimum_size.x = minf(w, MAX_W)
		reset_size()


func _init(taso := 1) -> void:
	layer = taso
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100  # kameran ja hahmojen jälkeen


func uusi(who: Node3D, t: String, col := Color(1.0, 1.0, 0.94)) -> Kupla:
	var k := Kupla.new(who, t, col)
	add_child(k)
	return k


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var ruutu := get_viewport().get_visible_rect().size
	var lista := []
	for k: Kupla in get_children():
		k.visible = false
		if cam == null or not k.nayta or not is_instance_valid(k.kohde) or not k.kohde.is_inside_tree():
			continue
		var at := k.kohde.global_position + Vector3.UP * k.korkeus
		if cam.is_position_behind(at):
			continue
		var p := cam.unproject_position(at)
		if p.x < -80.0 or p.x > ruutu.x + 80.0 or p.y < -240.0 or p.y > ruutu.y + 80.0:
			continue
		lista.append([cam.global_position.distance_to(at), k, p])
	# Lähin saa paikkansa ensin, muut nousevat sen yläpuolelle; ylhäällä tilan loppuessa alapuolelle.
	lista.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var varatut: Array[Rect2] = []
	for e: Array in lista:
		var k: Kupla = e[1]
		var s := clampf(1.15 - (float(e[0]) - NEAR) * 0.02, 0.75, 1.15)
		var koko := k.size * s
		var r := Rect2((e[2] as Vector2) - Vector2(koko.x * 0.5, koko.y), koko)
		r.position.x = clampf(r.position.x, MARGIN, maxf(MARGIN, ruutu.x - koko.x - MARGIN))
		r.position.y = clampf(r.position.y, TOP, maxf(TOP, ruutu.y - koko.y - MARGIN))
		var ylos := true
		for _n in 12:
			var este := varatut.filter(func(o: Rect2) -> bool: return o.intersects(r))
			if este.is_empty():
				break
			var o: Rect2 = este[0]
			if ylos and o.position.y - koko.y - 2.0 < TOP:
				ylos = false
			r.position.y = o.position.y - koko.y - 2.0 if ylos else o.end.y + 2.0
		varatut.append(r)
		k.scale = Vector2.ONE * s
		k.position = r.position
		k.visible = true
