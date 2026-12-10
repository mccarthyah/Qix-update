extends "res://game/lattice_run.gd"
## Free Trace: the original stop-and-draw control mode.

var ripple := Vector2(57, 19)
var velocity := Vector2(6.0, -3.2)
var sparks_a := 0.0
var sparks_b := float(W + H)
var turn_clock := 0.0
var turn_rate := 0.0

func _reset_actors() -> void:
	ripple = Vector2(W * .54, H * .45)
	velocity = Vector2.from_angle(rng.randf_range(-PI, PI)) * minf(6.7 + level * .75, 16.0)
	turn_clock = 0.0
	sparks_a = W * .22
	sparks_b = W + H * .58

func tick(delta: float, direction: Vector2i, draw: bool, slow: bool) -> void:
	if state != "playing": return
	elapsed += delta
	sector_time += delta
	invincible = maxf(0.0, invincible - delta)
	gain_glow = maxf(0.0, gain_glow - delta)
	_move_ripple(delta)
	var patrol_speed := minf(5.4 + level * .7, 14.0)
	sparks_a = fposmod(sparks_a + delta * patrol_speed, PERIMETER)
	sparks_b = fposmod(sparks_b - delta * patrol_speed * .92, PERIMETER)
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

func _move_ripple(delta: float) -> void:
	turn_clock -= delta
	if turn_clock <= 0.0:
		turn_rate = rng.randf_range(-1.15, 1.15)
		turn_clock = rng.randf_range(.45, 1.75)
	velocity = velocity.rotated(turn_rate * delta)
	var dx := Vector2(velocity.x * delta, 0)
	var dy := Vector2(0, velocity.y * delta)
	if _ripple_fits(ripple + dx): ripple += dx
	else: velocity.x *= -1
	if _ripple_fits(ripple + dy): ripple += dy
	else: velocity.y *= -1

func _ripple_fits(p: Vector2) -> bool:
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
		if Vector2(player).distance_to(rim_point(sparks_a)) < .92 or Vector2(player).distance_to(rim_point(sparks_b)) < .92:
			lose_life("A spark caught your tracer on the rim.")
			return true
	# The ripple can cut any part of an exposed trail, not just the moving tip.
	for i in range(1, trail.size()):
		if _ripple_hits(trail[i - 1], trail[i]):
			lose_life("The ripple crossed your exposed trail.")
			return true
	return false

func _ripple_hits(a: Vector2i, b: Vector2i) -> bool:
	var radii := Vector2(4.0, 2.4)
	var near := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, (Vector2(a) - ripple) / radii, (Vector2(b) - ripple) / radii)
	return near.length_squared() <= 1.0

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
	if _ripple_hits(player, next):
		lose_life("Your trail touched the ripple.")
		return
	walls[_edge(player, next)] = 1
	trail.append(next)
	trail_vertices[next] = true
	player = next
	if safe_vertex(next): _seal_from(Vector2i(ripple.floor()), 2 if precision else 1, (2 if precision else 1) * level)
