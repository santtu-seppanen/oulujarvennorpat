extends RefCounted
## Sänkiparta MPFB-hahmon iholle (shaders/mpfb_skin.gdshader beard_mask): tiheysmaski ihon UV-avaruuteen lepoasennon
## verkosta kuten Mpfb.hair_mask. Maamerkit päälaesta mitattuna (m_norm ja m_heavy, tools/testit/_profiili.gd 22.12.):
## nenänpää 0,15 m, suu 0,183, leuan kärki 0,22 ja leuan alareuna 0,24 päälaen alapuolella; kasvot +Z.
## Parta peittää leuan, posket poskipäiden alapuolelta (raja nousee korvaa kohti pulisongeiksi), viikset ja kurkun
## leuan alla; huulet jäävät paljaiksi.
const Lukko := preload("res://scripts/lukko.gd")
const Mpfb := preload("res://scripts/mpfb_rig.gd")

const MOUTH := 0.183  # suun keskiviiva päälaesta
const LIP_H := 0.014  # huulten puolikorkeus (viiksistä leukakuoppaan)
const LIP_W := 0.027  # suupielet
const CHEEK_FRONT := 0.172  # posken yläraja suupielen kohdalla (päälaesta)
const CHEEK_EAR := 0.118  # ja pulisongin yläpää korvan edessä
const EAR_Z := 0.035  # korvan etureuna (z); sen takana ei partaa
const THROAT := 0.27  # kurkun alaraja (päälaesta)

static var _masks := {}


static func mask(kind: String, mi: MeshInstance3D) -> ImageTexture:
	if Lukko.on(_masks, kind):
		return Lukko.hae(_masks, kind)
	var valmis := Mpfb.cached_texture(kind, "parta")
	if valmis != null:
		Lukko.aseta(_masks, kind, valmis)
		return valmis
	var a: Array = mi.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var top := -INF
	for v in vs:
		top = maxf(top, v.y)
	var dens := PackedFloat32Array()
	dens.resize(vs.size())
	for i in vs.size():
		dens[i] = density(top - vs[i].y, vs[i], ns[i])
	var size := 512
	var img := Image.create(size, size, false, Image.FORMAT_L8)
	for t in range(0, idx.size(), 3):
		var i0 := idx[t]
		var i1 := idx[t + 1]
		var i2 := idx[t + 2]
		if dens[i0] + dens[i1] + dens[i2] <= 0.0:
			continue
		var p0 := uvs[i0] * size
		var p1 := uvs[i1] * size
		var p2 := uvs[i2] * size
		var area := (p1 - p0).cross(p2 - p0)
		if absf(area) < 1e-6:
			continue
		var x0 := maxi(int(floor(minf(p0.x, minf(p1.x, p2.x)))) - 1, 0)
		var x1 := mini(int(ceil(maxf(p0.x, maxf(p1.x, p2.x)))) + 1, size - 1)
		var y0 := maxi(int(floor(minf(p0.y, minf(p1.y, p2.y)))) - 1, 0)
		var y1 := mini(int(ceil(maxf(p0.y, maxf(p1.y, p2.y)))) + 1, size - 1)
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var q := Vector2(x + 0.5, y + 0.5)
				var b0 := (p1 - q).cross(p2 - q) / area
				var b1 := (p2 - q).cross(p0 - q) / area
				var b2 := 1.0 - b0 - b1
				if b0 < -0.08 or b1 < -0.08 or b2 < -0.08:
					continue
				var d := dens[i0] * b0 + dens[i1] * b1 + dens[i2] * b2
				if d > img.get_pixel(x, y).r:
					img.set_pixel(x, y, Color(d, d, d))
	var tex := ImageTexture.create_from_image(img)
	Mpfb.store_texture(kind, "parta", tex)
	Lukko.aseta(_masks, kind, tex)
	return tex


## Parran tiheys 0..1 pisteelle p (verkon avaruus), dy = etäisyys päälaesta, n = normaali.
static func density(dy: float, p: Vector3, n: Vector3) -> float:
	if dy < 0.1 or dy > THROAT + 0.02 or p.z < EAR_Z - 0.02:
		return 0.0
	var ax := absf(p.x)
	# Posken yläraja kulkee suupielestä korvan eteen (pulisonki); z kertoo, kuinka edessä ollaan.
	var k := smoothstep(0.13, EAR_Z + 0.01, p.z)
	var cheek_top := lerpf(CHEEK_FRONT, CHEEK_EAR, k)
	var d := smoothstep(cheek_top - 0.006, cheek_top + 0.008, dy)
	d *= smoothstep(EAR_Z - 0.015, EAR_Z + 0.01, p.z)  # ei korvan taakse niskaan
	# Leukalinja (leuan kärjessä 0,24, leuan kulmassa korvan alla 0,2): sen alla vain kurkku keskellä, ei kaulan kylkiä.
	var jaw := lerpf(0.24, 0.2, k)
	d *= 1.0 - smoothstep(jaw, jaw + 0.012, dy) * smoothstep(0.022, 0.042, ax)
	# Leuan kulman takana (korvan alla) leukalinja kääntyy ylös: kaulan kylkeen ei jää sänkeä.
	d *= 1.0 - smoothstep(jaw - 0.02, jaw, dy) * smoothstep(0.1, 0.06, p.z) * smoothstep(0.03, 0.05, ax)
	# Kurkku: leuan alla, harvenee alaspäin; sivuilla ja takana ei.
	d *= smoothstep(THROAT + 0.01, THROAT - 0.02, dy)
	if dy > 0.24:
		d *= smoothstep(0.05, 0.025, ax) * smoothstep(-0.3, 0.2, n.z + 0.4)
	# Viikset: nenän alta ylähuuleen.
	var must := smoothstep(0.158, 0.165, dy) * smoothstep(MOUTH - LIP_H + 0.002, MOUTH - LIP_H - 0.004, dy) \
		* smoothstep(0.034, 0.026, ax) * smoothstep(0.12, 0.14, p.z)
	d = maxf(d, must)
	# Huulet paljaiksi (suun ympärys ellipsinä), leukakuopassa parta jatkuu.
	var lip := Vector2(ax / LIP_W, (dy - MOUTH) / LIP_H).length()
	if p.z > 0.12:
		d *= smoothstep(0.85, 1.15, lip)
	return clampf(d, 0.0, 1.0)
