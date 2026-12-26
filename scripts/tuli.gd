extends RefCounted
## Tulen hiukkaset: liekit ("Liekit"), savu ("Savu"), kipinät ("Kipinat") ja valo ("Hehku"). Laavun nuotio ja leiri
## (cutscene.gd nuotio) ja mökin pihan kaivonrengasnuotio (mokki.gd _build_nuotio). Ääni ja valon lepatus kutsujalla.


## Lisää tulen solmuun fire. koko = liekkien koko (1 = laavun nuotio), y = hiilloksen korkeus.
static func liekit(fire: Node3D, koko := 1.0, y := 0.0) -> void:
	# Liekit ja savu pehmeäreunaisina kuvina (säteittäinen liukuväri): liekit lisäävällä sekoituksella (ydin hehkuu
	# keltaisena, reunat oranssina), savu tavallisella. Kovareunaiset laatat ja pallot näyttivät palikoilta.
	var soft := GradientTexture2D.new()
	soft.width = 64
	soft.height = 64
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	var sgr := Gradient.new()
	sgr.set_color(0, Color(1, 1, 1, 1))
	sgr.set_color(1, Color(1, 1, 1, 0))
	sgr.add_point(0.5, Color(1, 1, 1, 0.55))
	soft.gradient = sgr
	var sprite_mat := func(add: bool) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if add:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = soft
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		return m
	var flames := CPUParticles3D.new()
	flames.name = "Liekit"
	flames.amount = roundi(40 * koko)
	flames.lifetime = 0.6
	flames.randomness = 0.5
	flames.direction = Vector3.UP
	flames.spread = 12.0
	flames.initial_velocity_min = 0.3 * koko
	flames.initial_velocity_max = 0.7 * koko
	flames.gravity = Vector3(0, 0.6 * koko, 0)
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flames.emission_sphere_radius = 0.12 * koko
	flames.scale_amount_min = 0.7
	flames.scale_amount_max = 1.2
	var fc := Curve.new()
	fc.add_point(Vector2(0.0, 0.7))
	fc.add_point(Vector2(0.3, 1.0))
	fc.add_point(Vector2(1.0, 0.15))
	flames.scale_amount_curve = fc
	var fr := Gradient.new()
	fr.set_color(0, Color(1.0, 0.85, 0.4, 0.5))
	fr.set_color(1, Color(0.8, 0.12, 0.02, 0.0))
	fr.add_point(0.45, Color(1.0, 0.45, 0.08, 0.42))
	flames.color_ramp = fr
	var fq := QuadMesh.new()
	fq.size = Vector2(0.18, 0.32) * koko
	fq.material = sprite_mat.call(true)
	flames.mesh = fq
	# Esilaskenta: vielä lähettämättömät hiukkaset piirtyvät BILLBOARD_PARTICLES-tilassa mustina kiekkoina lähteen
	# kohdalle (näkyi savussa, liekeissä lisäävä sekoitus peittää), ja nuotio on palanut jo hetken.
	flames.preprocess = flames.lifetime
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.add_child(flames)
	flames.position = Vector3(0, y + 0.1, 0)
	var smoke := CPUParticles3D.new()
	smoke.name = "Savu"
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.amount = 16
	smoke.lifetime = 3.4
	smoke.direction = Vector3.UP
	smoke.spread = 10.0
	smoke.initial_velocity_min = 0.35
	smoke.initial_velocity_max = 0.55
	smoke.gravity = Vector3(0.12, 0.05, 0.05)
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.1
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.3))
	sc.add_point(Vector2(1.0, 1.0))
	smoke.scale_amount_curve = sc
	var sg := Gradient.new()
	sg.set_color(0, Color(0.55, 0.53, 0.5, 0.0))
	sg.set_color(1, Color(0.72, 0.72, 0.72, 0.0))
	sg.add_point(0.15, Color(0.55, 0.53, 0.5, 0.2))
	smoke.color_ramp = sg
	var sq := QuadMesh.new()
	sq.size = Vector2(0.9, 0.9)
	var sm: StandardMaterial3D = sprite_mat.call(false)
	sm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA  # savu ohenee kameran edessä: lähikuvan hahmo ei huku siihen
	sm.distance_fade_min_distance = 2.2
	sm.distance_fade_max_distance = 7.5
	sq.material = sm
	smoke.mesh = sq
	smoke.preprocess = smoke.lifetime
	fire.add_child(smoke)
	smoke.position = Vector3(0, y + 0.6 * koko, 0)
	# Muutama kipinä nousee savun mukana.
	var kipinat := CPUParticles3D.new()
	kipinat.name = "Kipinat"
	kipinat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kipinat.amount = 9
	kipinat.lifetime = 1.5
	kipinat.randomness = 0.8
	kipinat.direction = Vector3.UP
	kipinat.spread = 22.0
	kipinat.initial_velocity_min = 0.6
	kipinat.initial_velocity_max = 1.3
	kipinat.gravity = Vector3(0.15, 0.1, 0.05)
	kipinat.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	kipinat.emission_sphere_radius = 0.14
	var kr := Gradient.new()
	kr.set_color(0, Color(1.0, 0.75, 0.3, 1.0))
	kr.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	kipinat.color_ramp = kr
	var kq := QuadMesh.new()
	kq.size = Vector2(0.012, 0.012)
	kq.material = sprite_mat.call(true)
	kipinat.mesh = kq
	kipinat.preprocess = kipinat.lifetime
	fire.add_child(kipinat)
	kipinat.position = Vector3(0, y + 0.2, 0)
	var glow := OmniLight3D.new()
	glow.name = "Hehku"
	glow.light_color = Color(1.0, 0.55, 0.2)
	glow.light_energy = 2.0
	glow.omni_range = 6.0
	fire.add_child(glow)
	glow.position = Vector3(0, y + 0.6 * koko, 0)
