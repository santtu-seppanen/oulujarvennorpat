extends RefCounted
## Saaliskalat 3D:nä (rantaongen ja soutuveneen kalastus): yhtenäinen runko poikkileikkauksista lajin profiililla,
## lajin väritys verteksiväreinä (selkä, kylki, vatsa, raidat ja täplät), ruotoiset evät, haarapyrstö, silmä, suu ja kiduskaari.
## Kehys: origo pyrstön tyvessä, kala roikkuu pää alaspäin (-Y), selkä -Z:aan, kylki ±X. Pituus metreinä.

const B := preload("res://scripts/build.gd")
const RENKAAT := 64
const LOHKOT := 28

## Profiili: [t kuonosta pyrstön tyveen, selän korkeus, vatsan korkeus, leveys] osuuksina suurimmasta. k ja l = suurin
## korkeus ja leveys pituudesta. evat: [laji, alku t, loppu t, korkeus pituudesta] (s = selkä, p = perä, v = vatsa).
const VIRTA := [[0.0, 0.05, 0.06, 0.1], [0.04, 0.3, 0.3, 0.42], [0.12, 0.62, 0.6, 0.76], [0.22, 0.86, 0.84, 0.95], [0.36, 1.0, 1.0, 1.0], [0.52, 0.92, 0.95, 0.88],
	[0.68, 0.66, 0.66, 0.6], [0.82, 0.38, 0.36, 0.34], [0.92, 0.27, 0.26, 0.2], [1.0, 0.3, 0.3, 0.12]]
const HAUKI := [[0.0, 0.14, 0.2, 0.42], [0.05, 0.26, 0.34, 0.58], [0.12, 0.42, 0.52, 0.66], [0.2, 0.68, 0.74, 0.84], [0.3, 0.9, 0.92, 0.97], [0.45, 1.0, 1.0, 1.0],
	[0.62, 0.98, 0.98, 0.95], [0.76, 0.8, 0.8, 0.72], [0.88, 0.42, 0.42, 0.36], [1.0, 0.42, 0.42, 0.14]]
const MADE := [[0.0, 0.2, 0.22, 0.5], [0.05, 0.5, 0.5, 0.86], [0.14, 0.8, 0.82, 1.0], [0.28, 1.0, 1.0, 0.98], [0.45, 0.86, 0.9, 0.78], [0.65, 0.62, 0.62, 0.5],
	[0.85, 0.4, 0.4, 0.28], [1.0, 0.24, 0.24, 0.1]]
const LAJIT := {
	"särki": {"p": VIRTA, "k": 0.26, "l": 0.125, "selka": Color(0.27, 0.34, 0.38), "kylki": Color(0.78, 0.81, 0.83), "vatsa": Color(0.95, 0.95, 0.94),
		"eva": Color(0.72, 0.3, 0.18), "silma": Color(0.9, 0.38, 0.14), "evat": [["s", 0.42, 0.55, 0.15], ["p", 0.68, 0.8, 0.1], ["v", 0.46, 0.51, 0.1]]},
	"ahven": {"p": VIRTA, "k": 0.31, "l": 0.15, "selka": Color(0.2, 0.28, 0.13), "kylki": Color(0.62, 0.62, 0.28), "vatsa": Color(0.94, 0.9, 0.78),
		"eva": Color(0.88, 0.3, 0.1), "silma": Color(0.9, 0.72, 0.2), "evat": [["s1", 0.29, 0.53, 0.14], ["s", 0.57, 0.72, 0.1], ["p", 0.69, 0.79, 0.09], ["v", 0.34, 0.39, 0.1]]},
	"lahna": {"p": VIRTA, "k": 0.42, "l": 0.11, "selka": Color(0.25, 0.23, 0.15), "kylki": Color(0.67, 0.56, 0.32), "vatsa": Color(0.88, 0.81, 0.62),
		"eva": Color(0.27, 0.25, 0.23), "silma": Color(0.8, 0.7, 0.4), "evat": [["s", 0.44, 0.55, 0.18], ["p", 0.6, 0.86, 0.11], ["v", 0.44, 0.49, 0.1]]},
	"hauki": {"p": HAUKI, "k": 0.165, "l": 0.12, "selka": Color(0.17, 0.23, 0.1), "kylki": Color(0.4, 0.46, 0.2), "vatsa": Color(0.92, 0.9, 0.76),
		"eva": Color(0.68, 0.4, 0.17), "silma": Color(0.92, 0.75, 0.2), "evat": [["s", 0.72, 0.86, 0.1], ["p", 0.75, 0.87, 0.09], ["v", 0.52, 0.56, 0.08]]},
	"made": {"p": MADE, "k": 0.17, "l": 0.16, "selka": Color(0.24, 0.19, 0.1), "kylki": Color(0.45, 0.37, 0.2), "vatsa": Color(0.86, 0.8, 0.66),
		"eva": Color(0.32, 0.26, 0.15), "silma": Color(0.7, 0.6, 0.3), "evat": [["s", 0.36, 0.44, 0.05], ["s", 0.47, 0.97, 0.055], ["p", 0.52, 0.97, 0.05], ["v", 0.2, 0.24, 0.09]]},
	"kuha": {"p": VIRTA, "k": 0.19, "l": 0.12, "selka": Color(0.25, 0.28, 0.18), "kylki": Color(0.62, 0.63, 0.48), "vatsa": Color(0.93, 0.92, 0.86),
		"eva": Color(0.5, 0.47, 0.33), "silma": Color(0.82, 0.82, 0.66), "evat": [["s1", 0.3, 0.52, 0.1], ["s", 0.56, 0.75, 0.085], ["p", 0.66, 0.76, 0.075], ["v", 0.32, 0.37, 0.09]]},
	"kirjolohi": {"p": VIRTA, "k": 0.24, "l": 0.13, "selka": Color(0.26, 0.36, 0.3), "kylki": Color(0.78, 0.8, 0.8), "vatsa": Color(0.96, 0.95, 0.93),
		"eva": Color(0.45, 0.45, 0.38), "silma": Color(0.75, 0.7, 0.5), "evat": [["s", 0.42, 0.54, 0.11], ["s", 0.8, 0.835, 0.045], ["p", 0.7, 0.8, 0.09], ["v", 0.52, 0.57, 0.08]]},
	"harjus": {"p": VIRTA, "k": 0.22, "l": 0.115, "selka": Color(0.25, 0.28, 0.33), "kylki": Color(0.68, 0.7, 0.75), "vatsa": Color(0.93, 0.93, 0.93),
		"eva": Color(0.46, 0.24, 0.42), "silma": Color(0.8, 0.72, 0.4), "evat": [["s", 0.3, 0.56, 0.17], ["s", 0.8, 0.83, 0.04], ["p", 0.7, 0.79, 0.08], ["v", 0.48, 0.53, 0.09]]},
	"taimen": {"p": VIRTA, "k": 0.24, "l": 0.13, "selka": Color(0.27, 0.2, 0.1), "kylki": Color(0.66, 0.53, 0.28), "vatsa": Color(0.94, 0.85, 0.58),
		"eva": Color(0.55, 0.38, 0.16), "silma": Color(0.8, 0.65, 0.3), "evat": [["s", 0.42, 0.54, 0.11], ["s", 0.8, 0.835, 0.045], ["p", 0.7, 0.8, 0.09], ["v", 0.52, 0.57, 0.08]]},
}


## Kala isään. laji = LAJIT-avain ("ukko" on vanha hauki, jonka kyljessä on uistimia); tuntematon = särki.
static func luo(isa: Node3D, laji: String, pituus: float) -> Node3D:
	var n := Node3D.new()
	n.name = "Kala"
	isa.add_child(n)
	var nimi := "hauki" if laji == "ukko" else (laji if LAJIT.has(laji) else "särki")
	var d: Dictionary = LAJIT[nimi]
	var mi := MeshInstance3D.new()
	mi.mesh = _runko(nimi, d, pituus)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.24
	m.metallic = 0.12
	m.metallic_specular = 0.75
	mi.material_override = m
	n.add_child(mi)
	var em := StandardMaterial3D.new()
	em.vertex_color_use_as_albedo = true
	em.vertex_color_is_srgb = true
	em.cull_mode = BaseMaterial3D.CULL_DISABLED
	em.roughness = 0.4
	var ei := MeshInstance3D.new()
	ei.mesh = _evat(nimi, d, pituus)
	ei.material_override = em
	n.add_child(ei)
	# Silmä: kellertävä iiris ja musta mustuainen; suu tummana viiruna kuonossa.
	var ts := 0.115 if nimi == "hauki" else (0.07 if nimi == "made" else 0.085)
	var r := (0.017 if nimi != "hauki" else 0.012) * pituus
	for s: float in [-1.0, 1.0]:
		var p := _pinta(d, ts, PI * 0.36 if nimi != "made" else PI * 0.26, pituus)
		p.x *= s
		var iiris := B.mesh(n, B.sphere(r, 14), p * Vector3(0.93, 1, 1), d.silma)
		iiris.scale = Vector3(0.55, 1, 1)
		var musta := B.mesh(n, B.sphere(r * 0.58, 12), p * Vector3(0.93, 1, 1) + Vector3(s * r * 0.33, 0, 0), Color(0.03, 0.03, 0.04))
		musta.scale = Vector3(0.5, 1, 1)
		(musta.material_override as StandardMaterial3D).roughness = 0.08
		var a := _pinta(d, 0.004, PI * 0.56, pituus)
		var b := _pinta(d, 0.1 if nimi == "hauki" else 0.045, PI * 0.62, pituus)
		B.tube(n, Vector3(a.x * s, a.y, a.z), Vector3(b.x * s, b.y, b.z), 0.0028 * pituus, Color(0.16, 0.1, 0.09))
	if nimi == "made":  # viiksisäie leuassa
		B.tube(n, _pinta(d, 0.035, PI, pituus), _pinta(d, 0.05, PI, pituus) + Vector3(0, 0, 0.035 * pituus), 0.0025 * pituus, d.selka)
	if laji == "ukko":  # vanhoja uistimia kuin mitaleita
		for k in 3:
			var p := _pinta(d, 0.4 + k * 0.12, PI * 0.45, pituus)
			var u := B.mesh(n, B.sphere(0.03, 12), p + Vector3(0.004, 0, 0), [Color(0.85, 0.86, 0.9), Color(0.9, 0.7, 0.2), Color(0.85, 0.48, 0.25)][k])
			u.scale = Vector3(0.25, 1.2, 0.5)
	return n


## Profiilin arvot kohdassa t: x = selkä, y = vatsa, z = leveys (metreinä).
static func _prof(d: Dictionary, t: float, pituus: float) -> Vector3:
	var p: Array = d.p
	var i := 0
	while i < p.size() - 2 and t > float(p[i + 1][0]):
		i += 1
	var a: Array = p[i]
	var b: Array = p[i + 1]
	var u := smoothstep(0.0, 1.0, (t - float(a[0])) / (float(b[0]) - float(a[0])))
	u = lerpf((t - float(a[0])) / (float(b[0]) - float(a[0])), u, 0.35)  # taite ei näy eikä profiili aaltoile
	return Vector3(lerpf(a[1], b[1], u) * float(d.k) * 0.5, lerpf(a[2], b[2], u) * float(d.k) * 0.5, lerpf(a[3], b[3], u) * float(d.l) * 0.5) * pituus


## Pinnan piste: kulma 0 = selkä (-Z), PI = vatsa (+Z), kylki +X.
static func _pinta(d: Dictionary, t: float, kulma: float, pituus: float) -> Vector3:
	var v := _prof(d, t, pituus)
	var c := cos(kulma)
	return Vector3(sin(kulma) * v.z, -pituus * (1.0 - t), -c * (v.x if c > 0.0 else v.y))


static func _vari(nimi: String, d: Dictionary, t: float, kulma: float) -> Color:
	var a := absf(wrapf(kulma, -PI, PI)) / PI  # 0 selkä … 1 vatsa
	var c: Color = (d.selka as Color).lerp(d.kylki, smoothstep(0.16, 0.44, a)).lerp(d.vatsa, smoothstep(0.55, 0.8, a))
	var k := sin(t * 91.0 + sin(a * 23.0) * 2.0) * sin(a * 47.0 + t * 13.0)  # suomujen eloa
	c = c.lightened(0.05 * maxf(k, 0.0)).darkened(0.07 * maxf(-k, 0.0))
	match nimi:
		"ahven":  # kuusi tummaa poikkiraitaa, jotka kapenevat vatsaa kohti
			if t > 0.2 and t < 0.94:
				var r := absf(fposmod((t - 0.2) / 0.123 + 0.12 * sin(a * 6.0), 1.0) - 0.5) * 2.0
				c = c.lerp(Color(0.12, 0.16, 0.07), 0.82 * smoothstep(0.5, 0.72, r + 0.25 * (0.5 - a)) * (1.0 - smoothstep(0.5, 0.74, a)))
		"kuha":  # himmeitä tummia poikkijuovia selästä kylkeen
			if t > 0.2 and t < 0.94:
				var kr := absf(fposmod((t - 0.2) / 0.085 + 0.2 * sin(a * 9.0), 1.0) - 0.5) * 2.0
				c = c.lerp(Color(0.2, 0.22, 0.13), 0.5 * smoothstep(0.45, 0.8, kr) * (1.0 - smoothstep(0.36, 0.55, a)))
		"hauki":  # vaaleat soikeat täplät riveissä
			var q := Vector2(t * 21.0 + 0.5 * floorf(a * 9.0), a * 9.0)
			var o := Vector2(fposmod(q.x, 1.0) - 0.5, (fposmod(q.y, 1.0) - 0.5) * 0.9)
			if t > 0.2 and t < 0.95:
				c = c.lerp(Color(0.84, 0.82, 0.5), 0.8 * (1.0 - smoothstep(0.2, 0.36, o.length())) * smoothstep(0.14, 0.26, a) * (1.0 - smoothstep(0.66, 0.76, a)))
		"made":
			c = c.lerp(d.selka, 0.65 * smoothstep(0.1, 0.5, sin(t * 47.0 + a * 9.0) * sin(a * 21.0 - t * 23.0)) * (1.0 - smoothstep(0.6, 0.8, a)))
		"kirjolohi", "taimen", "harjus":
			if nimi == "kirjolohi":
				c = c.lerp(Color(0.86, 0.36, 0.44), 0.7 * (1.0 - smoothstep(0.03, 0.1, absf(a - 0.47))) * smoothstep(0.12, 0.25, t) * (1.0 - smoothstep(0.85, 0.98, t)))
			var tih := 27.0 if nimi == "kirjolohi" else 15.0
			var q2 := Vector2(t * tih + 0.5 * floorf(a * 11.0) + 0.3 * sin(floorf(a * 11.0) * 5.0), a * 11.0)
			var sade := Vector2(fposmod(q2.x, 1.0) - 0.5, fposmod(q2.y, 1.0) - 0.5).length()
			var alue := (1.0 - smoothstep(0.42, 0.56, a)) * smoothstep(0.1, 0.2, t) * (1.0 if nimi != "harjus" else 1.0 - smoothstep(0.4, 0.5, t))
			if nimi == "taimen":
				c = c.lerp(Color(0.95, 0.9, 0.66), 0.7 * alue * (1.0 - smoothstep(0.32, 0.42, sade)))
				c = c.lerp(Color(0.75, 0.12, 0.08) if int(floorf(q2.x)) % 2 == 0 else Color(0.1, 0.08, 0.06), 0.95 * alue * (1.0 - smoothstep(0.18, 0.28, sade)))
			else:
				c = c.lerp(Color(0.08, 0.09, 0.1), 0.85 * alue * (1.0 - smoothstep(0.16, 0.28, sade)))
	# Kiduskaari ja kylkiviiva.
	var kid := 0.235 if nimi == "hauki" else 0.2
	c = c.darkened(0.5 * (1.0 - smoothstep(0.004, 0.012, absf(t - kid - 0.03 * sin(a * PI)))) * smoothstep(0.1, 0.25, a) * (1.0 - smoothstep(0.85, 0.95, a)))
	if t > kid + 0.03:
		c = c.darkened(0.2 * (1.0 - smoothstep(0.01, 0.03, absf(a - 0.42))))
	return c


static func _runko(nimi: String, d: Dictionary, pituus: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in RENKAAT + 1:
		var t := float(i) / RENKAAT
		for j in LOHKOT + 1:
			var a := TAU * j / LOHKOT
			var e := 0.004
			var du := _pinta(d, minf(t + e, 1.0), a, pituus) - _pinta(d, maxf(t - e, 0.0), a, pituus)
			var dv := _pinta(d, t, a + 0.02, pituus) - _pinta(d, t, a - 0.02, pituus)
			var no := du.cross(dv).normalized()
			var p := _pinta(d, t, a, pituus)
			if no.dot(Vector3(p.x, 0, p.z)) < 0.0:
				no = -no
			st.set_normal(no if no != Vector3.ZERO else Vector3.DOWN)
			st.set_color(_vari(nimi, d, t, a))
			st.add_vertex(p)
	for i in RENKAAT:
		for j in LOHKOT:
			var o := i * (LOHKOT + 1) + j
			for v: int in [o, o + 1, o + LOHKOT + 1, o + 1, o + LOHKOT + 2, o + LOHKOT + 1]:
				st.add_index(v)
	return st.commit()


## Evät ohuina viuhkoina: jokainen ruoto on vuorotellen vaaleampi ja tummempi kaista, kärki repaleinen.
static func _evat(nimi: String, d: Dictionary, pituus: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c: Color = d.eva
	for e: Array in d.evat:
		var selassa: bool = String(e[0]).begins_with("s")
		var vari: Color = c if not (nimi == "ahven" and selassa) else Color(0.42, 0.46, 0.24)
		var n := maxi(7, roundi((float(e[2]) - float(e[1])) * 60.0))
		var alku: Array = []
		var karki: Array = []
		for i in n + 1:
			var u := float(i) / n
			var t := lerpf(e[1], e[2], u)
			var p := _pinta(d, t, 0.0 if selassa else PI, pituus)
			p.z *= 0.94
			var h := float(e[3]) * pituus * (smoothstep(-0.1, 0.22, u) * (1.0 - 0.62 * u) if String(e[0]) != "s1" else sin(PI * lerpf(0.12, 0.93, u)))
			if float(e[2]) - float(e[1]) > 0.3:  # mateen pitkä evä on tasakorkea
				h = float(e[3]) * pituus * smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.93, 1.0, u) * 0.6)
			alku.append(p)
			karki.append(p + Vector3(0, h * 0.55, (-h if selassa else h) * (1.0 + 0.05 * (i % 2))))
		_viuhka(st, alku, karki, vari, nimi == "ahven" and e[0] == "s1")
	# Rintaevät kyljissä.
	for s: float in [-1.0, 1.0]:
		var tyvi := _pinta(d, 0.255 if nimi != "hauki" else 0.27, PI * 0.66, pituus)
		tyvi.x *= s
		var alku: Array = []
		var karki: Array = []
		for i in 8:
			var u := i / 7.0
			var suunta := Vector3(s * 0.55, 1.0, lerpf(-0.15, 0.75, u)).normalized()
			alku.append(tyvi + Vector3(0, 0, (u - 0.5) * 0.02 * pituus))
			karki.append(tyvi + suunta * pituus * 0.12 * (1.0 - 0.35 * u))
		_viuhka(st, alku, karki, c.lightened(0.12))
	# Pyrstö: haara (tai mateen pyöreä), ruodot viuhkana tyvestä.
	var v := _prof(d, 1.0, pituus)
	var alku: Array = []
	var karki: Array = []
	for i in 23:
		var u := i / 11.0 - 1.0
		var pit := pituus * (0.115 + 0.105 * pow(absf(u), 1.5) if nimi != "made" else 0.1 * (1.0 - 0.45 * u * u))
		alku.append(Vector3(0, -0.012 * pituus, u * v.x * 0.95))
		var kulma := u * 0.72
		karki.append(alku[-1] + Vector3(0, cos(kulma), sin(kulma)) * pit * (1.0 + 0.03 * (i % 2)))
	_viuhka(st, alku, karki, c)
	return st.commit()


static func _viuhka(st: SurfaceTool, alku: Array, karki: Array, c: Color, taplat := false) -> void:
	for i in alku.size() - 1:
		var a: Vector3 = alku[i]
		var b: Vector3 = alku[i + 1]
		var ka: Vector3 = karki[i]
		var kb: Vector3 = karki[i + 1]
		var no := (ka - a).cross(b - a).normalized()
		var va := c.lightened(0.14) if i % 2 == 0 else c.darkened(0.2)
		var kv := va.lightened(0.1)
		if taplat and i >= alku.size() - 4:  # ahvenen etummaisen selkäevän musta täplä takareunassa
			kv = Color(0.06, 0.06, 0.05)
		for x: Array in [[a, va], [ka, kv], [b, va], [b, va], [ka, kv], [kb, kv]]:
			st.set_normal(no)
			st.set_color(x[1])
			st.add_vertex(x[0])
