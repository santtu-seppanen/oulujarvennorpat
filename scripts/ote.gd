extends RefCounted
## Kevyt ote lieriömäiseen varteen (ratti, kaasukahva, vapa, maila, kitaran kaula, airo): sormet koukistetaan varren
## ympäri luiden lepoasennosta, ja käsi asetetaan niin, että varsi on kämmenessä. Kulmat lasketaan kerran hahmoa ja
## sädettä kohden (ei verkkoon sovitusta kuten Normipäivän ote.gd:ssä, josta laskenta on), joten selaimessakin ilmainen.

const FINGERS := ["index", "middle", "ring", "pinky"]
const HAND_REF := 0.112  # keskisormen tyvi ranteesta, jonka mittakaavassa paksuudet ovat
const PALM_H := 0.025  # kämmenen pinta käden luun linjasta (MPFB-verkon paksuus mukana)
const FINGER_R := 0.013
const THUMB_R := 0.015
const GRIP_BACK := 0.22  # varren akseli rystysten linjasta kohti rannetta (osuus käden pituudesta)
const MAX_FLEX := [1.75, 1.9, 1.4]


## Esine oikeaan tai vasempaan käteen (lr "_r" / "_l"): +Y varren suunta peukalon puolelle, at = esineen kohta kämmeneen.
static func hold(ch: Node3D, lr: String, node: Node3D, radius: float, at := Vector3.ZERO) -> BoneAttachment3D:
	var g := solve(ch, lr, radius)
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	if g.is_empty():
		return ch.attach("hand" + lr, node, Vector3.ZERO)
	var ba := BoneAttachment3D.new()
	ba.bone_name = "hand" + lr
	ch.skeleton.add_child(ba)
	node.transform = Transform3D(g.obj_basis, g.center - (g.obj_basis as Basis) * at)
	ba.add_child(node)
	ch.set_grip(lr, g.rots)
	return ba


## Käsi kiinni varteen: p = kohta varren akselilla, akseli = varren suunta, sisaan = kämmenen painosuunta, sormet =
## suunta kyynärpäästä poispäin, vihje = kyynärpään paikka (kaikki hahmon avaruudessa). Kutsu joka ruutu.
static func tartu(ch: Node3D, lr: String, sade: float, p: Vector3, akseli: Vector3, sisaan: Vector3, sormet: Vector3, vihje: Vector3) -> void:
	var avain := "ote%s_%d" % [lr, roundi(sade * 10000.0)]
	var sk: Skeleton3D = ch.skeleton  # asun vaihto vaihtaa luurangon: kulmat lasketaan sille uudestaan
	if not sk.has_meta(avain):
		sk.set_meta(avain, solve(ch, lr, sade))
	var g: Dictionary = sk.get_meta(avain)
	if g.is_empty():
		return
	ch.set_grip(lr, g.rots)
	var k := kasi(g, p, akseli, sisaan, sormet)
	ch.set_ik("arm" + lr, "upperarm" + lr, "lowerarm" + lr, "hand" + lr, k.origin, vihje)
	ch.set_ik_orient("arm" + lr, k.basis, 1.0)


## Käden kehys luun lepoavaruudessa: wrist (origo), f (sormet), n (kämmenestä ulos sormien koukun puolelle),
## a (pikkurillistä etusormeen), len (ranteesta keskisormen tyveen). Tyhjä, jos luita ei ole.
static func hand_frame(sk: Skeleton3D, lr: String) -> Dictionary:
	var hi := sk.find_bone("hand" + lr)
	var ii := sk.find_bone("index_01" + lr)
	var mi := sk.find_bone("middle_01" + lr)
	var pi := sk.find_bone("pinky_01" + lr)
	if hi < 0 or ii < 0 or mi < 0 or pi < 0:
		return {}
	var hg := sk.get_bone_global_rest(hi)
	var inv := hg.affine_inverse()
	var m := inv * sk.get_bone_global_rest(mi).origin
	var idx := inv * sk.get_bone_global_rest(ii).origin
	var pk := inv * sk.get_bone_global_rest(pi).origin
	var f := m.normalized()
	var n0 := hg.basis.inverse() * Vector3.DOWN  # T-asento: kämmen alas
	var n := (n0 - f * f.dot(n0)).normalized()
	var a := n.cross(f).normalized()
	if a.dot(idx - pk) < 0.0:
		a = -a
	return {"hi": hi, "inv": inv, "f": f, "n": n, "a": a, "len": m.length(), "idx": idx, "pk": pk, "mid": m}


## Sormien paikalliset kierrot (luu -> Quaternion) ja varren kehys käden luun avaruudessa.
static func solve(ch: Node3D, lr: String, radius: float) -> Dictionary:
	var sk: Skeleton3D = ch.skeleton
	var fr := hand_frame(sk, lr)
	if fr.is_empty():
		return {}
	var s: float = (ch.model.transform * sk.transform).basis.get_scale().x
	var hs: float = fr.len / HAND_REF
	var r := radius / s
	var f: Vector3 = fr.f
	var n: Vector3 = fr.n
	var a: Vector3 = fr.a
	var up := (a * cos(0.15) + f * sin(0.15)).normalized()  # varsi hieman vinossa kämmenen poikki
	var knuck: Vector3 = (fr.idx + fr.pk) / 2.0
	var c: Vector3 = knuck - n * n.dot(knuck) - f * (GRIP_BACK * fr.len) + n * (PALM_H * hs + r)
	var e1 := (f - up * f.dot(up)).normalized()
	var e2 := (n - up * n.dot(up) - e1 * n.dot(e1)).normalized()
	var hinge := e1.cross(e2).normalized()
	var to2 := func(p: Vector3) -> Vector2:
		var d := p - c
		return Vector2(d.dot(e1), d.dot(e2))
	var inv: Transform3D = fr.inv
	var rots := {}
	for fn: String in FINGERS + ["thumb"]:
		var chain: Array = []
		for k in ["01", "02", "03"]:
			var bi := sk.find_bone("%s_%s%s" % [fn, k, lr])
			if bi >= 0:
				chain.append(bi)
		if chain.size() < 2:
			continue
		var leaf := sk.find_bone("%s_04_leaf%s" % [fn, lr])
		var gs: Array = []
		for bi: int in chain:
			gs.append(inv * sk.get_bone_global_rest(bi))
		var tip_local: Vector3 = sk.get_bone_rest(leaf).origin if leaf >= 0 else sk.get_bone_rest(chain[-1]).origin * 0.85
		var thumb: bool = fn == "thumb"
		var rad: float = r + (THUMB_R if thumb else FINGER_R) * hs
		for j in chain.size():
			var gj: Transform3D = gs[j]
			var child: Vector3 = (gs[j + 1] as Transform3D).origin if j + 1 < chain.size() else gj * tip_local
			var jp := gj.origin
			var q: Basis
			if thumb and j == 0:  # tenari: peukalo varren toiselle puolelle sormia vastaan
				var p2: Vector2 = to2.call(jp)
				var d2 := p2.length()
				var dir2 := Vector2(sin(p2.angle()), -cos(p2.angle()))
				if d2 > rad * 1.001:
					dir2 = (Vector2.from_angle(p2.angle() - acos(clampf(rad / d2, -1.0, 1.0))) * rad - p2).normalized()
				var cur := child - jp
				q = Basis(_arc(cur, (e1 * dir2.x + e2 * dir2.y) * cur.length()))
			else:
				var th := _wrap_angle(to2.call(jp), to2.call(child), rad, -1.0 if thumb else 1.0)
				q = Basis(hinge, clampf(th, -MAX_FLEX[mini(j, 2)], MAX_FLEX[mini(j, 2)]))
			var rot := Transform3D(q, jp - q * jp)
			for k in range(j, gs.size()):
				gs[k] = rot * (gs[k] as Transform3D)
			var par: Transform3D = Transform3D() if j == 0 else gs[j - 1]
			rots[chain[j]] = (par.affine_inverse() * (gs[j] as Transform3D)).basis.orthonormalized().get_rotation_quaternion()
	var zv := (n - up * n.dot(up)).normalized()
	var xv := up.cross(zv).normalized()
	return {"rots": rots, "center": c, "obj_basis": Basis(xv / s, up / s, zv / s), "up_axis": up, "scale": s, "f": f, "n": n}


## Käden luun asento, kun otteen (solve) sylinteri on pisteessä p akselin suuntaan ja kämmen painaa suuntaan sisaan:
## Transform3D (origo = käden luu, kanta = set_ik_orient) samassa avaruudessa kuin p (hahmon avaruus). Akselin etumerkki
## valitaan niin, että sormet osoittavat mahdollisimman paljon suuntaan sormet (kyynärpäästä poispäin).
static func kasi(g: Dictionary, p: Vector3, akseli: Vector3, sisaan: Vector3, sormet: Vector3) -> Transform3D:
	var up: Vector3 = (g.up_axis as Vector3).normalized()
	var n: Vector3 = g.n
	n = (n - up * n.dot(up)).normalized()
	var lok := Basis(up, n, up.cross(n))
	var ax := akseli.normalized()
	var nn := (sisaan - ax * sisaan.dot(ax)).normalized()
	var paras := Basis()
	var bd := -INF
	for sg: float in [1.0, -1.0]:
		var u: Vector3 = ax * sg
		var b := Basis(u, nn, u.cross(nn)) * lok.transposed()
		var d := (b * (g.f as Vector3)).dot(sormet)
		if d > bd:
			bd = d
			paras = b
	return Transform3D(paras, p - paras * (g.center as Vector3) * float(g.scale))


## Nivelen kierto (rad, akselin ympäri), jolla lapsipiste osuu etäisyydelle rad akselista. p = nivel ja q = lapsi
## 2D-tasossa (akseli origossa). Kahdesta leikkauspisteestä valitaan se, joka on nivelestä eteenpäin kiertosuuntaan
## sign (sormet vastapäivään, peukalo myötäpäivään): valinta on jatkuva säteen suhteen, joten sovitus ei hypi
## ratkaisujen välillä. Jos ei ulotu pintaan, osoitetaan kohti akselia (tai poispäin, jos nivel on liian lähellä).
static func _wrap_angle(p: Vector2, q: Vector2, rad: float, sign: float) -> float:
	var v := q - p
	var l := v.length()
	var d := p.length()
	if l < 1e-6 or d < 1e-6:
		return 0.0
	var psi0 := v.angle()
	var val := (rad * rad - d * d - l * l) / (2.0 * l * d)
	var psi: float
	if val >= 1.0:
		psi = p.angle()
	elif val <= -1.0:
		psi = p.angle() + PI
	else:
		var ac := acos(val)
		psi = p.angle() + ac
		var x1 := p + Vector2.from_angle(psi) * l
		if sign * p.cross(x1) < 0.0:
			psi = p.angle() - ac
	return wrapf(psi - psi0, -PI, PI)


static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	var f := from.normalized()
	var t := to.normalized()
	var d := f.dot(t)
	if d > 0.99999:
		return Quaternion.IDENTITY
	if d < -0.99999:
		var ax := f.cross(Vector3.RIGHT)
		if ax.length() < 0.01:
			ax = f.cross(Vector3.UP)
		return Quaternion(ax.normalized(), PI)
	return Quaternion(f.cross(t).normalized(), acos(d))
