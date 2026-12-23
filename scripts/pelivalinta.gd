extends CanvasLayer
## Pallopelin valinta (main.gd): ylämökin edessä E = pelaa ja valitaan Spartan pinkiponki tai majavapallo, vedessä
## amerikanpallo tai frisbee. Valintalista kuten baarissa (ui.gd pick_key): ↑/↓ tai W/S valitsee, 1–9 valitsee ja
## vahvistaa heti, E vahvistaa, klikkaus vahvistaa, F / Esc sulkee. Valittu peli: game.play_ballgame(peli).

const Ui := preload("res://scripts/ui.gd")

var game: Node3D
var games: Array = []  # pallopelit (pallopeli.gd)
var _btns: Array[Button] = []
var _sel := 0
var _opened_frame := 0


func _ready() -> void:
	layer = 8
	var box := Ui.panel(self, "center", 520)
	Ui.label(box, "PELATAAN YHDESSÄ", 22, Ui.YELLOW)
	Ui.label(box, "Kaikissa peleissä sama sääntö: pidetään peli käynnissä yhdessä, ja pisin sarja on yhteinen ennätys.", 15)
	for i in games.size():
		var g: Node3D = games[i]
		var b := Ui.button(box, "", func() -> void: _choose(i))
		b.text = Ui.choice_text(i, "%s (ennätys %d %s)" % [g.title, g.record, g.unit], i == 0)
		_btns.append(b)
	Ui.button(box, "Peruuta (F)", close)
	_mark()
	_opened_frame = Engine.get_process_frames()


func _mark() -> void:
	for i in _btns.size():
		var g: Node3D = games[i]
		_btns[i].text = Ui.choice_text(i, "%s (ennätys %d %s)" % [g.title, g.record, g.unit], i == _sel)
		Ui.mark(_btns[i], i == _sel)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	if Engine.get_process_frames() == _opened_frame:
		return  # avaava E ei vahvista heti
	var k: InputEventKey = event
	if k.keycode == KEY_ESCAPE or event.is_action_pressed("mount"):
		close()
		return
	if event.is_action_pressed("interact"):
		_choose(_sel)
		return
	var r := Ui.pick_key(event, _sel, games.size())
	if r.is_empty():
		return
	_sel = r.sel
	_mark()
	if r.confirm:
		_choose(_sel)


func _choose(i: int) -> void:
	var g: Node3D = games[i]
	close()
	game.play_ballgame(g)


func close() -> void:
	if is_queued_for_deletion():
		return
	game.player.controls_enabled = true
	game._picker = null
	queue_free()
