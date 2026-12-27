extends RefCounted
## Kaarevat mallit laskettuina verkkoina: poikkileikkaukset renkaina (loft), pyörähdyskappale (sorvi), putki polun mukaan
## (putki), silhuetti pyöristetyin reunoin (levy), lokasuojan kouru (kouru) ja pinnapyörä (pyora). Muoto kerää osat
## materiaaleittain, ja solmu() tekee niistä yhden MeshInstance3D:n, jossa on yksi pinta materiaalia kohden.
## Tasot: Y ylös, sivukuvan pisteet ovat Vector2(z, y) ja leveys on x:n suunnassa. Ohje: docs/muoto.md.
## Verkko on kallis laskea (kymmeniä millisekunteja), joten käyttäjä pitää valmiin verkon välimuistissa (ks. mopo_malli.gd).

const TAITE := 40.0  # tätä jyrkempi särmä (astetta) jää teräväksi, loivempi pyöristyy valossa

var tf := Transform3D.IDENTITY  # lisättävien osien paikka ja asento
var _osat := {}  # materiaali -> [pisteet, normaalit]
var _jarj: Array[Material] = []


func _pinta(mat: Material) -> Array:
	if not _osat.has(mat):
		_osat[mat] = [PackedVector3Array(), PackedVector3Array()]
		_jarj.append(mat)
	return _osat[mat]


## Kerätyt osat verkoksi. Pinnan materiaali on verkossa; vaihdettava väri annetaan set_surface_override_material:lla.
func verkko() -> ArrayMesh:
	var am := ArrayMesh.new()
	for m in _jarj:
		var o: Array = _osat[m]
		if (o[0] as PackedVector3Array).is_empty():
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = o[0]
		a[Mesh.ARRAY_NORMAL] = o[1]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		am.surface_set_material(am.get_surface_count() - 1, m)
	return am


func solmu(parent: Node3D, nimi := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = verkko()
	if nimi != "":
		mi.name = nimi
	parent.add_child(mi)
	return mi


## Toisen Muodon osat tähän kuvattuina: kuvaus(piste, normaali) -> [piste, normaali], esim. litteä merkki kaarevalle pinnalle.
func liita(m: RefCounted, kuvaus: Callable) -> void:
	for mat: Material in m._jarj:
		var o := _pinta(mat)
		var v: PackedVector3Array = m._osat[mat][0]
		var n: PackedVector3Array = m._osat[mat][1]
		var v2: PackedVector3Array = o[0]
		var n2: PackedVector3Array = o[1]
		for i in v.size():
			var q: Array = kuvaus.call(v[i], n[i])
			v2.append(q[0])
			n2.append(q[1])


# --- Perusosat ------------------------------------------------------------------------------------------------------

## Kolmio, jonka etupuoli on normaalin n puolella (Godotissa etupuoli = kärjet myötäpäivään katsojasta).
static func _kolmio(o: Array, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var v: PackedVector3Array = o[0]
	var n: PackedVector3Array = o[1]
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		v.append_array([a, c, b])
		n.append_array([na, nc, nb])
	else:
		v.append_array([a, b, c])
		n.append_array([na, nb, nc])


## Ruudukko: g[i] on rengas (PackedVector3Array, kaikissa sama pistemäärä). Rengas kiertyy umpeen, ja kierto_i sulkee myös
## polun (rengas, kehä). Ulkopuoli päätellään renkaan kiertosuunnasta polun suuntaan nähden. Normaali on niiden viereisten
## tahkojen keskiarvo, joiden kulma tahkoon on alle taite. raita = toinen materiaali: kaksi riviä mat, kaksi raita jne.
## sisaan = pinta näkyy renkaan sisäpuolelta (aukon seinä).
func hila(g: Array, mat: Material, kierto_i := false, taite := TAITE, raita: Material = null, sisaan := false) -> void:
	var ni := g.size()
	var nj: int = (g[0] as PackedVector3Array).size()
	var r: Array = []
	for q: PackedVector3Array in g:
		r.append(tf * q)
	var fi := ni if kierto_i else ni - 1
	var suunta := 0.0
	var fn: Array = []
	for i in fi:
		var a: PackedVector3Array = r[i]
		var b: PackedVector3Array = r[(i + 1) % ni]
		var rivi := PackedVector3Array()
		var ala := Vector3.ZERO
		var siirto := Vector3.ZERO
		for j in nj:
			var j1 := (j + 1) % nj
			rivi.append((a[j1] - b[j]).cross(b[j1] - a[j]))
			ala += (a[j] - a[0]).cross(a[j1] - a[0])
			siirto += b[j] - a[j]
		suunta += ala.dot(siirto)
		fn.append(rivi)
	var merkki := 1.0 if (suunta >= 0.0) != sisaan else -1.0
	for i in fi:
		var rivi: PackedVector3Array = fn[i]
		for j in nj:
			rivi[j] = rivi[j].normalized() * merkki
		fn[i] = rivi
	var raja := cos(deg_to_rad(taite))
	var o := _pinta(mat)
	for i in fi:
		if raita != null:
			o = _pinta(raita if (i / 2) % 2 == 1 else mat)
		var a: PackedVector3Array = r[i]
		var b: PackedVector3Array = r[(i + 1) % ni]
		for j in nj:
			var f: Vector3 = fn[i][j]
			if f == Vector3.ZERO:
				continue
			var j1 := (j + 1) % nj
			var n: Array[Vector3] = [f, f, f, f]
			for k in 4:  # nurkat: (i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)
				var di := -1 if k < 2 else 1
				var dj := -1 if (k == 0 or k == 3) else 1
				var i2 := i + di
				if kierto_i:
					i2 = (i2 + fi) % fi
				var j2 := (j + dj + nj) % nj
				var f1: Vector3 = fn[i][j2]
				if f1.dot(f) > raja:
					n[k] += f1
				if i2 >= 0 and i2 < fi:
					var f2: Vector3 = fn[i2][j]
					if f2.dot(f) > raja:
						n[k] += f2
					var f3: Vector3 = fn[i2][j2]
					if f3.dot(f) > raja:
						n[k] += f3
				n[k] = n[k].normalized()
			if a[j] != a[j1]:
				_kolmio(o, a[j], a[j1], b[j1], n[0], n[1], n[2])
			if b[j] != b[j1]:
				_kolmio(o, a[j], b[j1], b[j], n[0], n[2], n[3])


## Avoin pinta: g[i] on pisterivi (kaikissa sama määrä), eikä rivi kierry umpeen (runkolevy, kansi, lasi). ulos = suunta, jonne
## pinta keskimäärin näkyy. Normaalit pehmenevät kuten hila():ssa. Kaksipuolinen vain, jos materiaali on.
func avoin(g: Array, mat: Material, ulos: Vector3, taite := TAITE) -> void:
	var fi := g.size() - 1
	var nj: int = (g[0] as PackedVector3Array).size()
	var fj := nj - 1
	var r: Array = []
	for q: PackedVector3Array in g:
		r.append(tf * q)
	var fn: Array = []
	var summa := Vector3.ZERO
	for i in fi:
		var a: PackedVector3Array = r[i]
		var b: PackedVector3Array = r[i + 1]
		var rivi := PackedVector3Array()
		for j in fj:
			var f := (a[j + 1] - b[j]).cross(b[j + 1] - a[j])
			summa += f
			rivi.append(f)
		fn.append(rivi)
	var merkki := 1.0 if summa.dot(tf.basis * ulos) >= 0.0 else -1.0
	for i in fi:
		var rivi: PackedVector3Array = fn[i]
		for j in fj:
			rivi[j] = rivi[j].normalized() * merkki
		fn[i] = rivi
	var raja := cos(deg_to_rad(taite))
	var o := _pinta(mat)
	for i in fi:
		var a: PackedVector3Array = r[i]
		var b: PackedVector3Array = r[i + 1]
		for j in fj:
			var f: Vector3 = fn[i][j]
			if f == Vector3.ZERO:
				continue
			var n: Array[Vector3] = [f, f, f, f]
			for k in 4:  # nurkat: (i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)
				var i2 := i + (-1 if k < 2 else 1)
				var j2 := j + (-1 if (k == 0 or k == 3) else 1)
				for q: Vector2i in [Vector2i(i, j2), Vector2i(i2, j), Vector2i(i2, j2)]:
					if q.x < 0 or q.x >= fi or q.y < 0 or q.y >= fj:
						continue
					var f1: Vector3 = fn[q.x][q.y]
					if f1.dot(f) > raja:
						n[k] += f1
				n[k] = n[k].normalized()
			if a[j] != a[j + 1]:
				_kolmio(o, a[j], a[j + 1], b[j + 1], n[0], n[1], n[2])
			if b[j] != b[j + 1]:
				_kolmio(o, a[j], b[j + 1], b[j], n[0], n[2], n[3])


## Umpinainen pääty: rengas kolmioidaan omassa tasossaan (kelpaa myös kovera muoto). ulos = normaalin suunta.
func kansi(rengas: PackedVector3Array, ulos: Vector3, mat: Material) -> void:
	var n := (tf.basis * ulos).normalized()
	var x := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := n.cross(x)
	var q: PackedVector3Array = tf * rengas
	var tasossa := PackedVector2Array()
	for p in q:
		tasossa.append(Vector2(p.dot(x), p.dot(y)))
	var idx := Geometry2D.triangulate_polygon(tasossa)
	if idx.is_empty():
		push_error("Muoto.kansi: reuna leikkaa itsensä, pääty jää auki (%d pistettä)" % rengas.size())
	var o := _pinta(mat)
	for k in range(0, idx.size(), 3):
		_kolmio(o, q[idx[k]], q[idx[k + 1]], q[idx[k + 2]], n, n, n)


## Rengas: superellipsi keskipisteen ympärillä. x ja y = puoliakselit vektoreina, y_ala = alapuolen puoliakseli (oletus -y),
## eks 2 = ellipsi, 4 = pyöristetty laatikko.
static func soikio(kesk: Vector3, x: Vector3, y: Vector3, n := 16, eks := 2.0, y_ala := Vector3.INF) -> PackedVector3Array:
	var out := PackedVector3Array()
	var ya := -y if y_ala == Vector3.INF else y_ala
	for k in n:
		var a := TAU * (k + 0.5) / n
		var c := cos(a)
		var s := sin(a)
		var cx := signf(c) * pow(absf(c), 2.0 / eks)
		var sy := pow(absf(s), 2.0 / eks)
		out.append(kesk + x * cx + (y if s >= 0.0 else ya) * sy)
	return out


## Kappale poikkileikkauksista (renkaat samassa järjestyksessä), päädyt umpeen.
func loft(renkaat: Array, mat: Material, paadyt := true, taite := TAITE, raita: Material = null) -> void:
	hila(renkaat, mat, false, taite, raita)
	if paadyt:
		for e in [0, renkaat.size() - 1]:
			var r: PackedVector3Array = renkaat[e]
			var naapuri: PackedVector3Array = renkaat[1 if e == 0 else renkaat.size() - 2]
			kansi(r, _keski(r) - _keski(naapuri), mat)


static func _keski(r: PackedVector3Array) -> Vector3:
	var s := Vector3.ZERO
	for p in r:
		s += p
	return s / r.size()


## Kappale sivukuvasta: poikkileikkaukset z:n mukaan. osat = [[z, y_ylä, y_ala, puolileveys], ...] eteen tai taakse kulkien.
func runko(osat: Array, mat: Material, n := 20, eks := 3.0, ex := 0.0) -> void:
	var r := []
	for s: Array in osat:
		var kesk := (float(s[1]) + float(s[2])) / 2.0
		r.append(soikio(Vector3(ex, kesk, s[0]), Vector3(s[3], 0, 0), Vector3(0, float(s[1]) - kesk, 0), n, eks))
	loft(r, mat)


## Pyörähdyskappale akselin a -> b ympäri: profiili = [Vector2(säde, matka a:sta metreinä), ...]. Umpinainen, jos ensimmäinen ja
## viimeinen säde ovat 0 (muuten pääty jää auki).
func sorvi(a: Vector3, suunta: Vector3, profiili: Array, mat: Material, seg := 16, taite := TAITE) -> void:
	var ak := suunta.normalized()
	var x := ak.cross(Vector3.UP if absf(ak.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := ak.cross(x)
	var r := []
	for p: Vector2 in profiili:
		var q := PackedVector3Array()
		for k in seg:
			var an := TAU * k / seg
			q.append(a + ak * p.y + (x * cos(an) + y * sin(an)) * p.x)
		r.append(q)
	hila(r, mat, false, taite)


## Suora lieriö tai kartio, päädyt umpeen.
func tanko(a: Vector3, b: Vector3, r0: float, mat: Material, r1 := -1.0, seg := 10) -> void:
	var l := a.distance_to(b)
	var rb := r0 if r1 < 0.0 else r1
	sorvi(a, b - a, [Vector2(0, 0), Vector2(r0, 0), Vector2(rb, l), Vector2(0, l)], mat, seg)


## Catmull-Rom-käyrä pisteiden kautta.
static func kaari(pts: Array, sub := 5) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in pts.size() - 1:
		var p0: Vector3 = pts[maxi(i - 1, 0)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		for k in sub:
			var t := float(k) / sub
			out.append(0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	out.append(pts[-1])
	return out


## Taivutettu putki pisteiden kautta. r = säde tai Callable(0..1) -> säde. sub = välipisteitä pisteväliä kohden (1 = suorat osat).
func putki(pts: Array, r: Variant, mat: Material, seg := 8, sub := 5, umpi := false) -> void:
	var p := kaari(pts, sub) if sub > 1 else PackedVector3Array(pts)
	var n := p.size()
	var renkaat := []
	var nrm := Vector3.UP
	for i in n:
		var ed := (i - 1 + n) % n if umpi else maxi(i - 1, 0)
		var se := (i + 1) % n if umpi else mini(i + 1, n - 1)
		var tan := (p[se] - p[ed]).normalized()
		if i == 0 and absf(tan.dot(nrm)) > 0.9:
			nrm = Vector3.RIGHT
		nrm = (nrm - tan * nrm.dot(tan)).normalized()
		var bin := tan.cross(nrm)
		var sade: float = (r as Callable).call(float(i) / (n - 1)) if r is Callable else float(r)
		var q := PackedVector3Array()
		for k in seg:
			var an := TAU * k / seg
			q.append(p[i] + (nrm * cos(an) + bin * sin(an)) * sade)
		renkaat.append(q)
	if umpi:
		hila(renkaat, mat, true, 60.0)
	else:
		loft(renkaat, mat, true, 60.0)


## Sama putki molemmille puolille (x peilattuna).
func putket(pts: Array, r: Variant, mat: Material, seg := 8, sub := 5) -> void:
	putki(pts, r, mat, seg, sub)
	putki(pts.map(func(q: Vector3) -> Vector3: return Vector3(-q.x, q.y, q.z)), r, mat, seg, sub)


## Kierrejousi a:sta b:hen.
func jousi(a: Vector3, b: Vector3, sade: float, lanka: float, kierroksia: float, mat: Material) -> void:
	var ak := (b - a).normalized()
	var x := ak.cross(Vector3.RIGHT).normalized()
	var y := ak.cross(x)
	var pts := []
	var n := int(kierroksia * 9.0)
	for k in n + 1:
		var an := TAU * kierroksia * k / n
		pts.append(a.lerp(b, float(k) / n) + (x * cos(an) + y * sin(an)) * sade)
	putki(pts, lanka, mat, 5, 1)


# --- Silhuetit (sivukuva Vector2(z, y)) -----------------------------------------------------------------------------

## Monikulmion nurkat pyöristettyinä: pts = [Vector2 tai [Vector2, säde], ...], r = oletussäde.
static func pyorista(pts: Array, r := 0.02, askel := 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	var p := pts.map(func(q: Variant) -> Vector2: return q[0] if q is Array else q)
	for i in n:
		var a: Vector2 = p[(i - 1 + n) % n]
		var b: Vector2 = p[i]
		var c: Vector2 = p[(i + 1) % n]
		var rr: float = pts[i][1] if pts[i] is Array else r
		var u := (a - b).normalized()
		var v := (c - b).normalized()
		var puoli := acos(clampf(u.dot(v), -1.0, 1.0)) / 2.0
		if rr <= 0.0 or puoli > PI / 2.0 - 0.02:
			out.append(b)
			continue
		var t := minf(rr / tan(puoli), minf(a.distance_to(b), c.distance_to(b)) * 0.49)
		var kesk := b + (u + v).normalized() * (t / cos(puoli))  # ympyränkaari: säde ei alita annettua (levy sisentää reunaa)
		var alku := b + u * t - kesk
		var kierto := alku.angle_to(b + v * t - kesk)
		for k in askel + 1:
			out.append(kesk + alku.rotated(kierto * k / askel))
	return out


## Ympyrän kaaren pisteet: kulma +Z:sta (taakse) ylöspäin, astetta.
static func kaarre(kesk: Vector2, r: float, a0: float, a1: float, n := 12) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in n + 1:
		var a := deg_to_rad(lerpf(a0, a1, float(k) / n))
		out.append(kesk + Vector2(cos(a), sin(a)) * r)
	return out


## Silhuetti paksuutena: piiri sivukuvana, puolileveys (luku tai Callable(Vector2) -> luku) ja reunan pyöristys. x = keskikohta.
func levy(piiri: PackedVector2Array, puolileveys: Variant, pyoristys: float, mat: Material, x := 0.0, askel := 3) -> void:
	var n := piiri.size()
	var ala := 0.0
	for i in n:
		ala += piiri[i].cross(piiri[(i + 1) % n])
	var ulos := 1.0 if ala > 0.0 else -1.0
	var norm := PackedVector2Array()
	for i in n:
		var e0 := (piiri[i] - piiri[(i - 1 + n) % n]).normalized()
		var e1 := (piiri[(i + 1) % n] - piiri[i]).normalized()
		var m := Vector2(e0.y + e1.y, -e0.x - e1.x) * ulos / 2.0
		norm.append(m / maxf(m.length_squared(), 0.35))
	var renkaat := []
	for puoli: float in [-1.0, 1.0]:
		for k in askel + 1:
			var a := PI / 2.0 * (float(k) if puoli < 0.0 else float(askel - k)) / askel
			var sisaan := pyoristys * (1.0 - sin(a))
			var q := PackedVector3Array()
			for i in n:
				var w: float = (puolileveys as Callable).call(piiri[i]) if puolileveys is Callable else float(puolileveys)
				var p := piiri[i] - norm[i] * sisaan
				q.append(Vector3(x + puoli * maxf(w - pyoristys * (1.0 - cos(a)), 0.0005), p.y, p.x))
			renkaat.append(q)
	hila(renkaat, mat, false, 50.0)
	kansi(renkaat[0], Vector3.LEFT, mat)
	kansi(renkaat[-1], Vector3.RIGHT, mat)


## Kyljen puolileveys kohdassa p = (z, y) kappaleessa, joka on tehty samoilla osilla runko():lla (tarrojen pohja).
static func kylki(osat: Array, eks: float, p: Vector2) -> float:
	var i := 1
	while i < osat.size() - 1 and p.x > float(osat[i][0]):
		i += 1
	var a: Array = osat[i - 1]
	var b: Array = osat[i]
	var t := clampf((p.x - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001), 0.0, 1.0)
	var yla := lerpf(a[1], b[1], t)
	var ala := lerpf(a[2], b[2], t)
	var u := clampf(absf(p.y - (yla + ala) / 2.0) / maxf((yla - ala) / 2.0, 0.0001), 0.0, 1.0)
	return lerpf(a[3], b[3], t) * pow(1.0 - pow(u, eks), 1.0 / eks)


## Tarra tai koristelevy kyljen pinnan mukaan molemmille puolille: ala ja yla = reunat (z, y) samassa järjestyksessä,
## w(p) = kyljen puolileveys, irti = etäisyys pinnasta.
func tarra(ala: PackedVector2Array, yla: PackedVector2Array, w: Callable, mat: Material, irti := 0.0012, m := 6) -> void:
	var o := _pinta(mat)
	for sx: float in [-1.0, 1.0]:
		var pts := []
		var nrm := []
		for i in ala.size():
			var q := PackedVector3Array()
			var n := PackedVector3Array()
			for k in m + 1:
				var p := ala[i].lerp(yla[i], float(k) / m)
				var x: float = w.call(p)
				var d := 0.002
				var dz: float = ((w.call(p + Vector2(d, 0)) as float) - (w.call(p - Vector2(d, 0)) as float)) / (2.0 * d)
				var dy: float = ((w.call(p + Vector2(0, d)) as float) - (w.call(p - Vector2(0, d)) as float)) / (2.0 * d)
				q.append(tf * Vector3(sx * (x + irti), p.y, p.x))
				n.append((tf.basis * Vector3(sx, -dy, -dz)).normalized())
			pts.append(q)
			nrm.append(n)
		for i in ala.size() - 1:
			for k in m:
				_kolmio(o, pts[i][k], pts[i + 1][k], pts[i + 1][k + 1], nrm[i][k], nrm[i + 1][k], nrm[i + 1][k + 1])
				_kolmio(o, pts[i][k], pts[i + 1][k + 1], pts[i][k + 1], nrm[i][k], nrm[i + 1][k + 1], nrm[i][k + 1])


## Pyöristetty kenttä tarraksi: keskilinja a -> b (z, y), puolikorkeus h0 -> h1, päät superellipsinä (eks). Palauttaa [ala, yla].
static func kentta(a: Vector2, b: Vector2, h0: float, h1: float, eks := 5.0, n := 24) -> Array:
	var ala := PackedVector2Array()
	var yla := PackedVector2Array()
	for i in n + 1:
		var t := 0.5 - 0.5 * cos(PI * i / n)  # tiheämmin päissä
		var h := lerpf(h0, h1, t) * pow(maxf(1.0 - pow(absf(2.0 * t - 1.0), eks), 0.0), 1.0 / eks)
		var c := a.lerp(b, t)
		ala.append(c - Vector2(0, h))
		yla.append(c + Vector2(0, h))
	return [ala, yla]


## Lokasuoja: kaareva kouru polun (z, y) mukaan. lev = puolileveys ja syv = laidan syvyys (luku tai Callable(0..1)). Kuperan
## puolen on oltava polun vasemmalla (edestä taakse kuljettaessa ylhäällä).
func kouru(polku: PackedVector2Array, lev: Variant, syv: Variant, mat: Material, paksuus := 0.004) -> void:
	var renkaat := []
	var n := polku.size()
	for i in n:
		var t := float(i) / (n - 1)
		var w: float = (lev as Callable).call(t) if lev is Callable else float(lev)
		var d: float = (syv as Callable).call(t) if syv is Callable else float(syv)
		var e := (polku[mini(i + 1, n - 1)] - polku[maxi(i - 1, 0)]).normalized()
		var u := Vector2(-e.y, e.x)  # kohti kuperaa puolta
		var q := PackedVector3Array()
		var ulko := [Vector2(-w, -d), Vector2(-w, -0.45 * minf(w, d)), Vector2(-0.8 * w, -0.14 * minf(w, d)), Vector2(-0.42 * w, 0.0),
			Vector2(0.42 * w, 0.0), Vector2(0.8 * w, -0.14 * minf(w, d)), Vector2(w, -0.45 * minf(w, d)), Vector2(w, -d)]
		for p: Vector2 in ulko:
			var c := polku[i] + u * p.y
			q.append(Vector3(p.x, c.y, c.x))
		for k in range(7, -1, -1):
			var p: Vector2 = ulko[k]
			var c := polku[i] + u * (p.y - (paksuus if k > 0 and k < 7 else 0.0))
			q.append(Vector3(p.x - signf(p.x) * paksuus, c.y, c.x))
		renkaat.append(q)
	hila(renkaat, mat, false, 50.0)
	kansi(renkaat[0], _keski(renkaat[0]) - _keski(renkaat[1]), mat)
	kansi(renkaat[-1], _keski(renkaat[-1]) - _keski(renkaat[-2]), mat)


# --- Pinnapyörä -----------------------------------------------------------------------------------------------------

## Pyörä origossa, akseli X. r = säde renkaan pinnasta, g = renkaan paksuuden puolikas. m = {"kumi", "vanne", "pinna", "napa"}
## (materiaalit). o: pinnoja (32), napa_r (0,03), napa_l (navan puolipituus 0,035), nappulat (0 = tiekuvio), pinna_r (0,0011).
func pyora(r: float, g: float, m: Dictionary, o := {}) -> void:
	var seg: int = o.get("seg", 40)
	var rc := r - g  # renkaan poikkileikkauksen keskikohta
	var kumi := []
	var vanne := []
	var vr := rc - g * 0.72  # vanteen ulkoreuna
	for i in seg:
		var a := TAU * i / seg
		var u := Vector3(0, cos(a), sin(a))
		var q := PackedVector3Array()
		for k in 12:
			var b := TAU * k / 12.0
			var ulos := cos(b)
			q.append(u * (rc + ulos * g * (1.0 if absf(ulos) < 0.9 else 0.96)) + Vector3(sin(b) * g * 0.95, 0, 0))
		kumi.append(q)
		var w := g * 0.72
		var s := PackedVector3Array()
		for p: Vector2 in [Vector2(-w, 0.004), Vector2(-w, -0.006), Vector2(-w * 0.55, -0.011), Vector2(w * 0.55, -0.011), Vector2(w, -0.006), Vector2(w, 0.004)]:
			s.append(u * (vr + p.y) + Vector3(p.x, 0, 0))
		vanne.append(s)
	hila(kumi, m.kumi, true, 60.0)
	hila(vanne, m.vanne, true, 35.0)
	var nap: int = o.get("nappulat", 0)
	for i in nap:  # nappularengas: vuorotellen keski- ja reunapalat
		var a := TAU * i / nap
		var u := Vector3(0, cos(a), sin(a))
		var v := Vector3(0, -sin(a), cos(a))
		for x: float in ([0.0] if i % 2 == 0 else [-0.68, 0.68]):
			var c := u * (rc + g * (0.98 if x == 0.0 else 0.72)) + Vector3(x * g, 0, 0)
			var ylos := (u if x == 0.0 else (u * 0.75 + Vector3(signf(x) * 0.66, 0, 0)).normalized())
			var sivu := v.cross(ylos)
			var pit := PI * r / nap * 0.62
			var pala := []
			for h: float in [-0.004, 0.007]:
				pala.append(PackedVector3Array([c + ylos * h + sivu * g * 0.36 + v * pit, c + ylos * h - sivu * g * 0.36 + v * pit,
					c + ylos * h - sivu * g * 0.36 - v * pit, c + ylos * h + sivu * g * 0.36 - v * pit]))
			hila(pala, m.kumi, false, 10.0)
			kansi(pala[1], ylos, m.kumi)
	var nr: float = o.get("napa_r", 0.03)
	var nl: float = o.get("napa_l", 0.035)
	sorvi(Vector3(-nl - 0.012, 0, 0), Vector3.RIGHT, [Vector2(0, 0), Vector2(0.009, 0), Vector2(0.009, 0.012), Vector2(nr, 0.013), Vector2(nr, 0.018),
		Vector2(nr * 0.8, 0.022), Vector2(nr * 0.8, 2.0 * nl + 0.002), Vector2(nr, 2.0 * nl + 0.006), Vector2(nr, 2.0 * nl + 0.011),
		Vector2(0.009, 2.0 * nl + 0.012), Vector2(0.009, 2.0 * nl + 0.024), Vector2(0, 2.0 * nl + 0.024)], m.napa, 20)
	var pn: int = o.get("pinnoja", 32)
	var pr: float = o.get("pinna_r", 0.0011)
	for i in pn:  # ristiin pinnattu: joka toinen eri laidasta, parit eri suuntiin
		var laita := -1.0 if i % 2 == 0 else 1.0
		var a := TAU * (i + 0.5) / pn
		var b := a + (0.75 if (i / 2) % 2 == 0 else -0.75)
		_pinna(Vector3(laita * (nl - 0.002), cos(b) * nr * 0.92, sin(b) * nr * 0.92), Vector3(laita * g * 0.12, cos(a) * (vr - 0.01), sin(a) * (vr - 0.01)), pr, m.pinna)


func _pinna(a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var t := (b - a).normalized()
	var x := t.cross(Vector3.RIGHT).normalized()
	var y := t.cross(x)
	var g := []
	for p: Vector3 in [a, b]:
		g.append(PackedVector3Array([p + x * r, p + (y * 0.866 - x * 0.5) * r, p + (-y * 0.866 - x * 0.5) * r]))
	hila(g, mat, false, 180.0)
