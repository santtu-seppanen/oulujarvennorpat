extends CanvasLayer
## Alkuvalikko, taukovalikko (Esc) ja asetukset: grafiikka, ääni, ohjaus. Ohjeet ja tekijät.
## Peli on pysäytetty valikon ollessa auki; alkuvalikon taustalla kamera kiertää aloituspaikkaa.

const Ui := preload("res://scripts/ui.gd")
const YELLOW := Color(1.0, 0.8, 0.1)
const CONTROLS := """JALAN
W / S	kävele eteen / taakse
A / D	käänny
Shift	juokse (kuluttaa kuntoa)
Välilyönti	hyppää
VEDESSÄ
W / S, A / D	ui (syvässä vedessä), kahlaa (matalassa)
E	nouse kumiveneeseen / veneestä
W / S, A / D	soutaa veneellä eteen / taakse, kääntää
E	alamökin itäpuolella halkovajan takana: ota vapa; laiturilla E ja kumiveneessä Q: kalasta (E pohjassa heittää ja kelaa, F lopettaa)
ALAMÖKKI
E	istu lauteille, heitä löylyä
E	paista pyttipannua (vain Marko), istu pöytään (ristiseiska tai tuppi)
Välilyönti / E	korttipöydässä: jaa kortit / pöytä ylhäältä
F	nouse pöydästä / lopeta toiminto
E / Q	kätkö saunan takana rinteessä: olut / huikka viinaa
E	halkovajassa halot syliin, löylyhuoneessa halko kiukaaseen; sammunut kiuas sytytetään minipelillä
A / D, E, P, Enter	sytytys: valitse paikka, aseta klapi / syttö, pelti auki / kiinni, tulitikku (F pois)
G	nuotiolla: kitara (soinnut A S K L tai nuolet)
E	ylämökin edessä: pinkiponki, majavapallo tai mölkky (mölkyssä A/D suuntaa, E pohjassa voima, irti heitto)
E / Q	nuotiolla rannalla: paista makkaraa (A/D siirtää hiilloksella, ei liekkiin) / "Muistatko kun" -tarinat (nuoli ylös / alas tai 1/2/3 + E, F poistuu)
Q	keittiön pöydässä: lautapelit. Ysäritrivia: vastaukset chattiin (Enter). Afrikan tähti: valikko nuoli ylös / alas + E tai klikkaus (noppa, reitti, kiekon osto, lento). J: ohje missä tahansa pelissä (pääpelissä J piilottaa tehtävät), F nousee pöydästä
F	lopettaa Spartan pinkiponkin ja amerikanpallon
YLEISET
T (pohjassa)	kelaa aikaa 20 x (pelivuorokausi on 24 min)
M	kartta (koko 10 x 10 km alue)
V	FPS / kolmas persoona
Hiiri	kamera (Esc vapauttaa hiiren valikkoon)
Esc	taukovalikko"""

var game: Node3D
var _root: Control
var _panel: PanelContainer
var _box: VBoxContainer
var _mode := ""  # main | pause
var _menu_cam: Camera3D
var _cam_t := 0.0
var _music: AudioStreamPlayer  # valikon musiikki: pelin oma kappale (baari.gd SONG_PATH), jos tiedosto on olemassa


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if visible:
			if _mode == "pause":
				close()
			elif _mode == "sub_main":
				open_main()
			elif _mode == "sub_pause":
				open_pause()
			get_viewport().set_input_as_handled()
		elif game != null and game.state == "play" and not game.map_open() \
				and get_tree().get_nodes_in_group("esc_lopettaa").is_empty():  # minipelin Esc lopettaa pelin
			open_pause()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _menu_cam != null and _menu_cam.current:
		_cam_t += delta
		var c: Vector3 = game.start_position()
		var a := _cam_t * 0.05
		_menu_cam.global_position = c + Vector3(cos(a) * 85.0, 42.0, sin(a) * 85.0)  # latvusten yläpuolella
		_menu_cam.look_at(c + Vector3(0, 2.0, 0), Vector3.UP)
		# Peli on valikon ajan pysäytetty (main._process ei aja): puut ja niiden LOD-silmä kameran ympärille täältä.
		RenderingServer.global_shader_parameter_set("lod_eye", _menu_cam.global_position)
		if game.world != null and game.world.trees != null:
			game.world.trees.update_around(c)


# --- Näkymät -------------------------------------------------------------------

func open_main() -> void:
	_mode = "main"
	_show()
	if _menu_cam == null:
		_menu_cam = Camera3D.new()
		_menu_cam.fov = 55.0
		_menu_cam.far = 1500.0
		game.add_child(_menu_cam)
	_menu_cam.current = true
	game._hud.visible = false
	_menu_music(true)
	_title("OULUJÄRVEN NORPAT", "Ä P Ä T I N N I E M I  ·  V A A L A")
	_button("Aloita peli", _choose)
	_button("Moninpeli", _multi)
	_button("Asetukset", func() -> void: _settings("sub_main"))
	_button("Ohjaimet", func() -> void: _controls("sub_main"))
	_button("Tekijät", func() -> void: _credits("sub_main"))
	if not OS.has_feature("web"):  # selaimessa quit() jättäisi ruudulle jäätyneen kuvan (#34)
		_button("Lopeta", func() -> void: get_tree().quit())


func open_pause() -> void:
	_mode = "pause"
	_show()
	_title("TAUKO", "Oulujärvi, Äpätti")
	_button("Jatka", close)
	_button("Asetukset", func() -> void: _settings("sub_pause"))
	_button("Ohjaimet", func() -> void: _controls("sub_pause"))
	_button("Takaisin aloituspaikalle", func() -> void:
		close()
		game.respawn())
	_button("Päävalikkoon", func() -> void:
		get_tree().paused = false
		get_tree().reload_current_scene())
	if not OS.has_feature("web"):
		_button("Lopeta peli", func() -> void: get_tree().quit())


## Selaimessa musiikki tulee taustapaketissa (lisapaketti.gd): päävalikossa se alkaa, kun paketti on ladattu.
func music_ready() -> void:
	if visible and _mode != "pause" and _mode != "sub_pause":
		_menu_music(true)


## Valikon taustamusiikki (silmukka, Music-väylä); ei tee mitään, jos kappaletiedostoa ei ole.
func _menu_music(on: bool) -> void:
	var path: String = game.baari.SONG_PATH
	if on and ResourceLoader.exists(path):
		if _music == null:
			_music = AudioStreamPlayer.new()
			_music.bus = "Music"
			_music.process_mode = Node.PROCESS_MODE_ALWAYS
			var st: AudioStreamMP3 = load(path)
			st.loop = true
			_music.stream = st
			add_child(_music)
		if not _music.playing:
			_music.play()
	elif _music != null:
		_music.stop()


func close() -> void:
	_menu_music(false)
	visible = false
	get_tree().paused = false
	game.player.controls_enabled = game.activity == ""
	if _mode == "main" or _mode == "sub_main" or _mode == "online":
		game._hud.visible = true
		game.player.activate_camera()
	_mode = ""


## Hahmon ja ajankohdan valinta: pelaaja on yksi neljästä, muita ohjaa tietokone.
func _choose() -> void:
	_mode = "sub_main"
	_clear()
	_title("KUKA OLET?", "Muita mökkiläisiä ohjaa tietokone")
	var when := OptionButton.new()
	for p in game.Sun.PRESETS:
		when.add_item(p[0])
	when.selected = game.Sun.STORY_PRESET
	when.add_theme_font_size_override("font_size", 18)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	row.add_child(_label("Ajankohta", 18, Color.WHITE))
	row.add_child(when)
	for i in game.Porukka.CREW.size():
		var c: Dictionary = game.Porukka.CREW[i]
		_button(c.name, func() -> void:
			game.choose_character(i)
			game.respawn()
			game.sun.start_preset(when.selected)
			close()
			game.saapuminen.start())
		var d := _label(c.desc, 15, Color(0.85, 0.85, 0.8))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(560, 0)
		_box.add_child(d)
	_box.add_child(row)
	_button("Takaisin", open_main)


## Moninpeli: uusi huone tai liittyminen kaverin koodilla. Kukin ohjaa omaa mökkiläistään.
func _multi(status := "") -> void:
	_mode = "sub_main"
	_clear()
	_title("MONINPELI", "Kukin ohjaa omaa mökkiläistään, vapaita ohjaa tietokone")
	var when := OptionButton.new()
	for p in game.Sun.PRESETS:
		when.add_item(p[0])
	when.selected = game.Sun.STORY_PRESET
	when.add_theme_font_size_override("font_size", 18)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	row.add_child(_label("Ajankohta", 18, Color.WHITE))
	row.add_child(when)
	_box.add_child(row)
	var info := _label(status, 17, YELLOW)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(560, 0)
	_button("Luo uusi peli", func() -> void:
		info.text = "Yhdistetään…"
		_listen()
		game.mp.create(when.selected))
	var code := LineEdit.new()
	code.placeholder_text = "Huoneen koodi"
	code.max_length = 12
	code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code.custom_minimum_size = Vector2(320, 46)
	code.add_theme_font_size_override("font_size", 22)
	var go := func() -> void:
		if code.text.strip_edges().length() < 3:
			info.text = "Kirjoita kaverin huoneen koodi"
			return
		info.text = "Yhdistetään…"
		_listen()
		game.mp.join(code.text)
	code.text_submitted.connect(func(_t: String) -> void: go.call())
	_box.add_child(code)
	_button("Liity peliin", go)
	_box.add_child(info)
	_button("Takaisin", func() -> void:
		if game.mp.net.busy():
			get_tree().reload_current_scene()  # irti huoneesta ja hahmot alkutilaan
		else:
			open_main())


func _listen() -> void:
	if not game.mp.roster_changed.is_connected(_online_roster):
		game.mp.roster_changed.connect(_online_roster)
		game.mp.failed.connect(_online_failed)


func _online_roster() -> void:
	if not visible or _mode == "pause" or _mode == "sub_pause":
		return
	if game.mp.mine >= 0:
		_mode = "online"
		close()
		return
	_choose_online()


func _online_failed(why: String) -> void:
	if visible and _mode != "pause" and _mode != "sub_pause":
		_multi(why)


## Hahmon valinta moninpelissä: muiden pelaajien varaamat näkyvät varattuina.
func _choose_online() -> void:
	_mode = "sub_main"
	_clear()
	_title("KUKA OLET?", "Huone %s · kerro koodi kavereille" % game.mp.room())
	for i in game.Porukka.CREW.size():
		var c: Dictionary = game.Porukka.CREW[i]
		var taken: bool = game.mp.taken_by_other(i)
		_button(c.name + (" (pelaaja)" if taken else ""), func() -> void: game.mp.claim(i))
		var b: Button = _box.get_child(_box.get_child_count() - 1)
		b.disabled = taken
		var d := _label(c.desc, 15, Color(0.85, 0.85, 0.8))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(560, 0)
		_box.add_child(d)
	_box.add_child(_label("%d pelaajaa huoneessa" % game.mp.players(), 17, YELLOW))
	_button("Takaisin", func() -> void: get_tree().reload_current_scene())


func _back(from: String) -> void:
	if from == "sub_main":
		open_main()
	else:
		open_pause()


func _controls(from: String) -> void:
	_mode = from
	_clear()
	_title("OHJAIMET", "")
	# Vieritettävä luettelo ja Takaisin-nappi sen alla: sivu mahtuu pieneenkin ikkunaan (#31).
	var nakyma := get_viewport().get_visible_rect().size
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(minf(960.0, nakyma.x - 140.0), clampf(nakyma.y - 290.0, 160.0, 620.0))
	scroll.follow_focus = true
	_box.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	for line in CONTROLS.split("\n"):
		var parts := line.split("\t")
		var k := _label(parts[0], 17, YELLOW if parts.size() == 1 else Color(0.9, 0.9, 0.85))
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		k.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		k.size_flags_vertical = Control.SIZE_FILL
		k.custom_minimum_size.x = 170.0
		grid.add_child(k)
		var v := _label(parts[1] if parts.size() > 1 else "", 17, Color.WHITE)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(v)
	scroll.add_child(grid)
	_button("Takaisin", func() -> void: _back(from))


func _credits(from: String) -> void:
	_mode = from
	_clear()
	_title("TEKIJÄT", "")
	var lines := ["Oulujärven norpat – tehty Godot 4 -pelimoottorilla",
		"Kartta: Äpätti, Vaala (64.432089 N, 26.886448 E)"]
	lines.append_array(game.map_sources())
	lines.append_array(["Hahmot ja animaatiot: Quaternius (CC0)", "Äänet: OpenGameArt ja Kenney (CC0)"])
	for t in lines:
		var l := _label(t, 17, Color.WHITE)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(620, 0)
		_box.add_child(l)
	_button("Takaisin", func() -> void: _back(from))


func _settings(from: String) -> void:
	_mode = from
	_clear()
	_title("ASETUKSET", "")
	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(560, 380)
	_box.add_child(tabs)
	var g := _tab(tabs, "Grafiikka")
	var weak := Button.new()
	weak.text = "Heikko kone: valitse kevyimmät asetukset"
	weak.tooltip_text = "Erittäin matala laatu, renderöintiskaala 70 % ja lyhyt näkyvyysetäisyys."
	weak.custom_minimum_size = Vector2(0, 40)
	weak.pressed.connect(func() -> void:
		Settings.set_v("quality", 0)
		Settings.set_v("render_scale", 0.7)
		Settings.set_v("view_distance", 0)
		_settings(from))
	g.add_child(weak)
	_option(g, "Laatu", Settings.QUALITY, Settings.get_v("quality"), func(i: int) -> void: Settings.set_v("quality", i))
	_check(g, "Koko näyttö", "fullscreen")
	_check(g, "Pystytahdistus (V-Sync)", "vsync")
	_slider(g, "Renderöintiskaala", "render_scale", 0.5, 1.0, 0.05, "%d %%", 100.0)
	if Settings.kevyt():
		_check(g, "Säädä grafiikka automaattisesti sujuvaksi", "auto_quality")
	_option(g, "Näkyvyysetäisyys (lyhyt keventää)", Settings.VIEW_NAMES, Settings.get_v("view_distance"),
		func(i: int) -> void: Settings.set_v("view_distance", i))
	_slider(g, "Näkökenttä (FOV)", "fov", 55.0, 95.0, 1.0, "%d°", 1.0)
	_check(g, "Näytä FPS", "show_fps")
	_check(g, "Näytä opasteet (paikkojen ja hahmojen nimet)", "show_guides")
	if not OS.has_feature("web"):  # selaimessa on aina yhteensopiva piirto
		var note := _label("", 14, Color(0.8, 0.8, 0.8))
		var note_text := func() -> String:
			return "Käytössä nyt: %s. Vaihtuu, kun peli käynnistetään uudelleen." % Settings.RENDERERS[Settings.renderer_current()]
		_option(g, "Grafiikkamoottori", Settings.RENDERERS, Settings.renderer_saved(), func(i: int) -> void:
			Settings.set_renderer(i)
			note.text = note_text.call() if i != Settings.renderer_current() else "")
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		g.add_child(note)
	var a := _tab(tabs, "Ääni")
	_slider(a, "Kokonaisvoimakkuus", "vol_master", 0.0, 1.0, 0.05, "%d %%", 100.0)
	_slider(a, "Tehosteet", "vol_sfx", 0.0, 1.0, 0.05, "%d %%", 100.0)
	_slider(a, "Ympäristö", "vol_ambience", 0.0, 1.0, 0.05, "%d %%", 100.0)
	_slider(a, "Musiikki", "vol_music", 0.0, 1.0, 0.05, "%d %%", 100.0)
	_check(a, "Puhe: nauhoitetut repliikit ääneen", "tts")
	_slider(a, "Puhe", "vol_speech", 0.0, 1.0, 0.05, "%d %%", 100.0)
	_check(a, "Äänilinkki: mikrofoni moninpelissä (N mykistää)", "voice_mic")
	_slider(a, "Muiden pelaajien puhe", "vol_voice", 0.0, 1.0, 0.05, "%d %%", 100.0)
	var c := _tab(tabs, "Ohjaus")
	_slider(c, "Hiiren herkkyys", "mouse_sens", 0.3, 3.0, 0.1, "%.1f", 1.0)
	_check(c, "Käänteinen pystyakseli", "invert_y")
	_check(c, "Hiiri kääntää kameraa", "mouse_look")
	_check(c, "Kamera palaa itsestään taakse", "auto_recenter")
	_button("Takaisin", func() -> void: _back(from))


# --- Rakennuspalikat ------------------------------------------------------------

func _show() -> void:
	visible = true
	get_tree().paused = true
	game.player.controls_enabled = false  # moninpelissä hahmot liikkuvat valikonkin aikana
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_clear()


func _clear() -> void:
	for ch in _root.get_children():
		ch.queue_free()
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.35 if _mode.begins_with("main") or _mode == "sub_main" else 0.55)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.09, 0.88)
	sb.border_color = YELLOW
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 40
	sb.content_margin_right = 40
	sb.content_margin_top = 26
	sb.content_margin_bottom = 26
	_panel.add_theme_stylebox_override("panel", sb)
	center.add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(_box)


func _title(text: String, sub: String) -> void:
	var t := _label(text, 64, YELLOW)
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Impact", "Arial Black", "Helvetica Neue"])
	f.font_weight = 900
	t.add_theme_font_override("font", f)
	t.add_theme_constant_override("outline_size", 12)
	_box.add_child(t)
	if sub != "":
		_box.add_child(_label(sub, 20, Color.WHITE))


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	return l


func _button(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 46)
	b.add_theme_font_size_override("font_size", 22)
	Ui.style(b)  # sama tyyli kuin pelin valintalistoissa
	b.pressed.connect(cb)
	_box.add_child(b)
	if _box.get_child_count() <= 3:
		b.call_deferred("grab_focus")


func _tab(tabs: TabContainer, name: String) -> VBoxContainer:
	var m := MarginContainer.new()
	m.name = name
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	tabs.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	return v


func _row(parent: Control, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var l := _label(text, 18, Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size = Vector2(250, 0)
	h.add_child(l)
	parent.add_child(h)
	return h


func _check(parent: Control, text: String, key: String) -> void:
	var h := _row(parent, text)
	var c := CheckButton.new()
	c.button_pressed = Settings.get_v(key)
	c.toggled.connect(func(on: bool) -> void: Settings.set_v(key, on))
	h.add_child(c)


func _option(parent: Control, text: String, items: Array, sel: int, cb: Callable) -> void:
	var h := _row(parent, text)
	var o := OptionButton.new()
	for it in items:
		o.add_item(it)
	o.selected = sel
	o.item_selected.connect(cb)
	o.custom_minimum_size = Vector2(200, 0)
	h.add_child(o)


func _slider(parent: Control, text: String, key: String, lo: float, hi: float, step: float, fmt: String, mul: float) -> void:
	var h := _row(parent, text)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = Settings.get_v(key)
	s.custom_minimum_size = Vector2(200, 24)
	h.add_child(s)
	var v := _label(fmt % (s.value * mul), 18, YELLOW)
	v.custom_minimum_size = Vector2(70, 0)
	h.add_child(v)
	s.value_changed.connect(func(x: float) -> void:
		v.text = fmt % (x * mul)
		Settings.set_v(key, x))
