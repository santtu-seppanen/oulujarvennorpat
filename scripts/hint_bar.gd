extends Control
## Toimintovihjeet ruudun alaosassa keskellä (Normipäivä-Vaalasta): näppäimet näppäinhattuina, toiminto valkoisella ja
## lisätiedot harmaalla. Lukee tekstin muodossa "Tietoa   [E] Toiminto (lisä)   [Q] Toinen – selitys"; rivinvaihto tekee
## uuden rivin, ja liian leveä rivi jaetaan useammalle. Pelin omat vihjeet ("E: istu pöytään · Q: lautapelit") muunnetaan
## tähän muotoon ominaisuudella text (hatut). main.gd antaa tekstin joka ruutu.
## compact = näppäinohjerivi vasemmassa alakulmassa: pienemmät näppäinhatut, kevyempi tausta.

const BOTTOM := 150.0  # keskikohdan etäisyys ruudun alareunasta (px), sama kuin puhevihjeellä
const GAP := 22.0  # toimintojen väli rivillä

var compact := false  # näppäinohjerivi vasemmassa alakulmassa (aseta ennen add_child)
var centered := false  # compact keskelle alareunaan (tappelun ohjeet, fight.gd)
var middle := false  # isona alareunassa keskellä (tappelun alun ohjeet ennen ROUND 1:tä, fight.gd): ei peitä tappelijoita
var left := 0.0  # vasen raja (lappu auki: main.gd _avoid_note), myös compact-rivillä
var right := 0.0  # varattu oikealta (minikartta)
var bottom := 0.0  # > 0: laatan alareuna näin monta pikseliä ruudun alareunasta (pelin päävihje, main.gd)
var text: String:
	get:
		return _raw
	set(v):
		if v != _raw:
			_raw = v
			set_text(hatut(v))
var _raw := ""
var _text := ""
var _shown := "-"
var _built_w := 0.0  # leveys, jolle rivit jaettiin (alue muuttui: jaetaan uudelleen)
var _a := 0.0
var _pill: PanelContainer
var _rows: VBoxContainer
var _re := RegEx.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_re.compile(r"\[([^\]\n]{1,60})\]")  # näppäinryhmä "[Nuoli ylös|Nuoli vas.,...]" on pitkä
	_pill = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.07, 0.09, 0.55 if compact else 0.86)
	sb.set_corner_radius_all(14)
	sb.border_color = Color(1, 1, 1, 0.18)
	sb.set_border_width_all(1)
	sb.content_margin_left = 12
	sb.content_margin_right = 16
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	if compact:
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 8
		sb.content_margin_right = 10
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		sb.shadow_size = 0
		sb.border_color = Color(1, 1, 1, 0.1)
	_pill.add_theme_stylebox_override("panel", sb)
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pill)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	_pill.add_child(_rows)
	modulate.a = 0.0
	visible = false


## Näppäimet, jotka tunnistetaan vihjeen osan alusta (pisin ensin); "tai", "/" ja "+" yhdistävät samaan hattuun.
const KEYS := "Välilyönti|välilyönti|Backspace|Enter|Esc|Shift|WASD|A S W D|[A-Z]|[↑↓←→]"
static var _re_key: RegEx


## Pelin vihje "E: istu pöytään · Q: lautapelit" -> "[E] istu pöytään   [Q] lautapelit". Osat, jotka eivät ala näppäimellä,
## jäävät tekstiksi. Valmiit hakasulut ([F] lopeta) kelpaavat sellaisinaan.
static func hatut(t: String) -> String:
	if _re_key == null:
		_re_key = RegEx.create_from_string("^((?:%s)(?:(?: ?/ ?| tai | \\+ )(?:%s|nuolet|[0-9–]+))*)(?::\\s*| )(\\S.*)$" % [KEYS, KEYS])
	var out := ""
	for osa in t.split(" · "):
		# Sulku voi jakautua kahteen osaan ("autoon (ajo rannalle · G: automaattiajo)"): kumpikin osa ehjäksi.
		var o := osa.strip_edges()
		if o.count("(") > o.count(")"):
			o += ")"
		elif o.count(")") > o.count("("):
			o = o.trim_suffix(")")
		var m := _re_key.search(o)
		if m != null:
			out += ("   " if out != "" else "") + "[%s] %s" % [m.get_string(1), m.get_string(2)]
		else:
			out += (("   " if o.begins_with("[") else " · ") if out != "" else "") + o
	return out


func set_text(t: String) -> void:
	_text = t.strip_edges()


func _process(delta: float) -> void:
	if _text != _shown or (_text != "" and absf(_area_w() - _built_w) > 1.0):
		_shown = _text
		if _text != "":
			_rebuild()
	_a = move_toward(_a, 1.0 if _text != "" else 0.0, delta * (8.0 if _text != "" else 12.0))
	visible = _a > 0.0
	if not visible:
		return
	var vs := get_viewport_rect().size
	_pill.reset_size()
	var sz := _pill.get_combined_minimum_size()
	if bottom > 0.0:
		var l := maxf(left, 12.0)
		var r := vs.x - maxf(right, 12.0)
		_pill.position = Vector2(clampf((vs.x - sz.x) / 2.0, l, maxf(r - sz.x, l)), vs.y - bottom - sz.y)
		modulate.a = _a
		return
	if compact:
		_pill.position = Vector2((vs.x - sz.x) / 2.0 if centered else maxf(left, 16.0), vs.y - 12.0 - sz.y)
		modulate.a = _a
		return
	if middle:
		_pill.position = Vector2((vs.x - sz.x) / 2.0, vs.y - 18.0 - sz.y + (1.0 - _a) * 10.0)
		modulate.a = _a
		return
	var lo := maxf(left, 12.0)
	var hi := vs.x - maxf(right, 12.0)
	_pill.position = Vector2(clampf((lo + hi) / 2.0 - sz.x / 2.0, lo, maxf(hi - sz.x, lo)),
		vs.y - BOTTOM - sz.y / 2.0 + (1.0 - _a) * 10.0)
	modulate.a = _a


## Rivit uusiksi: osat (tieto tai näppäin + toiminto + lisä) riveille niin, ettei laatta ylitä ruudun leveyttä.
func _rebuild() -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_built_w = _area_w()
	var max_w := minf(_built_w - 60.0, 1400.0)
	for line in _text.split("\n"):
		if line.strip_edges() == "":
			continue
		var row := _new_row()
		var w := 0.0
		var osat := _parse(line)
		var i := 0
		while i < osat.size():
			var part: Array = osat[i]
			i += 1
			var chunk := _chunk(part)
			row.add_child(chunk)  # mitataan puussa (pelin teeman fontti)
			var cw := chunk.get_combined_minimum_size().x
			if cw > max_w and part[2] != "" and part[1] != "":  # yksi pitkä vihje: lisätieto omalle rivilleen (V-626)
				row.remove_child(chunk)
				chunk.queue_free()
				osat.insert(i, ["", "", part[2]])
				chunk = _chunk([part[0], part[1], ""])
				row.add_child(chunk)
				cw = chunk.get_combined_minimum_size().x
			if cw > max_w:
				_rivita(chunk, max_w, cw)
				cw = max_w
			if row.get_child_count() > 1 and w + GAP + cw > max_w:
				row.remove_child(chunk)
				row = _new_row()
				row.add_child(chunk)
				w = 0.0
			w += cw + (GAP if row.get_child_count() > 1 else 0.0)


## Riviä leveämpi teksti rivittyy: ennen laatan pää jäi minikartan alle ("...riistaa metsästyslavalta", V-626).
func _rivita(chunk: HBoxContainer, max_w: float, cw: float) -> void:
	for l in chunk.get_children():
		if l is Label:
			var oma: float = (l as Label).get_minimum_size().x
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = maxf(max_w - (cw - oma), 160.0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			return  # osassa on vain yksi teksti (lisätieto on jo omalla rivillään)


## Vihjeelle vapaa leveys lapun ja minikartan välissä.
func _area_w() -> float:
	return get_viewport_rect().size.x - maxf(left, 12.0) - maxf(right, 12.0)


func _new_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(GAP))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_rows.add_child(row)
	return row


## Rivi osiin: [näppäin, toiminto, lisä]. Ensimmäistä näppäintä edeltävä teksti on tieto (näppäin "").
func _parse(line: String) -> Array:
	var out: Array = []
	var ms := _re.search_all(line)
	var first := ms[0].get_start() if not ms.is_empty() else line.length()
	var info := _clean(line.substr(0, first))
	if info != "":
		out.append(["", info, ""])
	for i in ms.size():
		var m: RegExMatch = ms[i]
		var end := ms[i + 1].get_start() if i + 1 < ms.size() else line.length()
		var seg := _clean(line.substr(m.get_end(), end - m.get_end()))
		var main := seg
		var extra := ""
		var dash := seg.find(" – ")
		if dash > 0:
			main = seg.left(dash)
			extra = seg.substr(dash + 3)
		elif seg.ends_with(")") and seg.rfind(" (") > 0:
			main = seg.left(seg.rfind(" ("))
			extra = seg.substr(seg.rfind(" (") + 1)
		out.append([m.get_string(1), main, extra])
	return out


func _clean(s: String) -> String:
	s = s.strip_edges()
	while s.begins_with("·") or s.ends_with("·"):
		s = s.trim_prefix("·").trim_suffix("·").strip_edges()
	return s


func _chunk(part: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	if part[0] != "":
		if "|" in part[0]:
			h.add_child(_cluster(part[0]))
		else:
			h.add_child(_keycap(part[0]))
		if part[1] != "":
			h.add_child(_label(part[1], 16 if compact else 22, Color.WHITE))
	elif part[1] != "":
		h.add_child(_label(part[1], 21, Color(0.86, 0.86, 0.88)))
	if part[2] != "":
		h.add_child(_label(part[2], 18, Color(0.7, 0.7, 0.74)))
	return h


## Näppäinhattu (vaalea, tumma alareuna kuin näppäimen sivu).
func _keycap(t: String) -> PanelContainer:
	var cap := PanelContainer.new()
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.96, 0.94, 0.88)
	cs.set_corner_radius_all(6)
	cs.border_color = Color(0.62, 0.6, 0.55)
	cs.border_width_bottom = 4
	cs.content_margin_left = 8
	cs.content_margin_right = 8
	cs.content_margin_top = 0
	cs.content_margin_bottom = 1
	cap.add_theme_stylebox_override("panel", cs)
	cap.custom_minimum_size = Vector2(24, 24) if compact else Vector2(32, 32)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var k := _label(t, 14 if compact else 19, Color(0.12, 0.12, 0.14), false)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(k)
	return cap


## Näppäinryhmä kuin näppäimistöllä: "[W|A,S,D]" = pystyviivaa edeltävät ylempään riviin keskelle, loput alempaan
## (pilkuin erotettuina, koska asetuksissa valitun näppäimen nimessä voi olla välilyönti, esim. "Nuoli ylös").
## Nuolinäppäimet piirretään nuolina. Esim. tappelun liikkuminen (fight.gd).
const NUOLET := {"Nuoli ylös": "↑", "Nuoli alas": "↓", "Nuoli vas.": "←", "Nuoli oik.": "→"}


func _cluster(spec: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for row_spec in spec.split("|"):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		for key in row_spec.split(",", false):
			var cap := _keycap(NUOLET.get(key.strip_edges(), key.strip_edges()))
			cap.custom_minimum_size.x = 32.0 if not compact else 24.0
			row.add_child(cap)
		v.add_child(row)
	return v


func _label(t: String, size: int, c: Color, outline := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	if outline:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		l.add_theme_constant_override("outline_size", 3)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
