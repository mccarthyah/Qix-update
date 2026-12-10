extends RefCounted
## The simulation has no dependency on a viewport, keyboard, or browser.
## The tracer travels on lattice vertices; territory belongs to the cells between them.

signal changed
signal territory_changed
signal sound(cue: String)
signal finished(points: int, sector: int, seconds: int)

const W := 96
const H := 44
const GOAL := 75
const PERIMETER := 2 * (W + H)
const DIRS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const HORIZONTAL_EDGES := W * (H + 1)

var state := "ready"
var level := 1
var score := 0
var lives := 3
var claimed := 0
var elapsed := 0.0
var sector_time := 0.0
var invincible := 0.0
var last_gain := 0
var gain_glow := 0.0
var loss_reason := ""
var player := Vector2i(W / 2, H)
var anchor := player
var last_bank := player
var cells := PackedByteArray()
var trail: Array[Vector2i] = []
var trail_vertices := {}
var walls := PackedByteArray()
var precision := false
var step_clock := 0.0
var banks := 0
var rng := RandomNumberGenerator.new()
var recorded := false

func _init() -> void:
	cells.resize(W * H)
	walls.resize(HORIZONTAL_EDGES + (W + 1) * H)
	rng.randomize()

func coverage_tenths() -> int:
	return claimed * 1000 / (W * H)

func coverage() -> int:
	return coverage_tenths() / 10

func start_run() -> void:
	bank_run()
	level = 1
	score = 0
	lives = 3
	elapsed = 0.0
	recorded = false
	_new_field()
	sound.emit("start")

func _new_field() -> void:
	cells.fill(0)
	_clear_trail()
	claimed = 0
	last_gain = 0
	gain_glow = 0.0
	sector_time = 0.0
	step_clock = 0.0
	player = Vector2i(W / 2, H)
	anchor = player
	last_bank = player
	banks = 0
	_reset_actors()
	invincible = 1.8
	state = "playing"
	territory_changed.emit()
	changed.emit()

func bank_run() -> void:
	if state != "ready" and not recorded and (state in ["game_over", "victory"] or score > 0 or elapsed >= 1.0):
		recorded = true
		finished.emit(score, level, floori(elapsed))

func primary() -> void:
	match state:
		"ready", "game_over", "victory": start_run()
		"playing", "paused": toggle_pause()
		"life_lost":
			invincible = 2.0
			step_clock = 0.0
			state = "playing"
			changed.emit()
		"sector_clear":
			level += 1
			_new_field()
			sound.emit("start")

func toggle_pause() -> void:
	if state == "playing": state = "paused"
	elif state == "paused": state = "playing"
	else: return
	step_clock = 0.0
	changed.emit()

func is_duel() -> bool:
	return false

func _reset_actors() -> void:
	pass

func tick(_delta: float, _direction: Vector2i, _draw: bool, _slow: bool) -> void:
	pass

func queue_turn(_direction: Vector2i) -> void:
	pass

func clear_steering() -> void:
	pass

func _after_bank() -> void:
	pass

func _on_respawn() -> void:
	pass

func _occupied(x: int, y: int) -> bool:
	return x < 0 or y < 0 or x >= W or y >= H or cells[y * W + x] != 0

func safe_vertex(v: Vector2i) -> bool:
	return _occupied(v.x, v.y) or _occupied(v.x - 1, v.y) or _occupied(v.x, v.y - 1) or _occupied(v.x - 1, v.y - 1)

func _safe_edge(a: Vector2i, b: Vector2i) -> bool:
	if a.y == b.y:
		var x := mini(a.x, b.x)
		return _occupied(x, a.y) or _occupied(x, a.y - 1)
	var y := mini(a.y, b.y)
	return _occupied(a.x, y) or _occupied(a.x - 1, y)

func _edge(a: Vector2i, b: Vector2i) -> int:
	if a.y == b.y: return a.y * W + mini(a.x, b.x)
	return HORIZONTAL_EDGES + mini(a.y, b.y) * (W + 1) + a.x

func _seal_from(seed_cell: Vector2i, ink: int, multiplier: int) -> void:
	# Flood the OPEN cells from the enemy. A drawn edge is a wall between cells.
	# Only unreachable cells are claimed, even when the protected seed is on the smaller side.
	var reached := PackedByteArray()
	reached.resize(W * H)
	var queue := PackedInt32Array()
	queue.resize(W * H)
	var seed_index := seed_cell.y * W + seed_cell.x
	queue[0] = seed_index
	reached[seed_index] = 1
	var head := 0
	var tail := 1
	while head < tail:
		var id := queue[head]
		head += 1
		var c := Vector2i(id % W, id / W)
		for d: Vector2i in DIRS:
			var n := c + d
			if n.x < 0 or n.y < 0 or n.x >= W or n.y >= H: continue
			var ni := n.y * W + n.x
			if reached[ni] or cells[ni]: continue
			var edge_id: int
			if d.x != 0: edge_id = HORIZONTAL_EDGES + c.y * (W + 1) + maxi(c.x, n.x)
			else: edge_id = maxi(c.y, n.y) * W + c.x
			if walls[edge_id]: continue
			reached[ni] = 1
			queue[tail] = ni
			tail += 1
	var gained := 0
	for i in range(W * H):
		if not reached[i] and not cells[i]:
			cells[i] = ink
			gained += 1
	claimed += gained
	last_gain = gained * multiplier
	if gained > 0: banks += 1
	score += last_gain
	gain_glow = 1.25
	last_bank = player
	anchor = player
	_clear_trail()
	_after_bank()
	territory_changed.emit()
	if claimed * 100 >= GOAL * W * H:
		state = "victory" if is_duel() else "sector_clear"
		score += 500 * level
		if is_duel(): bank_run()
		sound.emit("clear")
	else: sound.emit("claim")
	changed.emit()

func _clear_trail() -> void:
	trail.clear()
	trail_vertices.clear()
	walls.fill(0)
	precision = false

func lose_life(reason: String) -> void:
	lives -= 1
	loss_reason = reason
	_clear_trail()
	player = anchor
	_on_respawn()
	state = "life_lost" if lives > 0 else "game_over"
	if lives == 0: bank_run()
	sound.emit("loss")
	changed.emit()
