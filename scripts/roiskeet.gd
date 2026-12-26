extends RefCounted
## Esineistä irtoavat palat ja pinnan jäljet minipelien 3D-maailmaan: lastut, puru, höyhenet, vesiroiske, ruudinsavu,
## usva ja magnesiumjälki sekä voiton konfetti. Muutama tehoste peliä kohti ratkaisuhetkiin (osuma, voitto), ei jatkuvaa tuikkimista
## eikä tehosteita päällekkäin (docs/minipelien-grafiikka.md).

static var _hehku: Texture2D


static func _hehkukuva() -> Texture2D:
	if _hehku == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.13), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 128
		t.height = 128
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_hehku = t
	return _hehku


## Pehmeä valotäplä mihin tahansa CanvasItemiin (myös pelin omaan piirtoon).
static func tapla(ci: CanvasItem, paikka: Vector2, sade: float, vari: Color) -> void:
	ci.draw_texture_rect(_hehkukuva(), Rect2(paikka - Vector2(sade, sade), Vector2(sade, sade) * 2.0), false, vari)


## Kertapöllähdys maailmaan (puru, vesi, kipinät, pöly). paikka on isa-solmun paikallinen, hehkuva = valoa lisäävä.
static func polly3d(isa: Node, paikka: Vector3, vari: Color, maara := 18, nopeus := 2.2, koko := 0.035, hehkuva := false,
		painovoima := -6.0, kesto := 0.8) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(koko, koko)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _hehkukuva()
	if hehkuva:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	p.mesh = q
	p.amount = maara
	p.lifetime = kesto
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = nopeus * 0.35
	p.initial_velocity_max = nopeus
	p.gravity = Vector3(0, painovoima, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	p.color = vari
	var g := Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.finished.connect(p.queue_free)
	# Paikka ennen puuhun lisäämistä: muuten fysiikan interpolointi syöttää ensimmäiset hiukkaset origosta.
	p.position = paikka
	isa.add_child(p)
	p.emitting = true
	return p


## Kiinteät palat lentoon (lastut, multa, sammal, kivi): pieniä särmikkäitä kappaleita, jotka pyörivät ja putoavat.
static func palat3d(isa: Node, paikka: Vector3, vari: Color, maara := 14, nopeus := 2.6, koko := Vector3(0.05, 0.008, 0.02),
		suunta := Vector3.UP) -> CPUParticles3D:
	var p := polly3d(isa, paikka, vari, maara, nopeus, 0.1, false, -9.0, 0.9)
	var b := BoxMesh.new()
	b.size = koko
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	m.metallic_specular = 0.0
	b.material = m
	p.mesh = b
	p.direction = suunta
	p.spread = 55.0
	p.particle_flag_rotate_y = true
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -720.0
	p.angular_velocity_max = 720.0
	p.color_ramp = null
	var savyt := Gradient.new()
	savyt.set_color(0, Color(0.68, 0.66, 0.64))
	savyt.set_color(1, Color.WHITE)
	p.color_initial_ramp = savyt
	var pienenee := Curve.new()
	pienenee.add_point(Vector2(0, 1))
	pienenee.add_point(Vector2(0.75, 1))
	pienenee.add_point(Vector2(1, 0))
	p.scale_amount_curve = pienenee
	return p


## Voiton konfetti: kertaheitto paperisilppua, joka leijuu alas. Vain pelin voittoon tai huipulle, ei yksittäisiin osumiin.
static func konfetti3d(isa: Node, paikka: Vector3, varit: Array[Color], leveys := 1.5, maara := 70) -> void:
	for v in varit:
		var p := palat3d(isa, paikka, v, maara / varit.size(), 5.2, Vector3(0.07, 0.003, 0.045))
		p.lifetime = 2.6
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(leveys, 0.1, 0.4)
		p.spread = 28.0
		p.gravity = Vector3(0, -3.2, 0)
		p.damping_min = 0.6
		p.damping_max = 1.6


## Pehmeäreunainen tahra pystypinnalle (magnesium, noki, lumi): +Z ulos pinnasta, koko 1 m, skaalataan paikallaan.
static func tahra(vari: Color) -> MeshInstance3D:
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _hehkukuva()
	m.albedo_color = vari
	m.roughness = 1.0
	m.metallic_specular = 0.0
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Pysyvä usva tai savu paikan ympärillä (rotkon pohja, nuotio): hitaasti nousevia pehmeitä pilviä.
static func usva3d(isa: Node, paikka: Vector3, laajuus := Vector3(4, 0.4, 1.5), maara := 6, vari := Color(0.78, 0.78, 0.82, 0.1)) -> CPUParticles3D:
	var p := polly3d(isa, paikka, vari, maara, 0.0, 2.1, false, 0.0, 5.0)
	p.finished.disconnect(p.queue_free)
	p.one_shot = false
	p.explosiveness = 0.0
	p.preprocess = 5.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = laajuus
	p.direction = Vector3(0.7, 0.6, 0.35)
	p.spread = 35.0
	p.initial_velocity_min = 0.11
	p.initial_velocity_max = 0.26
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = g
	return p
