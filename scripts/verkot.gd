extends RefCounted
## Verkkojen taulukot ilman lukua näytönohjaimelta (docs/kehitys.md "Verkkojen luku"). Mesh.surface_get_arrays,
## SurfaceTool.append_from ja ArrayMesh.duplicate lukevat verkon takaisin piirtopalvelimelta, myös BoxMeshin ja muiden
## perusmuotojen: jokainen luku pysäyttää piirron (tyhjässä kohtauksessa 1 ms pääsäikeessä ja 8 ms taustasäikeestä, pelissä
## ruutu venyi 23 ms -> 70 ms, V-630). Tässä taulukot pidetään muistissa tai lasketaan, ja tulos on sama.
##   st.append_from(Verkot.kuori(mesh), 0, xf)   verkon liittäminen SurfaceTooliin
##   Verkot.valmis(st)                           st.commit(), jonka taulukot jäävät talteen kuori- ja taulukot-kutsuja varten
##   Verkot.taulukot(mesh)                       surface_get_arrays(0); älä muuta tulosta (ota duplicate)

const Lukko := preload("res://scripts/lukko.gd")
const META := "verkot_taulukot"
const MUISTI_MAX := 3000  # satunnaiset koot eivät kasvata välimuistia loputtomiin

static var lukuja := 0  # montako kertaa verkko jouduttiin lukemaan näytönohjaimelta (mittaus: tools/testit/taustarakennus.gd)
static var _muisti := {}  # perusmuodon mitat -> taulukot


## Verkko, jonka taulukot annetaan suoraan: moottorin append_from kysyy ne tältä eikä piirtopalvelimelta.
class Kuori extends Mesh:
	var arr: Array

	func _get_surface_count() -> int:
		return 1

	func _surface_get_primitive_type(_i: int) -> int:
		return Mesh.PRIMITIVE_TRIANGLES

	func _surface_get_arrays(_i: int) -> Array:
		return arr

	func _surface_get_format(_i: int) -> int:
		return 0

	func _surface_get_array_len(_i: int) -> int:
		return (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()


## Verkon ensimmäinen pinta SurfaceTool.append_from-kutsulle. Verkko, jonka taulukoita ei tunneta, palautetaan sellaisenaan (luetaan).
static func kuori(m: Mesh) -> Mesh:
	if not m is PrimitiveMesh and not m.has_meta(META):
		lukuja += 1
		return m
	var k := Kuori.new()
	k.arr = taulukot(m)
	return k


## Verkon ensimmäisen pinnan taulukot. Jaettu taulukko: jos muutat sitä, ota ensin duplicate().
static func taulukot(m: Mesh) -> Array:
	if m.has_meta(META):
		return m.get_meta(META)
	if m is PrimitiveMesh:
		return _perusmuoto(m)
	lukuja += 1
	return m.surface_get_arrays(0)


## Kuten st.commit(), ja taulukot jäävät verkon metaan. Osille, jotka yhdistetään tai muokataan heti (autojen osat).
static func valmis(st: SurfaceTool) -> ArrayMesh:
	return verkko(st.commit_to_arrays())


## Verkko taulukoista, jotka jäävät metaan.
static func verkko(arr: Array) -> ArrayMesh:
	var am := ArrayMesh.new()
	if (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return am
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.set_meta(META, arr)
	return am


static func _perusmuoto(m: PrimitiveMesh) -> Array:
	if m is BoxMesh and _silea(m):  # kokoja on tuhansia: yksikkölaatikko skaalattuna on sama verkko
		var yks: Array = _muistista("laatikko", func() -> Array: return BoxMesh.new().get_mesh_arrays())
		var arr := yks.duplicate()
		arr[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(m.size), Vector3.ZERO) * (yks[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		return arr
	return _muistista("%s:%s" % [m.get_class(), _avain(m)], m.get_mesh_arrays)


static func _muistista(avain: String, tee: Callable) -> Array:
	var arr: Variant = Lukko.hae(_muisti, avain)
	if arr == null:
		lukuja += 1
		arr = tee.call()
		Lukko.rajaa(_muisti, MUISTI_MAX)
		Lukko.aseta(_muisti, avain, arr)
	return arr


static func _silea(m: BoxMesh) -> bool:
	return m.subdivide_width == 0 and m.subdivide_height == 0 and m.subdivide_depth == 0 and not m.flip_faces and not m.add_uv2


## Mitat avaimeksi; tuntematon muoto luetaan verkkoa kohden.
static func _avain(m: PrimitiveMesh) -> String:
	if m.flip_faces or m.add_uv2:
		return str(m.get_instance_id())
	if m is BoxMesh and _silea(m):
		return str(m.size)
	if m is PrismMesh and m.left_to_right == 0.5 and m.subdivide_width + m.subdivide_height + m.subdivide_depth == 0:
		return str(m.size)
	if m is CylinderMesh:
		return "%s/%s/%s/%s/%s/%s/%s" % [m.top_radius, m.bottom_radius, m.height, m.radial_segments, m.rings, m.cap_top, m.cap_bottom]
	if m is SphereMesh:
		return "%s/%s/%s/%s/%s" % [m.radius, m.height, m.radial_segments, m.rings, m.is_hemisphere]
	if m is CapsuleMesh:
		return "%s/%s/%s/%s" % [m.radius, m.height, m.radial_segments, m.rings]
	if m is TorusMesh:
		return "%s/%s/%s/%s" % [m.inner_radius, m.outer_radius, m.rings, m.ring_segments]
	if m is QuadMesh and m.subdivide_width + m.subdivide_depth == 0:
		return "%s/%s/%s" % [m.size, m.center_offset, m.orientation]
	return str(m.get_instance_id())
