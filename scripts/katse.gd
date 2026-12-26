extends RefCounted
## Hahmon katse (V-525): silmät kääntyvät kohti puhujaa tai lähintä hahmoa edessä ja käväisevät välillä sivussa.
## Silmämunan verkko ei pyöri: varjostin (mpfb_silma.gdshader, uniform katse) siirtää iiristä silmätekstuurissa, jossa
## silmä on kuvattu suoraan edestä. Omistaja on ilmeet.gd, joka kutsuu paivita() joka ruutu. Pää ei käänny.
## Suunta lasketaan pään luun mukana kiertyvässä lepoavaruudessa: +Z = kasvojen eteen, +X = hahmon vasen, +Y = ylös.

const SHADER := "mpfb_silma.gdshader"
const RAJA_X := deg_to_rad(26.0)  # silmän kierto sivulle
const RAJA_YLOS := deg_to_rad(14.0)
const RAJA_ALAS := deg_to_rad(20.0)
const NAKO := 3.5  # näin läheltä haetaan katsottava (m)
const KULMA := deg_to_rad(42.0)  # sivummalla olevaa ei katsota: silmät jäisivät ääriasentoon
const ETAISYYS := 12.0  # kauempana kamerasta silmät eivät erotu: suuntaa ei lasketa
const NOPEUS := 28.0  # silmän hyppäys (1/s)

var kohde: Variant = null  # ohjattu kohde (Node3D tai Vector3 maailmassa); null = hahmo valitsee itse
var suunta := Vector2.ZERO  # kulmat nyt (rad): x = hahmon vasemmalle, y = ylös
var hyppy := false  # katse siirtyi tällä kerralla yli 12°: silmät räpäytetään usein samalla
var _mat: ShaderMaterial
var _sk: Skeleton3D
var _luu := -1
var _lepo := Transform3D()  # pään luun lepoasennon käänteinen
var _keski := Vector3.ZERO  # silmien keskikohta lepoasennossa (luurangon avaruus)
var _katsottu: Node3D
var _sivu := Vector2.ZERO
var _sivussa := false
var _odotus := 0.0
var _viety := Vector2.INF


## Etsii hahmon silmät. Palauttaa false, jos niitä ei ole (vanha hahmo, pronssipatsas).
func liita(sk: Skeleton3D) -> bool:
	_sk = sk
	_mat = null
	_viety = Vector2.INF
	if sk == null:
		return false
	_luu = sk.find_bone("Head")
	if _luu < 0:
		_luu = sk.find_bone("head")
	if _luu < 0:
		return false
	for mi in sk.get_children():
		if mi is MeshInstance3D and (mi as MeshInstance3D).material_override is ShaderMaterial:
			var m := (mi as MeshInstance3D).material_override as ShaderMaterial
			if m.shader != null and m.shader.resource_path.ends_with(SHADER):
				_mat = m
				_keski = (mi as MeshInstance3D).transform * (mi as MeshInstance3D).mesh.get_aabb().get_center()
				break
	_lepo = sk.get_bone_global_rest(_luu).affine_inverse()
	return _mat != null


## ch = hahmo, muut = kaikki hahmot (ryhmä), puhujat = hahmot, joiden suu liikkuu.
func paivita(ch: Node3D, delta: float, muut: Callable, puhujat: Callable) -> void:
	hyppy = false
	if _mat == null or not is_instance_valid(_sk) or not ch.is_visible_in_tree():
		return
	var cam := ch.get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(ch.global_position) > ETAISYYS * ETAISYYS:
		return
	var paa := _sk.global_transform * _sk.get_bone_global_pose(_luu) * _lepo
	_odotus -= delta
	if _odotus <= 0.0 or (_katsottu != null and not is_instance_valid(_katsottu)):
		_valitse(ch, paa, muut, puhujat)
	var tavoite := Vector2.ZERO
	var k: Variant = kohde if _on(kohde) else (_katsottu if not _sivussa else null)
	if _on(k):
		tavoite = kulmat(paa, _paikka(k))
		if absf(tavoite.x) > KULMA + 0.15 and not _on(kohde):  # katsottava käveli sivulle
			_odotus = 0.0
			tavoite = Vector2.ZERO
	elif _sivussa:
		tavoite = _sivu
	tavoite.x = clampf(tavoite.x, -RAJA_X, RAJA_X)
	tavoite.y = clampf(tavoite.y, -RAJA_ALAS, RAJA_YLOS)
	suunta = suunta.lerp(tavoite, 1.0 - exp(-NOPEUS * delta))
	if suunta.distance_squared_to(_viety) > 1e-5:
		_viety = suunta
		_mat.set_shader_parameter("katse", Vector2(sin(suunta.x), sin(suunta.y)))


## Suunta maailman pisteeseen pään mukana kiertyvässä avaruudessa (rad): x = hahmon vasemmalle, y = ylös.
func kulmat(paa: Transform3D, p: Vector3) -> Vector2:
	var d := paa.basis.inverse() * (p - paa * _keski)
	return Vector2(atan2(d.x, d.z), atan2(d.y, Vector2(d.x, d.z).length()))


static func _on(k: Variant) -> bool:
	if typeof(k) == TYPE_OBJECT and not is_instance_valid(k):
		return false  # poistettu kohde: "is" antaisi siitä virheen
	return k is Vector3 or (k is Node3D and is_instance_valid(k) and (k as Node3D).is_inside_tree())


## Hahmosta katsotaan silmiä (pään luu on kaulan päällä), muusta solmusta sen paikkaa.
static func _paikka(k: Variant) -> Vector3:
	if k is Vector3:
		return k
	var n := k as Node3D
	if n.has_method("bone_position"):
		return n.to_global(n.call("bone_position", "Head")) + Vector3(0, 0.08, 0)
	return n.global_position


func _valitse(ch: Node3D, paa: Transform3D, muut: Callable, puhujat: Callable) -> void:
	var ennen := _sivu if _sivussa else suunta
	var paras: Node3D = null
	var paras_d := INF
	var puhuja := false
	var puhuvat: Array = puhujat.call()
	for c: Node3D in muut.call():
		if c == ch or not is_instance_valid(c) or not c.is_visible_in_tree():
			continue
		var d := c.global_position.distance_to(ch.global_position)
		if d > NAKO or d < 0.2:
			continue
		var p: bool = c in puhuvat
		if puhuja and not p or (p == puhuja and d >= paras_d):
			continue
		if absf(kulmat(paa, _paikka(c)).x) > KULMA:
			continue
		paras = c
		paras_d = d
		puhuja = p
	_katsottu = paras
	# Katse käväisee sivussa: puhujaa katsotaan pidempään kuin hiljaista.
	_sivussa = paras == null or (not _sivussa and randf() < (0.15 if puhuja else 0.35))
	if _sivussa:
		_sivu = Vector2(randf_range(-0.3, 0.3), randf_range(-0.16, 0.06))
		_odotus = randf_range(0.5, 1.4) if paras != null else randf_range(1.0, 3.5)
	else:
		_odotus = randf_range(1.5, 4.0)
	hyppy = (_sivu if _sivussa else kulmat(paa, _paikka(paras))).distance_to(ennen) > 0.21
