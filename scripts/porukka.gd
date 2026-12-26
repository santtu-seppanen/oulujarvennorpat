extends RefCounted
## Mökin porukka valokuvista vasemmalta oikealle: Santtu, Marko, Jaakko ja Jukka (MPFB-hahmot kuten muutkin).
## Mökillä ollaan suomalaiseen tapaan alasti ja paljain jaloin (look); Happy Beachille lähdettäessä puetaan
## ylämökissä t-paita, farkut ja kengät (dressed, on_foot.gd set_dressed). Pelaaja valitsee alussa yhden,
## muita ohjaa ai.gd.

const CREW := [
	{
		"name": "Santtu",
		"desc": "Lyhyt vaaleanruskea tukka pystyssä, hoikka, kultaketju kaulassa. Naurattaa aina.",
		"look": {"hair": "Hair_SimpleParted", "hair_color": Color(0.55, 0.36, 0.2), "beard": false, "height": 1.8,
			"belly": 0.2, "bulk": -0.05, "shoulders": 0.05, "skin": Color(1.0, 0.86, 0.8),
			"pants": Color(0.12, 0.22, 0.48), "shoes": Color(0.86, 0.66, 0.55)},
	},
	{
		"name": "Marko",
		"desc": "Lyhyeksi ajeltu vaalea tukka, tukeva ja tatuoinnit. Kumiveneen kapteeni.",
		"look": {"hair": "Hair_BuzzedFemale", "hair_color": Color(0.86, 0.76, 0.52), "beard": false, "height": 1.79,
			"belly": 0.65, "bulk": 0.35, "shoulders": 0.25, "skin": Color(1.0, 0.82, 0.76),
			"pants": Color(0.08, 0.08, 0.09), "shoes": Color(0.9, 0.66, 0.56)},
	},
	{
		"name": "Jaakko",
		"desc": "Vaalea pörröinen tukka, pisin porukasta, karvainen rinta. Ensimmäisenä laiturin päässä.",
		"look": {"hair": "Hair_SimpleParted", "hair_color": Color(0.8, 0.66, 0.4), "beard": false, "height": 1.85,
			"belly": 0.3, "bulk": 0.05, "shoulders": 0.1, "skin": Color(1.0, 0.88, 0.8),
			"pants": Color(0.72, 0.12, 0.1), "shoes": Color(0.88, 0.68, 0.56)},
	},
	{
		"name": "Jukka",
		"desc": "Tumma lyhyt tukka ja sänkiparta, iloinen virne. Grillimestari.",
		"look": {"hair": "Hair_BuzzedFemale", "hair_color": Color(0.17, 0.12, 0.09), "beard": true, "height": 1.77,
			"belly": 0.35, "bulk": 0.12, "shoulders": 0.15, "skin": Color(1.0, 0.85, 0.76),
			"pants": Color(0.26, 0.33, 0.18), "shoes": Color(0.86, 0.64, 0.52)},
	},
]


## Päällepuettuna (Happy Beach, saapumis- ja loppukohtaus): t-paita, farkut ja kengät.
const SHIRTS := [Color(0.93, 0.93, 0.9), Color(0.5, 0.52, 0.56), Color(0.18, 0.28, 0.5), Color(0.55, 0.5, 0.32)]
const JEANS := [Color(0.2, 0.28, 0.45), Color(0.18, 0.2, 0.28), Color(0.3, 0.34, 0.45), Color(0.26, 0.24, 0.2)]


## Mökin ulkonäkö: alasti ja paljain jaloin (MPFB: ei paitaa, housuja eikä kenkiä; jalkaterät ja sukuelimet lisäosina).
static func look(i: int) -> Dictionary:
	var l: Dictionary = CREW[i].look.duplicate()
	l.merge({"mpfb_shirt": "none", "mpfb_pants": "none", "barefoot": true, "shoe": "paljas", "sleeve_x": 0.0,
		"shine": 0.0, "stripes": false, "bare_skin": Color(0.93, 0.72, 0.6), "kasvot": true}, true)
	l["mpfb_kind"] = _kind(i)
	return l


## Päällepuettu ulkonäkö: t-paita, farkut ja kengät.
static func dressed(i: int) -> Dictionary:
	var l: Dictionary = CREW[i].look.duplicate()
	l.merge({"mpfb_shirt": "short", "mpfb_pants": "long", "shirt": SHIRTS[i], "pants": JEANS[i],
		"shoe": "lenkkari", "shoes": Color(0.88, 0.88, 0.85), "kasvot": true}, true)
	l["mpfb_kind"] = _kind(i)
	return l


## Runko vartalon mukaan (Mpfb.kind_for): Marko tukeva, muut tavallisia.
static func _kind(i: int) -> String:
	var l: Dictionary = CREW[i].look
	return "m_heavy" if float(l.belly) >= 0.55 or float(l.bulk) >= 0.3 else "m_norm"


## Kaulakorut hahmon luustoon.
static func decorate(i: int, ch: Node3D) -> void:
	var c: Dictionary = CREW[i]
	if not c.has("chain"):
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = c.chain
	m.metallic = 0.9
	m.roughness = 0.25
	var t := TorusMesh.new()
	t.inner_radius = 0.085
	t.outer_radius = 0.093
	t.rings = 24
	t.ring_segments = 6
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.material_override = m
	ch.attach("neck_01", mi, Vector3(0, -0.04, -0.035))
	mi.rotate_x(deg_to_rad(-38.0))
