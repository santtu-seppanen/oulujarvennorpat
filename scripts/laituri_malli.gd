extends RefCounted
## Happy Beachin venelaiturin näkyvät osat (happybeach.gd _harbor) Muodolla (muoto.gd), muskeliveneen mallin tapaan:
## lankkukansi, pyöreät paalut hattuineen ja ristituet, reunapalkit, köysikaide, pollarit, knaapit, rengaslepuuttajat
## ketjuineen, tikkaat, pelastusrengas, lyhtypylväät, köysikieppi, soutuvene airoineen ja poijut. Törmäyskappaleet ovat
## happybeach.gd:ssä. Koordinaatit ovat laiturin kehyksen (a, y, b); muskeliveneen itäkylki (a > ja) pidetään vapaana
## kaiteesta.

const B := preload("res://scripts/build.gd")
const Muoto := preload("res://scripts/muoto.gd")

const LANKKU := 0.19  # lankun leveys, rako 1,2 cm
const PUUT := [Color(0.60, 0.48, 0.34), Color(0.55, 0.44, 0.31), Color(0.64, 0.53, 0.39), Color(0.52, 0.43, 0.33), Color(0.58, 0.50, 0.40)]
const TUMMA := Color(0.33, 0.25, 0.17)
const PAALU := Color(0.29, 0.22, 0.16)
const TERAS := Color(0.34, 0.36, 0.39)
const SINKKI := Color(0.66, 0.68, 0.70)
const KOYSI := Color(0.82, 0.76, 0.60)
const KUMI := Color(0.06, 0.06, 0.065)


## P: (a, y, b) -> parentin piste. water = vedenpinta, ground: (a, b) -> pohjan korkeus. Palauttaa lyhtyjen paikat.
static func rakenna(parent: Node3D, P: Callable, ja: float, b0: float, reach: float, dy: float, water: float, ground: Callable) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 815
	var m := Muoto.new()      # rakenne: näkyy kauas
	var pieni := Muoto.new()  # helat ja köydet
	var end := b0 + reach
	var hw := 1.2
	var tumma := B.mat(TUMMA)

	# Kansi: poikkilankut käytävällä ja T-päässä.
	var b := b0 + LANKKU * 0.5
	while b < end - 1.5:
		_lankku(m, P, ja, dy, b, hw * 2.0 - rng.randf() * 0.04, rng)
		b += LANKKU + 0.012
	b = end - 1.5 + LANKKU * 0.5
	while b < end + 0.1:
		_lankku(m, P, ja, dy, b, 12.0 - rng.randf() * 0.05, rng)
		b += LANKKU + 0.012

	# Niskat kannen alla ja reunapalkit.
	for a: float in [ja - hw + 0.04, ja, ja + hw - 0.04]:
		_palkki(m, P.call(a, dy - 0.17, b0), P.call(a, dy - 0.17, end - 1.45), 0.09, 0.22, tumma)
	for bb: float in [end - 1.45, end + 0.05]:
		_palkki(m, P.call(ja - 5.96, dy - 0.15, bb), P.call(ja + 5.96, dy - 0.15, bb), 0.09, 0.22, tumma)
	for a: float in [ja - 5.96, ja + 5.96]:
		_palkki(m, P.call(a, dy - 0.15, end - 1.45), P.call(a, dy - 0.15, end + 0.05), 0.09, 0.22, tumma)

	# Paalut pohjaan, poikkipalkit ja ristituet.
	var rivit := []
	b = b0 + 0.3
	while b < end - 2.0:
		rivit.append(b)
		b += 3.5
	for pb: float in rivit:
		for s: float in [-1.0, 1.0]:
			_paalu(m, pieni, P, ja + s * (hw - 0.1), pb, dy - 0.05, water, ground)
		_palkki(m, P.call(ja - hw, dy - 0.33, pb), P.call(ja + hw, dy - 0.33, pb), 0.1, 0.12, tumma)
		if ground.call(ja, pb) < water - 0.2:
			for s: float in [-1.0, 1.0]:
				m.tanko(P.call(ja - s * (hw - 0.14), dy - 0.36, pb + 0.09 * s), P.call(ja + s * (hw - 0.14), water - 0.25, pb + 0.09 * s), 0.035, tumma, -1.0, 6)
	for a: float in [8.2, 11.0, 14.0, 17.0, 19.8]:
		for pb: float in [end - 1.35, end - 0.05]:
			_paalu(m, pieni, P, a, pb, dy - 0.05, water, ground)

	_kaide(m, pieni, P, ja - 1.1, b0 + 2.0, end - 1.8, dy)

	# Pollarit veneen puolella (köydet: muskelivene.gd, happybeach.jetty_mooring) ja knaapit T-päässä.
	var te := B.mat(TERAS)
	for pb: float in [54.8, 57.2, 59.4]:
		var p: Vector3 = P.call(ja + 1.0, dy, pb)
		pieni.sorvi(p, Vector3.UP, [Vector2(0, 0), Vector2(0.15, 0), Vector2(0.15, 0.025), Vector2(0.085, 0.045), Vector2(0.075, 0.25),
			Vector2(0.13, 0.31), Vector2(0.135, 0.35), Vector2(0.09, 0.385), Vector2(0, 0.395)], te, 18)
	for a: float in [9.6, 11.8, 16.6, 18.8]:
		_knaapi(pieni, P.call(a, dy, end - 0.14), Vector3.RIGHT)

	# Rengaslepuuttajat ketjuineen itäkyljessä.
	for fb: float in [53.2, 55.8, 58.4]:
		var c: Vector3 = P.call(ja + hw + 0.09, dy - 0.36, fb)
		var rengas := []
		for i in 24:
			var t := TAU * i / 24.0
			rengas.append(c + Vector3(0, sin(t) * 0.22, cos(t) * 0.22))
		pieni.putki(rengas, 0.085, B.mat(KUMI), 10, 1, true)
		for s: float in [-1.0, 1.0]:
			pieni.putki([P.call(ja + hw - 0.02, dy + 0.01, fb + s * 0.2), P.call(ja + hw + 0.08, dy - 0.02, fb + s * 0.19), c + Vector3(0.04, 0.17, -s * 0.15)],
				0.012, B.mat(SINKKI), 5, 4)

	_tikkaat(pieni, P, ja - 6.02, end - 0.7, dy, water)
	_rengas(m, pieni, P, ja - 1.1, b0 + 3.0, dy)

	# Köysikieppi T-päässä.
	var kieppi := []
	for i in 80:
		var t := TAU * i / 20.0
		var r := 0.28 - 0.0022 * i
		kieppi.append(P.call(ja - 3.6 + cos(t) * r, dy + 0.022 + 0.0004 * i, end - 0.75 + sin(t) * r))
	pieni.putki(kieppi, 0.018, B.mat(KOYSI), 6, 1)

	# Lyhtypylväät: kaareva varsi ja hattu; lamput lisää happybeach.gd (iltaisin päällä).
	var lamput := []
	for lb: float in [b0 + 6.0, end - 0.3]:
		var a := ja - 1.12
		var musta := B.mat(Color(0.14, 0.15, 0.17))
		m.sorvi(P.call(a, dy, lb), Vector3.UP, [Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 0.04), Vector2(0.055, 0.12), Vector2(0.04, 2.6), Vector2(0, 2.6)], musta, 12)
		m.putki([P.call(a, dy + 2.55, lb), P.call(a, dy + 2.98, lb), P.call(a + 0.18, dy + 3.14, lb), P.call(a + 0.34, dy + 3.04, lb)], 0.028, musta, 8, 6)
		pieni.sorvi(P.call(a + 0.34, dy + 2.9, lb), Vector3.UP, [Vector2(0, 0.17), Vector2(0.05, 0.16), Vector2(0.19, 0.08), Vector2(0.2, 0.06), Vector2(0, 0.06)], musta, 16)
		lamput.append(P.call(a + 0.34, dy + 2.9, lb))

	_soutuvene(m, pieni, P, ja - 2.7, b0 + 8.0, water, dy)

	# Uimapoijut ankkuriköysineen ja väliköysi.
	var edellinen := Vector3.INF
	for i in 4:
		var p: Vector3 = P.call(ja - 9.0, water + 0.04, b0 + 3.0 + i * 4.0)
		m.sorvi(p - Vector3(0, 0.2, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.14, 0.04), Vector2(0.21, 0.14), Vector2(0.21, 0.24), Vector2(0.14, 0.36), Vector2(0.03, 0.4), Vector2(0, 0.4)],
			B.mat(Color(0.95, 0.3, 0.1) if i % 2 == 0 else Color(0.95, 0.95, 0.92)), 14)
		if edellinen != Vector3.INF:
			pieni.putki([edellinen, edellinen.lerp(p, 0.5) - Vector3(0, 0.06, 0), p], 0.012, B.mat(KOYSI), 5, 8)
		edellinen = p

	m.solmu(parent, "Laituri").visibility_range_end = 600.0
	var mi := pieni.solmu(parent, "LaiturinHelat")
	mi.visibility_range_end = 90.0
	return lamput


## Särmistä pyöristetty palkki pisteestä a pisteeseen b (vaaka): leveys w, korkeus h.
static func _palkki(m: Muoto, a: Vector3, b: Vector3, w: float, h: float, mat: Material) -> void:
	var d := b - a
	var l := d.length()
	m.tf = Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), (a + b) * 0.5)
	m.runko([[-l * 0.5, h * 0.5, -h * 0.5, w * 0.5], [l * 0.5, h * 0.5, -h * 0.5, w * 0.5]], mat, 16, 9.0)
	m.tf = Transform3D.IDENTITY


## Kansilankku a-suunnassa; pinta korkeudella dy, sävy ja korkeus vaihtelevat hieman.
static func _lankku(m: Muoto, P: Callable, a: float, dy: float, b: float, pituus: float, rng: RandomNumberGenerator) -> void:
	var y := dy - 0.024 + rng.randf_range(-0.002, 0.002)
	_palkki(m, P.call(a - pituus * 0.5, y, b), P.call(a + pituus * 0.5, y, b), LANKKU, 0.048, B.mat(PUUT[rng.randi() % PUUT.size()]))


static func _paalu(m: Muoto, pieni: Muoto, P: Callable, a: float, b: float, top: float, water: float, ground: Callable) -> void:
	var y0 := minf(ground.call(a, b), water) - 0.6
	m.tanko(P.call(a, y0, b), P.call(a, top, b), 0.11, B.mat(PAALU), 0.095, 12)
	if ground.call(a, b) < water:  # levän tummentama vyö vesirajassa
		m.tanko(P.call(a, water - 0.25, b), P.call(a, water + 0.09, b), 0.114, B.mat(Color(0.13, 0.15, 0.08)), -1.0, 12)
	pieni.tanko(P.call(a, top - 0.3, b), P.call(a, top - 0.24, b), 0.107, B.mat(SINKKI), -1.0, 12)


## Kaidepylväät hattuineen ja kaksi notkuvaa köyttä.
static func _kaide(m: Muoto, pieni: Muoto, P: Callable, a: float, b0: float, b1: float, dy: float) -> void:
	var n := maxi(1, roundi((b1 - b0) / 2.4))
	for i in n + 1:
		var b := lerpf(b0, b1, float(i) / n)
		m.tanko(P.call(a, dy - 0.2, b), P.call(a, dy + 1.0, b), 0.06, B.mat(TUMMA), 0.052, 10)
		pieni.sorvi(P.call(a, dy + 0.99, b), Vector3.UP, [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.07, 0.025), Vector2(0.045, 0.06), Vector2(0, 0.075)], B.mat(SINKKI), 14)
		if i == n:
			break
		var c := lerpf(b0, b1, float(i + 1) / n)
		for y: float in [0.9, 0.52]:
			pieni.putki([P.call(a, dy + y, b), P.call(a, dy + y - 0.09, (b + c) * 0.5), P.call(a, dy + y, c)], 0.022, B.mat(KOYSI), 7, 8)


static func _knaapi(m: Muoto, p: Vector3, d: Vector3) -> void:
	var mat := B.mat(TERAS)
	for s: float in [-1.0, 1.0]:
		m.tanko(p + d * (0.05 * s), p + d * (0.05 * s) + Vector3(0, 0.07, 0), 0.022, mat, -1.0, 8)
	m.putki([p - d * 0.17 + Vector3(0, 0.095, 0), p - d * 0.07 + Vector3(0, 0.08, 0), p + d * 0.07 + Vector3(0, 0.08, 0), p + d * 0.17 + Vector3(0, 0.095, 0)], 0.02, mat, 8, 5)


## Uimatikkaat T-pään länsipäässä: kaarevat käsijohteet ja askelmat veteen.
static func _tikkaat(m: Muoto, P: Callable, a: float, b: float, dy: float, water: float) -> void:
	var mat := B.mat(SINKKI)
	for s: float in [-0.26, 0.26]:
		m.putki([P.call(a + 0.3, dy, b + s), P.call(a + 0.27, dy + 0.62, b + s), P.call(a + 0.08, dy + 0.85, b + s), P.call(a - 0.08, dy + 0.62, b + s),
			P.call(a - 0.1, dy, b + s), P.call(a - 0.1, water - 0.65, b + s)], 0.024, mat, 8, 6)
	for i in 4:
		var y := dy - 0.25 - i * 0.29
		m.tanko(P.call(a - 0.1, y, b - 0.26), P.call(a - 0.1, y, b + 0.26), 0.02, mat, -1.0, 8)


## Pelastusrengas omassa telineessään, neljä valkoista vyötä.
static func _rengas(m: Muoto, pieni: Muoto, P: Callable, a: float, b: float, dy: float) -> void:
	m.tanko(P.call(a, dy, b), P.call(a, dy + 1.75, b), 0.045, B.mat(SINKKI), -1.0, 10)
	var c: Vector3 = P.call(a + 0.1, dy + 1.35, b)
	for k in 8:
		var kaari := []
		for i in 7:
			var t := TAU * (k + i / 6.0) / 8.0
			kaari.append(c + Vector3(0, sin(t) * 0.29, cos(t) * 0.29))
		pieni.putki(kaari, 0.065, B.mat(Color(0.95, 0.96, 0.92) if k % 2 == 1 else Color(0.93, 0.3, 0.07)), 10, 1)


## Puinen soutuvene laiturin länsikyljessä: kaareva runko, partaat, teljot, airot ja kiinnitysköysi.
static func _soutuvene(m: Muoto, pieni: Muoto, P: Callable, a: float, b: float, water: float, dy: float) -> void:
	var c: Vector3 = P.call(a, water, b)
	var tf := Transform3D(Basis(Vector3.UP, 0.12), c)
	m.tf = tf
	pieni.tf = tf
	var ulko := []
	var sisa := []
	var partaat := [[], []]
	for i in 17:
		var u := i / 16.0
		var z := lerpf(-1.75, 1.6, u)
		var w := 0.66 * pow(sin(PI * lerpf(0.02, 0.8, u)), 0.7)  # keula -Z, perä leveä
		var g := 0.3 + 0.14 * pow(1.0 - u, 3.0) + 0.04 * pow(u, 3.0)
		ulko.append(PackedVector3Array([Vector3(-w, g, z), Vector3(-w * 0.9, 0.08, z), Vector3(-w * 0.55, -0.08, z), Vector3(0, -0.13, z),
			Vector3(w * 0.55, -0.08, z), Vector3(w * 0.9, 0.08, z), Vector3(w, g, z)]))
		var v := maxf(w - 0.04, 0.0)
		sisa.append(PackedVector3Array([Vector3(-v, g, z), Vector3(-v * 0.9, 0.1, z), Vector3(-v * 0.55, -0.04, z), Vector3(0, -0.08, z),
			Vector3(v * 0.55, -0.04, z), Vector3(v * 0.9, 0.1, z), Vector3(v, g, z)]))
		partaat[0].append(Vector3(-w + 0.02, g, z))
		partaat[1].append(Vector3(w - 0.02, g, z))
	var terva := B.mat(Color(0.42, 0.21, 0.1))
	var sisus := B.mat(Color(0.66, 0.5, 0.3))
	# Kaksi vyötä: tumma vesiraja ja lakattu yläosa syntyvät omista riveistään.
	m.avoin(ulko, terva, Vector3(0, -1, 0))
	m.avoin(sisa, sisus, Vector3(0, 1, 0))
	for r: Array in partaat:
		m.putki(r, 0.032, B.mat(TUMMA), 8, 2)
	var pera: PackedVector3Array = ulko[16]
	m.kansi(pera, Vector3(0, 0, 1), terva)
	m.kansi(pera, Vector3(0, 0, -1), sisus)
	for z: float in [-0.75, 0.15, 1.1]:
		m.runko([[z - 0.12, 0.2, 0.16, 0.55 if z > -0.5 else 0.45], [z + 0.12, 0.2, 0.16, 0.55 if z > -0.5 else 0.45]], B.mat(PUUT[2]), 16, 8.0)
	for s: float in [-1.0, 1.0]:  # airot teljoilla
		var p0 := Vector3(s * 0.24, 0.235, -0.85)
		var p1 := Vector3(s * 0.3, 0.235, 0.95)
		pieni.tanko(p0, p1, 0.022, B.mat(PUUT[0]), -1.0, 8)
		pieni.runko([[0.9, 0.245, 0.225, 0.03], [1.05, 0.245, 0.225, 0.07], [1.45, 0.245, 0.225, 0.075], [1.5, 0.24, 0.23, 0.03]], B.mat(PUUT[0]), 12, 4.0, s * 0.3)
	m.tf = Transform3D.IDENTITY
	pieni.tf = Transform3D.IDENTITY
	var keula := tf * Vector3(0, 0.42, -1.7)
	var paalu: Vector3 = P.call(a + 1.55, dy + 0.02, b + 2.2)
	pieni.putki([keula, keula.lerp(paalu, 0.5) - Vector3(0, 0.18, 0), paalu], 0.013, B.mat(KOYSI), 5, 8)
