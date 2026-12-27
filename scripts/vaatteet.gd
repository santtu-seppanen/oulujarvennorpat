extends RefCounted
## Perusvaatteet MPFB-hahmoille (Normipäivän perusvaate.gd, cloth_fit.gd, kangas_lepo.gd ja mpfb_kaulus.gd, vain tämän
## pelin tarvitsemat osat): paidan helma roikkuu housujen päällä, pyöreä pääntie, farkut tai suorat housut saumoineen ja
## suora lahje kengän päälle. Ei asuja, saappaita, kauluksia eikä takkeja. Kaikki lasketaan lepoasennossa ja jää
## välimuistiin verkkojen mukaan.
const Lukko := preload("res://scripts/lukko.gd")
const PAITA := preload("res://shaders/mpfb_paita.gdshader")
const HOUSUT := preload("res://shaders/mpfb_housut.gdshader")

const WAIST := 0.09
const NB := 48
const DY := 0.012
const KANAVAT := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
const MUOTO := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT)

static var _cache := {}


const KULMIA := 36  # mitattavat suunnat jalan ympäri
const RIVEJA := 6  # lahkeen jatkon vaakarivit
const HELMA_MAA := 0.042  # lahkeen suu takana maasta (m)
const HELMA_YLIN := 0.135  # korkeintaan näin korkealla kengän rinnalla
const VARA := 0.005  # lahkeen ja kengän väli


const EDESSA := 0.022  # kauluksen juuri edessä niskaa alempana (m): paidan reuna on mitattuna 2,1 cm niskan juuren alla
const YLOS_TAKA := 0.030  # pystyosan korkeus niskassa ja edessä (m)
const YLOS_ETU := 0.020
const KAARROKE := 0.0165  # kaarroke ihosta (paita on mitattuna 17 mm irti ihosta)
const RUUTU := 0.03


## Pukee MPFB-hahmon (character.gd): paita ja housut ovat näkyvät verkot tai null, kenka näkyvä kenkä tai null.
static func pue(c: Node3D, paita: MeshInstance3D, housut: MeshInstance3D, kenka: MeshInstance3D, look: Dictionary) -> void:
	var sk: Skeleton3D = c.skeleton
	var kind: String = c._mpfb_kind
	var nainen := kind.begins_with("f_")
	if paita != null:
		shirt(paita, sk, 1.0, housut, 0.20 if nainen else 0.05)
		_paidan_mitat(paita, sk, 7 if nainen else 1)
		_paantie(sk, c.body_mi, kind, paita, Vector2(0.040, 0.016) if nainen else Vector2(0.026, 0.012))
		_lepo(paita)
	if housut != null:
		if kenka != null and String(housut.name).ends_with("Pants_long"):
			_jalat(c, housut, kenka)
		_housut(c, housut, look)


static func _paidan_mitat(mi: MeshInstance3D, sk: Skeleton3D, malli: int) -> void:
	var sm := mi.material_override as ShaderMaterial
	var o := sk.get_bone_global_rest(sk.find_bone("upperarm_l")).origin
	var ab := mi.mesh.get_aabb()
	sm.set_shader_parameter("paita", malli)
	sm.set_shader_parameter("pmitat", Vector4(absf(o.x), o.y, ab.position.y, ab.end.x))
	sm.set_shader_parameter("etu_z", o.z)


## Housut: farkut siniselle kankaalle, muuten suorat. Saumat ja taskut piirtää mpfb_housut.gdshader lepoasennosta.
static func _housut(c: Node3D, mi: MeshInstance3D, look: Dictionary) -> void:
	var body: MeshInstance3D = c.body_mi
	var sk: Skeleton3D = c.skeleton
	var h: Color = look.get("pants", Color(0.2, 0.25, 0.4))
	var farkut := h.h > 0.53 and h.h < 0.7 and h.s > 0.4 and h.v > 0.12
	var siirto := body.transform.affine_inverse() * mi.transform
	var suorat := mi.mesh.has_meta("suu_uv")
	if not mi.mesh.has_meta("keskilinja"):
		var yla := -INF
		var ala := INF
		var haara := INF
		for v in (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			var p := siirto * v
			yla = maxf(yla, p.y)
			ala = minf(ala, p.y)
			if absf(p.x) < 0.008:
				haara = minf(haara, p.y)
		mi.mesh.set_meta("perusmitat", Vector3(yla, haara, ala))
		# Lahkeen keskilinja: z-suunnan puoliväli haaran alla, polvessa ja pohkeessa.
		var ky := (body.transform.affine_inverse() * sk.get_bone_global_rest(sk.find_bone("calf_l")).origin).y
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for v in (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			var p := siirto * v
			for k in 3:
				if absf(p.y - [haara - 0.06, ky, ky - 0.2][k]) < 0.03:
					lo[k] = minf(lo[k], p.z)
					hi[k] = maxf(hi[k], p.z)
		for k in 3:  # lyhyissä housuissa ei ole pohjetta
			if lo[k] == INF:
				lo[k] = lo[maxi(k - 1, 0)]
				hi[k] = hi[maxi(k - 1, 0)]
		mi.mesh.set_meta("keskilinja", (lo + hi) * 0.5)
	var mitat: Vector3 = mi.mesh.get_meta("perusmitat")
	var linja: Vector3 = mi.mesh.get_meta("keskilinja")  # ennen kopiota: verkon metatiedot eivät siirry siihen
	var inv := body.transform.affine_inverse()
	var reisi := inv * sk.get_bone_global_rest(sk.find_bone("thigh_l")).origin
	var polvi := inv * sk.get_bone_global_rest(sk.find_bone("calf_l")).origin
	_lepo_housut(mi, siirto)
	var m := ShaderMaterial.new()
	m.shader = HOUSUT
	m.set_shader_parameter("farkut", farkut)
	m.set_shader_parameter("color", h)
	m.set_shader_parameter("rough", lerpf(0.88, 0.3, clampf(float(look.get("shine", 0.0)), 0.0, 1.0)))
	m.set_shader_parameter("jalka", Vector3(absf(reisi.x), polvi.y, (reisi.z + polvi.z) * 0.5))
	m.set_shader_parameter("keskilinja", linja)
	m.set_shader_parameter("vyotaro_y", mitat.x)
	m.set_shader_parameter("haara_y", mitat.y if mitat.y < INF else reisi.y - 0.08)
	m.set_shader_parameter("suu_uv", 1.0 if suorat else 0.0)
	mi.material_override = m


static func _jalat(c: Node3D, housut: MeshInstance3D, kenka: MeshInstance3D) -> void:
	var avain := "lahje/%s/%s" % [_id(housut.mesh), kenka.name]
	if not Lukko.on(_cache, avain):
		var uusi := _lahkeet(housut.mesh, Jalka.new(c, housut, kenka))
		uusi.set_meta("fit_id", avain)
		uusi.set_meta("suu_uv", true)
		Lukko.aseta(_cache, avain, uusi)
	housut.mesh = Lukko.hae(_cache, avain)


## Lepoasennon paikka CUSTOM0.xyz:hen: Godot taivuttaa verkon ennen varjostinta.
static func _lepo_housut(mi: MeshInstance3D, siirto: Transform3D) -> void:
	var avain := "lepo0/%s" % _id(mi.mesh)
	if not Lukko.on(_cache, avain):
		var src := mi.mesh as ArrayMesh
		var out := ArrayMesh.new()
		for s in src.get_surface_count():
			var arr := src.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var lepo := PackedFloat32Array()
			lepo.resize(vs.size() * 3)
			for k in vs.size():
				var p := siirto * vs[k]
				lepo[k * 3] = p.x
				lepo[k * 3 + 1] = p.y
				lepo[k * 3 + 2] = p.z
			arr[Mesh.ARRAY_CUSTOM0] = lepo
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {},
				(src.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
		out.set_meta("fit_id", avain)
		Lukko.aseta(_cache, avain, out)
	mi.mesh = Lukko.hae(_cache, avain)


## Paidan lepoasento CUSTOM2/3:een, jotta saumat ja laskokset pysyvät kankaassa.
static func _lepo(mi: MeshInstance3D) -> void:
	var avain := "lepo2/%s" % _id(mi.mesh)
	if not Lukko.on(_cache, avain):
		var src := mi.mesh as ArrayMesh
		var out := ArrayMesh.new()
		for s in src.get_surface_count():
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _kanavat(src.surface_get_arrays(s)), [], {}, (src.surface_get_format(s) & KANAVAT) | MUOTO)
		Lukko.aseta(_cache, avain, out)
	mi.mesh = Lukko.hae(_cache, avain)


## Lisää taulukoihin lepoasennon kanavat (verkon pisteet ovat lepoasennossa).
static func _kanavat(arr: Array) -> Array:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var c2 := PackedFloat32Array()
	var c3 := PackedFloat32Array()
	c2.resize(v.size() * 4)
	c3.resize(v.size() * 4)
	for i in v.size():
		for k in 3:
			c2[i * 4 + k] = v[i][k]
			c3[i * 4 + k] = n[i][k]
		c2[i * 4 + 3] = 1.0
		c3[i * 4 + 3] = -1.0
	arr[Mesh.ARRAY_CUSTOM2] = c2
	arr[Mesh.ARRAY_CUSTOM3] = c3
	return arr


## Rungon ihon kuori kaulan juuresta paidan alle: täyttää MPFB-paidan leveän venepääntien, ja varjostin leikkaa siihen
## pyöreän aukon (aukko = etäisyys kaulan juuresta edessä ja takana).
static func _paantie(sk: Skeleton3D, body: MeshInstance3D, kind: String, paita_mi: MeshInstance3D, aukko: Vector2) -> void:
	var avain := "paantie/%s/%s" % [kind, paita_mi.name]
	if not Lukko.on(_cache, avain):
		Lukko.aseta(_cache, avain, _kaarroke(sk, body, paita_mi))
	var d: Dictionary = Lukko.hae(_cache, avain)
	if d.is_empty():
		return
	var paita: ShaderMaterial = paita_mi.material_override
	paita.set_shader_parameter("kaulam", d.kaulam)
	paita.set_shader_parameter("pt", Vector4(aukko.x, aukko.y, 2.0, 0.0))
	var mi := MeshInstance3D.new()
	mi.name = "Kaarroke"
	mi.mesh = d.kaarroke
	mi.skin = body.skin
	mi.transform = body.transform
	mi.material_override = paita.duplicate()
	mi.visibility_range_end = paita_mi.visibility_range_end
	sk.add_child(mi)
	mi.skeleton = mi.get_path_to(sk)
	paita.set_shader_parameter("reuna_alas", 0.004)


static func _kaarroke(sk: Skeleton3D, body: MeshInstance3D, paita_mi: MeshInstance3D) -> Dictionary:
	var ni := sk.find_bone("neck_01")
	if ni < 0 or body == null or body.mesh == null:
		return {}
	var inv := body.transform.affine_inverse()
	var kaula := inv * sk.get_bone_global_rest(ni).origin
	var tm := body.mesh.generate_triangle_mesh()
	var tp := paita_mi.mesh.generate_triangle_mesh()  # paita samassa lepoasennossa ja samalla siirrolla kuin iho
	var arr := body.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var per := bo.size() / v.size()
	var yj := kaula.y - 0.014  # kauluksen juuri niskassa; edessä EDESSA alempana (mitattu: kaulakuoppa 7 cm neck_01:n alla)
	# --- Kaarroke: rungon kolmiot kaulan juuresta paidan pääntien alle.
	var kv := PackedVector3Array()
	var kn := PackedVector3Array()
	var kb := PackedInt32Array()
	var kw := PackedFloat32Array()
	var ki := PackedInt32Array()
	var kc := PackedColorArray()
	var kuv := PackedVector2Array()  # lepoasennon x ja y; UV2 = korkeus taitteesta ja normaalin z. Varjostin leikkaa näistä, ei liikkuvasta asennosta
	var kuv2 := PackedVector2Array()
	var uusi := {}
	var alue := {}  # lähimmän ihopisteen hakuun: ruutu (3 cm) -> pisteet, Vector3i.MAX = kaikki
	alue[Vector3i.MAX] = []
	for i in v.size():
		if absf(v[i].x) < 0.2 and v[i].y > yj - 0.16 and v[i].y < yj + 0.09:
			var ru := Vector3i((v[i] / RUUTU).floor())
			if not alue.has(ru):
				alue[ru] = []
			alue[ru].append(i)
			alue[Vector3i.MAX].append(i)
	var paidasta := {}  # iholta paidan pintaan (m), INF = pääntien aukko
	var kolmiot: Array[PackedInt32Array] = []
	for t in range(0, ix.size(), 3):
		var ok := true
		for k in 3:
			var p := v[ix[t + k]]
			ok = ok and absf(p.x) < 0.15 and p.y > yj - 0.14 and p.y < yj + 0.045
		if not ok:
			continue
		kolmiot.append(PackedInt32Array([ix[t], ix[t + 1], ix[t + 2]]))
		for k in 3:
			var q := ix[t + k]
			if not paidasta.has(q):
				var pe := tp.intersect_ray(v[q] + n[q] * 0.05, -n[q])
				var d: float = INF if pe.is_empty() else (pe.position - v[q]).dot(n[q])
				paidasta[q] = d if d > -0.02 else INF
	# Vain kaulasta alkava aukko täytetään: yksittäinen piste, josta säde menee paidan ohi, tulisi muuten rinnalla läpi.
	var auki := {}
	for q: int in paidasta:
		if v[q].y > yj - EDESSA * smoothstep(-0.05, 0.09, v[q].z):
			auki[q] = true
	var kasvoi := true
	while kasvoi:
		kasvoi = false
		for t in kolmiot:
			if not (auki.has(t[0]) or auki.has(t[1]) or auki.has(t[2])):
				continue
			for q in t:
				if not auki.has(q) and paidasta[q] == INF:
					auki[q] = true
					kasvoi = true
	# Kaarroke jatkuu kolmiorivin verran paidan alle, muuten iho pilkottaa niiden välistä hartialla, kun käsivarsi laskee.
	var reunus := auki.duplicate()
	for t in kolmiot:
		if auki.has(t[0]) or auki.has(t[1]) or auki.has(t[2]):
			for q in t:
				reunus[q] = true
	for t in kolmiot:
		if not (reunus.has(t[0]) or reunus.has(t[1]) or reunus.has(t[2])):
			continue
		var ohi := false  # piste, josta säde menee paidan ohi muualla kuin pääntiellä
		for q in t:
			ohi = ohi or (paidasta[q] == INF and not auki.has(q))
		if ohi:
			continue
		for q in t:
			if not uusi.has(q):
				uusi[q] = kv.size()
				# Kaarroke jatkaa paidan pintaa pääntien yli ja kapenee kaulaa kohti; paidan kohdalla se jää paidan alle.
				var yr := yj - EDESSA * smoothstep(-0.05, 0.09, v[q].z)
				var ulos := lerpf(KAARROKE, 0.002, smoothstep(yr - 0.035, yr + 0.002, v[q].y))
				kv.append(v[q] + n[q] * minf(ulos, paidasta[q] - (0.002 if auki.has(q) else 0.007)))  # paidan alle jäävä rivi syvemmälle
				kc.append(Color.WHITE)
				kn.append(n[q])
				kuv.append(Vector2(v[q].x, v[q].y))
				var ed := 0.5 + 0.5 * cos(atan2(v[q].x, v[q].z - kaula.z))
				kuv2.append(Vector2(v[q].y - (yj - EDESSA * ed + lerpf(YLOS_TAKA, YLOS_ETU, ed) - 0.006), n[q].z))  # yli taitteen = pois
				for b in per:
					kb.append(bo[q * per + b])
					kw.append(we[q * per + b])
			ki.append(uusi[q])
	if kv.is_empty():
		return {}
	# Kaulan rengas: juuren korkeus, keskikohdan z ja säteet sivulle ja eteen (varjostimen kaulam).
	var rs := []
	for su: Vector3 in [Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD]:
		var alku := Vector3(kaula.x, yj - EDESSA * (0.5 + 0.5 * su.z), kaula.z)
		var o := tm.intersect_ray(alku, su)
		rs.append(0.06 if o.is_empty() else clampf((o.position - alku).dot(su), 0.035, 0.085))
	var kaulam := Vector4(yj, kaula.z + (rs[1] - rs[2]) * 0.5, rs[0], (rs[1] + rs[2]) * 0.5)
	return {"kaarroke": _verkko(kv, kn, kc, kb, kw, ki, per, kuv, kuv2), "kaulam": kaulam}


static func _verkko(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, b: PackedInt32Array, w: PackedFloat32Array, i: PackedInt32Array, per: int, uv := PackedVector2Array(), uv2 := PackedVector2Array()) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_BONES] = b
	a[Mesh.ARRAY_WEIGHTS] = w
	a[Mesh.ARRAY_INDEX] = i
	if not uv.is_empty():
		a[Mesh.ARRAY_TEX_UV] = uv
	if not uv2.is_empty():
		a[Mesh.ARRAY_TEX_UV2] = uv2
	_kanavat(a)  # flanellin ruudut lepoasennosta kuten paidassa
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0) | MUOTO)
	return me


## Verkon tunniste välimuistin avaimeen. glb:n verkolla polku (esim. "m_heavy.glb::ArrayMesh_am3lr"): sama verkko
## ladataan uudelleen eri RID:llä, kun yksikään hahmo ei enää pidä alkuperäistä (leivottu kopio korvasi sen), joten
## RID ei kelpaa avaimeksi (V-134). Leivotulla verkolla sen oma avain (meta), muuten RID.
static func _id(m: Mesh) -> String:
	if m.has_meta("fit_id"):
		return str(m.get_meta("fit_id"))
	return m.resource_path if m.resource_path != "" else "rid%d" % m.get_rid().get_id()


## pants_mi = hahmon näkyvät housut (jo korjatut) tai null: helma pysyy niiden ulkopuolella. kavennus >= 0 = väljä paita:
## kangas putoaa rinnalta alas ja kapenee korkeintaan näin jyrkästi (m/m), joten rintalihakset ja napa eivät kuulla läpi.
static func shirt(mi: MeshInstance3D, sk: Skeleton3D, fit: float, pants_mi: MeshInstance3D = null, kavennus := -1.0) -> void:
	if fit <= 0.01 or mi.mesh == null:
		return
	var pm: Mesh = pants_mi.mesh if pants_mi != null else null
	var key := "shirt/%s/%s/%.2f/%.2f" % [_id(mi.mesh), _id(pm) if pm != null else "-", fit, kavennus]
	if not Lukko.on(_cache, key):
		var pel: Vector3 = sk.get_bone_global_rest(sk.find_bone("pelvis")).origin
		var olka := sk.get_bone_global_rest(sk.find_bone("upperarm_l")).origin
		var sx := absf(olka.x)
		var under := PackedVector3Array()
		if pm != null:
			for si in pm.get_surface_count():
				under.append_array(pm.surface_get_arrays(si)[Mesh.ARRAY_VERTEX])
		var uusi := _bake(mi.mesh, func(pos: Array[Vector3]) -> void:
			if kavennus >= 0.0:
				_valjyys(pos, sx, olka.y - 0.11, pel.y + WAIST - 0.1, kavennus)
			_hang_hem(pos, sx, pel.y + WAIST, fit, under))
		Lukko.aseta(_cache, key, _helman_painot(uusi, mi.skin, pel.y + 0.03))
		(Lukko.hae(_cache, key) as Mesh).set_meta("fit_id", key)
	mi.mesh = Lukko.hae(_cache, key)


## Verkon kopio, jonka pisteet op muotoilee. Saumoissa pisteet ovat kahteen kertaan: ne yhdistetään paikan mukaan
## (muuten sauma repeää) ja normaalit lasketaan uudesta pinnasta.
static func _bake(src: Mesh, op: Callable, y_cut := -INF, hold: Mesh = null) -> ArrayMesh:
	# hold = housut, joihin paidan alareuna sidotaan: 7 cm leikkausrajan yläpuolelta paidan pisteet saavat lähimmän
	# housujen pisteen luupainot (sama Skin), joten vyötärö liikkuu housujen mukana eikä paita pullahda ulos istuessa.
	var h_pos := PackedVector3Array()
	var h_bones := PackedInt32Array()
	var h_w := PackedFloat32Array()
	if hold != null:
		for si in hold.get_surface_count():
			var ha := hold.surface_get_arrays(si)
			if ha[Mesh.ARRAY_BONES] == null or (hold as ArrayMesh).surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS:
				continue
			h_pos.append_array(ha[Mesh.ARRAY_VERTEX])
			h_bones.append_array(ha[Mesh.ARRAY_BONES])
			h_w.append_array(ha[Mesh.ARRAY_WEIGHTS])
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var arr := src.surface_get_arrays(si)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx := PackedInt32Array()
		if arr[Mesh.ARRAY_INDEX] != null:
			idx = arr[Mesh.ARRAY_INDEX]
		else:
			idx.resize(verts.size())
			for i in verts.size():
				idx[i] = i
		var uid := PackedInt32Array()
		uid.resize(verts.size())
		var seen := {}
		var pos: Array[Vector3] = []
		var nrm: Array[Vector3] = []
		for i in verts.size():
			var k := Vector3i((verts[i] * 20000.0).round())
			if not seen.has(k):
				seen[k] = pos.size()
				pos.append(verts[i])
				nrm.append(Vector3.ZERO)
			uid[i] = seen[k]
			nrm[uid[i]] += norms[i]
		for u in nrm.size():
			nrm[u] = nrm[u].normalized()
		op.call(pos)
		var nn: Array[Vector3] = []
		nn.resize(pos.size())
		nn.fill(Vector3.ZERO)
		for t in range(0, idx.size(), 3):
			var a := uid[idx[t]]
			var b := uid[idx[t + 1]]
			var c := uid[idx[t + 2]]
			var fn := (pos[b] - pos[a]).cross(pos[c] - pos[a])
			nn[a] += fn; nn[b] += fn; nn[c] += fn
		var agree := 0.0
		for u in pos.size():
			agree += nn[u].normalized().dot(nrm[u])
		var sgn := -1.0 if agree < 0.0 else 1.0
		for i in verts.size():
			verts[i] = pos[uid[i]]
			var n := nn[uid[i]].normalized() * sgn
			norms[i] = n if n.length() > 0.5 else norms[i]
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_TANGENT] = null
		var fmt0: int = (src as ArrayMesh).surface_get_format(si)
		if h_pos.size() > 0 and arr[Mesh.ARRAY_BONES] != null and not (fmt0 & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS):
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			for i in verts.size():
				var t := 1.0 - smoothstep(y_cut + 0.02, y_cut + 0.07, verts[i].y)
				if t <= 0.0:
					continue
				var best := -1
				var bd := INF
				for h in h_pos.size():
					if absf(h_pos[h].y - verts[i].y) > 0.05:
						continue
					var dd := h_pos[h].distance_squared_to(verts[i])
					if dd < bd:
						bd = dd
						best = h
				if best < 0:
					continue
				var mix := {}
				for k in 4:
					mix[bones[i * 4 + k]] = float(mix.get(bones[i * 4 + k], 0.0)) + wts[i * 4 + k] * (1.0 - t)
					mix[h_bones[best * 4 + k]] = float(mix.get(h_bones[best * 4 + k], 0.0)) + h_w[best * 4 + k] * t
				var ks := mix.keys()
				ks.sort_custom(func(a: int, b: int) -> bool: return mix[a] > mix[b])
				var sum := 0.0
				for k in mini(4, ks.size()):
					sum += mix[ks[k]]
				for k in 4:
					bones[i * 4 + k] = ks[k] if k < ks.size() else 0
					wts[i * 4 + k] = mix[ks[k]] / sum if k < ks.size() and sum > 0.0 else 0.0
			arr[Mesh.ARRAY_BONES] = bones
			arr[Mesh.ARRAY_WEIGHTS] = wts
		if y_cut > -INF:  # kolmiot, jotka ovat kokonaan leikkauskorkeuden alla, pois
			var keep := PackedInt32Array()
			for t in range(0, idx.size(), 3):
				if verts[idx[t]].y >= y_cut or verts[idx[t + 1]].y >= y_cut or verts[idx[t + 2]].y >= y_cut:
					keep.append(idx[t]); keep.append(idx[t + 1]); keep.append(idx[t + 2])
			arr[Mesh.ARRAY_INDEX] = keep
		var fmt: int = (src as ArrayMesh).surface_get_format(si)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt & KANAVAT)
		out.surface_set_material(si, src.surface_get_material(si))
	return out


## Suurin säde lokeroittain (rivi = korkeus y0:sta DY:n välein, sarake = kulma pystyakselin (0, zc) ympäri).
static func _grid(pts: Array, zc: float, y0: float, ny: int, x_max: float) -> Array:
	var g: Array = []
	for j in ny:
		var row := []
		row.resize(NB)
		row.fill(0.0)
		g.append(row)
	for p: Vector3 in pts:
		if absf(p.x) > x_max:
			continue
		var j := int(floor((p.y - y0) / DY))
		if j < 0 or j >= ny:
			continue
		var b := int(floor((atan2(p.x, p.z - zc) + PI) / TAU * NB)) % NB
		g[j][b] = maxf(g[j][b], Vector2(p.x, p.z - zc).length())
	return g


## Aukot naapureista ja kehän suuntainen pehmennys, joka vain kasvattaa (kuopat täyttyvät, kohoumat pysyvät).
static func _fill_blur(g: Array, passes: int) -> void:
	for it in 8:
		for j in g.size():
			for b in NB:
				if g[j][b] > 0.0:
					continue
				var sum := 0.0
				var n := 0
				for o: Array in [[0, 1], [0, -1], [1, 0], [-1, 0]]:
					var jj: int = j + o[0]
					if jj < 0 or jj >= g.size():
						continue
					var v: float = g[jj][(b + o[1] + NB) % NB]
					if v > 0.0:
						sum += v
						n += 1
				if n > 0:
					g[j][b] = sum / n
	for j in g.size():
		_blur_row(g[j], passes)


static func _blur_row(row: Array, passes: int) -> void:
	for it in passes:
		var old := row.duplicate()
		for b in NB:
			row[b] = maxf(old[b], (old[(b + NB - 1) % NB] + 2.0 * old[b] + old[(b + 1) % NB]) * 0.25)


static func _sample(g: Array, fj: float, fb: float) -> float:
	var j0 := clampi(int(floor(fj)), 0, g.size() - 1)
	var j1 := mini(j0 + 1, g.size() - 1)
	var tj := clampf(fj - j0, 0.0, 1.0)
	var b0 := int(floor(fb))
	var tb := fb - b0
	b0 = ((b0 % NB) + NB) % NB
	var b1 := (b0 + 1) % NB
	return lerpf(lerpf(g[j0][b0], g[j0][b1], tb), lerpf(g[j1][b0], g[j1][b1], tb), tj)


static func _zc(pts: Array, x_max: float, y_lo: float, y_hi: float) -> float:
	var z := 0.0
	var n := 0
	for p: Vector3 in pts:
		if absf(p.x) < x_max and p.y > y_lo and p.y < y_hi:
			z += p.z
			n += 1
	return z / maxi(n, 1)


## Väljä paita: rinnan kohdalta (y_rinta) alaspäin säde on vähintään ylempien rivien säde - kavennus * matka, ja vaon ja
## kuopat täyttyvät vartalon ympäri. y_ala = rivi, josta alaspäin _hang_hem hoitaa helman.
static func _valjyys(pos: Array[Vector3], sx: float, y_rinta: float, y_ala: float, kavennus: float) -> void:
	var y0 := y_ala - 0.12
	var ny := int(ceil((y_rinta + 0.06 - y0) / DY)) + 1
	var zc := _zc(pos, sx - 0.03, y0, y_rinta)
	var g := _grid(pos, zc, y0, ny, sx - 0.01)
	_fill_blur(g, 6)
	for j in range(ny - 2, -1, -1):
		for b in NB:
			g[j][b] = maxf(g[j][b], g[j + 1][b] - kavennus * DY)
	for kierros in 6:  # taitteet pois pystysuunnassa, vain kasvattaen
		var ennen := g.duplicate(true)
		for j in range(1, ny - 1):
			for b in NB:
				g[j][b] = maxf(ennen[j][b], (ennen[j - 1][b] + ennen[j][b] * 2.0 + ennen[j + 1][b]) * 0.25)
	for u in pos.size():
		var p := pos[u]
		var k := smoothstep(y_rinta + 0.05, y_rinta - 0.04, p.y) * (1.0 - smoothstep(sx - 0.05, sx + 0.0, absf(p.x)))
		if k <= 0.0 or p.y < y0:
			continue
		var d := Vector2(p.x, p.z - zc)
		var r := d.length()
		if r < 0.01:
			continue
		var r2 := maxf(r, lerpf(r, _sample(g, (p.y - y0) / DY - 0.5, (atan2(p.x, p.z - zc) + PI) / TAU * NB - 0.5), k))
		pos[u] = Vector3(d.x / r * r2, p.y, zc + d.y / r * r2)


## Helman luupainot: reisien osuus vaihtuu vasemmasta oikeaan liukuen. Vartalon painoissa raja on keskellä jyrkkä, joten
## askeleessa helman keskelle repesi porras.
static func _helman_painot(m: ArrayMesh, skin: Skin, y_yla: float) -> ArrayMesh:
	var vas := -1
	var oik := -1
	if skin != null:
		for i in skin.get_bind_count():
			var nm := String(skin.get_bind_name(i))
			vas = i if nm == "thigh_l" else vas
			oik = i if nm == "thigh_r" else oik
	if vas < 0 or oik < 0:
		return m
	var out := ArrayMesh.new()
	for si in m.get_surface_count():
		var arr := m.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var no: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var per := bo.size() / maxi(v.size(), 1)
		for i in v.size():
			# Pakaravaon seinämät on vedetty suoraksi, ja niiden kapeista kolmioista lasketut normaalit osoittavat minne sattuu.
			var kn := smoothstep(0.05, 0.03, absf(v[i].x)) * smoothstep(y_yla + 0.10, y_yla + 0.05, v[i].y)
			if kn > 0.0:
				no[i] = no[i].lerp(Vector3(v[i].x * 3.0, 0.0, 1.0 if v[i].z > 0.0 else -1.0).normalized(), kn).normalized()
			var t := smoothstep(y_yla + 0.04, y_yla - 0.04, v[i].y)
			if t <= 0.0:
				continue
			var ev := -1
			var eo := -1
			var pienin := 0
			for e in per:
				var w := we[i * per + e]
				if w > 0.0 and bo[i * per + e] == vas:
					ev = e
				elif w > 0.0 and bo[i * per + e] == oik:
					eo = e
				if w < we[i * per + pienin]:
					pienin = e
			if ev < 0 and eo < 0:
				continue
			var summa := (we[i * per + ev] if ev >= 0 else 0.0) + (we[i * per + eo] if eo >= 0 else 0.0)
			if ev < 0:
				ev = pienin
				bo[i * per + ev] = vas
				we[i * per + ev] = 0.0
			elif eo < 0:
				eo = pienin
				bo[i * per + eo] = oik
				we[i * per + eo] = 0.0
			var osa := smoothstep(-0.10, 0.10, v[i].x)
			we[i * per + ev] = lerpf(we[i * per + ev], summa * osa, t)
			we[i * per + eo] = lerpf(we[i * per + eo], summa * (1.0 - osa), t)
			var kaikki := 0.0
			for e in per:
				kaikki += we[i * per + e]
			for e in per:
				we[i * per + e] /= maxf(kaikki, 0.0001)
		arr[Mesh.ARRAY_NORMAL] = no
		arr[Mesh.ARRAY_BONES] = bo
		arr[Mesh.ARRAY_WEIGHTS] = we
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, m.surface_get_format(si) & KANAVAT)
		out.surface_set_material(si, m.surface_get_material(si))
	return out


## Paidan helma: y_top = vyötärön korkeus, sen yläpuolella paita ei muutu. under = housujen pisteet (voi olla tyhjä).
static func _hang_hem(pos: Array[Vector3], sx: float, y_top: float, fit: float, under: PackedVector3Array) -> void:
	var y_hi := y_top + 0.36
	var zc := _zc(pos, sx - 0.03, y_top - 0.2, y_hi)
	var y_min := INF
	for p: Vector3 in pos:
		y_min = minf(y_min, p.y)
	var ny := int(ceil((y_hi - y_min) / DY)) + 1
	var g := _grid(pos, zc, y_min, ny, sx - 0.01)
	_fill_blur(g, 2)
	# Roikkuminen: vyötäröltä alaspäin säde on vähintään ylemmän rivin säde.
	var jt := clampi(int((y_top - y_min) / DY), 0, ny - 1)
	for j in range(jt - 1, -1, -1):
		for b in NB:
			g[j][b] = maxf(g[j][b], g[j + 1][b])
	# Housut jäävät helman alle: säde vähintään housujen säde + 13 mm.
	if under.size() > 0:
		var gu := _grid(Array(under), zc, y_min, ny, 1.0)
		for j in jt + 1:
			for b in NB:
				g[j][b] = maxf(g[j][b], gu[j][b] + 0.013)
	for j in jt:
		_blur_row(g[j], 4)  # pakaravako ja haarat umpeen: helma on sileä kehä
	for u in pos.size():
		var p := pos[u]
		var wt := 1.0 - smoothstep(sx - 0.04, sx + 0.01, absf(p.x))  # vartalon paino (hihassa 0)
		var k := smoothstep(y_top, y_top - 0.07, p.y)
		if wt * k <= 0.0:
			continue
		var d := Vector2(p.x, p.z - zc)
		var r := d.length()
		if r < 0.01:
			continue
		var h := _sample(g, (p.y - y_min) / DY - 0.5, (atan2(p.x, p.z - zc) + PI) / TAU * NB - 0.5) + 0.004
		var r2 := maxf(r, lerpf(r, h, fit * wt * k))
		pos[u] = Vector3(d.x / r * r2, p.y, zc + d.y / r * r2)


## Vasemman jalan mitat: keskiviiva (x, z) korkeuden mukaan, lahkeen säde suunnittain ja kengän säteet korkeuksittain.
class Jalka:
	const Y0 := 0.01
	const DY := 0.01
	const NY := 24
	var polvi := 0.5
	var nilkka := 0.07
	var maa := 0.0  # kengän pohjan alin kohta
	var c_ala := Vector2.ZERO  # nilkan keskikohta 10 cm:n korkeudella
	var c_yla := Vector2.ZERO  # pohkeen keskikohta
	var y_yla := 0.4
	var putki := PackedFloat32Array()  # suoran lahkeen säde suunnittain
	var saari_p := PackedVector3Array()  # housujen (tai paljaan säären) pisteet polven alla
	var kenka: Array[PackedFloat32Array] = []  # kengän säde: rivi = Y0 + DY * i
	var lahde: Lahde  # kengän pisteet ja painot
	var saari := 0  # säären sidontaluu

	func _init(c: Node3D, housut: MeshInstance3D, kenka_mi: MeshInstance3D) -> void:
		var sk: Skeleton3D = c.skeleton
		var inv: Transform3D = (c.body_mi as MeshInstance3D).transform.affine_inverse()
		polvi = (inv * sk.get_bone_global_rest(sk.find_bone("calf_l")).origin).y
		nilkka = (inv * sk.get_bone_global_rest(sk.find_bone("foot_l")).origin).y
		lahde = Lahde.new(kenka_mi, c.body_mi)
		var kp := PackedVector3Array()
		maa = INF
		for p: Vector3 in lahde.v:
			maa = minf(maa, p.y)
			if p.x > 0.0:
				kp.append(p)
		# Pohje housujen (tai paljaan säären) pinnasta, särmät tihennettyinä: verkon rivit ovat 4–5 cm:n välein.
		var pohje := _pisteet(housut if housut != null else c.body_mi, inv, polvi - 0.24, polvi + 0.02)
		saari_p = pohje
		y_yla = polvi - 0.12
		c_yla = _keski(pohje, y_yla, 0.03)
		c_ala = _keski(kp, 0.10, 0.012)
		if not c_ala.is_finite():  # sandaali: kengässä ei ole pintaa nilkan korkeudella, joten mitataan paljas nilkka
			c_ala = _keski(_pisteet(c.body_mi, inv, 0.085, 0.115), 0.10, 0.015)
		if not c_ala.is_finite():
			var luu: Vector3 = inv * sk.get_bone_global_rest(sk.find_bone("foot_l")).origin
			c_ala = Vector2(luu.x, luu.z)
		putki.resize(KULMIA)
		for i in 7:
			var y := polvi - 0.02 - i * 0.03
			var r := _sateet(pohje, y, 0.012)
			for k in KULMIA:
				putki[k] = maxf(putki[k], r[k])
		for kierros in 3:
			putki = _pehmenna(putki)
		for i in NY:
			kenka.append(_sateet(kp, Y0 + DY * i, 0.0085))
		for b in (c.body_mi as MeshInstance3D).skin.get_bind_count():
			var nimi := String((c.body_mi as MeshInstance3D).skin.get_bind_name(b))
			if nimi == "calf_l" or (nimi == "" and (c.body_mi as MeshInstance3D).skin.get_bind_bone(b) == sk.find_bone("calf_l")):
				saari = b

	func keski(y: float) -> Vector2:
		return c_ala.lerp(c_yla, clampf((y - 0.10) / (y_yla - 0.10), 0.0, 1.0))

	static func _pisteet(mi: MeshInstance3D, inv: Transform3D, y0: float, y1: float) -> PackedVector3Array:
		var a := mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var siirto := inv * mi.transform
		var out := PackedVector3Array()
		for t in range(0, ix.size(), 3):
			for e in 3:
				var p := siirto * v[ix[t + e]]
				var q := siirto * v[ix[t + (e + 1) % 3]]
				if p.x < 0.0 or q.x < 0.0 or maxf(p.y, q.y) < y0 or minf(p.y, q.y) > y1:
					continue
				for k in 5:
					out.append(p.lerp(q, k / 5.0))
		return out

	func _keski(pts: PackedVector3Array, y: float, puoli: float) -> Vector2:
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for p in pts:
			if absf(p.y - y) < puoli:
				lo = lo.min(Vector2(p.x, p.z))
				hi = hi.max(Vector2(p.x, p.z))
		return (lo + hi) * 0.5

	## Kuperan verhon säteet korkeudella y (0 = ei pisteitä).
	func _sateet(pts: PackedVector3Array, y: float, puoli: float) -> PackedFloat32Array:
		var taso := PackedVector2Array()
		for p in pts:
			if absf(p.y - y) < puoli:
				taso.append(Vector2(p.x, p.z))
		if taso.size() < 3:
			var nolla := PackedFloat32Array()
			nolla.resize(KULMIA)
			return nolla
		return Jalka._kupera(taso, keski(y))

	## Pehmennys, joka vain kasvattaa.
	static func _pehmenna(a: PackedFloat32Array) -> PackedFloat32Array:
		var out := a.duplicate()
		var n := a.size()
		for k in n:
			out[k] = maxf(a[k], (a[(k + n - 1) % n] + 2.0 * a[k] + a[(k + 1) % n]) * 0.25)
		return out

	static func nayte(a: PackedFloat32Array, th: float) -> float:
		var u := fposmod(th, TAU) / TAU * a.size()
		var i := int(u) % a.size()
		return lerpf(a[i], a[(i + 1) % a.size()], u - floorf(u))

	func kengan_sade(th: float, y: float) -> float:
		var u := clampf((y - Y0) / DY, 0.0, NY - 1.001)
		return lerpf(nayte(kenka[int(u)], th), nayte(kenka[int(u) + 1], th), u - floorf(u))

	## Kuperan verhon säde keskipisteestä suuntaan (sin a, cos a) = (x, z).
	static func _kupera(pts: PackedVector2Array, keski_p: Vector2) -> PackedFloat32Array:
		var hull := Geometry2D.convex_hull(pts)
		var out := PackedFloat32Array()
		for k in KULMIA:
			var d := Vector2(sin(TAU * k / KULMIA), cos(TAU * k / KULMIA))
			var r := 0.0
			for i in hull.size() - 1:
				var o: Variant = Geometry2D.segment_intersects_segment(keski_p, keski_p + d * 0.6, hull[i], hull[i + 1])
				if o != null:
					r = maxf(r, ((o as Vector2) - keski_p).length())
			out.append(r)
		return out


## Verkon pisteet rungon verkon avaruudessa ja niiden painot (nelikko [luu, paino, ...]).
class Lahde:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	var bi := PackedInt32Array()
	var bw := PackedFloat32Array()
	var per := 4
	var ehdokkaat := PackedInt32Array()

	func _init(mi: MeshInstance3D, runko: MeshInstance3D) -> void:
		var a := mi.mesh.surface_get_arrays(0)
		var siirto := runko.transform.affine_inverse() * mi.transform
		for p in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			v.append(siirto * p)
		idx = a[Mesh.ARRAY_INDEX]
		bi = a[Mesh.ARRAY_BONES]
		bw = a[Mesh.ARRAY_WEIGHTS]
		per = bi.size() / v.size()

	## Pisteet laatikossa: paino() hakee lähimmät vain näistä (koko rungon läpikäynti jokaiselle pisteelle kestäisi satoja ms).
	func rajaa(alue: AABB) -> void:
		ehdokkaat.clear()
		for i in v.size():
			if alue.has_point(v[i]):
				ehdokkaat.append(i)

	## Lähimpien n pisteen painojen keskiarvo (etäisyydellä painotettu), enintään neljä luuta.
	func paino(p: Vector3, n := 4) -> Array:
		var lah: Array = []
		for i in ehdokkaat:
			var d := p.distance_squared_to(v[i])
			if lah.size() < n or d < float(lah[-1][0]):
				lah.append([d, i])
				lah.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
				if lah.size() > n:
					lah.pop_back()
		var s := {}
		for l: Array in lah:
			var w := 1.0 / (sqrt(float(l[0])) + 0.004)
			for j in per:
				var pw := bw[int(l[1]) * per + j]
				if pw > 0.0:
					s[bi[int(l[1]) * per + j]] = float(s.get(bi[int(l[1]) * per + j], 0.0)) + pw * w
		return _tiivis(s)

	static func _tiivis(s: Dictionary) -> Array:
		var pr: Array = []
		for b in s:
			pr.append([s[b], b])
		pr.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		pr = pr.slice(0, 4)
		var yht := 0.0
		for q: Array in pr:
			yht += float(q[0])
		var out: Array = []
		for q: Array in pr:
			out.append_array([q[1], float(q[0]) / maxf(yht, 0.0001)])
		return out

	## Leikkaus vaakatasolla korkeudella y: leikkauspisteet (x, z). sivu = vain tämän puolen kolmiot.
	func leikkaus(y: float, sivu := 0.0) -> PackedVector2Array:
		var out := PackedVector2Array()
		for t in range(0, idx.size(), 3):
			var a := v[idx[t]]
			if sivu != 0.0 and a.x * sivu < 0.0:
				continue
			var b := v[idx[t + 1]]
			var c := v[idx[t + 2]]
			if maxf(a.y, maxf(b.y, c.y)) < y or minf(a.y, minf(b.y, c.y)) > y:
				continue
			for e: Array in [[a, b], [b, c], [c, a]]:
				var p: Vector3 = e[0]
				var q: Vector3 = e[1]
				if (p.y < y) != (q.y < y):
					var r := p.lerp(q, (y - p.y) / (q.y - p.y))
					out.append(Vector2(r.x, r.z))
		return out

	## Säteen ensimmäinen osuma ulkoa päin (suurin matka alusta): [paikka, normaali] tai tyhjä.
	func osuma(alku: Vector3, suunta: Vector3, kolmiot: PackedInt32Array) -> Array:
		var paras := -INF
		var out: Array = []
		for t in kolmiot:
			var a := v[idx[t]]
			var b := v[idx[t + 1]]
			var c := v[idx[t + 2]]
			var o: Variant = Geometry3D.ray_intersects_triangle(alku, suunta, a, b, c)
			if o != null and ((o as Vector3) - alku).dot(suunta) > paras:
				paras = ((o as Vector3) - alku).dot(suunta)
				var n := (b - a).cross(c - a).normalized()
				out = [o, n if n.dot(suunta) > 0.0 else -n]
		return out

	## Jättää vain ne erilliset kappaleet, joiden ylin piste on yli rajan (yli = true) tai enintään sen verran (kengän terä ja sukka).
	func kappaleet(raja: float, yli: bool) -> void:
		var isa := {}
		for p in v:
			var a := p.snapped(Vector3.ONE * 0.0001)
			isa[a] = a
		var juuri := func(a: Vector3) -> Vector3:
			while isa[a] != a:
				isa[a] = isa[isa[a]]
				a = isa[a]
			return a
		for t in range(0, idx.size(), 3):
			var a: Vector3 = juuri.call(v[idx[t]].snapped(Vector3.ONE * 0.0001))
			for e: int in [1, 2]:
				isa[juuri.call(v[idx[t + e]].snapped(Vector3.ONE * 0.0001))] = a
				a = juuri.call(a)
		var ylin := {}
		for p in v:
			var j: Vector3 = juuri.call(p.snapped(Vector3.ONE * 0.0001))
			ylin[j] = maxf(ylin.get(j, -INF), p.y)
		var jaa := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			if (float(ylin[juuri.call(v[idx[t]].snapped(Vector3.ONE * 0.0001))]) > raja) == yli:
				jaa.append_array([idx[t], idx[t + 1], idx[t + 2]])
		idx = jaa

	## Lähin kohta pinnalla: [paikka, kolmion normaali ulospäin (suunnan puolelle), kolmio].
	func lahin(p: Vector3, suunta: Vector3, kolmiot: PackedInt32Array) -> Array:
		var pie := INF
		var out: Array = []
		for t in kolmiot:
			var a := v[idx[t]]
			if p.distance_squared_to(a) > 0.0016:
				continue
			var b := v[idx[t + 1]]
			var c := v[idx[t + 2]]
			var n := (b - a).cross(c - a).normalized()
			var l := p - n * (p - a).dot(n)
			var q := Geometry3D.get_triangle_barycentric_coords(l, a, b, c)
			if minf(q.x, minf(q.y, q.z)) < 0.0:
				var r := INF
				var k := l
				for e: Array in [[a, b], [b, c], [c, a]]:
					var s := Geometry3D.get_closest_point_to_segment(l, e[0], e[1])
					if s.distance_squared_to(l) < r:
						r = s.distance_squared_to(l)
						k = s
				l = k
			if p.distance_squared_to(l) < pie:
				pie = p.distance_squared_to(l)
				out = [l, n if n.dot(suunta) > 0.0 else -n, t]
		return out

	## Luupainot pinnan kohdassa (kolmion kulmista) sanakirjana.
	func pinnan_paino(p: Vector3, t: int) -> Dictionary:
		var q := Geometry3D.get_triangle_barycentric_coords(p, v[idx[t]], v[idx[t + 1]], v[idx[t + 2]])
		var d := {}
		for e in 3:
			for j in per:
				var w := bw[idx[t + e] * per + j] * clampf(q[e], 0.0, 1.0)
				if w > 0.0:
					d[bi[idx[t + e] * per + j]] = float(d.get(bi[idx[t + e] * per + j], 0.0)) + w
		return d

	## Siirtää kolmioiden pisteet asentoon m (sidontaluu -> matriisi).
	func asentoon(kolmiot: PackedInt32Array, m: Array[Transform3D]) -> void:
		var tehty := {}
		for t in kolmiot:
			for e in 3:
				var i := idx[t + e]
				if tehty.has(i):
					continue
				tehty[i] = true
				var s := Vector3.ZERO
				for j in per:
					if bw[i * per + j] > 0.0:
						s += (m[bi[i * per + j]] * v[i]) * bw[i * per + j]
				v[i] = s

	func kolmiot(alue: AABB) -> PackedInt32Array:
		var out := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			if alue.has_point(v[idx[t]]) or alue.has_point(v[idx[t + 1]]) or alue.has_point(v[idx[t + 2]]):
				out.append(t)
		return out


## Suorat lahkeet: polven alapuolen pisteet putken säteelle ja lahkeen suusta uudet rivit kengän päälle.
static func _lahkeet(src: ArrayMesh, j: Jalka) -> ArrayMesh:
	var arr := src.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var per := bo.size() / v.size()
	# Lahkeen suun korkeus suunnittain: kengän pinnan yläpuolella siellä, missä kenkä on putkea leveämpi (rinta edessä).
	var helma := PackedFloat32Array()
	for k in KULMIA:
		var th := TAU * k / KULMIA
		var h := j.maa + HELMA_MAA
		for i in range(Jalka.NY - 1, -1, -1):
			if j.kenka[i][k] > j.putki[k] - VARA:
				h = maxf(h, Jalka.Y0 + Jalka.DY * (i + 1.0))
				break
		helma.append(minf(h, HELMA_YLIN))
	# Suu on yksi pehmeä kaari: takana matala, edessä juuri niin korkealla, että se mahtuu kengän rinnan yli.
	var nousu := 0.0
	for k in KULMIA:
		var paino := pow(0.5 + 0.5 * cos(TAU * k / KULMIA), 1.5)
		if paino > 0.35:
			nousu = maxf(nousu, (helma[k] - j.maa - HELMA_MAA) / paino)
	for k in KULMIA:
		helma[k] = j.maa + HELMA_MAA + minf(nousu, HELMA_YLIN - HELMA_MAA) * pow(0.5 + 0.5 * cos(TAU * k / KULMIA), 1.5)
	var uv2 := PackedVector2Array()  # etäisyys lahkeen suusta (m): päärme ja laskokset seuraavat vinoa suuta
	for i in v.size():
		var p := v[i]
		var t := smoothstep(j.polvi + 0.13, j.polvi - 0.05, p.y)
		if t <= 0.0:
			uv2.append(Vector2(1.0, 0.0))
			continue
		var s := signf(p.x)
		var ke := j.keski(p.y)
		var d := Vector2(p.x * s, p.z) - ke
		uv2.append(Vector2(p.y - Jalka.nayte(helma, atan2(d.x, d.y)), 0.0))
		var r := d.length()
		var uusi := maxf(r, lerpf(r, Jalka.nayte(j.putki, atan2(d.x, d.y)), t))
		d *= uusi / maxf(r, 0.001)
		v[i] = Vector3((ke.x + d.x) * s, p.y, ke.y + d.y)
	# Lahkeen suun reuna: särmät, jotka kuuluvat vain yhteen kolmioon (samassa paikassa olevat pisteet yhdistettynä).
	var id := {}
	var uid := PackedInt32Array()
	var eka := PackedInt32Array()
	for i in v.size():
		var a := Vector3i((v[i] * 20000.0).round())
		if not id.has(a):
			id[a] = eka.size()
			eka.append(i)
		uid.append(id[a])
	var sarmat := {}
	for t in range(0, ix.size(), 3):
		for e in 3:
			var a := uid[ix[t + e]]
			var b := uid[ix[t + (e + 1) % 3]]
			if v[eka[a]].y > 0.3 or v[eka[b]].y > 0.3:
				continue
			var takaisin := Vector2i(b, a)
			if sarmat.has(takaisin):
				sarmat.erase(takaisin)
			else:
				sarmat[Vector2i(a, b)] = [ix[t + e], ix[t + (e + 1) % 3]]
	# UV jatkuu alaspäin samalla tiheydellä (sotilaiden maastokuvio lasketaan UV:stä).
	var tiheys := Vector2.ZERO
	var kpl := 0
	for t in range(0, ix.size(), 3):
		for e in 3:
			var a := ix[t + e]
			var b := ix[t + (e + 1) % 3]
			if v[a].y < 0.4 and v[a].y - v[b].y > 0.02:
				tiheys += (uv[b] - uv[a]) / (v[a].y - v[b].y)
				kpl += 1
	tiheys /= maxi(kpl, 1)
	var laatikko := AABB(Vector3(0.0, 0.03, -0.25), Vector3(0.3, 0.2, 0.5))
	j.lahde.rajaa(laatikko)
	var pari := _parit(j.lahde, src)
	var rivit := {}  # reunan piste -> uusien rivien pisteet
	for sarma: Vector2i in sarmat:
		for u: int in [sarma.x, sarma.y]:
			if rivit.has(u):
				continue
			var i := eka[u]
			var p := v[i]
			var s := signf(p.x)
			var ke := j.keski(p.y)
			var d := Vector2(p.x * s, p.z) - ke
			var th := atan2(d.x, d.y)
			var r0 := d.length()
			var suu := Jalka.nayte(helma, th)
			var etu := 0.5 + 0.5 * cos(th)
			var rivi := PackedInt32Array()
			for k in RIVEJA + 3:
				var t := minf(float(k) / RIVEJA, 1.0)
				var y := lerpf(p.y, suu, t)
				var r := lerpf(r0, maxf(Jalka.nayte(j.putki, th), j.kengan_sade(th, y) + VARA), smoothstep(0.0, 0.35, t))
				if k > RIVEJA:  # taite sisään: lahkeella on paksuus ja nurja puoli
					r -= 0.0035
					y += 0.03 * (k - RIVEJA - 1)
				var kk := j.keski(y)
				var q := Vector2(kk.x + sin(th) * r, kk.y + cos(th) * r)
				rivi.append(v.size())
				v.append(Vector3(q.x * s, y, q.y))
				n.append(Vector3(sin(th) * s, 0.0, cos(th)))
				uv.append(uv[i] + tiheys * (p.y - y))
				uv2.append(Vector2(maxf(y - suu, 0.0), 0.0))
				# Suu seuraa kenkää (rinta työntää lahjetta ylös, kanta taakse), ylempänä sääri vie.
				var osuus := smoothstep(p.y - 0.02, 0.085, y) * lerpf(0.72, 0.9, etu)
				var summa := {}
				for e in per:
					if we[i * per + e] > 0.0:
						summa[bo[i * per + e]] = float(summa.get(bo[i * per + e], 0.0)) + we[i * per + e] * (1.0 - osuus)
				if osuus > 0.0:
					var kw: Array = j.lahde.paino(Vector3(q.x, y, q.y), 5)
					for e in range(0, kw.size(), 2):
						var luu: int = int(kw[e]) if s > 0.0 else int(pari.get(int(kw[e]), kw[e]))
						summa[luu] = float(summa.get(luu, 0.0)) + float(kw[e + 1]) * osuus
				var w: Array = Lahde._tiivis(summa)
				for e in per:
					bo.append(int(w[e * 2]) if e * 2 < w.size() else 0)
					we.append(float(w[e * 2 + 1]) if e * 2 < w.size() else 0.0)
			rivit[u] = rivi
	for sarma: Vector2i in sarmat:
		var a: PackedInt32Array = rivit[sarma.x]
		var b: PackedInt32Array = rivit[sarma.y]
		for k in a.size() - 1:
			ix.append_array([b[k], a[k], a[k + 1], b[k], a[k + 1], b[k + 1]])
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_BONES] = bo
	arr[Mesh.ARRAY_WEIGHTS] = we
	arr[Mesh.ARRAY_INDEX] = ix
	arr[Mesh.ARRAY_TANGENT] = null
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, src.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	m.surface_set_material(0, src.surface_get_material(0))
	return _bake(m, func(_pos: Array[Vector3]) -> void: pass)  # normaalit pinnasta


## Vasemman puolen sidontaluu -> oikean puolen (kenkäverkon pisteparit peilaamalla).
static func _parit(k: RefCounted, _src: Mesh) -> Dictionary:
	var oikea := {}
	for i in k.v.size():
		if k.v[i].x < 0.0:
			oikea[Vector3i((Vector3(-k.v[i].x, k.v[i].y, k.v[i].z) * 500.0).round())] = i
	var aanet := {}
	for i in k.v.size():
		if k.v[i].x <= 0.0:
			continue
		var o: int = oikea.get(Vector3i((k.v[i] * 500.0).round()), -1)
		if o < 0:
			continue
		var a: int = _paaluu(k, i)
		var b: int = _paaluu(k, o)
		if not aanet.has(a):
			aanet[a] = {}
		aanet[a][b] = int(aanet[a].get(b, 0)) + 1
	var out := {}
	for a: int in aanet:
		var paras := -1
		for b: int in aanet[a]:
			if paras < 0 or aanet[a][b] > aanet[a][paras]:
				paras = b
		out[a] = paras
	return out


static func _paaluu(k: RefCounted, i: int) -> int:
	var b := 0
	for e: int in k.per:
		if k.bw[i * k.per + e] > k.bw[i * k.per + b]:
			b = e
	return k.bi[i * k.per + b]
