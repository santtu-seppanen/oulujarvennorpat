extends Node3D
## Metsän aluskasvillisuus kameran ympärillä: heinätuppaat, puolukan- ja mustikanvarvut, kanerva ja saniaiset (kuvat ja
## kasvimalli kranaatinheitin-pelistä), sekä siirtolohkareiden malli (lohkare, world.gd). Kasvit arvotaan 16 m lohkoittain
## paikan mukaan, joten sama paikka näyttää aina samalta. Kasveja on vain metsässä, hakkuuaukealla ja suolla: ei teillä,
## pihassa, kentillä eikä rakennusten kohdalla (trees.gd _clears). Yksi piirtokutsu lohkoa kohden.

const Terrain := preload("res://scripts/terrain.gd")
const Trees := preload("res://scripts/trees.gd")
const LOHKO := 16.0
const NAKYVYYS := [0.0, 28.0, 40.0, 46.0]  # grafiikkatason mukaan (m)
const MAARA := [0, 110, 210, 280]  # yrityksiä lohkoa kohden
## Pienin ja suurin korkeus (m): heinä, varpu, kanerva, saniainen.
const KOOT := [Vector2(0.22, 0.5), Vector2(0.2, 0.42), Vector2(0.18, 0.36), Vector2(0.3, 0.6)]

static var _kivi: StandardMaterial3D
var _lohkot := {}  # Vector2i -> MultiMeshInstance3D tai null (tyhjä lohko)
var _jono: Array[Vector2i] = []
var _keski := Vector2i(99999, 99999)
var _laatu := -1
var _mat: ShaderMaterial
var _mesh: ArrayMesh
var _laikut := FastNoiseLite.new()


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/aluskasvi.gdshader")
	_mat.set_shader_parameter("tex", load("res://assets/maasto/kasvit.webp"))
	_mesh = _levykasvi()
	_laikut.seed = 71
	_laikut.frequency = 0.045


func _process(_delta: float) -> void:
	var q: int = Settings.taso()
	if q != _laatu:
		_laatu = q
		for k: Vector2i in _lohkot:
			if _lohkot[k] != null:
				_lohkot[k].queue_free()
		_lohkot.clear()
		_keski = Vector2i(99999, 99999)
		_mat.set_shader_parameter("raja", maxf(NAKYVYYS[q], 1.0))
	if MAARA[q] == 0:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	var c := Vector2i(floori(p.x / LOHKO), floori(p.z / LOHKO))
	if c != _keski:
		_keski = c
		var r := ceili(NAKYVYYS[q] / LOHKO)
		_jono.clear()
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if not _lohkot.has(c + Vector2i(i, j)):
					_jono.append(c + Vector2i(i, j))
		_jono.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - c).length_squared() < (b - c).length_squared())
		for k: Vector2i in _lohkot.keys():
			if maxi(absi(k.x - c.x), absi(k.y - c.y)) > r + 1:
				if _lohkot[k] != null:
					_lohkot[k].queue_free()
				_lohkot.erase(k)
	if not _jono.is_empty():
		var k: Vector2i = _jono.pop_front()
		_lohkot[k] = _rakenna(k)


static func kasvaa(x: float, z: float) -> bool:
	return Terrain.surface(x, z) in [Terrain.FOREST, Terrain.CLEARING, Terrain.BOG] and Terrain.h(x, z) > 0.25 and not Trees._clears(x, z)


func _rakenna(k: Vector2i) -> MultiMeshInstance3D:
	if not Terrain.near.inside(k.x * LOHKO, k.y * LOHKO):
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	var buf := PackedFloat32Array()
	var n := 0
	for _i in MAARA[_laatu]:
		var x := (k.x + rng.randf()) * LOHKO
		var z := (k.y + rng.randf()) * LOHKO
		var arpa := rng.randf()
		var yaw := rng.randf() * TAU
		var koko := rng.randf()
		# Lajit laikkuina: varvikko, kanervikko ja heinä vaihtuvat maaston mukaan.
		var l := _laikut.get_noise_2d(x, z)
		var laji := 1 if l > -0.05 else 2 if l > -0.28 else 0
		if arpa < 0.22:
			laji = 0
		elif arpa > 0.965:
			laji = 3
		if not kasvaa(x, z):
			continue
		var s: float = lerpf(KOOT[laji].x, KOOT[laji].y, koko)
		var w := s * 1.25
		var cs := cos(yaw)
		var sn := sin(yaw)
		buf.append_array([cs * w, 0.0, sn * w, x, 0.0, s, 0.0, Terrain.h(x, z), -sn * w, 0.0, cs * w, z, float(laji), 0.0, 0.0, 0.0])
		n += 1
	if n == 0:
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _mesh
	mm.instance_count = n
	mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Kolme ristikkäistä levyä, korkeus 1; UV.x 0..1 on yhden atlasruudun leveys (varjostin siirtää lajin ruutuun).
static func _levykasvi() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := k * PI / 3.0 + 0.2
		var u := Vector3(cos(a), 0, sin(a)) * 0.55
		var o := Vector3(-sin(a), 0, cos(a)) * 0.10 * (k - 1)
		var c := [o - u + Vector3(0, -0.04, 0), o - u + Vector3(0, 0.96, 0), o + u + Vector3(0, 0.96, 0), o + u + Vector3(0, -0.04, 0)]
		var uv := [Vector2(0.01, 0.995), Vector2(0.01, 0.01), Vector2(0.99, 0.01), Vector2(0.99, 0.995)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_uv2(Vector2(0.45 if i in [0, 3] else 1.0, 0))
			st.set_uv(uv[i])
			st.set_normal(Vector3.UP)
			st.add_vertex(c[i])
	return st.commit()


## Siirtolohkare (halkaisija n. 1): kohinalla muotoiltu, harmaa graniitti ja päällä sammalta.
static func lohkare(siemen: int) -> ArrayMesh:
	var iso := FastNoiseLite.new()
	iso.seed = siemen
	iso.frequency = 0.9
	var hieno := FastNoiseLite.new()
	hieno.seed = siemen + 1
	hieno.frequency = 2.6
	var pallo := SphereMesh.new()
	pallo.radius = 0.55
	pallo.height = 1.1
	pallo.radial_segments = 20
	pallo.rings = 12
	var arr := pallo.get_mesh_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var pinta := func(d: Vector3) -> Vector3:
		var s := 0.55 * (1.0 + 0.40 * iso.get_noise_3dv(d) + 0.10 * hieno.get_noise_3dv(d))
		return Vector3(d.x * s, d.y * s * 0.72, d.z * s * 0.88)
	var cols := PackedColorArray()
	for i in vs.size():
		var d := vs[i].normalized()
		var t := (Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).cross(d).normalized() * 0.08
		var b := d.cross(t)
		vs[i] = pinta.call(d)
		ns[i] = (pinta.call((d + t).normalized()) - vs[i]).cross(pinta.call((d + b).normalized()) - vs[i]).normalized()
		if ns[i].dot(d) < 0.0:
			ns[i] = -ns[i]
		cols.append(Color(0.27, 0.27, 0.26).lerp(Color(0.24, 0.27, 0.16), smoothstep(0.45, 0.85, d.y + hieno.get_noise_3dv(d * 2.0) * 0.6) * 0.85))
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cols
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


static func kivi_mat() -> StandardMaterial3D:
	if _kivi == null:
		_kivi = StandardMaterial3D.new()
		_kivi.vertex_color_use_as_albedo = true
		_kivi.vertex_color_is_srgb = true
		_kivi.albedo_color = Color(1.8, 1.8, 1.8)  # tekstuurin keskiarvo kumotaan
		_kivi.albedo_texture = load("res://assets/maasto/kivi.webp")
		_kivi.normal_enabled = true
		_kivi.normal_texture = load("res://assets/maasto/kivi_normaali.webp")
		_kivi.uv1_triplanar = true
		_kivi.uv1_world_triplanar = true
		_kivi.uv1_scale = Vector3.ONE * 0.8
		_kivi.roughness = 0.92
		_kivi.metallic_specular = 0.25
	return _kivi
