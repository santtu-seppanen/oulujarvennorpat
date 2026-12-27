extends RefCounted
## Auton korin kaarevuus (docs/muoto.md "Korin muoto"): valmiiksi koottu, suorista levyistä tehty auto taivutetaan yhdellä paikan
## funktiolla (taivuta), joten kori, lasit, valot, listat ja saumat pysyvät toisissaan kiinni. Ohjaamo kapenee kattoa kohti, kyljet
## ovat kuperat, keula ja perä kapenevat, konepelti ja katto ovat holvatut ja tuuli- ja takalasi kaartuvat.
## Isot kolmiot jaetaan ensin pienemmiksi (pinta), jotta levyt taipuvat; särmät pehmennetään ennen jakoa (silota) ja normaalit
## käännetään taivutettujen pintojen mukaan.
## Akselit: nokka -Z, oikea +X, y = 0 maassa.

const Verkot := preload("res://scripts/verkot.gd")
const PISIN := 0.26  # pisin särmä (m) jaon jälkeen

## Auton mitat ja kaarevuudet. Pakolliset: kylki (korin puolileveys), vyo ja katto (y), lasi_x (sivulasin x rakennettaessa),
## keula ja pera (z), tl0 ja tl1 (tuulilasin ala- ja yläreunan z), hl0 ja hl1 (takalasin ylä- ja alareunan z).
const OLETUS := {
	"vyo_x": 0.0,  # sivulasin x vyölinjalla taivutuksen jälkeen (0 = lasi_x)
	"katto_x": 0.0,  # sivulasin x katon rajassa (0 = lasi_x)
	"kupera": 0.022,  # kyljen painuma helmassa ja vyölinjalla korin leveimpään kohtaan nähden
	"levein": 0.58,  # korin leveimmän kohdan y
	"nokka_kap": 0.055, "nokka_pit": 0.95,  # keulan kavennus (m kummaltakin puolelta) ja sen pituus
	"pera_kap": 0.040, "pera_pit": 0.80,
	"pelti_kup": 0.022,  # konepellin ja kannen holvaus
	"katto_kup": 0.028,
	"tl_kaari": 0.045,  # tuulilasin ja keulan kaari keskellä eteenpäin
	"hl_kaari": 0.035,
	"suora": Vector2.ZERO,  # z-väli, jolla taivutus ei muuta mitään (bussin keskiosa): isoja kolmioita ei jaeta turhaan
}


static func taivuta(p: Vector3, m: Dictionary) -> Vector3:
	var s := -1.0 if p.x < 0.0 else 1.0
	var ax := absf(p.x)
	var kylki: float = m.kylki
	var vyo: float = m.vyo
	var katto: float = m.katto
	var lx: float = m.lasi_x
	var t := clampf((p.y - vyo) / (katto - vyo), 0.0, 1.15)
	# Ohjaamo: sivulasi siirtyy vyölinjalla ulos ja katolla sisään; korin olka puristuu vastaavasti.
	var kohde := lerpf(m.vyo_x, m.katto_x, t)
	var w := smoothstep(vyo - 0.04, vyo - 0.005, p.y) * smoothstep(m.tl0 - 0.12, m.tl0, p.z) * (1.0 - smoothstep(m.hl1, m.hl1 + 0.12, p.z))
	if w > 0.0:
		# Vyölinjalla olka pysyy kyljen tasassa; kyljen ulkopuolella (peili) siirto on vakio, jottei peili vinoudu.
		var ulko := lerpf(kylki, kohde + kylki - lx, smoothstep(0.0, 0.3, t if ax < kylki + 0.03 else 0.1))
		var bx := ax * kohde / lx
		if ax > lx:
			bx = lerpf(kohde, ulko, (ax - lx) / (kylki - lx)) if ax < kylki else ax + ulko - kylki
		ax = lerpf(ax, bx, w)
	# Kupera kylki: painuma helmaa ja vyölinjaa kohti, ohjaamossa häipyy.
	var dy: float = (m.levein - p.y) / (m.levein - 0.22)
	if p.y > m.levein:
		dy = (p.y - m.levein) / (vyo - m.levein) if m.levein < vyo - 0.05 else 0.0
	var osuus := clampf(ax / kylki, 0.0, 1.2)
	ax -= m.kupera * minf(dy * dy, 1.4) * osuus * osuus * (1.0 - smoothstep(vyo, vyo + 0.2, p.y))
	# Keula ja perä kapenevat.
	var u := clampf((m.keula + m.nokka_pit - p.z) / m.nokka_pit, 0.0, 1.1)
	ax -= m.nokka_kap * u * u * osuus
	var v := clampf((p.z - m.pera + m.pera_pit) / m.pera_pit, 0.0, 1.1)
	ax -= m.pera_kap * v * v * osuus
	# Holvaus: konepelti, kansi ja katto ovat keskeltä korkeammat.
	var puoli := lerpf(kylki, m.katto_x + 0.03, smoothstep(0.0, 1.0, minf(t, 1.0)))
	var q := clampf(ax / puoli, 0.0, 1.0)
	var y: float = p.y + lerpf(m.pelti_kup, m.katto_kup, minf(t, 1.0)) * (1.0 - q * q) * smoothstep(0.5, 0.82, p.y)
	# Tuulilasi ja takalasi kaartuvat; sama kaari jatkuu keulassa ja perässä.
	var e := 1.0 - pow(clampf(ax / kylki, 0.0, 1.0), 2.0)
	var tz := lerpf(m.tl0, m.tl1, minf(t, 1.0))
	var hz := lerpf(m.hl1, m.hl0, minf(t, 1.0))
	var z: float = p.z - m.tl_kaari * e * (1.0 - smoothstep(tz, tz + 0.55, p.z)) + m.hl_kaari * e * smoothstep(hz - 0.5, hz, p.z)
	return Vector3(s * ax, y, z)


static var _tunnetut := {}  # avain -> mitat: lisäosat (tuunaus, Pentin verhot) taivutetaan samalla muodolla kuin kori


## Mallin (avain) korin muoto lisäosien verkolle, jonka oma avain on osa. Tyhjä, jos koria ei ole rakennettu tai se ei ole taivutettu.
static func osan(avain: String, osa: String) -> Dictionary:
	if not _tunnetut.has(avain):
		return {}
	var o: Dictionary = _tunnetut[avain].duplicate()
	o.avain = osa
	return o


## Korin pintaan jälkikäteen lisätty osa (teippaus, raita) taipuu korin mukana. Auton solmun lapsi; mesh korvataan.
static func mukaan(mi: MeshInstance3D, avain: String) -> void:
	if not _tunnetut.has(avain):
		return
	var st := SurfaceTool.new()
	st.append_from(Verkot.kuori(mi.mesh), 0, mi.transform)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pinta(st.commit_to_arrays(), _tunnetut[avain]))
	if mi.material_override == null:
		mi.material_override = mi.mesh.surface_get_material(0)
	mi.mesh = am
	mi.transform = Transform3D.IDENTITY


## Täydentää mitat oletuksilla.
static func mitat(m: Dictionary) -> Dictionary:
	if _tunnetut.has(m.avain):
		return _tunnetut[m.avain]
	var o := OLETUS.duplicate()
	o.merge(m, true)
	for k: String in ["vyo_x", "katto_x"]:
		if o[k] == 0.0:
			o[k] = o.lasi_x
	_tunnetut[m.avain] = o
	return o


## Ei taivuteta, vain pehmennetään särmät (silota): työkoneet, joiden pellit ovat viistettyjä ja kaaret levyistä koottuja.
static func pehmea(avain: String) -> Dictionary:
	return mitat({"avain": avain, "kylki": 9.0, "vyo": 90.0, "katto": 91.0, "lasi_x": 9.0, "levein": 90.0, "kupera": 0.0, "keula": -99.0, "pera": 99.0,
		"tl0": -99.0, "tl1": -99.0, "hl0": 99.0, "hl1": 99.0, "nokka_kap": 0.0, "pera_kap": 0.0, "pelti_kup": 0.0, "katto_kup": 0.0,
		"tl_kaari": 0.0, "hl_kaari": 0.0, "suora": Vector2(-98.0, 98.0)})


## Yhden pinnan taulukot (Mesh.ARRAY_*) taivutettuina: särmät > PISIN puolitetaan (sama särmä samasta kohdasta molemmissa kolmioissa,
## joten rakoja ei tule) ja pisteet siirretään. Särmien pehmennys lasketaan ennen jakoa ja tasoittuu suoraan pitkin särmää: jaon
## jälkeen laskettuna kolmioiden koko vaihtelisi ja viisteisiin tulisi aaltoja.
static func pinta(arr: Array, m: Dictionary) -> Array:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var tg: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT] if arr[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2] if arr[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var suora: Vector2 = m.suora
	n = _omat(v, n, idx)  # levyn oma normaali, sileä = pehmennetty
	var silea := silota(v, n, idx)
	var puolivali := {}
	var ulos := PackedInt32Array()
	var pino: Array[Vector3i] = []
	for i in range(0, idx.size(), 3):
		pino.append(Vector3i(idx[i], idx[i + 1], idx[i + 2]))
	while not pino.is_empty():
		var k: Vector3i = pino.pop_back()
		var ab := v[k.x].distance_squared_to(v[k.y])
		var bc := v[k.y].distance_squared_to(v[k.z])
		var ca := v[k.z].distance_squared_to(v[k.x])
		var pit := maxf(ab, maxf(bc, ca))
		if pit <= PISIN * PISIN or (minf(v[k.x].z, minf(v[k.y].z, v[k.z].z)) > suora.x and maxf(v[k.x].z, maxf(v[k.y].z, v[k.z].z)) < suora.y):
			ulos.append(k.x)
			ulos.append(k.y)
			ulos.append(k.z)
			continue
		if pit == bc:
			k = Vector3i(k.y, k.z, k.x)
		elif pit == ca:
			k = Vector3i(k.z, k.x, k.y)
		var avain := Vector2i(mini(k.x, k.y), maxi(k.x, k.y))
		var c: int = puolivali.get(avain, -1)
		if c < 0:
			c = v.size()
			puolivali[avain] = c
			v.append((v[k.x] + v[k.y]) / 2.0)
			n.append((n[k.x] + n[k.y]).normalized())
			silea.append((silea[k.x] + silea[k.y]).normalized())
			if not tg.is_empty():
				for j in 4:
					tg.append(tg[k.x * 4 + j] if j == 3 else (tg[k.x * 4 + j] + tg[k.y * 4 + j]) / 2.0)
			if not uv.is_empty():
				uv.append((uv[k.x] + uv[k.y]) / 2.0)
			if not uv2.is_empty():
				uv2.append((uv2[k.x] + uv2[k.y]) / 2.0)
		pino.append(Vector3i(k.x, c, k.z))
		pino.append(Vector3i(c, k.y, k.z))
	for i in v.size():
		v[i] = taivuta(v[i], m)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = _kaanna(v, n, silea, ulos)
	arr[Mesh.ARRAY_INDEX] = ulos
	if not tg.is_empty():
		arr[Mesh.ARRAY_TANGENT] = tg
	if not uv.is_empty():
		arr[Mesh.ARRAY_TEX_UV] = uv
	if not uv2.is_empty():
		arr[Mesh.ARRAY_TEX_UV2] = uv2
	return arr


## Pehmeät särmät: pisteen normaali on samassa kohdassa kohtaavien, enintään SILEA asteen kulmassa olevien pintojen alalla painotettu
## keskiarvo. Isot pinnat pysyvät suorina ja viisteet pyöristyvät (45° viiste näyttää kaarelta), 90° särmät jäävät teräviksi.
const SILEA := 50.0


static func silota(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var oma := _summat(v, n, idx)
	# Samassa kohdassa (0,5 mm) olevat pisteet ketjuna: kohta = ketjun viimeinen piste, seur = edellinen samassa kohdassa.
	# (Packed-taulukkoa ei voi kasvattaa sanakirjan sisällä: as-muunnos kopioi sen.)
	var kohta := {}
	var seur := PackedInt32Array()
	seur.resize(v.size())
	for i in v.size():
		var k := Vector3i((v[i] * 2000.0).round())
		seur[i] = kohta.get(k, -1)
		kohta[k] = i
	var raja := cos(deg_to_rad(SILEA))
	var out := PackedVector3Array()
	out.resize(v.size())
	for alku: int in kohta.values():
		var i := alku
		while i >= 0:
			var o := oma[i]
			var s := o
			var l := raja * o.length()
			var j := alku
			while j >= 0:
				if j != i and oma[j].dot(o) > oma[j].length() * l:
					s += oma[j]
				j = seur[j]
			out[i] = s.normalized()
			i = seur[i]
	return out


## Pisteen omien kolmioiden normaalien summa (pituus = 2 × ala); suunta n:n puolelle (peilatun osan kiertosuunta on väärin päin).
static func _summat(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var oma := PackedVector3Array()
	oma.resize(v.size())
	for i in range(0, idx.size(), 3):
		var a := idx[i]
		var f := (v[idx[i + 2]] - v[a]).cross(v[idx[i + 1]] - v[a])
		if f.dot(n[a]) < 0.0:
			f = -f
		for j in 3:
			oma[idx[i + j]] += f
	return oma


static func _omat(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var oma := _summat(v, n, idx)
	for i in v.size():
		oma[i] = oma[i].normalized() if oma[i].length_squared() > 1e-16 else n[i]
	return oma


## Pehmennetty normaali kääntyy saman verran kuin levy taipui (n -> taivutettu levy). Särmän eri puolilla kierto voi erota hieman,
## joten samassa kohdassa samaan suuntaan osoittavat normaalit keskiarvoistetaan.
static func _kaanna(v: PackedVector3Array, n: PackedVector3Array, silea: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var out := _omat(v, n, idx)
	var kohta := {}
	var seur := PackedInt32Array()
	seur.resize(v.size())
	for i in v.size():
		if silea[i].dot(n[i]) > 0.9999:
			continue
		out[i] = (Quaternion(n[i], out[i]) * silea[i]).normalized()
		var k := Vector3i((v[i] * 2000.0).round())
		seur[i] = kohta.get(k, -1)
		kohta[k] = i
	var tulos := out.duplicate()
	for alku: int in kohta.values():
		var i := alku
		while i >= 0:
			var s := Vector3.ZERO
			var j := alku
			while j >= 0:
				if out[j].dot(out[i]) > 0.9:
					s += out[j]
				j = seur[j]
			tulos[i] = s.normalized()
			i = seur[i]
	return tulos


## Sivuprofiilin (z, y) kulmat pyöristetään säteellä r (kulma yli 12°); pitkän särmän vieressä koko säde, lyhyen vieressä sen mukaan.
static func pyorista(pts: PackedVector2Array, r: float, jako := 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	var c := pts.size()
	for i in c:
		var p := pts[i]
		var a := pts[(i + c - 1) % c] - p
		var b := pts[(i + 1) % c] - p
		var kulma := absf(a.angle_to(b))
		var mutka := PI - kulma
		if mutka < deg_to_rad(12.0) or r <= 0.0:
			out.append(p)
			continue
		var et := minf(r * tan(mutka / 2.0), minf(a.length(), b.length()) * 0.46)
		var p0 := p + a.normalized() * et
		var p1 := p + b.normalized() * et
		for k in jako + 1:
			var t := float(k) / jako
			out.append(p0.lerp(p, t).lerp(p.lerp(p1, t), t))
	return out
