extends RefCounted
## Virveli: korkkikahva, avokela vavan alla, musta vapa ja vapalenkit. Tyvi origossa, kärki +Y:ssä korkeudella PITUUS ja vavan
## alapuoli -Z. Kädet kohtiin OIKEA ja VASEN (y, säde). Verkko lasketaan kerran.

const Lukko := preload("res://scripts/lukko.gd")
const Muoto := preload("res://scripts/muoto.gd")
const Vehicles := preload("res://scripts/vehicles.gd")

const PITUUS := 2.6
const OIKEA := Vector2(0.4, 0.013)
const VASEN := Vector2(0.155, 0.0135)

static var _verkot := {}


static func virveli(parent: Node3D) -> Node3D:
	var m: ArrayMesh = Lukko.hae(_verkot, "virveli") if Lukko.on(_verkot, "virveli") else null
	if m == null:
		m = _laske()
		Lukko.aseta(_verkot, "virveli", m)
	var mi := MeshInstance3D.new()
	mi.name = "Virveli"
	mi.mesh = m
	parent.add_child(mi)
	return mi


static func _laske() -> ArrayMesh:
	var u := Muoto.new()
	var korkki := Vehicles._mat("vapa_korkki", Color(0.72, 0.52, 0.33), 0.0, 0.85)
	var musta := Vehicles._mat("vapa_musta", Color(0.05, 0.05, 0.06), 0.1, 0.35)
	var teras := Vehicles._mat("vapa_teras", Color(0.7, 0.71, 0.73), 0.5, 0.3)
	var ylos := Vector3.UP
	u.sorvi(Vector3.ZERO, ylos, [Vector2(0, 0), Vector2(0.012, 0), Vector2(0.0148, 0.004), Vector2(0.0148, 0.016), Vector2(0.0135, 0.02)], musta, 14)
	u.sorvi(Vector3.ZERO, ylos, [Vector2(0.0135, 0.02), Vector2(0.0135, 0.19), Vector2(0.012, 0.2)], korkki, 14)
	u.sorvi(Vector3.ZERO, ylos, [Vector2(0.012, 0.2), Vector2(0.0125, 0.21), Vector2(0.0105, 0.215), Vector2(0.0105, 0.325), Vector2(0.0125, 0.33), Vector2(0.0125, 0.34)], musta, 14)
	u.sorvi(Vector3.ZERO, ylos, [Vector2(0.0125, 0.34), Vector2(0.013, 0.35), Vector2(0.013, 0.45), Vector2(0.0075, 0.48), Vector2(0.0055, 0.482)], korkki, 14)
	u.sorvi(Vector3.ZERO, ylos, [Vector2(0.0055, 0.482), Vector2(0.004, 1.2), Vector2(0.0025, 1.9), Vector2(0.0012, PITUUS), Vector2(0, PITUUS)], musta, 8)
	for g: Vector2 in [Vector2(0.75, 0.016), Vector2(1.1, 0.0115), Vector2(1.45, 0.0085), Vector2(1.8, 0.0065), Vector2(2.12, 0.005), Vector2(2.38, 0.0042), Vector2(PITUUS - 0.004, 0.0035)]:
		var c := Vector3(0, g.x, -g.y - 0.0055)
		var rengas := []
		for i in 12:
			var a := TAU * i / 12.0
			rengas.append(c + Vector3(sin(a), 0, cos(a)) * g.y)
		u.putki(rengas, 0.0011, teras, 5, 1, true)
		u.tanko(Vector3(0, g.x - 0.014, -0.0035), c + Vector3(0, 0, g.y), 0.001, teras, -1.0, 5)
		u.sorvi(Vector3(0, g.x - 0.018, 0), ylos, [Vector2(0.0035, 0), Vector2(0.0058, 0.002), Vector2(0.0058, 0.016), Vector2(0.0035, 0.018)], Vehicles._mat("vapa_puna", Color(0.5, 0.06, 0.05), 0.1, 0.4), 8)
	# Avokela: jalka, runko, puola siimoineen, kaari ja kampi vasemmalla.
	u.runko([[-0.002, 0.312, 0.228, 0.006], [-0.0135, 0.306, 0.234, 0.007]], musta, 12, 4.0)
	u.runko([[-0.013, 0.282, 0.258, 0.0055], [-0.036, 0.276, 0.255, 0.005], [-0.052, 0.272, 0.244, 0.009]], musta, 12, 3.0)
	u.sorvi(Vector3(0, 0.212, -0.071), ylos, [Vector2(0, 0), Vector2(0.012, 0.002), Vector2(0.02, 0.012), Vector2(0.0235, 0.034), Vector2(0.0235, 0.062), Vector2(0.021, 0.066)], musta, 16)
	u.sorvi(Vector3(0, 0.278, -0.071), ylos, [Vector2(0.0245, 0), Vector2(0.0245, 0.012), Vector2(0.021, 0.0135)], teras, 18)
	u.sorvi(Vector3(0, 0.291, -0.071), ylos, [Vector2(0.0185, 0), Vector2(0.0185, 0.021)], Vehicles._mat("vapa_siima", Color(0.72, 0.8, 0.62), 0.0, 0.4), 16)
	u.sorvi(Vector3(0, 0.312, -0.071), ylos, [Vector2(0.0185, 0), Vector2(0.0225, 0.002), Vector2(0.0225, 0.0045), Vector2(0.014, 0.008), Vector2(0.008, 0.0135), Vector2(0, 0.0145)], teras, 16)
	u.putki([Vector3(0.0255, 0.284, -0.071), Vector3(0.031, 0.302, -0.079), Vector3(0.022, 0.32, -0.094), Vector3(0, 0.326, -0.1), Vector3(-0.022, 0.32, -0.094), Vector3(-0.031, 0.302, -0.079), Vector3(-0.0255, 0.284, -0.071)], 0.0014, teras, 6, 4)
	u.tanko(Vector3(-0.018, 0.246, -0.071), Vector3(-0.045, 0.246, -0.071), 0.0042, teras)
	u.putki([Vector3(-0.045, 0.246, -0.071), Vector3(-0.052, 0.236, -0.075), Vector3(-0.054, 0.206, -0.086)], 0.0036, teras, 8, 4)
	u.sorvi(Vector3(-0.05, 0.204, -0.087), Vector3(-1, 0, 0), [Vector2(0, 0), Vector2(0.006, 0.001), Vector2(0.0085, 0.01), Vector2(0.0085, 0.022), Vector2(0.006, 0.028), Vector2(0, 0.029)], musta, 12)
	return u.verkko()
