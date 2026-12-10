extends Control

const Game = preload("res://game/patrolled_run.gd")
const Wake = preload("res://game/wake_run.gd")
const Trace = preload("res://game/run.gd")
const Profile = preload("res://game/profile.gd")
const Field = preload("res://game/field.gd")
const Native = preload("res://game/native.gd")
const SOUNDS := {
	"start": preload("res://assets/audio/start.wav"), "claim": preload("res://assets/audio/claim.wav"),
	"draw": preload("res://assets/audio/draw.wav"), "clear": preload("res://assets/audio/clear.wav"),
	"loss": preload("res://assets/audio/loss.wav"), "stall": preload("res://assets/audio/stall.wav"),
	"pluck": preload("res://assets/audio/pluck.wav"), "weave": preload("res://assets/audio/weave.wav")
}
const WEB_DIRS := {"up": Vector2i.UP, "down": Vector2i.DOWN, "left": Vector2i.LEFT, "right": Vector2i.RIGHT}
const KEY_DIRS := {
	KEY_W: Vector2i.UP, KEY_UP: Vector2i.UP, KEY_S: Vector2i.DOWN, KEY_DOWN: Vector2i.DOWN,
	KEY_A: Vector2i.LEFT, KEY_LEFT: Vector2i.LEFT, KEY_D: Vector2i.RIGHT, KEY_RIGHT: Vector2i.RIGHT
}

var run: Game
var profile := Profile.new()
var field := Field.new()
var speaker := AudioStreamPlayer.new()
var ui: Native
var client: JavaScriptObject
var callback: JavaScriptObject
var keys: Array[int] = []
var held_axis := Vector2i.ZERO
var direction := Vector2i.ZERO
var draw_held := false
var slow_held := false
var last_second := -1
var last_edges := 0

func _ready() -> void:
	var legacy := OS.get_user_data_dir().get_base_dir().path_join("QIX — Neon Edition/vector_arcade.cfg")
	profile.restore(Profile.FILE, legacy)
	_install_mode(profile.mode)
	add_child(speaker)
	speaker.volume_db = -6.0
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
	field.set_lens(profile.chase)
	_changed()

func _install_mode(mode: String) -> void:
	if run != null:
		run.bank_run() # Still attributed to the outgoing ledger.
		run.sound.disconnect(_sound)
		run.changed.disconnect(_changed)
		run.finished.disconnect(_record)
	profile.mode = mode
	run = Wake.new() if mode == "wake" else Trace.new()
	field.setup(run)
	run.sound.connect(_sound)
	run.changed.connect(_changed)
	run.finished.connect(_record)
	last_second = -1

func _record(points: int, sector: int, seconds: int) -> void:
	profile.add_run(points, sector, seconds, run.banks)
	profile.save()

func _changed() -> void:
	var mode := profile.mode
	if run.score > profile.best[mode]:
		profile.best[mode] = run.score
		profile.save()
	last_edges = maxi(0, run.trail.size() - 1)
	var snapshot := {"mode": mode, "state": run.state, "score": run.score, "best": profile.best[mode], "level": run.level,
		"banks": run.banks, "edges": last_edges, "lives": run.lives, "coverage": run.coverage_tenths() / 10.0 if run.is_duel() else run.coverage(), "elapsed": floori(run.elapsed),
		"reason": run.loss_reason, "chase": field.chase, "muted": profile.muted, "records": profile.records[mode]}
	if client != null: client.sync(JSON.stringify(snapshot))
	elif ui != null: ui.sync(snapshot)

func _sound(cue: String) -> void:
	if profile.muted: return
	speaker.pitch_scale = 1.0 + minf(.75, run.trail.size() * .008) if cue == "pluck" else 1.0
	speaker.stream = SOUNDS["weave" if run.is_duel() and cue == "claim" else cue]
	speaker.play()

func _physics_process(delta: float) -> void:
	run.tick(delta, direction, draw_held, slow_held)
	var edges := maxi(0, run.trail.size() - 1)
	var second := floori(run.elapsed)
	if second != last_second:
		last_second = second
		_changed()
	elif edges != last_edges:
		# Only the live-length instrument needs a per-edge update.
		last_edges = edges
		if client != null: client.filament(edges)
		elif ui != null: ui.filament(edges)

func _reset_keys() -> void:
	run.clear_steering()
	keys.clear()
	held_axis = Vector2i.ZERO
	direction = Vector2i.ZERO
	draw_held = false
	slow_held = false

# Resolve a chase input at key-down, NOT every tick: holding Left in Free
# Trace turns once and travels straight until released. Changing lenses does
# not change a held world direction or consume an already queued duel turn.
func _hold_axis(axis: Vector2i) -> void:
	if held_axis == axis: return
	held_axis = axis
	direction = run.world_direction(axis, field.chase)

func _web_command(args: Array) -> void:
	if args.is_empty(): return
	var action := str(args[0])
	if action == "input" and args.size() == 4:
		_hold_axis(WEB_DIRS.get(str(args[1]), Vector2i.ZERO))
		draw_held = bool(args[2])
		slow_held = bool(args[3])
	elif action == "turn" and args.size() == 2:
		run.queue_turn(run.world_direction(WEB_DIRS.get(str(args[1]), Vector2i.ZERO), field.chase))
	else: command(action)

func command(action: String) -> void:
	match action:
		"mode_wake", "mode_trace":
			var mode := action.trim_prefix("mode_")
			if mode == profile.mode: return
			_reset_keys()
			_install_mode(mode)
			profile.save()
			_changed()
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
		"camera":
			profile.chase = not field.chase
			field.set_lens(profile.chase)
			profile.save()
			_changed()
		"mute":
			profile.muted = not profile.muted
			if profile.muted: speaker.stop()
			else: _sound("draw")
			profile.save()
			_changed()
		"fullscreen":
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _input(event: InputEvent) -> void:
	if client != null or ui == null or not event is InputEventKey or event.echo: return
	var key := int(event.physical_keycode)
	if ui.dialog_open():
		if event.pressed and key == KEY_ESCAPE:
			ui.close_dialog()
			get_viewport().set_input_as_handled()
		return
	if key in [KEY_ENTER, KEY_KP_ENTER] and get_viewport().gui_get_focus_owner() is Button:
		return # Let the player activate a Tab-focused cabinet control.
	if KEY_DIRS.has(key):
		keys.erase(key)
		if event.pressed:
			keys.append(key)
			run.queue_turn(run.world_direction(KEY_DIRS[key], field.chase))
		_hold_axis(KEY_DIRS[keys.back()] if not keys.is_empty() else Vector2i.ZERO)
	elif key == KEY_SPACE: draw_held = event.pressed
	elif key == KEY_SHIFT: slow_held = event.pressed
	elif event.pressed:
		match key:
			KEY_ENTER, KEY_KP_ENTER: command("primary")
			KEY_P, KEY_ESCAPE: command("pause")
			KEY_M: command("mute")
			KEY_C: command("camera")
			KEY_F, KEY_F11: command("fullscreen")
			KEY_R: ui.open_dialog("restart")
			_: return
	get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and client == null: command("suspend")
