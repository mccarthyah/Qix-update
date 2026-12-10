extends "res://game/patrolled_run.gd"
## Wake Run: one auto-driving shuttle. Each beat moves the ripple and the rim
## patrols, resolves hits against the player's live cut, then tests the latch.
const RATE := 14.0
const STEP := 1.0 / RATE

var previous_ripple := ripple
var previous_a := sparks_a
var previous_b := sparks_b
var previous_player := player
var queued := Vector2i.ZERO
var beat := 0

func is_auto_drive() -> bool:
	return true

func _reset_actors() -> void:
	heading = Vector2i.RIGHT
	queued = Vector2i.ZERO
	previous_player = player
	reset_hazards(Vector2(W * .31, H * .39))
	_snap_hazards()
	beat = 0

func queue_turn(direction: Vector2i) -> void:
	if state != "playing" or absi(direction.x) + absi(direction.y) != 1: return
	if direction != heading and direction != -heading: queued = direction

func clear_steering() -> void:
	queued = Vector2i.ZERO

func _snap_hazards() -> void:
	previous_ripple = ripple
	previous_a = sparks_a
	previous_b = sparks_b

func toggle_pause() -> void:
	clear_steering()
	_snap_hazards()
	previous_player = player
	super()

func _on_respawn() -> void:
	_snap_hazards()
	previous_player = player
	queued = Vector2i.ZERO
	# Restore a tangent to a rail, not an automatic new departure.
	for dir: Vector2i in DIRS:
		if rail_edge(player, player + dir):
			heading = dir
			break

func tick(delta: float, _direction: Vector2i, _draw: bool, _slow: bool) -> void:
	if state != "playing": return
	elapsed += delta
	sector_time += delta
	gain_glow = maxf(0, gain_glow - delta)
	step_clock += delta
	while step_clock + 0.000001 >= STEP and state == "playing":
		step_clock = maxf(0, step_clock - STEP)
		advance_beat()

func advance_beat() -> void:
	if state != "playing": return
	beat += 1
	_snap_hazards()
	advance_hazards(STEP)
	invincible = maxf(0, invincible - STEP)
	previous_player = player
	_ride(_player_direction())

func _inside(v: Vector2i) -> bool:
	return v.x >= 0 and v.x <= W and v.y >= 0 and v.y <= H

func rail_edge(a: Vector2i, b: Vector2i) -> bool:
	if a.distance_squared_to(b) != 1 or not _inside(b): return false
	if a.y == b.y:
		if a.y == 0 or a.y == H: return true
		var x := mini(a.x, b.x)
		return _occupied(x, a.y) != _occupied(x, a.y - 1)
	if a.x == 0 or a.x == W: return true
	var y := mini(a.y, b.y)
	return _occupied(a.x, y) != _occupied(a.x - 1, y)

func _player_direction() -> Vector2i:
	var requested := queued
	queued = Vector2i.ZERO
	if not trail.is_empty(): return heading if requested == Vector2i.ZERO else requested
	if requested != Vector2i.ZERO:
		var to := player + requested
		if _inside(to) and (rail_edge(player, to) or not _safe_edge(player, to)):
			return requested
	# With no deliberate turn into open space, coast around the rail's corners.
	var right := Vector2i(-heading.y, heading.x)
	for dir: Vector2i in [heading, right, -right]:
		if rail_edge(player, player + dir): return dir
	return Vector2i.ZERO

func _ride(direction: Vector2i) -> void:
	var next := player + direction
	if direction == Vector2i.ZERO or not _inside(next):
		lose_life("There was no rail ahead.")
		return
	if trail_vertices.has(next):
		lose_life("You crossed your own live filament.")
		return
	if spark_hits(player) or spark_hits(next):
		lose_life("A spark intercepted you on the rim.")
		return
	if trail.is_empty() and rail_edge(player, next):
		heading = direction
		player = next
		anchor = player
		return
	# Check the proposed edge AND all exposed edges before awarding any land.
	if _ripple_hits(player, next) or ripple_cuts_trail():
		lose_life("The ripple cut your live wake.")
		return
	var departing := trail.is_empty()
	if departing:
		anchor = player
		trail.append(player)
		trail_vertices[player] = true
		sound.emit("draw")
	walls[_edge(player, next)] = 1
	trail.append(next)
	trail_vertices[next] = true
	heading = direction
	player = next
	if safe_vertex(player): bank_cut(1, 1)
	elif departing: changed.emit()
	elif trail.size() % 12 == 0: sound.emit("pluck")

func phase() -> float:
	return clampf(step_clock / STEP, 0, 1) if state == "playing" else 1.0

func ripple_position() -> Vector2:
	return previous_ripple.lerp(ripple, phase())

func spark_distance(first: bool) -> float:
	var before := previous_a if first else previous_b
	var after := sparks_a if first else sparks_b
	return before + wrapf(after - before, -PERIMETER * .5, PERIMETER * .5) * phase()

func rider_position() -> Vector2:
	return Vector2(previous_player).lerp(Vector2(player), phase())
