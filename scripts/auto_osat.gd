extends RefCounted
## Autojen yhteiset osat (docs/muoto.md "Autojen yhteiset osat"): umpiovalot, valolasit, ikkunalasi, peilit, pyörät ja pyöränaukot.
## vehicles.gd, linja_auto.gd ja kirjastoauto.gd kokoavat autot näistä. Osat ovat MeshInstance3D-solmuja, jotka
## vehicles.gd _merge_parts yhdistää yhdeksi verkoksi, joten joka osassa on indeksit ja UV:t.
## Akselit: auton nokka -Z, oikea +X. Pyörän akseli on X.

const Lukko := preload("res://scripts/lukko.gd")
const B := preload("res://scripts/build.gd")
const Verkot := preload("res://scripts/verkot.gd")
const UMPIO := preload("res://shaders/auto_umpio.gdshader")
const VALOLASI := preload("res://shaders/auto_valolasi.gdshader")
const LASI := preload("res://shaders/auto_lasi.gdshader")
const MAALI := preload("res://shaders/auto_maali.gdshader")

const PUNAINEN := Color(0.62, 0.012, 0.03)
const ORANSSI := Color(0.93, 0.46, 0.03)  # meripihka
const KIRKAS := Color(0.86, 0.87, 0.85)

static var _mats := {}


static func _varjostin(avain: String, s: Shader, arvot: Dictionary) -> ShaderMaterial:
	if not Lukko.on(_mats, avain):
		var m := ShaderMaterial.new()
		m.shader = s
		for k: String in arvot:
			m.set_shader_parameter(k, arvot[k])
		Lukko.aseta(_mats, avain, m)
	return Lukko.hae(_mats, avain)


static func _vakio(avain: String, vari: Color, metalli: float, karheus: float, kiilto := 0.5) -> StandardMaterial3D:
	if not Lukko.on(_mats, avain):
		var m := StandardMaterial3D.new()
		m.albedo_color = vari
		m.metallic = metalli
		m.roughness = karheus
		m.metallic_specular = kiilto
		Lukko.aseta(_mats, avain, m)
	return Lukko.hae(_mats, avain)


## Auton kunto: [lika, ruoste, kulunut] 0–1. Mallin iän mukaan: taksi ja poliisi pestään, Lada ja Pony ruostuvat, Santun ja Pentin autot ovat
## vanhoja. Muiden autojen lika vaihtelee värin mukaan, joten samanväriset jakavat yhä verkon.
const KUNTO := {
	"saab": [0.45, 0.0, 0.15], "poliisi": [0.22, 0.0, 0.0], "lada": [0.6, 0.45, 0.5], "volvo": [0.5, 0.15, 0.25], "civic": [0.35, 0.0, 0.1],
	"taxi": [0.2, 0.0, 0.0], "horizon": [0.6, 0.5, 0.6], "pony": [0.65, 0.5, 0.5], "hiace": [0.6, 0.3, 0.3], "pentti": [0.8, 0.55, 0.6],
	"auto": [0.4, 0.0, 0.1], "rekka": [0.55, 0.0, 0.1], "bussi": [0.45, 0.0, 0.15], "kirjastoauto": [0.45, 0.12, 0.3],
	"traktori": [0.75, 0.4, 0.6], "kuormain": [0.0, 0.1, 0.6],
}


## Auton maalipinta: väri, mallin kunto (KUNTO), akselien z ja pyörän säde kuran ja ruosteen paikaksi.
static func maali(vari: Color, malli: String, akseli_z: float, sade: float, taka := INF) -> ShaderMaterial:
	var k: Array = KUNTO[malli]
	var arpa := fmod(vari.r * 7.13 + vari.g * 3.71 + vari.b * 5.37, 1.0)  # sama väri = sama kunto
	var lika: float = clampf(k[0] * (0.7 + 0.6 * arpa), 0.0, 1.0)
	var taka_z := taka if taka != INF else -akseli_z  # henkilöauton origo on akselien puolivälissä
	return _varjostin("maali%s%s%s" % [malli, vari.to_html(), akseli_z], MAALI, {"vari": vari, "lika": lika, "ruoste": k[1] * (0.6 + 0.6 * arpa) if k[1] > 0.0 else 0.0,
		"kulunut": k[2], "akselit": Vector2(taka_z, akseli_z), "sade": sade})


## Korin osat, jotka likaantuvat maalin mukana (vehicles.gd _mat avain): puskurit, listat, peilikuoret ja säleiköt. Sisustan osat eivät.
const LIKAANTUVAT := ["plastic", "chrome", "ponykromi", "saabraita", "saabsale", "ladapuskuri", "civicpuskuri2", "horizonpuskuri", "hiaceharmaa",
	"mb_rima", "mb_uurre", "rekkarunko", "rekka_alu", "pakoputki"]
const PYORAN_LIKA := 0.55


## Yhdistetyn verkon materiaalit likaisina, samassa järjestyksessä: kori saa lian maalistaan (KUNTO), joten ikkunat, puskurit ja listat ovat
## yhtä likaisia kuin pelti. pyora = (vanteen säde, leveyden puolikas): pyörä, jonka vanteeseen ja renkaaseen kertyy jarrupölyä.
static func likaiset(mats: Array, pyora := Vector2.ZERO) -> Array:
	var maali_m: ShaderMaterial = null
	for m: Material in mats:
		if m is ShaderMaterial and (m as ShaderMaterial).shader == MAALI and maali_m == null:
			maali_m = m
	if pyora == Vector2.ZERO and maali_m == null:
		return mats
	var arvot := {"lika": PYORAN_LIKA, "sade": pyora.x, "puolilev": pyora.y, "pyora": 1.0}
	if pyora == Vector2.ZERO:
		arvot = {}
		for k: String in ["lika", "akselit", "sade"]:
			arvot[k] = maali_m.get_shader_parameter(k)
	var ulos := []
	for m: Material in mats:
		var s := m as StandardMaterial3D
		if m is ShaderMaterial and (m as ShaderMaterial).shader == LASI and pyora == Vector2.ZERO:
			var l := snappedf(arvot.lika, 0.05)
			ulos.append(_varjostin("lasi%.2f" % l, LASI, {"lika": l}))
		elif s != null and s.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not s.emission_enabled and s.albedo_texture == null \
				and (pyora != Vector2.ZERO or s.resource_name in LIKAANTUVAT):
			var a := arvot.duplicate()
			a.merge({"vari": s.albedo_color, "lakka": 0.0, "metalli": s.metallic, "karheus": s.roughness})
			ulos.append(_varjostin("likainen%d/%s" % [s.get_instance_id(), str(arvot)], MAALI, a))
		else:
			ulos.append(m)
	return ulos


## Ikkunalasi: sisusta näkyy läpi, viistosta taivas heijastuu. Puhdas: likaiset() vaihtaa tilalle auton kunnon mukaisen.
static func lasi() -> ShaderMaterial:
	return _varjostin("lasi", LASI, {})


## Vilkun, takavalon tai peruutusvalon muovilasi.
static func valolasi(vari: Color) -> ShaderMaterial:
	return _varjostin("valolasi" + vari.to_html(), VALOLASI, {"vari": vari})


## Peilin lasi (heijastaa taivasta).
static func peili() -> StandardMaterial3D:
	return _vakio("peili", Color(0.78, 0.8, 0.82), 1.0, 0.04)


## Pyöränaukon sisäpinta ja rungon alapuoli: musta, ei kiiltoa.
static func alusta() -> StandardMaterial3D:
	return _vakio("alusta", Color(0.025, 0.024, 0.023), 0.0, 1.0, 0.1)


static func _osa(parent: Node3D, m: Mesh, mat: Material, xf := Transform3D.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.transform = xf
	parent.add_child(mi)
	return mi


# --- Valot ---

## Umpiovalo: kupera lasi (kohouma metreinä) kohdassa kesk, etupinta -Z:n suuntaan kierron rot jälkeen. koko = leveys ja korkeus;
## pyorea = halkaisija koko.x. Heijastinkuppi, polttimo ja tiiviste tulevat varjostimesta.
static func umpio(parent: Node3D, kesk: Vector3, koko: Vector2, rot := Vector3.ZERO, pyorea := false, kohouma := 0.012) -> MeshInstance3D:
	var h := koko / 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 8
	var ny := 6 if not pyorea else 5
	var uv2 := Vector2(h.x, h.y if not pyorea else -h.x)
	var lisaa := func(p: Vector2, kupu: float, kallistus: Vector2) -> void:
		# Katsottuna edestä (-Z:n puolelta) x kasvaa vasemmalle; tangentti +X ja binormaali +Y.
		st.set_normal(Vector3(kallistus.x, kallistus.y, -1.0).normalized())
		st.set_tangent(Plane(1.0, 0.0, 0.0, -1.0))
		st.set_uv(p)
		st.set_uv2(uv2)
		st.add_vertex(Vector3(p.x, p.y, -kupu))
	if pyorea:
		var n := 24
		for i in range(0, ny + 1):
			var r := h.x * i / ny
			for k in n + 1:
				var a := TAU * k / n
				var e := Vector2(cos(a), sin(a))
				lisaa.call(e * r, kohouma * (1.0 - pow(float(i) / ny, 2.0)), e * (2.0 * kohouma * r / (h.x * h.x)))
		for i in ny:
			for k in n:
				var a := i * (n + 1) + k
				_nelio(st, a, a + n + 1, a + 1, a + n + 2)  # säde ensin, kulma sitten: etupinta -Z:aan
	else:
		for j in ny + 1:
			for i in nx + 1:
				var u := Vector2(2.0 * i / nx - 1.0, 2.0 * j / ny - 1.0)
				var kupu := kohouma * (1.0 - pow(absf(u.x), 4.0)) * (1.0 - pow(absf(u.y), 4.0))
				lisaa.call(u * h, kupu, u * 0.12)
		for j in ny:
			for i in nx:
				var a := j * (nx + 1) + i
				_nelio(st, a, a + 1, a + nx + 1, a + nx + 2)
	return _osa(parent, Verkot.valmis(st), _varjostin("umpio", UMPIO, {}), Transform3D(Basis.from_euler(rot), kesk))


## Ruudun kaksi kolmiota, etupinta -Z:aan, kun x kasvaa a -> b ja y kasvaa a -> c.
static func _nelio(st: SurfaceTool, a: int, b: int, c: int, d: int) -> void:
	for i: int in [a, b, d, a, d, c]:
		st.add_index(i)


## Suorakaiteen kehys neljästä viistetystä listasta valon tai kilven ympäri: aukko = sisämitta, lev = listan leveys, syv = syvyys.
static func kehys(parent: Node3D, kesk: Vector3, aukko: Vector2, lev: float, syv: float, mat: Material, rot := Vector3.ZERO) -> void:
	var xf := Transform3D(Basis.from_euler(rot), kesk)
	for s: float in [-1.0, 1.0]:
		_osa(parent, B.boxm(Vector3(aukko.x + lev * 2.0, lev, syv)), mat, xf * Transform3D(Basis(), Vector3(0, s * (aukko.y + lev) / 2.0, 0)))
		_osa(parent, B.boxm(Vector3(lev, aukko.y, syv)), mat, xf * Transform3D(Basis(), Vector3(s * (aukko.x + lev) / 2.0, 0, 0)))


## Rengas pystytasossa (XY): pyöreän valon kromireunus tai merkin kehä. r = keskisäde, paksu = langan paksuus.
static func rengaslista(parent: Node3D, kesk: Vector3, r: float, paksu: float, mat: Material) -> void:
	var m := TorusMesh.new()
	m.inner_radius = r - paksu / 2.0
	m.outer_radius = r + paksu / 2.0
	m.rings = 28
	m.ring_segments = 6
	_osa(parent, m, mat, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), kesk))


## Kolmisakarainen tähti kehässä pystytasossa (XY).
static func tahti(parent: Node3D, kesk: Vector3, r: float, mat: Material) -> void:
	rengaslista(parent, kesk, r, r * 0.16, mat)
	for k in 3:
		var a := TAU * k / 3.0
		var suunta := Vector3(-sin(a), cos(a), 0.0)
		_osa(parent, B.cyl(r * 0.03, r * 0.15, r * 0.95, 6), mat, Transform3D(Basis(Vector3.BACK, a), kesk + suunta * r * 0.47))


## Kehys kahden monikulmion (x, y; yhtä monta pistettä vastapäivään) välissä, etupinta -Z:aan tasossa z ja syvyys syv: maskin kuori.
static func kehyslevy(parent: Node3D, ulko: PackedVector2Array, sisa: PackedVector2Array, z: float, syv: float, mat: Material,
		xf := Transform3D.IDENTITY) -> void:
	const V := 0.007
	var n := ulko.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var kesk := Vector2.ZERO
	for p in sisa:
		kesk += p / n
	var nelio := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ulos: Vector3) -> void:
		var nr := (b - a).cross(c - a).normalized()
		if nr.dot(ulos) < 0.0:
			nr = -nr
		for t: Array in [[a, b, c], [a, c, d]]:
			if (t[1] - t[0]).cross(t[2] - t[0]).dot(nr) > 0.0:
				t = [t[0], t[2], t[1]]
			for p: Vector3 in t:
				st.set_normal(nr)
				st.set_uv(Vector2(p.x + p.z, p.y))
				st.add_vertex(p)
	for i in n:
		var j := (i + 1) % n
		var os := (ulko[i] + ulko[j]) / 2.0 - kesk
		var e := (ulko[j] - ulko[i]).normalized()
		var uo := Vector2(e.y, -e.x) * signf(Vector2(e.y, -e.x).dot(os))
		var ua := ulko[i].move_toward(kesk, V)
		var ub := ulko[j].move_toward(kesk, V)
		var sa := sisa[i].move_toward(kesk, -V)
		var sb := sisa[j].move_toward(kesk, -V)
		var ulos := Vector3(uo.x, uo.y, 0)
		nelio.call(Vector3(ua.x, ua.y, z), Vector3(ub.x, ub.y, z), Vector3(sb.x, sb.y, z), Vector3(sa.x, sa.y, z), Vector3.FORWARD)
		nelio.call(Vector3(ulko[i].x, ulko[i].y, z + V), Vector3(ulko[j].x, ulko[j].y, z + V), Vector3(ub.x, ub.y, z), Vector3(ua.x, ua.y, z), ulos + Vector3.FORWARD)
		nelio.call(Vector3(ulko[i].x, ulko[i].y, z + V), Vector3(ulko[j].x, ulko[j].y, z + V), Vector3(ulko[j].x, ulko[j].y, z + syv), Vector3(ulko[i].x, ulko[i].y, z + syv), ulos)
		nelio.call(Vector3(sisa[i].x, sisa[i].y, z + V), Vector3(sisa[j].x, sisa[j].y, z + V), Vector3(sb.x, sb.y, z), Vector3(sa.x, sa.y, z), -ulos + Vector3.FORWARD)
		nelio.call(Vector3(sisa[i].x, sisa[i].y, z + V), Vector3(sisa[j].x, sisa[j].y, z + V), Vector3(sisa[j].x, sisa[j].y, z + syv), Vector3(sisa[i].x, sisa[i].y, z + syv), -ulos)
	st.index()
	st.generate_tangents()
	_osa(parent, Verkot.valmis(st), mat, xf)


# --- Pyöränaukot ---

## Lisää sivuprofiilin (z, y) vaakasuoraan alareunaan pyöränaukot: kaari säteellä r akselin (wz, y) ympäri. Palauttaa profiilin, ja jos
## sateet (vehicles.gd _round: säde per reuna) on annettu, täydentää sen paikallaan aukkojen reunoille säteellä kaari_sade.
static func aukot(pts: PackedVector2Array, wzs: Array, r: float, y: float, sateet: Array = [], kaari_sade := 0.012) -> PackedVector2Array:
	const N := 14
	var out := PackedVector2Array()
	var uudet: Array = []
	var alin := INF
	for p in pts:
		alin = minf(alin, p.y)
	for i in pts.size():
		out.append(pts[i])
		var q := pts[(i + 1) % pts.size()]
		var sade: float = sateet[i] if i < sateet.size() else 0.0
		uudet.append(sade)
		if absf(pts[i].y - alin) > 0.002 or absf(q.y - alin) > 0.002:
			continue
		var suunta := signf(q.x - pts[i].x)
		var jarj := wzs.duplicate()
		jarj.sort()
		if suunta < 0.0:
			jarj.reverse()
		var a0 := asin(clampf((y - alin) / r, -0.95, 1.0))
		for wz: float in jarj:
			for k in N + 1:
				var a := lerpf(PI + a0, -a0, float(k) / N) if suunta > 0.0 else lerpf(-a0, PI + a0, float(k) / N)
				out.append(Vector2(wz + cos(a) * r, alin if k == 0 or k == N else y + sin(a) * r))
				uudet.append(kaari_sade if k < N else sade)
	if not sateet.is_empty():
		sateet.clear()
		sateet.append_array(uudet)
	return out


## Pyöränaukon musta sisäpinta kyljessä sx: katto akselin (wz, y) ympäri ja sisäseinä syvyydellä syv kyljestä (side) sisään.
static func kotelo(parent: Node3D, sx: float, side: float, alin: float, wz: float, r: float, y: float, syv := 0.32) -> void:
	const N := 14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a0 := asin(clampf((y - alin) / r, -0.95, 1.0))
	var rr := r - 0.006
	var x0 := sx * (side - 0.004)
	var x1 := sx * (side - syv)
	for k in N + 1:
		var a := lerpf(-a0, PI + a0, float(k) / N)
		for x: float in [x0, x1]:
			st.set_normal(Vector3(0, -sin(a), -cos(a)))
			st.set_uv(Vector2(x, a))
			st.set_tangent(Plane(1, 0, 0, 1))
			st.add_vertex(Vector3(x, y + sin(a) * rr, wz + cos(a) * rr))
	for k in N:
		var i := k * 2
		var kierto: Array = [i, i + 1, i + 3, i, i + 3, i + 2] if sx > 0.0 else [i, i + 3, i + 1, i, i + 2, i + 3]
		for j: int in kierto:
			st.add_index(j)
	var pohja := (N + 1) * 2
	for k in N + 1:
		var a := lerpf(-a0, PI + a0, float(k) / N)
		st.set_normal(Vector3(sx, 0, 0))
		st.set_uv(Vector2(cos(a), sin(a)))
		st.set_tangent(Plane(0, 0, 1, 1))
		st.add_vertex(Vector3(x1, y + sin(a) * rr, wz + cos(a) * rr))
	for k in range(1, N):
		var kierto: Array = [pohja, pohja + k, pohja + k + 1] if sx > 0.0 else [pohja, pohja + k + 1, pohja + k]
		for j: int in kierto:
			st.add_index(j)
	_osa(parent, Verkot.valmis(st), alusta())


## Raita kyljen (x = sx * side) pinnalla z0..z1, y0..y1: katkeaa pyöränkaarien (akselit z, säde r, keskikorkeus yk) kohdalla
## kaaren mukaan pyöristettyyn päähän.
static func raita(parent: Node3D, sx: float, side: float, z0: float, z1: float, y0: float, y1: float, akselit: Array, r: float, yk: float,
		mat: Material) -> void:
	const N := 6
	var alku := z0
	var alku_kaari := INF
	var valit: Array = []
	for az: float in akselit:
		if az > z0 and az < z1 and y0 < yk + r:
			valit.append([alku, alku_kaari, az, az])
			alku = az
			alku_kaari = az
	valit.append([alku, alku_kaari, z1, INF])
	for v: Array in valit:
		var pts := PackedVector2Array()
		for k in N + 1:  # etupää alhaalta ylös
			var y := lerpf(y0, y1, float(k) / N)
			pts.append(Vector2(v[0] if v[1] == INF else v[1] + sqrt(maxf(r * r - (y - yk) * (y - yk), 0.0)), y))
		for k in N + 1:  # takapää ylhäältä alas
			var y := lerpf(y1, y0, float(k) / N)
			pts.append(Vector2(v[2] if v[3] == INF else v[3] - sqrt(maxf(r * r - (y - yk) * (y - yk), 0.0)), y))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var x := sx * (side + 0.006)
		# Päissä tiheä jako: kulman pyöristys (auto_muoto.gd) kaareutuu samalla tavalla kuin kori, eikä kori puhkaise raitaa.
		var pit := absf(float(v[2]) - float(v[0]))
		var jako: Array[float] = [0.0, 1.0]
		for k in range(1, 11):
			if v[1] == INF and k * 0.07 < pit * 0.5:
				jako.append(k * 0.07 / pit)
			if v[3] == INF and k * 0.07 < pit * 0.5:
				jako.append(1.0 - k * 0.07 / pit)
		jako.sort()
		for k in N:
			for h in jako.size() - 1:
				var a := pts[k].lerp(pts[2 * N + 1 - k], jako[h])
				var b := pts[k + 1].lerp(pts[2 * N - k], jako[h])
				var c := pts[k].lerp(pts[2 * N + 1 - k], jako[h + 1])
				var d := pts[k + 1].lerp(pts[2 * N - k], jako[h + 1])
				for q: Vector2 in ([a, d, b, a, c, d] if sx > 0.0 else [a, b, d, a, d, c]):
					st.set_normal(Vector3(sx, 0, 0))
					st.set_uv(q)
					st.set_tangent(Plane(0, 0, 1, 1))
					st.add_vertex(Vector3(x, q.y, q.x))
		st.index()  # yhdistettäessä kaikilla saman materiaalin osilla on oltava indeksit, muuten raita katoaa
		_osa(parent, Verkot.valmis(st), mat)


## Kaareva pelti (lokasuoja) akselin (y, z) ympäri kulmasta a0 kulmaan a1 (0 = +Z, PI/2 = ylös): keskikohta x, leveys lev, ulkosäde r.
static func kaaripelti(parent: Node3D, x: float, lev: float, r: float, paksu: float, y: float, z: float, a0: float, a1: float, mat: Material) -> void:
	const N := 24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var piste := func(k: int, sivu: float, sade: float) -> Vector3:
		var a := lerpf(a0, a1, float(k) / N)
		return Vector3(x + sivu * lev / 2.0, y + sin(a) * sade, z + cos(a) * sade)
	var nelio := func(p: Array, n: Array) -> void:  # p ja n: neljä kulmaa kehän järjestyksessä
		var kierto := [0, 1, 2, 0, 2, 3] if (p[1] - p[0]).cross(p[2] - p[0]).dot(n[0]) < 0.0 else [0, 2, 1, 0, 3, 2]
		for i: int in kierto:
			st.set_normal(n[i])
			st.set_uv(Vector2(p[i].x, p[i].z))
			st.add_vertex(p[i])
	for k in N:
		var n0: Vector3 = (piste.call(k, 0.0, 1.0) - Vector3(x, y, z)).normalized()
		var n1: Vector3 = (piste.call(k + 1, 0.0, 1.0) - Vector3(x, y, z)).normalized()
		for sade: Array in [[r, 1.0], [r - paksu, -1.0]]:
			nelio.call([piste.call(k, -1.0, sade[0]), piste.call(k, 1.0, sade[0]), piste.call(k + 1, 1.0, sade[0]), piste.call(k + 1, -1.0, sade[0])],
				[n0 * sade[1], n0 * sade[1], n1 * sade[1], n1 * sade[1]])
		for sivu: float in [-1.0, 1.0]:
			var n := Vector3(sivu, 0, 0)
			nelio.call([piste.call(k, sivu, r), piste.call(k, sivu, r - paksu), piste.call(k + 1, sivu, r - paksu), piste.call(k + 1, sivu, r)], [n, n, n, n])
	for paa: Array in [[0, a0 - PI / 2.0], [N, a1 + PI / 2.0]]:
		var n := Vector3(0, sin(paa[1]), cos(paa[1]))
		nelio.call([piste.call(paa[0], -1.0, r), piste.call(paa[0], 1.0, r), piste.call(paa[0], 1.0, r - paksu), piste.call(paa[0], -1.0, r - paksu)], [n, n, n, n])
	st.index()
	st.generate_tangents()
	_osa(parent, Verkot.valmis(st), mat)


# --- Pyörät ---

## Pyörähdyspinta X-akselin ympäri: prof = (säde, x) sisältä ulos tai ulkoa sisään; normaalit profiilin kulmista, terävä jos kulma > 40°.
static func sorvi(parent: Node3D, prof: PackedVector2Array, n: int, mat: Material, sx := 1.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var norm: Array[Vector2] = []
	for i in prof.size() - 1:
		var e := (prof[i + 1] - prof[i]).normalized()
		norm.append(Vector2(e.y, -e.x))
	var alku := 0
	for i in prof.size() - 1:
		var na := norm[i]
		var nb := norm[i]
		if i > 0 and norm[i].dot(norm[i - 1]) > 0.766:
			na = (norm[i] + norm[i - 1]).normalized()
		if i < norm.size() - 1 and norm[i].dot(norm[i + 1]) > 0.766:
			nb = (norm[i] + norm[i + 1]).normalized()
		for k in n + 1:
			var a := TAU * k / n
			var e3 := Vector3(0, cos(a), sin(a))
			for v: Array in [[prof[i], na], [prof[i + 1], nb]]:
				var p: Vector2 = v[0]
				var nn: Vector2 = v[1]
				st.set_normal((e3 * nn.x + Vector3(sx * nn.y, 0, 0)).normalized())
				st.set_tangent(Plane(0, -sin(a), cos(a), 1))
				st.set_uv(Vector2(a, p.x))
				st.add_vertex(e3 * p.x + Vector3(sx * p.y, 0, 0))
		for k in n:
			var j := alku + k * 2
			# Etupinta normaalin puolelle: profiili (r, x) ja kulma kasvavat; peilattaessa kierto kääntyy.
			var kierto: Array = [j, j + 1, j + 3, j, j + 3, j + 2] if sx > 0.0 else [j, j + 3, j + 1, j, j + 2, j + 3]
			for q: int in kierto:
				st.add_index(q)
		alku += (n + 1) * 2
	return _osa(parent, Verkot.valmis(st), mat)


## Profiilin korkeus x säteellä r (prof: säde pienenee ulkoa sisään).
static func _korkeus(prof: PackedVector2Array, r: float) -> float:
	for i in prof.size() - 1:
		if r <= prof[i].x and r >= prof[i + 1].x:
			return lerpf(prof[i].y, prof[i + 1].y, (prof[i].x - r) / maxf(1e-6, prof[i].x - prof[i + 1].x))
	return prof[-1].y


## Vanteen reikävyöhyke: rengas ra (ulko) … rb (sisä), jossa n reikää. Reikä on superellipsi: puolikorkeus hr säteen suuntaan ja
## puolileveys ha kehällä (metreinä), e = muoto (2 = ellipsi, 4 = pyöristetty suorakaide), vino = kallistus rad. Reiän reuna on
## pyöristetty sisään ja seinä jatkuu syv verran sisään: takana näkyy jarrurumpu.
static func reikarengas(parent: Node3D, sx: float, prof: PackedVector2Array, ra: float, rb: float, n: int, hr: float, ha: float, e: float,
		syv: float, mat: Material, vino := 0.0) -> void:
	const M := 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rk := (ra + rb) / 2.0
	var sekt := PI / n
	var laske := func(c: float, a: float, r: float, x: float, nr: Vector3) -> void:
		var kul := c + a
		var er := Vector3(0, cos(kul), sin(kul))
		var et := Vector3(0, -sin(kul), cos(kul))
		st.set_normal((er * nr.x + et * nr.y + Vector3(sx * nr.z, 0, 0)).normalized())
		st.set_tangent(Plane(et, 1))
		st.set_uv(Vector2(kul, r))
		st.add_vertex(er * r + Vector3(sx * x, 0, 0))
	for h in n:
		var c := TAU * (h + 0.5) / n
		var alku := h * (M + 1) * 5
		for k in M + 1:
			var t := TAU * k / M
			var ct := cos(t)
			var stt := sin(t)
			# Sektorin raja samassa suunnassa (a = kehä, r = säde).
			var sa := sekt * rk
			var sr := (ra - rb) / 2.0
			var kerroin := minf(sa / maxf(1e-6, absf(ct)), sr / maxf(1e-6, absf(stt)))
			# Sektorin kulmat mukaan: lähin kulmasuunta naksautetaan kulmaan, jotta vyöhyke täyttyy.
			var raja := Vector2(ct, stt) * kerroin
			var kulma := atan2(sr, sa)
			for q: float in [kulma, PI - kulma, PI + kulma, TAU - kulma]:
				if absf(t - q) < PI / M:
					raja = Vector2(signf(cos(q)) * sa, signf(sin(q)) * sr)
			var se := pow(pow(absf(ct), e) + pow(absf(stt), e), -1.0 / e)
			var reika := Vector2(ct * se * ha, stt * se * hr).rotated(vino)
			var ulos := Vector2(ct / ha, stt / hr).normalized().rotated(vino)  # reiän reunan normaali (kehä, säde)
			var rr := rk + raja.y
			var a_raja := raja.x / rk
			var kalt := (_korkeus(prof, rr - 0.002) - _korkeus(prof, minf(rr + 0.002, ra))) / 0.004
			laske.call(c, a_raja, rr, _korkeus(prof, clampf(rr, rb, ra)), Vector3(kalt, 0, 1))
			var r1 := rk + reika.y * 1.12
			laske.call(c, reika.x * 1.12 / rk, r1, _korkeus(prof, clampf(r1, rb, ra)), Vector3(kalt * 0.5, 0, 1))
			var r2 := rk + reika.y
			var x2 := _korkeus(prof, clampf(r2, rb, ra)) - 0.003
			laske.call(c, reika.x / rk, r2, x2, Vector3(-ulos.y, -ulos.x, 0.7))
			laske.call(c, reika.x / rk, r2, x2, Vector3(-ulos.y, -ulos.x, 0.0))
			laske.call(c, reika.x * 0.97 / rk, rk + reika.y * 0.97, x2 - syv, Vector3(-ulos.y, -ulos.x, 0.0))
		for rivi: int in [0, 1, 3]:
			for k in M:
				var i0 := alku + k * 5 + rivi
				var i1 := i0 + 5
				# (kehä, säde) on X-akselilta katsottuna oikeakätinen, kun sx > 0.
				var kierto: Array = [i0, i0 + 1, i1 + 1, i0, i1 + 1, i1] if sx < 0.0 else [i0, i1 + 1, i0 + 1, i0, i1, i1 + 1]
				for q: int in kierto:
					st.add_index(q)
	_osa(parent, Verkot.valmis(st), mat)


## Rengas: kylki, olkapää ja kolme kulutuspinnan uraa. r = säde, w = leveys, rv = vanteen säde.
static func rengas(parent: Node3D, r: float, w: float, rv: float, n := 24) -> void:
	var h := w / 2.0
	var k := r - rv  # kyljen korkeus
	var puoli := PackedVector2Array([Vector2(rv * 0.985, h * 0.72), Vector2(rv + k * 0.10, h * 0.93), Vector2(rv + k * 0.16, h * 0.90),
		Vector2(rv + k * 0.45, h * 1.0), Vector2(rv + k * 0.72, h * 0.965), Vector2(rv + k * 0.92, h * 0.85), Vector2(r * 0.995, h * 0.74)])
	var prof := PackedVector2Array()
	for p in puoli:
		prof.append(Vector2(p.x, -p.y))
	var ura := minf(0.007, r * 0.018)
	for u: float in [-0.42, 0.0, 0.42]:
		prof.append_array(PackedVector2Array([Vector2(r, h * (u - 0.05)), Vector2(r - ura, h * (u - 0.035)), Vector2(r - ura, h * (u + 0.035)),
			Vector2(r, h * (u + 0.05))]))
	for i in range(puoli.size() - 1, -1, -1):
		prof.append(puoli[i])
	# Profiili kiertää vasemmalta oikealle ulkokehän yli: normaali (e.y, -e.x) osoittaa ulos.
	sorvi(parent, prof, n, _vakio("rengas", Color(0.085, 0.084, 0.082), 0.0, 0.82, 0.35))


## Pyörän vanne tai pölykapseli ulkokyljessä sx. malli:
##   "pelti"    peltivanne: pyöreät tai soikeat reiät (n) ja pieni keskiökuppi (Lada, Horizon, Pony, poliisi-Saab)
##   "kapseli"  koko vanteen peittävä pölykapseli, jossa n kapeaa uraa (Saab, Volvo, Civic, HiAce, taksi)
##   "raskas"   kuorma- ja linja-auto: syvä vanne, n reikää, pulttikehä ja ulkoneva napa
static func vanne(parent: Node3D, sx: float, w: float, rv: float, malli: String, n: int, mat: Material) -> void:
	var x := w / 2.0
	var kromi := _vakio("kromi", Color(0.86, 0.87, 0.89), 0.75, 0.22)
	var pohja := _vakio("jarru", Color(0.09, 0.085, 0.08), 0.3, 0.8)
	var R := rv
	var P := func(a: Array) -> PackedVector2Array:
		var o := PackedVector2Array()
		for v: Array in a:
			o.append(Vector2(v[0] * R, x + v[1] * R))
		return o
	match malli:
		"kapseli":
			var pr: PackedVector2Array = P.call([[1.02, -0.13], [1.01, -0.05], [0.975, -0.035], [0.94, -0.06], [0.92, -0.05], [0.88, -0.02], [0.74, 0.005], [0.52, 0.02],
				[0.36, 0.015], [0.31, -0.005], [0.27, 0.0], [0.24, 0.03], [0.12, 0.045], [0.0, 0.048]])
			sorvi(parent, pr.slice(0, 6), 28, mat, sx)
			reikarengas(parent, sx, pr, pr[5].x, pr[7].x, n, R * 0.13, R * minf(0.075, 1.15 / n), 3.0, R * 0.06, mat, 0.22 * sx if n >= 12 else 0.0)
			sorvi(parent, pr.slice(7), 20, mat, sx)
			sorvi(parent, PackedVector2Array([Vector2(R * 0.93, x - R * 0.1), Vector2(R * 0.45, x - R * 0.1)]), 20, pohja, sx)
		"traktori":  # syvä umpilevy, pulttikehä ja napa
			var pr: PackedVector2Array = P.call([[1.03, -0.10], [1.03, 0.0], [0.98, 0.02], [0.945, 0.0], [0.90, -0.15], [0.85, -0.20], [0.78, -0.21],
				[0.62, -0.09], [0.55, -0.08], [0.44, -0.16], [0.28, -0.17], [0.26, -0.03], [0.21, 0.02], [0.0, 0.03]])
			sorvi(parent, pr, 32, mat, sx)
			for k in 8:
				var a := TAU * k / 8.0
				_osa(parent, B.cyl(R * 0.04, R * 0.04, R * 0.1, 6), kromi,
					Transform3D(Basis(Vector3(0, 0, 1), PI / 2.0), Vector3(sx * (x - R * 0.15), cos(a) * R * 0.36, sin(a) * R * 0.36)))
		"raskas":
			var pr: PackedVector2Array = P.call([[1.04, -0.12], [1.03, -0.02], [0.98, 0.0], [0.94, -0.03], [0.90, -0.16], [0.86, -0.30], [0.80, -0.30], [0.56, -0.24],
				[0.50, -0.22], [0.38, -0.22], [0.34, -0.20], [0.33, 0.02], [0.29, 0.06], [0.12, 0.08], [0.0, 0.08]])
			sorvi(parent, pr.slice(0, 7), 32, mat, sx)
			reikarengas(parent, sx, pr, pr[6].x, pr[7].x, n, R * 0.075, R * 0.095, 2.0, R * 0.08, mat)
			sorvi(parent, pr.slice(7), 28, mat, sx)
			sorvi(parent, PackedVector2Array([Vector2(R * 0.86, x - R * 0.42), Vector2(R * 0.5, x - R * 0.42)]), 20, pohja, sx)
			for k in 10:
				var a := TAU * k / 10.0
				_osa(parent, B.cyl(R * 0.035, R * 0.035, R * 0.09, 6), kromi,
					Transform3D(Basis(Vector3(0, 0, 1), PI / 2.0), Vector3(sx * (x - R * 0.19), cos(a) * R * 0.44, sin(a) * R * 0.44)))
		_:
			var pr: PackedVector2Array = P.call([[1.02, -0.13], [1.02, -0.02], [0.985, 0.0], [0.955, -0.02], [0.93, -0.11], [0.89, -0.16], [0.83, -0.16], [0.70, -0.07], [0.55, -0.06],
				[0.46, -0.10], [0.40, -0.12], [0.24, -0.12], [0.22, -0.02], [0.19, 0.0], [0.0, 0.015]])
			sorvi(parent, pr.slice(0, 7), 28, mat, sx)
			var soikea := n <= 8
			reikarengas(parent, sx, pr, pr[6].x, pr[8].x, n, R * (0.068 if soikea else 0.06), R * (0.155 if soikea else 0.06), 2.6 if soikea else 2.0, R * 0.09, mat)
			sorvi(parent, pr.slice(8, 12), 20, mat, sx)
			sorvi(parent, pr.slice(11), 14, kromi, sx)
			sorvi(parent, PackedVector2Array([Vector2(R * 0.88, x - R * 0.3), Vector2(R * 0.5, x - R * 0.3)]), 20, pohja, sx)
			for k in 4:
				var a := TAU * (k + 0.5) / 4.0
				_osa(parent, B.cyl(R * 0.045, R * 0.045, R * 0.07, 6), kromi,
					Transform3D(Basis(Vector3(0, 0, 1), PI / 2.0), Vector3(sx * (x - R * 0.1), cos(a) * R * 0.335, sin(a) * R * 0.335)))
	# Venttiili vanteen reunassa.
	_osa(parent, B.cyl(0.004, 0.004, 0.03, 5), alusta(), Transform3D(Basis(Vector3(0, 0, 1), PI / 2.0), Vector3(sx * (x - R * 0.02), R * 0.9, 0)))


## Pyörän sisäkylki: musta jarrukilpi, yksinkertainen (ei näy kuin alta).
static func sisakylki(parent: Node3D, sx: float, w: float, rv: float) -> void:
	sorvi(parent, PackedVector2Array([Vector2(rv * 1.0, w * 0.34), Vector2(rv * 0.9, w * 0.2), Vector2(0.0, w * 0.2)]), 16, alusta(), sx)
