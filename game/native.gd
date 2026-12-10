extends Control
## Native Windows cabinet. Web uses semantic HTML around the very same scene/model.
signal command(action: String)
const DISPLAY = preload("res://assets/fonts/display.ttf")
const MONO = preload("res://assets/fonts/mono.ttf")
const ICON = preload("res://assets/art/mark.svg")
const TITLE = preload("res://assets/art/wordmark.svg")
const HEART = preload("res://assets/art/heart.svg")
const KEY_ICONS := [preload("res://assets/art/key-player.svg"), preload("res://assets/art/key-qix.svg"), preload("res://assets/art/key-sparx.svg"), preload("res://assets/art/key-territory.svg")]
const MINT := Color("62eed8")
const WHITE := Color("edecf6")
const MUTED := Color("a1a3b9")
const BG := Color("0c0e19")
const PANEL := Color("151725")
const BORDER := Color("303244")
const STAGE := Vector2(1216, 770)
var page := Control.new()
var modal: ColorRect
var data := {}
var reads := {}
var life_icons: Array[TextureRect] = []
var primary_button: Button
var mute_button: Button
var state_message: Label
var restart_button: Button
var meter: ColorRect
var resume_after := false

func _style(fill: Color, border: Color, radius: int = 7) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	return box

func _box(parent: Control, r: Rect2, fill: Color = PANEL, border: Color = BORDER) -> Panel:
	var item := Panel.new()
	item.add_theme_stylebox_override("panel", _style(fill, border))
	_place(parent, item, r)
	return item

func _place(parent: Control, item: Control, r: Rect2) -> void:
	parent.add_child(item)
	item.position = r.position
	item.size = r.size

func _label(parent: Control, text: String, pos: Vector2, px: int = 16, col: Color = WHITE, mono: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", MONO if mono else DISPLAY)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", col)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(label)
	label.position = pos
	return label

func _button(parent: Control, text: String, r: Rect2, action: Callable, accent: bool = false) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.add_theme_font_override("font", DISPLAY)
	btn.add_theme_font_size_override("font_size", 15)
	btn.add_theme_color_override("font_color", Color("0e2427") if accent else WHITE)
	btn.add_theme_color_override("font_hover_color", Color("0e2427") if accent else MINT)
	btn.add_theme_stylebox_override("normal", _style(MINT if accent else Color("1c1f2e"), MINT if accent else BORDER, 5))
	btn.add_theme_stylebox_override("hover", _style(MINT.lightened(.15) if accent else Color("2a2c40"), MINT if accent else Color("53556c"), 5))
	btn.add_theme_stylebox_override("pressed", _style(MINT.darkened(.12) if accent else BG, MINT, 5))
	btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	btn.pressed.connect(action)
	_place(parent, btn, r)
	return btn

func _texture(parent: Control, tex: Texture2D, r: Rect2) -> TextureRect:
	var item := TextureRect.new()
	item.texture = tex
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.mouse_filter = MOUSE_FILTER_IGNORE
	_place(parent, item, r)
	return item

func setup(field: Control) -> void:
	add_child(page)
	page.size = STAGE
	var header := ColorRect.new()
	header.color = Color("10121e")
	_place(page, header, Rect2(0, 0, 1216, 60))
	_texture(page, ICON, Rect2(38, 13, 34, 34))
	_label(page, "VECTOR ARCADE", Vector2(80, 14), 23)
	_label(page, "GAME ROOM", Vector2(474, 22), 12, MINT, true)
	_button(page, "How to play", Rect2(584, 13, 115, 34), func(): open_dialog("guide"))
	_button(page, "Records", Rect2(711, 13, 92, 34), func(): open_dialog("records"))
	mute_button = _button(page, "Sound on", Rect2(1061, 13, 116, 34), func(): command.emit("mute"))
	_label(page, "//  ARCADE SERIES     /     NO. 001", Vector2(39, 77), 11, MINT, true)
	_texture(page, TITLE, Rect2(36, 100, 148, 55))
	var badge := _box(page, Rect2(207, 111, 128, 25), Color("292136"), Color("674870"))
	_label(badge, "NEON EDITION", Vector2(12, 4), 12, Color("dda4e6"), true)
	_label(page, "Draw lines. Claim territory. Outsmart the Qix.", Vector2(39, 160), 16, MUTED)
	_label(page, "PERSONAL BEST", Vector2(1048, 103), 11, MUTED, true)
	reads.best = _label(page, "000000", Vector2(1048, 121), 23, WHITE, true)
	var cabinet := _box(page, Rect2(38, 203, 849, 506))
	_label(cabinet, "+   Playfield", Vector2(18, 10), 17)
	reads.status = _label(cabinet, "STANDBY", Vector2(702, 15), 11, MINT, true)
	_place(cabinet, field, Rect2(1, 44, 847, 405))
	primary_button = _button(cabinet, "Start game", Rect2(17, 459, 140, 36), func(): command.emit("primary"), true)
	reads.hint = _label(cabinet, "ENTER TO START", Vector2(173, 471), 10, MUTED, true)
	reads.time = _label(cabinet, "00:00", Vector2(647, 469), 13, MUTED, true)
	restart_button = _button(cabinet, "Restart", Rect2(529, 460, 92, 34), func(): open_dialog("restart"))
	_button(cabinet, "Fullscreen", Rect2(717, 460, 113, 34), func(): command.emit("fullscreen"))
	var stats := _box(page, Rect2(905, 203, 273, 267))
	_label(stats, "Run telemetry", Vector2(20, 13), 19)
	_label(stats, "SCORE", Vector2(20, 57), 11, MUTED, true)
	reads.score = _label(stats, "000000", Vector2(18, 68), 38, WHITE, true)
	_label(stats, "LEVEL", Vector2(20, 127), 11, MUTED, true)
	_label(stats, "LIVES", Vector2(154, 127), 11, MUTED, true)
	reads.level = _label(stats, "01", Vector2(20, 142), 23, WHITE, true)
	for i in 3:
		life_icons.append(_texture(stats, HEART, Rect2(154 + i * 24, 149, 18, 16)))
	_label(stats, "TERRITORY", Vector2(20, 189), 11, MUTED, true)
	reads.coverage = _label(stats, "0%", Vector2(211, 184), 15, MINT, true)
	var track := ColorRect.new()
	track.color = Color("303246")
	_place(stats, track, Rect2(20, 214, 232, 7))
	meter = ColorRect.new()
	meter.color = MINT
	_place(track, meter, Rect2(0, 0, 0, 7))
	_label(stats, "Capture 75% to advance.", Vector2(20, 234), 13, MUTED)
	var legend := _box(page, Rect2(905, 486, 273, 223))
	_label(legend, "Field key", Vector2(20, 13), 19)
	var entries := [["Player", "Your tracer", "173034", "294748"], ["Qix", "Roaming threat", "312235", "4b314b"], ["Sparx", "Boundary patrol", "322b25", "493e31"], ["Territory", "Captured area", "29233b", "40344f"]]
	for i in entries.size():
		var y := 54 + i * 40
		var tile := _box(legend, Rect2(18, y - 2, 26, 26), Color(entries[i][2]), Color(entries[i][3]))
		_texture(tile, KEY_ICONS[i], Rect2(4, 4, 18, 18))
		_label(legend, entries[i][0], Vector2(54, y), 16)
		_label(legend, entries[i][1], Vector2(132, y + 2), 13, MUTED)
	_label(page, "CONTROLS", Vector2(40, 732), 11, MINT, true)
	_label(page, "W A S D / Arrows   Move       SPACE   Draw       SHIFT + SPACE   Precision       P   Pause", Vector2(139, 731), 12, MUTED, true)
	state_message = _label(cabinet, "", Vector2(95, 172), 24)
	state_message.size = Vector2(660, 112)
	state_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	state_message.add_theme_stylebox_override("normal", _style(Color("131525f5"), Color("4a4564")))
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	var factor := minf(size.x / STAGE.x, size.y / STAGE.y)
	page.scale = Vector2.ONE * factor
	page.position = (size - STAGE * factor) * .5

func sync(snapshot: Dictionary) -> void:
	data = snapshot
	reads.score.text = "%06d" % data.score
	reads.best.text = "%06d" % data.best
	reads.level.text = "%02d" % data.level
	for i in life_icons.size():
		life_icons[i].modulate = Color("f28dad") if i < data.lives else Color("443140")
	reads.coverage.text = "%d%%" % data.coverage
	meter.size.x = 232 * data.coverage / 100.0
	reads.time.text = "%02d:%02d" % [int(data.elapsed) / 60, int(data.elapsed) % 60]
	reads.status.text = {"ready":"STANDBY", "playing":"IN PLAY", "paused":"PAUSED", "life_lost":"SIGNAL LOST", "sector_clear":"SECTOR CLEAR", "game_over":"GAME OVER"}[data.state]
	primary_button.text = {"ready":"Start game", "playing":"Pause game", "paused":"Resume game", "life_lost":"Continue", "sector_clear":"Next sector", "game_over":"Play again"}[data.state]
	mute_button.text = "Sound off" if data.muted else "Sound on"
	reads.hint.text = "HOLD SPACE TO DRAW" if data.state == "playing" else "PRESS ENTER"
	restart_button.visible = data.state not in ["ready", "game_over"]
	state_message.visible = data.state not in ["ready", "playing"]
	state_message.text = {"ready":"", "playing":"", "paused":"Game paused\nPress Enter to resume", "life_lost":"Signal lost  /  %d lives left\nPress Enter to reconnect" % data.lives, "sector_clear":"Sector cleared  /  +%d bonus\nPress Enter for the next field" % (500 * data.level), "game_over":"Game over  /  %06d points\nPress Enter to play again" % data.score}[data.state]

func dialog_open() -> bool:
	return is_instance_valid(modal)

func close_dialog(resume: bool = true) -> void:
	if not dialog_open(): return
	modal.queue_free()
	modal = null
	if resume and resume_after and data.state == "paused": command.emit("pause")
	resume_after = false

func open_dialog(kind: String) -> void:
	if dialog_open() or (kind == "restart" and data.state == "ready"): return
	resume_after = data.state == "playing"
	command.emit("suspend")
	modal = ColorRect.new()
	modal.color = Color("070913d9")
	_place(page, modal, Rect2(Vector2.ZERO, STAGE))
	var card := _box(modal, Rect2(308, 160, 600, 422))
	_label(card, "VECTOR ARCADE    /    CABINET 001", Vector2(30, 26), 12, MINT, true)
	_label(card, {"guide":"How to play", "records":"Local records", "restart":"Restart this run?"}[kind], Vector2(29, 57), 33)
	var body := ""
	if kind == "guide":
		body = "01   Move along the rim with WASD or the arrow keys.\n\n02   Hold Space and move into the field to draw a trail.\n        Reconnect to the rim or territory to capture an area.\n\n03   Avoid the Qix and the Sparx. Capture 75% to advance.\n\nShift + Space: slow, double-score draw.   P: pause."
	elif kind == "records":
		if data.records.is_empty(): body = "No runs recorded yet.\n\nComplete a run to put your score on the board."
		for i in data.records.size():
			var r: Dictionary = data.records[i]
			body += "%02d        %06d points       Sector %02d       %s\n\n" % [i + 1, r.score, r.level, r.date]
	else: body = "Your score will be recorded.\nA new run starts at sector 01 with three lives."
	_label(card, body, Vector2(30, 123), 16, MUTED)
	_button(card, "Back to cabinet", Rect2(30, 359, 157, 37), func(): close_dialog(), kind != "restart")
	if kind == "restart":
		_button(card, "Restart run", Rect2(422, 359, 147, 37), func():
			close_dialog(false)
			command.emit("restart"), true)
