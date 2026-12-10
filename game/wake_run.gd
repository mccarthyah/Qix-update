extends "res://game/patrolled_run.gd"
## Wake Duel. Two simultaneous grid proposals per beat. Temporary strands never
## enter the ownership wall array, even when a strand spans the whole field.
const RATE := 14.0
const STEP := 1.0 / RATE
const WAKE_TICKS := 42
const STALL_TICKS := 16

class Strand:
	var a: Vector2i
	var b: Vector2i
	var expiry: int
	func _init(start: Vector2i, end: Vector2i, until: int) -> void:
		a = start
		b = end
		expiry = until

var hazard_motion := RandomNumberGenerator.new()
var previous_ripple := ripple
var previous_a := sparks_a
var previous_b := sparks_b
var queued := Vector2i.ZERO
var rival := Vector2i(62, 13)
var rival_heading := Vector2i.RIGHT
var previous_player := player
var previous_rival := rival
var rival_wake: Array[Strand] = []
var beat := 0
var stalled_until := 0
var waypoint := rival
var replan_at := 0

func is_duel() -> bool:
	return true

func _reset_actors() -> void:
	heading = Vector2i.RIGHT
	queued = Vector2i.ZERO
	rival = Vector2i(62, 13)
	rival_heading = Vector2i.RIGHT
	rival_wake.clear()
	previous_player = player
	previous_rival = rival
	# Keep opponent decisions independent of the ripple's random turns.
	hazard_motion.seed = rng.seed ^ 0x59A31
	reset_hazards(Vector2(W * .31, H * .39), hazard_motion)
	_snap_hazards()
	beat = 0
	stalled_until = 0
	replan_at = 0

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
	previous_rival = rival
	super()

func _on_respawn() -> void:
	_snap_hazards()
	previous_rival = rival
	previous_player = player
	queued = Vector2i.ZERO
	# Restore a tangent to a known safe rail, not an automatic new departure.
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
	advance_hazards(STEP, hazard_motion)
	invincible = maxf(0, invincible - STEP)
	while not rival_wake.is_empty() and rival_wake.front().expiry <= beat:
		rival_wake.pop_front()
	var next_heading := _player_direction()
	var rival_plan := Vector2i.ZERO if beat < stalled_until else _rival_direction()
	resolve_moves(next_heading, rival_plan)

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

func wake_at(p: Vector2i) -> bool:
	for strand in rival_wake:
		if strand.expiry > beat and (p == strand.a or p == strand.b): return true
	return false

func _rival_direction() -> Vector2i:
	if beat >= replan_at or rival.distance_squared_to(waypoint) <= 4:
		replan_at = beat + rng.randi_range(15, 32)
		waypoint = Vector2i(rng.randi_range(2, W - 2), rng.randi_range(2, H - 2))
		# Sometimes race toward the far side of a developing cut, not the tail.
		if trail.size() > 8 and rng.randf() < .48: waypoint = player + heading * 7
	var side := Vector2i(-rival_heading.y, rival_heading.x)
	var winner := rival_heading
	var best_value := -INF
	for dir: Vector2i in [rival_heading, side, -side]:
		var clearance := 0
		for n in range(1, 8):
			var p := rival + n * dir
			if safe_vertex(p) or trail_vertices.has(p) or wake_at(p): break
			clearance += 1
		if not clearance: continue
		var toward := Vector2(waypoint - rival).normalized().dot(Vector2(dir))
		var value := clearance + toward * 2.0 + (.32 if dir == rival_heading else 0.0)
		if value > best_value:
			best_value = value
			winner = dir
	# After a full stall (never while moving), a boxed-in rider can turn
	# around if its old wake has expired. Never teleport or erase a strand.
	if best_value == -INF and beat == stalled_until:
		var behind := rival - rival_heading
		if not safe_vertex(behind) and not wake_at(behind) and not trail_vertices.has(behind):
			return -rival_heading
	return winner

func resolve_moves(p_dir: Vector2i, r_dir: Vector2i) -> void:
	# Decide all hits against the same snapshot BEFORE applying either move or
	# banking. A stopped rival is still a head and still protects its open region.
	if state != "playing": return
	var p1 := player + p_dir
	var r1 := rival + r_dir
	var lays := not trail.is_empty() or not rail_edge(player, p1)
	var reason := ""
	if p_dir == Vector2i.ZERO or not _inside(p1): reason = "There was no rail ahead."
	elif trail_vertices.has(p1): reason = "You crossed your own live filament."
	elif wake_at(p1) or p1 == rival: reason = "Your shuttle struck the rival’s wake."
	elif spark_hits(player) or spark_hits(p1): reason = "A spark intercepted you on the rim."
	elif lays and (_ripple_hits(player, p1) or ripple_cuts_trail()): reason = "The ripple cut your live wake."
	var rival_hit := r_dir != Vector2i.ZERO and (safe_vertex(r1) or wake_at(r1) or trail_vertices.has(r1) or (lays and r1 == player))
	if p1 == r1 or (p1 == rival and r1 == player):
		reason = "The two shuttles collided."
		rival_hit = true
	previous_rival = rival
	previous_player = player
	if rival_hit:
		stalled_until = beat + STALL_TICKS
		replan_at = beat
		sound.emit("stall")
	elif r_dir != Vector2i.ZERO:
		rival_wake.append(Strand.new(rival, r1, beat + WAKE_TICKS))
		rival = r1
		rival_heading = r_dir
	if not reason.is_empty():
		lose_life(reason)
		return
	heading = p_dir
	if not lays:
		player = p1
		anchor = player
		return
	var departing := trail.is_empty()
	if departing:
		anchor = player
		trail.append(player)
		trail_vertices[player] = true
		sound.emit("draw")
	walls[_edge(player, p1)] = 1
	trail.append(p1)
	trail_vertices[p1] = true
	player = p1
	if safe_vertex(player):
		# A free rival vertex has four adjacent open cells: its south-east cell
		# is an unambiguous seed. resolve_moves has already ruled out touching it.
		_seal_from(rival, 1, 1)
	elif departing: changed.emit() # HUD changes from ON RAIL to WAKE LIVE.
	elif trail.size() % 12 == 0: sound.emit("pluck")

func _after_bank() -> void:
	_refit_ripple()
	# Strands swallowed by the weave must not make the newly banked rail lethal.
	for i in range(rival_wake.size() - 1, -1, -1):
		if safe_vertex(rival_wake[i].a) or safe_vertex(rival_wake[i].b): rival_wake.remove_at(i)

func _refit_ripple() -> void:
	# Ownership is still seeded ONLY by the rival. When a bank swallows the
	# roaming hazard, let it resurface in open water, away from the latch.
	if _ripple_fits(ripple): return
	for scale_factor: float in [1.0, .5, .2, .1]:
		ripple_scale = scale_factor
		var best := INF
		var pick := ripple
		for y in H:
			for x in W:
				if cells[y * W + x]: continue
				var p := Vector2(x + .5, y + .5)
				var cost := p.distance_squared_to(ripple)
				if p.distance_squared_to(player) < 49: cost += W * W
				if cost < best and _ripple_fits(p):
					best = cost
					pick = p
		if best != INF:
			ripple = pick
			previous_ripple = pick # No sweep across the banked territory.
			return

func phase() -> float:
	return clampf(step_clock / STEP, 0, 1) if state == "playing" else 1.0

func ripple_position() -> Vector2:
	return previous_ripple.lerp(ripple, phase())

func spark_distance(first: bool) -> float:
	var before := previous_a if first else previous_b
	var after := sparks_a if first else sparks_b
	return before + wrapf(after - before, -PERIMETER * .5, PERIMETER * .5) * phase()

func visual_position(previous: Vector2i, current: Vector2i) -> Vector2:
	if state != "playing": return Vector2(current)
	return Vector2(previous).lerp(Vector2(current), phase())

func rider_position() -> Vector2:
	return visual_position(previous_player, player)
