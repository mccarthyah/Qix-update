extends Control

const Run = preload("res://game/run.gd")
const Field = preload("res://game/field.gd")
const Native = preload("res://game/native.gd")
const SOUNDS := {
	"start": preload("res://assets/audio/start.wav"), "claim": preload("res://assets/audio/claim.wav"),
	"draw": preload("res://assets/audio/draw.wav"), "clear": preload("res://assets/audio/clear.wav"),
	"loss": preload("res://assets/audio/loss.wav")
}
const PROFILE := "user://vector_arcade.cfg"
const KEY_DIRS := {
	KEY_W: Vector2i.UP, KEY_UP: Vector2i.UP, KEY_S: Vector2i.DOWN, KEY_DOWN: Vector2i.DOWN,
	KEY_A: Vector2i.LEFT, KEY_LEFT: Vector2i.LEFT, KEY_D: Vector2i.RIGHT, KEY_RIGHT: Vector2i.RIGHT
}

var run := Run.new()
var field := Field.new()
var speaker := AudioStreamPlayer.new()
var ui: Native
var client: JavaScriptObject
var callback: JavaScriptObject
var keys: Array[int] = []
var direction := Vector2i.ZERO
var draw_held := false
var slow_held := false
var muted := false
var best := 0
var records: Array = []
var last_second := -1

func _ready() -> void:
	_load_profile()
	field.setup(run)
	add_child(speaker)
	speaker.volume_db = -6.0
	run.sound.connect(_sound)
	run.changed.connect(_changed)
	run.finished.connect(_record)
	if OS.has_feature("web"):
		var browser := JavaScriptBridge.get_interface("window")
		if browser != null and browser.hasOwnProperty("VectorCabinet"):
			client = browser.VectorCabinet
	if client != null:
		add_child(field)
		field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		callback = JavaScriptBridge.create_callback(_web_command)
		client.attach(callback)
		field.low_motion = bool(client.reducedMotion)
	else:
		ui = Native.new()
		add_child(ui)
		ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ui.setup(field)
		ui.command.connect(command)
	_changed()

func _load_profile() -> void:
	var f := ConfigFile.new()
	if f.load(PROFILE) != OK: return
	best = maxi(0, int(f.get_value("cabinet", "best", 0)))
	muted = bool(f.get_value("cabinet", "muted", false))
	var saved = f.get_value("cabinet", "records", [])
	if saved is Array:
		for item in saved:
			if item is Dictionary and item.has_all(["score", "level", "seconds", "date"]):
				records.append(item)
			if records.size() == 5: break

func _save_profile() -> void:
	var f := ConfigFile.new()
	f.set_value("cabinet", "best", best)
	f.set_value("cabinet", "muted", muted)
	f.set_value("cabinet", "records", records)
	if f.save(PROFILE) != OK: push_warning("Local records could not be saved.")
	elif OS.has_feature("web"): JavaScriptBridge.force_fs_sync()

func _record(points: int, sector: int, seconds: int) -> void:
	records.append({"score": points, "level": sector, "seconds": seconds, "date": Time.get_date_string_from_system()})
	records.sort_custom(func(a, b): return a.score > b.score if a.score != b.score else a.level > b.level)
	if records.size() > 5: records.resize(5)
	_save_profile()

func _changed() -> void:
	if run.score > best:
		best = run.score
		_save_profile()
	var snapshot := {"state": run.state, "score": run.score, "best": best, "level": run.level,
		"lives": run.lives, "coverage": run.coverage(), "elapsed": floori(run.elapsed),
		"reason": run.loss_reason, "muted": muted, "records": records}
	if client != null: client.sync(JSON.stringify(snapshot))
	elif ui != null: ui.sync(snapshot)

func _sound(cue: String) -> void:
	if muted: return
	speaker.stream = SOUNDS[cue]
	speaker.play()

func _physics_process(delta: float) -> void:
	run.tick(delta, direction, draw_held, slow_held)
	var second := floori(run.elapsed)
	if second != last_second:
		last_second = second
		_changed()

func _reset_keys() -> void:
	keys.clear()
	direction = Vector2i.ZERO
	draw_held = false
	slow_held = false

func _web_command(args: Array) -> void:
	if args.is_empty(): return
	var action := str(args[0])
	if action == "input" and args.size() == 4:
		direction = {"up": Vector2i.UP, "down": Vector2i.DOWN, "left": Vector2i.LEFT, "right": Vector2i.RIGHT}.get(str(args[1]), Vector2i.ZERO)
		draw_held = bool(args[2])
		slow_held = bool(args[3])
	else: command(action)

func command(action: String) -> void:
	match action:
		"primary":
			_reset_keys()
			run.primary()
		"restart":
			_reset_keys()
			run.start_run()
		"pause":
			_reset_keys()
			run.toggle_pause()
		"suspend":
			_reset_keys()
			if run.state == "playing": run.toggle_pause()
		"mute":
			muted = not muted
			if muted: speaker.stop()
			else: _sound("draw")
			_save_profile()
			_changed()
		"fullscreen":
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _input(event: InputEvent) -> void:
	if client != null or ui == null or not event is InputEventKey or event.echo: return
	var key := int(event.physical_keycode)
	if ui.dialog_open():
		if event.pressed and key == KEY_ESCAPE: ui.close_dialog()
		return
	if KEY_DIRS.has(key):
		keys.erase(key)
		if event.pressed: keys.append(key)
		direction = KEY_DIRS[keys.back()] if not keys.is_empty() else Vector2i.ZERO
	elif key == KEY_SPACE: draw_held = event.pressed
	elif key == KEY_SHIFT: slow_held = event.pressed
	elif event.pressed:
		match key:
			KEY_ENTER, KEY_KP_ENTER: command("primary")
			KEY_P, KEY_ESCAPE: command("pause")
			KEY_M: command("mute")
			KEY_F, KEY_F11: command("fullscreen")
			KEY_R: ui.open_dialog("restart")
			_: return
	get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and client == null: command("suspend")
