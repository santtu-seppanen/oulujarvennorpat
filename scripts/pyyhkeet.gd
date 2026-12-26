extends Node3D
## Pyyhkeet naulakossa alamökin ulkoseinällä ovien välissä: jokaisella mökkiläisellä oma. E naulakolla kietoo oman pyyhkeen
## lanteille ja ripustaa sen takaisin. Puettuna (t-paita ja farkut) pyyhettä ei käytetä; pukeutuessa pyyhe palaa naulaan.
##
## Malli oikeista kylpypyyhkeistä: 70 x 140 cm froteeta (yleinen suomalainen kylpypyyhkeen koko), koristenauha
## molemmissa päissä ja ripustuslenkki pitkällä sivulla (kuten Finlayson Lino Softi). Lenkistä roikkuessa jokainen
## kankaan kohta laskeutuu kankaan matkan verran lenkistä, joten kulmat jäävät alimmiksi ja kangas laskostuu.
## Lanteilla pitkä sivu kiertää vyötärön ja noin 45 cm päällekkäin, yläreuna on kääritty rullalle ja kulma työnnetty sen
## alle, helma polvessa.

const B := preload("res://scripts/build.gd")
const Mokki := preload("res://scripts/mokki.gd")
const Lukko := preload("res://scripts/lukko.gd")
const PITUUS := 1.4
const LEVEYS := 0.7
## [kangas, raita] hahmon indeksin mukaan.
const VARIT := [[Color(0.5, 0.14, 0.13), Color(0.93, 0.9, 0.84)], [Color(0.9, 0.88, 0.82), Color(0.36, 0.33, 0.3)],
	[Color(0.16, 0.25, 0.38), Color(0.9, 0.9, 0.88)], [Color(0.72, 0.54, 0.27), Color(0.95, 0.93, 0.86)]]
const KOUKUT_V := [-2.62, -2.14, -1.66, -1.18]  # seinällä saunan ja keittiön oven avattujen ovilehtien välissä (v)
const SEINA_U := -1.9
const KORKEUS := 1.72  # koukku lattiasta
const YLTA := 1.25  # tästä matkasta yltää omaan pyyhkeeseen (m)

var game: Node3D
var _hung: Array[MeshInstance3D] = []
static var _wraps := {}  # runkotyyppi -> valmis kääreverkko


func _ready() -> void:
	var out := Vector3(-Mokki.EAST.x, 0, -Mokki.EAST.y)
	var basis_w := Basis(Vector3.UP.cross(out), Vector3.UP, out)
	var wood := Color(0.62, 0.46, 0.3)
	for i in KOUKUT_V.size():
		var w := Mokki.yw(SEINA_U, KOUKUT_V[i])
		var hook := Node3D.new()
		hook.transform = Transform3D(basis_w, Vector3(w.x, Mokki.DY + KORKEUS, w.y))
		add_child(hook)
		var steel := Color(0.12, 0.12, 0.13)
		B.mesh(hook, B.boxm(Vector3(0.5, 0.09, 0.022)), Vector3(0, 0.03, 0.02), wood.darkened(0.06 * (i % 2)))
		B.mesh(hook, B.boxm(Vector3(0.03, 0.07, 0.006)), Vector3(0, 0.03, 0.034), steel)
		B.tube(hook, Vector3(0, 0.01, 0.034), Vector3(0, -0.005, 0.07), 0.005, steel)
		B.tube(hook, Vector3(0, -0.005, 0.07), Vector3(0, 0.025, 0.088), 0.005, steel)
		B.mesh(hook, B.sphere(0.009, 8), Vector3(0, 0.027, 0.089), steel)
		var mi := MeshInstance3D.new()
		mi.mesh = hung_mesh(i)
		mi.material_override = material(i)
		mi.position = Vector3(0, 0.0, 0.06)
		hook.add_child(mi)
		_hung.append(mi)
	B.merge(self)


## Oman pyyhkeen naulan luona.
func near(p: Vector3, i: int) -> bool:
	var w := Mokki.yw(SEINA_U - 0.45, KOUKUT_V[i])
	return Mokki.wy(Vector2(p.x, p.z)).x < SEINA_U and Vector2(p.x - w.x, p.z - w.y).length() < YLTA and absf(p.y - Mokki.DY) < 0.8


func _process(_delta: float) -> void:
	for i in _hung.size():
		_hung[i].visible = not game.crew[i].towel


static func material(i: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/pyyhe.gdshader")
	m.set_shader_parameter("vari", VARIT[i][0])
	m.set_shader_parameter("raita", VARIT[i][1])
	return m


## Lenkistä roikkuva pyyhe: origo lenkissä, seinä -Z:ssa. s = matka pitkää sivua keskeltä, t = matka alas lyhyttä sivua.
static func hung_mesh(seed_i: int) -> ArrayMesh:
	var nx := 72
	var ny := 30
	var ph := seed_i * 1.7
	var pos := func(a: float, b: float) -> Vector3:
		var s := (a - 0.5) * PITUUS
		var t := b * LEVEYS
		var r := sqrt(s * s + t * t)
		var ang := atan2(s, maxf(t, 0.0001)) / (PI * 0.5)  # -1..1 kankaan suunta lenkistä: vasen reuna, keskikohta, oikea reuna
		var open := smoothstep(0.0, 0.75, r)
		var fold := sin(ang * 13.0 + ph) * 0.6 + sin(ang * 23.0 + ph * 2.1) * 0.4  # laskokset levenevät alaspäin
		var x := ang * lerpf(0.012, 0.17, open) + 0.02 * fold * open + 0.006 * sin(r * 9.0 + ph) * open
		var z := lerpf(0.012, 0.03, open) + 0.045 * open * fold + 0.03 * (1.0 - ang * ang) * open
		return Vector3(x, -0.01 - r * 0.975, maxf(z, -0.028))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in ny + 1:
		for i in nx + 1:
			var a := float(i) / nx
			var b := float(j) / ny
			st.set_uv(Vector2(a * PITUUS, b * LEVEYS))
			st.add_vertex(pos.call(a, b))
	for j in ny:
		for i in nx:
			var v := j * (nx + 1) + i
			for k: int in [v, v + 1, v + nx + 1, v + 1, v + nx + 2, v + nx + 1]:
				st.add_index(k)
	st.generate_normals()
	# Ripustuslenkki pitkän sivun keskellä.
	return st.commit()


# --- Pyyhe lanteilla ------------------------------------------------------------------------------------------

const RIVIT := 24
const KEHA := 72  # pisteitä täydellä kierroksella
const LIMITYS := 24  # päällekkäin menevät pisteet (24/72 kierrosta, n. 40 cm)
const RULLA := 0.05  # yläreunan rullan korkeus (m)


## Pyyhe hahmon i ympärille (ch = character.gd). Sama verkko käy kaikille saman rungon hahmoille.
static func wrap(ch: Node3D, i: int) -> MeshInstance3D:
	var body: MeshInstance3D = ch.body_mi
	var sk: Skeleton3D = ch.skeleton
	var kind := String(ch.get("_mpfb_kind"))
	var mesh: ArrayMesh = Lukko.hae(_wraps, kind)
	if mesh == null:
		mesh = _wrap_mesh(body, sk)
		if mesh == null:
			return null
		Lukko.aseta(_wraps, kind, mesh)
	var mi := MeshInstance3D.new()
	mi.name = "Pyyhe"
	mi.mesh = mesh
	mi.skin = body.skin
	mi.transform = body.transform
	mi.material_override = material(i)
	mi.layers = body.layers
	sk.add_child(mi)
	mi.skeleton = mi.get_path_to(sk)
	return mi


static func _wrap_mesh(body: MeshInstance3D, sk: Skeleton3D) -> ArrayMesh:
	var src := body.mesh.surface_get_arrays(0)
	if src.is_empty():
		return null
	var sv: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var sb: PackedInt32Array = src[Mesh.ARRAY_BONES]
	var sw: PackedFloat32Array = src[Mesh.ARRAY_WEIGHTS]
	var wpv := sb.size() / sv.size()
	var to_mesh := body.transform.affine_inverse()
	var y_of := func(nm: String) -> float: return (to_mesh * sk.get_bone_global_rest(sk.find_bone(nm)).origin).y
	var y_top: float = y_of.call("pelvis") + 0.11
	var y_hem: float = y_of.call("calf_l") + 0.02
	var dy := (y_top - y_hem) / (RIVIT - 1)
	# Käsien pisteet pois (skinin sidonnan nimen mukaan) ja loput riveittäin lokeroihin.
	var hand := {}
	for b in body.skin.get_bind_count():
		var nm := String(body.skin.get_bind_name(b)).to_lower()
		hand[b] = ["arm", "hand", "thumb", "index", "middle", "ring", "pinky", "clavicle"].any(func(t: String) -> bool: return nm.contains(t))
	var bins: Array = []
	for r in RIVIT:
		bins.append(PackedInt32Array())
	for k in sv.size():
		var fr := (y_top - sv[k].y) / dy
		if fr < -2.0 or fr > RIVIT + 1.0:
			continue
		var best := 0
		for w in wpv:
			if sw[k * wpv + w] > sw[k * wpv + best]:
				best = w
		if hand.get(sb[k * wpv + best], false):
			continue
		for r in range(maxi(0, floori(fr) - 1), mini(RIVIT - 1, ceili(fr) + 1) + 1):
			bins[r].append(k)
	# Vartalon kupera keha riveittäin: säde suuntaan j yhteisestä keskipisteestä.
	var cen := Vector2.ZERO
	for k in bins[RIVIT / 4]:
		cen += Vector2(sv[k].x, sv[k].z)
	cen /= maxf(1.0, bins[RIVIT / 4].size())
	var rad: Array[PackedFloat32Array] = []
	for r in RIVIT:
		var pts := PackedVector2Array()
		for k in bins[r]:
			pts.append(Vector2(sv[k].x, sv[k].z) - cen)
		var hull := Geometry2D.convex_hull(pts)
		var row := PackedFloat32Array()
		for j in KEHA:
			var d := Vector2.from_angle(TAU * j / KEHA)
			var far := 0.0
			for e in hull.size() - 1:
				var hit: Variant = Geometry2D.segment_intersects_segment(Vector2.ZERO, d * 2.0, hull[e], hull[e + 1])
				if hit != null:
					far = maxf(far, (hit as Vector2).length())
			row.append(far)
		rad.append(row)
	# Kangas riippuu: alempi rivi ei ole ylempää sisempänä, ja säde tasoitetaan kehän suunnassa.
	for r in range(1, RIVIT):
		for j in KEHA:
			rad[r][j] = maxf(rad[r][j], rad[r - 1][j] * 0.995)
	for r in RIVIT:
		var old := rad[r].duplicate()
		for j in KEHA:
			rad[r][j] = maxf(old[j], (old[(j + 1) % KEHA] + old[(j + KEHA - 1) % KEHA] + old[j]) / 3.0)
	var n := KEHA + LIMITYS + 1
	var start := roundi(KEHA * 0.18)  # kulma työnnetään rullan alle vasemman lonkan etupuolelle
	var vs := PackedVector3Array()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for r in RIVIT:
		var down := float(r) / (RIVIT - 1)
		var y := y_top - r * dy
		for i in n:
			var j := (start + i) % KEHA
			var a := TAU * j / KEHA
			var layer := smoothstep(float(KEHA) - 6.0, float(KEHA) + 2.0, float(i))  # 0 alla, 1 päällimmäinen kerros
			var fold := sin(a * 11.0 + 0.6) * 0.6 + sin(a * 19.0) * 0.4
			var off := 0.01 + 0.012 * layer + 0.006 * fold * smoothstep(0.12, 0.6, down) + 0.012 * down
			if r * dy < RULLA:  # rullalle kääritty yläreuna
				off += 0.013 * sin(PI * clampf(r * dy / RULLA, 0.0, 1.0)) + 0.002
			var end_edge := smoothstep(float(n) - 4.0, float(n) - 1.0, float(i))
			off += 0.006 * end_edge * down  # vapaa pää irtoaa hieman helmasta
			var d := Vector2.from_angle(a) * (rad[r][j] + off) + cen
			var p := Vector3(d.x, y - 0.012 * layer * down + 0.004 * fold * down, d.y)
			vs.append(p)
			uvs.append(Vector2(PITUUS * (1.0 - float(i) / (n - 1)), LEVEYS * down))
			# Luupainot neljästä lähimmästä vartalon pisteestä.
			var near: Array = []
			for k in bins[r]:
				var dd := sv[k].distance_squared_to(p)
				if near.size() < 4:
					near.append([dd, k])
					near.sort()
				elif dd < near[3][0]:
					near[3] = [dd, k]
					near.sort()
			var acc := {}
			for nb: Array in near:
				var wv := 1.0 / (sqrt(nb[0]) + 0.02)
				for w in wpv:
					var sww := sw[nb[1] * wpv + w]
					if sww > 0.0:
						var bi := sb[nb[1] * wpv + w]
						acc[bi] = float(acc.get(bi, 0.0)) + sww * wv
			var keys := acc.keys()
			keys.sort_custom(func(x: int, z: int) -> bool: return acc[x] > acc[z])
			var tot := 0.0
			for w in mini(wpv, keys.size()):
				tot += acc[keys[w]]
			for w in wpv:
				bones.append(keys[w] if w < keys.size() else 0)
				weights.append(acc[keys[w]] / tot if w < keys.size() else 0.0)
	var idx := PackedInt32Array()
	for r in RIVIT - 1:
		for i in n - 1:
			var v := r * n + i
			idx.append_array([v, v + 1, v + n, v + 1, v + n + 1, v + n])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_NORMAL] = _normals(vs, idx)
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	arr[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if wpv == 8 else 0)
	return out


static func _normals(vs: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(vs.size())
	for t in range(0, idx.size(), 3):
		var a := vs[idx[t]]
		var fn := (vs[idx[t + 2]] - a).cross(vs[idx[t + 1]] - a)
		for k in 3:
			out[idx[t + k]] += fn
	for i in out.size():
		out[i] = out[i].normalized()
	return out
