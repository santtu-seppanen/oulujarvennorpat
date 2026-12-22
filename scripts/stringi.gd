extends RefCounted
## Stringi strippareille (striptease.gd: housut pois): miehillä munakuppistringi (muotoiltu pussi edessä, ohut nauha
## sivuilla ja pakaroiden välissä), naisilla sama leikkaus ilman pussia. Normipäivä-Vaalan amatoori_asu.gd:n stringi
## (Titty Twisterin amatööri-ilta) sellaisenaan: leikataan vartalon verkon pinnasta lepoasennossa implisiittisellä rajalla
## f(p) > 0 (_thong_f), reuna puolitushaulla sileäksi, kuori paisutetaan normaalin suuntaan (ulkopinta, vuori ja reunan
## paksuus) ja luupainot ovat vartalon (reunan ympäriltä tasoitettuina, _smooth_weights), joten stringi seuraa ihoa kaikissa
## liikkeissä. Iho painetaan stringin alla sisään (_inset_body), joten haaran ja lonkan poimu ei nouse läpi; alkuperäinen
## verkko palautetaan riisu():lla. Väri: nahka-varjostimen sävy (shaders/nahka.gdshader), kromirenkaat etukulmissa.
## Verkon avaruus: Y ylös, +Z eteen, m.

const Lukko := preload("res://scripts/lukko.gd")

const KROMI := Color(0.88, 0.88, 0.9)
## Stringi: nauha ja pussin pohja ihosta (m), pussin kupu (PUSSI_D) lisää.
const STRINGI_ULKO := 0.0032
const STRINGI_SISA := 0.0008
const PUSSI_D := 0.04
const NAUHA_H := 0.013  # vyönauhan leveys
## Iho painuu stringin alla sisään (tiukka nahka): keskellä IHO_STRINGI, reunalla ja sen vieressä IHO_REUNA, joka
## häviää REUNA_LEVEYS:n matkalla (ei pussin alaosassa eikä kiilassa, al alle REUNA_AL).
const IHO_STRINGI := 0.007
const IHO_REUNA := 0.005
const REUNA_LEVEYS := 0.035
const REUNA_AL := 92.0
## Luupainojen tasoitus stringin reunan ympäriltä (_smooth_weights): kaistan puolileveys ja kierrokset.
const PAINO_KAISTA := 0.05
const PAINO_KIERROKSET := 30
const NARU_W := 0.0065  # takanauhan puolileveys pakaroiden välissä
const KIILA_W := 0.008  # haarakiilan puolileveys haaran alla
const KIILA_AL := 70.0  # haaran alapinta ulottuu tähän kulmaan asti (al, astetta), siitä ylöspäin etukappale

static var _cache := {}


## Pukee stringin hahmolle (character.gd, MPFB): väri ja pussi (miehillä). Palauttaa lisätyn verkon solmun; vartalon
## verkko vaihtuu sisään painettuun kopioon (alkuperäinen tallessa metassa "stringi_iho"), ja paljaan hahmon sukuelinten
## verkko piilotetaan stringin ajaksi.
static func pue(c: Node3D, color: Color, pussi: bool) -> MeshInstance3D:
	var L := _landmarks(c)
	var key := "%s/%s/%s/%s" % [c.get("_mpfb_kind"), c.body_mi.mesh.get_rid(), color.to_html(), pussi]
	if not Lukko.on(_cache, key):
		var w := _smooth_weights(c.body_mi.mesh, L)
		var stringi := _thong_mesh(c.body_mi.mesh, L, w, pussi)
		_materials(stringi, color)
		Lukko.aseta(_cache, key, {"stringi": stringi, "painot": w})
	var meshes: Dictionary = Lukko.hae(_cache, key)
	if not c.has_meta("stringi_iho"):
		c.set_meta("stringi_iho", c.body_mi.mesh)
	_inset_body(c, L, key, meshes.painot)
	var gen: Node3D = c.skeleton.get_node_or_null("Genitals")
	if gen != null and gen.visible:
		gen.visible = false  # pussi peittää (paljaalla hahmolla sukuelinten verkko olisi stringin läpi)
		c.set_meta("stringi_gen", true)
	return _skinned(c, "Stringi", meshes.stringi)


## Stringi pois ja vartalon alkuperäinen verkko takaisin.
static func riisu(c: Node3D, mi: MeshInstance3D) -> void:
	if is_instance_valid(mi):
		mi.queue_free()
	if c.has_meta("stringi_iho"):
		c.body_mi.mesh = c.get_meta("stringi_iho")
		c.remove_meta("stringi_iho")
	if c.has_meta("stringi_gen"):
		var gen: Node3D = c.skeleton.get_node_or_null("Genitals")
		if gen != null:
			gen.visible = true
		c.remove_meta("stringi_gen")


## Nahka pintaan 0 (sävy color: musta nahka tai kiiltävä väri) ja kromi muihin (renkaat).
static func _materials(mesh: ArrayMesh, color: Color) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/nahka.gdshader")
	m.set_shader_parameter("nahka", color)
	m.set_shader_parameter("tikki", 0.0026)
	m.set_shader_parameter("kaanne", 0.0012)
	mesh.surface_set_material(0, m)
	for s in range(1, mesh.get_surface_count()):
		var cm := StandardMaterial3D.new()
		cm.albedo_color = KROMI
		cm.metallic = 1.0
		cm.roughness = 0.16
		mesh.surface_set_material(s, cm)


## Ihon luupainoilla kulkeva osa luurangon lapseksi (kuten character.gd:n nännipala): sama Skin ja paikka kuin rungolla.
## Materiaalit ovat verkon pinnoissa (_materials, välimuistissa verkon mukana): hahmokohtainen material_override tai
## pinnan ohitus antoi hahmon vapautuksessa "material is null" -virheitä.
static func _skinned(c: Node3D, nm: String, mesh: ArrayMesh) -> MeshInstance3D:
	var body: MeshInstance3D = c.body_mi
	var sk: Skeleton3D = c.skeleton
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.skin = body.skin
	mi.transform = body.transform
	sk.add_child(mi)
	mi.skeleton = mi.get_path_to(sk)
	mi.set_meta("asu", true)
	return mi


## Asun alla oleva iho painetaan sisään kuin tiukan nahan alla: haaran ja olkapään taipeissa skinnatun ihon poimu ei
## nouse asun läpi. Vain tämän hahmon vartalon verkko vaihtuu kopioon (välimuistissa avaimella), siirtymä on asun
## keskellä IHO_STRINGI ja reunoilla nolla (f:n mukaan), joten iho kohtaa asun reunan. Normaali on saman
## paikan pisteiden keskiarvo, ettei UV-saumaan tule rakoa.
static func _inset_body(c: Node3D, L: Dictionary, key: String, w: Array) -> void:
	var src: ArrayMesh = c.body_mi.mesh
	var ik := key + "/iho"
	if not Lukko.on(_cache, ik):
		var out := ArrayMesh.new()
		for s in src.get_surface_count():
			var arr := src.surface_get_arrays(s)
			if s == 0:
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				var acc := {}
				for i in vs.size():
					var kk := Vector3i(roundi(vs[i].x * 20000.0), roundi(vs[i].y * 20000.0), roundi(vs[i].z * 20000.0))
					acc[kk] = (acc.get(kk, Vector3.ZERO) as Vector3) + ns[i]
				var moved := PackedVector3Array(vs)
				for i in vs.size():
					var d := _iho_d(vs[i], L)
					if d > 0.0:
						var kk := Vector3i(roundi(vs[i].x * 20000.0), roundi(vs[i].y * 20000.0), roundi(vs[i].z * 20000.0))
						moved[i] = vs[i] - (acc[kk] as Vector3).normalized() * d
				arr[Mesh.ARRAY_VERTEX] = moved
				arr[Mesh.ARRAY_BONES] = w[0]
				arr[Mesh.ARRAY_WEIGHTS] = w[1]
			var fmt := src.surface_get_format(s)
			var flags := fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			for sh in [Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT,
					Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT]:
				flags |= fmt & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << sh)
			out.add_surface_from_arrays(src.surface_get_primitive_type(s), arr, [], {}, flags)
			out.surface_set_material(s, src.surface_get_material(s))
		out.shadow_mesh = src.shadow_mesh
		for mk in src.get_meta_list():
			out.set_meta(mk, src.get_meta(mk))
		Lukko.aseta(_cache, ik, out)
	c.body_mi.mesh = Lukko.hae(_cache, ik)


## Ihon sisäänpainuma pisteessä p (m): stringin alla IHO_STRINGI
## jo 8 mm reunasta (kapea vyönauha ja pussin yläreuna ovat kokonaan painuneen ihon päällä), reunalla IHO_REUNA ja
## stringin ulkopuolella IHO_REUNA vähenee nollaan REUNA_LEVEYS:n matkalla: tiukka nauha painaa vierestä ihoa, joten
## nivustaipeen ja lonkan poimu ei nouse nauhan reunan yli. Reunan rako peittyy nauhan reunapinnalla (commit edge_drop).
static func _iho_d(p: Vector3, L: Dictionary) -> float:
	var tf := _thong_f(p, L)
	var r := _reuna_d(p, L)
	var dt := 0.0
	if tf >= 0.0:
		dt = r + (IHO_STRINGI - r) * smoothstep(0.0, 0.008, tf)
	elif tf > -REUNA_LEVEYS:
		dt = r * (1.0 - smoothstep(0.0, REUNA_LEVEYS, -tf))
	return dt


## Reunan painuma: vyönauhan ja pussin yläosan ympärillä IHO_REUNA, mutta ei pussin alaosassa eikä haarakiilassa
## (al -35...92°): siellä reisi ei nouse nauhan yli, ja painuman vuoksi syvempi reunapinta näkyisi alhaalta evänä.
static func _reuna_d(p: Vector3, L: Dictionary) -> float:
	var al := _al(p, L)
	return IHO_REUNA * (1.0 - smoothstep(-50.0, -35.0, al) * (1.0 - smoothstep(REUNA_AL, REUNA_AL + 14.0, al)))


## Luupainot tasoitetaan asun reunojen ympäriltä (PAINO_KAISTA reunan molemmin puolin) vartalon verkkoa pitkin, ja
## samoja painoja käyttävät sekä asu (Kuori) että asun alla oleva iho (_inset_body). Vartalon painoissa on nivustaipeen,
## vyötärön ja rinnan kohdalla jyrkkiä eroja (reiden paino 0,25 -> 0,14 puolessatoista sentissä): kun reisi tai selkä
## taipuu, reunan vieressä oleva iho liukuu eri tavalla kuin asun reuna ja poimuuntuu sen päälle (2-6 mm). Tasoitettuna
## reunan molemmin puolin oleva iho ja asu liikkuvat yhdessä, ja poimu siirtyy paljaalle iholle kaistan ulkopuolelle.
## Tasoitus kulkee verkon särmiä pitkin (ei 3D-etäisyyden mukaan), joten reisien sisäpintojen painot eivät sekoitu
## haaran yli. Palauttaa [luut, painot] vartalon pinnalle 0 (sama luiden määrä pistettä kohti kuin verkossa).
static func _smooth_weights(src: Mesh, L: Dictionary) -> Array:
	var a := src.surface_get_arrays(0)
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var BI: PackedInt32Array = PackedInt32Array(a[Mesh.ARRAY_BONES])
	var BW: PackedFloat32Array = PackedFloat32Array(a[Mesh.ARRAY_WEIGHTS])
	var IX: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var n := V.size()
	var per := BI.size() / n
	var canon := PackedInt32Array()
	canon.resize(n)
	var seen := {}
	for i in n:
		var k := Vector3i(roundi(V[i].x * 20000.0), roundi(V[i].y * 20000.0), roundi(V[i].z * 20000.0))
		canon[i] = seen.get(k, i)
		if canon[i] == i:
			seen[k] = i
	# Kaista: |f| < PAINO_KAISTA liivin tai stringin reunasta (vain vartalon keskiosa: kädet ja jalat eivät kuulu).
	var s := PackedFloat32Array()
	s.resize(n)
	var slot := {}  # kaistan piste -> paikka taulukoissa
	var band := PackedInt32Array()
	for i in n:
		if canon[i] != i or absf(V[i].x) > 0.26 or V[i].y < float(L.yb) - 0.1 or V[i].y > float(L.N) + 0.06:
			continue
		s[i] = 1.0 - smoothstep(0.0, PAINO_KAISTA, absf(_thong_f(V[i], L)))
		if s[i] > 0.0:
			slot[i] = band.size()
			band.append(i)
	# Naapurit (topologiset pisteet) ja kaistan ulkopuoliset naapurit kiinteinä ankkureina.
	var nb := {}
	for t in range(0, IX.size(), 3):
		for e in 3:
			var ca := canon[IX[t + e]]
			var cb := canon[IX[t + (e + 1) % 3]]
			if slot.has(ca):
				if not nb.has(ca):
					nb[ca] = {}
				nb[ca][cb] = true
			if slot.has(cb):
				if not nb.has(cb):
					nb[cb] = {}
				nb[cb][ca] = true
	var nodes := PackedInt32Array(band)  # kaista + ankkurit
	var idx := slot.duplicate()
	for v: int in nb:
		for u: int in nb[v]:
			if not idx.has(u):
				idx[u] = nodes.size()
				nodes.append(u)
	var bones := {}
	for v in nodes:
		for k in per:
			if BW[v * per + k] > 0.0 and not bones.has(BI[v * per + k]):
				bones[BI[v * per + k]] = bones.size()
	var K := bones.size()
	var W := PackedFloat32Array()
	W.resize(nodes.size() * K)
	for r in nodes.size():
		var v := nodes[r]
		for k in per:
			if BW[v * per + k] > 0.0:
				W[r * K + int(bones[BI[v * per + k]])] += BW[v * per + k]
	var nbr: Array = []
	nbr.resize(band.size())
	for r in band.size():
		var lst := PackedInt32Array()
		for u: int in nb.get(band[r], {}):
			lst.append(int(idx[u]))
		nbr[r] = lst
	var W2 := PackedFloat32Array(W)
	for it in PAINO_KIERROKSET:
		for r in band.size():
			var lst: PackedInt32Array = nbr[r]
			if lst.is_empty():
				continue
			var lam := 0.5 * s[band[r]] / float(lst.size())
			for b in K:
				var avg := 0.0
				for q in lst:
					avg += W[q * K + b]
				W2[r * K + b] = W[r * K + b] * (1.0 - 0.5 * s[band[r]]) + avg * lam
		for r in band.size():
			for b in K:
				W[r * K + b] = W2[r * K + b]
	var bone_of := PackedInt32Array()
	bone_of.resize(K)
	for bi: int in bones:
		bone_of[int(bones[bi])] = bi
	var out_bi := {}
	var out_bw := {}
	for r in band.size():
		var order := range(K)
		order.sort_custom(func(x: int, y: int) -> bool: return W[r * K + x] > W[r * K + y])
		var tot := 0.0
		for k in mini(per, K):
			tot += W[r * K + int(order[k])]
		var obi := PackedInt32Array()
		var obw := PackedFloat32Array()
		for k in per:
			var ok := k < K and W[r * K + int(order[k])] > 0.0
			obi.append(bone_of[int(order[k])] if ok else 0)
			obw.append(W[r * K + int(order[k])] / tot if ok else 0.0)
		out_bi[band[r]] = obi
		out_bw[band[r]] = obw
	for i in n:
		var c := canon[i]
		if out_bi.has(c):
			var obi: PackedInt32Array = out_bi[c]
			var obw: PackedFloat32Array = out_bw[c]
			for k in per:
				BI[i * per + k] = obi[k]
				BW[i * per + k] = obw[k]
	return [BI, BW]


## Vartalon mitat lepoasennossa (verkon avaruus): luiden paikat ja haaran alin kohta verkosta.
static func _landmarks(c: Node3D) -> Dictionary:
	var sk: Skeleton3D = c.skeleton
	var bone := func(n: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(n)).origin
	var P: float = (bone.call("pelvis") as Vector3).y
	var N: float = (bone.call("neck_01") as Vector3).y
	var ua: Vector3 = bone.call("upperarm_l")
	var vs: PackedVector3Array = c.body_mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	# Haaran pohja keskiviivalla (|x| alle 1,5 mm): reisien sisäpinnat ulottuvat haaran alla lähes keskiviivaan asti
	# (kapea rako), joten väljempi raja antaisi reisien välin.
	var yb := INF
	var zb := 0.0
	for v in vs:
		if absf(v.x) < 0.0015 and v.y > P - 0.3 and v.y < P and v.y < yb:
			yb = v.y
			zb = v.z
	var L := {"P": P, "N": N, "nz": (bone.call("neck_01") as Vector3).z, "sx": absf(ua.x), "sy": ua.y, "sz": ua.z,
		"yb": yb, "zb": zb}
	# Stringi: vyönauha lantion ympäri (edessä matalalla, takana pakaroiden yläpäässä), pussin kulmakeskus haarassa.
	L.merge({"wf": P - 0.022, "wb": P + 0.038, "hz": zb - 0.028, "cy": yb + 0.015, "cz": zb - 0.026})
	return L


## Pussin puolileveys pisteessä p (kulma al astetta haaran keskuksesta: 0 = alas, + = eteen, - = taakse; haaran
## alapinta noin -50..76, häpyluun etupinta 76..120): edessä V nivustaipeita pitkin vyönauhan kulmista (±6,8 cm) haaran
## etureunaan, haaran alla (al alle KIILA_AL) kapea kiila (KIILA_W), joka ei ulotu reisien sisäpinnoille (reidet ovat
## haaran alla aivan keskiviivan vieressä), ja takana pakaroiden välissä kapea nauha.
static func _pouch_hw(p: Vector3, L: Dictionary) -> float:
	var al := _al(p, L)
	if al < -18.0:
		return NARU_W
	if al < 2.0:
		return lerpf(NARU_W, KIILA_W, (al + 18.0) / 20.0)
	return KIILA_W + 0.06 * pow(smoothstep(KIILA_AL, 116.0, al), 0.7)


static func _waist_top(p: Vector3, L: Dictionary) -> float:
	var phi := atan2(p.x, p.z - float(L.hz))
	return float(L.wf) + (float(L.wb) - float(L.wf)) * (1.0 - cos(phi)) * 0.5 + 0.012 * pow(sin(phi), 2.0)


static func _al(p: Vector3, L: Dictionary) -> float:
	return rad_to_deg(atan2(p.z - float(L.cz), float(L.cy) - p.y))


## Stringin alue: vyönauha (yhdiste) etukappale, haarakiila ja takanauha (f > 0 = stringiä).
static func _thong_f(p: Vector3, L: Dictionary) -> float:
	var top := _waist_top(p, L)
	var f_band := NAUHA_H * 0.5 - absf(p.y - (top - NAUHA_H * 0.5))
	var f_p := minf(minf(_pouch_hw(p, L) - absf(p.x), top - p.y), p.y - (float(L.yb) - 0.003))
	return maxf(f_band, f_p) if p.y > float(L.yb) - 0.12 and p.y < float(L.P) + 0.15 else -1.0


## Pussin kupu: etukappaleen keskeltä eteen ja hieman alas (sileä suunta haaran keskuksesta ja eteenpäin, ei pisteen
## normaalia, joka tekisi kuprun), reunoilla nolla (d = etäisyys kuoren reunasta). Kupu on nivusten välissä edessä,
## ei haaran alla, ettei se osu reisiin askeleessa.
static func _pouch_push(p: Vector3, _n: Vector3, d: float, L: Dictionary) -> Vector3:
	var al := _al(p, L)
	var v := (al - 90.0) / 30.0
	if absf(v) >= 1.0:
		return Vector3.ZERO
	var lat := absf(p.x) / maxf(_pouch_hw(p, L), 0.03)
	if lat >= 1.0:
		return Vector3.ZERO
	var b := pow(1.0 - v * v, 1.1) * pow(1.0 - lat * lat, 1.3) * smoothstep(0.0, 0.03, d)
	var rad := Vector3(0.0, p.y - float(L.cy), p.z - float(L.cz)).normalized()
	return (rad * 0.4 + Vector3(0.0, -0.3, 0.95).normalized() * 0.6).normalized() * PUSSI_D * b


static func _thong_mesh(src: Mesh, L: Dictionary, w: Array, pussi: bool) -> ArrayMesh:
	var k := Kuori.new()
	k.build(src, func(p: Vector3) -> float: return _thong_f(p, L), 2, w)
	# Reunoissa pyöristetty kantti (+1,5 mm), takana pakaroiden välissä paksumpi nauha.
	var mesh := k.commit(func(p: Vector3, d: float) -> float:
		return STRINGI_ULKO + 0.0018 * smoothstep(-0.02, -0.06, p.z) + 0.0015 * (1.0 - smoothstep(0.0, 0.006, d)), STRINGI_SISA,
		(func(p: Vector3, n: Vector3, d: float) -> Vector3: return _pouch_push(p, n, d, L)) if pussi else Callable(),
		(func(p: Vector3) -> bool: return _al(p, L) > 4.0 and p.y < _waist_top(p, L) - NAUHA_H * 0.6 and absf(p.x) < _pouch_hw(p, L) - 0.001) if pussi else Callable(), 8 if pussi else 0,
		func(p: Vector3) -> float: return _reuna_d(p, L) + 0.001 * signf(_reuna_d(p, L)))
	# Kromirenkaat etukappaleen yläkulmissa, joissa sivunauha kiinnittyy (O-rengasstringi).
	var rings := SurfaceTool.new()
	rings.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
	rings.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		var o := k.find_outer(func(p: Vector3, _d: float) -> float:
			var top := _waist_top(p, L)
			return absf(p.x - s * (KIILA_W + 0.068)) * 4.0 + absf(p.y - (top - NAUHA_H * 0.5)) * 6.0 + (0.0 if p.z > 0.0 else 10.0))
		if o >= 0:
			k.add_ring(rings, o, 0.0085, 0.0016)
	mesh = rings.commit(mesh)
	mesh.set_meta("paksuus", k.thick)
	return mesh


## Vartalon pinnasta leikattu kuori (ks. tiedoston alku). build: leikkaus rajaa pitkin; commit: ulkopinta (osa 0 tai
## pussi 3), vuori (1) ja reunan paksuus (2) samaan pintaan, UV2 = (etäisyys reunasta, matka reunaa pitkin), CUSTOM0 =
## (lepopaikka, osa). Godotin etupinnat kiertävät myötäpäivään: ristitulo osoittaa poispäin katsojasta.
class Kuori:
	var V: PackedVector3Array
	var N: PackedVector3Array
	var UV: PackedVector2Array
	var BI: PackedInt32Array
	var BW: PackedFloat32Array
	var per := 4
	var canon := PackedInt32Array()
	var cn := PackedVector3Array()
	var f := PackedFloat32Array()
	var inside: Callable
	var ov := PackedVector3Array()  # leikattu pinta ihon tasolla (lepoasento)
	var on := PackedVector3Array()
	var ouv := PackedVector2Array()
	var obi := PackedInt32Array()
	var obw := PackedFloat32Array()
	var otopo := PackedInt32Array()  # topologinen piste (UV-saumojen kaksoispisteet yhdeksi)
	var vmap := PackedInt32Array()
	var emap := {}
	var etopo := {}
	var tris := PackedInt32Array()
	var dist := PackedFloat32Array()
	var arc := PackedFloat32Array()
	var outer := PackedVector3Array()  # ulkopinnan paikat (commit)
	var onrm := PackedVector3Array()
	var thick := PackedFloat32Array()  # ulkopinnan etäisyys ihosta
	var face_sign := -1.0

	## levels: tihennyskierrokset rajan lähellä (_refine), jotta kapeat osat (vyönauha, takanauha) eivät putoa harvan
	## verkon kolmioiden väliin.
	func build(src: Mesh, f_in: Callable, levels := 0, w: Array = []) -> void:
		inside = f_in
		var a := src.surface_get_arrays(0)
		V = a[Mesh.ARRAY_VERTEX]
		N = a[Mesh.ARRAY_NORMAL]
		UV = a[Mesh.ARRAY_TEX_UV]
		BI = a[Mesh.ARRAY_BONES] if w.is_empty() else (w[0] as PackedInt32Array).duplicate()  # pakatut taulukot ovat viittauksia
		BW = a[Mesh.ARRAY_WEIGHTS] if w.is_empty() else (w[1] as PackedFloat32Array).duplicate()
		var IX: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		per = BI.size() / V.size()
		_weld()
		IX = _fill_holes(IX)
		_weld()
		for lev in levels:
			IX = _refine(IX)
			_weld()
		var nv := V.size()
		f.resize(nv)
		for i in nv:
			f[i] = inside.call(V[i])
		vmap.resize(nv)
		vmap.fill(-1)
		var sgn := 0.0
		for t in range(0, IX.size(), 3):
			var i0 := IX[t]
			var i1 := IX[t + 1]
			var i2 := IX[t + 2]
			if t < 3000:
				sgn += signf((V[i1] - V[i0]).cross(V[i2] - V[i0]).dot(N[i0] + N[i1] + N[i2]))
			var a0 := f[i0] >= 0.0
			var a1 := f[i1] >= 0.0
			var a2 := f[i2] >= 0.0
			if not (a0 or a1 or a2):
				continue
			if a0 and a1 and a2:
				_tri(_vert(i0), _vert(i1), _vert(i2))
				continue
			var poly: Array[int] = []
			var ring := [i0, i1, i2]
			for e in 3:
				var p: int = ring[e]
				var q: int = ring[(e + 1) % 3]
				if f[p] >= 0.0:
					poly.append(_vert(p))
				if (f[p] >= 0.0) != (f[q] >= 0.0):
					poly.append(_edge(p, q) if f[p] >= 0.0 else _edge(q, p))
			for e in range(1, poly.size() - 1):
				_tri(poly[0], poly[e], poly[e + 1])
		face_sign = signf(sgn) if sgn != 0.0 else -1.0
		_drop_islands()
		_edges()

	## Saman paikan pisteet (UV-saumojen kaksoispisteet) yhdeksi: canon ja yhteinen normaali cn.
	func _weld() -> void:
		var nv := V.size()
		canon.resize(nv)
		cn = PackedVector3Array()
		cn.resize(nv)
		var seen := {}
		for i in nv:
			var key := Vector3i(roundi(V[i].x * 20000.0), roundi(V[i].y * 20000.0), roundi(V[i].z * 20000.0))
			canon[i] = seen.get(key, i)
			if canon[i] == i:
				seen[key] = i
		for i in nv:
			cn[canon[i]] += N[i]

	## Uusi lähdepiste pisteiden ids painotettuna (ws): paikka, normaali, UV ja luupainot (suurimmat per kpl).
	func _new_vert(ids: Array, ws: Array) -> int:
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		var uv := Vector2.ZERO
		var wd := {}
		for k in ids.size():
			var i: int = ids[k]
			var w: float = ws[k]
			p += V[i] * w
			n += N[i] * w
			uv += UV[i] * w
			for j in per:
				wd[BI[i * per + j]] = float(wd.get(BI[i * per + j], 0.0)) + BW[i * per + j] * w
		var ks := wd.keys()
		ks.sort_custom(func(x: int, y: int) -> bool: return wd[x] > wd[y])
		var tot := 0.0
		for j in mini(per, ks.size()):
			tot += float(wd[ks[j]])
		V.append(p)
		N.append(n.normalized())
		UV.append(uv)
		for j in per:
			BI.append(ks[j] if j < ks.size() else 0)
			BW.append(float(wd[ks[j]]) / tot if j < ks.size() else 0.0)
		return V.size() - 1

	## Vartalon verkon pienet aukot (nännien kohdalla on aukko, jonka character.gd:n nännipala peittää) täytetään
	## viuhkalla keskipisteeseen, ettei asuun jää reikää. Reunasilmukat alle 25 cm.
	func _fill_holes(IX: PackedInt32Array) -> PackedInt32Array:
		var cnt := {}
		for t in range(0, IX.size(), 3):
			for e in 3:
				var ca := canon[IX[t + e]]
				var cb := canon[IX[t + (e + 1) % 3]]
				var k := Vector2i(mini(ca, cb), maxi(ca, cb))
				cnt[k] = int(cnt.get(k, 0)) + 1
		var open := {}  # canon a -> [a, b]: avoin särmä kolmion kiertosuunnassa
		for t in range(0, IX.size(), 3):
			for e in 3:
				var ia := IX[t + e]
				var ib := IX[t + (e + 1) % 3]
				if int(cnt[Vector2i(mini(canon[ia], canon[ib]), maxi(canon[ia], canon[ib]))]) == 1:
					open[canon[ia]] = [ia, ib]
		var used := {}
		var out := IX.duplicate()
		for start: int in open.keys():
			if used.has(start):
				continue
			var loop: Array = []
			var cur := start
			while open.has(cur) and not used.has(cur):
				used[cur] = true
				loop.append(open[cur])
				cur = canon[open[cur][1]]
			if cur != start or loop.size() < 3:
				continue
			var perim := 0.0
			for e: Array in loop:
				perim += V[e[0]].distance_to(V[e[1]])
			if perim > 0.25:
				continue
			var ids: Array = []
			var ws: Array = []
			for e: Array in loop:
				ids.append(e[0])
				ws.append(1.0 / loop.size())
			var ci := _new_vert(ids, ws)
			for e: Array in loop:
				out.append_array([e[1], e[0], ci])
		return out

	## Yksi tihennyskierros: rajan lähellä olevat kolmiot (myös kapean osan sisältävät, kun kaikki kärjet ovat ulkona)
	## jaetaan neljään, ja naapurit jaetaan jaettujen särmien mukaan kahteen tai kolmeen (ei T-liitoksia). Särmän
	## jako päätetään paikan mukaan (canon), joten UV-sauman molemmat puolet jakautuvat samoin.
	func _refine(IX: PackedInt32Array) -> PackedInt32Array:
		var fv := PackedFloat32Array()
		fv.resize(V.size())
		for i in V.size():
			fv[i] = inside.call(V[i])
		var split := {}
		for t in range(0, IX.size(), 3):
			var i0 := IX[t]
			var i1 := IX[t + 1]
			var i2 := IX[t + 2]
			var fmax := maxf(fv[i0], maxf(fv[i1], fv[i2]))
			var fmin := minf(fv[i0], minf(fv[i1], fv[i2]))
			var L := maxf(V[i0].distance_to(V[i1]), maxf(V[i1].distance_to(V[i2]), V[i2].distance_to(V[i0])))
			if fmax > -1.5 * L and fmin < 1.5 * L:
				for e in 3:
					var ca := canon[IX[t + e]]
					var cb := canon[IX[t + (e + 1) % 3]]
					split[Vector2i(mini(ca, cb), maxi(ca, cb))] = true
		if split.is_empty():
			return IX
		var mids := {}
		var out := PackedInt32Array()
		for t in range(0, IX.size(), 3):
			var v := [IX[t], IX[t + 1], IX[t + 2]]
			var m := [-1, -1, -1]
			var ns := 0
			for e in 3:
				var ia: int = v[e]
				var ib: int = v[(e + 1) % 3]
				if split.has(Vector2i(mini(canon[ia], canon[ib]), maxi(canon[ia], canon[ib]))):
					var mk := Vector2i(mini(ia, ib), maxi(ia, ib))
					if not mids.has(mk):
						mids[mk] = _new_vert([ia, ib], [0.5, 0.5])
					m[e] = mids[mk]
					ns += 1
			if ns == 0:
				out.append_array(v)
			elif ns == 3:
				out.append_array([v[0], m[0], m[2], m[0], v[1], m[1], m[2], m[1], v[2], m[0], m[1], m[2]])
			elif ns == 1:
				var k := 0 if m[0] >= 0 else (1 if m[1] >= 0 else 2)
				out.append_array([v[k], m[k], v[(k + 2) % 3], m[k], v[(k + 1) % 3], v[(k + 2) % 3]])
			else:
				var r := (m.find(-1) + 1) % 3  # jakamaton särmä on c-a
				var va: int = v[r]
				var vb: int = v[(r + 1) % 3]
				var vc: int = v[(r + 2) % 3]
				var mab: int = m[r]
				var mbc: int = m[(r + 1) % 3]
				out.append_array([mab, vb, mbc, va, mab, mbc, va, mbc, vc])
		return out

	func _tri(a: int, b: int, c: int) -> void:
		if (ov[b] - ov[a]).cross(ov[c] - ov[a]).length_squared() < 1e-14:
			return
		tris.append_array([a, b, c])

	func _vert(i: int) -> int:
		if vmap[i] >= 0:
			return vmap[i]
		vmap[i] = ov.size()
		ov.append(V[i])
		on.append(cn[canon[i]].normalized())
		ouv.append(UV[i])
		for k in 4:
			obi.append(BI[i * per + k] if k < per else 0)
			obw.append(BW[i * per + k] if k < per else 0.0)
		otopo.append(canon[i])
		return vmap[i]

	## Reunapiste kärjestä i (sisällä) kärkeen j (ulkona): raja puolitushaulla, luupainot lineaarisesti.
	func _edge(i: int, j: int) -> int:
		var key := Vector2i(i, j)
		if emap.has(key):
			return emap[key]
		var lo := 0.0
		var hi := 1.0
		for it in 12:
			var mid := (lo + hi) * 0.5
			if float(inside.call(V[i].lerp(V[j], mid))) >= 0.0:
				lo = mid
			else:
				hi = mid
		var t := (lo + hi) * 0.5
		var o := ov.size()
		emap[key] = o
		ov.append(V[i].lerp(V[j], t))
		on.append(cn[canon[i]].normalized().lerp(cn[canon[j]].normalized(), t).normalized())
		ouv.append(UV[i].lerp(UV[j], t))
		var wd := {}
		for k in per:
			wd[BI[i * per + k]] = float(wd.get(BI[i * per + k], 0.0)) + BW[i * per + k] * (1.0 - t)
			wd[BI[j * per + k]] = float(wd.get(BI[j * per + k], 0.0)) + BW[j * per + k] * t
		var ks := wd.keys()
		ks.sort_custom(func(x: int, y: int) -> bool: return wd[x] > wd[y])
		var tot := 0.0
		for k in mini(4, ks.size()):
			tot += float(wd[ks[k]])
		for k in 4:
			obi.append(ks[k] if k < ks.size() else 0)
			obw.append(float(wd[ks[k]]) / tot if k < ks.size() else 0.0)
		var tk := Vector2i(mini(canon[i], canon[j]), maxi(canon[i], canon[j]))
		if not etopo.has(tk):
			etopo[tk] = V.size() + etopo.size()
		otopo.append(etopo[tk])
		return o

	## Pienet irralliset palat pois (muualta vartalosta rajan sisään osuneet kolmiot): alle 6 cm².
	func _drop_islands() -> void:
		var par := {}
		var find := func(x: int) -> int:
			var r := x
			while par.get(r, r) != r:
				r = par[r]
			return r
		for t in range(0, tris.size(), 3):
			var r0: int = find.call(otopo[tris[t]])
			for e in [1, 2]:
				var r1: int = find.call(otopo[tris[t + e]])
				if r1 != r0:
					par[r1] = r0
		var area := {}
		for t in range(0, tris.size(), 3):
			var r: int = find.call(otopo[tris[t]])
			area[r] = float(area.get(r, 0.0)) + (ov[tris[t + 1]] - ov[tris[t]]).cross(ov[tris[t + 2]] - ov[tris[t]]).length() * 0.5
		var keep := PackedInt32Array()
		for t in range(0, tris.size(), 3):
			if float(area[find.call(otopo[tris[t]])]) >= 0.0006:
				keep.append_array([tris[t], tris[t + 1], tris[t + 2]])
		tris = keep

	var bedges: Array = []  # [a, b, kolmion kolmas piste] ulkopinnan kiertosuunnassa

	## Reunat (topologisesti yhden kolmion särmät), reunasilmukoiden matka ja jokaisen pisteen etäisyys reunasta.
	func _edges() -> void:
		var cnt := {}
		for t in range(0, tris.size(), 3):
			for e in 3:
				var a := tris[t + e]
				var b := tris[t + (e + 1) % 3]
				var k := Vector2i(mini(otopo[a], otopo[b]), maxi(otopo[a], otopo[b]))
				if cnt.has(k):
					cnt[k] = [-1]
				else:
					cnt[k] = [a, b, tris[t + (e + 2) % 3]]
		var nxt := {}
		for k in cnt:
			if (cnt[k] as Array).size() == 3:
				bedges.append(cnt[k])
				nxt[otopo[cnt[k][0]]] = bedges.size() - 1
		# Matka silmukkaa pitkin.
		var arc0 := PackedFloat32Array()
		arc0.resize(bedges.size())
		var done := {}
		for s in bedges.size():
			if done.has(s):
				continue
			var acc := 0.0
			var e := s
			while e >= 0 and not done.has(e):
				done[e] = true
				arc0[e] = acc
				acc += ov[bedges[e][0]].distance_to(ov[bedges[e][1]])
				e = nxt.get(otopo[bedges[e][1]], -1)
		# Etäisyys lähimpään reunasärmään (ruudukko 2 cm).
		var cell := 0.02
		var grid := {}
		for e in bedges.size():
			var pa: Vector3 = ov[bedges[e][0]]
			var pb: Vector3 = ov[bedges[e][1]]
			var lo := Vector3i((pa.min(pb) / cell).floor())
			var hi := Vector3i((pa.max(pb) / cell).floor())
			for x in range(lo.x, hi.x + 1):
				for y in range(lo.y, hi.y + 1):
					for z in range(lo.z, hi.z + 1):
						var gk := Vector3i(x, y, z)
						if not grid.has(gk):
							grid[gk] = []
						(grid[gk] as Array).append(e)
		dist.resize(ov.size())
		arc.resize(ov.size())
		for o in ov.size():
			var p := ov[o]
			var c := Vector3i((p / cell).floor())
			var best := 0.05
			var best_arc := 0.0
			for x in range(c.x - 1, c.x + 2):
				for y in range(c.y - 1, c.y + 2):
					for z in range(c.z - 1, c.z + 2):
						for e: int in grid.get(Vector3i(x, y, z), []):
							var pa: Vector3 = ov[bedges[e][0]]
							var pb: Vector3 = ov[bedges[e][1]]
							var ab := pb - pa
							var u := clampf((p - pa).dot(ab) / maxf(ab.length_squared(), 1e-12), 0.0, 1.0)
							var d := p.distance_to(pa + ab * u)
							if d < best:
								best = d
								best_arc = arc0[e] + ab.length() * u
			dist[o] = best
			arc[o] = best_arc

	## Ulkopinnan piste, jolla score(lepopaikka, etäisyys reunasta) on pienin (painonapit, renkaat).
	func find_outer(score: Callable) -> int:
		var best := -1
		var bs := INF
		for o in ov.size():
			var s: float = score.call(ov[o], dist[o])
			if s < bs:
				bs = s
				best = o
		return best

	var fv := PackedVector3Array()
	var fnm := PackedVector3Array()
	var fuv := PackedVector2Array()
	var fuv2 := PackedVector2Array()
	var fc0 := PackedFloat32Array()
	var fbi := PackedInt32Array()
	var fbw := PackedFloat32Array()

	func _add(p: Vector3, nm: Vector3, src: int, part: float, d: float, ar: float) -> void:
		fv.append(p)
		fnm.append(nm)
		fuv.append(ouv[src])
		fuv2.append(Vector2(d, ar))
		fc0.append_array([ov[src].x, ov[src].y, ov[src].z, part])
		for k in 4:
			fbi.append(obi[src * 4 + k])
			fbw.append(obw[src * 4 + k])

	## Pussin ulkopinta tasoitetaan (Taubin: lambda/mu vuorotellen, ei kutistu): vartalon pinnan muodot ja kuprut eivät
	## näy nahan läpi, reuna pysyy paikallaan ja pinta pysyy vähintään out_off ihon yllä.
	func _smooth_pouch(pouch: Callable, out_off: Callable, iters: int) -> void:
		var pos := {}
		var mov := {}
		var nb := {}
		for o in ov.size():
			var t := otopo[o]
			pos[t] = outer[o]
			if bool(pouch.call(ov[o])) and dist[o] > 0.004:
				mov[t] = smoothstep(0.004, 0.02, dist[o])
		for i in range(0, tris.size(), 3):
			for e in 3:
				var a := otopo[tris[i + e]]
				var b := otopo[tris[i + (e + 1) % 3]]
				if not nb.has(a):
					nb[a] = {}
				if not nb.has(b):
					nb[b] = {}
				nb[a][b] = true
				nb[b][a] = true
		for it in iters * 2:
			var lam := 0.5 if it % 2 == 0 else -0.53
			var np := {}
			for t: int in mov:
				var avg := Vector3.ZERO
				for q: int in nb[t]:
					avg += pos[q]
				avg /= float((nb[t] as Dictionary).size())
				np[t] = (pos[t] as Vector3) + (avg - pos[t]) * lam * float(mov[t])
			for t: int in np:
				pos[t] = np[t]
		for o in ov.size():
			if mov.has(otopo[o]):
				var p: Vector3 = pos[otopo[o]]
				var off: float = out_off.call(ov[o], dist[o])
				var h := (p - ov[o]).dot(on[o])
				if h < off:
					p += on[o] * (off - h)
				outer[o] = p
				thick[o] = (p - ov[o]).length()

	func commit(out_off: Callable, in_off: float, push: Callable, pouch: Callable, smooth := 0, edge_drop := Callable()) -> ArrayMesh:
		var n := ov.size()
		outer.resize(n)
		thick.resize(n)
		for o in n:
			var d: Vector3 = push.call(ov[o], on[o], dist[o]) if push.is_valid() else Vector3.ZERO
			var off: float = out_off.call(ov[o], dist[o])
			outer[o] = ov[o] + on[o] * off + d
			thick[o] = off + d.length()
		if smooth > 0 and pouch.is_valid():
			_smooth_pouch(pouch, out_off, smooth)
		# Ulkopinnan normaalit muodosta (pussin kupu), topologisittain keskiarvona.
		var acc := {}
		for t in range(0, tris.size(), 3):
			var a := tris[t]
			var b := tris[t + 1]
			var c := tris[t + 2]
			var fn := (outer[b] - outer[a]).cross(outer[c] - outer[a])
			if fn.dot(on[a] + on[b] + on[c]) < 0.0:
				fn = -fn
			for v in [a, b, c]:
				acc[otopo[v]] = (acc.get(otopo[v], Vector3.ZERO) as Vector3) + fn
		onrm.resize(n)
		for o in n:
			var s: Vector3 = acc.get(otopo[o], on[o])
			onrm[o] = s.normalized() if s.length_squared() > 0.0 else on[o]
		fv.clear()
		fnm.clear()
		fuv.clear()
		fuv2.clear()
		fc0.clear()
		fbi.clear()
		fbw.clear()
		var fix := PackedInt32Array()
		for o in n:  # ulkopinta
			var part := 3.0 if pouch.is_valid() and bool(pouch.call(ov[o])) else 0.0
			_add(outer[o], onrm[o], o, part, dist[o], arc[o])
		for t in range(0, tris.size(), 3):
			fix.append_array([tris[t], tris[t + 1], tris[t + 2]])
		for o in n:  # vuori
			_add(ov[o] + on[o] * in_off, -on[o], o, 1.0, dist[o], arc[o])
		for t in range(0, tris.size(), 3):
			fix.append_array([n + tris[t], n + tris[t + 2], n + tris[t + 1]])
		for be: Array in bedges:  # reunan paksuus
			var a: int = be[0]
			var b: int = be[1]
			var e := ov[b] - ov[a]
			var nm := (on[a] + on[b]).normalized()
			var od := e.cross(nm).normalized()
			if od.dot((ov[a] + ov[b]) * 0.5 - ov[be[2]]) < 0.0:
				od = -od
			var q := fv.size()
			_add(outer[a], od, a, 2.0, 0.0, arc[a])
			_add(outer[b], od, b, 2.0, 0.0, arc[b])
			var dra: float = edge_drop.call(ov[a]) if edge_drop.is_valid() else 0.0
			var drb: float = edge_drop.call(ov[b]) if edge_drop.is_valid() else 0.0
			_add(ov[b] + on[b] * (in_off - drb), od, b, 2.0, 0.0, arc[b])
			_add(ov[a] + on[a] * (in_off - dra), od, a, 2.0, 0.0, arc[a])
			var ccw := signf((fv[q + 1] - fv[q]).cross(fv[q + 2] - fv[q]).dot(od)) == face_sign
			fix.append_array([q, q + 1, q + 2, q, q + 2, q + 3] if ccw else [q, q + 2, q + 1, q, q + 3, q + 2])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = fv
		arr[Mesh.ARRAY_NORMAL] = fnm
		arr[Mesh.ARRAY_TEX_UV] = fuv
		arr[Mesh.ARRAY_TEX_UV2] = fuv2
		arr[Mesh.ARRAY_CUSTOM0] = fc0
		arr[Mesh.ARRAY_BONES] = fbi
		arr[Mesh.ARRAY_WEIGHTS] = fbw
		arr[Mesh.ARRAY_INDEX] = fix
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.set_meta("ulko", n)  # ulkopinnan pisteet ovat verkon alussa (lapimenot)
		return mesh

	## Kupera kromipainonappi ulkopinnan pisteeseen o (luupainot pisteen mukaan).
	func add_stud(st: SurfaceTool, o: int, r: float, h: float) -> void:
		var nrm := onrm[o]
		var t1 := nrm.cross(Vector3.UP if absf(nrm.y) < 0.9 else Vector3.RIGHT).normalized()
		var t2 := nrm.cross(t1)
		var base := outer[o] - nrm * 0.0005
		var seg := 16
		var rings := [[0.0, r], [h * 0.55, r], [h * 0.85, r * 0.75], [h, r * 0.35], [h * 1.02, 0.0]]
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			for j in rings.size() - 1:
				var q := []
				for rr in [[j, a0], [j, a1], [j + 1, a1], [j + 1, a0]]:
					var ring: Array = rings[rr[0]]
					var dirv: Vector3 = t1 * cos(rr[1]) + t2 * sin(rr[1])
					q.append(base + nrm * float(ring[0]) + dirv * float(ring[1]))
				_quad(st, q, o, nrm)

	## Kromirengas pinnan suuntaisena (renkaan taso pinnan tangenttitaso) ulkopinnan pisteeseen o.
	func add_ring(st: SurfaceTool, o: int, R: float, r: float) -> void:
		var nrm := onrm[o]
		var t1 := nrm.cross(Vector3.UP).normalized()
		var t2 := nrm.cross(t1)
		var cen := outer[o] + nrm * (r + 0.0004)
		var seg := 20
		var sides := 6
		for i in seg:
			for j in sides:
				var q := []
				for ij in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					var a: float = TAU * float(ij[0]) / seg
					var b: float = TAU * float(ij[1]) / sides
					var radial: Vector3 = t1 * cos(a) + t2 * sin(a)
					q.append(cen + radial * (R + r * cos(b)) + nrm * r * sin(b))
				_quad(st, q, o, nrm)

	func _quad(st: SurfaceTool, q: Array, o: int, out_dir: Vector3) -> void:
		var bones := PackedInt32Array([obi[o * 4], obi[o * 4 + 1], obi[o * 4 + 2], obi[o * 4 + 3]])
		var wts := PackedFloat32Array([obw[o * 4], obw[o * 4 + 1], obw[o * 4 + 2], obw[o * 4 + 3]])
		var c: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25
		var fn: Vector3 = (q[1] - q[0]).cross(q[2] - q[0])
		var mid: Vector3 = outer[o] if (c - outer[o]).length() > 0.0001 else c - out_dir
		var outward := (c - mid + out_dir * 0.0001)
		var flip := signf(fn.dot(outward)) != face_sign
		var order := [0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]
		for k in order:
			var p: Vector3 = q[k]
			var nn := (p - mid).normalized() if (p - mid).length() > 1e-6 else out_dir
			st.set_normal(nn.lerp(out_dir, 0.3).normalized())
			st.set_bones(bones)
			st.set_weights(wts)
			st.add_vertex(p)
