extends SceneTree
## Run with: godot --headless --path . --script tests/run_tests.gd
const Run = preload("res://game/run.gd")
var checks := 0
var failures := 0

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", description)

func fresh() -> Run:
	var run := Run.new()
	run.rng.seed = 1981
	run.primary()
	run.ripple = Vector2(19.5, 9.5)
	return run

func walk(run: Run, dir: Vector2i, n: int, draw: bool = true, slow: bool = false) -> void:
	for i in n: run.step(dir, draw, slow)

func box_cut(run: Run, slow: bool = false) -> void:
	walk(run, Vector2i.UP, 8, true, slow)
	walk(run, Vector2i.LEFT, 16, true, slow)
	walk(run, Vector2i.DOWN, 8, true, slow)

func _initialize() -> void:
	var run := Run.new()
	check(run.state == "ready", "starts in attract mode")
	run.start_run()
	var spawn := run.player
	run.step(Vector2i.DOWN, true)
	check(run.player == spawn, "cannot exit the board")
	run.step(Vector2i.UP, false)
	check(run.player == spawn and run.trail.is_empty(), "must draw to leave the rim")
	run.step(Vector2i.LEFT, false)
	check(run.player == spawn + Vector2i.LEFT and run.trail.is_empty(), "free movement on the rim")
	run.step(Vector2i.UP, true)
	check(run.trail.size() == 2, "drawing creates an exposed edge")
	run.step(Vector2i.DOWN, false)
	check(run.trail.size() == 2, "immediate reverse is ignored")
	run.step(Vector2i.UP, false)
	check(run.trail.size() == 3, "a line can continue after the draw button is released")

	run = fresh()
	box_cut(run)
	check(run.claimed == 128 and run.score == 128, "closed rectangular area scores its exact cell count")
	check(run.coverage() == 3, "coverage excludes the rim and does not round up")
	check(run.trail.is_empty() and run.walls.count(1) == 0, "sealing removes temporary walls")
	check(run.cells[40 * Run.W + 40] == 1 and run.cells[9 * Run.W + 19] == 0, "the enemy's side remains open")
	walk(run, Vector2i.UP, 8, false)
	check(run.player == Vector2i(32, Run.H - 8) and run.trail.is_empty(), "captured boundaries are safe to traverse")
	walk(run, Vector2i.UP, 4)
	walk(run, Vector2i.RIGHT, 16)
	walk(run, Vector2i.DOWN, 4)
	check(run.claimed == 192 and run.score == 192, "reconnecting to claimed territory scores only new area")

	run = fresh()
	box_cut(run, true)
	check(run.score == 256 and run.cells.count(2) == 128, "precision draw doubles points, not area")
	run = fresh()
	walk(run, Vector2i.UP, 8, true, true)
	walk(run, Vector2i.LEFT, 16, true, false)
	walk(run, Vector2i.DOWN, 8, true, true)
	check(run.score == 128 and run.cells.count(2) == 0, "mixed speed trails cannot earn precision bonus")

	run = fresh()
	run.ripple = Vector2(10, 22)
	walk(run, Vector2i.LEFT, 24, false)
	walk(run, Vector2i.UP, Run.H)
	check(run.claimed == 72 * Run.H, "can claim the larger side when the ripple is on the smaller side")
	check(run.coverage() == 75 and run.state == "sector_clear", "exactly 75 percent clears a sector")
	check(run.score == 72 * Run.H + 500, "sector bonus is awarded once")
	var previous_score := run.score
	run.primary()
	check(run.level == 2 and run.claimed == 0 and run.cells.count(0) == Run.W * Run.H, "next sector resets the board")
	check(run.lives == 3 and run.score == previous_score, "sector transition preserves lives and score")

	run = fresh()
	walk(run, Vector2i.UP, 9)
	walk(run, Vector2i.RIGHT, 6)
	walk(run, Vector2i.UP, 4)
	walk(run, Vector2i.LEFT, 3)
	walk(run, Vector2i.DOWN, 4)
	check(run.state == "life_lost" and run.lives == 2, "crossing an earlier trail edge costs one life")
	check(run.player == spawn and run.claimed == 0 and run.trail.is_empty(), "failed cuts return to the anchor without capturing")
	run.primary()
	walk(run, Vector2i.UP, 14)
	run.ripple = Vector2(spawn.x, spawn.y - 3)
	run.tick(.016, Vector2i.ZERO, false, false)
	check(run.state == "life_lost" and run.lives == 1, "Ripple crossing the middle of a trail costs a life")
	run.primary()
	run.invincible = 0.0
	run.sparks_a = Run.W + Run.H + (Run.W - spawn.x)
	run.elapsed = 5.0
	var endings: Array = []
	run.finished.connect(func(p,l,s): endings.append([p,l,s]))
	run.tick(.016, Vector2i.ZERO, false, false)
	check(run.state == "game_over" and run.lives == 0, "Spark contact on the rim can end the run")
	check(endings.size() == 1, "game over banks a run")
	run.primary()
	check(endings.size() == 1 and run.lives == 3 and run.level == 1 and run.score == 0, "replay does not bank a duplicate")

	run = fresh()
	run.toggle_pause()
	var ripple_before := run.ripple
	run.tick(1.0, Vector2i.UP, true, false)
	check(run.state == "paused" and run.elapsed == 0 and run.ripple == ripple_before and run.player == spawn, "pause freezes the entire simulation")
	run.primary()
	run.tick(.1, Vector2i.UP, true, false)
	check(run.state == "playing" and run.elapsed > 0 and run.ripple != ripple_before, "resume restores the simulation")
	check(run.rim_point(0) == Vector2.ZERO and run.rim_point(Run.PERIMETER) == Vector2.ZERO, "boundary patrol wraps continuously")
	preload("res://tests/wake_suite.gd").new(check).run_all()
	preload("res://tests/profile_suite.gd").new().run_all(check)
	_views.call_deferred() # The root viewport is ready on the first frame.

func _views() -> void:
	preload("res://tests/view_suite.gd").new().run_all(root, check)
	print("%d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)
