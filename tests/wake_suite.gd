extends RefCounted
## Exercise the production beat resolver without a renderer, clock jitter or AI luck.
const Wake = preload("res://game/wake_run.gd")
const UP := Vector2i.UP
const DOWN := Vector2i.DOWN
const LEFT := Vector2i.LEFT
const RIGHT := Vector2i.RIGHT
const STILL := Vector2i.ZERO
var check: Callable

func _init(assertion: Callable) -> void:
	check = assertion

func fresh(hold_rival: bool = true) -> Wake:
	var w := Wake.new()
	w.rng.seed = 2718
	w.start_run()
	if hold_rival: w.stalled_until = 10000
	return w

# A single tap, then n beats without input. For ownership fixtures the rival
# is held in its ordinary stalled state; collision fixtures supply both intents.
func steer(w: Wake, direction: Vector2i, n: int) -> void:
	w.queue_turn(direction)
	for i in n: w.advance_beat()

func first_box(w: Wake) -> void:
	steer(w, UP, 8)
	steer(w, LEFT, 16)
	steer(w, DOWN, 8)

func run_all() -> void:
	_driving()
	_simultaneous_impacts()
	_expiry_and_stalls()
	_ownership()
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
	check.call(w.beat == count and w.elapsed == clock and w.player == at, "pause freezes positions and the wake-expiry clock")
	w.primary()
	w.tick(Wake.STEP, STILL, false, false)
	check.call(w.player == at + RIGHT, "a buffered turn does not fire after resume")
	w = fresh()
	w.player = Vector2i(Wake.W - 1, Wake.H)
	steer(w, RIGHT, 2)
	check.call(w.player == Vector2i(Wake.W, Wake.H - 1) and w.trail.is_empty(), "auto-drive rounds rim corners without starting a cut")
	var a := fresh(false)
	var b := fresh(false)
	for i in 180: a.tick(1.0 / 60, STILL, false, false)
	for i in 30: b.tick(.1, STILL, false, false)
	check.call(a.beat == 42 and a.beat == b.beat and a.rival == b.rival and a.player == b.player and a.rival_wake.size() == b.rival_wake.size(), "fixed beats and seeded rival do not depend on frame grouping")

func _simultaneous_impacts() -> void:
	for swap in [false, true]:
		var w := fresh()
		steer(w, UP, 3)
		var spawn := w.anchor
		w.rival = w.player + LEFT * (1 if swap else 2)
		var last := w.rival
		w.resolve_moves(LEFT, RIGHT)
		var label := "edge swap" if swap else "same vertex"
		check.call(w.lives == 2 and w.state == "life_lost" and w.player == spawn, "%s: exactly one player life is lost" % label)
		check.call(w.rival == last and w.stalled_until == w.beat + Wake.STALL_TICKS, "%s: the rival also stalls in place" % label)
		check.call(w.claimed == 0 and w.trail.is_empty() and w.walls.count(1) == 0, "%s: failed filament is removed before ownership" % label)

	var w := fresh()
	first_box(w)
	steer(w, LEFT, 4)
	steer(w, UP, 8)
	steer(w, RIGHT, 3)
	# Both riders are in open space on different sides of the same convex
	# corner of the first bank. The attempted latch is also an impact.
	var corner := Vector2i(32, Wake.H - 8)
	w.rival = corner + UP
	check.call(w.player + RIGHT == corner and w.safe_vertex(corner), "last-edge fixture reaches an existing rail on this beat")
	w.resolve_moves(RIGHT, DOWN)
	check.call(w.lives == 2 and w.banks == 1 and w.claimed == 128 and w.score == 128, "a crash on the banking beat never awards the unfinished cut")
	check.call(w.player == Vector2i(28, Wake.H) and w.trail.is_empty(), "after a failed bank the shuttle reconnects at its last latch")

	w = fresh()
	steer(w, UP, 6)
	steer(w, LEFT, 4)
	steer(w, DOWN, 2)
	steer(w, RIGHT, 4)
	check.call(w.state == "life_lost" and w.lives == 2 and w.score == 0, "crossing your own unbanked filament costs a life")

func _expiry_and_stalls() -> void:
	var w := fresh()
	steer(w, UP, 6)
	var top := w.player
	var length := w.trail.size()
	w.rival = w.anchor + Vector2i(-1, -3)
	var hit_from := w.rival
	w.resolve_moves(RIGHT, RIGHT)
	check.call(w.rival == hit_from and w.trail.size() == length + 1 and w.player == top + RIGHT and w.lives == 3, "rival hits the middle of a player wake: rider stalls; cut survives")
	for i in Wake.STALL_TICKS - 1: w.advance_beat()
	check.call(w.rival == hit_from and w.rival_wake.is_empty(), "a stalled rival emits no wake and holds its last free vertex")
	w.advance_beat()
	check.call(w.rival != hit_from and w.rival_wake.size() == 1, "rival restarts on the scheduled beat")

	w = fresh(false)
	var obstacle := w.rival + RIGHT
	w.rival_wake.append(Wake.Strand.new(obstacle, obstacle + RIGHT, Wake.WAKE_TICKS))
	var prior := w.rival
	w.resolve_moves(RIGHT, RIGHT)
	check.call(w.rival == prior and w.stalled_until > w.beat and w.lives == 3, "the rival's own live strand is solid to its head")
	for expiry in [1, 2]:
		w = fresh()
		var next := w.player + UP
		w.rival_wake.append(Wake.Strand.new(next, next + LEFT, expiry))
		steer(w, UP, 1)
		if expiry == 1:
			check.call(w.player == next and w.trail.size() == 2 and w.rival_wake.is_empty(), "expiry happens before simultaneous proposals, not a beat later")
		else:
			check.call(w.state == "life_lost" and w.lives == 2 and w.trail.is_empty(), "even the last live beat of an ageing strand is hazardous")

func _ownership() -> void:
	var w := fresh()
	steer(w, UP, 4)
	steer(w, LEFT, 6)
	steer(w, DOWN, 4)
	check.call(w.coverage_tenths() == 5 and w.coverage() == 0, "small cuts show fractional progress without rounding up to the goal")
	w = fresh()
	var buried := Vector2i(36, Wake.H - 4)
	w.rival_wake.append(Wake.Strand.new(buried, buried + UP, 90))
	first_box(w)
	check.call(w.banks == 1 and w.claimed == 128 and w.score == 128 and w.trail.is_empty(), "first weave banks exactly the rectangle's cells")
	check.call(w.rival_wake.is_empty() and w.walls.count(1) == 0, "no live obstacle is left in the banked weave")
	steer(w, RIGHT, 16)
	steer(w, UP, 8)
	var corner := Vector2i(48, Wake.H - 8)
	check.call(w.player == corner and w.anchor == corner and w.trail.is_empty(), "a bank's outside edge becomes rideable rail")
	steer(w, RIGHT, 4)
	check.call(w.anchor == corner and w.trail.size() == 5, "a cut can launch from the newly built rail")
	steer(w, DOWN, 8)
	check.call(w.claimed == 160 and w.score == 160 and w.banks == 2, "the next latch only awards fresh ground")

	w = fresh()
	first_box(w)
	steer(w, RIGHT, 16)
	steer(w, UP, 8)
	steer(w, RIGHT, 2)
	steer(w, UP, 2)
	steer(w, LEFT, 2)
	steer(w, DOWN, 2)
	check.call(w.state == "life_lost" and w.player == corner and w.banks == 1, "returning to the same launch point hits the live wake instead of banking")

	w = fresh()
	w.rival = Vector2i(20, 18)
	# Even a synthetic rim-to-rim wake must not partition the ownership flood.
	for y in Wake.H: w.rival_wake.append(Wake.Strand.new(Vector2i(12, y), Vector2i(12, y + 1), 100))
	steer(w, RIGHT, 24)
	steer(w, UP, Wake.H)
	check.call(w.coverage() == 25 and w.claimed == 24 * Wake.H and w.cells[0] == 0 and w.cells[Wake.W - 1] == 1, "rival on left protects all left cells, irrespective of the temporary wall")
	steer(w, STILL, 40)
	check.call(w.rival_wake.is_empty() and w.claimed == w.cells.count(1) and w.claimed == 24 * Wake.H, "expiry cannot undo or extend a bank")

func _endings() -> void:
	var w := fresh()
	var ledger: Array = []
	w.finished.connect(func(p, l, t): ledger.append([p, l, t]))
	w.rival = Vector2i(84, 18)
	steer(w, RIGHT, 24)
	steer(w, UP, Wake.H)
	check.call(w.coverage() == 75 and w.claimed == 72 * Wake.H and w.cells[0] == 1 and w.cells[Wake.W - 1] == 0, "the same cut banks the larger side when the stalled rival is on the right")
	check.call(w.state == "victory" and w.level == 1 and w.score == w.claimed + 500 and ledger.size() == 1, "exactly 75 percent ends the duel, pays the finish bonus and records it once")
	w.advance_beat()
	w.primary()
	check.call(w.state == "playing" and w.score == 0 and w.banks == 0 and w.lives == 3 and ledger.size() == 1, "replay is a fresh duel, not a new sector or a duplicate record")
	for i in 3:
		w.stalled_until = 10000
		var trap := w.player + UP
		w.rival_wake.append(Wake.Strand.new(trap, trap + LEFT, w.beat + 5))
		steer(w, UP, 1)
		if w.lives > 0: w.primary()
	check.call(w.state == "game_over" and w.lives == 0 and ledger.size() == 2, "three crashes end and record the duel")

	# Full match with the normal moving opponent, no fabricated collisions or
	# ownership. The second departure is chosen from the still-open half.
	w = fresh(false)
	w.rng.seed = 7
	steer(w, UP, Wake.H)
	steer(w, RIGHT if w.rival.x > w.player.x else LEFT, 24)
	steer(w, DOWN, Wake.H)
	check.call(w.state == "victory" and w.banks == 2 and w.lives == 3, "a complete duel can be won by steering alone against the live rival")
