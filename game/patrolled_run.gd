extends "res://game/lattice_run.gd"
## Shared field enemies. The ripple lives between grid vertices; two sparks
## travel the same continuous rectangular perimeter in opposite directions.
const RIPPLE_RADII := Vector2(4.0, 2.4)
var heading := Vector2i.RIGHT
var ripple := Vector2(57, 19)
var velocity := Vector2(6.0, -3.2)
var sparks_a := 0.0
var sparks_b := float(W + H)
var turn_clock := 0.0
var turn_rate := 0.0

func reset_hazards(at: Vector2) -> void:
	ripple = at
	velocity = Vector2.from_angle(rng.randf_range(-PI, PI)) * minf(6.7 + level * .75, 16.0)
	turn_clock = 0.0
	sparks_a = W * .22
	sparks_b = W + H * .58

func advance_hazards(delta: float) -> void:
	_move_ripple(delta)
	var patrol_speed := minf(5.4 + level * .7, 14.0)
	sparks_a = fposmod(sparks_a + delta * patrol_speed, PERIMETER)
	sparks_b = fposmod(sparks_b - delta * patrol_speed * .92, PERIMETER)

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
	var r := RIPPLE_RADII
	var lo := Vector2i((p - r).floor())
	var hi := Vector2i((p + r).floor())
	if lo.x < 0 or lo.y < 0 or hi.x >= W or hi.y >= H: return false
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			if not cells[y * W + x]: continue
			var near := p.clamp(Vector2(x, y), Vector2(x + 1, y + 1))
			if ((p - near) / r).length_squared() <= 1.0: return false
	return true

# Both modes keep the connected open region containing the ripple. Use its
# simulation cell, never an interpolated render position or a rim patrol.
func bank_cut(ink: int, multiplier: int) -> void:
	_seal_from(Vector2i(ripple.floor()), ink, multiplier)

func rim_point(distance: float) -> Vector2:
	var d := fposmod(distance, PERIMETER)
	if d <= W: return Vector2(d, 0)
	d -= W
	if d <= H: return Vector2(W, d)
	d -= H
	if d <= W: return Vector2(W - d, H)
	return Vector2(0, H - (d - W))

func spark_hits(p: Vector2i) -> bool:
	if invincible > 0 or (p.x != 0 and p.x != W and p.y != 0 and p.y != H): return false
	return Vector2(p).distance_squared_to(rim_point(sparks_a)) < .92 ** 2 or Vector2(p).distance_squared_to(rim_point(sparks_b)) < .92 ** 2

func ripple_cuts_trail() -> bool:
	for i in range(1, trail.size()):
		if _ripple_hits(trail[i - 1], trail[i]): return true
	return false

func _ripple_hits(a: Vector2i, b: Vector2i) -> bool:
	var radii := RIPPLE_RADII
	var near := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, (Vector2(a) - ripple) / radii, (Vector2(b) - ripple) / radii)
	return near.length_squared() <= 1.0

# Compass keys overhead; the same physical left/right inputs are quarter
# turns from the rider's bearing in the chase lens. Turn legality belongs to
# the mode, not the camera (e.g. no reversing during auto-drive).
func world_direction(axis: Vector2i, chase: bool) -> Vector2i:
	if not chase: return axis
	var right := Vector2i(-heading.y, heading.x)
	return right * axis.x - heading * axis.y

func rider_position() -> Vector2:
	return Vector2(player)

func ripple_position() -> Vector2:
	return ripple

func spark_distance(first: bool) -> float:
	return sparks_a if first else sparks_b
