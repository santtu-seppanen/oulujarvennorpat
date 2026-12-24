extends RefCounted
## MPFB/MakeHuman-hahmot (tools/blender/luo_hahmot.py): ruumiintyypin valinta, luuston siistiminen ja Quaterniuksen
## UAL-animaatioiden sovitus MPFB-luurankoon. Luuranko on leivottu T-asentoon kuten Quaterniuksen, joten animaatio
## siirtyy maailmankierron muutoksena lepoasennosta (global delta), ja luuakselien erot (roll) sulavat siihen.
const Lukko := preload("res://scripts/lukko.gd")

const DIR := "res://assets/characters/mpfb/"
const ANIM_FILE := "res://assets/characters/UAL1_Standard.glb"
const KINDS := ["m_norm", "m_heavy", "m_slim", "m_old", "f_norm", "f_slim", "f_heavy", "f_old", "f_bust", "f_strippari",
	"f_sinikka"]
const TEX := DIR + "tex/"
## Runkojen pituudet (m, luo_hahmot.py:n loki); look.height skaalaa niistä.
const HEIGHT := {"m_norm": 1.793, "m_heavy": 1.781, "m_slim": 1.736, "m_old": 1.724, "f_norm": 1.603, "f_slim": 1.557, "f_heavy": 1.603, "f_old": 1.567, "f_bust": 1.604, "f_strippari": 1.648,
	"f_sinikka": 1.557}
## Jalkapohjan nosto (m, mallin mittakaava) animaatioryhmittäin, mitattu `mpfb_hahmot.tscn maa` (alin jalan/kengän piste y = 0:n alla).
## Avain on animaation nimen alku, "" = muut jaloilla tehtävät. Istuessa, ajaessa ja uidessa ei nostoa (sovitus kontaktilla).
const SOLE := {
	"m_norm": {"": 0.034, "Walk": 0.043, "Jog": 0.037, "Sprint": 0.012, "Crouch": 0.009},
	"m_heavy": {"": 0.033, "Walk": 0.041, "Jog": 0.035, "Sprint": 0.010, "Crouch": 0.010},
	"m_slim": {"": 0.032, "Walk": 0.040, "Jog": 0.036, "Sprint": 0.012, "Crouch": 0.008},
	"m_old": {"": 0.030, "Walk": 0.035, "Jog": 0.025, "Sprint": 0.002, "Crouch": 0.011},
	"f_norm": {"": 0.022, "Walk": 0.033, "Jog": 0.025, "Sprint": 0.004, "Crouch": 0.004},
	"f_slim": {"": 0.020, "Walk": 0.032, "Jog": 0.024, "Sprint": 0.004, "Crouch": 0.004},
	"f_heavy": {"": 0.021, "Walk": 0.033, "Jog": 0.024, "Sprint": 0.003, "Crouch": 0.004},
	"f_bust": {"": 0.022, "Walk": 0.033, "Jog": 0.025, "Sprint": 0.004, "Crouch": 0.004},  # mitattu 2026-12-20: sama kuin f_norm
	"f_strippari": {"": 0.018, "Walk": 0.023, "Jog": 0.017, "Sprint": -0.002, "Crouch": 0.003},  # mitattu 2026-12-22 (malli B, veisto)
	"f_old": {"": 0.020, "Walk": 0.030, "Jog": 0.022, "Sprint": 0.001, "Crouch": 0.004},
	"f_sinikka": {"": 0.020, "Walk": 0.032, "Jog": 0.024, "Sprint": 0.004, "Crouch": 0.004},  # f_slim isommilla rinnoilla: jalat samat
}
## look.hair (Quaternius-nimi) -> MPFB-hiusverkko (glb:n verkon nimi). "" = kalju.
const HAIR := {
	"Hair_SimpleParted": "short02", "Hair_Buzzed": "short03", "Hair_BuzzedFemale": "short04", "Hair_Long": "long01",
	"Hair_Buns": "bob02", "long": "long01", "short": "short02", "parted": "short02", "bob": "bob02", "ponytail": "ponytail01",
}
## look.shoe -> MPFB-kenkä (1..6). MakeHumanin kengät ovat kaikki umpikenkiä (01/04 nauhakenkä, 03 juhlakenkä, 02/05/06
## lenkkareita), joten sandaali on lenkkari, kunnes sille tehdään oma malli (V-232).
const SHOE := {"lenkkari": 5, "saapas": 1, "tyokenka": 1, "kavelykenka": 1, "kuukenka": 5, "kumisaapas": 1, "sandaali": 5}
## Kengän alimman kohdan nousu lenkkariin (shoes05) nähden, jolla SOLE on mitattu (m, mallin mittakaava): malli lasketaan
## sen verran (character.gd _shoe_lift). shoes01: kengat.tscn --e3 19.12. oikea jalka 13,4–14,2 mm lattiasta, lenkkari 0,3–0,5 mm.
const SHOE_DROP := {1: 0.013}
## Runkoon ja päähän kiinnitettyjen asusteiden luut: paikka on absoluuttinen Quaterniuksen mukaan (attach_shift).
const CORE_BONES := ["Head", "neck_01", "spine_03", "spine_02", "spine_01", "pelvis"]
const LEAF_FINGERS := ["thumb", "index", "middle", "ring", "pinky"]

static var _libs := {}  # tyyppi -> AnimationLibrary
## tyyppi -> PackedScene. Pidetään muistissa: muuten glb luetaan levyltä jokaiselle hahmolle (6 ms/hahmo, kun mikään
## ei pidä kohtausta ladattuna; muistista 0,1 ms). Kymmenen tyyppiä.
static var _scenes := {}
static var _src_lib: AnimationLibrary
static var _src_rest := {}  # luu -> [parent-nimi, rest-kierto paikallinen, rest-paikka]
static var _src_order: Array = []
static var _src_origin := {}  # luu -> rest-origo mallin avaruudessa


## Ruumiintyyppi: sukupuoli + vartalo (belly, bulk) ja ikä.
static func kind_for(look: Dictionary) -> String:
	if look.has("mpfb_kind"):
		return String(look.mpfb_kind)
	var sex := "f" if look.get("model", "male") == "female" else "m"
	var belly := float(look.get("belly", 0.0))
	var bulk := float(look.get("bulk", 0.0))
	var shape := "norm"
	if bool(look.get("old", false)) or look.has("perm_col"):
		shape = "old"
	elif belly >= 0.55 or bulk >= 0.45:
		shape = "heavy"
	elif belly <= 0.05 and bulk <= -0.2:
		shape = "slim"
	elif sex == "f" and bulk >= 0.3:
		shape = "heavy"
	return "%s_%s" % [sex, shape]


## Runko, joka on käytettävissä: selaimessa lisäpaketin runkoa (lisapaketti.gd) korvaa ennen latausta porukan runko.
static func available(kind: String) -> String:
	if Lukko.on(_scenes, kind) or ResourceLoader.exists(DIR + kind + ".glb"):
		return kind
	push_warning("MPFB-runko %s puuttuu (lisäpaketti lataamatta), käytetään m_norm" % kind)
	return "m_norm"


static func instantiate(kind: String) -> Node3D:
	var ps: PackedScene = Lukko.hae(_scenes, kind)
	if ps == null:
		ps = load(DIR + kind + ".glb")
		Lukko.aseta(_scenes, kind, ps)
	var s: Node3D = ps.instantiate()
	var sk: Skeleton3D = s.find_children("*", "Skeleton3D")[0]
	_fix_skeleton(sk)
	# MPFB-runko on origoon nähden eri syvyydessä kuin Quaterniuksen (lantio 6 cm edessä): siirretään luusto (ja sen verkot)
	# niin, että lantio on Quaterniuksen paikalla. Hahmon pyörähdys, istuinpaikat ja jalan asettelu pysyvät samoina.
	_load_source()
	var pel := sk.get_bone_global_rest(sk.find_bone("pelvis")).origin
	sk.position = Vector3(0.0, 0.0, (_src_origin["pelvis"] as Vector3).z - pel.z)
	return s


static var _lisa := {}  # tyyppi -> {verkon nimi: [Mesh, Skin, Transform3D]} tiedostosta <tyyppi>_lisa.glb


## Miehen sukuelimet löysinä ja roikkuvina: MakeHumanin apuverkossa on kaksi osaa, penis (edessä, +Z, tyvi verkon
## ylimpänä) ja kivespussi (takana, sauma peniksen tyven alapintaan). Kumpikin sidotaan omaan luuketjuunsa (GEN_CHAINS:
## nimi, luita, taivutusjäykkyys tyvestä kärkeen; ensimmäinen luu lantion lapsi osan tyvessä, ketju lepoasennossa osan
## akselin suuntaan), ja character.gd _drape_genitals simuloi ketjut joka ruudussa painovoimalla ja hitaudella:
## seistessä roikkuvat ja heilahtavat liikkeessä, istuessa laskeutuvat istuimelle ja asettuvat sen pinnalle eteen.
## Kiinnityskohdat (peniksen tyven rengas ja peniksen ja pussin sauma) saavat GEN_ATTACH:n säteellä lähimmän rungon
## pisteen painot (lantio ja reidet, _body_skin_near), joten rengas liikkuu rungon ihon mukana eikä sauma repeä. Aiemmin kärki seurasi reisiä lineaarisella painotuksella, jolloin istuessa verkko litistyi lauteen
## pintaan haaran ihon alle ja penis näytti menevän lauteen läpi (19.12.).
const GEN_BONE := "genitals_"
const GEN_CHAINS := [["p", 4, [0.14, 0.06, 0.04, 0.03]], ["s", 3, [0.1, 0.05, 0.03]]]
const GEN_ATTACH := 0.016
const GEN_SIZE := [1.5, 1.15]  # penis ja pussi suuremmiksi tyvestä (MakeHumanin apuverkko oli pieni, 19.12.)


static func _uf(par: Array, x: int) -> int:
	while par[x] != x:
		par[x] = par[par[x]]
		x = par[x]
	return x


## Rungon (Body) pisteet laatikon box sisällä painoineen: {"v": pisteet, "b": [[luun nimi, paino]...], "bind": nimi ->
## sidonta}, sukuelinten kiinnityksen painoiksi (_genitals_drape). Tyhjä, jos runkoa ei löydy.
static func _body_skin_near(kind: String, box: AABB) -> Dictionary:
	var ps: PackedScene = Lukko.hae(_scenes, kind)
	if ps == null:
		ps = load(DIR + kind + ".glb")
		Lukko.aseta(_scenes, kind, ps)
	if ps == null:
		return {}
	var s: Node = ps.instantiate()
	var out := {}
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if String(m.name).trim_prefix("Human_") != "Body" or m.skin == null or m.mesh == null:
			continue
		var sk := m.get_node_or_null(m.skeleton) as Skeleton3D
		var names := []
		var bind := {}
		for b in m.skin.get_bind_count():
			var bn := String(m.skin.get_bind_name(b))
			if bn == "" and sk != null and m.skin.get_bind_bone(b) >= 0:
				bn = sk.get_bone_name(m.skin.get_bind_bone(b))
			bn = "root" if bn == "Root" else "Head" if bn == "head" else bn
			names.append(bn)
			bind[bn] = m.skin.get_bind_pose(b)
		var vs := PackedVector3Array()
		var ws := []
		for si in m.mesh.get_surface_count():
			var a: Array = m.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bi: PackedInt32Array = a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES] != null else PackedInt32Array()
			var bw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS] if a[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
			if v.is_empty() or bi.size() % v.size() != 0:
				continue
			var per := bi.size() / v.size()
			for i in v.size():
				var q := m.transform * v[i]
				if not box.has_point(q):
					continue
				var e := []
				for k in per:
					if bw[i * per + k] > 0.0:
						e.append([names[bi[i * per + k]], bw[i * per + k]])
				vs.append(q)
				ws.append(e)
		out = {"v": vs, "b": ws, "bind": bind}
		break
	s.free()
	return out


static func _genitals_drape(mesh: Mesh, skin: Skin, body := {}) -> Mesh:
	var bi := {}
	for b in skin.get_bind_count():
		bi[String(skin.get_bind_name(b))] = b
	if not bi.has("pelvis") or mesh.get_surface_count() == 0:
		return mesh
	var a0: Array = mesh.surface_get_arrays(0)
	var v0: PackedVector3Array = (a0[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var a0v: PackedVector3Array = a0[Mesh.ARRAY_VERTEX]  # alkuperäiset (ennen kokoa) rungon lähimpiä pisteitä varten
	var ix: PackedInt32Array = a0[Mesh.ARRAY_INDEX]
	if ix.is_empty() or mesh.get_surface_count() != 1:
		return mesh
	# Osat kolmioiden yhtenäisyydestä (UV-saumat jakavat osan puolikkaisiin); osan keskikohdan z:n mukaan penis tai pussi.
	var par := []
	par.resize(v0.size())
	for i in v0.size():
		par[i] = i
	for i in range(0, ix.size(), 3):
		for k in [1, 2]:
			var ra := _uf(par, ix[i])
			var rb := _uf(par, ix[i + k])
			if ra != rb:
				par[ra] = rb
	var zs := {}
	for i in v0.size():
		var r := _uf(par, i)
		var e: Vector2 = zs.get(r, Vector2.ZERO)
		zs[r] = e + Vector2(v0[i].z, 1.0)
	var zmid := 0.0
	for r in zs:
		zmid += (zs[r] as Vector2).x / (zs[r] as Vector2).y / zs.size()
	var grp := PackedInt32Array()  # 0 penis, 1 pussi
	grp.resize(v0.size())
	for i in v0.size():
		var e: Vector2 = zs[_uf(par, i)]
		grp[i] = 0 if e.x / e.y > zmid else 1
	var top := -INF
	var bot := INF
	for p in v0:
		top = maxf(top, p.y)
		bot = minf(bot, p.y)
	# Kiinnityskohdat: tyven rengas (verkon ylin reuna) ja eri osien yhteiset pisteet (sauma).
	var att := PackedVector3Array()
	var seam := PackedVector3Array()
	for i in v0.size():
		if top - v0[i].y < (top - bot) * 0.06:
			att.append(v0[i])
		for j in range(i + 1, v0.size()):
			if grp[i] != grp[j] and v0[i].distance_squared_to(v0[j]) < 1e-10:
				att.append(v0[i])
				seam.append(v0[i])
	var datt := PackedFloat32Array()  # etäisyys lähimpään kiinnityskohtaan
	datt.resize(v0.size())
	for i in v0.size():
		datt[i] = INF
		for q in att:
			datt[i] = minf(datt[i], v0[i].distance_to(q))
	var bind_pel: Transform3D = skin.get_bind_pose(bi.pelvis)
	var chains := []
	var cw := []  # osa -> [ketjun luiden sidontaindeksit, tyvi, suunta, nivelväli, luita]
	for g in GEN_CHAINS.size():
		var nm: String = GEN_CHAINS[g][0]
		var n: int = GEN_CHAINS[g][1]
		var root := Vector3.ZERO
		var nr := 0
		var gtop := -INF
		var gbot := INF
		for i in v0.size():
			if grp[i] == g:
				gtop = maxf(gtop, v0[i].y)
				gbot = minf(gbot, v0[i].y)
		var src: PackedVector3Array = seam if g == 1 and not seam.is_empty() else PackedVector3Array()
		if src.is_empty():
			for i in v0.size():
				if grp[i] == g and gtop - v0[i].y < (gtop - gbot) * 0.08:
					src.append(v0[i])
		for p in src:
			root += p
			nr += 1
		root /= maxf(nr, 1)
		# Koko: osa skaalataan tyvestä; kiinnityskohdat (rengas, sauma) pysyvät, väli liukuu GEN_ATTACH * 2:n matkalla.
		for i in v0.size():
			if grp[i] == g:
				v0[i] = root + (v0[i] - root) * lerpf(1.0, GEN_SIZE[g], smoothstep(0.0, GEN_ATTACH * 2.0, datt[i]))
				gbot = minf(gbot, v0[i].y)
		var tip := Vector3.ZERO
		var nt := 0
		for i in v0.size():
			if grp[i] == g and v0[i].y - gbot < (gtop - gbot) * 0.15:
				tip += v0[i]
				nt += 1
		tip /= maxf(nt, 1)
		var dir := (tip - root).normalized()
		var length := 0.0
		for i in v0.size():
			if grp[i] == g:
				length = maxf(length, (v0[i] - root).dot(dir))
		var seg := maxf(length, 0.01) / n
		var rad := PackedFloat32Array()
		rad.resize(n + 1)
		for i in v0.size():
			if grp[i] == g and datt[i] > GEN_ATTACH * 0.5:  # vain liikkuvat pisteet (kiinnityskohdan lähellä lantiossa)
				var d := v0[i] - root
				var s := clampi(roundi(d.dot(dir) / seg), 0, n)
				rad[s] = maxf(rad[s], (d - dir * d.dot(dir)).length())
		var names := []
		var idx := PackedInt32Array()
		for k in n:
			var bn := GEN_BONE + nm + str(k)
			if not bi.has(bn):
				skin.add_named_bind(bn, Transform3D(Basis(), -(bind_pel * (root + dir * seg * k))) * bind_pel)
				bi[bn] = skin.get_bind_count() - 1
			names.append(bn)
			idx.append(bi[bn])
		cw.append([idx, root, dir, seg, n])
		chains.append({"names": names, "rad": rad, "seg": seg, "stiff": GEN_CHAINS[g][2],
			"dir": (bind_pel.basis * dir).normalized(), "front": (bind_pel.basis * Vector3(0, 0, 1)).normalized()})
	var out := ArrayMesh.new()
	var a: Array = a0
	a[Mesh.ARRAY_VERTEX] = v0
	var bones: PackedInt32Array = (a[Mesh.ARRAY_BONES] as PackedInt32Array).duplicate()
	var w: PackedFloat32Array = (a[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).duplicate()
	var ob: PackedInt32Array = a[Mesh.ARRAY_BONES]  # alkuperäiset painot (jos rungon pisteitä ei ole)
	var ow: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / maxi(v0.size(), 1)
	var bv: PackedVector3Array = body.get("v", PackedVector3Array())
	var bbind: Dictionary = body.get("bind", {})
	for i in v0.size():
		var c: Array = cw[grp[i]]
		var d := v0[i] - (c[1] as Vector3)
		var s := clampf(d.dot(c[2]) / float(c[3]), 0.0, float(c[4]))  # 0 tyvi, luita = kärki
		# Kiinnitys (kiinnityskohdan lähellä ja tyven yläpuolinen hattu) alkuperäisillä painoilla, jotta rengas ja sauma
		# liikkuvat rungon ihon mukana (lantio ja reidet) eikä rako aukea; muu osa ketjun luissa.
		var wp := 1.0 - smoothstep(0.0, GEN_ATTACH, datt[i])
		var ch := {}
		var hr := maxf(0.0, 1.0 - absf(s + 0.5))
		for k in int(c[4]):
			var wk := maxf(0.0, 1.0 - absf(s - (k + 0.5)))
			if wk > 0.0:
				ch[(c[0] as PackedInt32Array)[k]] = wk
		var sum := hr
		for b in ch:
			sum += ch[b]
		var body_w := wp + (1.0 - wp) * hr / sum  # rungon painojen osuus
		var ws := {}
		for b in ch:
			ws[b] = ch[b] / sum * (1.0 - wp)
		var near := -1  # lähin rungon piste lepoasennossa: sen painot, jotta liitos liikkuu rungon ihon mukana
		if body_w > 0.0 and not bv.is_empty():
			var bd := INF
			for j in bv.size():
				var dd := a0v[i].distance_squared_to(bv[j])
				if dd < bd:
					bd = dd
					near = j
		if near >= 0:
			for e: Array in (body.b as Array)[near]:
				var bn: String = e[0]
				if not bi.has(bn):
					skin.add_named_bind(bn, bbind.get(bn, Transform3D()))
					bi[bn] = skin.get_bind_count() - 1
				ws[bi[bn]] = float(ws.get(bi[bn], 0.0)) + float(e[1]) * body_w
		else:
			for j in per:
				if ow[i * per + j] > 0.0:
					ws[ob[i * per + j]] = float(ws.get(ob[i * per + j], 0.0)) + ow[i * per + j] * body_w
		var keys := ws.keys()
		keys.sort_custom(func(x, y) -> bool: return ws[x] > ws[y])
		keys = keys.slice(0, per)
		var tot := 0.0
		for b in keys:
			tot += ws[b]
		for j in per:
			bones[i * per + j] = bi.pelvis
			w[i * per + j] = 0.0
		for j in keys.size():
			bones[i * per + j] = keys[j]
			w[i * per + j] = ws[keys[j]] / tot
	a[Mesh.ARRAY_BONES] = bones
	a[Mesh.ARRAY_WEIGHTS] = w
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mesh.surface_get_format(0) & ~Mesh.ARRAY_FORMAT_VERTEX & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	out.surface_set_material(0, mesh.surface_get_material(0))
	out.set_meta("gen_chains", chains)
	return out


## Sukuelinten luuketju luurankoon (names, ensimmäinen lantion lapsi), jos skinissä on sille sidonnat (_genitals_drape).
## Nivel k lantion avaruudessa J_k = lantion sidonta * luun k sidonta^-1 (siirto); luun lepo vanhemman suhteen
## J_k - J_(k-1), kannat identiteettejä. Palauttaa luiden indeksit (tyhjä, jos ketjua ei ole).
static func add_genital_chain(sk: Skeleton3D, skin: Skin, names: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var ip := sk.find_bone("pelvis")
	if ip < 0 or skin == null:
		return out
	var binds := {}
	for b in skin.get_bind_count():
		binds[String(skin.get_bind_name(b))] = skin.get_bind_pose(b)
	if not binds.has("pelvis"):
		return out
	var prev := Vector3.ZERO
	var parent := ip
	for nm: String in names:
		if not binds.has(nm):
			return PackedInt32Array()
		var j: Vector3 = ((binds.pelvis as Transform3D) * (binds[nm] as Transform3D).affine_inverse()).origin
		var i := sk.find_bone(nm)
		if i < 0:
			sk.add_bone(nm)
			i = sk.find_bone(nm)
			sk.set_bone_parent(i, parent)
			sk.set_bone_rest(i, Transform3D(Basis(), j - prev))
			sk.reset_bone_pose(i)
		out.append(i)
		prev = j
		parent = i
	return out


## Lisäosien glb: importattuna (editori, vienti) tai, jos importtia ei ole (suoraan ajettu peli pullin jälkeen ennen
## `godot --import`), luetaan glb itse GLTFDocumentilla. Ennen tätä hahmot jäivät ilman paljaita jalkateriä ja
## sukuelimiä, ja load antoi null (instantiate-virhe).
static func _lisa_scene(path: String) -> Node:
	if ResourceLoader.exists(path):
		var ps := load(path) as PackedScene
		if ps != null:
			return ps.instantiate()
	var abs := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(abs):
		return null
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(abs, st) != OK:
		return null
	return doc.generate_scene(st)


## Paljaan vartalon lisäosat (tools/blender/luo_hahmot.py --lisat): "Feet" (paljaat jalkaterät, rungon kengän alta
## poistetut pinnat, sauma pisteestä pisteeseen) ja miehillä "Genitals" (MakeHumanin perusverkon apugeometria, CC0).
## Sama luuranko kuin tyypin glb:ssä; skinin sidonnat luiden nimillä (root, Head kuten _fix_skeleton). Tyhjä, jos tiedostoa
## ei ole.
static func extras(kind: String) -> Dictionary:
	if Lukko.on(_lisa, kind):
		return Lukko.hae(_lisa, kind)
	var out := {}
	var path := DIR + kind + "_lisa.glb"
	var s: Node = _lisa_scene(path)
	if s != null:
		for mi in s.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var skin: Skin = m.skin.duplicate() if m.skin != null else null
			if skin != null:
				var sk := m.get_node_or_null(m.skeleton) as Skeleton3D
				for b in skin.get_bind_count():
					var bn := String(skin.get_bind_name(b))
					if bn == "" and sk != null and skin.get_bind_bone(b) >= 0:
						bn = sk.get_bone_name(skin.get_bind_bone(b))  # GLTFDocumentin skin sitoo luun numerolla, ei nimellä
					skin.set_bind_name(b, "root" if bn == "Root" else "Head" if bn == "head" else bn)
			var mesh: Mesh = m.mesh
			if String(m.name) == "Genitals" and kind.begins_with("m_") and skin != null:
				mesh = _genitals_drape(mesh, skin, _body_skin_near(kind, mesh.get_aabb().grow(0.05)))
			out[String(m.name)] = [mesh, skin, m.transform]
		s.free()
	Lukko.aseta(_lisa, kind, out)
	return out


## Karvoituksen maski ihon UV-avaruudessa (miehillä alla luetellut alueet, naisilla vain häpykarvat; b ja a = naisen häpy) (shaders/mpfb_skin.gdshader): r = karvojen tiheys, g = kiharuus. Lasketaan
## lepoasennon pisteistä (pituus normitetaan 1,79 m:iin, +Z = etupuoli) ja pisteen pääluusta, ja rasteroidaan
## kolmioittain (MakeHumanin UV on yksikäsitteinen, ei peilattu). Kerran tyyppiä kohden.
static var _hair := {}
static var _tone := {}


## Jalkaterien sävykorjaus UV-avaruudessa (kerroin, valkoinen = ei muutosta; shaders/mpfb_skin.gdshader tone_fix):
## MakeHumanin ihotekstuurissa jalkaterät ovat säärtä vaaleammat ja punertavammat (miehillä n. 10 %, naisilla 5 %), joten
## paljas jalkaterä erottui nilkasta. Kerroin pisteittäin = nilkan ja säären keskisävy / pisteen ympäristön sävy, 75 %
## voimalla; se liukuu nilkan saumasta (1, ei muutosta) 5 cm alemmas täyteen. Jalkapohjassa puolet (luonnostaan vaaleampi).
static func foot_tone(kind: String, mi: MeshInstance3D) -> ImageTexture:
	if Lukko.on(_tone, kind):
		return Lukko.hae(_tone, kind)
	var valmis := cached_texture(kind, "jalat")
	if valmis != null:
		Lukko.aseta(_tone, kind, valmis)
		return valmis
	var ex := extras(kind)
	if not ex.has("Feet"):
		Lukko.aseta(_tone, kind, null)
		return null
	var skin := (texture_for("Body", kind) as Texture2D).get_image()
	if skin.is_compressed():
		skin.decompress()
	var sw := skin.get_width()
	var sh := skin.get_height()
	var to_body := mi.transform.affine_inverse() * (ex["Feet"][2] as Transform3D)
	var fa: Array = (ex["Feet"][0] as Mesh).surface_get_arrays(0)
	var fv: PackedVector3Array = fa[Mesh.ARRAY_VERTEX]
	var fn: PackedVector3Array = fa[Mesh.ARRAY_NORMAL]
	var fuv: PackedVector2Array = fa[Mesh.ARRAY_TEX_UV]
	var fidx: PackedInt32Array = fa[Mesh.ARRAY_INDEX]
	var seam := -INF
	for v in fv:
		seam = maxf(seam, (to_body * v).y)
	# Pisteen ympäristön sävy (5 x 5 tekseliä): kerroin lasketaan pisteittäin, jolloin myös punertavat varpaat
	# tasoittuvat, mutta pienet yksityiskohdat (kynnet, rypyt) jäävät, koska kerroin vaihtelee vain pisteiden välillä.
	var local := PackedVector3Array()
	local.resize(fv.size())
	for i in fv.size():
		var cx := clampi(int(fuv[i].x * sw), 2, sw - 3)
		var cy := clampi(int(fuv[i].y * sh), 2, sh - 3)
		var acc := Vector3.ZERO
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var c := skin.get_pixel(cx + dx, cy + dy)
				acc += Vector3(c.r, c.g, c.b)
		local[i] = acc / 25.0
	var ba: Array = mi.mesh.surface_get_arrays(0)
	var bv: PackedVector3Array = ba[Mesh.ARRAY_VERTEX]
	var buv: PackedVector2Array = ba[Mesh.ARRAY_TEX_UV]
	var sum_leg := Vector3.ZERO
	var n_leg := 0
	for i in bv.size():
		if bv[i].y > seam - 0.005 and bv[i].y < seam + 0.1:
			var c := skin.get_pixel(clampi(int(buv[i].x * sw), 0, sw - 1), clampi(int(buv[i].y * sh), 0, sh - 1))
			sum_leg += Vector3(c.r, c.g, c.b)
			n_leg += 1
	if n_leg == 0:
		Lukko.aseta(_tone, kind, null)
		return null
	var leg := sum_leg / n_leg
	var fac := PackedVector3Array()
	fac.resize(fv.size())
	for i in fv.size():
		var y := (to_body * fv[i]).y
		var w := 0.75 * smoothstep(seam, seam - 0.05, y) * lerpf(0.5, 1.0, smoothstep(-0.8, -0.3, fn[i].y))
		var l := local[i]
		var r := Vector3(leg.x / maxf(l.x, 0.05), leg.y / maxf(l.y, 0.05), leg.z / maxf(l.z, 0.05)).clamp(Vector3.ONE * 0.7, Vector3.ONE * 1.3)
		fac[i] = Vector3.ONE.lerp(r, w)
	var size := 512
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	for t in range(0, fidx.size(), 3):
		var i0 := fidx[t]
		var i1 := fidx[t + 1]
		var i2 := fidx[t + 2]
		var p0 := fuv[i0] * size
		var p1 := fuv[i1] * size
		var p2 := fuv[i2] * size
		var area := (p1 - p0).cross(p2 - p0)
		if absf(area) < 1e-6:
			continue
		var x0 := maxi(int(floor(minf(p0.x, minf(p1.x, p2.x)))) - 1, 0)
		var x1 := mini(int(ceil(maxf(p0.x, maxf(p1.x, p2.x)))) + 1, size - 1)
		var y0 := maxi(int(floor(minf(p0.y, minf(p1.y, p2.y)))) - 1, 0)
		var y1 := mini(int(ceil(maxf(p0.y, maxf(p1.y, p2.y)))) + 1, size - 1)
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var q := Vector2(x + 0.5, y + 0.5)
				var b0 := (p1 - q).cross(p2 - q) / area
				var b1 := (p2 - q).cross(p0 - q) / area
				var b2 := 1.0 - b0 - b1
				if b0 < -0.05 or b1 < -0.05 or b2 < -0.05:
					continue
				var f := fac[i0] * b0 + fac[i1] * b1 + fac[i2] * b2
				img.set_pixel(x, y, Color(f.x, f.y, f.z))
	var tex := ImageTexture.create_from_image(img)
	store_texture(kind, "jalat", tex)
	Lukko.aseta(_tone, kind, tex)
	return tex


const VULVA_W := 0.052  # häpyn b-kanavan x-alue (m): b = 0,5 + x / VULVA_W (shaders/mpfb_skin.gdshader)


static func hair_mask(kind: String, mi: MeshInstance3D) -> ImageTexture:
	if Lukko.on(_hair, kind):
		return Lukko.hae(_hair, kind)
	var valmis := cached_texture(kind, "karvat")
	if valmis != null:
		Lukko.aseta(_hair, kind, valmis)
		return valmis
	var a: Array = mi.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var bi: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var bw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bi.size() / maxi(vs.size(), 1)
	var bname := {}
	if mi.skin != null:
		for b in mi.skin.get_bind_count():
			bname[b] = String(mi.skin.get_bind_name(b))
	# Paikat maamerkeistä (rungon verkon avaruus, metrit): rungosta puuttuvat jalkaterät, joten pituutta ei voi normittaa
	# rungon korkeudesta (se alkaa nilkasta ja siirsi kaiken ylös).
	var lm := hair_landmarks(kind, mi)
	var root: float = lm.root  # sukuelinten tyvi (häpyluun alareuna)
	var navel: float = lm.navel
	var nip: float = lm.nipple
	var female := kind.begins_with("f_")  # naisilla vain häpykarvat
	var dens := PackedColorArray()
	dens.resize(vs.size())
	for i in vs.size():
		var p := vs[i]
		var n := ns[i]
		var best := 0
		for j in per:
			if bw[i * per + j] > bw[i * per + best]:
				best = j
		var bn: String = bname.get(bi[i * per + best], "")
		var ax := absf(p.x)
		var front := smoothstep(-0.1, 0.35, n.z)
		var d := 0.0
		var curl := 0.0
		# Häpykarvat: tyven ympäriltä n. 7 cm ylöspäin, leveimmillään yläreunassa; ylähelma kaartuu keskeltä hieman
		# ylös (vanaa kohti). Tyven alla karvoja kivespussin juurella ja nivusissa (kapenee).
		var r := p.y - root
		var w := (0.025 if female else 0.03) + clampf(r + 0.02, 0.0, 0.09) * (0.5 if female else 0.55)
		var top := 0.065 + 0.012 * smoothstep(0.05, 0.0, ax)
		var pub := smoothstep(w + 0.015, w - 0.015, ax) * smoothstep(-0.035, -0.015, r) * smoothstep(top + 0.012, top - 0.008, r)
		if pub > 0.0 and (bn.begins_with("pelvis") or bn.begins_with("thigh") or bn.begins_with("spine_01")):
			# Tyven alla myös alaspäin osoittavilla pinnoilla (kivespussin juuri, nivuset), mutta vain haaran etupuolella:
			# muuten karvat jatkuisivat pakaroiden alaosaan.
			d = maxf(d, pub * maxf(front, smoothstep(0.0, -0.02, r) * smoothstep(lm.crotch_z - 0.02, lm.crotch_z, p.z)))
			curl = maxf(curl, pub)
		if female:
			# Häpyn muoto tulee Genitals-osan verkosta (luo_hahmot.py make_vulva). Maski antaa vain halkion varjon:
			# b = 0,5 + x / 5,2 cm (etumerkillinen ja lineaarinen, joten suodatus ei pyöristä keskiviivaa) ja a = verho
			# osan rajauslaatikossa. Sama maski on myös osalla (sama UV).
			var gb: AABB = lm.genitals
			var env := 0.0
			if gb.size != Vector3.ZERO and gb.grow(0.004).has_point(p):
				env = smoothstep(0.045, 0.03, ax)
			dens[i] = Color(d, curl, 0.5 + clampf(p.x / VULVA_W, -0.5, 0.5), env)
			continue
		# Ohut vana navan alta häpykarvoihin ja harva rintakarvoitus rintalastalla nännien tasolla ja vähän yläpuolella.
		d = maxf(d, 0.45 * front * smoothstep(0.016, 0.006, ax) * smoothstep(root + 0.05, root + 0.07, p.y)
			* smoothstep(navel - 0.005, navel - 0.025, p.y))
		d = maxf(d, front * smoothstep(0.1, 0.04, ax) * smoothstep(nip - 0.05, nip - 0.02, p.y) * smoothstep(nip + 0.12, nip + 0.07, p.y)
			* lerpf(0.18, 0.4, smoothstep(0.05, 0.0, ax)))
		# Sääret ja kyynärvarret: hienot, harvat karvat (pohkeen takana vähemmän); reisissä hyvin harvaa.
		if bn.begins_with("calf"):
			d = maxf(d, lerpf(0.18, 0.32, smoothstep(-0.6, 0.2, n.z)))
		elif bn.begins_with("lowerarm"):
			d = maxf(d, 0.22)
		elif bn.begins_with("thigh"):
			d = maxf(d, 0.07 * smoothstep(root - 0.35, root - 0.25, p.y) * smoothstep(root - 0.04, root - 0.12, p.y))
		dens[i] = Color(d, curl, 0.5, 0.0)
	# Miesten paljaat jalkaterät (Feet-lisäosa, sama UV): pääreiden karvoitus jatkuu nilkan yli ja jalkapöydällä on harvaa
	# karvaa (pohjassa ei). Muuten karvaton jalkaterä erottuu sääriä vaaleampana.
	var ex := extras(kind)
	if not female and ex.has("Feet"):
		var to_body := mi.transform.affine_inverse() * (ex["Feet"][2] as Transform3D)
		var fa: Array = (ex["Feet"][0] as Mesh).surface_get_arrays(0)
		var fv: PackedVector3Array = fa[Mesh.ARRAY_VERTEX]
		var fn: PackedVector3Array = fa[Mesh.ARRAY_NORMAL]
		var seam := -INF
		for v in fv:
			seam = maxf(seam, (to_body * v).y)
		var off := uvs.size()
		uvs.append_array(fa[Mesh.ARRAY_TEX_UV])
		dens.resize(off + fv.size())
		for i in fv.size():
			var y := (to_body * fv[i]).y
			var ny := (to_body.basis * fn[i]).normalized().y
			var d := 0.2 * smoothstep(seam - 0.05, seam, y) * smoothstep(-0.6, -0.2, ny)
			d = maxf(d, 0.13 * smoothstep(0.1, 0.5, ny) * smoothstep(0.025, 0.06, y))
			dens[off + i] = Color(d, 0.0, 0.5, 0.0)
		for k in (fa[Mesh.ARRAY_INDEX] as PackedInt32Array):
			idx.append(off + k)
	var size := 512
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for t in range(0, idx.size(), 3):
		var i0 := idx[t]
		var i1 := idx[t + 1]
		var i2 := idx[t + 2]
		var s0: Color = dens[i0] + dens[i1] + dens[i2]
		if s0.r + s0.a <= 0.0:
			continue
		var p0 := uvs[i0] * size
		var p1 := uvs[i1] * size
		var p2 := uvs[i2] * size
		var area := (p1 - p0).cross(p2 - p0)
		if absf(area) < 1e-6:
			continue
		var x0 := maxi(int(floor(minf(p0.x, minf(p1.x, p2.x)))) - 1, 0)
		var x1 := mini(int(ceil(maxf(p0.x, maxf(p1.x, p2.x)))) + 1, size - 1)
		var y0 := maxi(int(floor(minf(p0.y, minf(p1.y, p2.y)))) - 1, 0)
		var y1 := mini(int(ceil(maxf(p0.y, maxf(p1.y, p2.y)))) + 1, size - 1)
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var q := Vector2(x + 0.5, y + 0.5)
				var b0 := (p1 - q).cross(p2 - q) / area
				var b1 := (p2 - q).cross(p0 - q) / area
				var b2 := 1.0 - b0 - b1
				if b0 < -0.08 or b1 < -0.08 or b2 < -0.08:  # pieni ylitys reunoille: ei saumaa kolmioiden väliin
					continue
				var c: Color = dens[i0] * b0 + dens[i1] * b1 + dens[i2] * b2
				var old := img.get_pixel(x, y)
				# b ja a kolmiosta, jonka verho on suurempi (b on etumerkillinen: maksimi ei käy)
				var va := c.a > old.a
				img.set_pixel(x, y, Color(maxf(old.r, c.r), maxf(old.g, c.g), c.b if va else old.b, c.a if va else old.a))
	var tex := ImageTexture.create_from_image(img)
	store_texture(kind, "karvat", tex)
	Lukko.aseta(_hair, kind, tex)
	return tex


## Karvoituksen maamerkit rungon verkon avaruudessa (y metreinä, lattia 0): root = sukuelinten yläreuna (tyvi), navel =
## napa, nipple = nännien korkeus (etupinnan huippu |x| 7–13 cm). Ilman lisäosia tyvi arvioidaan pituudesta.
const CROTCH_TO_ROOT := 0.045  # haarasta sukuelinten tyveen (miehillä 0,040–0,054, karvamitta.gd); naisten tyvi tästä


static func hair_landmarks(kind: String, mi: MeshInstance3D) -> Dictionary:
	var arr: Array = mi.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var root := NAN
	var gen_box := AABB()
	var ex := extras(kind)
	if ex.has("Genitals"):
		var to_body := mi.transform.affine_inverse() * (ex["Genitals"][2] as Transform3D)
		var gv: PackedVector3Array = (ex["Genitals"][0] as Mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		gen_box = AABB(to_body * gv[0], Vector3.ZERO)
		for v in gv:
			gen_box = gen_box.expand(to_body * v)
		if not kind.begins_with("f_"):
			root = gen_box.end.y  # naisilla häpyosan yläreuna on halkion pää, ei karvoituksen tyvi
	# Haara: keskiviivan alin rungon piste (jalkojen välissä ei ole pisteitä keskiviivalla). Normaali ei saa osoittaa
	# sivulle: lihavilla reisien sisäpinnat painuvat keskiviivalle.
	var crotch := INF
	var crotch_z := 0.0
	for i in vs.size():
		var v := vs[i]
		if absf(v.x) < 0.006 and absf(ns[i].x) < 0.5 and v.y > float(HEIGHT.get(kind, 1.79)) * 0.35 and v.y < crotch:
			crotch = v.y
			crotch_z = v.z
	if is_nan(root):
		root = crotch + CROTCH_TO_ROOT
	# Napa mittasuhteesta (häpyluu n. 0,51 ja napa n. 0,60 pituudesta): verkon muodosta navan kuoppa ei erotu
	# luotettavasti (syvyys alle 1 mm, mahakkailla ei lainkaan).
	var navel := root + 0.17 * float(HEIGHT.get(kind, 1.79)) / 1.79
	var nip := root + 0.42
	var peak := -INF
	for v in vs:
		if absf(v.x) > 0.07 and absf(v.x) < 0.13 and v.z > 0.0 and v.y > root + 0.3 and v.y < root + 0.55 and v.z > peak:
			peak = v.z
			nip = v.y
	return {"root": root, "navel": navel, "nipple": nip, "crotch": crotch, "crotch_z": crotch_z, "genitals": gen_box}


## Luunimet kuten Quaterniuksella (root, Head) ja lehtiluut (ball_leaf, sormien 04_leaf) kosketuslaskentaa varten.
static func _fix_skeleton(sk: Skeleton3D) -> void:
	for pair in [["Root", "root"], ["head", "Head"]]:
		var i := sk.find_bone(pair[0])
		if i >= 0:
			sk.set_bone_name(i, pair[1])
			# Skinin sidonnat viittaavat luuhun nimellä: päivitä ne, muuten verkko jää origoon.
			for mi in sk.get_children():
				if mi is MeshInstance3D and (mi as MeshInstance3D).skin != null:
					var skin: Skin = (mi as MeshInstance3D).skin
					for b in skin.get_bind_count():
						if skin.get_bind_name(b) == pair[0]:
							skin.set_bind_name(b, pair[1])
	for lr in ["_l", "_r"]:
		_add_leaf(sk, "ball" + lr, "ball_leaf" + lr, 0.075)
		for f in LEAF_FINGERS:
			var l3 := sk.find_bone("%s_03%s" % [f, lr])
			if l3 >= 0:
				var parent_len := sk.get_bone_rest(l3).origin.length()
				_add_leaf(sk, "%s_03%s" % [f, lr], "%s_04_leaf%s" % [f, lr], parent_len * 0.9)


static func _add_leaf(sk: Skeleton3D, parent: String, leaf: String, length: float) -> void:
	var p := sk.find_bone(parent)
	if p < 0 or sk.find_bone(leaf) >= 0:
		return
	sk.add_bone(leaf)
	var i := sk.find_bone(leaf)
	sk.set_bone_parent(i, p)
	sk.set_bone_rest(i, Transform3D(Basis(), Vector3(0, length, 0)))
	sk.set_bone_pose_position(i, Vector3(0, length, 0))


## Sovitettujen animaatiokirjastojen välimuisti (Normipäivä-Vaalan valmiiden välimuistien tapaan): sovitus vie n. 100 ms
## tyyppiä kohden, välimuistista lataus n. 9 ms. Käytössä vain vientiversiossa, jonka mukaan tools/leivo_animaatiot.gd
## (pages.yml) on leiponut porukan rungot ja julkaisutunnisteen (avain.txt). Muut rungot lasketaan kerran ja tallennetaan
## koneen omaan välimuistiin (user://, selaimessa IndexedDB) tunnisteen alle; uusi julkaisu tyhjentää vanhan, joten
## vanhentunut sovitus ei jää voimaan. Editorissa ja testeissä lasketaan aina (NORPAT_ANIMCACHE=1 ottaa käyttöön).
const LIB_BAKED := "res://assets/characters/mpfb/animcache/"
const LIB_KEY_FILE := "avain.txt"
const LIB_USER := "user://animcache/"
static var _lib_key = null  # null = ei tarkistettu, "" = ei välimuistia


static func _lib_file(kind: String) -> String:
	return "%s.res" % kind


## Julkaisutunniste tai "" (ei välimuistia). Vaihtunut tunniste tyhjentää user://-välimuistin.
static func _cache_key() -> String:
	if _lib_key != null:
		return _lib_key
	_lib_key = ""
	if OS.has_feature("editor") and OS.get_environment("NORPAT_ANIMCACHE") != "1":
		return _lib_key
	var f := FileAccess.open(LIB_BAKED + LIB_KEY_FILE, FileAccess.READ)
	if f == null:
		return _lib_key
	_lib_key = f.get_as_text().strip_edges()
	var kf := FileAccess.open(LIB_USER + LIB_KEY_FILE, FileAccess.READ)
	var old := kf.get_as_text().strip_edges() if kf != null else ""
	kf = null
	if old != _lib_key:
		DirAccess.make_dir_recursive_absolute(LIB_USER)
		for vanha in DirAccess.get_files_at(LIB_USER):
			DirAccess.remove_absolute(LIB_USER + vanha)
		var w := FileAccess.open(LIB_USER + LIB_KEY_FILE, FileAccess.WRITE)
		if w != null:
			w.store_string(_lib_key)
	return _lib_key


## Runkokohtaiset maskit (karvat, jalkojen sävy, parta: rasterointi GDScriptillä n. 20-80 ms kukin) samaan välimuistiin
## PNG-tavuina (.kuva: ei tuoda editorissa tekstuuriksi, ja pakattuna vain murto-osa raakakuvasta).
static func cached_texture(kind: String, what: String) -> ImageTexture:
	if _cache_key() == "":
		return null
	for dir: String in [LIB_BAKED, LIB_USER]:
		var bytes := FileAccess.get_file_as_bytes("%s%s_%s.kuva" % [dir, kind, what])
		if bytes.is_empty():
			continue
		var img := Image.new()
		if img.load_png_from_buffer(bytes) == OK:
			return ImageTexture.create_from_image(img)
	return null


## dir "" = pelaajan välimuisti (vain jos välimuisti on käytössä); leivonta antaa LIB_BAKED.
static func store_texture(kind: String, what: String, tex: ImageTexture, dir := "") -> void:
	if dir == "":
		if _cache_key() == "":
			return
		dir = LIB_USER
	var f := FileAccess.open("%s%s_%s.kuva" % [dir, kind, what], FileAccess.WRITE)
	if f != null:
		f.store_buffer(tex.get_image().save_png_to_buffer())


static func _cached_library(kind: String) -> AnimationLibrary:
	for dir: String in [LIB_BAKED, LIB_USER]:
		var path := dir + _lib_file(kind)
		if ResourceLoader.exists(path):
			var lib := ResourceLoader.load(path, "AnimationLibrary", ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary
			if lib != null and not lib.get_animation_list().is_empty():
				return lib
	return null


## UAL-animaatiot sovitettuna tämän tyypin luurankoon (kerran per tyyppi; välimuistista, jos on). base palauttaa
## lähdekirjaston; sitä kutsutaan vain sovitettaessa (lataus ja kopiointi n. 20 ms).
static func library(kind: String, model: Node3D, sk: Skeleton3D, base: Callable) -> AnimationLibrary:
	if Lukko.on(_libs, kind):
		return Lukko.hae(_libs, kind)
	if _cache_key() == "":
		return build_library(kind, model, sk, base.call())
	var cached := _cached_library(kind)
	if cached != null:
		Lukko.aseta(_libs, kind, cached)
		return cached
	var lib := build_library(kind, model, sk, base.call())
	compress_library(lib)
	ResourceSaver.save(lib, LIB_USER + _lib_file(kind))
	return lib


## Pakattu muoto: tiedosto n. neljännes, toisto sama.
static func compress_library(lib: AnimationLibrary) -> void:
	for an in lib.get_animation_list():
		lib.get_animation(an).compress()


## Sovitus laskettuna (library ilman välimuistia; leivonta tools/leivo_animaatiot.gd).
static func build_library(kind: String, model: Node3D, sk: Skeleton3D, base: AnimationLibrary) -> AnimationLibrary:
	_load_source()
	var skpath := str(model.get_path_to(sk))
	var n := sk.get_bone_count()
	# MPFB: rest-kierrot maailmassa (lehtiluut mukana, ne perivät vanhemmaltaan).
	var m_par: Array[int] = []
	var m_rest_local: Array[Quaternion] = []
	var m_rg: Array[Quaternion] = []
	var m_name: Array[String] = []
	for i in n:
		m_par.append(sk.get_bone_parent(i))
		m_rest_local.append(sk.get_bone_rest(i).basis.get_rotation_quaternion())
		m_name.append(sk.get_bone_name(i))
	for i in n:
		var p := m_par[i]
		m_rg.append((m_rg[p] if p >= 0 else Quaternion.IDENTITY) * m_rest_local[i])
	# Lähde: rest-kierrot maailmassa.
	var s_rg := {}
	for nm: String in _src_order:
		var info: Array = _src_rest[nm]
		var p: String = info[0]
		s_rg[nm] = (s_rg[p] if p != "" else Quaternion.IDENTITY) * (info[1] as Quaternion)
	# Pelvis-paikan siirtymä: lähteen lantio vs MPFB:n lantio (korkeuksien suhde).
	var pel_u: Vector3 = _src_rest["pelvis"][2]
	var pel_m := sk.get_bone_rest(sk.find_bone("pelvis")).origin
	var k_pos := pel_m.length() / maxf(pel_u.length(), 0.001)
	var root_u: Quaternion = s_rg["root"]
	var root_m: Quaternion = m_rg[sk.find_bone("root")]
	var lib := AnimationLibrary.new()
	for an in base.get_animation_list():
		var src: Animation = base.get_animation(an)
		var dst := Animation.new()
		dst.length = src.length
		dst.loop_mode = src.loop_mode
		var rot_track := {}
		var pos_track := -1
		for t in src.get_track_count():
			var path := str(src.track_get_path(t))
			var bn := path.get_slice(":", 1)
			if src.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				rot_track[bn] = t
			elif src.track_get_type(t) == Animation.TYPE_POSITION_3D and bn == "pelvis":
				pos_track = t
		var steps := maxi(int(ceil(src.length * 30.0)), 1)
		var tracks: Array[int] = []
		var is_src: Array[bool] = []
		for i in n:
			var has: bool = s_rg.has(m_name[i])
			is_src.append(has)
			var ti := -1
			if has:
				ti = dst.add_track(Animation.TYPE_ROTATION_3D)
				dst.track_set_path(ti, "%s:%s" % [skpath, m_name[i]])
				dst.track_set_interpolation_type(ti, Animation.INTERPOLATION_LINEAR)
			tracks.append(ti)
		var ptrack := -1
		if pos_track >= 0:
			ptrack = dst.add_track(Animation.TYPE_POSITION_3D)
			dst.track_set_path(ptrack, "%s:pelvis" % skpath)
		for s in steps + 1:
			var tm := minf(float(s) / 30.0, src.length)
			# lähteen paikalliset kierrot -> maailman kierrot
			var gu := {}
			for nm: String in _src_order:
				var info: Array = _src_rest[nm]
				var lq: Quaternion = info[1]
				if rot_track.has(nm):
					lq = src.rotation_track_interpolate(rot_track[nm], tm)
				var p: String = info[0]
				gu[nm] = (gu[p] if p != "" else Quaternion.IDENTITY) * lq
			var gm: Array[Quaternion] = []
			for i in n:
				var q: Quaternion
				if is_src[i]:
					q = (gu[m_name[i]] as Quaternion) * (s_rg[m_name[i]] as Quaternion).inverse() * m_rg[i]
				else:
					q = (gm[m_par[i]] if m_par[i] >= 0 else Quaternion.IDENTITY) * m_rest_local[i]
				gm.append(q)
			for i in n:
				if tracks[i] < 0:
					continue
				var pq: Quaternion = gm[m_par[i]] if m_par[i] >= 0 else Quaternion.IDENTITY
				dst.rotation_track_insert_key(tracks[i], tm, (pq.inverse() * gm[i]).normalized())
			if ptrack >= 0:
				var pu := src.position_track_interpolate(pos_track, tm)
				# lähteen siirtymä lepopaikasta maailmaan, skaalaus jalkojen pituuden suhteessa, MPFB:n juuren kehykseen
				var d_world := root_u * (pu - pel_u)
				dst.position_track_insert_key(ptrack, tm, pel_m + root_m.inverse() * d_world * k_pos)
		lib.add_animation(an, dst)
	Lukko.aseta(_libs, kind, lib)
	return lib


static func _load_source() -> void:
	if _src_lib != null:
		return
	var scene: Node = load(ANIM_FILE).instantiate()
	var usk: Skeleton3D = scene.find_children("*", "Skeleton3D")[0]
	for i in usk.get_bone_count():
		var p := usk.get_bone_parent(i)
		var nm := usk.get_bone_name(i)
		_src_order.append(nm)
		_src_rest[nm] = [usk.get_bone_name(p) if p >= 0 else "", usk.get_bone_rest(i).basis.get_rotation_quaternion(), usk.get_bone_rest(i).origin]
		_src_origin[nm] = usk.get_bone_global_rest(i).origin
	_src_lib = AnimationLibrary.new()
	scene.free()


## Näytä vain valitut osat: hius (HAIR-avain), kenkä, paita ja housut. Palauttaa {mesh-nimi: MeshInstance3D}.
static func meshes(sk: Skeleton3D) -> Dictionary:
	var out := {}
	for mi in sk.get_children():
		if mi is MeshInstance3D:
			out[String(mi.name).trim_prefix("Human_")] = mi
	return out


## Mesh-nimestä tekstuuri jaetusta kansiosta (glb:ssä ei ole kuvia).
static func texture_for(mesh_name: String, kind: String) -> Texture2D:
	var f := ""
	if mesh_name == "Body":
		f = "skin_%s.jpg" % kind
	elif mesh_name.begins_with("eyebrow"):
		f = "eyebrow001.png"
	elif mesh_name.begins_with("eyelashes"):
		f = "eyelashes02.png"
	elif mesh_name == "low-poly":
		f = "brown_eye.png"
	elif mesh_name.begins_with("shoes"):
		f = mesh_name + "_diffuse.jpg"
	elif mesh_name.begins_with("Shirt") or mesh_name.begins_with("Pants"):
		return null
	else:
		f = mesh_name + "_diffuse.png"
	var path := TEX + f
	return load(path) if ResourceLoader.exists(path) else null


static func mesh_key(mi: MeshInstance3D) -> String:
	return String(mi.name).trim_prefix("Human_")


## Pään ja kaulan asusteiden (lippis, hatut) mitat on sovitettu Quaterniuksen hahmomallin (male/female) luiden
## lepopaikkoihin; MPFB:n pääluu on eri korkeudella. Kohde on absoluuttinen (Quaterniuksen paikka), joten siirtymä on
## Q-luun paikka - M-luun paikka (luuston siirto mukana).
## Luiden lepopaikat Quaterniuksen Superhero_Male/Female_FullBody.gltf-malleista (CORE_BONES), joihin asusteet on
## sovitettu. Mallit on poistettu pelistä; arvot leivottiin niiden luustosta (get_bone_global_rest(...).origin).
const MODEL_ORIGINS := {
	"male": {"Head": Vector3(0.0, 1.5998, -0.01740005), "neck_01": Vector3(0.0, 1.5204998, -0.041400082),
		"spine_03": Vector3(0.0, 1.3108999, 0.0068999296), "spine_02": Vector3(0.0, 1.1777999, 0.0038999384),
		"spine_01": Vector3(0.0, 1.072, -0.0069000497), "pelvis": Vector3(0.0, 0.9491, -0.042999983)},
	"female": {"Head": Vector3(0.0, 1.5496, -0.010899778), "neck_01": Vector3(0.0, 1.4849, -0.040599838),
		"spine_03": Vector3(0.0, 1.2906, -0.0016999061), "spine_02": Vector3(0.0, 1.1642, -0.0022999384),
		"spine_01": Vector3(0.0, 1.0546, -0.015099978), "pelvis": Vector3(0.0, 0.9318, -0.045700014)},
}


static func _origins_for(sex: String) -> Dictionary:
	return MODEL_ORIGINS[sex]


static func attach_shift(sk: Skeleton3D, bone: String, kind: String) -> Vector3:
	if not bone in CORE_BONES:
		return Vector3.ZERO
	var i := sk.find_bone(bone)
	if i < 0:
		return Vector3.ZERO
	var q: Vector3 = _origins_for("female" if kind.begins_with("f") else "male")[bone]
	# Quaternius-hahmo on skaalattu look.height / 1,8 ja MPFB-hahmo look.height / runkopituus: Q-paikka muunnetaan MPFB:n mittakaavaan.
	q *= float(HEIGHT.get(kind, 1.8)) / 1.8
	return q - sk.transform * sk.get_bone_global_rest(i).origin
