extends RefCounted
## Autojen tuuli- ja takalasi, katto ja kulman kiertävät valot (docs/muoto.md "Lasit ja kulmavalot"). Lasi on korin pinnan tasalla
## pyöristetyssä aukossa: pilarit ja yläpalkki ovat yhtä maalattua kehystä, aukon reunassa on kumitiiviste ja katto alkaa lasin
## tasosta ilman porrasta. Kaikki rakennetaan suorana; auto_muoto.gd taivuttaa ne korin mukana.
## Akselit: auton nokka -Z, oikea +X.

const Muoto := preload("res://scripts/auto_muoto.gd")
const Verkot := preload("res://scripts/verkot.gd")

const KOHO := 0.02  # kehyksen ulkopinta lasin nimellistason (ala–yla) ulkopuolella: pyyhkimet ja somisteet on mitoitettu tähän
const JAKO := 5  # aukon kulman jako


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).length_squared() < 1e-14:
		return
	if (b - a).cross(c - a).dot(n) > 0.0:  # Godotissa etupinta on myötäpäivään
		var t := b
		b = c
		c = t
	st.set_normal(n)
	for p: Vector3 in [a, b, c]:
		st.set_uv(Vector2(p.x + p.z, p.y))
		st.add_vertex(p)


static func _nelio(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ulos: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		n = (c - a).cross(d - a)
	n = n.normalized()
	if n.dot(ulos) < 0.0:
		n = -n
	_tri(st, a, b, c, n)
	_tri(st, a, c, d, n)


static func _uusi() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _valmis(parent: Node3D, st: SurfaceTool, mat: Material) -> MeshInstance3D:
	st.index()  # vehicles.gd _merge_parts: joka osassa indeksit
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = Verkot.valmis(st)
	mi.material_override = mat
	parent.add_child(mi)
	return mi


## Lasin tason ulkonormaali (ylös ja ulos); ala ja yla ovat lasin alareunan ja yläreunan keskikohdat.
static func _ulos(ala: Vector3, yla: Vector3) -> Vector3:
	var n := (yla - ala).normalized().cross(Vector3.RIGHT)
	return n if n.y > 0.0 else -n


## Lasi kehyksineen: leveys = kehyksen puolileveys alhaalla ja ylhäällä, pilari = maalatun pilarin leveys edestä, reuna = maalatun
## palkin korkeus lasin ala- ja yläpuolella, sade = aukon kulman säde. lista = kromilista tiivisteen päällä (null = ei).
static func ikkuna(parent: Node3D, ala: Vector3, yla: Vector3, leveys: Vector2, pilari: float, reuna: Vector2, sade: float, maali: Material,
		tiiviste: Material, lasi: Material, lista: Material = null, syv := 0.05) -> void:
	const VIISTE := 0.014
	var v := (yla - ala).normalized()
	var n := _ulos(ala, yla)
	var pit := ala.distance_to(yla)
	var v0 := reuna.x
	var v1 := pit - reuna.y
	var w := func(y: float) -> float: return lerpf(leveys.x, leveys.y, y / pit)
	var p := func(q: Vector2, h: float) -> Vector3: return ala + Vector3.RIGHT * q.x + v * q.y + n * (KOHO + h)
	var aukko := Muoto.pyorista(PackedVector2Array([Vector2(-w.call(v0) + pilari, v0), Vector2(w.call(v0) - pilari, v0),
		Vector2(w.call(v1) - pilari, v1), Vector2(-w.call(v1) + pilari, v1)]), sade, JAKO)
	var m := aukko.size()
	# Maalattu kehys: oikea puolisko monikulmiona (aukko puolitettu keskeltä), vasen peilikuvana.
	var vb := -0.03
	var vt := pit + 0.012
	var puoli := PackedVector2Array([Vector2(0, vb), Vector2(w.call(vb) - VIISTE, vb), Vector2(w.call(vt) - VIISTE, vt), Vector2(0, vt), Vector2(0, v1)])
	for i in range(m * 3 / 4 - 1, m / 4 - 1, -1):
		puoli.append(aukko[i])
	puoli.append(Vector2(0, v0))
	var idx := Geometry2D.triangulate_polygon(puoli)
	var st := _uusi()
	for s: float in [1.0, -1.0]:
		var pe := Vector2(s, 1.0)
		for k in range(0, idx.size(), 3):
			_tri(st, p.call(puoli[idx[k]] * pe, 0.0), p.call(puoli[idx[k + 1]] * pe, 0.0), p.call(puoli[idx[k + 2]] * pe, 0.0), n)
			_tri(st, p.call(puoli[idx[k]] * pe, -syv), p.call(puoli[idx[k + 1]] * pe, -syv), p.call(puoli[idx[k + 2]] * pe, -syv), -n)
		var ua := Vector2(s * w.call(vb), vb)
		var ub := Vector2(s * w.call(vt), vt)
		var si := Vector2(s * VIISTE, 0.0)
		_nelio(st, p.call(ua - si, 0.0), p.call(ub - si, 0.0), p.call(ub, -VIISTE), p.call(ua, -VIISTE), n + Vector3.RIGHT * s)
		_nelio(st, p.call(ua, -VIISTE), p.call(ub, -VIISTE), p.call(ub, -syv), p.call(ua, -syv), Vector3.RIGHT * s)
	_valmis(parent, st, maali)
	# Tiiviste: aukon seinämä sisään ja pyöreä kumilista lasin reunan päällä.
	var ulko := PackedVector2Array()  # aukon pisteen suunta aukosta ulospäin
	for i in m:
		var e0 := (aukko[i] - aukko[(i + m - 1) % m]).normalized()
		var e1 := (aukko[(i + 1) % m] - aukko[i]).normalized()
		var e := (e0 + e1).normalized()
		ulko.append(Vector2(e.y, -e.x))
	var nauha := func(kohde: SurfaceTool, prof: Array) -> void:  # prof: (matka aukon reunasta ulospäin, korkeus)
		for i in m:
			var j := (i + 1) % m
			for k in prof.size() - 1:
				var a: Vector2 = prof[k]
				var b: Vector2 = prof[k + 1]
				_nelio(kohde, p.call(aukko[i] + ulko[i] * a.x, a.y), p.call(aukko[j] + ulko[j] * a.x, a.y),
					p.call(aukko[j] + ulko[j] * b.x, b.y), p.call(aukko[i] + ulko[i] * b.x, b.y), n)
	st = _uusi()
	nauha.call(st, [Vector2(0.004, -0.001), Vector2(-0.001, 0.005), Vector2(-0.016, 0.005), Vector2(-0.022, -0.005)])
	for i in m:
		var j := (i + 1) % m
		var sis := -(ulko[i] + ulko[j])
		_nelio(st, p.call(aukko[i], 0.0), p.call(aukko[j], 0.0), p.call(aukko[j], -syv), p.call(aukko[i], -syv), Vector3.RIGHT * sis.x + v * sis.y)
	_valmis(parent, st, tiiviste)
	if lista != null:
		st = _uusi()
		nauha.call(st, [Vector2(-0.003, 0.005), Vector2(-0.005, 0.0075), Vector2(-0.011, 0.0075), Vector2(-0.013, 0.005)])
		_valmis(parent, st, lista)
	# Lasi: yksi pinta; sisältä katsottuna taustapuoli (auto_lasi.gdshader).
	st = _uusi()
	var li := Geometry2D.triangulate_polygon(aukko)
	for k in range(0, li.size(), 3):
		_tri(st, p.call(aukko[li[k]], -0.003), p.call(aukko[li[k + 1]], -0.003), p.call(aukko[li[k + 2]], -0.003), n)
	_valmis(parent, st, lasi)


## Tuulilasin pyyhkimet lepoasennossa ja lasin pyyhityt kaaret. ala ja yla kuten ikkuna(). Nivel on sulan vasemmassa päässä lasin alla,
## varsi nousee lasin päälle ja painaa sulkaa keskeltä. Lasi (materiaali lasi, etupuoli -Z) saa UV2:een paikan nivelten tasosta, josta
## auto_lasi.gdshader laskee pyyhkäisykaaret: samat mitat kuin varjostimen parametrissa pyyhin.
const NIVELET := [-0.61, -0.01]  # x
const SULKA := Vector2(0.10, 0.52)  # sulan päiden etäisyys nivelestä
const NIVEL_Y := 0.03  # nivelen tason korkeus lasin alareunasta (varren alapää on tämän alla ilmanottoritilässä)


static func pyyhkimet(parent: Node3D, ala: Vector3, yla: Vector3, musta: Material, lasi: Material) -> void:
	var v := (yla - ala).normalized()
	var n := _ulos(ala, yla)
	for c in parent.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.material_override != lasi:
			continue
		# Tuulilasi paikan mukaan, ei normaalien: kiertävässä lasissa (vehicles.gd _wrap_glass) on molemmat puolet samassa verkossa.
		var keski := mi.transform * mi.mesh.get_aabb().get_center()
		if absf(keski.x - ala.x) > 0.1 or absf(keski.z - (ala.z + yla.z) / 2.0) > 0.5:
			continue  # sivu- tai takalasi
		var arr := Verkot.taulukot(mi.mesh).duplicate()
		var uv2 := PackedVector2Array()
		for q: Vector3 in arr[Mesh.ARRAY_VERTEX]:
			var e := mi.transform * q - ala
			uv2.append(Vector2(e.x, 1.0 + e.dot(v) - NIVEL_Y))
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		mi.mesh = Verkot.verkko(arr)
	var p := func(x: float, y: float, h: float) -> Vector3: return ala + Vector3.RIGHT * x + v * y + n * (KOHO + h)
	var kulma := Vector2(cos(0.07), sin(0.07))
	for nx: float in NIVELET:
		var a := kulma * SULKA.x + Vector2(nx, NIVEL_Y)
		var b := kulma * SULKA.y + Vector2(nx, NIVEL_Y)
		var k := (a + b) / 2.0
		_palkki(parent, p.call(a.x, a.y, 0.004), p.call(b.x, b.y, 0.004), 0.006, 0.012, n, musta)  # kumisulka
		_palkki(parent, p.call(lerpf(a.x, b.x, 0.06), lerpf(a.y, b.y, 0.06), 0.013), p.call(lerpf(a.x, b.x, 0.94), lerpf(a.y, b.y, 0.94), 0.013), 0.011, 0.006, n, musta)
		_palkki(parent, p.call(k.x - 0.045, k.y - 0.002, 0.019), p.call(k.x + 0.045, k.y + 0.002, 0.019), 0.014, 0.008, n, musta)  # kannatin
		var juuri: Vector3 = p.call(nx, -0.035, 0.004)
		var polvi: Vector3 = p.call(nx + 0.09, -0.004, 0.026)
		_palkki(parent, juuri, polvi, 0.02, 0.012, n, musta)
		_palkki(parent, polvi, p.call(k.x, k.y, 0.026), 0.012, 0.008, n, musta)
		_palkki(parent, juuri - n * 0.02, juuri + n * 0.012, 0.026, 0.026, v, musta)  # nivelen hattu


## Suora palkki pisteestä a pisteeseen b: lev = leveys pinnan suunnassa, kork = paksuus suunnassa n.
static func _palkki(parent: Node3D, a: Vector3, b: Vector3, lev: float, kork: float, n: Vector3, mat: Material) -> void:
	var z := (b - a).normalized()
	var x := n.cross(z).normalized()
	var bm := BoxMesh.new()
	bm.size = Vector3(lev, kork, a.distance_to(b))
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.transform = Transform3D(Basis(x, z.cross(x), z), (a + b) / 2.0)
	parent.add_child(mi)


## Katto tuulilasin tasosta takalasin tasoon: etu- ja takareuna jatkavat lasin suuntaa ja kääntyvät kaarella kattoon, kyljissä on
## pyöristetty reuna. tl = tuulilasin ala ja yla, hl = takalasin ala ja yla, puoli = pilarien ulkopinnan x, y = katon pinta.
static func katto(parent: Node3D, tl0: Vector3, tl1: Vector3, hl0: Vector3, hl1: Vector3, puoli: float, y: float, maali: Material, kaari := 0.11) -> void:
	const R := 0.034  # kyljen reunan säde
	const K := 5
	const RAYSTAS := 0.010  # katon kylki pilarien ulkopuolella
	var prof := PackedVector2Array()  # (z, y) edestä taakse
	var paat: Array[Vector2] = []
	for q: Array in [[tl0, tl1], [hl0, hl1]]:
		var v: Vector3 = (q[1] - q[0]).normalized()
		var a: Vector3 = q[1] + _ulos(q[0], q[1]) * KOHO - v * 0.004
		var b := a + v * ((y - a.y) / v.y)
		paat.append(Vector2(a.z, a.y))
		paat.append(Vector2(b.z, b.y))
	var ala := tl1.y
	# pyorista käsittelee suljetun monikulmion: alapuolen pisteet mukaan ja pois lopuksi.
	var suljettu := PackedVector2Array([paat[0], paat[1], paat[3], paat[2]])
	for i in 4:
		if i == 0 or i == 3:
			prof.append(suljettu[i])
			continue
		var c := suljettu[i]
		var e0 := suljettu[i - 1] - c
		var e1 := suljettu[(i + 1) % 4] - c
		var p0 := c + e0.normalized() * minf(kaari, e0.length() * 0.92)
		var p1 := c + e1.normalized() * minf(kaari, e1.length() * 0.92)
		for k in 6:
			var t := k / 5.0
			prof.append(p0.lerp(c, t).lerp(c.lerp(p1, t), t))
	var norm: Array[Vector2] = []
	for i in prof.size():
		var e := (prof[mini(i + 1, prof.size() - 1)] - prof[maxi(i - 1, 0)]).normalized()
		norm.append(Vector2(-e.y, e.x))  # ylös
	var hx := puoli + RAYSTAS
	var piste := func(i: int, k: int, s: float) -> Vector3:
		var f := PI / 2.0 * k / K
		var q := prof[i] - norm[i] * R * (1.0 - cos(f))
		return Vector3(s * (hx - R + R * sin(f)), q.y, q.x)
	var st := _uusi()
	for i in prof.size() - 1:
		var j := i + 1
		var nn := norm[i] + norm[j]
		var ylos := Vector3(0, nn.y, nn.x)
		_nelio(st, piste.call(i, 0, -1.0), piste.call(i, 0, 1.0), piste.call(j, 0, 1.0), piste.call(j, 0, -1.0), ylos)
		for s: float in [1.0, -1.0]:
			for k in K:
				_nelio(st, piste.call(i, k, s), piste.call(i, k + 1, s), piste.call(j, k + 1, s), piste.call(j, k, s), ylos.normalized() + Vector3.RIGHT * s)
			var a: Vector3 = piste.call(i, K, s)
			var b: Vector3 = piste.call(j, K, s)
			var ax := Vector3(s * puoli, minf(ala, a.y), a.z)
			var bx := Vector3(s * puoli, minf(ala, b.y), b.z)
			_nelio(st, a, b, bx, ax, Vector3.RIGHT * s)
	var z0 := prof[0].x
	var z1 := prof[prof.size() - 1].x
	_nelio(st, Vector3(-puoli, ala, z0), Vector3(puoli, ala, z0), Vector3(puoli, ala, z1), Vector3(-puoli, ala, z1), Vector3.DOWN)
	_valmis(parent, st, maali)


## Kulman kiertävä valo tai sen kehys: suunta -1 = keula (pinta z = z0), 1 = perä. etu ja kylki = leveys pinnalla ja kyljessä (m), r = kulman
## säde, paksu = linssin kohouma. raka = pinnan kaltevuus dz/dy (kalteva keula) korkeudesta y mitattuna.
static func kulmavalo(parent: Node3D, sx: float, side: float, z0: float, suunta: float, etu: float, kylki: float, y: float, h: float, mat: Material,
		r := 0.035, paksu := 0.012, raka := 0.0) -> void:
	const K := 6
	var polku := PackedVector2Array([Vector2(side - etu, 0.0)])  # (x, matka pinnasta korin sisään)
	var ulko := PackedVector2Array([Vector2(0, -1)])
	for k in K + 1:
		var a := PI / 2.0 * k / K
		polku.append(Vector2(side - r + r * sin(a), r - r * cos(a)))
		ulko.append(Vector2(sin(a), -cos(a)))
	polku.append(Vector2(side, maxf(kylki, r + 0.001)))
	ulko.append(Vector2(1, 0))
	var viiste := minf(0.007, h * 0.2)
	# Poikkileikkaus alhaalta ylös: (kohouma, y).
	var prof: Array[Vector2] = [Vector2(-0.012, -h / 2.0), Vector2(paksu * 0.4, -h / 2.0), Vector2(paksu, -h / 2.0 + viiste), Vector2(paksu, h / 2.0 - viiste),
		Vector2(paksu * 0.4, h / 2.0), Vector2(-0.012, h / 2.0)]
	var piste := func(i: int, q: Vector2) -> Vector3:
		var u := polku[i] + ulko[i] * q.x
		return Vector3(sx * u.x, y + q.y, z0 - suunta * u.y + raka * q.y)
	var st := _uusi()
	for i in polku.size() - 1:
		var o := ulko[i] + ulko[i + 1]
		for k in prof.size() - 1:
			var ulos := Vector3(sx * o.x, 0.0, -suunta * o.y).normalized()
			if k == 0:
				ulos = Vector3.DOWN
			elif k == prof.size() - 2:
				ulos = Vector3.UP
			_nelio(st, piste.call(i, prof[k]), piste.call(i + 1, prof[k]), piste.call(i + 1, prof[k + 1]), piste.call(i, prof[k + 1]), ulos)
	for i: int in [0, polku.size() - 1]:  # päädyt
		var ulos := Vector3(-sx, 0, 0) if i == 0 else Vector3(0, 0, -suunta)
		for k in range(1, prof.size() - 1):
			_nelio(st, piste.call(i, prof[0]), piste.call(i, prof[k]), piste.call(i, prof[k + 1]), piste.call(i, prof[0]), ulos)
	_valmis(parent, st, mat)
