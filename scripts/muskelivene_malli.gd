extends RefCounted
## Muskeliveneen malli (ajo: muskelivene.gd): 80- ja 90-luvun vaihteen lasikuituinen pikavene ja 300-hevosvoimainen V8-perämoottori.
## Syvä V-pohja nousulistoineen, kalteva umpinainen keula, kumilista laidan ympäri, kaareva matala tuulilasi, topattu kojelauta
## mittareineen, kuppi-istuimet, takapenkki, moottorikaivo ja potkuri. Merkki "Muskeli 700" on keksitty. Esikuvat: ks.
## docs/tekijanoikeudet.md. Keula on -Z, vesiraja y = 0 ja oikea laita (kuskin puoli) +X. Verkot lasketaan kerran.
##
## Rungon muoto tulee kolmesta käyrästä perästä keulaan (u = 0…1): KOLI, PALLE (pohjan ja kyljen taite) ja LAITA (kannen reuna).
## Kaikki muu (kansi, sisus, raidat, tekstit, kaide, knaapit) lasketaan niistä: kylki(u, v), kansi_y(x, z) ja laita_z(z).

const Lukko := preload("res://scripts/lukko.gd")
const MeshBundle := preload("res://scripts/mesh_bundle.gd")
const Muoto := preload("res://scripts/muoto.gd")
const PINTA := preload("res://shaders/vene_pinta.gdshader")

const KOLI := [Vector3(0, -0.35, 3.42), Vector3(0, -0.355, 2.42), Vector3(0, -0.36, 1.38), Vector3(0, -0.35, 0.2), Vector3(0, -0.29, -1.0), Vector3(0, -0.1, -2.02), Vector3(0, 0.24, -2.74), Vector3(0, 0.62, -3.11)]
const PALLE := [Vector3(1.0, 0.0, 3.4424), Vector3(1.02, 0.0, 2.45), Vector3(1.03, 0.01, 1.39), Vector3(1.0, 0.05, 0.2), Vector3(0.88, 0.14, -1.0), Vector3(0.63, 0.29, -2.04), Vector3(0.31, 0.47, -2.8), Vector3(0.02, 0.65, -3.13)]
const LAITA := [Vector3(1.14, 0.9, 3.5), Vector3(1.18, 0.905, 2.5), Vector3(1.2, 0.92, 1.4), Vector3(1.18, 0.955, 0.2), Vector3(1.06, 1.01, -1.0), Vector3(0.8, 1.08, -2.1), Vector3(0.43, 1.14, -2.98), Vector3(0.03, 1.18, -3.5)]

const LATTIA := 0.16          # maton pinta
const AUKKO_Z := -0.2         # ohjaamon etureuna: kojelaudan yläreuna
const PENKKI_Z := 2.72        # takakannen etureuna
const LAITA_LEV := 0.2        # sivukannen leveys
const KAIVO := Vector3(0.47, 0.4, 2.98)  # moottorikaivon puolileveys, pohja y ja etuseinä z
const PEILI_Y := 0.42         # peräpeilin loven pohja: moottorin kiinnityskorkeus
const ISTUIN := Vector3(0.45, 0.62, 0.62)  # kuskin istuimen keskikohta, pinta y
const RATTI := Vector3(0.45, 0.965, 0.155)
const RATTI_R := 0.172
const RATTI_PAKSU := 0.0145
const RATTI_KALLISTUS := 0.55  # rad: akseli vaakatasosta ylöspäin kuskia kohti
const KAASU := Vector3(0.905, 0.72, 0.2)  # kaasuvivun nivel oikealla sivulla
const KAASU_L := 0.2
const KAASU_X := -0.075       # kahvan keskikohta nivelestä kuskiin päin
const MOOTTORI := Vector3(0, PEILI_Y, 3.63)  # kääntötappi
const KNAAPIT_Z := [-1.32, 2.45]  # köysien kiinnityskohdat laidalla
const VERSIO := 1             # nosta, jos mallin laskenta muuttuu jo julkaistussa vientiversiossa
const NAKYY := 700.0
const NAKYY_SISUS := 160.0
const NAKYY_PIENET := 32.0

static var _verkot := {}
static var _aineet := {}

var koli: PackedVector3Array
var palle: PackedVector3Array
var laita: PackedVector3Array


func _init() -> void:
	koli = Muoto.kaari(KOLI, 12)
	palle = Muoto.kaari(PALLE, 12)
	laita = Muoto.kaari(LAITA, 12)


# --- Käyttö ---------------------------------------------------------------------------------------------------------

## Rakentaa veneen parentin alle. Palauttaa liikkuvat osat: {motor, prop, wheel, kaasu, neula_v, neula_r, lippu, lepuuttajat}.
## Lepuuttajat ovat oikealla laidalla (+X); käyttäjä peilaa ne laiturin puolelle ja piilottaa ajossa.
static func rakenna(parent: Node3D) -> Dictionary:
	var v: Dictionary = Lukko.hae(_verkot, "vene") if Lukko.on(_verkot, "vene") else {}
	if v.is_empty():
		v = _lataa_tai_laske()
		Lukko.aseta(_verkot, "vene", v)
	_solmu(parent, v.runko, "Runko", NAKYY)
	_solmu(parent, v.sisus, "Sisus", NAKYY_SISUS)
	_solmu(parent, v.pehmusteet, "Pehmusteet", NAKYY_SISUS).set_meta("pehmea", true)  # läpimenotesti: istuja painuu vaahtomuoviin
	_solmu(parent, v.pienet, "Pienet", NAKYY_PIENET).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_solmu(parent, v.lasi, "Tuulilasi", NAKYY).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lepuuttajat := _solmu(parent, v.lepuuttajat, "Lepuuttajat", NAKYY_SISUS)
	var motor := Node3D.new()
	motor.name = "Moottori"
	motor.position = MOOTTORI
	parent.add_child(motor)
	_solmu(motor, v.moottori, "Kone", NAKYY)
	var prop := Node3D.new()
	prop.name = "Potkuri"
	prop.position = POTKURI
	motor.add_child(prop)
	_solmu(prop, v.potkuri, "Lavat", NAKYY_SISUS)
	var pv := Node3D.new()
	pv.transform = _ratti_tf()
	parent.add_child(pv)
	var wheel := _solmu(pv, v.ratti, "Ratti", NAKYY_SISUS)
	var kaasu := _solmu(parent, v.kaasu, "Kaasu", NAKYY_SISUS)
	kaasu.position = KAASU
	var neulat := []
	for k in 2:
		var n := _solmu(parent, v.neula, "Neula%d" % k, NAKYY_PIENET)
		n.transform = _taulu_tf() * Transform3D(Basis(), Vector3(MITTARIT[k].x, MITTARIT[k].y, 0.009))
		neulat.append(n)
	var lippu := _solmu(parent, v.lippu, "Lippu", NAKYY_SISUS)
	lippu.material_override = _lippumat()
	lippu.position = LIPPU
	var out := {"motor": motor, "prop": prop, "wheel": wheel, "kaasu": kaasu, "neula_v": neulat[0], "neula_r": neulat[1], "lippu": lippu, "lepuuttajat": lepuuttajat}
	ohjaa(out, 0.0, 0.0, 0.0)
	return out


## Verkot levyvälimuistista (mesh_bundle.gd) tai laskettuina (n. 0,6 s). Lähdekoodin tiiviste on nipussa: jos laskenta on muuttunut,
## vanha ei kelpaa. Vientiversiossa lähdekoodia ei voi lukea, ja silloin kelpaa samasta commitista leivottu nippu.
static func _lataa_tai_laske() -> Dictionary:
	var lahde := FileAccess.get_file_as_string("res://scripts/muskelivene_malli.gd") + FileAccess.get_file_as_string("res://scripts/muoto.gd")
	var v := MeshBundle.load_dict("muskelivene", "v%d" % VERSIO)
	if not v.is_empty() and (lahde == "" or v.get("lahde", 0) == lahde.hash()):
		return v
	var malli: RefCounted = new()
	v = malli._laske()
	v["lahde"] = lahde.hash()
	if DisplayServer.get_name() != "headless":  # ilman näyttöä verkkojen taulukot jäävät tyhjiksi
		MeshBundle.save_dict("muskelivene", "v%d" % VERSIO, v)
	return v


static func _solmu(parent: Node3D, m: Mesh, nimi: String, nakyy: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nimi
	mi.mesh = m
	mi.visibility_range_end = nakyy
	parent.add_child(mi)
	return mi


## Hallintalaitteet: ratti (rad, + vasemmalle), kaasu -1…1 ja vauhti 0…1 (nopeusmittari). Kutsu joka ruutu.
static func ohjaa(o: Dictionary, ratti: float, kaasu: float, vauhti: float) -> void:
	o.wheel.rotation.y = ratti
	o.motor.rotation.y = clampf(-ratti * 0.22, -0.3, 0.3)  # potkuri työntää perän sivuun: vasemmalle käännettäessä perä oikealle
	var kulma := -kaasu * (0.75 if kaasu > 0.0 else 0.45)
	o.kaasu.rotation.x = kulma
	o.neula_v.rotation.z = lerpf(NEULA, -NEULA, clampf(vauhti, 0.0, 1.0))
	o.neula_r.rotation.z = lerpf(NEULA, -NEULA, clampf(0.13 + 0.62 * absf(kaasu) + 0.15 * vauhti, 0.0, 1.0))


## Käsien paikat veneen avaruudessa: vasen ratin kehällä kello kymmenessä (liukuu kehällä), oikea kaasukahvalla.
static func otteet(ratti: float, kaasu: float) -> Array:
	var a := deg_to_rad(-68.0) - clampf(ratti, -0.55, 0.55)
	var vasen := _ratti_tf() * (Vector3(sin(a), 0, -cos(a)) * RATTI_R)
	var kulma := -kaasu * (0.75 if kaasu > 0.0 else 0.45)
	return [vasen, KAASU + Basis(Vector3.RIGHT, kulma) * Vector3(KAASU_X, KAASU_L, 0)]


static func _ratti_tf() -> Transform3D:
	var a := RATTI_KALLISTUS
	return Transform3D(Basis(Vector3.RIGHT, Vector3(0, sin(a), cos(a)), Vector3(0, -cos(a), sin(a))), RATTI)


## Köyden kiinnityskohta laidalla: puoli s (+1 = oikea) ja knaapi k (0 = keulan, 1 = perän puoli).
static func knaapi(s: float, k: int) -> Vector3:
	var malli: RefCounted = new()
	var z: float = KNAAPIT_Z[k]
	var x: float = (malli.laita_z(z) as Vector3).x - 0.075
	return Vector3(s * x, malli.kansi_y(x, z) + 0.035, z)


# --- Rungon muoto ---------------------------------------------------------------------------------------------------

static func _c(k: PackedVector3Array, u: float) -> Vector3:
	var t := clampf(u, 0.0, 1.0) * (k.size() - 1)
	var i := mini(int(t), k.size() - 2)
	return k[i].lerp(k[i + 1], t - i)


## Kyljen piste oikealla: u = perästä keulaan, v = palteesta laitaan. Perässä kylki on hieman kupera, keulassa kovera.
func kylki(u: float, v: float) -> Vector3:
	var s := _c(laita, u)
	var p := _c(palle, u).lerp(s, v)
	p.x += lerpf(0.045, -0.045, smoothstep(0.3, 0.8, u)) * sin(PI * clampf(v, 0.0, 1.0)) * minf(1.0, s.x / 0.4)
	return p


func kylki_n(u: float, v: float) -> Vector3:
	var a := kylki(u + 0.004, v) - kylki(u - 0.004, v)
	var b := kylki(u, v + 0.02) - kylki(u, v - 0.02)
	var n := a.cross(b).normalized()
	return n if n.x >= 0.0 else -n


func pohja(u: float, w: float) -> Vector3:
	return _c(koli, u).lerp(_c(palle, u), w)


## Laidan piste kohdassa z.
func laita_z(z: float) -> Vector3:
	var a := 0
	var b := laita.size() - 1
	while b - a > 1:
		var m := (a + b) / 2
		if laita[m].z > z:
			a = m
		else:
			b = m
	return laita[a].lerp(laita[b], clampf(inverse_lerp(laita[a].z, laita[b].z, z), 0.0, 1.0))


func _u(z: float) -> float:
	var a := 0.0
	var b := 1.0
	for i in 16:
		var m := (a + b) / 2.0
		if _c(laita, m).z > z:
			a = m
		else:
			b = m
	return a


## Kannen pinta: laidalla pyöristys, keulakannella ja kojelaudan päällä kupu, joka madaltuu ohjaamon sivuilla.
func kansi_y(x: float, z: float) -> float:
	var e := laita_z(z)
	var d := maxf(e.x - absf(x), 0.0)
	var r := 1.0 - clampf(d / 0.06, 0.0, 1.0)
	var kupu := lerpf(0.015, 0.19, smoothstep(-3.4, -0.75, z)) if z < -0.5 else lerpf(0.19, 0.03, smoothstep(-0.25, 0.8, z))
	return e.y + 0.05 * sqrt(1.0 - r * r) + kupu * (1.0 - pow(absf(x) / maxf(e.x, 0.01), 2.0))


func _kp(x: float, z: float, irti := 0.0) -> Vector3:
	return Vector3(x, kansi_y(x, z) + irti, z)


# --- Aineet ---------------------------------------------------------------------------------------------------------

## nimi: [väri, laji, karheus, metalli, hile, vesiraja] (vene_pinta.gdshader)
const AINEET := {
	"valko": [Color(0.93, 0.93, 0.9), 0, 0.2, 0.0, 0.0, 1.0],
	"puna": [Color(0.7, 0.035, 0.045), 0, 0.16, 0.15, 0.6, 1.0],
	"oranssi": [Color(0.93, 0.36, 0.03), 0, 0.2, 0.0, 0.0, 1.0],
	"sini": [Color(0.03, 0.05, 0.17), 0, 0.2, 0.0, 0.3, 1.0],
	"pohja": [Color(0.27, 0.04, 0.045), 0, 0.5, 0.0, 0.0, 1.0],
	"kansi": [Color(0.94, 0.935, 0.9), 0, 0.24, 0.0, 0.0, 0.0],
	"karhea": [Color(0.77, 0.78, 0.78), 1, 0.7, 0.0, 0.0, 0.0],
	"nahka_v": [Color(0.86, 0.85, 0.8), 2, 0.48, 0.0, 0.0, 0.0],
	"nahka_p": [Color(0.55, 0.035, 0.04), 2, 0.45, 0.0, 0.0, 0.0],
	"nahka_h": [Color(0.105, 0.105, 0.12), 2, 0.55, 0.0, 0.0, 0.0],
	"matto": [Color(0.15, 0.18, 0.23), 3, 1.0, 0.0, 0.0, 0.0],
	"tumma": [Color(0.06, 0.06, 0.065), 3, 1.0, 0.0, 0.0, 0.0],
	"alumiini": [Color(0.66, 0.67, 0.69), 4, 0.38, 0.9, 0.0, 0.0],
	"teras": [Color(0.82, 0.83, 0.85), 4, 0.14, 1.0, 0.0, 0.0],
	"kone": [Color(0.035, 0.04, 0.05), 0, 0.22, 0.3, 0.5, 0.0],
	"kone_h": [Color(0.075, 0.08, 0.095), 0, 0.36, 0.3, 0.25, 0.0],
	"kone_v": [Color(0.9, 0.9, 0.88), 0, 0.3, 0.0, 0.0, 0.0],
	"kone_p": [Color(0.74, 0.03, 0.04), 0, 0.25, 0.0, 0.2, 0.0],
	"musta": [Color(0.025, 0.025, 0.028), 4, 0.42, 0.0, 0.0, 0.0],
	"kumi": [Color(0.03, 0.03, 0.032), 4, 0.72, 0.0, 0.0, 0.0],
	"taulu": [Color(0.09, 0.09, 0.1), 2, 0.5, 0.0, 0.0, 0.0],
	"liivi": [Color(0.95, 0.27, 0.03), 2, 0.8, 0.0, 0.0, 0.0],
	"sammutin": [Color(0.75, 0.03, 0.03), 0, 0.3, 0.0, 0.0, 0.0],
	"koysi": [Color(0.88, 0.87, 0.8), 3, 0.9, 0.0, 0.0, 0.0],
	"lepuuttaja": [Color(0.9, 0.9, 0.87), 4, 0.45, 0.0, 0.0, 0.0],
}


static func _a(nimi: String) -> Material:
	if Lukko.on(_aineet, nimi):
		return Lukko.hae(_aineet, nimi)
	var m: Material
	if AINEET.has(nimi):
		var t: Array = AINEET[nimi]
		var s := ShaderMaterial.new()
		s.shader = PINTA
		s.set_shader_parameter("vari", t[0])
		s.set_shader_parameter("laji", t[1])
		s.set_shader_parameter("karheus", t[2])
		s.set_shader_parameter("metalli", t[3])
		s.set_shader_parameter("hile", t[4])
		s.set_shader_parameter("vesiraja", t[5])
		m = s
	else:
		var s := StandardMaterial3D.new()
		var t: Array = {"lasi": [Color(0.16, 0.19, 0.21, 0.42), 0.04], "luukku": [Color(0.05, 0.055, 0.06), 0.06], "mittarilasi": [Color(0.7, 0.8, 0.85, 0.1), 0.03], "merkki": [Color(0.95, 0.95, 0.92), 0.5],
			"neula": [Color(0.95, 0.12, 0.04), 0.4], "naytto": [Color(0.16, 0.3, 0.12), 0.3], "valo_p": [Color(0.8, 0.02, 0.02), 0.1], "valo_v": [Color(0.0, 0.5, 0.16), 0.1], "valo_k": [Color(0.95, 0.94, 0.86), 0.12]}[nimi]
		s.albedo_color = t[0]
		s.roughness = t[1]
		if t[0].a < 1.0:
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.cull_mode = BaseMaterial3D.CULL_DISABLED
		if nimi in ["merkki", "neula", "naytto"]:
			s.emission_enabled = true
			s.emission = t[0]
			s.emission_energy_multiplier = 0.25
		m = s
	Lukko.aseta(_aineet, nimi, m)
	return m


# --- Verkot ---------------------------------------------------------------------------------------------------------

func _laske() -> Dictionary:
	var u := Muoto.new()
	_runko(u)
	_kansi(u)
	_raidat(u)
	_helat(u)
	var s := Muoto.new()
	_ohjaamo(s)
	var h := Muoto.new()
	_istuimet(s, h)
	var p := Muoto.new()
	_kojeet(p)
	var l := Muoto.new()
	_tuulilasi(u, l)
	return {"runko": _tarkkuudet(u), "sisus": _tarkkuudet(s), "pehmusteet": _tarkkuudet(h), "pienet": _tarkkuudet(p), "lasi": l.verkko(), "moottori": _moottori(), "potkuri": _potkuri(), "ratti": _ratti(), "kaasu": _kaasu(),
		"neula": _neula(), "lepuuttajat": _lepuuttajat(), "lippu": _lippu()}


## Kerätyt osat verkoksi, jonka moottori piirtää kaukaa harvempana (LOD-tasot): yhteiset kärjet yhdistetään ensin.
static func _tarkkuudet(m: Muoto) -> ArrayMesh:
	var im := ImporterMesh.new()
	for mat: Material in m._jarj:
		var o: Array = m._osat[mat]
		if (o[0] as PackedVector3Array).is_empty():
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = o[0]
		a[Mesh.ARRAY_NORMAL] = o[1]
		var st := SurfaceTool.new()
		st.create_from_arrays(a)
		st.index()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, mat)
	im.generate_lods(40.0, 0.0, [])
	return im.get_mesh()


## Sama osa molemmille puolille: tee(s), ja Muodon tf peilaa x:n.
static func _molemmat(m: Muoto, tee: Callable, tf := Transform3D.IDENTITY) -> void:
	for s: float in [1.0, -1.0]:
		m.tf = Transform3D(Basis.from_scale(Vector3(s, 1, 1)), Vector3.ZERO) * tf
		tee.call(s)
	m.tf = Transform3D.IDENTITY


func _runko(m: Muoto) -> void:
	var n := 62
	_molemmat(m, func(_s: float) -> void:
		var kyl := []
		var poh := []
		for i in n + 1:
			var u := float(i) / n
			var a := PackedVector3Array()
			for k in 15:
				a.append(kylki(u, k / 14.0))
			kyl.append(a)
			var b := PackedVector3Array()
			for k in 5:
				b.append(pohja(u, k / 4.0))
			poh.append(b)
		m.avoin(kyl, _a("valko"), Vector3(1, 0, -0.1))
		m.avoin(poh, _a("pohja"), Vector3(0.4, -1, 0))
		# Palteen lista ja kaksi nousulistaa: kolmiopoikkileikkaus pintaa pitkin.
		for t: Array in [[1.0, 0.0, 0.985, 0.034, "valko"], [0.7, 0.0, 0.8, 0.026, "pohja"], [0.4, 0.0, 0.72, 0.024, "pohja"]]:
			var r := []
			for i in 31:
				var u := lerpf(t[1], t[2], i / 30.0)
				var c := pohja(u, t[0])
				var koko: float = t[3] * minf(1.0, minf((1.0 - i / 30.0) * 5.0 + 0.12, 1.0))
				var sis := pohja(u, t[0] - 0.09)
				var alas := (c - sis).cross(Vector3(0, 0, 1)).normalized()
				if alas.y > 0.0:
					alas = -alas
				if t[0] == 1.0:
					r.append(PackedVector3Array([kylki(u, 0.05) + Vector3(-0.004, 0, 0), c + Vector3(koko, 0.002, 0), c + Vector3(koko * 0.75, -koko * 0.45, 0), c - (c - sis) * 0.6]))
				else:
					r.append(PackedVector3Array([c + Vector3(0, 0.006, 0), c + Vector3(0, 0.006, 0) + alas * koko * 1.15, c.lerp(sis, 0.5) + alas * koko * 0.75, sis - alas * 0.004]))
			m.loft(r, _a(t[4]), true, 25.0)
		# Kumilista laidan ympäri ja siinä teräsnauha.
		var lista := []
		var nauha := []
		for i in 53:
			var u := i / 52.0
			var c := _c(laita, u)
			var ulos := _ulos(u)
			var y := Vector3.UP
			lista.append(PackedVector3Array([c - ulos * 0.006 - y * 0.036, c + ulos * 0.02 - y * 0.034, c + ulos * 0.033 - y * 0.018, c + ulos * 0.033 + y * 0.002, c + ulos * 0.02 + y * 0.018, c - ulos * 0.004 + y * 0.022]))
			nauha.append(c + ulos * 0.032 - y * 0.008)
		m.loft(lista, _a("kumi"), true, 35.0)
		m.putki(nauha, 0.0065, _a("teras"), 6, 1))
	# Keulan vannas: teräsnauha, joka sulkee puoliskojen välin, ja vetosilmukka.
	var ov := PackedVector3Array()
	var vv := PackedVector3Array()
	var kv := PackedVector3Array()
	for k in 13:
		var p := kylki(1.0, k / 12.0)
		ov.append(p)
		kv.append(Vector3(0, p.y, p.z - 0.012))
		vv.append(Vector3(-p.x, p.y, p.z))
	m.avoin([ov, kv, vv], _a("valko"), Vector3(0, -0.4, -1), 80.0)
	m.avoin([PackedVector3Array([palle[-1], Vector3(-palle[-1].x, palle[-1].y, palle[-1].z)]), PackedVector3Array([koli[-1], koli[-1]])], _a("pohja"), Vector3(0, -0.6, -1))
	var vp := kylki(1.0, 0.36)
	m.putki([Vector3(0, vp.y + 0.045, vp.z - 0.03), Vector3(0, vp.y + 0.04, vp.z - 0.075), Vector3(0, vp.y, vp.z - 0.075), Vector3(0, vp.y - 0.045, vp.z - 0.05), Vector3(0, vp.y - 0.045, vp.z + 0.02)], 0.009, _a("teras"), 8, 4)
	# Kumilistan keulakappale.
	var kk := _c(laita, 1.0)
	m.tf = Transform3D(Basis(), Vector3(0, kk.y - 0.008, kk.z - 0.012))
	m.sorvi(Vector3(0, -0.036, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.044, 0), Vector2(0.052, 0.012), Vector2(0.053, 0.055), Vector2(0.047, 0.078), Vector2(0.03, 0.092), Vector2(0, 0.097)], _a("teras"), 20)
	m.tf = Transform3D.IDENTITY
	# Peräpeili: yksi monikulmio, jossa on lovi moottorille.
	var r := PackedVector3Array()
	for k in 11:
		r.append(kylki(0.0, 1.0 - k / 10.0))
	r.append(koli[0])
	for k in 11:
		var p := kylki(0.0, k / 10.0)
		r.append(Vector3(-p.x, p.y, p.z))
	var kansi := []
	for d: float in [0.01, 0.03, 0.07, 0.25, 0.45]:
		kansi.append(laita[0].x - d)
	kansi.append(KAIVO.x)
	for x: float in kansi:
		r.append(Vector3(-x, kansi_y(x, 3.5), _peili_z(kansi_y(x, 3.5))))
	r.append(Vector3(-KAIVO.x, PEILI_Y, _peili_z(PEILI_Y)))
	r.append(Vector3(KAIVO.x, PEILI_Y, _peili_z(PEILI_Y)))
	kansi.reverse()
	for x: float in kansi:
		r.append(Vector3(x, kansi_y(x, 3.5), _peili_z(kansi_y(x, 3.5))))
	m.kansi(r, Vector3(0, -0.064, 1), _a("valko"))


## Peräpeilin kalteva taso.
static func _peili_z(y: float) -> float:
	return 3.5 - 0.064 * (0.9 - y)


## Laidan suunta ulospäin vaakatasossa.
func _ulos(u: float) -> Vector3:
	var t := _c(laita, u + 0.01) - _c(laita, u - 0.01)
	var n := Vector3(-t.z, 0, t.x).normalized()
	return n if n.x >= 0.0 else -n


func _kansi(m: Muoto) -> void:
	var ka := _a("kansi")
	# Keulakansi laidasta laitaan ohjaamon etureunaan asti.
	var g := []
	for i in 34:
		var z := lerpf(-3.498, AUKKO_Z, i / 33.0)
		var hw := laita_z(z).x
		var oik := []
		for d: float in [0.0, 0.004, 0.014, 0.032, 0.06]:
			oik.append(hw - minf(d, hw * d / 0.12))
		var alku: float = oik[-1]
		for k in range(1, 7):
			oik.append(alku * (1.0 - k / 6.0))
		var rivi := PackedVector3Array()
		for x: float in oik:
			rivi.append(_kp(-x, z))
		for k in range(oik.size() - 2, -1, -1):
			rivi.append(_kp(oik[k], z))
		g.append(rivi)
	m.avoin(g, ka, Vector3.UP)
	_molemmat(m, func(_s: float) -> void:
		# Sivukansi, pyöristetty reuna ja ohjaamon sisäseinä samana pintana.
		var sg := []
		for i in 17:
			var z := lerpf(AUKKO_Z, PENKKI_Z, i / 16.0)
			var e := laita_z(z)
			var rivi := PackedVector3Array()
			for d: float in [0.0, 0.004, 0.014, 0.032, 0.06, 0.12, 0.175]:
				rivi.append(_kp(e.x - d, z))
			var yk := kansi_y(e.x - 0.175, z)
			rivi.append(Vector3(e.x - 0.19, yk - 0.005, z))
			rivi.append(Vector3(e.x - 0.198, yk - 0.016, z))
			rivi.append(Vector3(e.x - LAITA_LEV, yk - 0.032, z))
			rivi.append(Vector3(e.x - 0.206, 0.72, z))
			rivi.append(Vector3(e.x - 0.216, 0.45, z))
			rivi.append(Vector3(e.x - 0.236, LATTIA + 0.04, z))
			rivi.append(Vector3(e.x - 0.26, LATTIA, z))
			sg.append(rivi)
		m.avoin(sg, ka, Vector3(-0.4, 1, 0))
		# Takakansi kaivon sivuilla ja kaivon sivuseinä.
		var tg := []
		for i in 9:
			var z := lerpf(PENKKI_Z, 3.5, i / 8.0)
			var e := laita_z(z)
			var rivi := PackedVector3Array()
			for d: float in [0.0, 0.004, 0.014, 0.032, 0.06]:
				rivi.append(_kp(e.x - d, z))
			for k in 5:
				rivi.append(_kp(lerpf(e.x - 0.06, KAIVO.x, (k + 1) / 5.0), z))
			tg.append(rivi)
		m.avoin(tg, ka, Vector3.UP)
		var yk0 := kansi_y(KAIVO.x, KAIVO.z)
		var yk1 := kansi_y(KAIVO.x, 3.5)
		m.avoin([PackedVector3Array([Vector3(KAIVO.x, yk0, KAIVO.z), Vector3(KAIVO.x, KAIVO.y, KAIVO.z)]), PackedVector3Array([Vector3(KAIVO.x, yk1, 3.5), Vector3(KAIVO.x, KAIVO.y, _peili_z(KAIVO.y))])], ka, Vector3.LEFT)
		# Kaivon reunalista.
		m.putki([Vector3(KAIVO.x, yk0, KAIVO.z), Vector3(KAIVO.x, yk1, 3.5)], 0.012, _a("kansi"), 8, 1))
	# Takakannen keskiosa, kaivon etuseinä ja pohja sekä penkin takainen seinä.
	var kg := []
	for z: float in [PENKKI_Z, 2.85, KAIVO.z]:
		var rivi := PackedVector3Array()
		for k in 7:
			rivi.append(_kp(lerpf(-KAIVO.x, KAIVO.x, k / 6.0), z))
		kg.append(rivi)
	m.avoin(kg, ka, Vector3.UP)
	var yla := PackedVector3Array()
	var ala := PackedVector3Array()
	for k in 7:
		var x := lerpf(-KAIVO.x, KAIVO.x, k / 6.0)
		yla.append(_kp(x, KAIVO.z))
		ala.append(Vector3(x, KAIVO.y, KAIVO.z))
	m.avoin([yla, ala], ka, Vector3.BACK)
	m.putki([yla[0], yla[3], yla[6]], 0.012, ka, 8, 4)
	var pz := _peili_z(KAIVO.y)
	m.avoin([PackedVector3Array([Vector3(-KAIVO.x, KAIVO.y, KAIVO.z), Vector3(KAIVO.x, KAIVO.y, KAIVO.z)]), PackedVector3Array([Vector3(-KAIVO.x, KAIVO.y, pz), Vector3(KAIVO.x, KAIVO.y, pz)])], ka, Vector3.UP)
	# Loven sisäpinta (peilin paksuus) kaivon pohjan ja loven reunan välissä sekä alumiininen vahvikelevy.
	m.runko([[pz - 0.05, PEILI_Y + 0.004, KAIVO.y - 0.01, KAIVO.x - 0.002], [pz + 0.004, PEILI_Y + 0.004, KAIVO.y - 0.01, KAIVO.x - 0.002]], _a("alumiini"), 12, 12.0)
	var we := laita_z(PENKKI_Z).x - LAITA_LEV
	var sy := PackedVector3Array()
	var sa := PackedVector3Array()
	for k in 13:
		var x := lerpf(-we, we, k / 12.0)
		sy.append(_kp(x, PENKKI_Z))
		sa.append(Vector3(x, LATTIA, PENKKI_Z))
	m.avoin([sy, sa], ka, Vector3.FORWARD)
	# Liukuestekentät: keulakansi luukun kahta puolta ja takakannen kulmat.
	_molemmat(m, func(_s: float) -> void:
		_liukueste(m, func(z: float) -> Vector2: return Vector2(0.33, laita_z(z).x - 0.17), -2.42, -1.18, 14)
		_liukueste(m, func(z: float) -> Vector2: return Vector2(KAIVO.x + 0.06, laita_z(z).x - 0.12), 2.84, 3.4, 6)
		_liukueste(m, func(z: float) -> Vector2: return Vector2(laita_z(z).x - 0.165, laita_z(z).x - 0.055), 0.55, 2.2, 10))
	_liukueste(m, func(z: float) -> Vector2: return Vector2(-1, 1) * (laita_z(z).x - 0.17), -3.02, -2.5, 7)


## Liukuestekenttä kannen pinnassa: x-rajat(z) -> Vector2, päät pyöristetty.
func _liukueste(m: Muoto, rajat: Callable, z0: float, z1: float, n: int) -> void:
	var g := []
	var zt := [0.0, 0.0015, 0.006, 0.014, 0.028, 0.05].map(func(d: float) -> float: return z0 + d)
	for i in range(1, n):
		zt.append(lerpf(z0 + 0.05, z1 - 0.05, i / float(n)))
	for d: float in [0.05, 0.028, 0.014, 0.006, 0.0015, 0.0]:
		zt.append(z1 - d)
	for z: float in zt:
		var x: Vector2 = rajat.call(z)
		var reuna := minf(z - z0, z1 - z)
		var sis := 0.05 * (1.0 - sqrt(clampf(1.0 - pow(1.0 - minf(reuna / 0.05, 1.0), 2.0), 0.0, 1.0)))
		x = Vector2(x.x + sis, x.y - sis)
		var rivi := PackedVector3Array()
		for k in 9:
			rivi.append(_kp(lerpf(x.x, x.y, k / 8.0), z, 0.003))
		g.append(rivi)
	m.avoin(g, _a("karhea"), Vector3.UP)


# --- Raidat ja tekstit ----------------------------------------------------------------------------------------------

func _raidat(m: Muoto) -> void:
	# Pyyhkäisy perästä keulaan: punainen kenttä kapenee ja nousee keulaa kohti, sen alla oranssi ja sininen viiva. Perässä kolme vinoa
	# katkosta.
	var yla := func(u: float) -> float: return lerpf(0.9, 0.87, u)
	var ala := func(u: float) -> float: return lerpf(0.44, 0.82, pow(clampf(u / 0.93, 0.0, 1.0), 1.25))
	_molemmat(m, func(_s: float) -> void:
		for q: Vector2 in [Vector2(0.03, 0.05), Vector2(0.062, 0.095), Vector2(0.107, 0.93)]:
			_raita(m, ala, yla, q.x, q.y, 40 if q.y > 0.5 else 2, _a("puna"), 0.05, 6)
		for t: Array in [[0.035, 0.03, 0.9, "oranssi"], [0.075, 0.018, 0.84, "sini"]]:
			_raita(m, func(u: float) -> float: return (ala.call(u) as float) - t[0] * lerpf(1.0, 0.75, u) - t[1] * lerpf(1.0, 0.35, u), func(u: float) -> float: return (ala.call(u) as float) - t[0] * lerpf(1.0, 0.75, u), 0.125, t[2], 36, _a(t[3]), 0.05, 1)
		# Kaksi ohutta raitaa keulakannella laidan suuntaisesti.
		for t: Array in [[0.092, 0.122, "puna"], [0.13, 0.138, "sini"]]:
			var g := []
			for i in 29:
				var z := lerpf(-3.05, AUKKO_Z + 0.05, i / 28.0)
				var x := laita_z(z).x
				g.append(PackedVector3Array([_kp(x - t[0], z, 0.0025), _kp(x - t[1], z, 0.0025)]))
			m.avoin(g, _a(t[2]), Vector3.UP))
	for s: float in [1.0, -1.0]:
		_kylkiteksti(m, "Muskeli", "sivellin", 0.17, _a("puna"), s, 0.205, 0.215)
		_kylkiteksti(m, "700", "lihava", 0.105, _a("sini"), s, 0.205 + s * 0.076, 0.2)
		_kylkiteksti(m, "O 2714", "virallinen", 0.11, _a("musta"), s, 0.7, 0.42)
	# Merkki peräpeilin oikealla puolella (vasemmalla ovat uimaportaat).
	_teksti(m, "Muskeli", "sivellin", 0.12, _a("puna"), func(q: Vector2) -> Array:
		var y := 0.64 + q.y
		return [Vector3(q.x + 0.79, y, _peili_z(y) + 0.003), Vector3(0, -0.064, 1).normalized()])


## Raita kyljen pinnassa: ala ja yla = Callable(u) -> v, päät vinossa (kalt = u:n siirtymä v:n mukaan).
func _raita(m: Muoto, ala: Callable, yla: Callable, u0: float, u1: float, n: int, mat: Material, kalt: float, leveita: int) -> void:
	var g := []
	for i in n + 1:
		var u := lerpf(u0, u1, i / float(n))
		var a: float = ala.call(u)
		var b: float = yla.call(u)
		var rivi := PackedVector3Array()
		for k in leveita + 1:
			var v := lerpf(a, b, k / float(leveita))
			var uu := u + kalt * (v - 0.65)
			rivi.append(kylki(uu, v) + kylki_n(uu, v) * 0.0032)
		g.append(rivi)
	m.avoin(g, mat, Vector3(1, 0, -0.1))


## Teksti kyljessä keskikohdassa (u, v), luettavissa ulkoa molemmilta puolilta.
func _kylkiteksti(m: Muoto, t: String, fontti: String, kork: float, mat: Material, s: float, u: float, v: float) -> void:
	var du := 0.02 / kylki(u - 0.01, v).distance_to(kylki(u + 0.01, v))
	var dv := 1.0 / kylki(u, 0.0).distance_to(kylki(u, 1.0))
	_teksti(m, t, fontti, kork, mat, func(q: Vector2) -> Array:
		var uu := u + s * q.x * du
		var vv := v + q.y * dv
		var n := kylki_n(uu, vv)
		return [(kylki(uu, vv) + n * 0.0036) * Vector3(s, 1, 1), n * Vector3(s, 1, 1)])


## Teksti pinnalle kolmioina: kohta(Vector2 keskeltä metreinä) -> [paikka, normaali]. kork = ison kirjaimen korkeus.
static func _teksti(m: Muoto, t: String, fontti: String, kork: float, mat: Material, kohta: Callable) -> void:
	var tm := TextMesh.new()
	tm.text = t
	tm.font = ThemeDB.fallback_font
	tm.font_size = 64
	tm.pixel_size = kork / (64.0 * 0.7)
	tm.depth = 0.0
	tm.curve_step = 1.5
	var c := tm.get_aabb().get_center()
	var a := tm.get_mesh_arrays()
	var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var out := []
	for p in pv:
		out.append(kohta.call(Vector2(p.x - c.x, p.y - c.y)))
	var o := m._pinta(mat)
	for k in range(0, idx.size(), 3):
		var p0: Array = out[idx[k]]
		var p1: Array = out[idx[k + 1]]
		var p2: Array = out[idx[k + 2]]
		Muoto._kolmio(o, m.tf * p0[0], m.tf * p1[0], m.tf * p2[0], m.tf.basis * p0[1], m.tf.basis * p1[1], m.tf.basis * p2[1])


# --- Helat ----------------------------------------------------------------------------------------------------------

const LIPPU := Vector3(0.93, 0.98, 3.36)  # lipputangon juuri


func _helat(m: Muoto) -> void:
	var te := _a("teras")
	# Keulakaide yhtenä putkena laidalta keulan ympäri toiselle laidalle; pylväät kannesta putkeen.
	var kaide := func(z: float, h: float) -> Vector3: return _kp(maxf(laita_z(z).x - 0.075, 0.0), z, h)
	var oik := [kaide.call(-1.55, 0.0), kaide.call(-1.68, 0.13), kaide.call(-1.98, 0.215), kaide.call(-2.5, 0.25), kaide.call(-3.0, 0.27), Vector3(0.14, 1.475, -3.33)]
	var kaikki := oik.duplicate()
	kaikki.append(Vector3(0, 1.48, -3.4))
	for k in range(oik.size() - 1, -1, -1):
		kaikki.append((oik[k] as Vector3) * Vector3(-1, 1, 1))
	m.putki(kaikki, 0.0125, te, 8, 6)
	_molemmat(m, func(_s: float) -> void:
		for t: Vector2 in [Vector2(-2.2, 0.23), Vector2(-2.92, 0.266)]:
			var juuri: Vector3 = kaide.call(t.x + 0.05, 0.0)
			m.tanko(juuri, kaide.call(t.x, t.y), 0.0105, te)
			_laippa(m, juuri, 0.03)
		_laippa(m, kaide.call(-1.55, 0.0), 0.032)
		# Knaapit laidoilla ja perässä.
		for z: float in KNAAPIT_Z + [3.3]:
			var x := laita_z(z).x - 0.075
			_knaapi(m, _kp(x, z), Vector3(0, 0, 1))
		# Kaiutin sivuseinässä ja mukiteline sivukannella.
		var sx := laita_z(1.35).x - 0.215
		m.sorvi(Vector3(sx, 0.52, 1.35), Vector3(-1, 0.02, 0), [Vector2(0.085, 0), Vector2(0.085, 0.01), Vector2(0.076, 0.014), Vector2(0.072, 0.008), Vector2(0.03, 0.004), Vector2(0.022, 0.012), Vector2(0, 0.014)], _a("musta"), 20))
	_knaapi(m, _kp(0, -3.05), Vector3(0, 0, 1))
	# Kulkuvalot: keulassa puna-vihreä, perässä valkoinen tangon päässä.
	var kv := _kp(0, -3.33)
	m.runko([[-3.415, kv.y + 0.03, kv.y - 0.01, 0.012], [-3.385, kv.y + 0.055, kv.y - 0.01, 0.036], [-3.33, kv.y + 0.06, kv.y - 0.01, 0.04], [-3.25, kv.y + 0.03, kv.y - 0.01, 0.016]], te, 14, 3.0)
	for s: float in [1.0, -1.0]:
		m.tf = Transform3D(Basis(), Vector3(s * 0.03, kv.y + 0.03, -3.378))
		m.sorvi(Vector3.ZERO, Vector3(s * 0.8, 0, -0.6), [Vector2(0.017, 0), Vector2(0.015, 0.009), Vector2(0.008, 0.015), Vector2(0, 0.017)], _a("valo_v" if s > 0.0 else "valo_p"), 12)
	m.tf = Transform3D.IDENTITY
	var pv := _kp(-0.93, 3.36)
	_laippa(m, pv, 0.035)
	m.tanko(pv, pv + Vector3(0, 0.72, 0.05), 0.0095, te)
	m.sorvi(pv + Vector3(0, 0.72, 0.05), Vector3.UP, [Vector2(0, 0), Vector2(0.024, 0), Vector2(0.026, 0.01), Vector2(0.026, 0.05), Vector2(0.018, 0.062), Vector2(0, 0.066)], _a("valo_k"), 14)
	m.sorvi(pv + Vector3(0, 0.785, 0.055), Vector3.UP, [Vector2(0, 0), Vector2(0.026, 0), Vector2(0.022, 0.01), Vector2(0, 0.012)], _a("musta"), 14)
	# Lipputanko takakaarteessa.
	var lp := _kp(LIPPU.x, LIPPU.z)
	_laippa(m, lp, 0.035)
	m.tanko(lp, lp + LIPPU_TANKO, 0.0125, _a("valko"), 0.009)
	m.sorvi(lp + LIPPU_TANKO, LIPPU_TANKO, [Vector2(0, 0), Vector2(0.018, 0.004), Vector2(0.02, 0.018), Vector2(0.012, 0.032), Vector2(0, 0.036)], te, 12)
	# Keulan savulasiluukku kehyksineen ja ankkuriboksin kansi renkaineen.
	_luukku(m, -1.83, 0.25, 0.23)
	var az := -2.76
	var ap := _kp(0, az, 0.004)
	m.sorvi(ap + Vector3(0, 0, 0.17), Vector3.UP, [Vector2(0.026, 0), Vector2(0.026, 0.004), Vector2(0, 0.005)], te, 14)
	m.putki(_rengas(ap + Vector3(0, 0.008, 0.17), Vector3.RIGHT, Vector3.BACK, 0.016, 12), 0.003, te, 6, 1, true)
	# Polttoaineen täyttökorkki ja huohotin oikealla sivukannella.
	var fp := _kp(laita_z(1.75).x - 0.11, 1.75, 0.004)
	m.sorvi(fp, Vector3.UP, [Vector2(0.036, 0), Vector2(0.036, 0.006), Vector2(0.028, 0.009), Vector2(0.026, 0.006), Vector2(0, 0.006)], te, 18)
	# Uimaportaat käännettyinä peräpeiliä vasten vasemmalla.
	for x: float in [-0.93, -0.66]:
		m.putki([Vector3(x, 0.83, _peili_z(0.83) - 0.005), Vector3(x, 0.8, _peili_z(0.8) + 0.05), Vector3(x, 0.7, _peili_z(0.7) + 0.06), Vector3(x, 0.08, _peili_z(0.08) + 0.055), Vector3(x, 0.03, _peili_z(0.03) + 0.045), Vector3(x, 0.02, _peili_z(0.02) - 0.005)], 0.0115, te, 8, 4)
	for y: float in [0.24, 0.42]:
		m.runko([[_peili_z(y) + 0.03, y + 0.012, y - 0.012, 0.135], [_peili_z(y) + 0.085, y + 0.012, y - 0.012, 0.135]], _a("musta"), 12, 8.0, -0.795)
	# Pohjatulppa ja pilssipumpun ulostulo peräpeilissä.
	for q: Vector2 in [Vector2(0.62, 0.36), Vector2(0.72, 0.36)]:
		m.sorvi(Vector3(q.x, q.y, _peili_z(q.y) - 0.002), Vector3.BACK, [Vector2(0.024, 0), Vector2(0.024, 0.008), Vector2(0.014, 0.012), Vector2(0.012, 0.004), Vector2(0, 0.003)], te, 14)
	# Köysi kiepillä keulakannella: kolme kierrosta, seuraava aina edellisen päällä.
	var kp := []
	for k in 70:
		var a := TAU * 3.2 * k / 69.0
		var r := 0.105 - 0.006 * floorf(k / 22.0) + 0.006 * sin(a * 2.3)
		kp.append(_kp(0.36 + cos(a) * r, -2.72 + sin(a) * r, 0.014 + 0.017 * k / 22.0))
	m.putki(kp, 0.0085, _a("koysi"), 6, 1)


const LIPPU_TANKO := Vector3(0.03, 0.88, 0.3)


static func _rengas(c: Vector3, x: Vector3, y: Vector3, r: float, n: int) -> Array:
	var out := []
	for k in n:
		var a := TAU * k / n
		out.append(c + (x * cos(a) + y * sin(a)) * r)
	return out


static func _laippa(m: Muoto, p: Vector3, r: float) -> void:
	m.sorvi(p - Vector3(0, 0.003, 0), Vector3.UP, [Vector2(r, 0), Vector2(r, 0.006), Vector2(r * 0.55, 0.012), Vector2(0, 0.013)], _a("teras"), 14)


## Knaapi: kaksi jalkaa ja sarvet suunnassa d.
static func _knaapi(m: Muoto, p: Vector3, d: Vector3) -> void:
	var te := _a("teras")
	for s: float in [-1.0, 1.0]:
		m.tanko(p + d * s * 0.028 - Vector3(0, 0.002, 0), p + d * s * 0.024 + Vector3(0, 0.036, 0), 0.011, te, 0.008, 8)
	m.putki([p - d * 0.088 + Vector3(0, 0.046, 0), p - d * 0.05 + Vector3(0, 0.041, 0), p + Vector3(0, 0.038, 0), p + d * 0.05 + Vector3(0, 0.041, 0), p + d * 0.088 + Vector3(0, 0.046, 0)], func(t: float) -> float: return 0.0055 + 0.004 * sin(PI * t), te, 8, 3)


## Kannen luukku: savulasi ja kehys kannen kaltevuudessa.
func _luukku(m: Muoto, z: float, puolix: float, puoliz: float) -> void:
	var c := _kp(0, z)
	var et := _kp(0, z - 0.2)
	var ta := _kp(0, z + 0.2)
	var zz := (ta - et).normalized()
	var yy := zz.cross(Vector3.RIGHT).normalized()
	if yy.y < 0.0:
		yy = -yy
	m.tf = Transform3D(Basis(Vector3.RIGHT, yy, Vector3.RIGHT.cross(yy)), c)
	var kehys := []
	for t: Vector3 in [Vector3(1.0, -0.035, 0), Vector3(1.0, 0.012, 0), Vector3(0.97, 0.018, 0), Vector3(0.88, 0.018, 0), Vector3(0.87, 0.012, 0)]:
		kehys.append(Muoto.soikio(Vector3(0, t.y, 0), Vector3(puolix * t.x, 0, 0), Vector3(0, 0, puoliz * t.x), 28, 5.0))
	m.hila(kehys, _a("alumiini"))
	m.kansi(kehys[-1], Vector3.UP, _a("luukku"))
	for s: float in [-1.0, 1.0]:
		m.runko([[puoliz * 0.62, 0.03, 0.012, 0.012], [puoliz * 0.86, 0.03, 0.012, 0.014]], _a("musta"), 10, 4.0, s * 0.14)
		m.tanko(Vector3(s * 0.12 - 0.03, 0.014, -puoliz * 0.99), Vector3(s * 0.12 + 0.03, 0.014, -puoliz * 0.99), 0.011, _a("alumiini"))
	m.tf = Transform3D.IDENTITY


# --- Tuulilasi ------------------------------------------------------------------------------------------------------

func _tl(a: float, t: float) -> Vector3:
	var c := maxf(cos(a), 0.0)
	var z := 0.24 - 1.17 * pow(c, 0.8)
	var x := 1.0 * sin(a)
	x = signf(x) * minf(absf(x), laita_z(z).x - 0.13)
	var ala := _kp(x, z, 0.008)
	var yla := ala + Vector3(-x * 0.085, lerpf(0.13, 0.36, pow(c, 0.65)), 0.05 + 0.34 * c)
	var p := ala.lerp(yla, t)
	return p + Vector3(x * 0.03, 0.03 * c, -0.03 * c) * sin(PI * t)  # lasi pullistuu hieman ulos


func _tuulilasi(m: Muoto, lasi: Muoto) -> void:
	var raja := deg_to_rad(84.0)
	var g := []
	var yl := []
	var al := []
	for i in 41:
		var a := lerpf(-raja, raja, i / 40.0)
		var rivi := PackedVector3Array()
		for k in 6:
			rivi.append(_tl(a, k / 5.0))
		g.append(rivi)
		yl.append(rivi[5])
		al.append(rivi[0])
	lasi.avoin(g, _a("lasi"), Vector3(0, 0.5, -1), 80.0)
	m.putki(yl, 0.0135, _a("alumiini"), 8, 1)
	m.putki(al, 0.014, _a("kumi"), 8, 1)
	for ad: float in [-84.0, -36.0, 36.0, 84.0]:
		var pts := []
		for k in 7:
			pts.append(_tl(deg_to_rad(ad), k / 6.0))
		m.putki(pts, 0.0125, _a("alumiini"), 8, 1)
	# Pyyhkijä kuskin puolella: moottorin nuppi kannella, varsi ja sulka lasin pinnassa.
	var ph := _tl(deg_to_rad(17.0), 0.0) + Vector3(0, 0.012, -0.045)
	m.sorvi(ph - Vector3(0, 0.02, 0), Vector3.UP, [Vector2(0.02, 0), Vector2(0.018, 0.03), Vector2(0.01, 0.038), Vector2(0, 0.04)], _a("musta"), 12)
	var ulos := Vector3(0, 0.012, -0.018)
	m.putki([ph + Vector3(0, 0.014, 0), _tl(deg_to_rad(19.0), 0.2) + ulos * 1.4, _tl(deg_to_rad(22.0), 0.5) + ulos], 0.0045, _a("musta"), 6, 3)
	m.putki([_tl(deg_to_rad(20.0), 0.16) + ulos * 0.5, _tl(deg_to_rad(22.0), 0.5) + ulos * 0.5, _tl(deg_to_rad(24.0), 0.86) + ulos * 0.5], 0.005, _a("kumi"), 6, 3)


# --- Ohjaamo --------------------------------------------------------------------------------------------------------

const TAULU_YLA := Vector2(-0.2, -0.055)   # kojelaudan etulevyn yläreuna: z ja y kannesta
const TAULU_ALA := Vector2(-0.08, 0.8)     # alareuna: z ja y
const MITTARIT := [Vector2(-0.062, 0.03), Vector2(0.062, 0.03)]  # nopeus ja kierrokset kojetaulussa
const MITTARI_R := 0.052
const NEULA := 2.2                          # rad: neulan kulma nollassa pystystä vasemmalle


## Kojetaulun kehys: origo etulevyn keskellä kuskin edessä, +X oikealle, +Y levyä pitkin ylös, +Z kuskiin päin.
static func _taulu_tf() -> Transform3D:
	var malli: RefCounted = new()
	return malli._levy_tf(ISTUIN.x, 0.52)


func _levy_tf(x: float, t: float) -> Transform3D:
	var a := Vector3(x, kansi_y(x, AUKKO_Z) + TAULU_YLA.y, TAULU_YLA.x)
	var b := Vector3(x, TAULU_ALA.y, TAULU_ALA.x)
	var y := (a - b).normalized()
	return Transform3D(Basis(Vector3.RIGHT, y, Vector3.RIGHT.cross(y)), b.lerp(a, t))


func _ohjaamo(m: Muoto) -> void:
	var ka := _a("kansi")
	# Lattiamatto, jalkatilan tummat seinät ja laipio kojelaudan alla.
	var lat := []
	for i in 15:
		var z := lerpf(-1.1, PENKKI_Z, i / 14.0)
		var w := laita_z(z).x - 0.25
		lat.append(PackedVector3Array([Vector3(-w, LATTIA, z), Vector3(-w / 3.0, LATTIA, z), Vector3(w / 3.0, LATTIA, z), Vector3(w, LATTIA, z)]))
	m.avoin(lat, _a("matto"), Vector3.UP)
	_molemmat(m, func(_s: float) -> void:
		var g := []
		for i in 6:
			var z := lerpf(-1.1, AUKKO_Z, i / 5.0)
			var e := laita_z(z)
			g.append(PackedVector3Array([Vector3(e.x - 0.25, LATTIA, z), Vector3(e.x - 0.21, 0.72, z), Vector3(e.x - 0.2, e.y, z)]))
		m.avoin(g, _a("tumma"), Vector3.LEFT)
		# Topattu sivupaneeli ja sen karttatasku.
		var pan := []
		for i in 15:
			var z: float = [0.5, 0.503, 0.515][i] if i < 3 else ([2.11, 2.122, 2.125][i - 12] if i > 11 else lerpf(0.515, 2.11, (i - 2) / 10.0))
			var e := laita_z(z)
			var paat: float = [0.0, 0.75, 1.0][mini(mini(i, 14 - i), 2)]
			var rivi := PackedVector3Array()
			for q: Vector2 in [Vector2(0.84, 0.0), Vector2(0.825, 1.0), Vector2(0.7, 1.3), Vector2(0.55, 1.3), Vector2(0.41, 1.0), Vector2(0.395, 0.0)]:
				rivi.append(Vector3(e.x - lerpf(0.219, 0.203, clampf((q.x - 0.42) / 0.45, 0.0, 1.0)) - 0.016 * q.y * paat, q.x, z))
			pan.append(rivi)
		m.avoin(pan, _a("nahka_v"), Vector3.LEFT, 70.0)
		var tikki := []
		for i in 11:
			var z := lerpf(0.54, 2.085, i / 10.0)
			tikki.append(Vector3(laita_z(z).x - 0.2325, 0.66, z))
		m.putki(tikki, 0.005, _a("nahka_p"), 6, 1))
	var lw := laita_z(-1.1).x - 0.2
	m.avoin([PackedVector3Array([Vector3(-lw, 1.06, -1.1), Vector3(lw, 1.06, -1.1)]), PackedVector3Array([Vector3(-lw, LATTIA, -1.1), Vector3(lw, LATTIA, -1.1)])], _a("tumma"), Vector3.BACK)
	# Lattialuukku penkkien välissä.
	m.tf = Transform3D(Basis(), Vector3(0, LATTIA, 1.45))
	var kehys := []
	for t: Vector2 in [Vector2(1.0, -0.004), Vector2(1.0, 0.005), Vector2(0.94, 0.005), Vector2(0.93, 0.001)]:
		kehys.append(Muoto.soikio(Vector3(0, t.y, 0), Vector3(0.19 * t.x, 0, 0), Vector3(0, 0, 0.42 * (1.0 - (1.0 - t.x) * 0.45)), 24, 9.0))
	m.hila(kehys, _a("alumiini"))
	m.sorvi(Vector3(0, 0.002, -0.32), Vector3.UP, [Vector2(0.026, 0), Vector2(0.026, 0.004), Vector2(0, 0.005)], _a("teras"), 12)
	m.tf = Transform3D.IDENTITY
	# Kojelaudan päällinen: häikäisemätön keinonahka lasin juuresta etureunaan.
	var ew := laita_z(AUKKO_Z).x - LAITA_LEV
	var paa := []
	for i in 25:
		var x := lerpf(-0.93, 0.93, i / 24.0)
		var a := asin(clampf(x / 1.0, -1.0, 1.0))
		var z0 := minf(0.24 - 1.17 * pow(cos(a), 0.8) + 0.05, AUKKO_Z - 0.02)
		var rivi := PackedVector3Array()
		for k in 7:
			rivi.append(_kp(x, lerpf(z0, AUKKO_Z, k / 6.0), 0.004))
		paa.append(rivi)
	m.avoin(paa, _a("nahka_h"), Vector3.UP)
	# Pyöristetty topattu reuna ja etulevy.
	var reuna := []
	var lev := []
	for i in 25:
		var x := lerpf(-ew, ew, i / 24.0)
		var y := kansi_y(x, AUKKO_Z)
		var q := PackedVector3Array()
		for k in 12:
			var a := TAU * k / 12.0
			q.append(Vector3(x, y - 0.032 + sin(a) * 0.037, AUKKO_Z + cos(a) * 0.034))
		reuna.append(q)
		var f := _levy_tf(x, 0.0)
		var g := _levy_tf(x, 1.0)
		lev.append(PackedVector3Array([g.origin, f.origin.lerp(g.origin, 0.5), f.origin, f.origin + Vector3(0, -0.012, -0.012), f.origin + Vector3(0, -0.012, -0.2)]))
	m.loft(reuna, _a("nahka_h"), true, 60.0)
	m.avoin(lev, ka, Vector3(0, 0.1, 1), 30.0)
	# Kojetaulun tumma levy kuskin edessä, hansikaslokero ja radio keskellä.
	m.tf = _taulu_tf()
	_laatta(m, Vector2.ZERO, Vector2(0.3, 0.118), 0.0065, _a("taulu"), 5.0)
	m.tf = _levy_tf(-0.47, 0.42)
	_laatta(m, Vector2.ZERO, Vector2(0.255, 0.082), 0.004, _a("taulu"), 6.0)
	_laatta(m, Vector2.ZERO, Vector2(0.244, 0.071), 0.011, ka, 6.0)
	m.sorvi(Vector3(0, 0.045, 0.01), Vector3.BACK, [Vector2(0.014, 0), Vector2(0.014, 0.008), Vector2(0.01, 0.011), Vector2(0, 0.011)], _a("teras"), 12)
	# Matkustajan kahva kojelaudan reunassa.
	m.putki([Vector3(-0.2, 0.128, 0.0), Vector3(-0.19, 0.125, 0.045), Vector3(-0.15, 0.123, 0.062), Vector3(0.15, 0.123, 0.062), Vector3(0.19, 0.125, 0.045), Vector3(0.2, 0.128, 0.0)], 0.0115, _a("teras"), 8, 4)
	m.tf = _levy_tf(0.0, 0.56)
	_laatta(m, Vector2.ZERO, Vector2(0.098, 0.034), 0.006, _a("musta"), 8.0)
	m.tf = Transform3D.IDENTITY
	# Ratin varsi ja kaasun kotelo sivuseinässä.
	var pv := _ratti_tf()
	var juuri := RATTI - pv.basis.y * 0.235
	m.sorvi(juuri, pv.basis.y, [Vector2(0.055, 0), Vector2(0.05, 0.03), Vector2(0.034, 0.06), Vector2(0.026, 0.12), Vector2(0.026, 0.205), Vector2(0, 0.205)], _a("musta"), 18)
	var kx := laita_z(KAASU.z).x - 0.2
	m.tf = Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(kx, KAASU.y - 0.03, KAASU.z))
	_laatta(m, Vector2.ZERO, Vector2(0.075, 0.11), kx - KAASU.x - 0.012, _a("musta"), 4.0)
	m.tf = Transform3D.IDENTITY
	# Jalkatuki kuskille ja vaahtosammutin matkustajan puolella laipiossa.
	m.runko([[-0.62, LATTIA + 0.17, LATTIA + 0.13, 0.17], [-0.45, LATTIA + 0.02, LATTIA - 0.02, 0.17]], _a("musta"), 16, 8.0, ISTUIN.x)
	for k in 5:  # poikittaiset kumiraidat
		var z := lerpf(-0.6, -0.47, k / 4.0)
		var y := LATTIA + lerpf(0.153, 0.037, k / 4.0)
		m.tanko(Vector3(ISTUIN.x - 0.15, y, z), Vector3(ISTUIN.x + 0.15, y, z), 0.007, _a("kumi"), -1.0, 6)
	var sp := Vector3(-0.83, 0.32, 0.1)
	m.sorvi(sp - Vector3(0, 0.13, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.045, 0.012), Vector2(0.045, 0.24), Vector2(0.036, 0.272), Vector2(0.018, 0.288), Vector2(0.018, 0.305), Vector2(0, 0.305)], _a("sammutin"), 18)
	m.sorvi(sp + Vector3(0, 0.175, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.02, 0), Vector2(0.02, 0.02), Vector2(0, 0.02)], _a("musta"), 12)
	m.putki([sp + Vector3(0, 0.195, 0.01), sp + Vector3(0.0, 0.205, 0.04), sp + Vector3(0, 0.185, 0.085)], 0.006, _a("musta"), 6, 3)
	m.putki([sp + Vector3(0.016, 0.182, 0), sp + Vector3(0.05, 0.165, 0), sp + Vector3(0.056, 0.05, 0.0), sp + Vector3(0.056, -0.05, 0.005)], 0.007, _a("musta"), 6, 4)
	m.sorvi(sp + Vector3(0, 0.03, 0), Vector3.UP, [Vector2(0.044, 0), Vector2(0.048, 0.002), Vector2(0.048, 0.022), Vector2(0.044, 0.024)], _a("musta"), 18)


## Pyöristetty levy tason z = 0 päällä: c = keskikohta, puoli = puolikkaat, paksuus.
static func _laatta(m: Muoto, c: Vector2, puoli: Vector2, paksu: float, mat: Material, eks := 6.0) -> void:
	var r := []
	var v := minf(paksu * 0.4, 0.004)
	for t: Vector2 in [Vector2(0.0, -0.004), Vector2(0.0, paksu - v), Vector2(v, paksu)]:
		r.append(Muoto.soikio(Vector3(c.x, c.y, t.y), Vector3(puoli.x - t.x, 0, 0), Vector3(0, puoli.y - t.x, 0), 28, eks))
	m.hila(r, mat)
	m.kansi(r[-1], Vector3.BACK, mat)


# --- Istuimet -------------------------------------------------------------------------------------------------------

## Tikattu paneeli: kourut suunnassa v, u poikittain. kohta(u, v) -> Vector3 (0…1), ulos = pinnan suunta, kpl = raitojen määrä.
static func _tikattu(m: Muoto, kohta: Callable, ulos: Vector3, kpl: int, koho: float, mat: Material, riveja := 6) -> void:
	var g := []
	var n := kpl * 5
	for i in n + 1:
		var u := i / float(n)
		var h := pow(absf(sin(PI * u * kpl)), 0.55) * koho
		var rivi := PackedVector3Array()
		for k in riveja + 1:
			var v := k / float(riveja)
			var paa := sqrt(clampf(minf(v, 1.0 - v) * riveja * 0.9, 0.0, 1.0))
			rivi.append((kohta.call(u, v) as Vector3) + ulos * h * paa)
		g.append(rivi)
	m.avoin(g, mat, ulos, 75.0)


## m = kovat osat, h = pehmusteet.
func _istuimet(m: Muoto, h: Muoto) -> void:
	for s: float in [1.0, -1.0]:
		_kuppi(m, h, Vector3(s * ISTUIN.x, ISTUIN.y, ISTUIN.z))
	# Takapenkki: koroke, istuin ja selkänoja takakannen etuseinää vasten.
	var w := laita_z(2.45).x - 0.235
	m.runko([[2.27, 0.42, LATTIA - 0.01, w - 0.01], [2.71, 0.42, LATTIA - 0.01, w - 0.01]], _a("kansi"), 20, 14.0)
	h.runko([[2.17, 0.5, 0.425, w - 0.03], [2.185, 0.535, 0.418, w - 0.01], [2.24, 0.56, 0.415, w], [2.62, 0.545, 0.415, w], [2.7, 0.53, 0.415, w]], _a("nahka_v"), 28, 7.0)
	for s: float in [1.0, -1.0]:
		var x0 := s * 0.03
		var x1 := s * (w - 0.1)
		_tikattu(h, func(u: float, v: float) -> Vector3: return Vector3(lerpf(x0, x1, u), 0.562 - 0.0145 * v, lerpf(2.245, 2.58, v)), Vector3.UP, 7, 0.016, _a("nahka_p"), 5)
		_tikattu(h, func(u: float, v: float) -> Vector3: return Vector3(lerpf(x0, x1, u), lerpf(0.61, 0.86, v), lerpf(2.5945, 2.6265, v)), Vector3(0, 0.12, -1), 7, 0.016, _a("nahka_p"), 5)
	var r := []
	for t: Array in [[0.55, 2.6, 2.7], [0.575, 2.592, 2.71], [0.87, 2.63, 2.715], [0.915, 2.642, 2.715], [0.935, 2.668, 2.71]]:
		r.append(Muoto.soikio(Vector3(0, t[0], (t[1] + t[2]) / 2.0), Vector3(w - 0.005, 0, 0), Vector3(0, 0, (t[2] - t[1]) / 2.0), 28, 8.0))
	h.loft(r, _a("nahka_v"), true, 60.0)
	_liivi(m, Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -0.16), Vector3(-0.52, 0.585, 2.42)))


## Kuppi-istuin: jalusta, istuinosa reunatyynyineen ja kallistettu selkänoja. p = istuinpinnan keskikohta.
func _kuppi(m: Muoto, h: Muoto, p: Vector3) -> void:
	var va := _a("nahka_v")
	var pu := _a("nahka_p")
	var al := _a("alumiini")
	m.sorvi(Vector3(p.x, LATTIA - 0.002, p.z), Vector3.UP, [Vector2(0, 0), Vector2(0.125, 0), Vector2(0.125, 0.008), Vector2(0.075, 0.022), Vector2(0.042, 0.05), Vector2(0.036, 0.09), Vector2(0.036, 0.24), Vector2(0.09, 0.262), Vector2(0.13, 0.275), Vector2(0, 0.275)], al, 22)
	m.tf = Transform3D(Basis(), p)
	h.tf = m.tf
	# Lasikuitukuppi pohjassa, sen päällä pehmuste.
	m.runko([[-0.25, -0.1, -0.15, 0.17], [-0.235, -0.07, -0.17, 0.215], [0.0, -0.06, -0.185, 0.24], [0.2, -0.05, -0.18, 0.235], [0.27, -0.02, -0.14, 0.2]], _a("kansi"), 24, 4.0)
	h.runko([[-0.275, -0.035, -0.095, 0.185], [-0.262, -0.012, -0.11, 0.215], [-0.21, 0.0, -0.115, 0.235], [0.0, -0.004, -0.115, 0.24], [0.2, -0.008, -0.115, 0.235]], va, 26, 5.0)
	_tikattu(h, func(u: float, v: float) -> Vector3: return Vector3(lerpf(-0.15, 0.15, u), 0.0005 - 0.0065 * v, lerpf(-0.2, 0.17, v)), Vector3.UP, 5, 0.013, pu, 6)
	for s: float in [1.0, -1.0]:  # reunatyynyt
		var r := []
		for t: Array in [[-0.27, 0.02, 0.005], [-0.25, 0.035, 0.02], [-0.1, 0.045, 0.035], [0.1, 0.05, 0.04], [0.21, 0.045, 0.04]]:
			r.append(Muoto.soikio(Vector3(s * 0.205, -0.02 + t[2] * 0.5, t[0]), Vector3(0.042, 0, 0), Vector3(0, t[1], 0), 14, 2.4))
		h.loft(r, va, true, 70.0)
	# Selkänoja nivelestä istuimen takareunassa, 11 astetta taakse.
	m.tf = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(11.0)), p + Vector3(0, -0.03, 0.245))
	h.tf = m.tf
	var sel := []
	for t: Array in [[-0.03, 0.2, 0.0, 0.05], [0.0, 0.225, 0.0, 0.058], [0.18, 0.24, 0.0, 0.055], [0.4, 0.225, 0.0, 0.05], [0.53, 0.19, 0.002, 0.045], [0.6, 0.15, 0.004, 0.038], [0.625, 0.115, 0.006, 0.022]]:
		sel.append(Muoto.soikio(Vector3(0, t[0], t[2]), Vector3(t[1], 0, 0), Vector3(0, 0, t[3]), 28, 4.0))
	h.loft(sel, va, true, 60.0)
	# Selän kuori takana ja kahva yläreunassa.
	var kuo := []
	for t: Array in [[-0.06, 0.19, 0.03, 0.03], [0.0, 0.23, 0.032, 0.036], [0.18, 0.247, 0.032, 0.036], [0.4, 0.232, 0.03, 0.032], [0.53, 0.196, 0.03, 0.028], [0.59, 0.155, 0.03, 0.018]]:
		kuo.append(Muoto.soikio(Vector3(0, t[0], t[2]), Vector3(t[1], 0, 0), Vector3(0, 0, t[3]), 28, 4.5))
	m.loft(kuo, _a("kansi"), true, 60.0)
	_tikattu(h, func(u: float, v: float) -> Vector3: return Vector3(lerpf(-0.14, 0.14, u) * lerpf(1.0, 0.8, v), lerpf(0.06, 0.47, v), lerpf(-0.0595, -0.0495, v)), Vector3.FORWARD, 5, 0.013, pu, 6)
	for s: float in [1.0, -1.0]:
		var r := []
		for t: Array in [[0.02, 0.02, 0.0], [0.05, 0.04, 0.02], [0.2, 0.046, 0.036], [0.36, 0.04, 0.026], [0.46, 0.028, 0.008], [0.5, 0.012, 0.0]]:
			r.append(Muoto.soikio(Vector3(s * lerpf(0.198, 0.172, clampf((t[0] - 0.2) / 0.3, 0.0, 1.0)), t[0], -0.036 - t[2] * 0.6), Vector3(0.036, 0, 0), Vector3(0, 0, t[1]), 14, 2.4))
		h.loft(r, va, true, 70.0)
	m.tf = Transform3D.IDENTITY
	h.tf = m.tf


## Oranssi kelluntaliivi penkillä: kaksi rintatyynyä, kaulus ja hihnat.
static func _liivi(m: Muoto, tf: Transform3D) -> void:
	m.tf = tf
	var li := _a("liivi")
	for s: float in [1.0, -1.0]:
		m.runko([[-0.18, 0.02, -0.005, 0.05], [-0.165, 0.045, -0.012, 0.07], [0.0, 0.055, -0.014, 0.075], [0.14, 0.045, -0.012, 0.068], [0.16, 0.02, -0.005, 0.05]], li, 16, 4.0, s * 0.085)
		m.runko([[-0.07, 0.0585, 0.05, 0.079], [-0.035, 0.0585, 0.05, 0.079]], _a("musta"), 12, 6.0, s * 0.085)
	var ka := []
	for k in 9:
		var a := PI * k / 8.0
		ka.append(Vector3(-cos(a) * 0.1, 0.025 + 0.012 * sin(a), 0.15 + sin(a) * 0.13))
	m.putki(ka, func(t: float) -> float: return 0.028 + 0.016 * sin(PI * t), li, 12, 2)
	m.putki([Vector3(-0.01, 0.06, -0.052), Vector3(0.03, 0.062, -0.09), Vector3(0.02, 0.05, -0.17), Vector3(0.05, 0.0, -0.23)], 0.005, _a("koysi"), 6, 4)
	m.runko([[-0.075, 0.066, 0.05, 0.026], [-0.03, 0.066, 0.05, 0.026]], _a("musta"), 12, 5.0)
	m.tf = Transform3D.IDENTITY


# --- Kojeet ---------------------------------------------------------------------------------------------------------

func _kojeet(m: Muoto) -> void:
	m.tf = _taulu_tf() * Transform3D(Basis(), Vector3(0, 0, 0.0065))
	_mittari(m, MITTARIT[0], MITTARI_R, ["0", "20", "40", "60", "80"], "km/h", NAN)
	_mittari(m, MITTARIT[1], MITTARI_R, ["0", "2", "4", "6", "8"], "x1000", NAN)
	for t: Vector4 in [Vector4(-0.172, 0.062, 0.031, 0.55), Vector4(-0.172, -0.014, 0.031, -0.2), Vector4(0.172, 0.062, 0.031, 0.1), Vector4(0.172, -0.014, 0.031, 0.45)]:
		_mittari(m, Vector2(t.x, t.y), t.z, [], "", t.w)
	# Keinukytkimet merkkivaloineen, virtalukko ja avaimessa korkkipallo.
	for k in 6:
		var x := -0.245 + k * 0.034
		_laatta(m, Vector2(x, -0.083), Vector2(0.0135, 0.02), 0.003, _a("musta"), 7.0)
		var alas := 1.0 if k in [0, 3] else -1.0
		m.runko([[0.002, -0.066, -0.1, 0.009], [0.006 + 0.003 * alas, -0.068, -0.098, 0.0085]], _a("taulu"), 12, 8.0, x)
		m.sorvi(Vector3(x, -0.0715, 0.005), Vector3.BACK, [Vector2(0.0028, 0), Vector2(0.0028, 0.004), Vector2(0, 0.005)], _a("neula" if k in [0, 3] else "merkki"), 8)
	m.sorvi(Vector3(0.235, -0.08, 0), Vector3.BACK, [Vector2(0.019, 0), Vector2(0.019, 0.006), Vector2(0.015, 0.009), Vector2(0, 0.009)], _a("teras"), 16)
	m.runko([[0.008, -0.076, -0.084, 0.0035], [0.034, -0.076, -0.084, 0.0035]], _a("teras"), 8, 6.0, 0.235)
	m.putki([Vector3(0.235, -0.084, 0.032), Vector3(0.237, -0.098, 0.03), Vector3(0.237, -0.12, 0.02)], 0.0014, _a("teras"), 5, 3)
	m.sorvi(Vector3(0.237, -0.15, 0.022), Vector3.UP, [Vector2(0, 0), Vector2(0.01, 0.003), Vector2(0.016, 0.012), Vector2(0.016, 0.02), Vector2(0.01, 0.029), Vector2(0, 0.032)], _a("oranssi"), 14)
	# Kasettiradio.
	m.tf = _levy_tf(0.0, 0.56) * Transform3D(Basis(), Vector3(0, 0, 0.006))
	_laatta(m, Vector2(0.0, -0.013), Vector2(0.052, 0.0075), 0.002, _a("taulu"), 8.0)
	_laatta(m, Vector2(0.01, 0.014), Vector2(0.04, 0.0085), 0.0012, _a("naytto"), 8.0)
	for s: float in [-1.0, 1.0]:
		m.sorvi(Vector3(s * 0.08, 0.0, 0), Vector3.BACK, [Vector2(0.0125, 0), Vector2(0.0115, 0.013), Vector2(0.009, 0.0145), Vector2(0, 0.0145)], _a("alumiini"), 14)
	for k in 5:
		_laatta(m, Vector2(-0.034 + k * 0.0175, -0.0265), Vector2(0.0068, 0.0032), 0.003, _a("alumiini"), 6.0)
	# Kompassi kojelaudan päällä kuskin edessä.
	var kp := _kp(ISTUIN.x, -0.47, 0.004)
	m.tf = Transform3D.IDENTITY
	m.sorvi(kp, Vector3.UP, [Vector2(0.05, 0), Vector2(0.05, 0.012), Vector2(0.042, 0.022), Vector2(0.04, 0.022)], _a("musta"), 20)
	m.sorvi(kp + Vector3(0, 0.02, 0), Vector3.UP, [Vector2(0.038, 0), Vector2(0.037, 0.012), Vector2(0.03, 0.026), Vector2(0.017, 0.035), Vector2(0, 0.038)], _a("luukku"), 20)
	m.sorvi(kp + Vector3(0, 0.024, 0), Vector3.UP, [Vector2(0.0385, 0), Vector2(0.0385, 0.003), Vector2(0.037, 0.004)], _a("merkki"), 20)
	# Ruuvit tuulilasin alalistassa ja kaiuttimien reunoissa.
	_molemmat(m, func(_s: float) -> void:
		for ad: float in [12.0, 24.0, 48.0, 60.0, 72.0]:
			var q := _tl(deg_to_rad(ad), 0.0)
			m.sorvi(q + Vector3(0, 0.012, -0.004), Vector3(0, 1, -0.4), [Vector2(0.0055, 0), Vector2(0.004, 0.003), Vector2(0, 0.004)], _a("teras"), 8)
		var sx := laita_z(1.35).x - 0.215
		for k in 4:
			var a := TAU * (k + 0.5) / 4.0
			m.sorvi(Vector3(sx - 0.012, 0.52 + sin(a) * 0.08, 1.35 + cos(a) * 0.08), Vector3.LEFT, [Vector2(0.005, 0), Vector2(0.004, 0.003), Vector2(0, 0.0035)], _a("teras"), 8))


## Mittari kojetaulussa: krominen kehys, musta taulu, asteikko ja lasi. Iso mittari saa numerot; pienen neula on paikallaan (neula 0…1).
static func _mittari(m: Muoto, c: Vector2, r: float, numerot: Array, yks: String, neula: float) -> void:
	var o := Vector3(c.x, c.y, 0)
	m.sorvi(o, Vector3.BACK, [Vector2(r, 0), Vector2(r, 0.007), Vector2(r * 0.95, 0.0105), Vector2(r * 0.89, 0.0095), Vector2(r * 0.87, 0.003)], _a("teras"), 28)
	m.sorvi(o + Vector3(0, 0, 0.0025), Vector3.BACK, [Vector2(r * 0.88, 0), Vector2(0, 0.0002)], _a("musta"), 28)
	var n := 21 if not numerot.is_empty() else 9
	for k in n:
		var a := lerpf(NEULA, -NEULA, k / float(n - 1))
		var iso := k % (5 if n == 21 else 4) == 0
		var y := Vector3(-sin(a), cos(a), 0)
		var x := Vector3(cos(a), sin(a), 0) * r * (0.022 if iso else 0.012)
		var p1 := o + y * r * 0.83 + Vector3(0, 0, 0.0034)
		var p0 := o + y * r * (0.68 if iso else 0.75) + Vector3(0, 0, 0.0034)
		m.avoin([PackedVector3Array([p0 - x, p0 + x]), PackedVector3Array([p1 - x, p1 + x])], _a("merkki" if n == 9 or k < 17 or yks == "km/h" else "neula"), Vector3.BACK)
	for k in numerot.size():
		var a := lerpf(NEULA, -NEULA, k / float(numerot.size() - 1))
		var p := o + Vector3(-sin(a), cos(a), 0) * r * 0.52 + Vector3(0, 0, 0.0034)
		_teksti(m, numerot[k], "kapea", r * 0.17, _a("merkki"), func(q: Vector2) -> Array: return [p + Vector3(q.x, q.y, 0), Vector3.BACK])
	if yks != "":
		_teksti(m, yks, "kapea", r * 0.12, _a("merkki"), func(q: Vector2) -> Array: return [o + Vector3(q.x, q.y - r * 0.52, 0.0034), Vector3.BACK])
	if not is_nan(neula):
		var a := -neula * NEULA
		var y := Vector3(-sin(a), cos(a), 0)
		var x := Vector3(cos(a), sin(a), 0) * r * 0.035
		m.avoin([PackedVector3Array([o - y * r * 0.2 - x + Vector3(0, 0, 0.005), o - y * r * 0.2 + x + Vector3(0, 0, 0.005)]), PackedVector3Array([o + y * r * 0.72 - x * 0.3 + Vector3(0, 0, 0.005), o + y * r * 0.72 + x * 0.3 + Vector3(0, 0, 0.005)])], _a("neula"), Vector3.BACK)
		m.sorvi(o + Vector3(0, 0, 0.0045), Vector3.BACK, [Vector2(r * 0.12, 0), Vector2(r * 0.1, 0.002), Vector2(0, 0.0024)], _a("musta"), 10)


static func _neula() -> ArrayMesh:
	var m := Muoto.new()
	var r := MITTARI_R
	m.avoin([PackedVector3Array([Vector3(-0.0016, -r * 0.2, 0.004), Vector3(0.0016, -r * 0.2, 0.004)]), PackedVector3Array([Vector3(-0.0006, r * 0.76, 0.004), Vector3(0.0006, r * 0.76, 0.004)])], _a("neula"), Vector3.BACK)
	m.sorvi(Vector3(0, 0, 0.0025), Vector3.BACK, [Vector2(r * 0.13, 0), Vector2(r * 0.11, 0.0025), Vector2(0, 0.003)], _a("musta"), 14)
	return m.verkko()


# --- Ratti, kaasu, lepuuttajat ja lippu -----------------------------------------------------------------------------

## Ratti tasossa XZ, akseli +Y kuskiin päin ja yläreuna -Z.
static func _ratti() -> ArrayMesh:
	var m := Muoto.new()
	var keha := _rengas(Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, RATTI_R, 44)
	m.putki(keha, RATTI_PAKSU, _a("nahka_h"), 12, 1, true)
	for a: float in [0.0, 120.0, 240.0]:
		var d := Vector3(sin(deg_to_rad(a + 180.0)), 0, -cos(deg_to_rad(a + 180.0)))
		var x := d.cross(Vector3.UP)
		var r := []
		for t: Vector3 in [Vector3(0.028, 0.02, -0.024), Vector3(0.07, 0.016, -0.021), Vector3(0.12, 0.013, -0.01), Vector3(RATTI_R - 0.004, 0.014, 0.0)]:
			r.append(Muoto.soikio(d * t.x + Vector3(0, t.z, 0), x * t.y, Vector3(0, 0.0028, 0), 10, 4.0))
		m.loft(r, _a("teras"))
		for q: float in [0.062, 0.092]:  # reiät puolaan: tummat kiekot
			m.sorvi(d * q + Vector3(0, lerpf(-0.0215, -0.0165, (q - 0.062) / 0.03) + 0.0024, 0), Vector3.UP, [Vector2(0.0062, 0), Vector2(0.0062, 0.0012), Vector2(0, 0.0014)], _a("musta"), 12)
	m.sorvi(Vector3(0, -0.035, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.036, 0.006), Vector2(0.036, 0.02), Vector2(0.03, 0.03), Vector2(0, 0.034)], _a("musta"), 24)
	m.sorvi(Vector3(0, -0.003, 0), Vector3.UP, [Vector2(0.017, 0), Vector2(0.015, 0.003), Vector2(0, 0.004)], _a("puna"), 18)
	return m.verkko()


const KAHVA_R := 0.0165

## Kaasuvipu nivelestä ylös: varsi ja poikittainen kahva kuskiin päin.
static func _kaasu() -> ArrayMesh:
	var m := Muoto.new()
	var te := _a("teras")
	m.sorvi(Vector3(0.008, 0, 0), Vector3.LEFT, [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.03, 0.014), Vector2(0.024, 0.02), Vector2(0, 0.022)], te, 20)
	m.putki([Vector3(-0.006, 0.0, 0), Vector3(-0.007, 0.08, 0), Vector3(-0.012, KAASU_L - 0.03, 0), Vector3(-0.022, KAASU_L - 0.002, 0), Vector3(-0.035, KAASU_L, 0)], 0.0078, te, 10, 4)
	m.sorvi(Vector3(KAASU_X + 0.052, KAASU_L, 0), Vector3.LEFT, [Vector2(0, 0), Vector2(0.012, 0), Vector2(KAHVA_R, 0.006), Vector2(KAHVA_R, 0.1), Vector2(0.012, 0.107), Vector2(0, 0.108)], _a("musta"), 18)
	m.sorvi(Vector3(KAASU_X - 0.056, KAASU_L, 0), Vector3.LEFT, [Vector2(0.007, 0), Vector2(0.006, 0.003), Vector2(0, 0.004)], _a("puna"), 12)  # kallistusnappi
	return m.verkko()


## Kaksi lepuuttajaa oikealla kyljellä köysineen.
func _lepuuttajat() -> ArrayMesh:
	var m := Muoto.new()
	for z: float in [-0.62, 0.72]:
		var u := _u(z)
		var e := laita_z(z)
		var c := Vector3(kylki(u, 0.45).x + 0.1, 0.0, z)
		m.sorvi(c + Vector3(0, 0.12, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.018, 0.0), Vector2(0.022, 0.03), Vector2(0.05, 0.045), Vector2(0.082, 0.075), Vector2(0.09, 0.11), Vector2(0.09, 0.46), Vector2(0.082, 0.495), Vector2(0.05, 0.525)], _a("lepuuttaja"), 20)
		m.sorvi(c + Vector3(0, 0.63, 0), Vector3.UP, [Vector2(0.056, 0.008), Vector2(0.05, 0.02), Vector2(0.022, 0.034), Vector2(0.018, 0.062), Vector2(0, 0.064)], _a("sini"), 20)
		m.putki([c + Vector3(0, 0.68, 0), Vector3(e.x + 0.052, e.y - 0.06, z), Vector3(e.x + 0.045, e.y + 0.012, z), _kp(e.x - 0.02, z, 0.01), _kp(e.x - 0.06, z, 0.008), _kp(e.x - 0.17, z, 0.007), Vector3(e.x - LAITA_LEV - 0.012, e.y - 0.02, z), Vector3(e.x - LAITA_LEV - 0.016, e.y - 0.2, z + 0.02)], 0.0065, _a("koysi"), 6, 4)
	return m.verkko()


## Suomen lippu tangossa: v = tankoa pitkin alas, u = perään päin. Heikko tuuli: kangas roikkuu ja aaltoilee.
static func _lippu() -> ArrayMesh:
	var yla := LIPPU_TANKO * 0.97
	var tanko := LIPPU_TANKO.normalized()
	return _lippuverkko(func(u: float, v: float) -> Vector3:
		var aalto := sin(u * 8.5 + v * 1.4) * 0.03 * smoothstep(0.0, 0.35, u)
		return yla - tanko * v * 0.3 + Vector3(aalto - 0.06 * u, -0.13 * u * u - 0.03 * u, 0.012 + 0.465 * u))


# --- Perämoottori ---------------------------------------------------------------------------------------------------

const KOPPA_Y := 0.235   # kopan alareuna kääntötapista
## Kopan renkaat: [korkeus kopan alareunasta, keskikohta z, puolipituus z, puolileveys x]
const KOPPA := [[0.0, 0.1, 0.385, 0.25], [0.02, 0.1, 0.4, 0.266], [0.12, 0.1, 0.412, 0.28], [0.3, 0.102, 0.41, 0.28], [0.46, 0.106, 0.398, 0.268], [0.56, 0.112, 0.38, 0.248], [0.61, 0.118, 0.355, 0.224], [0.64, 0.122, 0.315, 0.186], [0.652, 0.125, 0.26, 0.135]]
const KOPPA_EKS := 3.6
const POTKURI := Vector3(0, -1.02, 0.435)


## Kopan piste: h = korkeus alareunasta, a = kulma (0 = +X, 90° = taakse). Yläosa laskee eteenpäin.
static func _koppa(h: float, a: float) -> Vector3:
	var i := 1
	while i < KOPPA.size() - 1 and h > float(KOPPA[i][0]):
		i += 1
	var p: Array = KOPPA[i - 1]
	var q: Array = KOPPA[i]
	var t := clampf(inverse_lerp(p[0], q[0], h), 0.0, 1.0)
	var zc := lerpf(p[1], q[1], t)
	var hz := lerpf(p[2], q[2], t)
	var hx := lerpf(p[3], q[3], t)
	var c := cos(a)
	var s := sin(a)
	var z := zc + hz * signf(s) * pow(absf(s), 2.0 / KOPPA_EKS)
	return Vector3(hx * signf(c) * pow(absf(c), 2.0 / KOPPA_EKS), KOPPA_Y + h + (z - 0.1) * 0.24 * smoothstep(0.1, 0.65, h), z)


static func _koppa_n(h: float, a: float) -> Vector3:
	var n := (_koppa(h + 0.004, a) - _koppa(h - 0.004, a)).cross(_koppa(h, a + 0.02) - _koppa(h, a - 0.02)).normalized()
	var p := _koppa(h, a) - Vector3(0, KOPPA_Y + 0.3, 0.1)
	return n if n.dot(p) >= 0.0 else -n


## Piste kopan kyljessä: z ja h -> [paikka, normaali]; s = puoli.
static func _kylki_k(s: float, z: float, h: float, irti := 0.0025) -> Array:
	var i := 1
	while i < KOPPA.size() - 1 and h > float(KOPPA[i][0]):
		i += 1
	var t := clampf(inverse_lerp(KOPPA[i - 1][0], KOPPA[i][0], h), 0.0, 1.0)
	var q := clampf((z - lerpf(KOPPA[i - 1][1], KOPPA[i][1], t)) / lerpf(KOPPA[i - 1][2], KOPPA[i][2], t), -0.999, 0.999)
	var a := asin(signf(q) * pow(absf(q), KOPPA_EKS / 2.0))
	var n := _koppa_n(h, a)
	return [(_koppa(h, a) + n * irti) * Vector3(s, 1, 1), n * Vector3(s, 1, 1)]


static func _moottori() -> ArrayMesh:
	var m := Muoto.new()
	var ko := _a("kone")
	var kh := _a("kone_h")
	var al := _a("alumiini")
	# Koppa, sen sauma ja alakouru.
	var r := []
	for t: Array in KOPPA:
		var q := PackedVector3Array()
		for k in 40:
			q.append(_koppa(t[0], TAU * (k + 0.5) / 40.0))
		r.append(q)
	m.hila(r, ko, false, 45.0)
	m.kansi(r[-1], Vector3(0, 1, -0.24), ko)
	var kou := []
	for t: Array in [[-0.145, 0.13, 0.2, 0.13], [-0.13, 0.12, 0.27, 0.17], [-0.08, 0.105, 0.355, 0.225], [-0.02, 0.1, 0.392, 0.258], [-0.006, 0.1, 0.392, 0.258], [-0.004, 0.1, 0.372, 0.238], [0.004, 0.1, 0.372, 0.238]]:
		kou.append(Muoto.soikio(Vector3(0, KOPPA_Y + t[0], t[1]), Vector3(t[3], 0, 0), Vector3(0, 0, t[2]), 40, KOPPA_EKS))
	m.hila(kou, kh, false, 40.0)
	m.kansi(kou[0], Vector3.DOWN, kh)
	# Kopan raidat ja tekstit: punainen kenttä alhaalla, valkoinen viiva sen päällä, iso 300 ja V8.
	for s: float in [1.0, -1.0]:
		for t: Array in [[0.045, 0.125, "kone_p"], [0.137, 0.147, "kone_v"]]:
			var g := []
			for i in 25:
				var z := lerpf(-0.24, 0.452, i / 24.0)
				var kalt: float = 0.05 * (1.0 - i / 24.0)
				g.append(PackedVector3Array([_kylki_k(s, z, t[0] + kalt * 0.2, 0.0018)[0], _kylki_k(s, z, (t[0] + t[1]) / 2.0, 0.0018)[0], _kylki_k(s, z + 0.0, t[1], 0.0018)[0]]))
			m.avoin(g, _a(t[2]), Vector3(s, 0, 0))
		_teksti(m, "300", "lihava", 0.155, _a("kone_v"), func(q: Vector2) -> Array: return _kylki_k(s, 0.02 - s * (q.x + q.y * 0.22), 0.3 + q.y))
		_teksti(m, "V8", "lihava", 0.075, _a("kone_p"), func(q: Vector2) -> Array: return _kylki_k(s, 0.385 - s * (q.x + q.y * 0.22), 0.262 + q.y))
		_teksti(m, "MUSKELI", "lihava", 0.042, _a("kone_v"), func(q: Vector2) -> Array: return _kylki_k(s, 0.11 - s * (q.x + q.y * 0.22), 0.085 + q.y, 0.004))
		# Ilmanottoaukot kopan yläosassa takana.
		for k in 4:
			var h := 0.445 + k * 0.03
			var ala := []
			for i in 7:
				var z := lerpf(0.24, 0.41, i / 6.0)
				var a: Array = _kylki_k(s, z, h, 0.0)
				var ylos := Vector3(0, 1, 0)
				var n: Vector3 = a[1]
				var p: Vector3 = a[0]
				ala.append(PackedVector3Array([p - n * 0.004, p + n * 0.009 - ylos * 0.002, p + n * 0.009 + ylos * 0.004, p + ylos * 0.013 - n * 0.004]))
			m.loft(ala, kh, true, 40.0)
	# Salpa kopan takana ja kantokahva.
	var sal: Vector3 = _koppa(0.02, PI / 2.0)
	m.runko([[sal.z - 0.01, sal.y + 0.05, sal.y - 0.06, 0.03], [sal.z + 0.014, sal.y + 0.045, sal.y - 0.055, 0.026]], _a("musta"), 14, 5.0)
	# Kiinnitys: puristuslevyt peräpeiliä vasten, kippiputki ja kääntötappi; hydrauliikkasylinterit.
	for s: float in [1.0, -1.0]:
		m.levy(Muoto.pyorista([Vector2(-0.215, 0.075), Vector2(-0.215, 0.02), Vector2(-0.152, 0.006), Vector2(-0.152, -0.4), Vector2(-0.09, -0.42), Vector2(0.0, -0.12), Vector2(0.02, 0.03), Vector2(-0.04, 0.085)], 0.018), 0.012, 0.004, al, s * 0.14)
		m.tanko(Vector3(s * 0.085, -0.33, -0.085), Vector3(s * 0.07, 0.02, 0.05), 0.019, _a("musta"))
		m.tanko(Vector3(s * 0.074, -0.06, 0.02), Vector3(s * 0.066, 0.06, 0.066), 0.0095, _a("teras"))
		for y: float in [-0.08, -0.2, -0.32]:
			m.sorvi(Vector3(s * 0.153, y, -0.125), Vector3(s, 0, 0), [Vector2(0.012, 0), Vector2(0.012, 0.007), Vector2(0, 0.008)], _a("teras"), 6)
	m.tanko(Vector3(-0.185, 0.04, -0.03), Vector3(0.185, 0.04, -0.03), 0.021, _a("teras"))
	m.tanko(Vector3(0, -0.42, 0.045), Vector3(0, 0.1, 0.045), 0.045, kh, -1.0, 18)
	# Runkoputki: [y, keskikohta z, puolipituus, puolileveys] vedenalaiseen koteloon asti.
	var jalka := []
	for t: Array in [[0.1, 0.16, 0.2, 0.125], [0.03, 0.165, 0.185, 0.11], [-0.08, 0.17, 0.165, 0.09], [-0.3, 0.175, 0.155, 0.08], [-0.55, 0.18, 0.155, 0.074], [-0.7, 0.185, 0.165, 0.07], [-0.735, 0.19, 0.175, 0.068]]:
		jalka.append(Muoto.soikio(Vector3(0, t[0], t[1]), Vector3(t[3], 0, 0), Vector3(0, 0, t[2]), 24, 2.7))
	m.loft(jalka, kh, true, 40.0)
	# Vaahtolevy, roiskelevy ja alempi runko.
	for t: Array in [[-0.745, 0.008, 0.36, 0.13], [-0.6, 0.006, 0.24, 0.115]]:
		var lev := []
		for d: Vector2 in [Vector2(-1.0, 0.985), Vector2(-0.4, 1.0), Vector2(0.4, 1.0), Vector2(1.0, 0.985)]:
			var q := PackedVector3Array()
			for k in 28:
				var a := TAU * (k + 0.5) / 28.0
				var z := sin(a)
				q.append(Vector3(cos(a) * t[3] * d.y * (1.0 + 0.12 * z), t[0] + t[1] * d.x, 0.19 + (0.09 if t[2] > 0.3 else 0.0) + z * t[2] * 0.72 * d.y))
			lev.append(q)
		m.loft(lev, kh, true, 30.0)
	var ala2 := []
	for t: Array in [[-0.74, 0.2, 0.17, 0.052], [-0.85, 0.2, 0.15, 0.034], [-0.95, 0.195, 0.15, 0.036], [-0.99, 0.19, 0.155, 0.05]]:
		ala2.append(Muoto.soikio(Vector3(0, t[0], t[1]), Vector3(t[3], 0, 0), Vector3(0, 0, t[2]), 22, 2.0))
	m.loft(ala2, kh, true, 40.0)
	# Kulmavaihteen torpedo, evä ja uhrianodi.
	var tor := []
	for t: Vector2 in [Vector2(-0.075, 0.004), Vector2(-0.06, 0.028), Vector2(-0.02, 0.052), Vector2(0.06, 0.07), Vector2(0.18, 0.074), Vector2(0.32, 0.068), Vector2(0.385, 0.06)]:
		tor.append(Muoto.soikio(Vector3(0, POTKURI.y, t.x), Vector3(t.y, 0, 0), Vector3(0, t.y, 0), 22))
	m.loft(tor, kh, true, 40.0)
	m.levy(Muoto.pyorista([Vector2(0.03, -1.06), Vector2(0.3, -1.06), Vector2(0.33, -1.25), Vector2(0.21, -1.25)], 0.015), func(q: Vector2) -> float: return lerpf(0.006, 0.02, clampf((q.y + 1.25) / 0.19, 0.0, 1.0)), 0.004, kh)
	m.runko([[0.43, -0.752, -0.79, 0.016], [0.5, -0.752, -0.775, 0.012]], al, 10, 3.0)
	for s: float in [1.0, -1.0]:  # vedenotto
		for k in 4:
			m.sorvi(Vector3(s * 0.034, -0.86 - k * 0.022, 0.15), Vector3(s, 0, 0), [Vector2(0.007, 0), Vector2(0.007, 0.002), Vector2(0, 0.0025)], _a("musta"), 8)
	# Johtosarja, polttoaineletku ja ohjaustanko kaivoon.
	m.putki([Vector3(0.13, KOPPA_Y - 0.06, -0.2), Vector3(0.15, 0.13, -0.33), Vector3(0.2, 0.07, -0.45), Vector3(0.24, 0.1, -0.7)], 0.021, _a("kumi"), 10, 6)
	m.putki([Vector3(-0.11, KOPPA_Y - 0.06, -0.2), Vector3(-0.13, 0.1, -0.34), Vector3(-0.19, 0.04, -0.45), Vector3(-0.23, 0.1, -0.7)], 0.0085, _a("kumi"), 8, 6)
	m.putki([Vector3(-0.17, 0.04, -0.03), Vector3(-0.27, 0.05, -0.05), Vector3(-0.31, 0.06, -0.16), Vector3(-0.32, 0.1, -0.7)], 0.011, _a("musta"), 8, 6)
	return _tarkkuudet(m)


## Kolmilapainen potkuri: lavat kiertyvät tyvestä kärkeen (nousu). Akseli on Z ja pyörii rotation.z:llä.
static func _potkuri() -> ArrayMesh:
	var m := Muoto.new()
	var te := _a("teras")
	m.sorvi(Vector3(0, 0, -0.045), Vector3.BACK, [Vector2(0, 0), Vector2(0.056, 0), Vector2(0.056, 0.02), Vector2(0.05, 0.1), Vector2(0.054, 0.135), Vector2(0.046, 0.136), Vector2(0.04, 0.11), Vector2(0, 0.11)], te, 22)
	m.sorvi(Vector3(0, 0, 0.06), Vector3.BACK, [Vector2(0.018, 0), Vector2(0.018, 0.026), Vector2(0.009, 0.032), Vector2(0, 0.033)], te, 6)
	for b in 3:
		var kierto := Basis(Vector3.BACK, TAU * b / 3.0)
		var r := []
		for i in 9:
			var t := i / 8.0
			var sade := lerpf(0.044, 0.19, t)
			var nousu := atan2(0.105, sade)  # 21 tuuman nousu / 2 pii
			var jan := 0.078 * pow(maxf(sin(PI * lerpf(0.24, 0.985, t)), 0.0), 0.55)
			var taka := lerpf(0.0, 0.035, t * t)
			var q := PackedVector3Array()
			for k in 14:
				var a := TAU * (k + 0.5) / 14.0
				var x := cos(a) * jan
				var y := sin(a) * lerpf(0.0065, 0.0022, t) + 0.006 * (1.0 - pow(x / maxf(jan, 0.001), 2.0))
				# Lavan leikkaus sylinterin pinnalla säteellä: x kehän suuntaan, y akselin suuntaan, nousukulman verran käännettynä.
				var keha := x * cos(nousu) - y * sin(nousu)
				var pit := x * sin(nousu) + y * cos(nousu)
				var an := keha / sade + 0.35 * t * t  # viuhka taaksepäin
				q.append(kierto * Vector3(sin(an) * sade, cos(an) * sade, pit + taka))
			r.append(q)
		m.loft(r, te, true, 60.0)
	return m.verkko()


static func _lippumat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	return m


## Suomen lippu: kohta(u, v) -> piste, u = tangosta poispäin, v = ylhäältä alas.
static func _lippuverkko(kohta: Callable) -> ArrayMesh:
	var nu := 36
	var nv := 22
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nu:
		for j in nv:
			st.set_color(Color(0.0, 0.21, 0.5) if (i >= 10 and i < 16) or (j >= 8 and j < 14) else Color(0.97, 0.97, 0.96))
			st.set_smooth_group(0)
			for q: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i, j + 1), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				st.add_vertex(kohta.call(float(q.x) / nu, float(q.y) / nv))
	st.generate_normals()
	return st.commit()
