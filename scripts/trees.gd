extends Node3D
## Metsä: noin 700 000 puuta oikeilla paikoillaan (tools/kartta/bake.py -> assets/map/puut.bin). Valtapuut MML:n
## laserkeilauksen latvusmallista (paikka, pituus, latvuksen leveys), latvuston aukot täydennetty laserin
## latvustoon ja puulajit Luken VMI 2023 -osuuksista.
##
## Puut piirretään MultiMesheinä, mutta paikat luetaan varjostimessa datatekstuurista (tree.gdshaderinc), joten
## GDScriptissä ei käydä puita läpi yksitellen. Kolme tasoa: lähellä korttilatvukset (foliage.gd; kuusella kaksi
## tarkkuutta), keskimatkalla levypuut (puun kuva ristikkäisillä levyillä) ja kaukana kevyet perusmuodot. Kaukotaso tehdään kerralla 512 m lohkoina,
## keskitaso 128 m ja korttitaso 32 m lohkoina pelaajan ympärille sitä mukaa kuin hän liikkuu. Korttitasolla on
## pienet lohkot, koska varjostin kutistaa kauempana olevat puut vasta vertex-vaiheessa: mitä pienempi lohko, sitä
## tiukemmin moottori jättää kaukaiset lohkot kokonaan piirtämättä. Rungot törmäävät vain pelaajan lähellä olevien
## puiden osalta pienen törmäysmuotopoolin kautta.

const Foliage := preload("res://scripts/foliage.gd")
const Terrain := preload("res://scripts/terrain.gd")
const B := preload("res://scripts/build.gd")
const Mokki := preload("res://scripts/mokki.gd")
const Ranta := preload("res://scripts/ranta.gd")
const Rantatennis := preload("res://scripts/rantatennis.gd")
const Majavapallo := preload("res://scripts/majavapallo.gd")
const Reitti := preload("res://scripts/reitti.gd")
const Happybeach := preload("res://scripts/happybeach.gd")
const Satama := preload("res://scripts/satama.gd")
const Tutkimusmatka := preload("res://scripts/tutkimusmatka.gd")

const BIN := "res://assets/map/puut.bin"
enum { PINE, SPRUCE, BIRCH, ASPEN, BUSH }
const SPECIES := 5
static var NEAR_END: float = 45.0 if Settings.kevyt() else 95.0  # korttilatvukset tähän asti (puukohtaisesti varjostimessa)
static var MID_END: float = 330.0 if Settings.kevyt() else 520.0  # levypuut
const FAR_END := 4200.0    # perusmuodot (usva peittää kauempana)
static var NEAR_HI_END: float = 22.0 if Settings.kevyt() else 40.0  # kuusen tarkka korttilatvus tähän asti, sen jälkeen harvempi (NEAR_END asti)
const NEAR_HALF_DIAG := 91.0  # 128 m lohkon puolikas lävistäjä: lohkon näkyvyys keskipisteestä
const CARD_CHUNK := 32.0   # korttitason lohkon koko (neljäsosa keskitason lohkosta)
const CARD_HALF_DIAG := 23.0
const FAR_HALF_DIAG := 363.0
static var MID_RADIUS: float = MID_END + 80.0  # keskitason lohkot rakennetaan tämän säteen sisälle
static var CARD_RADIUS: float = NEAR_END + 60.0  # korttitason lohkot rakennetaan tämän säteen sisälle
const COLLIDE_RADIUS := 12.0  # rungot törmäävät pelaajan tätä lähempänä
const COLLIDE_POOL := 48     # törmäysmuotoja enintään kerralla
const COLLIDE_STEP := 1.5    # törmäysmuodot päivitetään, kun pelaaja on liikkunut näin paljon
const MIN_COLLIDE_H := 2.5  # matalammat (pensaat, taimet) eivät törmää

var count := 0
var far_chunk := 512.0
var near_chunk := 128.0
var nf := 0
var nn := 0
var half := 5120.0
var far_tab := PackedInt32Array()
var near_tab := PackedInt32Array()
var sub_raw := PackedByteArray()  # keskilohko x laji x 16 korttilohkoa: puumäärät (uint16)
var data_a := PackedFloat32Array()  # x, y, z, pituus
var data_b := PackedByteArray()     # säde x40, laji, satunnainen, satunnainen

var _tex_a: ImageTexture
var _tex_b: ImageTexture
var _meshes := {}   # "near" -> [[{mesh, end}, ...] lajia kohden], "mid"/"far" -> [ArrayMesh lajia kohden]
var _built := {}    # Vector2i korttilohko (32 m) -> [MultiMeshInstance3D]
var _built_mid := {}  # Vector2i keskilohko (128 m) -> [MultiMeshInstance3D]
var _queue: Array[Vector2i] = []
var _queue_mid: Array[Vector2i] = []
var _last_center := Vector2i(99999, 99999)
var _last_mid := Vector2i(99999, 99999)
var _col_body: StaticBody3D
var _col_pool: Array[CollisionShape3D] = []
var _col_active := 0
var _col_last := Vector3(INF, INF, INF)


func _ready() -> void:
	var f := Terrain.open_map(BIN)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "ONP3":
		push_error("Puudataa ei löydy tai versio on väärä (%s): aja tools/kartta/bake.py." % BIN)
		return
	count = f.get_32()
	var w := f.get_32()
	var h := f.get_32()
	far_chunk = f.get_float()
	near_chunk = f.get_float()
	nf = f.get_32()
	nn = f.get_32()
	half = f.get_float()
	far_tab = f.get_buffer(nf * nf * SPECIES * 2 * 4).to_int32_array()
	near_tab = f.get_buffer(nn * nn * SPECIES * 2 * 4).to_int32_array()
	sub_raw = f.get_buffer(nn * nn * SPECIES * 16 * 2)
	var raw_a := f.get_buffer(w * h * 16)
	var raw_b := f.get_buffer(w * h * 4)
	data_a = raw_a.to_float32_array()
	data_b = raw_b
	# Metsä on harvennettu jo datassa (bake.py). Mökkipihan rakennusten, terassien ja portaiden sekä kätkön,
	# hiekkarannan ja tenniskentän kohdalta puut pois (matalaksi maan alle). Vain raivausalueiden (clear_areas)
	# päälle osuvat 128 m lohkot käydään läpi: puut ovat datassa lohkoittain, joten koko 350 000 puun läpikäynti
	# (0,5 s) jää pois.
	var areas := clear_areas()
	for j in nn:
		for i in nn:
			var cr := Rect2(i * near_chunk - half, j * near_chunk - half, near_chunk, near_chunk)
			if not areas.any(func(a: Rect2) -> bool: return a.intersects(cr, true)):
				continue
			for sp in SPECIES:
				var r := _range(near_tab, j * nn + i, sp)
				for t in range(r.x, r.x + r.y):
					var x := data_a[t * 4]
					var z := data_a[t * 4 + 2]
					if _clears(x, z):
						data_a[t * 4 + 1] = -50.0
						data_a[t * 4 + 3] = 0.01
	raw_a = data_a.to_byte_array()
	_tex_a = ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBAF, raw_a))
	_tex_b = ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, raw_b))
	_make_meshes()
	_build_far()


## Puun raivaus: rakennusten, kenttien, teiden, rantojen ja kätköjen kohdalla.
static func _clears(x: float, z: float) -> bool:
	return (absf(x) < 30.0 and absf(z) < 30.0 and Mokki.clears_tree(x, z)) or Ranta.clears_tree(x, z) \
		or Rantatennis.clears_tree(x, z) or Majavapallo.clears_tree(x, z) or Tutkimusmatka.clears_tree(x, z) \
		or Reitti.clears_tree(x, z) or Happybeach.clears_tree(x, z) or Satama.clears_tree(x, z)


## Alueet (x, z), joiden ulkopuolella _clears on aina false. Uuden raivaavan kohteen alue lisätään tähän
## (tarkistus: godot --path . -s tools/testit/puuraivaustesti.gd).
static func clear_areas() -> Array[Rect2]:
	return [
		Rect2(-110.0, -120.0, 340.0, 290.0),  # mökki, kentät, ranta, kätköt, satama ja sen tie
		Rect2(Reitti.K.x - 75.0, Reitti.K.y - 75.0, 150.0, 150.0),  # Happy Beach
		Reitti.mask_rect().grow(2.0),  # ajoreitti mökiltä Happy Beachille
	]


## Pelaajan sijainti: rakentaa korttitason (32 m) ja keskitason (128 m) lohkot ympärille ja päivittää törmäykset.
func update_around(p: Vector3) -> void:
	var c := Vector2i(floori((p.x + half) / CARD_CHUNK), floori((p.z + half) / CARD_CHUNK))
	if c != _last_center:
		_last_center = c
		var r := int(ceil(CARD_RADIUS / CARD_CHUNK))
		_queue = _want(c, r, CARD_CHUNK, CARD_RADIUS, nn * 4, _built, p)
		_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - c).length_squared() < (b - c).length_squared())
	var cm := Vector2i(floori((p.x + half) / near_chunk), floori((p.z + half) / near_chunk))
	if cm != _last_mid:
		_last_mid = cm
		var r := int(ceil(MID_RADIUS / near_chunk))
		_queue_mid = _want(cm, r, near_chunk, MID_RADIUS + near_chunk, nn, _built_mid, p)
		_queue_mid.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - cm).length_squared() < (b - cm).length_squared())
	# Lähimmät ensin; kortit ovat pieniä ja nopeita, joten niitä saa tehdä enemmän.
	for _i in 8:
		if _queue.is_empty():
			break
		var k: Vector2i = _queue.pop_front()
		_built[k] = _build_card_chunk(k)
	for _i in 2:
		if _queue_mid.is_empty():
			break
		var k: Vector2i = _queue_mid.pop_front()
		_built_mid[k] = _build_mid_chunk(k)
	_update_collision(p)


## Lohkot (koko size, ruudukko n x n) säteen radius sisällä: poistaa kauas jääneet valmiit lohkot built-sanakirjasta
## ja palauttaa rakennettavat. Poistoraja on rakennusrajaa väljempi, ettei reunalla edestakaisin kulkeminen rakenna
## lohkoja uudelleen.
func _want(c: Vector2i, r: int, size: float, radius: float, n: int, built: Dictionary, p: Vector3) -> Array[Vector2i]:
	var want := {}
	var out: Array[Vector2i] = []
	for j in range(c.y - r, c.y + r + 1):
		for i in range(c.x - r, c.x + r + 1):
			if i < 0 or j < 0 or i >= n or j >= n:
				continue
			var mid := Vector2((i + 0.5) * size - half, (j + 0.5) * size - half)
			if mid.distance_to(Vector2(p.x, p.z)) > radius:
				continue
			var k := Vector2i(i, j)
			want[k] = true
			if not built.has(k):
				out.append(k)
	var keep := radius + size
	for k: Vector2i in built.keys():
		var mid := Vector2((k.x + 0.5) * size - half, (k.y + 0.5) * size - half)
		if not want.has(k) and mid.distance_to(Vector2(p.x, p.z)) > keep:
			for node in built[k]:
				node.queue_free()
			built.erase(k)
	return out


## Lähin puu (rungon paikka) ja sen tiedot: {pos, height, species} tai tyhjä.
func tree_info(i: int) -> Dictionary:
	return {"pos": Vector3(data_a[i * 4], data_a[i * 4 + 1], data_a[i * 4 + 2]), "height": data_a[i * 4 + 3],
		"species": data_b[i * 4 + 1]}


func _range(tab: PackedInt32Array, chunk: int, sp: int) -> Vector2i:
	var k := (chunk * SPECIES + sp) * 2
	return Vector2i(tab[k], tab[k + 1])


# --- Lohkot ---------------------------------------------------------------------------------------------------

func _build_far() -> void:
	for j in nf:
		for i in nf:
			var aabb := AABB(Vector3(i * far_chunk - half, -15.0, j * far_chunk - half), Vector3(far_chunk, 60.0, far_chunk))
			for sp in SPECIES:
				var r := _range(far_tab, j * nf + i, sp)
				if r.y == 0:
					continue
				var mmi := _mmi(_meshes.far[sp], r, aabb)
				mmi.visibility_range_begin = maxf(0.0, MID_END - FAR_HALF_DIAG - 20.0)
				mmi.visibility_range_end = FAR_END
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mmi)


## Keskitason umpimuodot 128 m lohkolle. Lohkon näkyvyys on karkea rajaus; varsinainen taso valitaan puukohtaisesti
## (lod_min/lod_max).
func _build_mid_chunk(k: Vector2i) -> Array:
	var out := []
	var aabb := AABB(Vector3(k.x * near_chunk - half, -15.0, k.y * near_chunk - half), Vector3(near_chunk, 60.0, near_chunk))
	for sp in SPECIES:
		var r := _range(near_tab, k.y * nn + k.x, sp)
		if r.y == 0:
			continue
		var mid := _mmi(_meshes.mid[sp], r, aabb)
		mid.visibility_range_end = MID_END + NEAR_HALF_DIAG + 10.0
		if Settings.kevyt():
			mid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # varjot ulottuvat vain korttitason puihin
		add_child(mid)
		out.append(mid)
	return out


## Korttitason latvukset 32 m lohkolle (k on 32 m ruudukossa). Tarkka ja harva kuusi ovat omia MultiMeshejään.
func _build_card_chunk(k: Vector2i) -> Array:
	var out := []
	var aabb := AABB(Vector3(k.x * CARD_CHUNK - half, -15.0, k.y * CARD_CHUNK - half), Vector3(CARD_CHUNK, 60.0, CARD_CHUNK))
	for sp in SPECIES:
		var r := _card_range(k, sp)
		if r.y == 0:
			continue
		for lv: Dictionary in _meshes.near[sp]:
			var near := _mmi(lv.mesh, r, aabb)
			near.visibility_range_begin = lv.begin
			near.visibility_range_end = lv.end + CARD_HALF_DIAG + 10.0
			add_child(near)
			out.append(near)
	return out


## Korttilohkon (32 m ruudukko) puut lajille sp: keskilohkon väli, josta lohkon osuus lasketaan edellisten lohkojen
## määristä (puut ovat keskilohkossa korttilohkoittain järjestyksessä).
func _card_range(k: Vector2i, sp: int) -> Vector2i:
	var mid := Vector2i(k.x / 4, k.y / 4)
	var r := _range(near_tab, mid.y * nn + mid.x, sp)
	if r.y == 0:
		return r
	var sub := (k.y % 4) * 4 + (k.x % 4)
	var base := (((mid.y * nn + mid.x) * SPECIES) + sp) * 32
	var before := 0
	for i in sub:
		before += sub_raw.decode_u16(base + i * 2)
	return Vector2i(r.x + before, sub_raw.decode_u16(base + sub * 2))


## MultiMesh, jonka kaikki instanssit ovat identiteettejä ja custom datana lohkon alku: varjostin sijoittaa
## puut (alku + INSTANCE_ID). Custom data eikä instance uniform, koska yhteensopivuustilassa (selain) niitä
## saa olla vain 4096; alku kahtena alle 2048 lukuna, koska siellä custom data on puolitarkkuutta.
func _mmi(mesh: Mesh, r: Vector2i, aabb: AABB) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = r.y
	mm.buffer = _buffer(r.y, r.x)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.custom_aabb = aabb
	return mmi


## n kertaa [identiteettimuunnos (12 lukua), custom data (base % 2048, base / 2048, 0, 0)] tuplaamalla: ei
## silmukkaa instanssien yli.
static func _buffer(n: int, base: int) -> PackedFloat32Array:
	var b := PackedFloat32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, base % 2048, base / 2048, 0, 0])
	while b.size() < n * 16:
		b.append_array(b)
	return b.slice(0, n * 16)


## Törmäysrungot: pelaajan lähellä (COLLIDE_RADIUS) olevat puut saavat sylinterin pienestä poolista, joka siirretään
## puiden kohdalle aina kun pelaaja on liikkunut COLLIDE_STEP verran. Ei solmua per puu eikä lohkon rakennusta kerralla.
func _update_collision(p: Vector3) -> void:
	if p.distance_to(_col_last) < COLLIDE_STEP:
		return
	_col_last = p
	if _col_body == null:
		_col_body = StaticBody3D.new()
		add_child(_col_body)
		var shape := CylinderShape3D.new()
		shape.radius = 0.22
		shape.height = 4.0
		for _i in COLLIDE_POOL:
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.disabled = true
			_col_body.add_child(cs)
			_col_pool.append(cs)
	var x0 := clampi(floori((p.x - COLLIDE_RADIUS + half) / CARD_CHUNK), 0, nn * 4 - 1)
	var x1 := clampi(floori((p.x + COLLIDE_RADIUS + half) / CARD_CHUNK), 0, nn * 4 - 1)
	var z0 := clampi(floori((p.z - COLLIDE_RADIUS + half) / CARD_CHUNK), 0, nn * 4 - 1)
	var z1 := clampi(floori((p.z + COLLIDE_RADIUS + half) / CARD_CHUNK), 0, nn * 4 - 1)
	var found: Array[Vector4] = []  # x, y, z, etäisyys^2
	var r2 := COLLIDE_RADIUS * COLLIDE_RADIUS
	for j in range(z0, z1 + 1):
		for i in range(x0, x1 + 1):
			for sp in SPECIES:
				if sp == BUSH:
					continue
				var r := _card_range(Vector2i(i, j), sp)
				for t in range(r.x, r.x + r.y):
					if data_a[t * 4 + 3] < MIN_COLLIDE_H:
						continue
					var dx := data_a[t * 4] - p.x
					var dz := data_a[t * 4 + 2] - p.z
					var d2 := dx * dx + dz * dz
					if d2 < r2:
						found.append(Vector4(data_a[t * 4], data_a[t * 4 + 1], data_a[t * 4 + 2], d2))
	if found.size() > COLLIDE_POOL:
		found.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w < b.w)
		found.resize(COLLIDE_POOL)
	for i in found.size():
		var cs := _col_pool[i]
		cs.position = Vector3(found[i].x, found[i].y + 2.0, found[i].z)
		if cs.disabled:
			cs.disabled = false
	for i in range(found.size(), _col_active):
		_col_pool[i].disabled = true
	_col_active = found.size()


# --- Puiden mallit --------------------------------------------------------------------------------------------

func _mat(shader: String, params: Dictionary, ref_h: float, ref_r: float) -> ShaderMaterial:
	var p := params.duplicate()
	p.merge({"tree_a": _tex_a, "tree_b": _tex_b, "ref_h": ref_h, "ref_r": ref_r})
	return B.shader_mat(shader, p)


## Mesh, jonka jokaisen pinnan materiaali piirtää puut vain etäisyysvälillä [lo, hi).
static func _lod(am: ArrayMesh, lo: float, hi: float) -> ArrayMesh:
	for i in am.get_surface_count():
		var m: ShaderMaterial = am.surface_get_material(i).duplicate()
		m.set_shader_parameter("lod_min", lo)
		m.set_shader_parameter("lod_max", hi)
		am.surface_set_material(i, m)
	return am


## Mesh osista: [[PrimitiveMesh tai ArrayMesh, paikka, materiaali], ...] -> yksi monipintainen ArrayMesh.
static func _combine(parts: Array) -> ArrayMesh:
	var am := ArrayMesh.new()
	for part in parts:
		var st := SurfaceTool.new()
		st.append_from(part[0], 0, Transform3D(Basis(), part[1]))
		st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, part[2])
	return am


const MID_WIDTH := [1.05, 1.0, 1.05, 1.0, 1.1]  # levypuun puolileveys latvuksen säteinä lajeittain
const MID_TEX := ["puu_manty", "puu_kuusi", "puu_koivu", "puu_koivu", "puu_koivu"]
const MID_TINT := [Color(1.15, 1.15, 1.1), Color(1.0, 1.05, 1.0), Color(0.82, 1.0, 0.85), Color(0.7, 0.92, 0.78), Color(0.72, 0.9, 0.75)]


func _levy_mat(sp: int, ref_h: float, ref_r: float) -> ShaderMaterial:
	return _mat("res://shaders/tree_levy.gdshader", {"tex": load("res://assets/maasto/%s.webp" % MID_TEX[sp]), "savy": MID_TINT[sp]}, ref_h, ref_r)


## Keskimatkan puu (kranaatinheitin-pelin levypuu): puun kuva kolmella ristikkäisellä levyllä ja vinot latvuslappeet, jotta puu
## näyttää täydeltä myös ylhäältä. h = pituus, w = puolileveys. 24 kolmiota tai vähemmän.
static func _levypuu(conifer: bool, h: float, w: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(corners: Array, uvs: Array, normals: Array, shades: Array) -> void:
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_uv2(Vector2(shades[i], 0))
			st.set_uv(uvs[i])
			st.set_normal((normals[i] as Vector3).normalized())
			st.add_vertex((corners[i] as Vector3) * Vector3(w, h, w) + Vector3(0, h * 0.5, 0))
	var up := Vector3(0, 0.7, 0)
	for k in 3:
		var u := Vector3(cos(k * PI / 3.0), 0, sin(k * PI / 3.0))
		quad.call([-u + Vector3(0, -0.5, 0), -u + Vector3(0, 0.5, 0), u + Vector3(0, 0.5, 0), u + Vector3(0, -0.5, 0)],
			[Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)], [-u + up, -u * 0.4 + up * 2.0, u * 0.4 + up * 2.0, u + up], [0.8, 1.05, 1.05, 0.8])
	for k in 2:
		var y := (0.12 if conifer else 0.05) + k * 0.2
		var u := Vector3(1, 0.10, 0.2) * (0.8 - k * 0.2)
		var v := Vector3(-0.2, 0.12, 1) * (0.8 - k * 0.2)
		if conifer and h < 9.0:  # kuusi kapenee ylöspäin
			y = -0.25 + k * 0.3
			u = Vector3(1, 0, 0.2) * (0.7 - k * 0.3)
			v = Vector3(-0.2, 0, 1) * (0.7 - k * 0.3)
		var o := Vector3(0, y, 0)
		quad.call([o - u - v, o - u + v, o + u + v, o + u - v], [Vector2(0.1, 0.6), Vector2(0.1, 0.15), Vector2(0.9, 0.15), Vector2(0.9, 0.6)],
			[Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], [0.9, 0.9, 0.9, 0.9])
	return st.commit()


static func _flat_sphere(r: float, hgt: float, seg := 8) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = hgt * 2.0
	s.radial_segments = seg
	s.rings = maxi(3, seg / 2)
	return s


func _make_meshes() -> void:
	var leaf: Texture2D = Foliage.leaf_texture()
	var pine_tex: Texture2D = Foliage.pine_texture()
	var spruce_tex: Texture2D = Foliage.spruce_texture()
	var solid := "res://shaders/tree_solid.gdshader"
	var card := "res://shaders/tree_card.gdshader"
	# Lajikohtaiset värit ja viitemitat (malli tehty pituudelle ref_h ja latvuksen säteelle ref_r).
	var spec := {
		PINE: {"h": 10.5, "r": 2.0, "crown": Color(0.24, 0.38, 0.18), "trunk": Color(0.38, 0.32, 0.27)},
		SPRUCE: {"h": 8.6, "r": 2.2, "crown": Color(0.16, 0.3, 0.16), "trunk": Color(0.32, 0.24, 0.17)},
		BIRCH: {"h": 8.2, "r": 1.9, "crown": Color(0.42, 0.6, 0.25), "trunk": Color.WHITE},
		ASPEN: {"h": 8.2, "r": 1.9, "crown": Color(0.36, 0.52, 0.22), "trunk": Color(0.55, 0.58, 0.5)},
		BUSH: {"h": 8.2, "r": 1.9, "crown": Color(0.34, 0.48, 0.22), "trunk": Color(0.35, 0.3, 0.22)},
	}
	_meshes = {"near": [], "mid": [], "far": []}
	for sp in SPECIES:
		var s: Dictionary = spec[sp]
		var H: float = s.h
		var R: float = s.r
		var crown_m := _mat(solid, {"color": s.crown}, H, R)
		var crown_far := _mat(solid, {"color": Color(s.crown).darkened(0.1)}, H, R)
		var trunk_m: ShaderMaterial
		if sp == BIRCH:
			trunk_m = _mat(solid, {"bark": true, "foliage": false, "trunk": true}, H, R)
		else:
			trunk_m = _mat(solid, {"color": s.trunk, "foliage": false, "trunk": true}, H, R)
		var near := []
		var near_lo := []  # harvempi korttilatvus kauemmas (vain kuusella)
		var far := []
		match sp:
			PINE:
				var upper := _mat(solid, {"color": Color(0.72, 0.42, 0.24), "foliage": false, "trunk": true}, H, R)
				var trunk := [B.cyl(0.13, 0.22, 5.0, 7), Vector3(0, 2.5, 0), trunk_m]
				var top := [B.cyl(0.07, 0.13, 4.6, 6), Vector3(0, 7.3, 0), upper]
				near = [trunk, top, [Foliage.pine_crown(3), Vector3.ZERO,
					_mat(card, {"leaf_tex": pine_tex, "color": s.crown, "sway": 0.05}, H, R)]]
				far = [[B.cyl(0.1, 0.2, 7.0, 4), Vector3(0, 3.5, 0), trunk_m], [_flat_sphere(1.9, 1.3, 6), Vector3(0, 8.9, 0), crown_far]]
			SPRUCE:
				var trunk := [B.cyl(0.15, 0.24, 2.2, 6), Vector3(0, 1.1, 0), trunk_m]
				var inner := _mat(solid, {"color": Color(0.1, 0.2, 0.1)}, H, R)
				near = [trunk, [Foliage.spruce_crown(5), Vector3.ZERO,
					_mat(card, {"leaf_tex": spruce_tex, "color": s.crown, "sway": 0.04}, H, R)],
					[B.cyl(0.0, 1.3, 7.6, 7), Vector3(0, 4.6, 0), inner]]
				near_lo = [trunk, [Foliage.spruce_crown(5, 2.0), Vector3.ZERO,
					_mat(card, {"leaf_tex": spruce_tex, "color": s.crown, "sway": 0.04}, H, R)],
					[B.cyl(0.0, 1.3, 7.6, 7), Vector3(0, 4.6, 0), inner]]
				far = [[B.cyl(0.0, 2.1, 8.0, 5), Vector3(0, 4.6, 0), crown_far]]
			_:
				var trunk := [B.cyl(0.11, 0.2, 6.0, 7), Vector3(0, 3.0, 0), trunk_m]
				near = [trunk, [Foliage.birch_crown(1 + sp), Vector3.ZERO,
					_mat(card, {"leaf_tex": leaf, "color": s.crown, "sway": 0.08}, H, R)]]
				far = [[B.cyl(0.08, 0.18, 4.5, 4), Vector3(0, 2.25, 0), trunk_m], [_flat_sphere(1.9, 2.2, 6), Vector3(0, 5.9, 0), crown_far]]
		var hi_end := NEAR_END if near_lo.is_empty() else NEAR_HI_END
		var levels := [{"mesh": _lod(_combine(near), 0.0, hi_end), "begin": 0.0, "end": hi_end}]
		if not near_lo.is_empty():
			levels.append({"mesh": _lod(_combine(near_lo), NEAR_HI_END, NEAR_END), "begin": NEAR_HI_END - CARD_HALF_DIAG - 10.0,
				"end": NEAR_END})
		_meshes.near.append(levels)
		_meshes.mid.append(_lod(_combine([[_levypuu(sp == SPRUCE or sp == PINE, H, R * MID_WIDTH[sp]), Vector3.ZERO, _levy_mat(sp, H, R)]]), NEAR_END, MID_END))
		_meshes.far.append(_lod(_combine(far), MID_END, FAR_END))
