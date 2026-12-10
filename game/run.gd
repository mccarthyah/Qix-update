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
var cells := PackedByteArray()
var trail: Array[Vector2i] = []
var trail_vertices := {}
var walls := PackedByteArray()
var precision := false
var qix := Vector2(57, 19)
var velocity := Vector2(6.0, -3.2)
var sparx_a := 0.0
var sparx_b := float(W + H)
var step_clock := 0.0
var turn_clock := 0.0
var turn_rate := 0.0
var rng := RandomNumberGenerator.new()
var recorded := false

func _init() -> void:
	cells.resize(W * H)
	walls.resize(HORIZONTAL_EDGES + (W + 1) * H)
	rng.randomize()

func coverage() -> int:
	return floori(claimed * 100.0 / (W * H))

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
	qix = Vector2(W * .54, H * .45)
	velocity = Vector2.from_angle(rng.randf_range(-PI, PI)) * minf(6.7 + level * .75, 16.0)
	turn_clock = 0.0
	sparx_a = W * .22
	sparx_b = W + H * .58
	invincible = 1.8
	state = "playing"
	territory_changed.emit()
	changed.emit()

func bank_run() -> void:
	if state != "ready" and not recorded and (state == "game_over" or score > 0 or elapsed >= 1.0):
		recorded = true
		finished.emit(score, level, floori(elapsed))

func primary() -> void:
	match state:
		"ready", "game_over": start_run()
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

func tick(delta: float, direction: Vector2i, draw: bool, slow: bool) -> void:
	if state != "playing": return
	elapsed += delta
	sector_time += delta
	invincible = maxf(0.0, invincible - delta)
	gain_glow = maxf(0.0, gain_glow - delta)
	_move_qix(delta)
	var patrol_speed := minf(5.4 + level * .7, 14.0)
	sparx_a = fposmod(sparx_a + delta * patrol_speed, PERIMETER)
	sparx_b = fposmod(sparx_b - delta * patrol_speed * .92, PERIMETER)
	if _threat_collision(): return
	if direction == Vector2i.ZERO:
		step_clock = 0.0
		return
	var rate := 23.0
	if not trail.is_empty() or draw: rate = 11.5 if slow else 19.0
	step_clock += delta
	while step_clock >= 1.0 / rate and state == "playing":
		step_clock -= 1.0 / rate
		step(direction, draw, slow)

func _move_qix(delta: float) -> void:
	turn_clock -= delta
	if turn_clock <= 0.0:
		turn_rate = rng.randf_range(-1.15, 1.15)
		turn_clock = rng.randf_range(.45, 1.75)
	velocity = velocity.rotated(turn_rate * delta)
	var dx := Vector2(velocity.x * delta, 0)
	var dy := Vector2(0, velocity.y * delta)
	if _qix_fits(qix + dx): qix += dx
	else: velocity.x *= -1
	if _qix_fits(qix + dy): qix += dy
	else: velocity.y *= -1

func _qix_fits(p: Vector2) -> bool:
	for offset in [Vector2.ZERO, Vector2(3.9, 0), Vector2(-3.9, 0), Vector2(0, 2.3), Vector2(0, -2.3)]:
		var c := Vector2i((p + Vector2(offset)).floor())
		if c.x < 0 or c.x >= W or c.y < 0 or c.y >= H or cells[c.y * W + c.x] != 0:
			return false
	return true

func rim_point(distance: float) -> Vector2:
	var d := fposmod(distance, PERIMETER)
	if d <= W: return Vector2(d, 0)
	d -= W
	if d <= H: return Vector2(W, d)
	d -= H
	if d <= W: return Vector2(W - d, H)
	return Vector2(0, H - (d - W))

func _threat_collision() -> bool:
	if invincible <= 0 and trail.is_empty():
		if Vector2(player).distance_to(rim_point(sparx_a)) < .92 or Vector2(player).distance_to(rim_point(sparx_b)) < .92:
			lose_life("A Sparx caught your tracer on the rim.")
			return true
	# The Qix can cut any part of an exposed trail, not just the moving tip.
	for i in range(1, trail.size()):
		if _qix_hits(trail[i - 1], trail[i]):
			lose_life("The Qix crossed your exposed trail.")
			return true
	return false

func _qix_hits(a: Vector2i, b: Vector2i) -> bool:
	var radii := Vector2(4.0, 2.4)
	var near := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, (Vector2(a) - qix) / radii, (Vector2(b) - qix) / radii)
	return near.length_squared() <= 1.0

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

func step(direction: Vector2i, draw: bool, slow: bool = false) -> void:
	if state != "playing" or absi(direction.x) + absi(direction.y) != 1: return
	var next := player + direction
	if next.x < 0 or next.y < 0 or next.x > W or next.y > H: return
	if trail.is_empty():
		if _safe_edge(player, next):
			player = next
			anchor = player
			_threat_collision()
			return
		if not draw: return
		anchor = player
		trail.append(player)
		trail_vertices[player] = true
		precision = slow
		sound.emit("draw")
	else:
		# Ignore an immediate reversal. Crossing an older part of the line is fatal.
		if trail.size() > 1 and next == trail[-2]: return
		if trail_vertices.has(next) and next != anchor:
			lose_life("Your tracer crossed its own trail.")
			return
		precision = precision and slow
	if _qix_hits(player, next):
		lose_life("Your trail touched the Qix.")
		return
	walls[_edge(player, next)] = 1
	trail.append(next)
	trail_vertices[next] = true
	player = next
	if safe_vertex(next): _seal()

func _seal() -> void:
	# Flood the OPEN cells from the enemy. A drawn edge is a wall between cells.
	# Only unreachable cells are claimed, even when the Qix is on the smaller side.
	var reached := PackedByteArray()
	reached.resize(W * H)
	var queue := PackedInt32Array()
	queue.resize(W * H)
	var seed_cell := Vector2i(qix.floor())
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
			cells[i] = 2 if precision else 1
			gained += 1
	claimed += gained
	last_gain = gained * (2 if precision else 1) * level
	score += last_gain
	gain_glow = 1.25
	anchor = player
	_clear_trail()
	territory_changed.emit()
	if claimed * 100 >= GOAL * W * H:
		state = "sector_clear"
		score += 500 * level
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
	state = "life_lost" if lives > 0 else "game_over"
	if lives == 0: bank_run()
	sound.emit("loss")
	changed.emit()
