extends RefCounted
## Kylttien kirjasto (docs/kyltit.md): 90-luvun suomalaiset kyltit oikeina esineinä. Pinta on varjostin shaders/kyltti.gdshader
## (maalattu pelti, emali, puu, akryyli, kangas, messinki, paperi), kirjaimet pelin mukana tulevilla vapailla fonteilla
## (assets/fontit), joten kyltti näyttää samalta joka koneella ja selaimessa.
## Käyttö: const Kyltit := preload("res://scripts/kyltit.gd"). B.sign_plate tekee tavallisen kilven tällä.
## Sopimus: levy() on keskeltä paikallaan ja katsoo molempiin suuntiin (±Z). Muiden takapinta on z = 0 ja etupuoli +Z.
## Jokaisella juurella on metatiedot width, height (m) ja kyltti (teksti; tools/testit/kyltit_kuvat.gd).

const Lukko := preload("res://scripts/lukko.gd")
const PINTA := preload("res://shaders/kyltti.gdshader")

enum {PELTI, EMALI, PUU, AKRYYLI, KANGAS, MESSINKI, PAPERI}

const PX := 0.005  # m, Label3D:n pikseli: fonttikoko 100 = 0,5 m korkea rivi
## Kahden päällekkäisen kerroksen pienin väli (m). Mitoitettu, kun Kajaani oli 37 km ja Vaala 21 km origosta (nyt alle 6 km, #432): sijainti pyöristyi 2 mm:iin, ja alle 4 mm:n
## päässä levystä oleva kirjain katoaa osittain (mittaus: tools/testit/tarkkuus_kerrokset.gd).
const RAKO := 0.005
const RIVIVALI := 1.12  # rivien väli fonttikoosta (levy() laskee korkeuden samalla), pystykyltissä PYSTYVALI
const PYSTYVALI := 0.98
const FONTIT := ["virallinen", "lihava", "funkis", "cooper", "kapea", "sivellin", "neon", "antiikva", "sapluuna", "tussi", "kasin", "naytto"]
## Vanhat järjestelmäfonttien nimet -> pelin fontti.
const VASTINE := {"": "virallinen", "Helvetica Neue": "virallinen", "Helvetica": "virallinen", "Arial": "virallinen", "Georgia": "antiikva",
	"Times New Roman": "antiikva", "Brush Script MT": "sivellin", "Impact": "lihava", "Arial Black": "lihava", "Courier New": "naytto",
	"Comic Sans MS": "kasin", "Marker Felt": "tussi", "Futura": "funkis", "Cooper Black": "cooper"}

static var _fontit := {}
static var _verkot := {}  # heikot viittaukset
static var _pinnat := {}  # heikot viittaukset


## Pelin mukana tuleva fontti nimellä (FONTIT) tai vanhalla järjestelmäfontin nimellä. Etäisyyskenttäfontti: terävä läheltä ja kaukaa.
static func fontti(nimi := "virallinen") -> Font:
	var n: String = nimi if nimi in FONTIT else VASTINE.get(nimi, "virallinen")
	if not Lukko.on(_fontit, n):
		var f: FontFile = load("res://assets/fontit/%s.woff2" % n).duplicate()
		f.multichannel_signed_distance_field = true
		f.msdf_pixel_range = 14
		f.msdf_size = 56
		f.generate_mipmaps = true
		f.fallbacks = [ThemeDB.fallback_font]
		Lukko.aseta(_fontit, n, f)
	return Lukko.hae(_fontit, n)


static func tekstin_leveys(t: String, f: Font, koko: int, px := PX) -> float:
	var w := 0.0
	for r: String in t.split("\n"):
		w = maxf(w, f.get_string_size(r, HORIZONTAL_ALIGNMENT_LEFT, -1, koko).x * px)
	return w


## Kylttilevyn pinta: opts kuluma, ruuvit, reuna_lev, reuna_sis, pyoristys, hehku, siemen. Samat arvot = sama materiaali.
static func pinta(laji: int, pohja: Color, reuna: Color, koko: Vector2, opts := {}) -> ShaderMaterial:
	var oma: bool = opts.get("oma", false)
	var key := "%d/%s/%s/%.3f/%.3f/%s" % [laji, pohja.to_html(), reuna.to_html(), koko.x, koko.y, str(opts)]
	var m: ShaderMaterial = null if oma else Lukko.hae_heikko(_pinnat, key)
	if m != null:
		return m
	m = ShaderMaterial.new()
	m.shader = PINTA
	m.set_shader_parameter("laji", laji)
	m.set_shader_parameter("pohja", pohja)
	m.set_shader_parameter("reuna", reuna)
	m.set_shader_parameter("puoli", koko / 2.0)
	for k: String in ["kuluma", "ruuvit", "reuna_lev", "reuna_sis", "pyoristys", "hehku", "siemen", "paljas"]:
		if opts.has(k):
			m.set_shader_parameter(k, opts[k])
	if not oma:
		Lukko.aseta_heikko(_pinnat, key, m, _pinnat.size() % 40 == 39)
	return m


## Pyöristetyn suorakaiteen kehä vastapäivään.
static func keha(koko: Vector2, r: float, osia := 5) -> PackedVector2Array:
	var out := PackedVector2Array()
	r = clampf(r, 0.0005, minf(koko.x, koko.y) / 2.0 - 0.0005)
	for k in 4:
		var c := Vector2((1.0 if k in [0, 3] else -1.0) * (koko.x / 2.0 - r), (1.0 if k < 2 else -1.0) * (koko.y / 2.0 - r))
		for i in osia + 1:
			var a := PI / 2.0 * (k + float(i) / osia)
			out.append(c + Vector2(cos(a), sin(a)) * r)
	return out


## Levyn verkko: etu- ja takapinta sekä reuna. UV = paikka metreinä (takana peilattuna, joten ruuvit ja reunaviiva osuvat), UV2.x = 1 pinnassa,
## UV2.y = 1 takapinnassa.
## muoto = oma kehä (vastapäivään), esim. nuolenkärki; tyhjänä pyöristetty suorakaide.
static func levyverkko(koko: Vector2, r: float, paksuus: float, muoto := PackedVector2Array()) -> ArrayMesh:
	var key := "%.3f/%.3f/%.3f/%.3f/%d" % [koko.x, koko.y, r, paksuus, hash(muoto)]
	var m: ArrayMesh = Lukko.hae_heikko(_verkot, key)
	if m != null:
		return m
	var kp := muoto if muoto.size() > 2 else keha(koko, r)
	var ind := Geometry2D.triangulate_polygon(kp)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := paksuus / 2.0
	for s: float in [1.0, -1.0]:
		st.set_normal(Vector3(0, 0, s))
		st.set_tangent(Plane(Vector3(s, 0, 0), 1.0))
		st.set_uv2(Vector2(1, 0 if s > 0.0 else 1))
		for t in range(0, ind.size(), 3):
			var kolmio := [kp[ind[t]], kp[ind[t + 1]], kp[ind[t + 2]]]
			var myota: bool = (kolmio[1] - kolmio[0]).cross(kolmio[2] - kolmio[0]) < 0.0  # Godotissa etupinta on myötäpäivään
			if myota != (s > 0.0):
				kolmio.reverse()
			for q: Vector2 in kolmio:
				st.set_uv(Vector2(q.x * s, q.y))
				st.add_vertex(Vector3(q.x, q.y, z * s))
	st.set_uv2(Vector2(0, 0))
	for i in kp.size():
		var a := kp[i]
		var b := kp[(i + 1) % kp.size()]
		var e := (b - a).normalized()
		if e == Vector2.ZERO:
			continue
		st.set_normal(Vector3(e.y, -e.x, 0))
		st.set_tangent(Plane(Vector3(e.x, e.y, 0), 1.0))
		for q: Array in [[a, z], [b, -z], [a, -z], [a, z], [b, z], [b, -z]]:  # myötäpäivään ulkoa katsottuna
			st.set_uv(q[0])
			st.add_vertex(Vector3(q[0].x, q[0].y, q[1]))
	m = st.commit()
	Lukko.aseta_heikko(_verkot, key, m, _verkot.size() % 40 == 39)
	return m


static func _osa(p: Node3D, m: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	p.add_child(mi)
	return mi


## Allekkain kirjoitettu pystykyltti: joka rivillä enintään yksi kirjain.
static func pystyteksti(t: String) -> bool:
	return "\n" in t and Array(t.split("\n")).all(func(x: String) -> bool: return x.length() <= 1)


## Kirjaimet levyn pintaan (paikallinen +Z). koko = fonttikoko (100 = 0,5 m rivi), lev_max > 0 = teksti pienenee mahtumaan.
static func teksti(p: Node3D, t: String, pos: Vector3, koko: float, vari: Color, f: Font, lev_max := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = t.replace("\n \n", "\n\u00a0\n")  # pystykyltin sanaväli: pelkkä välilyönti jäisi pois riviltä
	l.font = f
	l.font_size = 64
	l.pixel_size = PX * koko / 64.0
	l.modulate = vari
	l.outline_size = 0
	l.double_sided = false
	# Riviväli fonttikoosta, ei fontin omista mitoista: rivit osuvat levyyn, jonka korkeus on laskettu samasta luvusta.
	# (get_height antaisi varafontin korkeuden, jos se on isompi.)
	l.line_spacing = 64.0 * (PYSTYVALI if pystyteksti(t) else RIVIVALI) - f.get_string_size("A", HORIZONTAL_ALIGNMENT_LEFT, -1, 64).y
	l.shaded = true
	l.position = pos
	if lev_max > 0.0:
		var w := tekstin_leveys(t, f, 64, l.pixel_size)
		if w > lev_max:
			l.pixel_size *= lev_max / w
	p.add_child(l)
	return l


## Seinäkyltin origon etäisyys seinästä: takapinta 5 mm irti. Tavallisen levyn origo on levyn keskellä, valolaatikon ja irtokirjainten takana.
static func seinasta(n: Node3D) -> float:
	return (float(n.get_meta("paksuus")) * n.scale.z / 2.0 if n.has_meta("paksuus") else 0.0) + 0.005


static func _merkitse(n: Node3D, t: String, koko: Vector2) -> Node3D:
	n.set_meta("width", koko.x)
	n.set_meta("height", koko.y)
	n.set_meta("kyltti", t)
	return n


## Tavallinen kilpi: levy keskeltä paikallaan, teksti molemmin puolin. opts: laji (PELTI), fontti, font (44), rivi (rivin korkeus m), reuna (väri),
## yksi (true = teksti vain edessä +Z, takana paljas pelti tai puu: tolppaan tai pylväisiin kiinnitetty kilpi), lev (vähimmäisleveys), paksuus, kuluma, ruuvit, pyoristys, otsikko (true = ensimmäinen rivi isompi), hehku (> 0: valaistu kyltti tai tulostaulu).
static func levy(parent: Node3D, t: String, pohja: Color, vari: Color, opts := {}) -> Node3D:
	var n := Node3D.new()
	n.name = "Kyltti"
	parent.add_child(n)
	var f := fontti(opts.get("fontti", "virallinen"))
	var font: int = opts.get("font", 44)
	var rivit := t.split("\n")
	var otsikko: bool = opts.get("otsikko", false) and rivit.size() > 1
	var rk := font * PX * RIVIVALI
	var rivi: float = opts.get("rivi", rk)
	var ow := tekstin_leveys(rivit[0], f, int(font * 1.35)) if otsikko else 0.0
	var runko := "\n".join(rivit.slice(1)) if otsikko else t
	var w := maxf(maxf(tekstin_leveys(runko, f, font), ow) + 0.28, opts.get("lev", 0.0))
	var h := maxf(rivi * rivit.size(), rk * (rivit.size() + (0.9 if otsikko else 0.0)) + 0.08) + 0.06
	var koko := Vector2(w, h)
	var pyo: float = opts.get("pyoristys", clampf(h * 0.07, 0.012, 0.05))
	var laji: int = opts.get("laji", PELTI)
	var po := {"kuluma": opts.get("kuluma", 0.35), "ruuvit": opts.get("ruuvit", 1.0 if h > 0.16 else 2.0), "pyoristys": pyo,
		"reuna_lev": opts.get("reuna_lev", clampf(h * 0.035, 0.007, 0.03)), "reuna_sis": opts.get("reuna_sis", clampf(h * 0.03, 0.006, 0.02)),
		"siemen": float(hash(t) % 97)}
	var hehku: float = opts.get("hehku", 0.0)  # valo sisällä (AKRYYLI) tai loistavat numerot
	if hehku > 0.0:
		po["hehku"] = hehku
	var yksi: bool = opts.get("yksi", false)
	if yksi:
		po["paljas"] = 1.0
	var paksuus: float = opts.get("paksuus", 0.03)
	n.set_meta("paksuus", paksuus)
	_osa(n, levyverkko(koko, pyo, paksuus), pinta(laji, pohja, opts.get("reuna", vari), koko, po))
	for s: float in ([1.0] if yksi else [1.0, -1.0]):
		var z := s * (paksuus / 2.0 + RAKO)
		var ry := 0.0 if s > 0.0 else PI
		if otsikko:
			var y0 := h / 2.0 - 0.055 - rk * 0.84
			teksti(n, rivit[0], Vector3(0, y0, z), font * 1.35, vari, f).rotation.y = ry
			teksti(n, runko, Vector3(0, y0 - rk * 0.85 - rk * (rivit.size() - 1) / 2.0, z), font, vari, f).rotation.y = ry
		else:
			teksti(n, t, Vector3(0, 0, z), font, vari, f).rotation.y = ry
	if hehku > 0.0:
		for l: Node in n.get_children():
			if l is Label3D:
				(l as Label3D).shaded = false
	return _merkitse(n, t, koko)


## Kilpi kiinni tolpan tai pylvään etupuolelle: siirtää tolpan keskelle asetettua kilpeä säteen r verran eteenpäin (+Z) ja lisää
## putkikiinnikkeet. Kutsutaan, kun paikka, kierto ja koko (skaalaa) on asetettu. x = tolpan paikat kilven leveyssuunnassa.
static func tolppaan(n: Node3D, r := 0.03, x := [0.0]) -> void:
	var k := n.scale.x
	var p: float = n.get_meta("paksuus", 0.03) * k
	n.position += n.basis.z.normalized() * (r + p / 2.0 + 0.003)
	var h: float = n.get_meta("height")
	for tx: float in x:
		for y: float in ([0.0] if h * k < 0.3 else [h * 0.28, -h * 0.28]):
			var b := BoxMesh.new()
			b.size = Vector3(2.0 * r + 0.05, 0.028, 2.0 * r + 0.012) / k
			_osa(n, b, _alumiini(), Vector3(tx / k, y, -(p / 2.0 + r + 0.006) / k))


## Kyltti kahdelle jalalle: pystytolpat maasta (y = maa vanhemman kehyksessä) levyn takapintaan ja kiinnikkeet levyn alaosaan. Kallistettu taulu
## (opastaulu) ei mene tolppien läpi, koska tolpan etureuna lasketaan levyn takapinnasta. Kutsutaan, kun paikka ja kierto on asetettu.
## PUU-taululla puutolpat, muilla putki. Ei törmäystä.
static func jaloille(n: Node3D, maa := 0.0, puu := true, x := 0.36, vari := Color(0.33, 0.23, 0.14)) -> void:
	var p := n.get_parent() as Node3D
	var ux := n.basis.x.normalized()
	var uy := n.basis.y.normalized()
	var uz := n.basis.z.normalized()
	var taakse := -Vector3(uz.x, 0.0, uz.z).normalized()
	var suunta := Vector3(0, rad_to_deg(atan2(uz.x, uz.z)), 0)
	var koko := Vector2(n.get_meta("width"), n.get_meta("height")) * n.scale.x
	var takana: float = float(n.get_meta("paksuus", 0.03)) * n.scale.x / 2.0
	var r := 0.045 if puu else 0.03
	var aine := _aine("tolppa", vari, 0.0, 0.85) if puu else _alumiini()
	for s: float in [-1.0, 1.0]:
		var yla := n.position + ux * s * koko.x * x + uy * koko.y * 0.3 - uz * takana  # tolpan pään etureuna koskettaa levyä tässä
		var h := yla.y - maa
		var jalka := Vector3(yla.x, maa + h / 2.0, yla.z) + taakse * (r + 0.004)
		if puu:
			var b := BoxMesh.new()
			b.size = Vector3(r * 2.0, h, r * 2.0)
			_osa(p, b, aine, jalka, suunta)
		else:
			var c := CylinderMesh.new()
			c.top_radius = r
			c.bottom_radius = r
			c.height = h
			c.radial_segments = 12
			_osa(p, c, aine, jalka)
		# Kiinnike levyn alaosasta tolppaan (kallistetun taulun alareuna on irti tolpasta).
		var ala := n.position + ux * s * koko.x * x - uy * koko.y * 0.3 - uz * takana
		var vali := absf((ala - jalka).dot(taakse)) - r
		if vali > 0.01:
			var k := BoxMesh.new()
			k.size = Vector3(0.05, 0.05, vali)
			_osa(p, k, aine, ala + taakse * vali / 2.0, suunta)


## Kyltin koko kertoimella k niin, että kirjainten väli levyyn pysyy RAKO:n mittaisena (pelkkä scale kutistaisi senkin).
static func skaalaa(n: Node3D, k: float) -> void:
	var k0 := n.scale.x
	n.scale = Vector3.ONE * k
	for l: Node in n.get_children():
		if l is Label3D:
			(l as Label3D).position.z += signf((l as Label3D).position.z) * RAKO * (1.0 / k - 1.0 / k0)


## Kyltin väistö seinällä. Esteet (ikkunat vesipelteineen, ovet lippoineen, parvekkeet) kerätään kyltin omaan tasoon (x oikealle, y ylös,
## origo kyltin keskellä): xfs = esineiden muunnokset, laatikko = esineen koko sen omissa koordinaateissa.
static func esteet(n: Node3D, xfs: Array, laatikko: Rect2, ulos: Array[Rect2]) -> void:
	var bx := n.basis.x.normalized()
	var bz := n.basis.z.normalized()
	for xf: Transform3D in xfs:
		var d := xf.origin - n.position
		if d.length_squared() > 484.0 or xf.basis.z.normalized().dot(bz) < 0.95 or absf(d.dot(bz)) > 0.7:
			continue
		var k := Vector2(xf.basis.x.length(), xf.basis.y.length())
		ulos.append(Rect2(Vector2(d.dot(bx), d.y) + laatikko.position * k, laatikko.size * k))


## Siirtää kyltin lähimpään vapaaseen kohtaan seinällä. alue = seinän sallittu osa kyltin tasossa, vara = suurin siirto (m).
## Palauttaa false eikä siirrä, jos vapaata kohtaa ei ole.
static func vaista(n: Node3D, esteet_: Array[Rect2], alue: Rect2, vara: Vector2) -> bool:
	var k := n.scale.x
	var koko := Vector2(n.get_meta("width"), n.get_meta("height")) * k
	var paras := Vector2.INF
	var hinta := INF
	var nx := int(vara.x / 0.1)
	var ny := int(vara.y / 0.05)
	for iy in range(-ny, ny + 1):
		for ix in range(-nx, nx + 1):
			var d := Vector2(ix * 0.1, iy * 0.05)
			var h := absf(d.x) + absf(d.y) * 1.5
			if h >= hinta:
				continue
			var r := Rect2(d - koko / 2.0, koko)
			if not alue.encloses(r):
				continue
			var vapaa := true
			for e in esteet_:
				if e.intersects(r.grow(0.04)):
					vapaa = false
					break
			if vapaa:
				paras = d
				hinta = h
	if paras == Vector2.INF:
		return false
	n.position += n.basis.x.normalized() * paras.x + Vector3(0, paras.y, 0)
	return true


static func _alumiini() -> StandardMaterial3D:
	return _aine("alumiini", Color(0.70, 0.71, 0.72), 0.65, 0.38)


static var _aineet := {}


static func _aine(nimi: String, c: Color, metalli: float, karheus: float) -> StandardMaterial3D:
	var k := "%s/%s" % [nimi, c.to_html()]
	if not Lukko.on(_aineet, k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.metallic = metalli
		m.roughness = karheus
		Lukko.aseta(_aineet, k, m)
	return Lukko.hae(_aineet, k)


## Valomainoskotelo: alumiinikehys, opaaliakryyli ja kirjaimet; syttyy katuvalojen mukana (valomainos.gd). Takapinta z = 0.
## opts: fontti ("lihava"), font, lev, kork, syv (0.18), kehys (Color), kaksi (true = kuva molemmin puolin, kotelo keskeltä paikallaan), kuluma.
static func valolaatikko(parent: Node3D, t: String, pohja: Color, vari: Color, opts := {}) -> Node3D:
	var n: Node3D = load("res://scripts/valomainos.gd").new()
	n.name = "Valomainos"
	parent.add_child(n)
	var f := fontti(opts.get("fontti", "lihava"))
	var font: int = opts.get("font", 90)
	var rivit := t.split("\n").size()
	var koko := Vector2(maxf(tekstin_leveys(t, f, font) + font * PX * 0.7, opts.get("lev", 0.0)), maxf(font * PX * ((PYSTYVALI if pystyteksti(t) else 1.1) * rivit + 0.35), opts.get("kork", 0.0)))
	var syv: float = opts.get("syv", 0.18)
	var kaksi: bool = opts.get("kaksi", false)
	var kes := 0.0 if kaksi else syv / 2.0
	var keh: Color = opts.get("kehys", Color(0.70, 0.71, 0.72))
	var ka := _aine("kehys", keh, 0.55, 0.4)
	_osa(n, levyverkko(koko + Vector2(0.05, 0.05), 0.03, syv - 0.012), ka, Vector3(0, 0, kes))
	var po := {"kuluma": opts.get("kuluma", 0.3), "ruuvit": 0.0, "pyoristys": 0.012, "reuna_lev": 0.0, "siemen": float(hash(t) % 97), "oma": true}
	var m := pinta(AKRYYLI, pohja, pohja, koko, po)
	n.pinnat.append(m)
	var puolet: Array = [1.0, -1.0] if kaksi else [1.0]
	for s: float in puolet:
		for q: Array in [[Vector3(koko.x + 0.05, 0.025, 0.012), Vector3(0, koko.y / 2.0 + 0.0125, 0)], [Vector3(koko.x + 0.05, 0.025, 0.012), Vector3(0, -koko.y / 2.0 - 0.0125, 0)],
				[Vector3(0.025, koko.y, 0.012), Vector3(koko.x / 2.0 + 0.0125, 0, 0)], [Vector3(0.025, koko.y, 0.012), Vector3(-koko.x / 2.0 - 0.0125, 0, 0)]]:
			var b := BoxMesh.new()  # akryylin kehyslista
			b.size = q[0]
			_osa(n, b, ka, q[1] + Vector3(0, 0, kes + s * (syv / 2.0)))
	_osa(n, levyverkko(koko, 0.004, syv), m, Vector3(0, 0, kes))
	for s: float in puolet:
		var l := teksti(n, t, Vector3(0, 0, kes + s * (syv / 2.0 + RAKO)), font, vari, f, koko.x - 0.08)
		l.rotation.y = 0.0 if s > 0.0 else PI
		n.kirjaimet.append(l)
	return _merkitse(n, t, koko + Vector2(0.05, 0.05))


## K-ryhmän ketjujen värit 1993–2002 (Keskon vuosikertomus 1995, s. 9). Oranssi tuli vasta seuraavaan logoon 2002.
const KK_KELTA := Color(1.0, 0.86, 0.02)
const KK_PUNA := Color(0.90, 0.09, 0.12)
const KK_SINI := Color(0.10, 0.30, 0.66)
const KK_VIHR := Color(0.30, 0.68, 0.20)


## K-marketin valomainos 1993–2002: keltainen kotelo, punainen MARKET, sininen alaraita ja yläreunan yli nousevat kaksi K-ruutua.
## h = keltaisen kotelon korkeus (m), mittasuhteet vuosikertomuksen merkistä. nimi = kaupan nimi valkoisessa kotelossa oikealla.
## Takapinta z = 0, origo koko merkin keskellä. opts kuten valolaatikko (syv).
static func kk_market(parent: Node3D, h: float, nimi := "", opts := {}) -> Node3D:
	var syv: float = opts.get("syv", 0.18)
	var f := FontVariation.new()  # harva ladonta kuten merkissä
	f.base_font = fontti("lihava")
	f.spacing_glyph = 5
	var w := h * 3.6
	var n := valolaatikko(parent, "MARKET", KK_KELTA, KK_PUNA, {"font": roundi(h * 100.0), "lev": w, "kork": h, "syv": syv})
	var teksti_: Label3D = n.kirjaimet[0]
	teksti_.font = f
	var lev := tekstin_leveys("MARKET", f, 64, teksti_.pixel_size)
	teksti_.pixel_size *= h * 2.53 / lev
	teksti_.position.y = -h * 0.02
	var osa := func(koko: Vector2, vari: Color, pos: Vector3, paksuus: float) -> void:
		var m := pinta(AKRYYLI, vari, vari, koko, {"kuluma": 0.2, "ruuvit": 0.0, "pyoristys": 0.002, "reuna_lev": 0.0, "siemen": pos.x, "oma": true})
		n.pinnat.append(m)
		_osa(n, levyverkko(koko, 0.002, paksuus), m, pos)
	osa.call(Vector2(w, h * 0.055), KK_SINI, Vector3(0, -h * 0.4725, syv), 0.03)
	var k := h * 0.448
	var ylos := h * 0.266  # ruudut nousevat kotelon yläreunan yli
	for s: float in [-1.0, 1.0]:
		var c := Vector3(s * h * 0.267, h / 2.0 + ylos - k / 2.0, 0)
		osa.call(Vector2(k, k), KK_SINI, c + Vector3(0, 0, (syv + 0.05) / 2.0), syv + 0.05)
		osa.call(Vector2(k, k * 0.08), KK_PUNA, c + Vector3(0, k * 0.46, syv + 0.05), 0.012)
		osa.call(Vector2(k, k * 0.08), KK_VIHR, c + Vector3(0, -k * 0.46, syv + 0.05), 0.012)
		n.kirjaimet.append(teksti(n, "K", c + Vector3(0, 0, syv + 0.05 + RAKO), k * 190.0, Color(0.98, 0.98, 0.98), fontti("lihava")))
	var x := 0.0
	var leveys := w + 0.05
	if nimi != "":
		var kn := valolaatikko(n, nimi, Color(0.96, 0.96, 0.93), KK_SINI, {"font": roundi(h * 62.0), "kork": h, "syv": syv})
		var wn: float = kn.get_meta("width")
		kn.position.x = (w + 0.05 + wn) / 2.0
		x = -wn / 2.0
		leveys += wn
	for q: Node3D in n.get_children():
		q.position += Vector3(x, -ylos / 2.0, 0)
	n.aseta(false)  # myös jälkikäteen lisätyt osat päivävaloon
	return _merkitse(n, "KK MARKET" + (" " + nimi if nimi != "" else ""), Vector2(leveys, h + ylos + 0.05))


## Irtokirjaimet seinään: jokainen kirjain oma kappaleensa, takapinta z = 0 (kiinnikkeet jättävät raon). kork = isojen kirjainten korkeus m.
## opts: fontti ("funkis"), syv (0.04), rako (0.02), kisko (true = alumiinikiskot kirjainten takana), metalli (true = harjattu metalli), hehku.
static func irtokirjaimet(parent: Node3D, t: String, vari: Color, kork: float, opts := {}) -> Node3D:
	var n := Node3D.new()
	n.name = "Irtokirjaimet"
	parent.add_child(n)
	var f := fontti(opts.get("fontti", "funkis"))
	var syv: float = opts.get("syv", 0.04)
	var rako: float = opts.get("rako", 0.02)
	var tm := TextMesh.new()
	tm.text = t
	tm.font = f
	tm.font_size = 64
	tm.pixel_size = kork / (64.0 * 0.70)
	tm.depth = syv
	tm.curve_step = 1.0
	var bb := tm.get_aabb()
	_osa(n, tm, _aine("kirjain", vari, 0.7 if opts.get("metalli", false) else 0.0, 0.35), Vector3(0, 0, rako + syv / 2.0))
	var kehys: Color = opts.get("kehys", Color.TRANSPARENT)
	if kehys.a > 0.0:  # lihavampi kirjain takana: metallireunus värillisen etupinnan ympärillä
		var ff := FontVariation.new()
		ff.base_font = f
		ff.variation_embolden = 0.5
		var tk := tm.duplicate() as TextMesh
		tk.font = ff
		tk.depth = syv * 0.8
		var kb := tk.get_aabb()
		_osa(n, tk, _aine("kirjainkehys", kehys, 0.6, 0.35), Vector3(bb.get_center().x - kb.get_center().x, bb.get_center().y - kb.get_center().y, rako + syv * 0.4))
	if opts.get("kisko", true):
		for y: float in [0.22, -0.22]:
			var b := BoxMesh.new()
			b.size = Vector3(bb.size.x * 0.99, 0.018, rako)
			_osa(n, b, _aine("kisko", Color(0.2, 0.19, 0.18), 0.0, 0.8), Vector3(bb.get_center().x, y * kork, rako / 2.0))  # tumma: vaalea kisko erottui viivoina kirjainten välissä
	return _merkitse(n, t, Vector2(bb.size.x, bb.size.y))


## Suomen Yhdyspankin merkki seinällä (kuva Yhdyspankki_Kajaani_1989.jpg): maapallo pituus- ja leveyspiireineen, edessä pystyssä kultainen avain
## (lenkki alhaalla, lehti ylhäällä). Keskipiste origossa, takapinta z = 0, korkeus kork.
static func pankin_merkki(parent: Node3D, vihrea: Color, kulta: Color, kork: float) -> Node3D:
	var n := Node3D.new()
	n.name = "Pankin merkki"
	parent.add_child(n)
	var vi := _aine("kirjain", vihrea, 0.0, 0.35)
	var ku := _aine("kirjainkehys", kulta, 0.6, 0.35)
	var r := kork * 0.36
	var paksu := kork * 0.018
	for lev: float in [1.0, 0.55]:  # kehä ja pituuspiirit
		var t := TorusMesh.new()
		t.inner_radius = r - paksu
		t.outer_radius = r + paksu
		t.rings = 40
		t.ring_segments = 8
		_osa(n, t, ku if lev == 1.0 else vi, Vector3(0, 0, 0.04), Vector3(90, 0, 0)).scale = Vector3(lev, 1.0, 1.0)
	for y: float in [-0.6, -0.2, 0.2, 0.6]:  # leveyspiirit
		var b := BoxMesh.new()
		b.size = Vector3(2.0 * r * sqrt(1.0 - y * y), paksu * 2.0, 0.03)
		_osa(n, b, vi, Vector3(0, y * r, 0.04))
	var varsi := CylinderMesh.new()
	varsi.top_radius = paksu * 1.6
	varsi.bottom_radius = paksu * 1.6
	varsi.height = kork * 0.72
	varsi.radial_segments = 10
	_osa(n, varsi, ku, Vector3(0, kork * 0.08, 0.075))
	var lenkki := TorusMesh.new()
	lenkki.inner_radius = kork * 0.075
	lenkki.outer_radius = kork * 0.125
	lenkki.rings = 28
	lenkki.ring_segments = 8
	_osa(n, lenkki, ku, Vector3(0, -kork * 0.38, 0.075), Vector3(90, 0, 0)).scale = Vector3(1.35, 1.0, 1.0)
	for x: float in [-1.0, 0.0, 1.0]:  # avaimen lehti: poikkipuu ja kolme hammasta
		var h := BoxMesh.new()
		h.size = Vector3(kork * 0.055, kork * 0.13, 0.04)
		_osa(n, h, ku, Vector3(x * kork * 0.075, kork * 0.435, 0.075))
	var pp := BoxMesh.new()
	pp.size = Vector3(kork * 0.205, kork * 0.05, 0.04)
	_osa(n, pp, ku, Vector3(0, kork * 0.375, 0.075))
	return n


## Tyhjä pohjalevy irtokirjaimille: takapinta z = 0, etupinta 5 cm (kirjaimet sen päälle, position.z = 0.05).
static func pohjalevy(parent: Node3D, koko: Vector2, pohja: Color, reuna: Color, opts := {}) -> Node3D:
	var po := {"kuluma": opts.get("kuluma", 0.3), "ruuvit": 1.0, "pyoristys": 0.02, "reuna_lev": 0.02, "reuna_sis": 0.0, "siemen": koko.x * 7.0}
	return _osa(parent, levyverkko(koko, 0.02, 0.05), pinta(opts.get("laji", PELTI), pohja, reuna, koko, po), Vector3(0, 0, 0.025))


## Kangasbanderolli: aaltoileva kangas, purjerenkaat ja narut nurkista. Takapinta noin z = 0. opts: fontti, font, lev, kork, naru (m, 0 = ei naruja).
static func banderolli(parent: Node3D, t: String, pohja: Color, vari: Color, opts := {}) -> Node3D:
	var n := Node3D.new()
	n.name = "Banderolli"
	parent.add_child(n)
	var f := fontti(opts.get("fontti", "lihava"))
	var font: int = opts.get("font", 60)
	var rivit := t.split("\n").size()
	var koko := Vector2(maxf(tekstin_leveys(t, f, font) + 0.4, opts.get("lev", 0.0)), maxf(font * PX * (1.15 * rivit + 0.3), opts.get("kork", 0.0)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := clampi(int(koko.x / 0.12), 6, 60)
	var ny := 5
	var paikka := func(u: float, v: float) -> Vector3:
		var x := (u - 0.5) * koko.x
		var roikku := 0.03 * koko.x / 4.0 * (1.0 - pow(2.0 * u - 1.0, 2.0))
		return Vector3(x, (v - 0.5) * koko.y - roikku, 0.02 + 0.012 * sin(u * 17.0 + v * 2.0) * (1.0 - 0.4 * v))
	for i in nx:
		for j in ny:
			var q := [Vector2(i, j), Vector2(i, j + 1), Vector2(i + 1, j + 1), Vector2(i, j), Vector2(i + 1, j + 1), Vector2(i + 1, j)]
			for p: Vector2 in q:
				var u := p.x / nx
				var v := p.y / ny
				var a: Vector3 = paikka.call(u, v)
				var dx: Vector3 = paikka.call(u + 0.01, v) - a
				st.set_normal(Vector3(-dx.z, 0, dx.x).normalized())
				st.set_tangent(Plane(Vector3.RIGHT, 1.0))
				st.set_uv(Vector2((u - 0.5) * koko.x, (v - 0.5) * koko.y))
				st.set_uv2(Vector2(1, 0))
				st.add_vertex(a)
	var m := pinta(KANGAS, pohja, opts.get("reuna", vari), koko, {"ruuvit": 0.0, "pyoristys": 0.004, "kuluma": 0.4,
		"reuna_lev": opts.get("reuna_lev", 0.0), "reuna_sis": 0.03, "siemen": float(hash(t) % 97)})
	_osa(n, st.commit(), m)
	var mk := _aine("tausta", pohja.darkened(0.12), 0.0, 0.9)
	mk.cull_mode = BaseMaterial3D.CULL_FRONT
	_osa(n, st.commit(), mk)
	var l := teksti(n, t, Vector3(0, -0.02 * koko.x / 4.0, 0.036), font, vari, f, koko.x - 0.2)
	l.shaded = true
	var naru: float = opts.get("naru", 0.25)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var k: Vector3 = paikka.call(0.5 + sx * 0.49, 0.5 + sy * 0.43)
			var to := TorusMesh.new()
			to.inner_radius = 0.009
			to.outer_radius = 0.016
			to.rings = 14
			to.ring_segments = 6
			_osa(n, to, _alumiini(), k + Vector3(0, 0, 0.002), Vector3(90, 0, 0))
			if naru > 0.0:
				var c := CylinderMesh.new()
				c.top_radius = 0.004
				c.bottom_radius = 0.004
				c.height = naru
				c.radial_segments = 6
				var suunta := Vector3(sx, sy * 0.35, 0).normalized()
				var mi := _osa(n, c, _aine("naru", Color(0.86, 0.84, 0.76), 0.0, 0.95), k + suunta * naru / 2.0)
				mi.basis = Basis(Quaternion(Vector3.UP, suunta))
	return _merkitse(n, t, koko)


## Käsin kirjoitettu lappu: paperi, teippi yläreunassa ja tussiteksti. Takapinta z = 0.
static func lappu(parent: Node3D, t: String, opts := {}) -> Node3D:
	var n := Node3D.new()
	n.name = "Lappu"
	parent.add_child(n)
	var f := fontti(opts.get("fontti", "tussi"))
	var font: int = opts.get("font", 16)
	var rivit := t.split("\n").size()
	var koko := Vector2(maxf(tekstin_leveys(t, f, font) + 0.06, opts.get("lev", 0.0)), maxf(font * PX * 1.12 * rivit + 0.07, opts.get("kork", 0.0)))
	_osa(n, levyverkko(koko, 0.001, 0.002), pinta(PAPERI, opts.get("pohja", Color(0.96, 0.95, 0.90)), Color.WHITE, koko,
		{"ruuvit": 0.0, "reuna_lev": 0.0, "pyoristys": 0.001, "siemen": float(hash(t) % 97)}), Vector3(0, 0, RAKO))
	teksti(n, t, Vector3(0, -0.01, 2.0 * RAKO + 0.001), font, opts.get("vari", Color(0.08, 0.09, 0.16)), f)
	var tm := _aine("teippi", Color(0.93, 0.88, 0.70, 0.55), 0.0, 0.25)
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for sx: float in [-1.0, 1.0]:
		var b := BoxMesh.new()
		b.size = Vector3(0.055, 0.018, 0.0008)
		_osa(n, b, tm, Vector3(sx * (koko.x / 2.0 - 0.012), koko.y / 2.0 - 0.008, 2.0 * RAKO), Vector3(0, 0, sx * -38.0))
	return _merkitse(n, t, koko)


## Kaiverrettu messinki- tai pronssilaatta. Takapinta z = 0. opts: fontti ("antiikva"), font, vari (metallin sävy).
static func laatta(parent: Node3D, t: String, opts := {}) -> Node3D:
	var n := Node3D.new()
	n.name = "Laatta"
	parent.add_child(n)
	var f := fontti(opts.get("fontti", "antiikva"))
	var font: int = opts.get("font", 14)
	var rivit := t.split("\n").size()
	var koko := Vector2(maxf(tekstin_leveys(t, f, font) + 0.10, opts.get("lev", 0.0)), maxf(font * PX * 1.12 * rivit + 0.07, opts.get("kork", 0.0)))
	var c: Color = opts.get("vari", Color(0.80, 0.62, 0.30))
	_osa(n, levyverkko(koko, 0.008, 0.012), pinta(MESSINKI, c, c.darkened(0.6), koko, {"reuna_lev": 0.004, "reuna_sis": 0.010, "pyoristys": 0.008,
		"kuluma": 0.4, "siemen": float(hash(t) % 97)}), Vector3(0, 0, 0.006))
	teksti(n, t, Vector3(0, 0, 0.012 + RAKO), font, Color(0.07, 0.05, 0.03), f)
	return _merkitse(n, t, koko)


## Litteä kuva monikulmioista (liikennemerkit, symbolit, nuolet): yksi verkko pisteväreillä, etupuoli +Z. Uusi alue leikataan pois
## alla olevista, joten kaikki on samassa tasossa: päällekkäiset kerrokset katoaisivat toisiinsa kaukana origosta (selaimessa myös
## saman verkon sisällä).
class Piirros:
	const LIMI := 0.0003  # m, reunat hieman päällekkäin: ei hiusrakoa kuvioiden väliin
	var _osat: Array = []  # [kehä, väri]

	func alue(pts: PackedVector2Array, vari: Color) -> void:
		var reika := Geometry2D.offset_polygon(pts, -LIMI)
		if reika.is_empty():
			reika = [pts]
		var uudet: Array = []
		for o: Array in _osat:
			var jaljella: Array = [o[0]]
			for q: PackedVector2Array in reika:
				var seur: Array = []
				for a: PackedVector2Array in jaljella:
					seur.append_array(_ilman(a, q))
				jaljella = seur
			for a: PackedVector2Array in jaljella:
				uudet.append([a, o[1]])
		uudet.append([pts, vari])
		_osat = uudet

	## Monikulmio a ilman aluetta b. Jos b jäisi reiäksi, a halkaistaan b:n keskeltä: kolmiointi ei osaa reikiä.
	static func _ilman(a: PackedVector2Array, b: PackedVector2Array, syvyys := 0) -> Array:
		if not _raja(a).intersects(_raja(b)):
			return [a]
		var out: Array = Geometry2D.clip_polygons(a, b)
		if out.is_empty():
			return []
		var suunta := Geometry2D.is_polygon_clockwise(out[0])
		if syvyys < 6 and out.any(func(q: PackedVector2Array) -> bool: return Geometry2D.is_polygon_clockwise(q) != suunta):
			out = []
			var ra := _raja(a).grow(0.01)
			var x := _raja(b).get_center().x
			for puoli: Rect2 in [Rect2(ra.position, Vector2(x - ra.position.x, ra.size.y)), Rect2(x, ra.position.y, ra.end.x - x, ra.size.y)]:
				var laat := PackedVector2Array([puoli.position, Vector2(puoli.end.x, puoli.position.y), puoli.end, Vector2(puoli.position.x, puoli.end.y)])
				for pala: PackedVector2Array in Geometry2D.intersect_polygons(a, laat):
					out.append_array(_ilman(pala, b, syvyys + 1))
		return out

	static func _raja(p: PackedVector2Array) -> Rect2:
		var q := Rect2(p[0], Vector2.ZERO)
		for v in p:
			q = q.expand(v)
		return q

	func ympyra(kes: Vector2, r: float, vari: Color, sivuja := 40) -> void:
		var pts := PackedVector2Array()
		for i in sivuja:
			pts.append(kes + Vector2(cos(TAU * i / sivuja), sin(TAU * i / sivuja)) * r)
		alue(pts, vari)

	func viiva(a: Vector2, b: Vector2, lev: float, vari: Color) -> void:
		var o := (b - a).normalized().orthogonal() * lev / 2.0
		alue(PackedVector2Array([a + o, a - o, b - o, b + o]), vari)

	## Nuoli kärki kohdassa b.
	func nuoli(a: Vector2, b: Vector2, lev: float, vari: Color, karki := 2.6) -> void:
		var d := (b - a).normalized()
		var o := d.orthogonal() * lev / 2.0
		var j := b - d * lev * karki * 0.8
		alue(PackedVector2Array([a + o, a - o, j - o, j - o * karki, b, j + o * karki, j + o]), vari)

	func valmis(vanhempi: Node3D, z := 0.0) -> MeshInstance3D:
		var _p := PackedVector3Array()
		var _c := PackedColorArray()
		for o: Array in _osat:
			var pts: PackedVector2Array = o[0]
			var ind := Geometry2D.triangulate_polygon(pts)
			for t in range(0, ind.size(), 3):
				var k := [pts[ind[t]], pts[ind[t + 1]], pts[ind[t + 2]]]
				if (k[1] - k[0]).cross(k[2] - k[0]) > 0.0:
					k.reverse()
				for q: Vector2 in k:
					_p.append(Vector3(q.x, q.y, 0))
					_c.append(o[1])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		var n := PackedVector3Array()
		n.resize(_p.size())
		n.fill(Vector3(0, 0, 1))
		arr[Mesh.ARRAY_VERTEX] = _p
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = _c
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.4
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = m
		mi.position.z = z
		vanhempi.add_child(mi)
		return mi


## Nuolenkärkinen lautaviitta: tyvi x = 0, kärki +X, teksti molemmin puolin. alku = tyhjä tila tyvessä symbolille (m). opts: fontti, font, kork, laji.
static func viitta(parent: Node3D, t: String, pohja: Color, vari: Color, alku := 0.0, opts := {}) -> Node3D:
	var n := Node3D.new()
	n.name = "Viitta"
	parent.add_child(n)
	var f := fontti(opts.get("fontti", "funkis"))
	var font: int = opts.get("font", 36)
	var h: float = opts.get("kork", 0.26)
	var tw := tekstin_leveys(t, f, font)
	var w := alku + tw + 0.2
	var koko := Vector2(w + h * 0.55, h)
	var x0 := -koko.x / 2.0
	var muoto := pyorea(PackedVector2Array([Vector2(x0, -h / 2.0), Vector2(x0 + w, -h / 2.0), Vector2(x0 + koko.x, 0), Vector2(x0 + w, h / 2.0), Vector2(x0, h / 2.0)]), 0.012, 3)
	var po := {"kuluma": opts.get("kuluma", 0.7), "ruuvit": 0.0, "pyoristys": 0.01, "reuna_lev": 0.0, "siemen": float(hash(t) % 97)}
	_osa(n, levyverkko(koko, 0.012, 0.035, muoto), pinta(opts.get("laji", PUU), pohja, pohja, koko, po), Vector3(koko.x / 2.0, 0, 0))
	for s: float in [1.0, -1.0]:
		teksti(n, t, Vector3(alku + 0.08 + tw / 2.0, 0, s * (0.0175 + RAKO)), font, vari, f).rotation.y = 0.0 if s > 0.0 else PI
	return _merkitse(n, t, koko)


## Pyöreä kaksipuolinen valokiekko (ulokekyltti): r = säde reunarenkaineen, keskeltä paikallaan, pinnat ±Z. opts: font, fontti, syv (0.12).
static func kiekko(parent: Node3D, t: String, r: float, pohja: Color, reuna: Color, vari: Color, opts := {}) -> Node3D:
	var n: Node3D = load("res://scripts/valomainos.gd").new()
	n.name = "Valokiekko"
	parent.add_child(n)
	var syv: float = opts.get("syv", 0.12)
	var ulko := PackedVector2Array()
	var sisa := PackedVector2Array()
	for i in 48:
		var d := Vector2(cos(TAU * i / 48.0), sin(TAU * i / 48.0))
		ulko.append(d * r)
		sisa.append(d * (r - 0.05))
	_osa(n, levyverkko(Vector2(r, r) * 2.0, r, syv - 0.02, ulko), _aine("rengas", reuna, 0.2, 0.4))
	var m := pinta(AKRYYLI, pohja, pohja, Vector2(r, r) * 2.0, {"kuluma": 0.25, "ruuvit": 0.0, "pyoristys": r, "reuna_lev": 0.0, "siemen": float(hash(t) % 97), "oma": true})
	n.pinnat.append(m)
	_osa(n, levyverkko(Vector2(r, r) * 2.0, r - 0.05, syv, sisa), m)
	for s: float in [1.0, -1.0]:
		var l := teksti(n, t, Vector3(0, 0, s * (syv / 2.0 + RAKO)), opts.get("font", 48), vari, fontti(opts.get("fontti", "lihava")), (r - 0.05) * 1.75)
		l.rotation.y = 0.0 if s > 0.0 else PI
		n.kirjaimet.append(l)
	return _merkitse(n, t, Vector2(r, r) * 2.0)


## Painettu juliste seinään: värillinen pohja, otsikko, raidat ja pikkuteksti, kulmissa teippi. Takapinta z = 0. koko = m, opts: fontti, siemen.
static func juliste(parent: Node3D, t: String, pohja: Color, vari: Color, koko: Vector2, opts := {}) -> Node3D:
	var n := Node3D.new()
	n.name = "Juliste"
	parent.add_child(n)
	var si := int(opts.get("siemen", hash(t) % 97))
	var po := {"kuluma": 0.3, "ruuvit": 0.0, "pyoristys": 0.004, "reuna_lev": 0.0, "siemen": float(si)}
	_osa(n, levyverkko(koko, 0.004, 0.012), pinta(PAPERI, pohja, pohja, koko, po), Vector3(0, 0, 0.006))
	var d := Piirros.new()
	var hx := koko.x * 0.42
	var toinen := pohja.lerp(vari, 0.35)
	match si % 3:
		0:  # aurinko ja aallot
			d.ympyra(Vector2(0, -koko.y * 0.06), koko.x * 0.2, toinen)
			for k in 3:
				d.viiva(Vector2(-hx, -koko.y * (0.2 + 0.035 * k)), Vector2(hx, -koko.y * (0.2 + 0.035 * k)), koko.y * 0.014, vari)
		1:  # kehys ja vinoneliöt
			for sy: float in [-1.0, 1.0]:
				d.viiva(Vector2(-hx, sy * koko.y * 0.45), Vector2(hx, sy * koko.y * 0.45), 0.006, vari)
			for k in 3:
				var c := Vector2((k - 1) * koko.x * 0.24, -koko.y * 0.08)
				var q := koko.x * 0.1
				d.alue(PackedVector2Array([c + Vector2(0, q), c + Vector2(-q, 0), c + Vector2(0, -q), c + Vector2(q, 0)]), toinen)
		_:  # säteet
			for k in 7:
				var a := PI * (k + 0.5) / 7.0
				var o := Vector2(0, -koko.y * 0.2)
				d.viiva(o, o + Vector2(cos(a), sin(a)) * koko.x * 0.32, 0.016, toinen)
	d.valmis(n, 0.012 + RAKO)
	var f := fontti(opts.get("fontti", "lihava"))
	var rivit := t.split("\n").size()
	var fk := minf(koko.y * 0.36 / rivit / PX / 1.1, 60.0)
	teksti(n, t, Vector3(0, koko.y * 0.27, 0.012 + 2.0 * RAKO), fk, vari, f, koko.x * 0.86)
	for k in 2:  # pikkuteksti viivoina: ei luettavaa tekstiä
		_viiva(n, Vector3(0, -koko.y * (0.34 + 0.05 * k), 0.012 + 2.0 * RAKO), koko.x * (0.6 - 0.15 * k), 0.012, vari)
	return _merkitse(n, t, koko)


static func _viiva(n: Node3D, pos: Vector3, lev: float, kork: float, vari: Color) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(lev, kork)
	_osa(n, q, _aine("viiva", vari, 0.0, 0.8), pos)


## Maalattu karhunpää pyöreässä puukilvessä (Pitkä Taneli): r = kilven säde, luettava molemmin puolin, keskeltä paikallaan.
static func karhukyltti(parent: Node3D, r := 0.45) -> Node3D:
	var n := Node3D.new()
	n.name = "Karhukyltti"
	parent.add_child(n)
	var muoto := PackedVector2Array()
	for i in 48:
		muoto.append(Vector2(cos(TAU * i / 48.0), sin(TAU * i / 48.0)) * r)
	var koko := Vector2(r, r) * 2.0
	var po := {"kuluma": 0.3, "ruuvit": 0.0, "pyoristys": r, "reuna_lev": r * 0.07, "reuna_sis": r * 0.05, "siemen": 13.0}
	_osa(n, levyverkko(koko, r, 0.05, muoto), pinta(PUU, Color(0.90, 0.85, 0.72), Color(0.22, 0.13, 0.07), koko, po))
	var turkki := Color(0.27, 0.15, 0.08)
	var valo := Color(0.40, 0.25, 0.14)
	var kuono := Color(0.68, 0.50, 0.32)
	var musta := Color(0.06, 0.04, 0.03)
	for s: float in [1.0, -1.0]:
		var d := Piirros.new()
		var soikio := func(x: float, y: float, rx: float, ry: float, v: Color) -> void:
			var pts := PackedVector2Array()
			for i in 32:
				pts.append(Vector2(x + cos(TAU * i / 32.0) * rx, y + sin(TAU * i / 32.0) * ry) * r)
			d.alue(pts, v)
		for sx: float in [-1.0, 1.0]:
			soikio.call(sx * 0.44, 0.44, 0.19, 0.19, turkki)
			soikio.call(sx * 0.44, 0.43, 0.10, 0.11, valo)
		# Pää: leveät posket, takkuinen turkki reunassa.
		var paa := PackedVector2Array()
		for i in 72:
			var a := TAU * i / 72.0
			var y := sin(a)
			var lev := 0.58 + 0.07 * clampf(-y, 0.0, 1.0)
			var tupsu := 1.0 + (0.05 if i % 3 == 0 else 0.0) * clampf(absf(cos(a)) * 1.4 - 0.2, 0.0, 1.0)
			paa.append(Vector2(cos(a) * lev, y * 0.56 - 0.04) * tupsu * r)
		d.alue(paa, turkki)
		soikio.call(0.0, 0.26, 0.17, 0.22, valo)  # otsan vaalea kiila
		for sx: float in [-1.0, 1.0]:
			soikio.call(sx * 0.34, -0.14, 0.17, 0.20, valo)
			soikio.call(sx * 0.235, 0.12, 0.085, 0.065, musta)
			soikio.call(sx * 0.235, 0.115, 0.055, 0.045, Color(0.72, 0.42, 0.10))
			soikio.call(sx * 0.235, 0.115, 0.027, 0.032, musta)
			soikio.call(sx * 0.235 + 0.02, 0.135, 0.012, 0.012, Color(1, 1, 1))
			d.viiva(Vector2(sx * 0.36, 0.23) * r, Vector2(sx * 0.13, 0.175) * r, 0.05 * r, musta)  # kulmat: vakava katse
		soikio.call(0.0, -0.24, 0.30, 0.25, kuono)
		soikio.call(0.0, -0.40, 0.15, 0.085, Color(0.45, 0.10, 0.09))  # avoin suu
		for sx: float in [-1.0, 1.0]:
			d.alue(PackedVector2Array([Vector2(sx * 0.11, -0.345) * r, Vector2(sx * 0.06, -0.335) * r, Vector2(sx * 0.082, -0.42) * r]), Color(0.97, 0.95, 0.86))
			d.viiva(Vector2(0, -0.31) * r, Vector2(sx * 0.17, -0.355) * r, 0.03 * r, musta)
		d.viiva(Vector2(0, -0.16) * r, Vector2(0, -0.32) * r, 0.026 * r, musta)
		soikio.call(0.0, -0.115, 0.125, 0.08, musta)
		soikio.call(-0.03, -0.085, 0.035, 0.018, Color(0.45, 0.42, 0.42))
		var k := d.valmis(n, 0.0)
		k.position.z = s * (0.025 + RAKO)
		k.rotation.y = 0.0 if s > 0.0 else PI
	return _merkitse(n, "karhunpää", koko)


## Kulmista pyöristetty monikulmio (kolmiomerkit).
static func pyorea(pts: PackedVector2Array, r: float, osia := 5) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size():
		var p := pts[i]
		var a := (pts[(i - 1 + pts.size()) % pts.size()] - p).normalized()
		var b := (pts[(i + 1) % pts.size()] - p).normalized()
		var puol := a.angle_to(b) / 2.0
		var et := r / absf(tan(puol))
		var c := p + (a + b).normalized() * r / absf(sin(puol))
		var s := p + a * et - c
		var kul := s.angle_to(p + b * et - c)
		for k in osia + 1:
			out.append(c + s.rotated(kul * k / osia))
	return out
