extends Node3D
## Hahmo: MPFB/MakeHuman-rungot (mpfb_rig.gd) ja Quaterniuksen Universal Animation Library (CC0) -animaatiot.
## Kasvot -Z-suuntaan. Animaatiota edistetään käsin, jotta luiden ohitukset (polkeminen, potku,
## kumara) voidaan lisätä animaation päälle samassa ruudussa.

const ANIM_FILE := "res://assets/characters/UAL1_Standard.glb"
const REST_HEIGHT := 1.8
const Mpfb := preload("res://scripts/mpfb_rig.gd")
const Parta := preload("res://scripts/parta.gd")
const Vaatteet := preload("res://scripts/vaatteet.gd")
const Kampaus := preload("res://scripts/kampaus.gd")
const MPFB_HAIR_SHADER := "res://shaders/mpfb_hair.gdshader"
const MPFB_CLOTH_SHADER := "res://shaders/mpfb_paita.gdshader"
const MPFB_SKIN_SHADER := "res://shaders/mpfb_skin.gdshader"

static var _lib: AnimationLibrary

var skeleton: Skeleton3D
var anim: AnimationPlayer
var model: Node3D
var body_mat: ShaderMaterial
const Pyyhkeet := preload("res://scripts/pyyhkeet.gd")
const Ilmeet := preload("res://scripts/ilmeet.gd")
const FACE_DIST := 9.0  # kasvot rakennetaan, kun kamera tulee näin lähelle (m)
var ilmeet: Node = null  # kasvot (ilmeet.gd), kun look.kasvot ja kamera on käynyt lähellä
## Pyyhe lanteilla (pyyhkeet.gd): pyyhkeen omistajan indeksi tai -1. Säilyy ulkonäön vaihdossa (restyle).
var towel := -1:
	set(v):
		if v != towel:
			towel = v
			_dress_towel()
var _towel_mi: MeshInstance3D
var _want_face := false
static var _face_frame := -1  # yhdet kasvot ruudussa: verkkojen rakennus vie kymmeniä millisekunteja
## Perusilme (ilmeet.gd ILMEET), esim. "nukkuu"; voimassa myös, jos kasvot tehdään vasta myöhemmin.
var mood := "neutraali":
	set(v):
		if v != mood:
			mood = v
			if ilmeet != null:
				ilmeet.aseta(v)
var body_mi: MeshInstance3D  # MPFB-hahmon vartalon verkko
var top_mi: MeshInstance3D  # näkyvä paita tai yläosa (Shirt_*), null jos ylävartalo on paljas
var pants_mi: MeshInstance3D  # näkyvät housut (Pants_*), null ilman housuja
var shoe_type := "paljas"
var _mpfb_kind := ""
var naked := false  # MPFB: ilman housuja (mpfb_pants "none"), sukuelimet näkyvissä
var press_boxes: Array = []  # istuimen kontaktilaatikot (normipäivä); tässä pelissä aina tyhjä, _gen_seat arvioi lantiosta
var _scale := 1.0

var _overrides := {}  # luu -> [akseli hahmon avaruudessa, kulma]
var _grips := {}  # "_r"/"_l" -> {sormiluu: Quaternion} (ote.gd)
var _ik := {}  # nimi -> [luu a, luu b, luu c, kohde, polvi/kyynärpää-suunta, loppuluun lisäkierto] (hahmon avaruudessa)
var _current := ""


## look: model ("male"/"female"), paita, housut, kengät, iho, hiukset, hair_color, beard, height (m), shine (0..1) ja
## vartalo (belly, bulk; mpfb_rig.gd kind_for valitsee rungon).
func setup(look: Dictionary) -> void:
	_want_face = look.get("kasvot", false)
	if not is_in_group(Ilmeet.RYHMA):
		add_to_group(Ilmeet.RYHMA)
	_setup_mpfb(look)


## MPFB/MakeHuman-hahmo (mpfb_rig.gd, samat rungot kuin Normipäivä-Vaalassa): valmis runko, paita, housut, kengät ja hiukset
## glb:ssä; tässä valitaan näkyvät osat ja sävytetään ne look-arvoilla. Luunimet ovat kuten Quaterniuksella.
## Paljas vartalo (mpfb_shirt/mpfb_pants "none", barefoot): jalkaterät ja sukuelimet lisäosina (Mpfb.extras, <tyyppi>_lisa.glb).
func _setup_mpfb(look: Dictionary) -> void:
	var kind := Mpfb.available(Mpfb.kind_for(look))
	_mpfb_kind = kind
	_gen_chains = []
	top_mi = null
	pants_mi = null
	shoe_type = String(look.get("shoe", "paljas" if look.has("sleeve_x") and float(look.sleeve_x) < 0.0 else "lenkkari"))
	var barefoot: bool = look.get("barefoot", false) or shoe_type == "paljas"
	var height := float(look.get("height", REST_HEIGHT))
	model = Mpfb.instantiate(kind)
	add_child(model)
	model.rotation.y = PI
	model.scale = Vector3.ONE * (height / float(Mpfb.HEIGHT[kind]))
	_scale = model.scale.y
	var sole: Dictionary = Mpfb.SOLE[kind]
	model.position.y = float(sole[""]) * _scale
	skeleton = model.find_children("*", "Skeleton3D")[0]
	body_mat = ShaderMaterial.new()
	var parts := Mpfb.meshes(skeleton)
	var kenka_mi: MeshInstance3D = null
	var hair_color: Color = look.get("hair_color", Color(0.25, 0.18, 0.12))
	var skin: Color = look.get("skin", Color(1.0, 0.95, 0.92))
	var bare_top: bool = look.has("sleeve_x") and float(look.sleeve_x) < 0.0
	var bikini: bool = look.get("string_bikini", false)
	# Bikinit: naisilla oikeat bikinit (kolmiokupit, olkaimet, matala alaosa), miehillä toppi ja alaosa.
	var bikini_parts := bikini and kind.begins_with("f_")
	var shirt_kind := String(look.get("mpfb_shirt", "none" if bare_top else "bikini" if bikini_parts else "tube" if (bikini or look.has("tube_y")) else "long" if (look.has("tracksuit") or look.has("flannel")) else "short"))
	var pants_kind := String(look.get("mpfb_pants", "bikini" if bikini_parts else "brief" if bikini else "short" if look.has("shorts_y") else "long"))
	var hair_name: String = Mpfb.HAIR.get(String(look.get("hair", "Hair_SimpleParted")), "")
	var kampaus := Kampaus.valitse(look, kind)
	if kampaus != "":
		hair_name = Kampaus.malli(kampaus)
	var shoe_n: int = -1 if barefoot else Mpfb.SHOE.get(shoe_type, 5)
	if not barefoot:
		model.position.y -= float(Mpfb.SHOE_DROP.get(shoe_n, 0.0)) * _scale
	for nm: String in parts:
		var mi: MeshInstance3D = parts[nm]
		var show := true
		if nm.begins_with("short") or nm.begins_with("long") or nm.begins_with("bob") or nm.begins_with("ponytail") or nm.begins_with("braid") or nm.begins_with("afro"):
			show = nm == hair_name
			if show:
				_mpfb_hair(mi, hair_color)
		elif nm.begins_with("shoes"):
			show = nm == "shoes%02d" % shoe_n
			if show:
				_mpfb_tint(mi, look.get("shoes", Color(0.12, 0.1, 0.1)), 0.7)
				kenka_mi = mi
		elif nm.begins_with("Shirt_"):
			show = nm == "Shirt_" + shirt_kind and shirt_kind != "none"
			if show:
				_mpfb_cloth(mi, look.get("shirt", Color(0.5, 0.5, 0.5)), look)
				top_mi = mi
		elif nm.begins_with("Pants_"):
			show = nm == "Pants_" + pants_kind and pants_kind != "none"
			if show:
				pants_mi = mi
				_mpfb_cloth(mi, (look.tracksuit.b if look.has("tracksuit") else look.get("pants", Color(0.2, 0.25, 0.4))), look)
		elif nm == "Body":
			body_mi = mi
			_mpfb_skin(mi, skin, look, kind, barefoot)
		elif nm.begins_with("eyebrow"):
			_mpfb_hair(mi, hair_color)
		elif nm.begins_with("eyelashes"):
			_mpfb_hair(mi, hair_color.darkened(0.5))
		elif nm == "low-poly":
			if look.get("kasvot", false):  # silmät, joiden katse kääntyy (katse.gd)
				var sm := ShaderMaterial.new()
				sm.shader = load("res://shaders/mpfb_silma.gdshader")
				sm.set_shader_parameter("tex", Mpfb.texture_for(Mpfb.mesh_key(mi), _mpfb_kind))
				sm.set_shader_parameter("iiris", look.get("silmat", _iiris(hair_color, skin)))
				mi.material_override = sm
			else:
				_mpfb_tint(mi, Color.WHITE, 0.25)
		mi.visible = show
	naked = pants_kind == "none"
	if kampaus != "":
		Kampaus.pue(self, kampaus)
	# Paita ja pitkät housut istuviksi (vaatteet.gd): helma, pääntie, saumat ja lahkeet kengän päälle.
	Vaatteet.pue(self, top_mi if shirt_kind in ["short", "long"] else null, pants_mi if pants_kind in ["long", "short"] else null, kenka_mi, look)
	# Paljas vartalo (mökillä, saunassa, uidessa): jalkaterät ilman kenkiä ja sukuelimet ilman housuja: miehillä MakeHumanin
	# apugeometria roikkuvine luuketjuineen (_drape_genitals), naisilla rungon pinnasta muotoiltu häpy. Lisäosat samalla
	# luurangolla (Mpfb.extras), iho samalla tekstuurilla ja sävyllä kuin runko.
	var lisa := Mpfb.extras(kind)
	for nm: String in ["Feet", "Genitals"]:
		if not lisa.has(nm) or (nm == "Feet" and not barefoot) or (nm == "Genitals" and (pants_kind != "none" or not look.get("genitals", true))):
			continue
		var e: Array = lisa[nm]
		var emi := MeshInstance3D.new()
		emi.name = nm
		emi.mesh = e[0]
		emi.skin = e[1]
		emi.transform = e[2]
		if nm == "Genitals":
			for cd: Dictionary in emi.mesh.get_meta("gen_chains", []):
				var gi := Mpfb.add_genital_chain(skeleton, emi.skin, cd.names)
				if gi.size() >= 2:
					var penis := String(cd.names[0]).begins_with(Mpfb.GEN_BONE + "p")
					_gen_chains.append({"bones": gi, "rad": cd.rad, "seg": cd.seg, "stiff": cd.stiff, "dir": cd.dir,
						"front": cd.front, "p": PackedVector3Array(), "prev": PackedVector3Array(), "root": Vector3.INF,
						"back": GEN_BACK_P if penis else GEN_BACK})
		skeleton.add_child(emi)
		emi.skeleton = emi.get_path_to(skeleton)
		if nm == "Feet" or kind.begins_with("f_"):
			emi.material_override = body_mi.material_override  # sama verkko ja UV kuin rungolla
			continue
		var d := StandardMaterial3D.new()
		d.albedo_color = (skin * Color(0.78, 0.6, 0.55)).lerp(Color(0.62, 0.4, 0.36), 0.25)
		d.roughness = 0.62
		emi.material_override = d
	var q: int = Settings.get_v("quality")
	if q <= 1:
		for gi in model.find_children("*", "GeometryInstance3D", true, false):
			(gi as GeometryInstance3D).visibility_range_end = [60.0, 90.0][q]
	anim = AnimationPlayer.new()
	model.add_child(anim)
	anim.add_animation_library("", Mpfb.library(kind, model, skeleton, _library))
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	play("Idle", 0.0)
	anim.seek(randf() * 2.0, true)


## Vartalon iho: tekstuuri ja sävy kuten _mpfb_tint ja maltillinen karvoitus (häpy, vana, harva rinta, sääret,
## kyynärvarret; naisilla vain häpykarvat; shaders/mpfb_skin.gdshader). look.body_hair_amt ohittaa määrän (0 = ei karvoja).
func _mpfb_skin(mi: MeshInstance3D, color: Color, look: Dictionary, kind: String, barefoot: bool) -> void:
	var sm := ShaderMaterial.new()
	sm.shader = load(MPFB_SKIN_SHADER)
	sm.set_shader_parameter("albedo_tex", Mpfb.texture_for(Mpfb.mesh_key(mi), _mpfb_kind))
	sm.set_shader_parameter("tint", color)
	var amt := float(look.get("body_hair_amt", 1.0))
	sm.set_shader_parameter("hair_amt", amt)
	sm.set_shader_parameter("hair_mask", Mpfb.hair_mask(kind, mi))
	if barefoot:
		sm.set_shader_parameter("tone_fix", Mpfb.foot_tone(kind, mi))  # paljaat jalkaterät nilkan sävyyn
	if amt > 0.0:
		var hc: Color = look.get("body_hair", (look.get("hair_color", Color(0.25, 0.18, 0.12)) as Color).darkened(0.3))
		sm.set_shader_parameter("hair_color", hc)
	if look.get("beard", false) and not kind.begins_with("f_"):
		sm.set_shader_parameter("beard_mask", Parta.mask(kind, mi))
		sm.set_shader_parameter("beard_amt", float(look.get("beard_amt", 1.0)))
		sm.set_shader_parameter("beard_color", (look.get("hair_color", Color(0.25, 0.18, 0.12)) as Color).darkened(0.35))
	mi.material_override = sm
	body_mat = sm


## Iiriksen väri, kun ulkonäössä ei ole avainta "silmat": MPFB:n silmätekstuurin iiris on tummanpunainen. Tummalla iholla ja
## noin joka toisella tummatukkaisella ruskea, muilla sininen, harmaa tai vihertävä; samalla hahmolla aina sama.
static func _iiris(tukka: Color, iho: Color) -> Color:
	const VAALEAT := [Color(0.22, 0.32, 0.42), Color(0.24, 0.29, 0.33), Color(0.27, 0.3, 0.31), Color(0.25, 0.29, 0.22)]
	const RUSKEA := Color(0.26, 0.15, 0.08)
	var h := hash("%s %s" % [tukka.to_html(false), iho.to_html(false)])
	if iho.get_luminance() < 0.6 or (tukka.v < 0.3 and h % 2 == 0):
		return RUSKEA
	return VAALEAT[(h / 2) % VAALEAT.size()]


## Ihon, silmien ja kenkien materiaali: jaettu tekstuuri kerrotaan värillä. rough >= 0 ohittaa karheuden.
func _mpfb_tint(mi: MeshInstance3D, color: Color, rough: float) -> void:
	var d := StandardMaterial3D.new()
	d.albedo_texture = Mpfb.texture_for(Mpfb.mesh_key(mi), _mpfb_kind)
	d.albedo_color = color
	d.roughness = rough if rough >= 0.0 else 0.62
	mi.material_override = d


## Paita ja housut: umpinainen kangas (sävy look-värissä), kiilto look.shine mukaan, tuulipuvun raidat varjostimessa.
func _mpfb_cloth(mi: MeshInstance3D, color: Color, look: Dictionary) -> void:
	var sm := ShaderMaterial.new()
	sm.shader = load(MPFB_CLOTH_SHADER)
	sm.set_shader_parameter("paita", 0)
	sm.set_shader_parameter("color", color)
	sm.set_shader_parameter("rough", lerpf(0.88, 0.3, clampf(float(look.get("shine", 0.0)), 0.0, 1.0)))
	if look.get("stripes", false) and look.has("stripe_color"):
		sm.set_shader_parameter("stripes", 1.0)
		sm.set_shader_parameter("stripe_color", look.stripe_color)
		sm.set_shader_parameter("triple", 1.0 if look.get("triple_stripe", false) else 0.0)
	mi.material_override = sm


## Hiukset ja kulmat: tekstuurin kirkkaus antaa suortuvat, väri tulee look-arvosta.
func _mpfb_hair(mi: MeshInstance3D, color: Color) -> void:
	var sm := ShaderMaterial.new()
	sm.shader = load(MPFB_HAIR_SHADER)
	sm.set_shader_parameter("tex", Mpfb.texture_for(Mpfb.mesh_key(mi), _mpfb_kind))
	sm.set_shader_parameter("color", color)
	mi.material_override = sm


## Uusi ulkonäkö paikallaan (pelaajan asun vaihto, looks.gd restyle_player): malli vaihdetaan, mutta tämä solmu,
## sen lapset (kassit) ja luiden ohitukset ja IK-ketjut säilyvät, joten viittaukset hahmoon pysyvät voimassa.
## Luihin kiinnitetyt (attach) lähtevät mallin mukana; kutsuja lisää ne uudelleen.
func restyle(look: Dictionary) -> void:
	var cur := _current
	var spd := anim.speed_scale if anim != null else 1.0
	var pos := anim.current_animation_position if anim != null and anim.is_playing() else 0.0
	var layers := 0
	for mi in model.find_children("*", "VisualInstance3D", true, false):
		layers = (mi as VisualInstance3D).layers
		break
	remove_child(model)
	model.free()
	_current = ""
	setup(look)
	if layers != 0 and layers != 1:
		for mi in model.find_children("*", "VisualInstance3D", true, false):
			(mi as VisualInstance3D).layers = layers
	_dress_towel()
	if cur != "":
		play(cur, 0.0, spd)
		anim.seek(pos, true)


func play(anim_name: String, blend := 0.2, speed := 1.0) -> void:
	if _current == anim_name:
		anim.speed_scale = speed
		return
	_current = anim_name
	anim.speed_scale = speed
	anim.play(anim_name, blend)


## Sama animaatio alusta (esim. kirveen isku uudestaan).
func restart(anim_name: String, blend := 0.1, speed := 1.0) -> void:
	_current = anim_name
	anim.speed_scale = speed
	anim.play(anim_name, blend)
	anim.seek(0.0, true)


func current() -> String:
	return _current


func anim_length(anim_name: String) -> float:
	return anim.get_animation(anim_name).length


## Kiertää luuta hahmon omassa avaruudessa (esim. Vector3.RIGHT = eteen/taakse heilautus) animaation päälle.
## Yläosa pois ja takaisin (striptease.gd): paita tai yläosa piiloon.
func set_top_visible(v: bool) -> void:
	if top_mi != null:
		top_mi.visible = v


## Housut pois ja takaisin (striptease.gd: housujen alla stringi, stringi.gd).
func set_pants_visible(v: bool) -> void:
	if pants_mi != null:
		pants_mi.visible = v


## Vaatekappaleen väri (paita tai housut, _mpfb_cloth), heitettävän kappaleen sävyksi.
static func cloth_color(mi: MeshInstance3D, fallback: Color) -> Color:
	if mi != null and mi.material_override is ShaderMaterial:
		var c: Variant = (mi.material_override as ShaderMaterial).get_shader_parameter("color")
		if c is Color:
			return c
	return fallback


func set_override(bone: String, axis: Vector3, angle: float) -> void:
	_overrides[bone] = [axis, angle]


func clear_overrides() -> void:
	_overrides.clear()


## Kaksiniveinen IK: ketju a -> b -> c (esim. reisi, sääri, jalkaterä) kurottaa c:n kohteeseen,
## taipuen pole-pisteen suuntaan. Kohde ja pole hahmon avaruudessa; päivitetään joka ruutu.
## twist: loppuluun (käsi, jalkaterä) lisäkierto hahmon avaruudessa ratkaisun jälkeen (esim. kämmen reiden suuntaan).
func set_ik(chain: String, a: String, b: String, c: String, target: Vector3, pole: Vector3, twist := Basis()) -> void:
	_ik[chain] = [a, b, c, target, pole, twist]


## Loppuluun (käsi, jalkaterä) asento suoraan hahmon avaruudessa painolla w (0 = IK:n tulos, 1 = orient), kun
## suhteellinen kierto (twist) vaihtelisi kyynärvarren asennon mukana. Kutsu set_ik:n jälkeen.
func set_ik_orient(chain: String, orient: Basis, w: float) -> void:
	if _ik.has(chain):
		var c: Array = _ik[chain]
		c.resize(8)
		c[6] = orient
		c[7] = w


func clear_ik() -> void:
	_ik.clear()
	for lr: String in _grips.keys():
		clear_grip(lr)


## Sormet otteeseen (ote.gd); animaatio ei liikuta sormiluita, joten irrotus palauttaa ne lepoon.
func set_grip(lr: String, rots: Dictionary) -> void:
	_grips[lr] = rots


func clear_grip(lr: String) -> void:
	for bi: int in _grips.get(lr, {}):
		skeleton.set_bone_pose_rotation(bi, skeleton.get_bone_rest(bi).basis.get_rotation_quaternion())
	_grips.erase(lr)


## Käsi irti: IK ja ote pois.
func release_arm(lr: String) -> void:
	_ik.erase("arm" + lr)
	clear_grip(lr)


## Luun paikka tämän solmun avaruudessa.
func bone_position(bone: String) -> Vector3:
	var p := skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
	return (model.transform * skeleton.transform * p)


## Kiinnittää solmun luuhun; offset hahmon avaruudessa lepoasennosta, pysyy pystyssä lepoasennossa.
func attach(bone: String, node: Node3D, offset: Vector3) -> BoneAttachment3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skeleton.add_child(ba)
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone(bone))
	var inv_model := (model.transform * skeleton.transform).affine_inverse()
	var target := rest.origin + (inv_model.basis * offset)
	if _mpfb_kind != "":
		target += Mpfb.attach_shift(skeleton, bone, _mpfb_kind)
	node.transform = Transform3D(rest.basis.inverse() * inv_model.basis, rest.basis.inverse() * (target - rest.origin))
	ba.add_child(node)
	return ba


## Kaukana tai piilossa olevat hahmot päivittyvät harvemmin (luuston animaatio ja IK ovat kalliita: kylässä on
## 130-190 hahmoa): kertynyt aika ajetaan kerralla, joten animaatio ei hidastu. Lähellä joka ruutu.
const LOD_STEPS := [[35.0, 1], [80.0, 2], [160.0, 4], [INF, 8]]
static var _cam_frame := -1
static var _cam_pos := Vector3.INF
var _pending := 0.0
var _phase := -1


func _lod_interval() -> int:
	var f := Engine.get_process_frames()
	if f != _cam_frame:
		_cam_frame = f
		var cam := get_viewport().get_camera_3d()
		_cam_pos = cam.global_position if cam != null else Vector3.INF
	if _cam_pos == Vector3.INF:
		return 1
	var d := global_position.distance_to(_cam_pos)
	for st in LOD_STEPS:
		if d < st[0]:
			return st[1]
	return 8


func _dress_towel() -> void:
	if is_instance_valid(_towel_mi):
		_towel_mi.queue_free()
	_towel_mi = Pyyhkeet.wrap(self, towel) if towel >= 0 and naked else null
	var g := skeleton.get_node_or_null("Genitals") as Node3D
	if g != null:
		g.visible = _towel_mi == null


## Hetkellinen ilme tapahtumaan (ilmeet.gd ILMEET), jos hahmolla on kasvot.
func express(ilme: String, secs: float) -> void:
	if ilmeet != null:
		ilmeet.hetki(ilme, secs)


func _make_face() -> void:
	if _face_frame == Engine.get_process_frames():
		return
	_face_frame = Engine.get_process_frames()
	_want_face = false
	if ilmeet == null and DisplayServer.get_name() != "headless":  # ilman piirtoa verkkoja ei voi lukea
		ilmeet = Ilmeet.liita(self)
		if ilmeet != null:
			ilmeet.aseta(mood, 1.0, true)


func _process(delta: float) -> void:
	if anim == null:
		return
	_pending += delta
	if not is_visible_in_tree():
		_pending = minf(_pending, 2.0)  # piilossa ei päivitetä; näkyviin tullessa animaatio jatkuu luontevasti
		return
	var every := _lod_interval()
	if _want_face and (Settings.taso() >= 2 or not Settings.kevyt()) and global_position.distance_to(_cam_pos) < FACE_DIST:
		_make_face()
	if every > 1:
		if _phase < 0:
			_phase = get_instance_id() % 8
		if (Engine.get_process_frames() + _phase) % every != 0:
			return
	delta = _pending
	_pending = 0.0
	# Luut, joilla ei ole animaatioraitaa, eivät nollaudu itsestään: palautetaan lepoon ennen animaatiota.
	for bone in _overrides:
		var bi := skeleton.find_bone(bone)
		skeleton.set_bone_pose_rotation(bi, skeleton.get_bone_rest(bi).basis.get_rotation_quaternion())
	# IK-ketjujen luiden paikat lepoon: animaatiossa ei ole niille paikkaraitoja, joten virhe ei saa kertyä.
	for chain in _ik:
		for bn in _ik[chain].slice(0, 3):
			var bj := skeleton.find_bone(bn)
			skeleton.set_bone_pose_position(bj, skeleton.get_bone_rest(bj).origin)
			skeleton.set_bone_pose_scale(bj, Vector3.ONE)
	anim.advance(delta)
	var to_skel := (model.transform * skeleton.transform).basis.inverse()
	for bone in _overrides:
		var o: Array = _overrides[bone]
		if is_zero_approx(o[1]):
			continue
		var i := skeleton.find_bone(bone)
		var parent := skeleton.get_bone_parent(i)
		var parent_rot := skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
		var axis: Vector3 = (to_skel * o[0]).normalized()
		var q := Quaternion(axis, o[1])
		skeleton.set_bone_pose_rotation(i, parent_rot.inverse() * q * parent_rot * skeleton.get_bone_pose_rotation(i))
	_apply_ik()
	for lr: String in _grips:
		for bi: int in _grips[lr]:
			skeleton.set_bone_pose_rotation(bi, _grips[lr][bi])
	_drape_genitals(delta)


## Löysät, roikkuvat sukuelimet (Mpfb.GEN_CHAINS: penis ja kivespussi omina luuketjuinaan): ketjun nivelet simuloidaan
## maailmassa (verlet, painovoima, vaimennus GEN_DAMP) tyven seuratessa lantiota, joten ne heilahtavat liikkeessä ja
## roikkuvat aina alaspäin. Rajoitteet: nivelväli, taivutusjäykkyys (suunta kohti edellistä nivelväliä, tyvessä lantion
## lepoasennon roikkumissuunta), ei taakse vartalon sisään (lepoasennon linjaa GEN_BACK, penis GEN_BACK_P pidemmälle) ja istuimen pinta
## (nivelen säde + GEN_CLEAR, väli kattaa lauteen pyyhkeen). Istuin kontaktilaatikoista (press_boxes, Pose.sit) tai
## ilman niitä lantion luusta GEN_SEAT_HIP alas (= Pose.HIP_OVER_SEAT), kun reidet ovat taivutettuina yli GEN_SIT.
const GEN_H := 1.0 / 60.0
const GEN_DAMP := 0.95
const GEN_REBASE := 4.0  # m: simuloinnin origo siirtyy luurangon luo, kun tämä ylittyy (_gen_chain)
const GEN_ITER := 2
const GEN_BACK := 0.01
## Penis saa heilahtaa taaksepäin reisien väliin 10 cm lepolinjan taakse (pussi pysyy lepolinjallaan, GEN_BACK). 1 cm:n
## raja (kuten pussilla) pysäytti heilahduksen taakse noin 12°:een, nyt noin 35° (eteen noin 59°).
const GEN_BACK_P := 0.1
const GEN_CLEAR := 0.014
const GEN_SEAT_HIP := 0.1
const GEN_SIT := deg_to_rad(60.0)
const GEN_LIFT := 0.03  # istuessa ketjun tyvi saa nousta näin paljon istuimen yläpuolelle (tyven pinta lantiossa venyy)
## Reidet pehmeänä kosketuksena (_gen_reisivoima): nivel, joka on reiden kappaleen (Lapimenot.parts, säde lihan sisällä)
## sisällä (säde + GEN_THIGH_R nivelen säteestä + GEN_THIGH_PAD), saa ulospäin jousivoiman GEN_THIGH_K syvyyden mukaan
## ja pintaa kohti oleva nopeus vaimenee (GEN_THIGH_DAMP). Voima lisätään liikkeeseen painovoiman tapaan, ei siirtona,
## joten heilunta pysyy sileänä (kova siirto taisteli nivelvälin ja jäykkyyden kanssa ja sai ketjun hytkymään). Reiden
## yläpäässä (GEN_THIGH_FROM pituudesta) säde kapenee GEN_THIGH_TOP-kertaiseksi, koska pussi on reisien välissä. Työntö ei
## vie taaksepäin reisien väliin piiloon: suunnasta poistetaan taaksepäin osoittava osa.
const GEN_THIGH_PAD := 0.006
const GEN_THIGH_FROM := 0.15
const GEN_THIGH_TOP := 0.75
const GEN_THIGH_R := 0.5
const GEN_THIGH_K := 2500.0  # 1/s²: 1 cm syvyys = 25 m/s² ulospäin
const GEN_THIGH_DAMP := 0.4  # osuus pintaa kohti olevasta nopeudesta, joka vaimenee askeleella
var _gen_chains: Array = []
## Istuimen reunat (klonkku_game.gd): maailman tasoja, normaali osoittaa laudalta pois vapaaseen tilaan. Nivel on vapaa
## (ei nojaa istuimeen), kun se on kaikkien tasojen positiivisella puolella: yksi taso = istuimen etureuna, kaksi
## vastakkaista = rako laudassa (pussi roikkuu lauteen raosta). Reunoissa laudan paksuuden (GEN_LAUTA) verran seinää ja
## pyöristetty kulma (_gen_reunat). Tyhjä = istuin jatkuu joka suuntaan (ennen).
var gen_reunat: Array = []
## Penis noudattaa reunoja (oletus). false: vain pussi roikkuu raosta, ja penikselle istuin jatkuu joka suuntaan, jottei
## raon reunalla lepäävä penis valu rakoon (klonkku: tyvi vain 1 cm raon etureunasta).
var gen_reunat_penis := true
const GEN_LAUTA := 0.035  # laudan paksuus: reunan seinä ulottuu pinnasta näin syvälle
const GEN_REUNA_VALI := 0.004  # väli reunan seinään ja kulmaan (raossa ei ole pyyhettä, toisin kuin GEN_CLEAR)


## Isku sukuelimeen (klonkku_game.gd napautus): nopeuden muutos dv (m/s, maailmassa) ketjulle i (0 penis, 1 pussi),
## tyvestä kärkeen kasvaen (tyvi on kiinni lantiossa). Verletin edellisiä paikkoja siirretään, joten isku näkyy
## seuraavassa askeleessa ja vaimenee kuten muukin heilunta.
func gen_isku(i: int, dv: Vector3) -> void:
	if i < 0 or i >= _gen_chains.size():
		return
	var c: Dictionary = _gen_chains[i]
	var pv: PackedVector3Array = c.get("lprev", PackedVector3Array())
	var n := pv.size() - 1
	if n < 1:
		return
	var h: float = c.get("h", GEN_H)
	for k in range(1, n + 1):
		pv[k] -= dv * h * (float(k) / n)
	c.lprev = pv


func _drape_genitals(delta: float) -> void:
	if _gen_chains.is_empty():
		return
	# Ruudun aika jaetaan yhtä pitkiin, enintään GEN_H:n mittaisiin askeliin (verletin nopeus aikakorjataan), joten
	# simulointi kulkee ajan tahdissa kaikilla ruudunpäivitysnopeuksilla eikä hytki. Aiemmin askeleet olivat aina GEN_H
	# (ceil(delta / GEN_H) kpl), joten yli 60 Hz:n näytöllä simulointi kulki nopeammin kuin aika, ja kiinteällä askeleella
	# jäännöksineen 120 Hz:n ruutu sai vuorotellen 0 ja 1 askelta (hytkyi). 30 fps:n video: 2 askelta à 1/60 s kuten ennen.
	var dt := minf(maxf(delta, 0.0), 0.25)
	var steps := ceili(dt / GEN_H - 0.001) if dt > 0.0 else 0
	var h := dt / steps if steps > 0 else GEN_H
	var ip := skeleton.find_bone("pelvis")
	var sg := skeleton.global_transform
	var pel := skeleton.get_bone_global_pose(ip)
	var seat_y := _gen_seat(sg, pel, ip)
	var thighs := []
	var ps := {}  # reidet (Lapimenot.parts) puuttuvat tästä pelistä: ei reisikosketusta
	for nm in ["thigh_l", "thigh_r"]:
		if ps.has(nm):
			var pt: Dictionary = ps[nm]
			thighs.append([pt, skeleton.get_bone_global_pose(pt.bi)])
	for ci in _gen_chains.size():
		var c: Dictionary = _gen_chains[ci]
		c.seat = seat_y
		c.thighs = thighs
		c.reunaton = ci == 0 and not gen_reunat_penis  # [0] penis, [1] pussi
		_gen_chain(c, steps, h, sg, pel.basis.orthonormalized(), seat_y)


## Istuimen pinnan korkeus maailmassa lantion kohdalla (-INF = ei istuinta).
func _gen_seat(sg: Transform3D, pel: Transform3D, ip: int) -> float:
	var pel_w := sg * pel.origin
	if not press_boxes.is_empty() and body_mi != null:
		var mg := body_mi.global_transform
		var r := mg.affine_inverse() * pel_w
		var best := -INF
		for b in press_boxes:
			var q: Vector3 = (b[0] as Transform3D) * r
			var h: Vector3 = b[1]
			if absf(q.x) <= h.x + 0.1 and absf(q.z) <= h.z + 0.1:
				best = maxf(best, (mg * ((b[0] as Transform3D).affine_inverse() * Vector3(q.x, h.y, q.z))).y)
		if best > -INF:
			return best
	# Reisien taivutus lantion avaruudessa (lonkasta polveen, lepo vs. nyt).
	var pg := pel.basis.orthonormalized().inverse()
	var pr := skeleton.get_bone_global_rest(ip).basis.orthonormalized().inverse()
	var flex := 0.0
	for lr in ["_l", "_r"]:
		var it := skeleton.find_bone("thigh" + lr)
		var ic := skeleton.find_bone("calf" + lr)
		if it < 0 or ic < 0:
			return -INF
		var now: Vector3 = pg * (skeleton.get_bone_global_pose(ic).origin - skeleton.get_bone_global_pose(it).origin)
		var rest: Vector3 = pr * (skeleton.get_bone_global_rest(ic).origin - skeleton.get_bone_global_rest(it).origin)
		flex += now.angle_to(rest) * 0.5
	if flex < GEN_SIT:
		return -INF
	return pel_w.y - GEN_SEAT_HIP * sg.basis.get_scale().y


func _gen_chain(c: Dictionary, steps: int, h: float, sg: Transform3D, pel_b: Basis, seat_y: float) -> void:
	var bones: PackedInt32Array = c.bones
	var n := bones.size()
	for b in bones:
		skeleton.set_bone_pose_rotation(b, Quaternion.IDENTITY)
	skeleton.set_bone_pose_position(bones[0], skeleton.get_bone_rest(bones[0]).origin)
	# Simulointi omassa avaruudessaan: maailman suunnat, origo c.o (luurangon paikka, siirtyy vasta GEN_REBASE:n päässä).
	# Maailmakoordinaatit ovat kaukana origosta liian epätarkkoja (float32: 13 km:n päässä, kuten Paapelissa, noin 1 mm),
	# ja millimetrin kohina joka askeleella piti peniksen heilumassa seisovallakin hahmolla. c.p ja c.root ovat
	# maailmassa (testit ja näkymä), simuloinnin tila on c.lp, c.lprev ja c.lroot.
	var o: Vector3 = c.get("o", Vector3.INF)
	var lp: PackedVector3Array = c.get("lp", PackedVector3Array())
	var lpv: PackedVector3Array = c.get("lprev", PackedVector3Array())
	if not o.is_finite() or (sg.origin - o).length() > GEN_REBASE:
		if o.is_finite():
			var sh := o - sg.origin
			for k in lp.size():
				lp[k] += sh
				lpv[k] += sh
			c.lroot = (c.get("lroot", Vector3.INF) as Vector3) + sh
		o = sg.origin
		c.o = o
	var sgr := Transform3D(sg.basis, sg.origin - o)
	c.sg = sgr
	var root: Vector3 = sgr * skeleton.get_bone_global_pose(bones[0]).origin
	var seg: float = (sg.basis * (skeleton.get_bone_global_pose(bones[1]).origin
		- skeleton.get_bone_global_pose(bones[0]).origin)).length()
	var base: Vector3 = (sg.basis * (pel_b * (c.dir as Vector3))).normalized()  # lepoasennon roikkumissuunta
	var fwd: Vector3 = (sg.basis * (pel_b * (c.front as Vector3))).normalized()
	var p := lp
	var pv := lpv
	var r0: Vector3 = c.get("lroot", Vector3.INF)  # edellisen ruudun tyvi
	var sc := seg / float(c.seg)  # verkon mitoista maailmaan (hahmon koko)
	c.sc = sc
	seat_y = seat_y - o.y if seat_y > -INF else -INF  # simuloinnin avaruuteen
	var es: Array = []  # istuimen reunat simuloinnin avaruuteen
	var reunat: Array = [] if c.get("reunaton", false) else gen_reunat
	var root_yli := not reunat.is_empty()  # tyvi vapaassa tilassa (reunan edessä tai raon kohdalla)
	for e: Plane in reunat:
		var pe := Plane(e.normal, e.d - e.normal.dot(o))
		es.append(pe)
		if pe.distance_to(root) < 0.0:
			root_yli = false
	c.reunat = es
	# Alku tai siirto: suoraan roikkumaan. Reunallisella istuimella myös silloin, kun ketju alustettiin ennen istuinta
	# (animaatio ei vielä istunut, seat_y -INF): roikkuva alku jäisi laudan sisään ja lähtisi lyhintä tietä rakoon.
	var reunallinen: bool = not gen_reunat.is_empty()  # reunallinen istuin (myös penis, joka ei itse noudata reunoja)
	var ilman_istuinta: bool = reunallinen and seat_y > -INF and not c.get("alku_istuin", false)
	if p.size() != n + 1 or root.distance_to(r0) > 0.5 or ilman_istuinta:
		c.alku_istuin = seat_y > -INF
		r0 = root
		p.resize(n + 1)
		pv.resize(n + 1)
		# Reunallisella istuimella (gen_reunat) laudan päällä alkava ketju alkaa makaamasta laudalla eteenpäin: suoraan
		# alas roikkuva alku painuisi laudan sisään ja reunan lähellä se työntyisi lyhintä tietä rakoon (penis raosta).
		var lie := reunallinen and seat_y > -INF and not root_yli
		var dir0 := base
		if lie:
			dir0 = Vector3(fwd.x, 0.0, fwd.z).normalized()
		for k in n + 1:
			p[k] = root + dir0 * seg * k
			if lie and k > 0:
				p[k].y = maxf(p[k].y, seat_y + (c.rad as PackedFloat32Array)[k] * sc + GEN_CLEAR)
			pv[k] = p[k]
	if seat_y > -INF and not root_yli:
		# tyvi istuimen yläpuolelle (säde + väli), enintään GEN_LIFT; reunan edessä tyvi saa olla pinnan alla
		var lift := clampf(seat_y + (c.rad as PackedFloat32Array)[0] * sc + GEN_CLEAR - root.y, 0.0, GEN_LIFT)
		if lift > 0.0:
			var pb := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bones[0])).basis
			skeleton.set_bone_pose_position(bones[0], skeleton.get_bone_rest(bones[0]).origin
				+ pb.inverse() * (sg.basis.inverse() * Vector3(0, lift, 0)))
			root.y += lift
	p[0] = root
	pv[0] = root
	c.lroot = root
	c.root = root + o
	var g := Vector3(0, -9.8, 0) * h * h
	var damp := pow(GEN_DAMP, h / GEN_H)  # vaimennukset GEN_H-askeleen mukaan
	var tdamp := 1.0 - pow(1.0 - GEN_THIGH_DAMP, h / GEN_H)
	c.sk = h / GEN_H
	var hp: float = c.get("h", h)  # edellisen askeleen pituus: verletin siirtymä skaalataan uuteen askeleeseen
	for _s in steps:
		# Tyvi kulkee ruudun aikana tasaisesti edellisestä paikasta uuteen: hyppäys kerralla nykäisi penistä sitä
		# enemmän, mitä harvemmin ruutuja tulee (30 fps:n video heilui reaaliaikaa laajemmin).
		var rs := r0.lerp(root, float(_s + 1) / float(steps))
		p[0] = rs
		var vs := h / hp
		for k in range(1, n + 1):
			var v := (p[k] - pv[k]) * damp * vs
			var push := _gen_reisivoima(c, p[k], k, fwd)
			if push != Vector3.ZERO:
				var nw := push.normalized()
				v -= nw * v.dot(nw) * tdamp  # kosketuksessa normaalinopeus vaimenee kumpaankin suuntaan: ei pomppua
			pv[k] = p[k]
			p[k] += v + g + push * h * h
		p = _gen_rajat(c, p, rs, base, fwd, seg, sc, seat_y)
		hp = h
	c.h = hp
	if steps == 0:
		c.sk = 0.0  # aika ei kulu: vain kovat rajat
		p = _gen_rajat(c, p, root, base, fwd, seg, sc, seat_y)
	c.lp = p
	c.lprev = pv
	var pw := PackedVector3Array()
	pw.resize(p.size())
	for k in p.size():
		pw[k] = p[k] + o
	c.p = pw
	# Luut nivelestä seuraavaan: lepoasennon suunta (c.dir, kannat identiteettejä) kohti simuloitua.
	var sinv := sg.basis.inverse()
	var rd: Vector3 = (c.dir as Vector3).normalized()
	for k in n:
		var bb := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bones[k])).basis.orthonormalized()
		var want := (bb.inverse() * (sinv * (p[k + 1] - p[k]))).normalized()
		if want.length() > 0.5 and want.dot(rd) > -0.999:
			skeleton.set_bone_pose_rotation(bones[k], Quaternion(rd, want))


func _gen_rajat(c: Dictionary, p: PackedVector3Array, root: Vector3, base: Vector3, fwd: Vector3, seg: float, sc: float,
		seat_y: float) -> PackedVector3Array:
	var n := p.size() - 1
	var stiff: Array = c.stiff
	var rad: PackedFloat32Array = c.rad
	var back := base.dot(fwd)  # lepoasennon linjan etäisyys tyven tasosta nivelväliä kohti (pussilla negatiivinen)
	# Jäykkyys (Mpfb.GEN_CHAINS stiff) on GEN_H-askeleelle: lyhyemmällä askeleella vastaavasti vähemmän, muuten nopea
	# ruudunpäivitys jäykistäisi ketjua (reaaliajassa 120 fps heilui puolet vähemmän kuin 30 fps:n video).
	var sk: float = c.get("sk", 1.0)
	for _it in GEN_ITER:
		for k in range(1, n + 1):
			var pd: Vector3 = base if k == 1 else (p[k - 1] - p[k - 2]).normalized()
			var d := p[k] - p[k - 1]
			d = d / d.length() if d.length() > 0.0001 else pd
			d = d.lerp(pd, 1.0 - pow(1.0 - float(stiff[k - 1]), sk)).normalized()
			var q := p[k - 1] + d * seg
			var f := (q - root).dot(fwd) - minf(back, 0.0) * seg * k
			var blim: float = c.get("back", GEN_BACK)
			if f < -blim:
				q -= fwd * (f + blim)
			if seat_y > -INF:
				var lim := seat_y + rad[k] * sc + GEN_CLEAR
				if q.y < lim:
					var es: Array = c.get("reunat", [])
					if es.is_empty():
						q.y = lim
					else:
						q = _gen_reunat(q, es, seat_y, rad[k] * sc)
			p[k] = q
	return p


## Istuimen reunojen kontakti (gen_reunat) nivelelle q (säde r): laudan päällä nivel pysyy pinnalla (r + GEN_CLEAR,
## pyyhe), laudan kohdalla pinnan alle painunut nivel siirtyy lyhyemmän matkan ulos (vapaaseen tilaan tai pinnalle) ja
## laudan alla se on vapaa. Vapaassa tilassa (reunan edessä, raossa) nivel pysyy laudan seinästä irti laudan paksuuden
## syvyydellä ja kulmasta r + GEN_REUNA_VALI:n päässä (pyöreä kulma: reunalle osittain työntynyt nivel vierii alas, ei jää
## kulmalle). Kun kuvaus koskee kaistaa (lim), q.y on jo alle pinnan + r + GEN_CLEAR.
func _gen_reunat(q: Vector3, es: Array, seat_y: float, r: float) -> Vector3:
	var rw := r + GEN_REUNA_VALI
	var up := q.y - seat_y
	var wd := INF
	var we: Plane
	for e: Plane in es:
		var dd := e.distance_to(q)
		if dd < wd:
			wd = dd
			we = e
	if wd > 0.0:  # vapaassa tilassa
		for e: Plane in es:
			var dd := e.distance_to(q)
			if up > 0.0:
				var v := Vector2(dd, up)
				if v.length() < rw:
					v = v.normalized() * rw
					q += e.normal * (v.x - dd)
					q.y = seat_y + v.y
					up = v.y
			elif up > -GEN_LAUTA - rw and dd < rw:  # laudan seinä
				q += e.normal * (rw - dd)
	elif up < -GEN_LAUTA - rw:
		pass  # laudan alla
	elif up < 0.0 and rw - wd < r + GEN_CLEAR - up:  # laudan sisällä lähellä reunaa: ulos vapaaseen tilaan
		q += we.normal * (rw - wd)
	else:
		q.y = seat_y + r + GEN_CLEAR
	return q


## Reisien jousivoima (m/s², maailmassa) nivelelle k pisteessä q (ks. GEN_THIGH_K). Syvyys luurangon avaruudessa
## (verkon mitat), suunta maailmaan luurangon muunnoksella.
func _gen_reisivoima(c: Dictionary, q: Vector3, k: int, fwd: Vector3) -> Vector3:
	# Reisikosketus vaatii normipäivän läpimenomallin (Lapimenot), jota tässä pelissä ei ole: ei voimaa.
	return Vector3.ZERO

func _apply_ik() -> void:
	if _ik.is_empty():
		return
	var to_skel := (model.transform * skeleton.transform).affine_inverse()
	for chain in _ik:
		var c: Array = _ik[chain]
		var ia := skeleton.find_bone(c[0])
		var ib := skeleton.find_bone(c[1])
		var ic := skeleton.find_bone(c[2])
		var ga := skeleton.get_bone_global_pose(ia)
		var gb := skeleton.get_bone_global_pose(ib)
		var gc := skeleton.get_bone_global_pose(ic)
		var t: Vector3 = to_skel * c[3]
		var pole: Vector3 = to_skel * c[4]
		var a := ga.origin
		var l1 := a.distance_to(gb.origin)
		var l2 := gb.origin.distance_to(gc.origin)
		var to_t := t - a
		var d := clampf(to_t.length(), 0.01, (l1 + l2) * 0.999)
		var dir := to_t.normalized()
		var bend := (pole - a) - dir * (pole - a).dot(dir)
		if bend.length() < 0.001:
			bend = (gb.origin - a) - dir * (gb.origin - a).dot(dir)
		bend = bend.normalized()
		var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
		var knee := a + dir * cos_a * l1 + bend * sqrt(1.0 - cos_a * cos_a) * l1
		# Kierretään a niin, että b osuu polveen, sitten b niin, että c osuu kohteeseen.
		var q1 := _arc(gb.origin - a, knee - a)
		_set_global_rot(ia, Basis(q1) * ga.basis)
		gb = skeleton.get_bone_global_pose(ib)
		gc = skeleton.get_bone_global_pose(ic)
		var q2 := _arc(gc.origin - gb.origin, (a + dir * d) - gb.origin)
		_set_global_rot(ib, Basis(q2) * gb.basis)
		var tw: Basis = c[5]
		if tw != Basis():
			var ts := to_skel.basis.orthonormalized()
			gc = skeleton.get_bone_global_pose(ic)
			_set_global_rot(ic, (ts * tw * ts.inverse()) * gc.basis)
		if c.size() > 7 and c[6] != null and float(c[7]) > 0.0:
			gc = skeleton.get_bone_global_pose(ic)
			var want: Basis = to_skel.basis.orthonormalized() * (c[6] as Basis)
			var q := gc.basis.orthonormalized().get_rotation_quaternion().slerp(want.get_rotation_quaternion(), clampf(float(c[7]), 0.0, 1.0))
			_set_global_rot(ic, Basis(q))


## Asettaa luun globaalin kierron muuttamalla vain paikallista kiertoa (paikka ja mittakaava ennallaan).
func _set_global_rot(i: int, gbasis: Basis) -> void:
	var parent := skeleton.get_bone_parent(i)
	var pg := skeleton.get_bone_global_pose(parent).basis if parent >= 0 else Basis()
	skeleton.set_bone_pose_rotation(i, (pg.orthonormalized().inverse() * gbasis.orthonormalized()).get_rotation_quaternion())


static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	var f := from.normalized()
	var t := to.normalized()
	var axis := f.cross(t)
	if axis.length() < 0.00001:
		return Quaternion.IDENTITY
	return Quaternion(axis.normalized(), f.angle_to(t))


# --- Lataus ------------------------------------------------------------------

## Animaatiot kerran: vain kierrot (ja lantion paikka), jotta mittasuhteet eivät vääristy.
## Godot poistaa tuonnissa nimistä _Loop-päätteen ja asettaa silmukan itse (esim. "Walk").
static func _library() -> AnimationLibrary:
	if _lib != null:
		return _lib
	var scene: Node = load(ANIM_FILE).instantiate()
	var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer")[0]
	var src := ap.get_animation_library("")
	_lib = AnimationLibrary.new()
	for n in src.get_animation_list():
		var a: Animation = src.get_animation(n).duplicate(true)
		for t in range(a.get_track_count() - 1, -1, -1):
			var ty := a.track_get_type(t)
			var path := str(a.track_get_path(t))
			if ty == Animation.TYPE_SCALE_3D or (ty == Animation.TYPE_POSITION_3D and not path.ends_with(":pelvis")):
				a.remove_track(t)
		_lib.add_animation(n, a)
	scene.free()
	return _lib
