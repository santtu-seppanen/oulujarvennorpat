extends Node3D
## Kitara nuotiolla (#5): G nuotion ääressä. Pelaaja istuu hirrelleen, valitsee laulun ja soittaa soinnut oikeaan aikaan,
## ja porukka laulaa mukana (sanat nauhoitettu, chat.gd sing).
## Peli: neljä sointua ovat näppäimillä A S K L (tai nuolet, klikkaus tai kosketus). Merkit liukuvat oikealta soittoviivalle, ja
## sointu soi, kun sen painaa. Tarkka osuma antaa eniten, väärä sointu vähän ja huti ei mitään.
## Humala: sormet lipsahtavat väärään sointuun sitä useammin, mitä enemmän on juotu. Porukka laulaa silti mukana.
## Hyvä soitto nostaa illan tunnelmaa (muistelu.gd song_mood), ja tunnelma vaikuttaa seuraavaan aamuun.
## Soinnut lasketaan pelissä näppäiltyinä kielinä (Karplus–Strong), kieli ruutua kohden, jottei peli nykäise.
## Moninpeli: viesti "kitara" kertoo, kenellä kitara on ja minkä soinnun hän soitti: kitara näkyy ja kuuluu kaikilla.

const Ote := preload("res://scripts/ote.gd")
const B := preload("res://scripts/build.gd")
const Ui := preload("res://scripts/ui.gd")
const Chat := preload("res://scripts/chat.gd")
const Laulut := preload("res://scripts/kitara_laulut.gd")

const RATE := 22050
const KESTO := 1.5  # soinnun soiminen (s)
const LEAD := 4  # iskuja ennen ensimmäistä riviä (tahti naputetaan)
const WIN := [0.08, 0.15, 0.25]  # osumaikkunat (s): täydellinen, hyvä, ok
const LAATU := [1.0, 0.75, 0.5]
const VAARA := 0.2  # väärä sointu oikeaan aikaan
const ENNAKKO := 2.6  # merkki näkyy näin kauan ennen soittoa (s)
const KEYS := [[KEY_A, KEY_LEFT], [KEY_S, KEY_DOWN], [KEY_K, KEY_UP], [KEY_L, KEY_RIGHT]]
const NAMES := ["A", "S", "K", "L"]
const COLS := [Color(0.3, 0.8, 0.35), Color(0.95, 0.35, 0.3), Color(1.0, 0.82, 0.25), Color(0.35, 0.6, 1.0)]
const SOINNUT := ["G", "C", "D", "Em"]  # näppäimet järjestyksessä
## Otteet: kielten nauhat E-kielestä alkaen (-1 = ei soi).
const OTTEET := {"G": [3, 2, 0, 0, 0, 3], "C": [-1, 3, 2, 0, 1, 0], "D": [-1, -1, 0, 2, 3, 2], "Em": [0, 2, 2, 0, 0, 0]}
const VIRITYS := [40, 45, 50, 55, 59, 64]
const KOMPPI := [0.0, 2.0]  # iskut soinnun alusta: säkeistö
const KOMPPI_K := [0.0, 2.0, 3.0]  # kertosäe
const LAPI := 0.5  # tehtävän raja

var game: Node3D
var holder := -1  # hahmo, jolla kitara on; -1 = nojaa hirteen
var phase := ""  # "" | "valikko" | "soitto" | "tulos"
var laulu: Dictionary = {}
var notes: Array = []  # {t, lane, state: "odottaa" | "osuma" | "ohi", q}
var played := 0  # viikonlopun laulut
var best := 0.0
var slip_rng := RandomNumberGenerator.new()

var _t := 0.0
var _beat := 0.6
var _words: Array = []  # {t, end, rivi, i, sana, sävel, kaikki}
var _word_i := 0
var _tick := 0
var _end := 0.0
var _sum := 0.0
var _combo := 0
var _judge := ""
var _judge_t := 0.0
var _flash := [0.0, 0.0, 0.0, 0.0]
var _score := 0.0
var _sel := 0
var _strum := 0.0
var _touch := ""
var _away_t := 0.0

var _wav := {}  # sointu -> AudioStreamWAV
var _jono: Array = []  # laskettavat kielet [sointu, kieli]
var _mix := {}  # sointu -> PackedFloat32Array
var _player: AudioStreamPlayer3D
var _guitar: Node3D
var _home := Transform3D()
var _ui: CanvasLayer
var _menu: VBoxContainer
var _btns: Array[Button] = []
var _draw: Control
var _rects: Array[Rect2] = []


func _ready() -> void:
	slip_rng.randomize()
	_guitar = Node3D.new()
	add_child(_guitar)
	_build_guitar(_guitar)
	# Hirren päässä nuotion vieressä, kaula pystyssä.
	var s: Array = game.nuotio.seat(1)
	var d: Vector3 = ((s[0] as Vector3) - game.nuotio.pos) * Vector3(1, 0, 1)
	var side := d.normalized().cross(Vector3.UP)
	var at: Vector3 = (s[0] as Vector3) + side * 0.78
	at.y = preload("res://scripts/terrain.gd").h(at.x, at.z) + 0.22
	var up := (Vector3.UP - side * 0.22).normalized()
	var face := (-d.normalized() - up * -d.normalized().dot(up)).normalized()
	_home = Transform3D(Basis(up, face.cross(up).normalized(), face), at)
	_guitar.global_transform = _home
	_player = AudioStreamPlayer3D.new()
	_player.bus = "SFX"
	_player.unit_size = 8.0
	_player.max_distance = 60.0
	_player.max_polyphony = 3
	_guitar.add_child(_player)
	_build_ui()
	game.mp.on("kitara", _on_net)


## Kitara: kaula +x, kansi +z, origo kaikukopan keskellä.
func _build_guitar(r: Node3D) -> void:
	var kansi := Color(0.82, 0.56, 0.28)
	var laita := Color(0.42, 0.22, 0.1)
	var tumma := Color(0.12, 0.08, 0.06)
	for k: Array in [[-0.09, 0.19], [0.13, 0.145]]:
		B.mesh(r, B.cyl(k[1], k[1], 0.09, 28), Vector3(k[0], 0, 0), laita, Vector3(90, 0, 0))
		B.mesh(r, B.cyl(k[1] - 0.006, k[1] - 0.006, 0.094, 28), Vector3(k[0], 0, 0), kansi, Vector3(90, 0, 0))
	B.mesh(r, B.boxm(Vector3(0.2, 0.25, 0.092)), Vector3(0.03, 0, 0), kansi)
	B.mesh(r, B.cyl(0.05, 0.05, 0.002, 20), Vector3(0.07, 0, 0.048), tumma, Vector3(90, 0, 0))
	B.mesh(r, B.boxm(Vector3(0.03, 0.15, 0.012)), Vector3(-0.13, 0, 0.052), tumma)
	B.mesh(r, B.boxm(Vector3(0.5, 0.05, 0.026)), Vector3(0.48, 0, 0.04), laita)
	B.mesh(r, B.boxm(Vector3(0.6, 0.046, 0.006)), Vector3(0.42, 0, 0.056), tumma)
	B.mesh(r, B.boxm(Vector3(0.15, 0.075, 0.02)), Vector3(0.79, 0, 0.032), laita)
	for k in 6:
		B.mesh(r, B.boxm(Vector3(0.86, 0.0016, 0.0016)), Vector3(0.3, -0.018 + k * 0.0072, 0.062), Color(0.85, 0.82, 0.7))
		B.mesh(r, B.cyl(0.007, 0.007, 0.03, 8), Vector3(0.74 + (k % 3) * 0.045, 0.045 if k < 3 else -0.045, 0.032), Color(0.8, 0.8, 0.82))


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 20
	_ui.visible = false
	add_child(_ui)
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_paint)
	_ui.add_child(_draw)
	_menu = Ui.panel(_ui, "bottom", 600)
	Ui.label(_menu, "NUOTIO · KITARA", 20, Ui.YELLOW)
	for i in Laulut.LAULUT.size():
		var b := Ui.button(_menu, "", func() -> void: choose(i))
		b.custom_minimum_size = Vector2(560, 38)
		_btns.append(b)
	Ui.label(_menu, "Soinnut A S K L (tai nuolet) soittoviivalla. Porukka laulaa mukana.", 15)


func reset() -> void:
	played = 0
	best = 0.0


func ending_lines() -> Array[String]:
	var out: Array[String] = []
	if played > 0:
		out.append("Kitaralauluja nuotiolla: %d, paras %d %%" % [played, roundi(best * 100.0)])
	return out


# --- Aloitus ja lopetus ------------------------------------------------------------------------------------------

func start() -> bool:
	if holder >= 0:
		game.toast("Kitara on jo %s." % ("sinulla" if holder == game.player_index else "käytössä: %s soittaa" % game.Porukka.CREW[holder].name), 3.0)
		return false
	holder = game.player_index
	game.nuotio.sit_player()
	CamCtl.free_mouse = true
	_ui.visible = true
	if _wav.size() < SOINNUT.size() and _jono.is_empty():
		for s: String in SOINNUT:
			for k in 6:
				if OTTEET[s][k] >= 0:
					_jono.append([s, k])
	_open_menu()
	_send(-1)
	return true


func stop(_why := "") -> void:
	phase = ""
	_ui.visible = false
	CamCtl.free_mouse = false
	if game.ohje.is_open():
		game.ohje.close()
	_give_back()
	game.nuotio.stand_player()
	_send(-1)


func _give_back() -> void:
	if holder >= 0:
		var ch: Node3D = game.crew[holder].body()
		ch.release_arm("_r")
		ch.release_arm("_l")
	holder = -1
	_guitar.global_transform = _home


func _open_menu() -> void:
	phase = "valikko"
	_menu.get_parent().visible = true
	_mark()


func _mark() -> void:
	for i in _btns.size():
		var l: Dictionary = Laulut.LAULUT[i]
		_btns[i].text = Ui.choice_text(i, "%s – %s" % [l.nimi, l.kuvaus], i == _sel)
		Ui.mark(_btns[i], i == _sel)


func choose(i: int) -> void:
	if phase != "valikko":
		return
	_sel = i
	laulu = Laulut.LAULUT[i]
	_build_song()
	phase = "soitto"
	_menu.get_parent().visible = false
	for b in _btns:
		b.release_focus()


func _build_song() -> void:
	_beat = 60.0 / float(laulu.bpm)
	notes.clear()
	_words.clear()
	for r in (laulu.rivit as Array).size():
		var rv: Array = laulu.rivit[r]
		var t0 := (LEAD + r * 8) * _beat
		var chorus: bool = rv.size() > 2 and rv[2]
		for c in 2:
			for k: float in (KOMPPI_K if chorus else KOMPPI):
				notes.append({"t": t0 + (c * 4 + k) * _beat, "lane": SOINNUT.find(rv[0][c]), "state": "odottaa", "q": 0.0})
		var at := 0.0
		for w in (rv[1] as Array).size():
			var e: Array = rv[1][w]
			_words.append({"t": t0 + at * _beat, "end": t0 + (at + e[2]) * _beat, "rivi": r, "i": w, "sana": e[0], "savel": e[1], "kaikki": chorus})
			at += float(e[2])
	_end = (LEAD + laulu.rivit.size() * 8) * _beat + 1.2
	_t = 0.0
	_word_i = 0
	_tick = 0
	_sum = 0.0
	_combo = 0
	_judge = ""


# --- Syöte -------------------------------------------------------------------------------------------------------

## Valikossa nuolet valitsevat ja soitossa ne ovat sointuja: main.gd ei lopeta peliä niistä (F lopettaa).
func keeps_arrows() -> bool:
	return phase in ["valikko", "soitto"]


func act() -> void:
	match phase:
		"valikko":
			choose(_sel)
		"tulos":
			_open_menu()


func _input(event: InputEvent) -> void:
	if phase == "" or Chat.typing or game.ohje.is_open() or get_tree().paused:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_J:
		game.ohje.open("kitara")
		get_viewport().set_input_as_handled()
		return
	if phase == "valikko":
		var r := Ui.pick_key(event, _sel, _btns.size())
		if not r.is_empty():
			_sel = int(r.sel)
			_mark()
			get_viewport().set_input_as_handled()
		return
	if phase != "soitto":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		for k in 4:
			if event.physical_keycode in KEYS[k]:
				press(k)
				get_viewport().set_input_as_handled()
				return
	elif (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventScreenTouch and event.pressed):
		for k in _rects.size():
			if _rects[k].has_point(event.position):
				press(k)
				get_viewport().set_input_as_handled()
				return


## Todennäköisyys, että sormet lipsahtavat väärään sointuun (humala 0..1).
static func slip_chance(drunk: float) -> float:
	return clampf((drunk - 0.25) * 0.8, 0.0, 0.6)


## Sointu soi heti. Lähin odottava merkki ikkunan sisällä kuittautuu: oikea sointu tarkkuuden mukaan, väärä VAARA.
func press(lane: int, at := -1.0) -> void:
	if phase != "soitto":
		return
	var t := at if at >= 0.0 else _t
	var slipped := slip_rng.randf() < slip_chance(game.player.drunk())
	var sounding := (lane + slip_rng.randi_range(1, 3)) % 4 if slipped else lane
	_flash[lane] = 1.0
	_strum = 1.0
	_play(SOINNUT[sounding])
	_send(sounding)
	var hit := {}
	var bd: float = WIN[2] + 0.0001
	for n: Dictionary in notes:
		if n.state == "odottaa" and absf(float(n.t) - t) < bd:
			bd = absf(float(n.t) - t)
			hit = n
	if hit.is_empty():
		_break("Ohi tahdin")
		return
	hit.state = "osuma"
	if sounding != int(hit.lane):
		hit.q = VAARA
		_break("Sormi lipsahti!" if slipped else "Väärä sointu!")
	else:
		var k := 0 if bd <= WIN[0] else (1 if bd <= WIN[1] else 2)
		hit.q = LAATU[k]
		_combo += 1
		_say_judge(["Täydellinen!", "Hyvä!", "Ok"][k])
	_sum += float(hit.q)


func _break(why: String) -> void:
	_combo = 0
	_say_judge(why)


func _say_judge(s: String) -> void:
	_judge = s
	_judge_t = 0.7


func score() -> float:
	return _sum / maxf(1.0, notes.size())


# --- Kulku -------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_touch_buttons()
	_synth()
	_strum = maxf(0.0, _strum - delta * 4.0)
	if holder >= 0:
		# Toisen koneen soittaja lähti (yhteys katkesi tai hän nousi). Viesti kitarasta ehtii perille ennen istumista, joten hetki odotetaan.
		var away: bool = holder != game.player_index and not game.crew[holder].pose.begins_with("Sitting")
		_away_t = _away_t + delta if away else 0.0
		if game.crew_modes[holder] == "ai" or _away_t > 3.0:
			_give_back()
		else:
			_place()
	if phase == "":
		return
	if not game.nuotio.lit:
		game.toast("Nuotio sammui, ja laulu jäi kesken.", 3.0)
		game.end_activity()
		return
	_draw.queue_redraw()
	if phase != "soitto" or not _jono.is_empty() or game.ohje.is_open():
		return  # soinnut lasketaan valmiiksi ennen kuin kello lähtee
	step(delta)


## Laulun kello eteenpäin: tahti, sanat, ohi menneet soinnut ja loppu.
func step(delta: float) -> void:
	_t += delta
	_judge_t = maxf(0.0, _judge_t - delta)
	for k in 4:
		_flash[k] = maxf(0.0, _flash[k] - delta * 4.0)
	if _t >= _tick * _beat:
		if _tick < LEAD or _tick % 2 == 1:
			Sfx.play_on(game.crew[game.player_index], "step_wood", -16.0 if _tick >= LEAD else -8.0, 1.5)  # naputus hirteen
		_tick += 1
	while _word_i < _words.size() and _t >= float(_words[_word_i].t):
		_sing(_words[_word_i])
		_word_i += 1
	for n: Dictionary in notes:
		if n.state == "odottaa" and _t > float(n.t) + WIN[2]:
			n.state = "ohi"
			_break("Huti")
	if _t >= _end:
		_finish()


## Sana laulajille: säkeistössä yksi vuorollaan, kertosäkeessä kaikki paikalla istuvat.
func _sing(w: Dictionary) -> void:
	var others: Array = game.nuotio.others().filter(func(j: int) -> bool:
		return game.crew_modes[j] != "ai" or game.nuotio.seated(j))
	if others.is_empty():
		return
	var who: Array = others if w.kaikki else [others[int(w.rivi) / 2 % others.size()]]
	for j: int in who:
		if int(w.i) == 0:
			game.chat.show_message(j, Laulut.rivi(laulu.rivit[w.rivi]), false, false, false)
		game.chat.sing(j, w.sana, float(w.savel))
		game.crew[j].body().express("hymy", 1.0)


func _finish() -> void:
	_score = score()
	phase = "tulos"
	played += 1
	best = maxf(best, _score)
	var mood := 3 if _score >= 0.8 else (2 if _score >= LAPI else 0)
	if mood > 0:
		game.muistelu.song_mood(mood)
	if _score >= LAPI:
		game.tarina.complete("kitara")
	Sfx.play("win" if _score >= 0.8 else ("win_small" if _score >= LAPI else "lose"), -8.0)
	var j: Array = game.nuotio.others()
	game.chat.ai_say(j[slip_rng.randi() % j.size()], reply(_score, game.player.drunk()))


const REPLIES := ["Tuohan kuulosti ihan oikealta kitaralta!", "Hyvin veti. Uudestaan!", "Soinnut oli mitä oli, mutta laulu raikui.",
	"Ei se mitään, kukaan ei huomannut mitään."]


static func reply(s: float, drunk: float) -> String:
	return REPLIES[0] if s >= 0.8 else (REPLIES[1] if s >= LAPI else (REPLIES[2] if drunk > 0.25 else REPLIES[3]))


func prompt() -> String:
	match phase:
		"valikko":
			return "↑/↓: laulu · E: soita · J: ohje · F: laske kitara"
		"tulos":
			return "E: uusi laulu · F: laske kitara"
	return "[A S K L] soinnut soittoviivalla   [J] ohje   [F] laske kitara"


# --- Verkko ------------------------------------------------------------------------------------------------------

func _send(chord: int) -> void:
	game.mp.send({"t": "kitara", "i": holder, "s": chord})


func _on_net(d: Dictionary, _from: int) -> void:
	var i := int(d.i)
	if holder == game.player_index and phase != "":
		if i >= 0 and i < holder:  # kaksi tarttui yhtä aikaa: pienempi indeksi saa kitaran
			game.end_activity()
			holder = i
		return
	if i < 0:
		_give_back()
		return
	holder = i
	if int(d.s) >= 0:
		_strum = 1.0
		if _wav.has(SOINNUT[int(d.s)]):
			_play(SOINNUT[int(d.s)])
		elif _jono.is_empty():
			for s: String in SOINNUT:
				for k in 6:
					if OTTEET[s][k] >= 0:
						_jono.append([s, k])


# --- Ääni --------------------------------------------------------------------------------------------------------

func _play(chord: String) -> void:
	if not _wav.has(chord) or DisplayServer.get_name() == "headless":
		return
	_player.stream = _wav[chord]
	_player.pitch_scale = slip_rng.randf_range(0.997, 1.003)
	_player.play()


## Yksi kieli ruutua kohden: kohinapurske kiertää viiveessä, joka on sävelen jakson mittainen, ja pehmenee joka kierroksella.
func _synth() -> void:
	if _jono.is_empty():
		return
	var e: Array = _jono.pop_front()
	var chord: String = e[0]
	var k: int = e[1]
	var n := int(RATE * KESTO)
	if not _mix.has(chord):
		var tyhja := PackedFloat32Array()
		tyhja.resize(n)
		_mix[chord] = tyhja
	var mix: PackedFloat32Array = _mix[chord]
	_mix.erase(chord)  # ei kopiota kirjoitettaessa
	var hz := 440.0 * pow(2.0, (VIRITYS[k] + int(OTTEET[chord][k]) - 69) / 12.0)
	var len := maxi(2, roundi(RATE / hz))
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + k
	var buf := PackedFloat32Array()
	buf.resize(len)
	var prev := 0.0
	for i in len:
		prev = lerpf(prev, rng.randf_range(-1.0, 1.0), 0.55)  # pehmeä plektra
		buf[i] = prev
	var at := int(k * 0.011 * RATE)  # kielet peräkkäin
	var p := 0
	var damp := 0.4985 if k < 3 else 0.4975
	for i in range(at, n):
		var q := p + 1
		if q == len:
			q = 0
		var v := buf[p]
		mix[i] += v
		buf[p] = (v + buf[q]) * damp
		p = q
	_mix[chord] = mix
	if _jono.any(func(o: Array) -> bool: return o[0] == chord):
		return
	var peak := 0.01
	for v in mix:
		peak = maxf(peak, absf(v))
	var data := PackedByteArray()
	data.resize(n * 2)
	var fade := n - int(0.15 * RATE)
	for i in n:
		var g := 0.8 / peak * (1.0 if i < fade else float(n - i) / (n - fade))
		data.encode_s16(i * 2, int(mix[i] * g * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	_wav[chord] = w
	_mix.erase(chord)


# --- Kuva --------------------------------------------------------------------------------------------------------

## Kitara soittajan sylissä: kaula vasemmalle viistosti ylös, vasen käsi kaulalla ja oikea kielillä.
func _place() -> void:
	var b: CharacterBody3D = game.crew[holder]
	var body: Node3D = b.body()
	var bx := body.global_transform.basis.orthonormalized()
	var right := bx.x
	var fwd := -bx.z
	var o := body.global_position
	var neck := (-right + Vector3.UP * 0.28 + fwd * 0.12).normalized()
	var face := (fwd + Vector3.UP * 0.22).normalized()
	face = (face - neck * face.dot(neck)).normalized()
	var hip: Vector3 = body.to_global(body.bone_position("pelvis"))
	var at := Vector3(o.x, hip.y + 0.2, o.z) + (hip - o) * Vector3(1, 0, 1) + fwd * 0.2 + right * 0.08
	_guitar.global_transform = Transform3D(Basis(neck, face.cross(neck).normalized(), face), at)
	var hand := _guitar.to_global(Vector3(0.03, 0.07 - 0.11 * sin(_strum * PI), 0.075))
	body.set_ik("arm_r", "upperarm_r", "lowerarm_r", "hand_r", body.to_local(hand), body.to_local(o + right * 0.8 + Vector3.UP * (hip.y - o.y) - fwd * 0.2))
	var fret := _guitar.to_global(Vector3(0.6, -0.03, 0.0))
	var inv := body.global_transform.affine_inverse()
	Ote.tartu(body, "_l", 0.022, inv * fret, inv.basis * neck, inv.basis * (face + Vector3.UP * 0.5), inv.basis * (face * 0.3 + Vector3.UP), inv * (o - right * 0.7 + Vector3.UP * (hip.y - o.y - 0.1)))


## Kosketusnäytön napit nuotion ääressä (G ja Q) ja soitossa (F).
func _touch_buttons() -> void:
	if not Touch.active:
		return
	var want := ""
	if phase != "":
		want = "soitto"
	elif game.activity == "" and game.nuotio.lit and game.nuotio.near(game.player.global_position):
		want = "nuotio"
	if want != _touch:
		_touch = want
		Touch.set_extra({"": [], "soitto": [[KEY_F, "Lopeta"]], "nuotio": [[KEY_G, "Kitara"], [KEY_Q, "Tarinat"]]}[want])


func _paint() -> void:
	_rects.clear()
	if not phase in ["soitto", "tulos"]:
		return
	var c := _draw
	var f := ThemeDB.fallback_font
	var s := c.size
	var w := minf(980.0, s.x - 60.0)
	var x0 := (s.x - w) * 0.5
	var row := 34.0
	var y0 := s.y - 130.0 - row * 4.0
	c.draw_rect(Rect2(x0 - 12, y0 - 92, w + 24, row * 4.0 + 104), Color(0.08, 0.07, 0.09, 0.82))
	c.draw_rect(Rect2(x0 - 12, y0 - 92, w + 24, row * 4.0 + 104), Ui.YELLOW, false, 2.0)
	if phase == "tulos":
		c.draw_string(f, Vector2(x0, y0 - 20), "%s: %d %%" % [laulu.nimi, roundi(_score * 100.0)], HORIZONTAL_ALIGNMENT_CENTER, w, 34, Ui.YELLOW)
		c.draw_string(f, Vector2(x0, y0 + 40), "Upea ilta nuotiolla! Tunnelma nousi." if _score >= 0.8 else ("Hyvin soitettu, tunnelma nousi." if _score >= LAPI
			else "Soinnut menivät sinne päin, mutta kaikki lauloivat."), HORIZONTAL_ALIGNMENT_CENTER, w, 22, Color.WHITE)
		return
	# Sanat: laulettava rivi isolla, laulettava sana keltaisella; seuraava rivi himmeänä.
	var cur := 0
	for e: Dictionary in _words:
		if _t >= float(e.t) - _beat:
			cur = int(e.rivi)
	_lyrics(f, cur, Vector2(x0, y0 - 54), w, 28)
	if cur + 1 < laulu.rivit.size():
		c.draw_string(f, Vector2(x0, y0 - 22), Laulut.rivi(laulu.rivit[cur + 1]), HORIZONTAL_ALIGNMENT_CENTER, w, 18, Color(1, 1, 1, 0.55))
	var hit := x0 + 120.0
	var px := (w - 130.0) / ENNAKKO
	for k in 4:
		var y := y0 + k * row
		var col: Color = COLS[k]
		c.draw_rect(Rect2(hit, y + 2, w - 120.0, row - 4), Color(col.r, col.g, col.b, 0.13))
		var r := Rect2(x0, y + 1, 108, row - 2)
		_rects.append(Rect2(x0 - 12, y, 150, row))
		c.draw_rect(r, col.lerp(Color.WHITE, _flash[k] * 0.7) if _flash[k] > 0.0 else Color(col.r, col.g, col.b, 0.75))
		c.draw_string(f, Vector2(r.position.x + 8, y + 24), "%s  %s" % [NAMES[k], SOINNUT[k]], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.06, 0.05, 0.08))
	c.draw_line(Vector2(hit + 14, y0), Vector2(hit + 14, y0 + row * 4), Color.WHITE, 3.0)
	for n: Dictionary in notes:
		var dt := float(n.t) - _t
		if dt > ENNAKKO or dt < -0.4 or n.state == "osuma":
			continue
		var k: int = n.lane
		var p := Vector2(hit + 14 + dt * px, y0 + (k + 0.5) * row)
		if p.x < hit:
			continue
		var col: Color = COLS[k] if n.state == "odottaa" else Color(0.4, 0.4, 0.4)
		c.draw_circle(p, 14.0, Color.BLACK)
		c.draw_circle(p, 12.0, col)
	if _t < LEAD * _beat:
		c.draw_string(f, Vector2(x0, y0 + row * 2.4), "Valmiina… %d" % ceili(LEAD - _t / _beat) if _jono.is_empty() else "Viritetään kieliä…", HORIZONTAL_ALIGNMENT_CENTER, w, 26, Color.WHITE)
	if _judge_t > 0.0:
		c.draw_string_outline(f, Vector2(x0, y0 - 100), _judge, HORIZONTAL_ALIGNMENT_CENTER, w, 26, 8, Color.BLACK)
		c.draw_string(f, Vector2(x0, y0 - 100), _judge, HORIZONTAL_ALIGNMENT_CENTER, w, 26, Color(1.0, 0.9, 0.5, minf(1.0, _judge_t * 2.0)))
	c.draw_string(f, Vector2(x0, y0 - 66), "%d %%" % roundi(score() * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.8))
	if _combo > 2:
		c.draw_string(f, Vector2(x0, y0 - 66), "putki %d" % _combo, HORIZONTAL_ALIGNMENT_RIGHT, w, 18, Ui.YELLOW)


func _lyrics(f: Font, r: int, at: Vector2, w: float, fs: int) -> void:
	var line := Laulut.rivi(laulu.rivit[r])
	var x := at.x + (w - f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) * 0.5
	for e: Dictionary in _words:
		if int(e.rivi) != r:
			continue
		var on := _t >= float(e.t) and _t < float(e.end)
		_draw.draw_string(f, Vector2(x, at.y), e.sana, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Ui.YELLOW if on else Color.WHITE)
		x += f.get_string_size(str(e.sana) + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
