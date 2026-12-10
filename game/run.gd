extends "res://game/patrolled_run.gd"
## Free Trace: the original stop-and-draw control mode.

func _reset_actors() -> void:
	heading = Vector2i.RIGHT
	reset_hazards(Vector2(W * .54, H * .45), rng)

func tick(delta: float, direction: Vector2i, draw: bool, slow: bool) -> void:
	if state != "playing": return
	elapsed += delta
	sector_time += delta
	invincible = maxf(0.0, invincible - delta)
	gain_glow = maxf(0.0, gain_glow - delta)
	advance_hazards(delta, rng)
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

func _threat_collision() -> bool:
	if trail.is_empty() and spark_hits(player):
		lose_life("A spark caught your tracer on the rim.")
		return true
	if ripple_cuts_trail():
		lose_life("The ripple crossed your exposed trail.")
		return true
	return false

func step(direction: Vector2i, draw: bool, slow: bool = false) -> void:
	if state != "playing" or absi(direction.x) + absi(direction.y) != 1: return
	var next := player + direction
	if next.x < 0 or next.y < 0 or next.x > W or next.y > H: return
	if trail.is_empty():
		if _safe_edge(player, next):
			heading = direction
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
	if _ripple_hits(player, next):
		lose_life("Your trail touched the ripple.")
		return
	walls[_edge(player, next)] = 1
	trail.append(next)
	trail_vertices[next] = true
	heading = direction
	player = next
	if safe_vertex(next): _seal_from(Vector2i(ripple.floor()), 2 if precision else 1, (2 if precision else 1) * level)
