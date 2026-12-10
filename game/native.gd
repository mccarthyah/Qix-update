extends Control
## Native Windows cabinet. Web uses semantic HTML around the very same scene/model.
signal command(action: String)
const DISPLAY = preload("res://assets/fonts/display.ttf")
const MONO = preload("res://assets/fonts/mono.ttf")
const ICON = preload("res://assets/art/mark.svg")
const TITLE = preload("res://assets/art/wordmark.svg")
const HEART = preload("res://assets/art/heart.svg")
const KEY_ICONS := [preload("res://assets/art/key-player.svg"), preload("res://assets/art/key-ripple.svg"), preload("res://assets/art/key-spark.svg"), preload("res://assets/art/key-territory.svg")]
const DUEL_ICONS := [preload("res://assets/art/key-shuttle.svg"), preload("res://assets/art/key-rival.svg"), preload("res://assets/art/key-wake.svg"), preload("res://assets/art/key-weave.svg"), KEY_ICONS[1], KEY_ICONS[2]]
const DUEL_KEY := [["Shuttle", "Your rider"], ["Rival", "Opposing rider"], ["Wake", "Live hazard"], ["Weave", "Banked ground"], ["Ripple", "Cuts live wakes"], ["Sparks", "Patrol the rim"]]
const TRACE_KEY := [["Tracer", "Your cursor"], ["Ripple", "Roaming threat"], ["Spark", "Boundary patrol"], ["Territory", "Captured area"]]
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
var key_tiles: Array[Panel] = []
var key_icons: Array[TextureRect] = []
var key_names: Array[Label] = []
var key_captions: Array[Label] = []
var mode_buttons := {}
var switch_to := ""
var life_icons: Array[TextureRect] = []
var primary_button: Button
var mute_button: Button
var camera_button: Button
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
	btn.add_theme_color_override("font_focus_color", Color("0e2427") if accent else WHITE)
	btn.add_theme_color_override("font_hover_color", Color("0e2427") if accent else MINT)
	btn.add_theme_stylebox_override("normal", _style(MINT if accent else Color("1c1f2e"), MINT if accent else BORDER, 5))
	btn.add_theme_stylebox_override("hover", _style(MINT.lightened(.15) if accent else Color("2a2c40"), MINT if accent else Color("53556c"), 5))
	btn.add_theme_stylebox_override("pressed", _style(MINT.darkened(.12) if accent else BG, MINT, 5))
	btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	btn.pressed.connect(func():
		btn.release_focus() # After activation, Enter belongs to the game again.
		action.call())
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
	_label(page, "//  ARCADE PLAYTEST   /     NO. 001", Vector2(39, 77), 11, MINT, true)
	_texture(page, TITLE, Rect2(37, 104, 336, 43))
	var badge := _box(page, Rect2(392, 111, 135, 25), Color("302724"), Color("685046"))
	_label(badge, "ELECTRIC LOOM", Vector2(12, 4), 12, Color("e6ba9a"), true)
	reads.subtitle = _label(page, "Ride the rail. Weave a wake. Bring it home.", Vector2(39, 160), 16, MUTED)
	_label(page, "PERSONAL BEST", Vector2(1048, 103), 11, MUTED, true)
	reads.best = _label(page, "000000", Vector2(1048, 121), 23, WHITE, true)
	var cabinet := _box(page, Rect2(38, 203, 849, 506))
	reads.arena = _label(cabinet, "+   Loom arena", Vector2(18, 10), 17)
	mode_buttons.wake = _button(cabinet, "Wake Duel", Rect2(388, 7, 113, 30), func(): select_mode("wake"))
	mode_buttons.trace = _button(cabinet, "Free Trace", Rect2(505, 7, 113, 30), func(): select_mode("trace"))
	reads.status = _label(cabinet, "STANDBY", Vector2(702, 15), 11, MINT, true)
	_place(cabinet, field, Rect2(1, 44, 847, 405))
	primary_button = _button(cabinet, "Start game", Rect2(17, 459, 140, 36), func(): command.emit("primary"), true)
	reads.hint = _label(cabinet, "ENTER TO START", Vector2(173, 471), 10, MUTED, true)
	reads.time = _label(cabinet, "00:00", Vector2(647, 469), 13, MUTED, true)
	camera_button = _button(cabinet, "Chase cam  [C]", Rect2(369, 460, 142, 34), func(): command.emit("camera"))
	restart_button = _button(cabinet, "Restart", Rect2(529, 460, 92, 34), func(): open_dialog("restart"))
	_button(cabinet, "Fullscreen", Rect2(717, 460, 113, 34), func(): command.emit("fullscreen"))
	var stats := _box(page, Rect2(905, 203, 273, 267))
	_label(stats, "Run telemetry", Vector2(20, 13), 19)
	_label(stats, "SCORE", Vector2(20, 57), 11, MUTED, true)
	reads.score = _label(stats, "000000", Vector2(18, 68), 38, WHITE, true)
	reads.metric = _label(stats, "BANKS", Vector2(20, 127), 11, MUTED, true)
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
	reads.goal = _label(stats, "Bank 75% to win the duel.", Vector2(20, 234), 13, MUTED)
	var legend := _box(page, Rect2(905, 486, 273, 223))
	_label(legend, "Field key", Vector2(20, 13), 19)
	for i in DUEL_KEY.size():
		var y := 46 + i * 28
		var tile := _box(legend, Rect2(18, y - 2, 26, 26))
		key_tiles.append(tile)
		key_icons.append(_texture(tile, DUEL_ICONS[i], Rect2(4, 4, 18, 18)))
		key_names.append(_label(legend, DUEL_KEY[i][0], Vector2(54, y), 16))
		key_captions.append(_label(legend, DUEL_KEY[i][1], Vector2(132, y + 2), 13, MUTED))
	_label(page, "CONTROLS", Vector2(40, 732), 11, MINT, true)
	reads.controls = _label(page, "W A S D / Arrows   Move       SPACE   Draw       SHIFT + SPACE   Precision       P   Pause", Vector2(139, 731), 12, MUTED, true)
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

func select_mode(mode: String) -> void:
	if mode == data.mode: return
	if data.state in ["ready", "victory", "game_over"]: command.emit("mode_" + mode)
	else:
		switch_to = mode
		open_dialog("switch")

func sync(snapshot: Dictionary) -> void:
	var mode_changed: bool = data.get("mode", "") != snapshot.mode
	var lens_changed: bool = not data.has("chase") or data.chase != snapshot.chase
	data = snapshot
	var duel: bool = data.mode == "wake"
	if mode_changed:
		for mode in mode_buttons:
			var btn: Button = mode_buttons[mode]
			btn.add_theme_stylebox_override("normal", _style(Color("1b3636") if mode == data.mode else PANEL, Color("34625b") if mode == data.mode else BORDER, 4))
			btn.add_theme_color_override("font_color", MINT if mode == data.mode else MUTED)
		var entries := DUEL_KEY if duel else TRACE_KEY
		var colors := [Color("193534"), Color("382b27") if duel else Color("38273b"), Color("2f2940") if duel else Color("382f25"), Color("25323c"), Color("38273b"), Color("382f25")]
		for i in key_tiles.size():
			var y := 46 + i * 28 if duel else 54 + i * 40
			for part: Control in [key_tiles[i], key_names[i], key_captions[i]]: part.visible = i < entries.size()
			if i >= entries.size(): continue
			key_tiles[i].position.y = y - 2
			key_names[i].position.y = y
			key_captions[i].position.y = y + 2
			key_tiles[i].add_theme_stylebox_override("panel", _style(colors[i], colors[i].lightened(.1), 4))
			key_icons[i].texture = DUEL_ICONS[i] if duel else KEY_ICONS[i]
			key_names[i].text = entries[i][0]
			key_captions[i].text = entries[i][1]
		reads.arena.text = "+   Loom arena" if duel else "+   Trace field"
		reads.subtitle.text = "Ride the rail. Weave a wake. Bring it home." if duel else "Draw at your own pace. Bring the line back to safety."
		reads.metric.text = "BANKS" if duel else "LEVEL"
		reads.goal.text = "Bank 75% to win the duel." if duel else "Capture 75% to advance."
	if lens_changed or mode_changed:
		camera_button.text = "Overhead  [C]" if data.chase else "Chase cam  [C]"
		camera_button.tooltip_text = "Return to the overhead field" if data.chase else "Follow behind the shuttle"
		var steering := "A / D   Turn left or right" if data.chase else "W A S D / Arrows   Tap to steer"
		if duel: reads.controls.text = steering + "      AUTO-DRIVE   Always moving      C   Camera      P   Pause"
		else:
			steering = "W / S   Forward / back    A / D   Turn" if data.chase else "W A S D / Arrows   Move"
			reads.controls.text = steering + "    SPACE   Draw    SHIFT + SPACE   Precision    C   Camera    P   Pause"
	reads.score.text = "%06d" % data.score
	reads.best.text = "%06d" % data.best
	reads.level.text = "%02d" % (data.banks if duel else data.level)
	for i in life_icons.size():
		life_icons[i].modulate = Color("f28dad") if i < data.lives else Color("443140")
	var percent := String.num(data.coverage, 1).trim_suffix(".0") + "%"
	reads.coverage.text = percent
	meter.size.x = 232 * data.coverage / 100.0
	reads.time.text = "%02d:%02d" % [int(data.elapsed) / 60, int(data.elapsed) % 60]
	reads.status.text = {"ready":"STANDBY", "playing":"IN PLAY", "paused":"PAUSED", "life_lost":"SIGNAL LOST", "sector_clear":"SECTOR CLEAR", "victory":"LOOM SECURED", "game_over":"GAME OVER"}[data.state]
	filament(data.edges)
	primary_button.text = {"ready":"Launch duel" if duel else "Start game", "playing":"Pause game", "paused":"Resume game", "life_lost":"Continue", "sector_clear":"Next sector", "victory":"New duel", "game_over":"Play again"}[data.state]
	mute_button.text = "Sound off" if data.muted else "Sound on"
	reads.hint.text = (("STEER BACK TO A RAIL" if data.edges > 0 else ("A / D TO TURN" if data.chase else "TURN INWARD TO CUT")) if duel else "HOLD SPACE TO DRAW") if data.state == "playing" else "PRESS ENTER"
	restart_button.visible = data.state not in ["ready", "game_over", "victory"]
	state_message.visible = data.state not in ["ready", "playing"]
	state_message.text = {"ready":"", "playing":"", "paused":"Game paused\nPress Enter to resume", "life_lost":"%s\n%d %s left  /  Press Enter to reconnect" % [data.reason, data.lives, "life" if data.lives == 1 else "lives"], "sector_clear":"Sector cleared  /  +%d bonus\nPress Enter for the next field" % (500 * data.level), "victory":"Loom secured  /  %s banked\nPress Enter for a new duel" % percent, "game_over":"Game over  /  %06d points\nPress Enter to play again" % data.score}[data.state]

func filament(edges: int) -> void:
	if data.state != "playing": return
	var duel: bool = data.mode == "wake"
	if edges: reads.status.text = ("WAKE %02d" if duel else "LINE %02d") % edges
	else: reads.status.text = "ON RAIL" if duel else "IN PLAY"

func dialog_open() -> bool:
	return is_instance_valid(modal)

func close_dialog(resume: bool = true) -> void:
	if not dialog_open(): return
	modal.queue_free()
	modal = null
	if resume and resume_after and data.state == "paused": command.emit("pause")
	resume_after = false

func open_dialog(kind: String) -> void:
	if dialog_open() or (kind == "restart" and data.state in ["ready", "game_over", "victory"]): return
	resume_after = data.state == "playing"
	command.emit("suspend")
	modal = ColorRect.new()
	modal.color = Color("070913d9")
	_place(page, modal, Rect2(Vector2.ZERO, STAGE))
	var card := _box(modal, Rect2(308, 160, 600, 422))
	_label(card, "VECTOR ARCADE    /    CABINET 001", Vector2(30, 26), 12, MINT, true)
	_label(card, {"guide":"How to play", "records":"Local records", "switch":"Change play mode?", "restart":"Restart this run?"}[kind], Vector2(29, 57), 33)
	var body := ""
	if kind == "guide":
		if data.mode == "wake":
			body = "01   Tap WASD or an arrow to steer. The shuttle coasts and\n        rounds rail corners. In chase cam, tap A/D to turn.\n\n02   Cut into open space; return at a different rail point.\n        Bank the side without the rival and ride its new border.\n\n03   Avoid both live wakes and the rival. The roaming ripple\n        cuts exposed filament; two sparks patrol the outer rim.\n\nBank 75% to win.  C: change camera.  P: pause."
		else: body = "01   Steer with WASD or arrows. In chase cam, hold W/S to\n        go forward/back, A/D to turn once and keep moving.\n\n02   Hold Space to leave safety. Return to the rim or woven\n        ground to bank the region without the roaming ripple.\n\n03   Protect your line from the ripple; avoid both rim sparks.\n        Capture 75% to advance. Shift + Space: double score.\n\nC: change camera.  P: pause."
	elif kind == "records":
		body = ("WAKE DUEL" if data.mode == "wake" else "FREE TRACE") + "    /    LOCAL RECORDS\n\n"
		if data.records.is_empty(): body += "No runs recorded yet.\n\nComplete a run to put your score on the board."
		for i in data.records.size():
			var r: Dictionary = data.records[i]
			var n := int(r.get("banks", 0))
			var stat: String = "%d %s" % [n, "bank" if n == 1 else "banks"] if data.mode == "wake" else "Sector %02d" % r.level
			body += "%02d        %06d points       %s       %s\n" % [i + 1, r.score, stat, r.date]
	elif kind == "switch": body = "Your run will be recorded in its current mode.\nThe other mode will open in standby. Its records are separate."
	else: body = "Your score will be recorded.\nA new run starts with three lives and an empty field."
	_label(card, body, Vector2(30, 119), 16, MUTED).add_theme_constant_override("line_spacing", 1)
	var back := _button(card, "Back to cabinet", Rect2(30, 359, 157, 37), func(): close_dialog(), kind not in ["restart", "switch"])
	var other := back
	if kind == "restart" or kind == "switch":
		var caption := "Restart run" if kind == "restart" else "Change mode"
		other = _button(card, caption, Rect2(422, 359, 147, 37), func():
			close_dialog(false)
			command.emit("restart" if kind == "restart" else "mode_" + switch_to), true)
	# Tab/arrow navigation cannot activate a cabinet control behind the modal.
	for btn: Button in [back, other]:
		var next := other if btn == back else back
		var target := btn.get_path_to(next)
		btn.focus_next = target
		btn.focus_previous = target
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]: btn.set_focus_neighbor(side, target)
	back.grab_focus()
