extends RefCounted
## Naisten kampaukset MPFB-hiusmalleista (Normipäivän kampaus.gd, vain tämän pelin kolme tyyliä, ei heiluntaa): verkko
## muotoillaan kerran (pituus, tuuheus, laineet tai nuttura) ja jää välimuistiin. Miesten tukka on mallin oma.
const Lukko := preload("res://scripts/lukko.gd")
const VARJOSTIN := preload("res://shaders/mpfb_kampaus.gdshader")

const TYYLIT := {
	# Sinikka: iso föönattu vaalea tukka olkapäille, latvat käännetty ulos.
	"pommi": {"malli": "long01", "pituus": 0.33, "ripsu": 0.02, "kaari": 1.0, "tuuhea": 0.028, "tuuhea_alku": 0.03, "laki": 0.016,
		"laine": 0.009, "jakso": 0.14, "sivu": 0.006, "alku": 0.1, "kaanto": 0.02, "kiilto": 0.2, "hehku": 0.12, "jaykka": 1.15},
	# Nuttura: poninhännän päänmyötäinen tukka, hännän tilalla kiepille kierretty nuttura takaraivolla (säde m).
	"nuttura": {"malli": "ponytail01", "suortuvat": 0.0, "nuttura": 0.043, "takaa": 0.004, "varjo": 0.3},
	"laine": {"malli": "long01", "pituus": 0.55, "ripsu": 0.03, "kaari": 1.5, "tuuhea": 0.014, "laki": 0.006, "laine": 0.011,
		"jakso": 0.13, "sivu": 0.008, "alku": 0.12},
}
## Kampaus, kun lookissa on vain hiusmalli.
const OLETUS := {"Hair_Long": "laine", "Hair_Buns": "nuttura"}

static var _verkot := {}


## Tyylin hiusmalli (character.gd valitsee näkyvän hiusverkon tämän mukaan), "" = tuntematon tyyli.
static func malli(tyyli: String) -> String:
	return String((TYYLIT.get(tyyli, {}) as Dictionary).get("malli", ""))


## Hahmon kampaus: look.kampaus tai naisrungolle hiusmallin oletus; "" = mallin oma muoto.
static func valitse(look: Dictionary, kind: String) -> String:
	if look.has("kampaus"):
		return String(look.kampaus) if TYYLIT.has(String(look.kampaus)) else ""
	return String(OLETUS.get(String(look.get("hair", "")), "")) if kind.begins_with("f_") else ""


## Muotoilee hahmon näkyvän MPFB-hiusverkon tyylin mukaan ("" = mallin oma muoto). Kutsutaan, kun runko on koottu ja
## ennen hattuja (Character.setup): hattu painaa tukan alleen muotoillusta verkosta (Looks.tuck_hair).
static func pue(c: Node3D, tyyli: String) -> void:
	if c.skeleton == null or c.body_mi == null:
		return
	var ty: Dictionary = TYYLIT.get(tyyli, {})
	var mi: MeshInstance3D = null
	for n in c.skeleton.get_children():
		if n is MeshInstance3D and (n as MeshInstance3D).visible:
			var malli := String(n.name).trim_prefix("Human_")
			if not ty.is_empty() and malli == String(ty.malli):
				mi = n
	if mi == null or not (mi.mesh is ArrayMesh) or not (mi.material_override is ShaderMaterial):
		return
	var src := mi.mesh as ArrayMesh
	var avain := "%d/%s" % [src.get_instance_id(), tyyli]
	if not Lukko.on(_verkot, avain):
		# Pään ja kaulan luut verkon luunumeroina (skin): nuttura sidotaan päähän ja häntä (rintakehän luut) tunnistetaan.
		var paa := {}
		var sk: Skeleton3D = c.skeleton
		for i in (mi.skin.get_bind_count() if mi.skin != null else sk.get_bone_count()):
			var nimi := String(mi.skin.get_bind_name(i)) if mi.skin != null else sk.get_bone_name(i)
			if nimi == "" and mi.skin != null and mi.skin.get_bind_bone(i) >= 0:
				nimi = sk.get_bone_name(mi.skin.get_bind_bone(i))
			if nimi.to_lower().begins_with("head") or nimi.to_lower().begins_with("neck"):
				paa[i] = nimi.to_lower().begins_with("head")
		Lukko.aseta(_verkot, avain, _muotoile(src, (c.body_mi as MeshInstance3D).transform.affine_inverse() * mi.transform, ty, paa))
	var out: ArrayMesh = Lukko.hae(_verkot, avain)
	mi.mesh = out
	var hm := mi.material_override as ShaderMaterial
	hm.shader = VARJOSTIN
	if ty.has("pituus"):
		hm.set_shader_parameter("katko_y", float(out.get_meta("laki_y")) - float(ty.pituus))
		hm.set_shader_parameter("katko_ripsu", float(ty.get("ripsu", 0.0)))
		hm.set_shader_parameter("katko_kaari", float(ty.get("kaari", 0.0)))
		hm.set_shader_parameter("katko_ylos", Vector2(float(ty.get("ylos", 0.0)), float(out.get_meta("kallo_z"))))
	hm.set_shader_parameter("suortuvat", float(ty.get("suortuvat", 1.0)))
	hm.set_shader_parameter("sisus", 1.0 if String(ty.malli) == "long01" else 0.0)
	hm.set_shader_parameter("kirkkain", 1.15)
	hm.set_shader_parameter("katko_aalto", float(ty.get("aalto", 1.0)))
	hm.set_shader_parameter("laine_varjo", float(ty.get("varjo", 0.22)) if ty.has("laine") or ty.has("varjo") else 0.0)
	for nimi: String in ["kiilto", "karheus", "hohde", "hehku"]:
		if ty.has(nimi):
			hm.set_shader_parameter(nimi, ty[nimi])


## Verkon kopio: pisteet siirretty kentän mukaan, normaalit kentän derivaatasta ja lepopaikka (ennen muotoilua, rungon
## avaruus) CUSTOM0:ssa leikkausta varten (a = laineen vaihe). Luupainot ja muut kanavat säilyvät.
static func _muotoile(src: ArrayMesh, to_body: Transform3D, ty: Dictionary, paa: Dictionary) -> ArrayMesh:
	# Mitat mallista: päälaki ja kallon keskikohta syvyyssuunnassa (hiusten etu- ja takareuna 6–12 cm laen alla).
	var top := -INF
	for s in src.get_surface_count():
		for v: Vector3 in src.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			top = maxf(top, (to_body * v).y)
	var z0 := INF
	var z1 := -INF
	for s in src.get_surface_count():
		for v: Vector3 in src.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			var p := to_body * v
			if top - p.y > 0.06 and top - p.y < 0.12:
				z0 = minf(z0, p.z)
				z1 = maxf(z1, p.z)
	var g := {"top": top, "zc": (z0 + z1) * 0.5 if z1 > z0 else 0.03}
	var takaisin := to_body.affine_inverse()
	var out := ArrayMesh.new()
	var e := 0.004
	for s in src.get_surface_count():
		var arr := src.surface_get_arrays(s)
		var fmt: int = src.surface_get_format(s)
		var luita := 8 if (fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) != 0 else 4
		if ty.has("nuttura"):
			arr = _nuttura(arr, luita, to_body, g, float(ty.nuttura), paa)
		var urat := PackedColorArray()  # nutturan ja letin urien varjo (r: 0 = ura, 0,5 = ei muutosta)
		if arr[Mesh.ARRAY_COLOR] != null:
			urat = arr[Mesh.ARRAY_COLOR]
			arr[Mesh.ARRAY_COLOR] = null
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var lepo := PackedFloat32Array()
		lepo.resize(vs.size() * 4)
		for k in vs.size():
			var p := to_body * vs[k]
			lepo[k * 4] = p.x
			lepo[k * 4 + 1] = p.y
			lepo[k * 4 + 2] = p.z
			# Laineen vaihe varjostukseen: harja +1, pohja -1 (letissä ja nutturassa ura -1).
			lepo[k * 4 + 3] = _laine(p, g, ty).x if urat.is_empty() else urat[k].r * 2.0 - 1.0
			var q := _kentta(p, g, ty)
			vs[k] = takaisin * q
			if ns.size() == vs.size():
				# Pinnan kaksi tangenttia kulkevat kentän läpi: uusi normaali on niiden ristitulo (t1 x t2 = n). Pitkän mallin
				# lähtönormaali on sileä suunta ulospäin kallosta (_ulos), ei hiuskortin oma: muuten jokainen kortti
				# kiiltää eri tavalla ja päässä näkyy pystysaumoja. Varjostin (sisus) päättelee siitä myös sisäpinnan.
				var n := (to_body.basis * ns[k]).normalized() if ty.malli != "long01" else _ulos(p, g)
				var t1 := n.cross(Vector3.UP)
				if t1.length() < 0.1:
					t1 = n.cross(Vector3.RIGHT)
				t1 = t1.normalized()
				var t2 := n.cross(t1)
				var nn := (_kentta(p + t1 * e, g, ty) - q).cross(_kentta(p + t2 * e, g, ty) - q)
				if nn.length() > 1e-9:
					ns[k] = (takaisin.basis * nn).normalized()
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_NORMAL] = ns
		arr[Mesh.ARRAY_CUSTOM0] = lepo
		var liput := (fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, liput)
		out.surface_set_material(s, src.surface_get_material(s))
	out.set_meta("laki_y", top)
	out.set_meta("kallo_z", float(g.zc))
	return out


## Osan juuri (yhtenäisten osien haku, polku lyhennetään).
static func _juuri(isa: PackedInt32Array, k: int) -> int:
	while isa[k] != k:
		k = isa[k]
	return k


## Poninhännän osat: häntä (1 = hiuskortti, joka on kokonaan kallon keskikohdan takana; muut osat eli päänmyötäinen tukka
## suortuvineen ulottuvat otsalle asti), solmu (hännän ylimpien 2 cm:n keskipiste, rungon avaruus), jäljelle jäävät
## kolmiot (ix) ja pään luu. Osat yhdistetään pisteiden paikan ja kolmioiden mukaan. Tyhjä, jos häntää ei ole.
static func _hanta(arr: Array, to_body: Transform3D, g: Dictionary, paa: Dictionary) -> Dictionary:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ix := PackedInt32Array()
	if arr[Mesh.ARRAY_INDEX] != null:
		ix = arr[Mesh.ARRAY_INDEX]
	else:
		for i in vs.size():
			ix.append(i)
	var paaluu := -1
	for i: int in paa:
		if paa[i]:
			paaluu = i
	var isa := PackedInt32Array()
	isa.resize(vs.size())
	var paikat := {}
	for k in vs.size():
		var pa := Vector3i((vs[k] * 20000.0).round())
		isa[k] = int(paikat.get(pa, k))
		if isa[k] == k:
			paikat[pa] = k
	for t in range(0, ix.size(), 3):
		var a := _juuri(isa, ix[t])
		isa[_juuri(isa, ix[t + 1])] = a
		isa[_juuri(isa, ix[t + 2])] = a
	var etu := {}  # osan juuri -> etummainen z
	for k in vs.size():
		var j := _juuri(isa, k)
		etu[j] = maxf(float(etu.get(j, -INF)), (to_body * vs[k]).z)
	var hanta := PackedByteArray()
	hanta.resize(vs.size())
	var yla := -INF
	for k in vs.size():
		hanta[k] = 1 if float(etu[_juuri(isa, k)]) < float(g.zc) - 0.03 else 0
		if hanta[k] == 1:
			yla = maxf(yla, (to_body * vs[k]).y)
	if paaluu < 0 or yla == -INF:
		return {}
	var solmu := Vector3.ZERO
	var n := 0
	for k in vs.size():
		if hanta[k] == 1 and (to_body * vs[k]).y > yla - 0.02:
			solmu += to_body * vs[k]
			n += 1
	var uusi := PackedInt32Array()
	for t in range(0, ix.size(), 3):
		if hanta[ix[t]] == 0 and hanta[ix[t + 1]] == 0 and hanta[ix[t + 2]] == 0:
			uusi.append_array(PackedInt32Array([ix[t], ix[t + 1], ix[t + 2]]))
	return {"hanta": hanta, "yla": yla, "solmu": solmu / n, "ix": uusi, "paaluu": paaluu}


## Kolmio niin päin, että etupuoli on normaalin puolella (Godotissa etupuoli on myötäpäivään: ristitulo normaalia vastaan).
static func _kolmio(ix: PackedInt32Array, vs: PackedVector3Array, ns: PackedVector3Array, a: int, b: int, c: int) -> void:
	if (vs[b] - vs[a]).cross(vs[c] - vs[a]).dot(ns[a] + ns[b] + ns[c]) > 0.0:
		ix.append_array(PackedInt32Array([a, c, b]))
	else:
		ix.append_array(PackedInt32Array([a, b, c]))


## Uudet osat (nuttura, letti) hiusverkon perään: urat = pisteiden urien varjo, vanhoille pisteille 0,5.
static func _kokoa(arr: Array, vs: PackedVector3Array, ns: PackedVector3Array, uv: PackedVector2Array, ts: PackedFloat32Array,
		bs: PackedInt32Array, ws: PackedFloat32Array, urat: PackedColorArray, ix: PackedInt32Array) -> Array:
	var out := arr.duplicate()
	for i in range(Mesh.ARRAY_COLOR, Mesh.ARRAY_MAX):
		out[i] = null
	out[Mesh.ARRAY_VERTEX] = vs
	out[Mesh.ARRAY_NORMAL] = ns
	out[Mesh.ARRAY_COLOR] = urat
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_TANGENT] = ts if not ts.is_empty() else null
	out[Mesh.ARRAY_BONES] = bs
	out[Mesh.ARRAY_WEIGHTS] = ws
	out[Mesh.ARRAY_INDEX] = ix
	return out


## Nuttura poninhännästä: häntä pois, solmuun nouseva suppilo litteäksi päätä vasten ja sen päälle kiepille kierretty
## nuttura (litistetty pallo, jossa on kierteinen ura). Tekstuuri on mallin päänmyötäisestä osasta (hiukset kulkevat
## siinä vaakaan): hiukset kiertävät nutturan ympäri. Nuttura on kiinni pään luussa.
static func _nuttura(arr: Array, luita: int, to_body: Transform3D, g: Dictionary, r: float, paa: Dictionary) -> Array:
	var osat := _hanta(arr, to_body, g, paa)
	if osat.is_empty():
		return arr
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var bs: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var ts := PackedFloat32Array()
	if arr[Mesh.ARRAY_TANGENT] != null:
		ts = arr[Mesh.ARRAY_TANGENT]
	var hanta: PackedByteArray = osat.hanta
	var uusi: PackedInt32Array = osat.ix
	# Päänmyötäinen tukka nousee solmuun suppilona, joka jäisi ilman häntää putkeksi, jonka päässä on reikä: suppilo
	# painetaan tukan pinnan tasoon (h0 = pinnan korkeus solmun ympärillä), ja nuttura peittää sen suun.
	var kallo := Vector3(0.0, float(g.top) - 0.1, float(g.zc))
	var aks := ((osat.solmu as Vector3) - kallo).normalized()
	var ymp := PackedFloat32Array()
	for k in vs.size():
		var o := to_body * vs[k] - kallo
		var h := o.dot(aks)
		var rho := (o - aks * h).length()
		if hanta[k] == 0 and h > 0.0 and rho > 0.018 and rho < 0.034:
			ymp.append(h)
	if ymp.is_empty():
		return arr
	ymp.sort()
	var h0 := ymp[ymp.size() / 2]
	var takaisin := to_body.affine_inverse()
	for k in vs.size():
		var o := to_body * vs[k] - kallo
		var h := o.dot(aks)
		var sivulle := o - aks * h
		if hanta[k] == 1 or h < h0 - 0.004 or sivulle.length() > 0.03:
			continue
		vs[k] = takaisin * (kallo + aks * minf(h, h0) + sivulle)
		ns[k] = (takaisin.basis * (aks + sivulle * 6.0)).normalized()
	var urat := PackedColorArray()
	urat.resize(vs.size())
	urat.fill(Color(0.5, 0.5, 0.5))
	# Nuttura: akseli ulospäin kallosta solmun läpi, litistetty akselin suuntaan ja kolmanneksen upoksissa tukkaan.
	var u := aks.cross(Vector3.RIGHT).normalized()
	var v := aks.cross(u)
	var keski := kallo + aks * (h0 + r * 0.25)
	var ura := func(fi: float, th: float) -> float:  # kierteinen ura (0..1): hiuskiepin kierrokset erottuvat
		var x := wrapf(th + 2.2 * TAU * fi / PI, -PI, PI) / 0.55
		return exp(-x * x) * smoothstep(0.0, 0.5, sin(fi))
	var pinta := func(fi: float, th: float) -> Vector3:
		return keski + (aks * (cos(fi) * 0.66) + (u * cos(th) + v * sin(th)) * sin(fi)) * (r * (1.0 - 0.13 * float(ura.call(fi, th))))
	var renkaat := 20
	var lohkot := 28
	var alku := vs.size()
	for i in renkaat + 1:
		var fi := PI * i / renkaat  # 0 = ulkonapa
		for j in lohkot + 1:
			var th := TAU * j / lohkot
			vs.append(takaisin * (pinta.call(fi, th) as Vector3))
			var no: Vector3 = aks * signf(cos(fi))
			if i > 0 and i < renkaat:
				no = ((pinta.call(fi + 0.04, th) as Vector3) - (pinta.call(fi - 0.04, th) as Vector3)).cross(
						(pinta.call(fi, th + 0.04) as Vector3) - (pinta.call(fi, th - 0.04) as Vector3)).normalized()
				if no.dot((pinta.call(fi, th) as Vector3) - keski) < 0.0:
					no = -no
			ns.append((takaisin.basis * no).normalized())
			urat.append(Color(0.5 - 0.5 * float(ura.call(fi, th)), 0.5, 0.5))
			# Tekstuurin vasemman siiven umpinainen kohta: pituuspiiri edestakaisin (ei saumaa), leveyspiiri poikki hiusten.
			uv.append(Vector2(0.14 + 0.2 * absf(2.0 * j / lohkot - 1.0), 0.17 + 0.2 * i / renkaat))
			if not ts.is_empty():
				var tg := takaisin.basis * (v * cos(th) - u * sin(th))
				ts.append_array(PackedFloat32Array([tg.x, tg.y, tg.z, 1.0]))
			for b in luita:
				bs.append(int(osat.paaluu) if b == 0 else 0)
				ws.append(1.0 if b == 0 else 0.0)
	for i in renkaat:
		for j in lohkot:
			var a := alku + i * (lohkot + 1) + j
			var b := a + lohkot + 1
			_kolmio(uusi, vs, ns, a, a + 1, b)
			_kolmio(uusi, vs, ns, a + 1, b + 1, b)
	return _kokoa(arr, vs, ns, uv, ts, bs, ws, urat, uusi)


## Otsan hiusraja: päälaen etuosa ja ohimot pysyvät päänahassa (0), korvan alapuolella kaikki muotoillaan (1).
static func _etu(p: Vector3, g: Dictionary) -> float:
	var d: float = float(g.top) - p.y
	return 1.0 - (1.0 - smoothstep(0.11, 0.17, d)) * smoothstep(float(g.zc) + 0.015, float(g.zc) + 0.075, p.z)


## Laine paikassa p: x = korkeus (-1..1, painotettu: 0 päälaella), y = sama neljännesjakson päässä (sivuttaisaalto).
## Vaihe vaihtelee pään ympäri, ettei laine ole vaakaraita: suortuvaryhmät aaltoilevat eri tahtiin.
static func _laine(p: Vector3, g: Dictionary, ty: Dictionary) -> Vector2:
	if float(ty.get("laine", 0.0)) <= 0.0:
		return Vector2.ZERO
	var d: float = float(g.top) - p.y
	var alku: float = ty.get("alku", 0.1)
	if ty.get("kaarella", false):  # matka päälaelta kallon pintaa pitkin (säde 10 cm), sen alla pystysuoraan
		d = 0.1 * acos(clampf(_ulos(p, g).y, -1.0, 1.0)) + maxf(d - 0.1, 0.0)
	var wl := smoothstep(alku, alku + 0.08, d) * _etu(p, g)
	var th := atan2(p.x, -(p.z - float(g.zc)))
	var sekaisin: float = ty.get("sekaisin", 1.0)  # 1 = säännöllinen laine, isompi = kiharat eri tahtiin (permanentti)
	var vaihe := TAU * d / float(ty.get("jakso", 0.12)) + sekaisin * (1.8 * sin(2.0 * th + 0.6) + 0.8 * sin(5.0 * th + 2.0))
	if sekaisin > 1.0:
		vaihe += (sekaisin - 1.0) * 1.4 * sin(9.0 * th + 1.3 + 14.0 * d)
	return Vector2(sin(vaihe), cos(vaihe)) * wl


## Suunta ulospäin tukan sisältä: kallon yläosassa säteittäin kallon keskeltä, sen alla vaakasuoraan pystyakselista.
static func _ulos(p: Vector3, g: Dictionary) -> Vector3:
	var o := p - Vector3(0.0, minf(p.y, float(g.top) - 0.1), float(g.zc))
	return o.normalized() if o.length() > 0.001 else Vector3.BACK


## Muotoilun siirtymäkenttä lepoasennossa: paikka p -> muotoiltu paikka. Vain paikan funktio (ks. tiedoston alku).
static func _kentta(p: Vector3, g: Dictionary, ty: Dictionary) -> Vector3:
	var top: float = g.top
	var zc: float = g.zc
	var d := top - p.y  # alaspäin päälaelta
	var o := _ulos(p, g)
	var oh := Vector3(o.x, 0.0, o.z)
	oh = oh.normalized() if oh.length() > 0.001 else Vector3.BACK
	var etu := _etu(p, g)
	var ta: float = ty.get("tuuhea_alku", 0.06)
	var ulos: float = float(ty.get("tuuhea", 0.0)) * smoothstep(ta, ta + 0.1, d) * etu
	ulos += float(ty.get("laki", 0.0)) * (1.0 - smoothstep(0.05, 0.17, d)) * etu
	var la := _laine(p, g, ty)
	ulos += float(ty.get("laine", 0.0)) * la.x
	ulos += float(ty.get("takaa", 0.0)) * (1.0 - smoothstep(zc - 0.06, zc - 0.02, p.z)) * (1.0 - smoothstep(0.13, 0.19, d))
	var lyhenna: float = ty.get("otsa", 1.0)
	if lyhenna < 1.0 and d > 0.06:
		# Otsatukka: kasvojen edessä oleva osa nousee kulmien tasolle ja hieman irti otsasta.
		var ow := (1.0 - smoothstep(0.045, 0.075, absf(p.x))) * smoothstep(zc + 0.035, zc + 0.07, p.z)
		p += Vector3(0.0, (d - 0.06) * (1.0 - lyhenna), 0.004) * ow
	var q := p + o * ulos + Vector3.UP.cross(oh) * (float(ty.get("sivu", 0.0)) * la.y)
	if ty.has("pituus") and ty.has("kaanto"):
		var k := smoothstep(float(ty.pituus) - 0.1, float(ty.pituus), d)
		q += oh * (float(ty.kaanto) * k * k)
	return q
