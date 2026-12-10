extends RefCounted
## Exercise the production beat resolver with the same steering and hazard updates the player gets.
const Wake = preload("res://game/wake_run.gd")
const UP := Vector2i.UP
const DOWN := Vector2i.DOWN
const LEFT := Vector2i.LEFT
const RIGHT := Vector2i.RIGHT
const STILL := Vector2i.ZERO
var check: Callable

func _init(assertion: Callable) -> void:
	check = assertion

func fresh(run_seed: int = 2718) -> Wake:
	var w := Wake.new()
	w.rng.seed = run_seed
	w.start_run()
	return w

# Pin the ripple only when isolating a specific partition or collision.
# The full-run test neither moves nor disables any enemy.
func place_ripple(w: Wake, at: Vector2) -> void:
	w.ripple = at
	w.velocity = Vector2.ZERO

func steer(w: Wake, direction: Vector2i, n: int) -> void:
	w.queue_turn(direction)
	for i in n: w.advance_beat()

func first_box(w: Wake) -> void:
	steer(w, UP, 8)
	steer(w, LEFT, 16)
	steer(w, DOWN, 8)

func run_all() -> void:
	_driving()
	_open_field()
	_ownership()
	_patrols()
	_endings()

func _driving() -> void:
	var w := fresh()
	var spawn := w.player
	w.tick(Wake.STEP * .5, STILL, false, false)
	check.call(w.beat == 0 and w.player == spawn, "a fraction of a beat cannot move the shuttle")
	w.queue_turn(UP)
	w.queue_turn(LEFT) # Reverse and redundant inputs must not dislodge the buffered turn.
	w.queue_turn(RIGHT)
	w.tick(Wake.STEP * .5, STILL, false, false)
	check.call(w.beat == 1 and w.player == spawn + UP and w.trail.size() == 2, "a tapped turn leaves the rail without a draw button")
	steer(w, DOWN, 2)
	check.call(w.player == spawn + 3 * UP, "no reversal or braking when steering is released")
	w.queue_turn(LEFT)
	w.queue_turn(RIGHT)
	w.advance_beat()
	check.call(w.player == spawn + 3 * UP + RIGHT and w.queued == STILL, "only the last legal perpendicular turn is applied, once")
	w.queue_turn(DOWN)
	w.toggle_pause()
	var at := w.player
	var clock := w.elapsed
	var count := w.beat
	w.tick(2.0, LEFT, true, true)
	check.call(w.beat == count and w.elapsed == clock and w.player == at, "pause freezes positions and the movement clock")
	w.primary()
	w.tick(Wake.STEP, STILL, false, false)
	check.call(w.player == at + RIGHT, "a buffered turn does not fire after resume")
	w = fresh()
	w.player = Vector2i(Wake.W - 1, Wake.H)
	steer(w, RIGHT, 2)
	check.call(w.player == Vector2i(Wake.W, Wake.H - 1) and w.trail.is_empty(), "auto-drive rounds rim corners without starting a cut")
	var a := fresh()
	var b := fresh()
	for i in 180: a.tick(1.0 / 60, STILL, false, false)
	for i in 30: b.tick(.1, STILL, false, false)
	check.call(a.beat == 42 and a.beat == b.beat and a.player == b.player, "fixed beats do not depend on frame grouping")
	check.call(a.ripple == b.ripple and a.sparks_a == b.sparks_a and a.sparks_b == b.sparks_b, "field and rim patrols also ignore render-frame grouping")

func _open_field() -> void:
	var w := fresh()
	place_ripple(w, Vector2(20, 18))
	steer(w, RIGHT, 14)
	check.call(w.trail.is_empty() and w.walls.count(1) == 0, "no wake is laid while the only shuttle rides the rim")
	# Ride through the previous opponent's starting vertex and bank on the far rim.
	steer(w, UP, Wake.H - 13)
	check.call(w.player == Vector2i(62, 13) and w.lives == 3 and w.walls.count(1) == w.trail.size() - 1, "open space contains only the player's cut")
	steer(w, STILL, 13)
	check.call(w.state == "playing" and w.score == 34 * Wake.H and w.walls.count(1) == 0, "that uninterrupted cut banks the side away from the ripple")

	w = fresh()
	steer(w, UP, 6)
	steer(w, LEFT, 4)
	steer(w, DOWN, 2)
	steer(w, RIGHT, 4)
	check.call(w.state == "life_lost" and w.lives == 2 and w.score == 0, "crossing your own unbanked filament still costs one life")

func _ownership() -> void:
	var w := fresh()
	steer(w, UP, 4)
	steer(w, LEFT, 6)
	steer(w, DOWN, 4)
	check.call(w.coverage_tenths() == 5 and w.coverage() == 0, "small cuts show fractional progress without rounding up to the goal")
	w = fresh()
	place_ripple(w, Vector2(20, 18))
	first_box(w)
	check.call(w.banks == 1 and w.claimed == 128 and w.score == 128 and w.trail.is_empty(), "first weave banks exactly the rectangle's cells")
	check.call(w.walls.count(1) == 0, "no live obstacle is left in the banked weave")
	steer(w, RIGHT, 16)
	steer(w, UP, 8)
	var corner := Vector2i(48, Wake.H - 8)
	check.call(w.player == corner and w.anchor == corner and w.trail.is_empty(), "a bank's outside edge becomes rideable rail")
	steer(w, RIGHT, 4)
	check.call(w.anchor == corner and w.trail.size() == 5, "a cut can launch from the newly built rail")
	steer(w, DOWN, 8)
	check.call(w.claimed == 160 and w.score == 160 and w.banks == 2, "the next latch only awards fresh ground")

	w = fresh()
	place_ripple(w, Vector2(20, 18))
	first_box(w)
	steer(w, RIGHT, 16)
	steer(w, UP, 8)
	steer(w, RIGHT, 2)
	steer(w, UP, 2)
	steer(w, LEFT, 2)
	steer(w, DOWN, 2)
	check.call(w.state == "life_lost" and w.player == corner and w.banks == 1, "returning to the same launch point hits the live wake instead of banking")

	w = fresh()
	place_ripple(w, Vector2(20.5, 18.5))
	steer(w, RIGHT, 24)
	steer(w, UP, Wake.H)
	check.call(w.coverage() == 25 and w.claimed == 24 * Wake.H and w.cells[0] == 0 and w.cells[Wake.W - 1] == 1, "a ripple on the left keeps the larger left region open")

	w = fresh()
	var pocket := Vector2(40.5, Wake.H - 4.5)
	place_ripple(w, pocket)
	first_box(w)
	check.call(w.claimed == Wake.W * Wake.H - 128 and w.cells[39 * Wake.W + 40] == 0, "enclosing the ripple protects its small pocket, not the outside")
	check.call(w.ripple == pocket and w._ripple_fits(w.ripple), "a bank never moves or shrinks the field enemy to accommodate the score")

func _endings() -> void:
	var w := fresh()
	var ledger: Array = []
	w.finished.connect(func(p, l, t): ledger.append([p, l, t]))
	place_ripple(w, Vector2(84.5, 18.5))
	steer(w, RIGHT, 24)
	steer(w, UP, Wake.H)
	check.call(w.coverage() == 75 and w.claimed == 72 * Wake.H and w.cells[0] == 1 and w.cells[Wake.W - 1] == 0, "the same cut banks the larger side when the ripple is on the right")
	check.call(w.state == "victory" and w.level == 1 and w.score == w.claimed + 500 and ledger.size() == 1, "exactly 75 percent ends the run, pays the finish bonus and records it once")
	w.advance_beat()
	w.primary()
	check.call(w.state == "playing" and w.score == 0 and w.banks == 0 and w.lives == 3 and ledger.size() == 1, "replay is a fresh Wake Run, not a new sector or a duplicate record")
	for i in 3:
		place_ripple(w, Vector2(w.player) + Vector2.UP * 2.8)
		steer(w, UP, 1)
		if w.lives > 0: w.primary()
	check.call(w.state == "game_over" and w.lives == 0 and ledger.size() == 2, "three crashes end and record the run")

	# No fixtures: steer across the field, turn into the open half before a
	# spark reaches the top rail, then split the remaining area from below.
	w = fresh(15)
	steer(w, UP, Wake.H)
	var inward := LEFT if w.ripple.x < w.player.x else RIGHT
	steer(w, inward, 3)
	steer(w, DOWN, Wake.H)
	steer(w, inward, 23)
	steer(w, UP, Wake.H)
	check.call(w.state == "victory" and w.banks == 3 and w.lives == 3, "a full run is winnable by steering with the ripple and both rim patrols moving")

func _patrols() -> void:
	var w := fresh()
	var origin := w.ripple
	var a := w.sparks_a
	var b := w.sparks_b
	w.advance_beat()
	check.call(w.ripple != origin, "the ripple roams while the shuttle is on the rail")
	check.call(w.sparks_a > a and w.sparks_b < b, "two independent sparks move in opposite directions along the rim")
	w.sparks_a = Wake.PERIMETER - .1
	w.sparks_b = .1
	w.tick(Wake.STEP * 1.5, STILL, false, false)
	check.call(w.sparks_a < 1 and w.sparks_b > Wake.PERIMETER - 1, "each spark can patrol through the corner at distance zero")
	check.call(w.rim_point(w.spark_distance(true)).length() < .4 and w.rim_point(w.spark_distance(false)).length() < .4, "visual interpolation stays on the rim, including on the wrap beat")
	w.toggle_pause()
	origin = w.ripple_position()
	a = w.spark_distance(true)
	b = w.spark_distance(false)
	w.tick(6, STILL, false, false)
	check.call(w.ripple_position() == origin and a == w.spark_distance(true) and b == w.spark_distance(false), "pause freezes the field and both rim hazards")

	w = fresh()
	w.ripple = Vector2(Wake.RIPPLE_RADII.x + .02, 20)
	w.velocity = Vector2(-7.45, 0)
	w.turn_clock = 5.0
	w.turn_rate = 0.0
	w.advance_beat()
	check.call(w.velocity.x > 0 and w._ripple_fits(w.ripple), "the full collision ellipse reflects at the outside rail")
	w.cells[20*Wake.W+22] = 1
	w.ripple = Vector2(17.9, 20.5)
	w.advance_beat()
	check.call(w.velocity.x < 0 and w._ripple_fits(w.ripple), "a roaming ripple rebounds from a woven cell instead of entering it")

	w = fresh()
	steer(w, UP, 7)
	steer(w, LEFT, 10)
	steer(w, DOWN, 6)
	# Last edge before a latch. Tip is nowhere near the hazard; the middle
	# of the earlier vertical section is inside its actual collision ellipse.
	place_ripple(w, Vector2(w.anchor) + Vector2(0, -4))
	steer(w, DOWN, 1)
	check.call(w.state == "life_lost" and w.lives == 2 and w.loss_reason.contains("ripple"), "the ripple can sever an older live segment on the banking beat")
	check.call(w.claimed == 0 and w.banks == 0 and w.score == 0 and w.player == w.anchor, "a ripple hit discards the cut, not a life plus a bank")

	for first in [true, false]:
		w = fresh()
		steer(w, UP, 3)
		steer(w, LEFT, 6)
		steer(w, DOWN, 2)
		var intercept := float(Wake.W + Wake.H + (Wake.W - w.player.x))
		if first: w.sparks_a = intercept
		else: w.sparks_b = intercept
		w.invincible = 0.0
		check.call(not w.spark_hits(w.player), "a spark does not reach one vertex inside the field")
		steer(w, DOWN, 1)
		check.call(w.state == "life_lost" and w.loss_reason.contains("spark") and w.score == 0, "either spark intercepts an unshielded rim latch before banking")
		w.primary()
		w.sparks_a = float(Wake.W + Wake.H + Wake.W - w.player.x)
		w.advance_beat()
		check.call(w.state == "playing" and w.lives == 2, "brief respawn protection lets a rider escape a spark on its latch")
