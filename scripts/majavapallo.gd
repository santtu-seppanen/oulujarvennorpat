extends "res://scripts/pallopeli.gd"
## Majavapallo Spartan pinkipongin kentän vieressä ylämökin edessä: pelaajat konttaavat nelinkontin, ja takapuoleen
## pakaroiden väliin asetettu pingismaila on majavan häntä: varsi pakaravaossa, maila pystyssä. Pingispalloa lyödään
## lanteita heilauttamalla pelaajalta toiselle; pöytää ei ole,
## vaan oma ruohokenttä valkoisine rajoineen.
## - Pallo lähtee sinne, minne takapuoli osoittaa: pelaajat ovat kentällä takapuolet keskelle päin, ja kohteeksi
##   valitaan se, joka on lähimpänä takapuolen suuntaa.
## - Pallo saa pompata ruohossa kerran ennen paluuta (myös suoraan ilmasta saa lyödä). Jos pallo pomppaa toisen
##   kerran, karkaa kentältä tai jää lyömättä, piste menee viimeksi lyöneelle. Jos lyönti menee ensimmäisellä
##   pompulla rajojen yli, piste menee kohteelle. 11 pistettä voittaa erän; pisin ralli on kentän ennätys.
## - Syöttää edellisen pisteen voittaja (alussa aloittaja). Tietokone syöttää itse, ihminen lyö lanteita heilauttamalla.
## - Pingispallo on kevyt: ilmanvastus hidastaa sitä selvästi (lentorata lasketaan samalla askeleella kaikilla koneilla).
## Moninpeli kuten pallopeli.gd: lyönnit (mj_hit) ja pisteet (mj_miss: voittaja ja syy) kaikille, tilanne (mj_state)
## hostilta.

const FIELD_C := Vector2(10.5, -11.0)  # kentän keskipiste ylämökin kehyksessä (Mokki.cw), pinkipongin kentän vieressä
const FIELD_H := Vector2(4.0, 3.0)  # puolikkaat leveydet (rajat 0,4 m reunasta sisällä)
const LINE_IN := 0.4
## Pelipaikat kentän kehyksessä: salmiakki keskipisteen ympärillä, takapuolet keskelle päin.
const SPOTS := [Vector2(-2.3, 0.0), Vector2(0.0, 1.6), Vector2(2.3, 0.0), Vector2(0.0, -1.6)]
const WIN := 11

# Konttaus (kuten Normipäivän crawler3d.gd): vartalo kallistetaan lantion ympäri lähes vaakaan, kädet ja polvet IK:lla
# maahan, pää ylös. Hahmon kehys: origo maassa lantion alla, eteen -Z.
const HIP_H := 0.5
const PITCH := -1.32
const STRIDE := 0.15
# Häntä: mailan varsi pakaroiden välissä selän suuntaisesti taakse, lapa vaakana leveä puoli ylöspäin (kuin majavan
# häntä). Lyönti heilauttaa lanteita: vartalo kallistuu pallon puolelle (HIP_ROLL) ja lantio työntyy taakse, jolloin
# lapa nousee palloa kohti (TAIL_SWING rad).
const TAIL_SWING := 1.05
const HIP_ROLL := 0.22
const HANDLE := 0.13  # varren pituus (tyvi pakaroiden välissä, näkyvissä noin 10 cm)
const CLEFT_Y := 0.06  # varren tyvi näin paljon lantion luun alapuolella (pakaravaon syvin kohta)
const CLEFT_IN := 0.015  # ja näin paljon vaon pohjan sisällä
const BLADE_R := 0.076  # lavan säde (oikea pingismaila 15 x 16 cm)
const BLADE_C := HANDLE + 0.07  # lavan keskipiste varren tyvestä
const REACH := 0.7  # lyönti osuu, kun pallo on näin lähellä varren tyveä takapuolen puolella (maila kääntyy palloa kohti)
const REACH_UP := 1.05  # ja korkeintaan näin korkealla maasta
const HIT_FROM := 0.12  # lanteiden heilautuksen osuva osa (SWING_T:n osuutena)
const HIT_TO := 0.75

# Pallo: 40 mm pingispallo (piirretään 50 mm, jotta näkyy), ilmanvastus a = -K |v| v.
const K := 0.11
const BOUNCE_E := 0.62  # ruohon pomppu (pystynopeus)
const BOUNCE_F := 0.72  # vaakanopeus pompussa
const STEP := 1.0 / 120.0
const BOUNCE_BEFORE := 0.75  # pallo pomppaa näin paljon ennen kohteen häntää
const LOST_T := 6.0  # näin kauan ilman lyöntiä = pallo jäi lyömättä

## Tietokoneen konttaaja: kaukaa konttaa reittiä kuten pallopelin Brain, lähellä tavoitetta liikkuu vain eteen ja
## taakse, sivuaskelin sivulle (side) ja kääntyy koko ajan kohti face-pistettä, jotta takapuoli pysyy pallon tulosuuntaan.
class CrawlBrain:
	extends "res://scripts/pallopeli.gd".Brain
	var precise := false  # pallo tulossa tälle: tarkka asettuminen (majavapallo.gd _fly)
	var side := 0.0  # sivuaskel oikealle (+) tai vasemmalle (-), on_foot.gd

	func think(delta: float) -> void:
		var p := body.global_position
		var t: Vector3 = goal
		var d := Vector2(t.x - p.x, t.z - p.z)
		side = 0.0
		if not precise or not path.is_empty() or d.length() > 1.4:
			super.think(delta)
			return
		throttle = 0.0
		steer = 0.0
		fast = false
		jump = false
		var f := Vector2(face.x - p.x, face.z - p.z)
		if f.length() > 0.1:
			steer = clampf(wrapf(atan2(-f.x, -f.y) - body.rotation.y, -PI, PI) * 3.0, -1.0, 1.0)
		var fwd := -body.global_transform.basis.z
		var along := d.dot(Vector2(fwd.x, fwd.z))
		throttle = clampf(along * 3.0, -1.0, 1.0) if absf(along) > 0.06 else 0.0
		var right := body.global_transform.basis.x
		var lat := d.dot(Vector2(right.x, right.z))
		side = clampf(lat * 3.0, -1.0, 1.0) if absf(lat) > 0.06 else 0.0
		ready = d.length() < 0.35


var scores := {}  # hahmon indeksi -> pisteet tässä erässä
var last_point := {}  # viimeisin piste: {w: voittaja, why: syy, hitter, target} (testit)
var _crawl := {}  # hahmo -> {pelvis, phase, t, tail (pivot)}
var _walk_in := {}  # hahmo -> {tail, ba}: häntä valmiina piilossa, hahmo kävelee vielä kentälle
var _bounces := 0
var _since := 0.0  # aikaa viimeisestä lyönnistä
var _server := -1  # syöttäjä (edellisen pisteen voittaja)
var _serve_t := 0.0
var _hit_done := {}  # hahmo -> tämän läimäyksen lyönti jo tehty
var _sign_rec: Node3D
var _plates: Node3D
var debug := false  # testit: tulostaa, miksi tietokone ei lyönyt
var _dbg_min := INF


func _init() -> void:
	title = "Majavapallo"
	msg = "mj"
	section = "majavapallo"
	save_path = "user://majavapallo.cfg"
	unit = "lyöntiä"
	unit_gen = "lyönnin"
	hit_verb = "heilauta lanteita"
	fall_text = "Piste"
	start_text = "Konttaa, käännä takapuoli kaveria kohti ja lyö pallo heilauttamalla lanteita. Pallo saa pompata kerran."
	ball_r = 0.025
	swing_amp = 0.0  # käsi ei heilu: lyödään hännällä
	hit_sound = ["axe", -15.0, 3.3]
	lines_miss = ["Häntä jäi jumiin!", "Voi majava!", "Ei osunut peppuun.", "Ruoho hidasti!"]
	lines_good = ["Hyvä heilautus!", "Majavat vauhdissa!", "Peppu kunnossa!", "Pitkä ralli!"]


# --- Kenttä ---------------------------------------------------------------------------------------------------

static func fw(x: float, v: float) -> Vector2:
	return Mokki.cw(FIELD_C.x + x, FIELD_C.y + v)


static func local(p: Vector2) -> Vector2:
	return Mokki.wc(p) - FIELD_C


static func in_field(p: Vector3, m := 0.0) -> bool:
	var q := local(Vector2(p.x, p.z))
	return absf(q.x) <= FIELD_H.x + m and absf(q.y) <= FIELD_H.y + m


## Pallo rajojen sisällä (valkoiset viivat LINE_IN reunasta).
static func in_lines(p: Vector3) -> bool:
	return in_field(p, -LINE_IN)


## Kenttä tasaiseksi ja ruohoksi ennen maaston rakentamista (kuten rantatennis.gd).
static func terraform() -> void:
	var g := Terrain.near
	if g == null:
		return
	var c := fw(0.0, 0.0)
	var r := FIELD_H.length() + 4.0
	var sum := 0.0
	var n := 0
	var nodes := []
	var cls := g.classes.duplicate()
	for j in range(int((c.y - r + g.half) / g.step), int((c.y + r + g.half) / g.step) + 1):
		for i in range(int((c.x - r + g.half) / g.step), int((c.x + r + g.half) / g.step) + 1):
			var p := Vector2(-g.half + i * g.step, -g.half + j * g.step)
			var q := local(p)
			var out := maxf(absf(q.x) - FIELD_H.x, absf(q.y) - FIELD_H.y)
			if out < 3.0:
				nodes.append([j * g.n + i, out])
			if out < 0.0:
				sum += g.heights[j * g.n + i]
				n += 1
			if out < 0.8 and i < g.n - 1 and j < g.n - 1:
				cls[j * (g.n - 1) + i] = Terrain.YARD
	g.classes = cls
	if n == 0:
		return
	var flat := sum / n
	var hs := g.heights
	for e in nodes:
		hs[e[0]] = lerpf(flat, hs[e[0]], smoothstep(1.0, 3.0, e[1]))
	g.heights = hs


static func clears_tree(x: float, z: float) -> bool:
	var c := fw(0.0, 0.0)
	if absf(x - c.x) > 12.0 or absf(z - c.y) > 12.0:
		return false
	return in_field(Vector3(x, 0.0, z), 2.0)


func _ready() -> void:
	super._ready()
	_build_field()


func _spot_pos(k: int) -> Vector3:
	var q: Vector2 = SPOTS[k] if k >= 0 else Vector2.ZERO
	var w := fw(q.x, q.y)
	return Vector3(w.x, Terrain.h(w.x, w.y), w.y)


func in_area(p: Vector3, m := 0.0) -> bool:
	return in_field(p, m)


func can_start(p: Vector3) -> bool:
	return not active and in_field(p, 0.5) and absf(p.y - Terrain.h(p.x, p.z)) < 0.6


func _route_to(b: CharacterBody3D) -> Array:
	var p := b.global_position
	if p.y > Mokki.floor_y() - 1.5 and local(Vector2(p.x, p.z)).length() < 30.0:
		return []
	var m: Node3D = game.world.mokki
	var path: Array = m.route(p, "ylamokki_ovi")
	path.append(Mokki.cabin_steps_foot())
	return path


func _ground(x: float, z: float) -> float:
	return Terrain.h(x, z)


func _make_ball() -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = B.sphere(ball_r, 14)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.55, 0.12)  # oranssi pingispallo erottuu ruohosta
	m.roughness = 0.35
	m.emission_enabled = true
	m.emission = Color(0.25, 0.1, 0.0)
	mi.material_override = m
	return mi


## Valkoiset rajat, keskiympyrä (majavanpesä), kyltti ja ennätystaulu kentän ylämökin puoleisella laidalla.
func _build_field() -> void:
	var batch := B.Batch.new()
	var white := Color(0.93, 0.93, 0.88)
	var seg := func(a: Vector2, b: Vector2) -> void:
		var w0 := fw(a.x, a.y)
		var w1 := fw(b.x, b.y)
		var m := (w0 + w1) * 0.5
		var d := w1 - w0
		batch.add(B.boxm(Vector3(0.06, 0.02, d.length() + 0.06)), Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)),
			Vector3(m.x, Terrain.h(m.x, m.y) + 0.005, m.y)), white)
	var line := func(a: Vector2, b: Vector2) -> void:
		var n := maxi(1, int(a.distance_to(b) / 1.0))
		for s in n:
			seg.call(a.lerp(b, float(s) / n), a.lerp(b, float(s + 1) / n))
	var hx := FIELD_H.x - LINE_IN
	var hv := FIELD_H.y - LINE_IN
	line.call(Vector2(-hx, -hv), Vector2(hx, -hv))
	line.call(Vector2(hx, -hv), Vector2(hx, hv))
	line.call(Vector2(hx, hv), Vector2(-hx, hv))
	line.call(Vector2(-hx, hv), Vector2(-hx, -hv))
	for k in 24:  # keskiympyrä
		var a0 := TAU * k / 24.0
		var a1 := TAU * (k + 1) / 24.0
		seg.call(Vector2(cos(a0), sin(a0)) * 0.7, Vector2(cos(a1), sin(a1)) * 0.7)
	# Pelipaikkojen merkit: lyhyt poikkiviiva jokaisen paikan kohdalla.
	for q: Vector2 in SPOTS:
		var side := Vector2(-q.y, q.x).normalized() * 0.25
		seg.call(q - side, q + side)
	# Kyltin tolpat ylämökin puoleisella laidalla (v kasvaa järvelle päin).
	var bp := fw(-FIELD_H.x + 1.4, FIELD_H.y + 0.5)
	var by := Terrain.h(bp.x, bp.y)
	var bx := Vector3(Mokki.CABIN_X.x, 0, Mokki.CABIN_X.y)
	for s: float in [-0.75, 0.75]:
		batch.add(B.boxm(Vector3(0.08, 1.9, 0.08)), Transform3D(Basis(), Vector3(bp.x, by + 0.95, bp.y) + bx * s),
			Color(0.42, 0.3, 0.18))
	var mi := MeshInstance3D.new()
	mi.mesh = batch.commit()
	mi.material_override = B.vcol_mat()
	add_child(mi)
	_plates = Node3D.new()
	add_child(_plates)
	_plates.global_position = Vector3(bp.x, by, bp.y)
	_plates.basis = Basis.looking_at(Vector3(Mokki.CABIN_LAKE.x, 0, Mokki.CABIN_LAKE.y))  # teksti kentälle päin
	var title_plate := B.sign_plate(_plates, "MAJAVAPALLO", Color(0.36, 0.22, 0.1), Color(1.0, 0.92, 0.7), 0.3, 52,
		Color(0.95, 0.9, 0.78))
	title_plate.position = Vector3(0, 1.62, 0)
	_beaver_badge(title_plate)
	_update_sign()


## Pieni majavanhäntä-merkki kyltin kulmaan: ruskea soikio ruutukuviolla (häntä) ja pingismaila.
func _beaver_badge(plate: Node3D) -> void:
	var w: float = plate.get_meta("width", 1.6)
	var tail := MeshInstance3D.new()
	tail.mesh = B.cyl(0.09, 0.09, 0.02, 18)
	tail.material_override = B.mat(Color(0.25, 0.15, 0.08))
	tail.basis = Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3(0.7, 1.0, 1.3))
	tail.position = Vector3(-w * 0.5 - 0.12, 0, 0.0)
	plate.add_child(tail)
	var blade := MeshInstance3D.new()
	blade.mesh = B.cyl(0.08, 0.08, 0.02, 18)
	blade.material_override = B.mat(Color(0.8, 0.08, 0.06))
	blade.basis = Basis(Vector3.RIGHT, PI * 0.5)
	blade.position = Vector3(w * 0.5 + 0.12, 0, 0.0)
	plate.add_child(blade)


func _update_sign() -> void:
	if _plates == null:
		return
	if _sign_rec != null:
		_sign_rec.queue_free()
	_sign_rec = B.sign_plate(_plates, "Pisin ralli %d lyöntiä" % record, Color(0.16, 0.28, 0.18), Color(1, 0.97, 0.85),
		0.24, 34, Color(0.9, 0.9, 0.84))
	_sign_rec.position = Vector3(0, 1.18, 0)


func _on_record() -> void:
	_update_sign()


# --- Konttaus ja häntä ------------------------------------------------------------------------------------------

## Häntä takapuoleen (piiloon). Hahmo kävelee kentälle pystyssä ja menee nelinkontin vasta kentällä (_start_crawl).
func _give_item(b: CharacterBody3D) -> Node3D:
	var ch: Node3D = b.body()
	var sk: Skeleton3D = ch.skeleton
	var to_c: Transform3D = ch.model.transform * sk.transform
	var ip := sk.find_bone("pelvis")
	var pel_rest := sk.get_bone_global_rest(ip)
	var tail_root := _coccyx(ch)  # hahmon avaruudessa
	var ba := BoneAttachment3D.new()
	ba.bone_name = "pelvis"
	sk.add_child(ba)
	var holder := Node3D.new()
	# Pidin akselit konttaavan hahmon vaakakehyksessä (+Z taakse, +Y ylös): hahmon lepoasennossa ne ovat kallistettuja
	# PITCH:n verran, koska koko vartalo kallistetaan lantion ympäri.
	var want := Transform3D(Basis(Vector3.RIGHT, -PITCH), tail_root)
	holder.transform = pel_rest.affine_inverse() * to_c.affine_inverse() * want
	ba.add_child(holder)
	var pivot := Node3D.new()
	holder.add_child(pivot)
	var paddle := _paddle(b)
	paddle.basis = Basis(Vector3.RIGHT, -(PI * 0.5 + PITCH))  # varsi taakse selän suuntaisesti, värikäs kumi ylös
	pivot.add_child(paddle)
	ba.visible = false
	_walk_in[b] = {"tail": pivot, "ba": ba}
	if in_field(b.global_position, 0.3):
		_start_crawl(b)
	return ba


## Kentällä: häntä näkyviin ja hahmo nelinkontin (on_foot.gd crawl).
func _start_crawl(b: CharacterBody3D) -> void:
	var w: Dictionary = _walk_in.get(b, {})
	if w.is_empty():
		return
	_walk_in.erase(b)
	var ch: Node3D = b.body()
	(w.ba as Node3D).visible = true
	_crawl[b] = {"pelvis": ch.bone_position("pelvis"), "phase": 0.0, "t": randf() * 10.0, "tail": w.tail, "ba": w.ba}
	b.crawl = self
	ch.clear_ik()
	ch.set_override("neck_01", Vector3.RIGHT, 0.7)  # pää ylös katsomaan eteen
	ch.set_override("Head", Vector3.RIGHT, 0.4)
	# Kävelyasento pois heti (ei sulautusta) ja konttausasento samaan ruutuun: muuten ensimmäisessä ruudussa vartalo oli
	# vaakana mutta jalat vielä kävelyasennossa suorina taakse (lankkuasento, #21).
	ch.play("Idle", 0.0)
	crawl_pose(b, 0.0)


## Varren tyvi hahmon avaruudessa: pakaravaossa lantion luun alapuolella (CLEFT_Y), vähän vaon pohjan sisällä, jotta
## varsi on pakaroiden välissä. Vaon pohja haetaan säteellä rungon verkosta keskiviivaa pitkin takaa.
func _coccyx(ch: Node3D) -> Vector3:
	var sk: Skeleton3D = ch.skeleton
	var to_c: Transform3D = ch.model.transform * sk.transform
	var pel := sk.get_bone_global_rest(sk.find_bone("pelvis")).origin
	var y := pel.y - CLEFT_Y
	var body: MeshInstance3D = ch.get("body_mi")
	var back := pel.z - 0.11  # varalla: verkon edessä on +Z, joten takapinta on pienempi z
	if body != null:
		var tm: TriangleMesh = body.mesh.generate_triangle_mesh()
		var inv := body.transform.affine_inverse()
		var r: Dictionary = tm.intersect_ray(inv * Vector3(0.0, y, pel.z - 0.5), inv.basis * Vector3.BACK)
		if not r.is_empty():
			back = (body.transform * (r.position as Vector3)).z
	return to_c * Vector3(0.0, y, back + CLEFT_IN)


## Pingismaila: puinen lapa (värikäs kumi +Y, musta -Y), varsi tyveä kohti. Mailan omassa kehyksessä varsi +Z pitkin ja
## lapa XZ-tasossa; _give_item kääntää sen pystyyn.
func _paddle(b: CharacterBody3D) -> Node3D:
	var r := Node3D.new()
	var wood := B.mat(Color(0.82, 0.62, 0.38))
	var wood_dark := B.mat(Color(0.55, 0.36, 0.2))
	var blade := MeshInstance3D.new()
	blade.mesh = B.cyl(BLADE_R, BLADE_R, 0.006, 28)
	blade.material_override = wood
	blade.position = Vector3(0, 0, BLADE_C)
	blade.scale = Vector3(1.0, 1.0, 1.08)  # hieman pitkulainen
	r.add_child(blade)
	var reds := [Color(0.78, 0.06, 0.05), Color(0.1, 0.35, 0.75)]
	for s: float in [1.0, -1.0]:
		var rub := MeshInstance3D.new()
		rub.mesh = B.cyl(BLADE_R - 0.002, BLADE_R - 0.002, 0.003, 28)
		var col: Color = reds[b.crew_index % 2] if s > 0.0 else Color(0.06, 0.06, 0.07)
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.55
		rub.material_override = m
		rub.position = Vector3(0, s * 0.0045, BLADE_C)
		rub.scale = blade.scale
		r.add_child(rub)
	# Varsi: puinen kahva, levenee lavan tyveen; tumma pää pakaroiden välissä piilossa.
	var grip := MeshInstance3D.new()
	grip.mesh = B.boxm(Vector3(0.026, 0.022, HANDLE))
	grip.material_override = wood
	grip.position = Vector3(0, 0, HANDLE * 0.5)
	r.add_child(grip)
	var flare := MeshInstance3D.new()
	flare.mesh = B.boxm(Vector3(0.04, 0.012, 0.03))
	flare.material_override = wood
	flare.position = Vector3(0, 0, HANDLE + 0.005)
	r.add_child(flare)
	var cap := MeshInstance3D.new()
	cap.mesh = B.cyl(0.016, 0.016, 0.03, 10)
	cap.material_override = wood_dark
	cap.basis = Basis(Vector3.RIGHT, PI * 0.5)
	cap.position = Vector3(0, 0, 0.01)
	r.add_child(cap)
	for gi in r.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return r


func _drop(pl: Dictionary) -> void:
	var b: CharacterBody3D = pl.body
	_end_crawl(b)
	super._drop(pl)


## Hahmo pystyyn: konttaus pois, raajat ja vartalo animaation varaan.
func _end_crawl(b: CharacterBody3D) -> void:
	if b.crawl == self:
		b.crawl = null
	_crawl.erase(b)
	_walk_in.erase(b)
	_hit_done.erase(b)
	var ch: Node3D = b.body()
	ch.clear_ik()
	ch.set_override("neck_01", Vector3.RIGHT, 0.0)
	ch.set_override("Head", Vector3.RIGHT, 0.0)
	ch.transform = Transform3D.IDENTITY


## Konttausasento joka ruutu (on_foot.gd _animate): vartalo lantion ympäri vaakaan, ristikkäinen käynti (oikea käsi
## ja vasen polvi yhtä aikaa), lanteet keinuvat ja maila niiden mukana. Lyönnissä lanteet heilahtavat: vartalo kallistuu
## pallon puolelle ja lantio työntyy taakse, ja selän suuntainen maila nousee lapa edellä palloa kohti.
func crawl_pose(b: CharacterBody3D, delta: float) -> void:
	var st: Dictionary = _crawl.get(b, {})
	if st.is_empty():
		return
	var ch: Node3D = b.body()
	var s := maxf(absf(b.speed), Vector2(b.velocity.x, b.velocity.z).length())  # myös sivuaskel liikuttaa raajoja
	var moving := clampf(s / 0.5, 0.0, 1.0)
	st.phase = fmod(float(st.phase) + delta * s / (4.0 * STRIDE) * TAU * signf(b.speed if b.speed != 0.0 else 1.0), TAU)
	st.t = float(st.t) + delta
	var k := _swing_k(b)
	var thrust := sin(k * PI)
	var aim: float = st.get("aim_yaw", 0.0) if k > 0.0 else 0.0
	# Lanteiden keinunta (vartalon pituusakselin ympäri): levossa hidas, konttaessa askelten tahdissa, lyönnissä
	# nopea heilautus pallon puolelle.
	var sway := sin(float(st.t) * 2.6) * 0.09 * (1.0 - moving) + sin(float(st.phase)) * 0.06 * moving
	var ss: float = st.get("swing_side", 1.0)
	var roll := lerpf(sway, -ss * HIP_ROLL, thrust)
	var basis := Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, PITCH + thrust * 0.14)
	var hip := Vector3(0.0, HIP_H + thrust * 0.05, thrust * 0.07)
	ch.transform = Transform3D(basis, hip - basis * (st.pelvis as Vector3))
	var phase: float = st.phase
	var sh_z: float = b.to_local(ch.to_global(ch.bone_position("upperarm_r"))).z
	for side: float in [1.0, -1.0]:
		var sfx := "_r" if side > 0.0 else "_l"
		var ph := phase + (0.0 if side > 0.0 else PI)
		var sn := sin(ph)
		var lift := maxf(0.0, cos(ph)) * 0.05 * moving
		var hand := Vector3(side * 0.19, 0.03 + lift, sh_z - 0.04 - sn * STRIDE * moving)
		var elbow := Vector3(side * 0.45, 0.6, sh_z + 0.5)
		ch.set_ik("arm" + sfx, "upperarm" + sfx, "lowerarm" + sfx, "hand" + sfx, _ch(b, hand), _ch(b, elbow))
		var klift := maxf(0.0, -cos(ph)) * 0.04 * moving
		var foot := Vector3(side * 0.14, 0.07 + klift, 0.42 + sn * STRIDE * moving + thrust * 0.04)
		var knee := Vector3(side * 0.12, -0.6, -0.4)
		ch.set_ik("leg" + sfx, "thigh" + sfx, "calf" + sfx, "foot" + sfx, _ch(b, foot), _ch(b, knee))
	# Maila: selän suuntaisesti taakse, heiluu lanteiden mukana puolelta toiselle (vähän jälkijättöisesti). Lyönnissä
	# lanteiden heilautus nostaa lavan palloa kohti ja kääntää sen pallon puolelle.
	var lag := sin(float(st.t) * 2.6 - 0.6) * 0.2 * (1.0 - moving) + sin(phase - 0.5) * 0.12 * moving
	var yaw := lerpf(lag, aim * 0.8, thrust)
	(st.tail as Node3D).basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -TAIL_SWING * thrust)


func _ch(b: CharacterBody3D, p: Vector3) -> Vector3:
	return (b.body() as Node3D).to_local(b.to_global(p))


## Läimäyksen eteneminen 0..1 (0 = ei läimäystä).
func _swing_k(b: CharacterBody3D) -> float:
	if not _swing.has(b):
		return 0.0
	return clampf(1.0 - float(_swing[b]) / SWING_T, 0.0, 1.0)


## Lavan keskipiste maailmassa.
func blade_pos(b: CharacterBody3D) -> Vector3:
	var st: Dictionary = _crawl.get(b, {})
	if st.is_empty():
		return b.global_position + b.global_transform.basis.z * 0.45 + Vector3.UP * 0.25
	return (st.tail as Node3D).global_transform * Vector3(0, 0, BLADE_C)


## Mailan tähtäyspiste (hahmon kehyksessä): varren tyven takana, korkeudella jossa nouseva lapa kulkee.
## Pallo tähdätään tähän.
const AIM_LOCAL := Vector3(0.0, 0.62, 0.3)


func _rest_blade(b: CharacterBody3D) -> Vector3:
	var co := coccyx_pos(b)
	var p := co + _back(b) * BLADE_C * 0.8
	return Vector3(p.x, Terrain.h(p.x, p.z) + AIM_LOCAL.y, p.z)


func _make_brain() -> Brain:
	return CrawlBrain.new()


# --- Pallo ----------------------------------------------------------------------------------------------------

## Onnistumisen laatu 0..1: pallo hännän ulottuvilla takapuolen puolella (0 = ei ulottuvilla); paras, kun pallo on lavan
## matkan päässä häntäluusta.
func _quality(b: CharacterBody3D) -> float:
	var co := coccyx_pos(b)
	var d := _pos - co
	var back := _back(b)
	if d.length() > REACH or d.dot(back) < -0.05 or _pos.y - Terrain.h(_pos.x, _pos.z) > REACH_UP:
		return 0.0
	return maxf(0.1, 1.0 - 0.7 * absf(d.length() - BLADE_C) / REACH)


func _back(b: CharacterBody3D) -> Vector3:
	var back := b.global_transform.basis.z
	back.y = 0.0
	return back.normalized()


## Häntäluu (hännän kiinnityskohta) maailmassa.
func coccyx_pos(b: CharacterBody3D) -> Vector3:
	var st: Dictionary = _crawl.get(b, {})
	if st.is_empty():
		return b.global_position + _back(b) * 0.12 + Vector3.UP * 0.45
	return (st.tail as Node3D).global_position


## E: syöttö (oma vuoro) tai lanteiden heilautus.
func act() -> void:
	if not active or _cool > 0.0:
		return
	var me := _me()
	if me.is_empty():
		return
	var b: CharacterBody3D = me.body
	if not _crawl.has(b):
		return  # vielä matkalla kentälle
	if _state == "idle":
		if _server >= 0 and _server != me.i and spots.has(_server):
			game.toast("Syöttövuoro: %s." % Porukka.CREW[_server].name, 2.0)
			return
		_cool = 0.5
		_serve(me)
		return
	_cool = 0.3
	_start_swing(b)


## Syöttö: pallo pudotetaan mailan taakse ja lyödään lanteita heilauttamalla.
func _serve(pl: Dictionary) -> void:
	var b: CharacterBody3D = pl.body
	_start_swing(b)
	_hit_done[b] = true
	_pos = _rest_blade(b) + Vector3.UP * 0.08
	_hit(pl, 1.0)


func _start_swing(b: CharacterBody3D) -> void:
	if _swing.has(b) and float(_swing[b]) > SWING_T * 0.5:
		return  # läimäys on jo alussa (oma lyönti ja sama verkosta)
	var st: Dictionary = _crawl.get(b, {})
	if not st.is_empty():
		var d := b.to_local(_pos) - b.to_local(coccyx_pos(b)) if _ball.visible else Vector3(0, 0, 1)
		st.aim_yaw = clampf(atan2(d.x, maxf(d.z, 0.05)), -1.1, 1.1)
		# Lanteet heilahtavat pallon puolelle (suoraan takana vuorotellen).
		st.swing_side = signf(d.x) if absf(d.x) > 0.04 else -float(st.get("swing_side", -1.0))
	super._start_swing(b)
	_hit_done.erase(b)
	Sfx.play_on(b, "whoosh", -14.0, 1.6)


## Kohde takapuolen suunnasta (ihminen) tai satunnaisesti (tietokone).
func _choose_target(pl: Dictionary) -> Dictionary:
	var others := players.filter(func(o: Dictionary) -> bool:
		return o.i != pl.i and in_area((o.body as Node3D).global_position, 1.0))
	if others.is_empty():
		return pl
	if _human(pl.i):
		var b: CharacterBody3D = pl.body
		var back := b.global_transform.basis.z
		var best: Dictionary = others[0]
		var bd := INF
		for o in others:
			var d: Vector3 = (o.body as Node3D).global_position - b.global_position
			var a := absf(Vector2(back.x, back.z).angle_to(Vector2(d.x, d.z)))
			if a < bd:
				bd = a
				best = o
		return best
	var humans := others.filter(func(o: Dictionary) -> bool: return _human(o.i))
	if not humans.is_empty() and _rng.randf() < 0.5:
		return humans[_rng.randi() % humans.size()]
	return others[_rng.randi() % others.size()]


## Lyönti: pallo pomppaa BOUNCE_BEFORE ennen kohteen häntää; lentorata ilmanvastuksen kanssa haetaan ammuntamenetelmällä.
func _hit(pl: Dictionary, q: float) -> void:
	var b: CharacterBody3D = pl.body
	var to := _choose_target(pl)
	var tb: CharacterBody3D = to.body
	var aim := _rest_blade(tb)
	if not _human(to.i):
		var sp := _spot_pos(to.spot)
		var c := _spot_pos(-1)
		var inward := Vector3(c.x - sp.x, 0, c.z - sp.z).normalized()
		aim = sp + inward * AIM_LOCAL.z + Vector3.UP * AIM_LOCAL.y
	var dir := Vector3(aim.x - _pos.x, 0, aim.z - _pos.z)
	if dir.length() < 0.5:
		dir = b.global_transform.basis.z * 2.0
	var sigma: float = 0.12 + (1.0 - q) * 0.6 + b.promille * 0.35
	if _brains.has(pl.i):
		sigma = 0.08 + b.promille * 0.4
	aim += Vector3(_rng.randfn(0.0, sigma), 0.0, _rng.randfn(0.0, sigma))
	# Pomppukohta haetaan niin, että pompun jälkeinen lakipiste osuu tähtäyspisteeseen (kohteen hännän kohdalle).
	var bounce := aim - dir.normalized() * BOUNCE_BEFORE
	var v := Vector3.ZERO
	for it in 3:
		bounce.y = Terrain.h(bounce.x, bounce.z) + ball_r
		var dist := Vector2(bounce.x - _pos.x, bounce.z - _pos.z).length()
		var t := clampf(0.55 + 0.16 * dist, 0.75, 1.5)
		v = solve(_pos, bounce, t)
		var apex: Vector3 = simulate(_pos, v, false)[1]
		bounce += Vector3(aim.x - apex.x, 0.0, aim.z - apex.z)
	bounce.y = Terrain.h(bounce.x, bounce.z) + ball_r
	v = solve(_pos, bounce, clampf(0.55 + 0.16 * Vector2(bounce.x - _pos.x, bounce.z - _pos.z).length(), 0.75, 1.5))
	var n := 1 if _state == "idle" else hits + 1
	var r := _rng.randi_range(1, 1 << 30) if n == 1 else _rally
	_launch(pl.i, to.i, _pos, v, n, r)
	game.mp.send({"t": msg + "_hit", "r": r, "n": n, "by": pl.i, "k": to.i,
		"p": [_pos.x, _pos.y, _pos.z], "v": [v.x, v.y, v.z]})


## Alkunopeus, jolla pallo on ajassa t pisteessä dest (ilmanvastus mukana): suora heitto korjataan muutamalla kierroksella.
static func solve(p0: Vector3, dest: Vector3, t: float) -> Vector3:
	var v := Vector3((dest.x - p0.x) / t, (dest.y - p0.y + 0.5 * G * t * t) / t, (dest.z - p0.z) / t)
	for it in 6:
		var p := p0
		var u := v
		var n := int(round(t / STEP))
		for s in n:
			u = step_vel(u, STEP)
			p += u * STEP
		var err := dest - p
		if err.length() < 0.01:
			break
		v += err / t * 1.25
	return v


## Yksi askel: painovoima ja ilmanvastus.
static func step_vel(v: Vector3, h: float) -> Vector3:
	return v + (Vector3(0, -G, 0) - v * v.length() * K) * h


func _launch(by: int, to: int, p: Vector3, v: Vector3, n: int, r: int) -> void:
	super._launch(by, to, p, v, n, r)
	_bounces = 0
	_since = 0.0
	_hit_done.erase(game.crew[to])  # uusi pallo kohteelle: sen edellinen lyönti ei estä tätä
	if _brains.has(to):
		var tbody: CharacterBody3D = game.crew[to]
		var hb: CharacterBody3D = game.crew[by]
		var chance := clampf(0.9 - tbody.promille * 0.2 - 0.04 * float(hb.promille), 0.35, 0.97)
		_will_hit = _rng.randf() < (ai_skill if ai_skill >= 0.0 else chance)


## Pallon tuleva kulku: [ensimmäinen pomppu, pompun jälkeinen lakipiste] nykytilasta.
func predict() -> Array:
	return simulate(_pos, _vel, _bounces > 0)


## Lentorata paikasta p nopeudella v: [ensimmäinen pomppu, pompun jälkeinen lakipiste] (bounced: pomppu jo tapahtui).
static func simulate(p: Vector3, v: Vector3, bounced: bool) -> Array:
	var first := p
	for s in 600:
		v = step_vel(v, STEP)
		p += v * STEP
		var g := Terrain.h(p.x, p.z) + 0.025
		if p.y <= g:
			if bounced:
				return [first, p]
			bounced = true
			first = p
			p.y = g
			v = Vector3(v.x * BOUNCE_F, -v.y * BOUNCE_E, v.z * BOUNCE_F)
		elif bounced and v.y < 0.0:
			return [first, p]  # pompun lakipiste
	return [first, p]


func _physics_process(delta: float) -> void:
	if not session:
		return
	_cool = maxf(0.0, _cool - delta)
	for b in _swing.keys():
		_swing[b] -= delta
		if _swing[b] <= -0.05:
			_swing.erase(b)
	if active and not in_area(game.player.global_position, 4.0):
		stop()
		if not session:
			return
	if _host():
		_update_brains()
	for pl in players:
		if _walk_in.has(pl.body) and in_field((pl.body as Node3D).global_position, 0.3):
			_start_crawl(pl.body)
	# Tietokoneen hahmot: takapuoli keskelle päin paikallaan, kohde konttaa pallon tulokohtaan.
	var c := _spot_pos(-1)
	for i in _brains:
		var pl := _player(i)
		if pl.is_empty():
			continue
		var br: Brain = _brains[i]
		var sp := _spot_pos(pl.spot)
		br.goal = sp
		br.face = sp + (sp - c) * 3.0
		(br as CrawlBrain).precise = false
	match _state:
		"idle":
			_serve_t -= delta
			var srv := _server if spots.has(_server) else -1
			if srv < 0:
				for i in spots:
					srv = i
					break
				_server = srv
			if _brains.has(srv) and _serve_t <= 0.0 and _brains[srv].ready:
				_serve(_player(srv))
		"fly":
			_fly(delta)
		"wait":
			_dead_t -= delta
			if _dead_t <= 0.0:
				_award(_hitter_i, "lost")
		"dead":
			_dead_t -= delta
			_dead_motion(delta)
			if _dead_t <= 0.0:
				_state = "idle"
				_ball.visible = false
				hits = 0
				_serve_t = 1.2
	_ball.global_position = _pos
	var gs := _ground(_pos.x, _pos.z)
	_shadow.visible = _ball.visible
	_shadow.global_position = Vector3(_pos.x, gs + 0.01, _pos.z)


func _fly(delta: float) -> void:
	_since += delta
	var n := maxi(1, int(round(delta / STEP)))
	var h := delta / n
	for s in n:
		_vel = step_vel(_vel, h)
		_pos += _vel * h
		var g := _ground(_pos.x, _pos.z) + ball_r
		if _pos.y <= g:
			_pos.y = g
			_bounces += 1
			Sfx.play_on(game.player, "step_grass", -12.0, 2.6)
			if _bounces == 1 and not in_lines(_pos):
				_decide(_target_i, "out")  # lyönti rajojen yli: piste kohteelle
				return
			if _bounces >= 2:
				_decide(_hitter_i, "bounce")  # kaksi pomppua: piste lyöjälle
				return
			_vel = Vector3(_vel.x * BOUNCE_F, -_vel.y * BOUNCE_E, _vel.z * BOUNCE_F)
	if _bounces >= 1 and not in_field(_pos, 1.0):
		_decide(_hitter_i, "away")  # karkasi kentältä
		return
	if _since > LOST_T:
		_decide(_hitter_i, "lost")
		return
	var pr := predict()
	var land: Vector3 = pr[0]
	_ring.visible = _target_i == game.player_index and active and _bounces == 0
	_ring.global_position = Vector3(land.x, _ground(land.x, land.z) + 0.02, land.z)
	_ring.scale = Vector3.ONE * 0.5
	# Tietokoneen kohde konttaa niin, että häntä on pallon tulokohdassa, takapuoli lyöjää kohti.
	if _brains.has(_target_i):
		var tb: CharacterBody3D = game.crew[_target_i]
		var meet: Vector3 = pr[1]
		var hb: CharacterBody3D = game.crew[_hitter_i]
		var back := Vector3(hb.global_position.x - meet.x, 0, hb.global_position.z - meet.z).normalized()
		var br: Brain = _brains[_target_i]
		# Häntäluun etäisyys vartalon keskeltä riippuu rungosta (tukevalla kauempana): lapa tulokohtaan.
		var coc := coccyx_pos(tb) - tb.global_position
		var reach_back := Vector2(coc.x, coc.z).dot(Vector2(_back(tb).x, _back(tb).z)) + BLADE_C * 0.8
		br.goal = meet - back * reach_back
		br.face = br.goal - back * 3.0
		(br as CrawlBrain).precise = true
		if debug:
			_dbg_min = minf(_dbg_min, _pos.distance_to(coccyx_pos(tb)))
		if _will_hit and not _hit_done.get(tb, false) and _quality(tb) > 0.0:
			_start_swing(tb)
			_hit_done[tb] = true
			_hit(_player(_target_i), _quality(tb))
			return
	# Läimäyksen osuva osa: oma pelaaja ja (verkossa) tämän koneen ohjaamat.
	for b in _swing.keys():
		var k := _swing_k(b)
		if k < HIT_FROM or k > HIT_TO or _hit_done.get(b, false):
			continue
		var pl := _player_of(b)
		if pl.is_empty() or pl.i != _target_i or not _owns(pl.i) or _brains.has(pl.i):
			continue
		var q := _quality(b)
		if q > 0.0:
			_hit_done[b] = true
			_hit(pl, q)
			return


func _player_of(b: CharacterBody3D) -> Dictionary:
	for pl in players:
		if pl.body == b:
			return pl
	return {}


## Pallo maahan: piste voittajalle w. Ratkaisee kohteen ohjaaja (tai host tietokoneen kohteesta), muut odottavat viestiä.
func _decide(w: int, why: String) -> void:
	_ring.visible = false
	if debug and _brains.has(_target_i):
		var tb: CharacterBody3D = game.crew[_target_i]
		print("majava: %s ei lyönyt (%s): lähin %.2f m häntäluusta, lyö=%s, tavoitteesta %.2f m, häntäluu %s pallo %s" % [
			Porukka.CREW[_target_i].name, why, _dbg_min, _will_hit, tb.global_position.distance_to(_brains[_target_i].goal),
			coccyx_pos(tb), _pos])
	_dbg_min = INF
	if _owns(_target_i) or not spots.has(_target_i):
		_award(w, why)
		game.mp.send({"t": msg + "_miss", "r": _rally, "n": hits, "w": w, "why": why})
	else:
		_state = "wait"
		_dead_t = 2.5


func _on_miss(d: Dictionary) -> void:
	if not session or int(d.r) != _rally or not _state in ["fly", "wait"]:
		return
	hits = int(d.n)
	_award(int(d.get("w", _hitter_i)), String(d.get("why", "lost")))


func _award(w: int, why: String) -> void:
	last_point = {"w": w, "why": why, "hitter": _hitter_i, "target": _target_i}
	_drop_ball()
	var loser := _target_i if w == _hitter_i else _hitter_i
	if w >= 0:
		scores[w] = int(scores.get(w, 0)) + 1
		_server = w
	_serve_t = 1.5
	var wn: String = Porukka.CREW[w].name if w >= 0 else "?"
	var reason: String = {"out": "lyönti meni yli rajojen", "bounce": "pallo pomppasi kahdesti",
		"away": "pallo karkasi kentältä", "lost": "pallo jäi lyömättä"}.get(why, "")
	if hits > record:
		_set_record(hits)
		game.toast("Uusi ennätys: %d lyönnin ralli! Piste: %s (%s)." % [hits, wn, reason], 4.0)
		Sfx.play("pickup", -8.0, 1.2)
	else:
		game.toast("Piste: %s (%s). %s" % [wn, reason, score_text()], 3.0)
	var lp := _player(loser)
	if not lp.is_empty() and not _human(lp.i):
		_say(lp, lines_miss[hits % lines_miss.size()])
	if w >= 0 and int(scores[w]) >= WIN:
		game.toast("%s voitti majavapallon erän %s!" % [wn, score_text()], 5.0)
		Sfx.play("win_small", -6.0)
		scores.clear()


func score_text() -> String:
	var parts: Array[String] = []
	for i in spots:
		parts.append("%s %d" % [Porukka.CREW[i].name, int(scores.get(i, 0))])
	return " – ".join(parts)


## Osallistujat ja pisteet kaikille (pallopeli.gd _commit + pisteet).
func _commit() -> void:
	_sync_players()
	var o := {}
	for i in spots:
		o[str(i)] = spots[i]
	var sc := {}
	for i in scores:
		sc[str(i)] = scores[i]
	game.mp.send({"t": msg + "_state", "on": session, "s": o, "rec": record, "h": hits, "sc": sc, "srv": _server})


func _apply_state(d: Dictionary) -> void:
	super._apply_state(d)
	scores.clear()
	for k in d.get("sc", {}):
		scores[int(k)] = int(d.sc[k])
	_server = int(d.get("srv", _server))


func _remove(i: int) -> void:
	super._remove(i)
	if not session:
		scores.clear()
		_server = -1


func _add_human(i: int) -> void:
	var was := session
	super._add_human(i)
	if not was:
		scores.clear()
		_server = i
		_serve_t = 1.5


func prompt() -> String:
	var s := "Majavapallo · %s · " % score_text()
	var e: String = Settings.cap("interact")
	match _state:
		"idle":
			if _server == game.player_index or not spots.has(_server):
				s += "%s syötä lanteilla" % e
			else:
				s += "syöttää %s" % Porukka.CREW[_server].name
		"fly":
			s += ("%s heilauta lanteita (sinun vuoro)" if _target_i == game.player_index else "%s heilauta lanteita") % e
		_:
			s += "piste"
	return s + " · %s lopeta" % Settings.cap("mount")
