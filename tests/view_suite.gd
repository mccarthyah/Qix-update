extends RefCounted
## Drive the actual camera and the same models used by both cabinets. No GPU
## pixels are needed to check that the lens is behind the correct actor.
const Field = preload("res://game/field.gd")
const Wake = preload("res://game/wake_run.gd")
const Trace = preload("res://game/run.gd")
const Chase = preload("res://game/chase_view.gd")

func behind(lens: Chase, forward: Vector2i) -> bool:
	var bearing := Chase.world(forward)
	var offset := lens.camera.position - lens.rider.position
	var look := -lens.camera.transform.basis.z
	return offset.y > 0 and offset.dot(bearing) < -1 and look.dot(bearing) > .8

func run_all(root: Window, check: Callable) -> void:
	var duel := Wake.new()
	duel.rng.seed = 15
	duel.start_run()
	var field := Field.new()
	field.setup(duel)
	root.add_child(field)
	field.size = Vector2(800, 380)
	check.call(not field.chase and field.lens == null, "overhead is the default; it does not allocate a 3D world")
	duel.queue_turn(Vector2i.UP)
	field.set_lens(true)
	var lens := field.lens
	lens.follow(duel, .1, true, field.size)
	check.call(duel.queued == Vector2i.UP and duel.beat == 0 and behind(lens, Vector2i.RIGHT), "enter the chase camera behind the rider without consuming a buffered turn")
	duel.tick(Wake.STEP*2.5, Vector2i.ZERO, false, false)
	lens.follow(duel, .1, true, field.size)
	check.call(lens.rider.position.is_equal_approx(Chase.world(duel.rider_position())) and behind(lens, Vector2i.UP), "the chase lens follows the moving player and turns with its new bearing")
	check.call(lens.map_ripple == duel.ripple_position() and lens.map_sparks[1] == duel.rim_point(duel.spark_distance(false)), "perspective hazards and north-up radar use the live interpolated positions")
	var live := duel.trail.duplicate()
	var beat := duel.beat
	duel.queue_turn(Vector2i.LEFT)
	field.set_lens(false)
	check.call(lens.render_target_update_mode == SubViewport.UPDATE_DISABLED and duel.trail == live and duel.beat == beat and duel.queued == Vector2i.LEFT and duel.lives == 3, "leaving chase mid-cut stops the offscreen render, not the run")
	duel.toggle_pause()
	field.set_lens(true)
	lens.follow(duel, .1, false, field.size)
	check.call(field.lens == lens and duel.state == "paused" and duel.trail == live, "switch while paused without resuming or allocating a second view")

	var trace := Trace.new()
	trace.start_run()
	field.setup(trace)
	trace.step(trace.world_direction(Vector2i.LEFT, true), true)
	lens.follow(trace, .1, true, field.size)
	check.call(trace.heading == Vector2i.UP and behind(lens, Vector2i.UP) and not lens.opponent.visible, "Free Trace follows its own tracer, with no duel-only rival in the lens")
	for dir: Vector2i in Wake.DIRS:
		trace.heading = dir
		var left := trace.world_direction(Vector2i.LEFT, true)
		var right := trace.world_direction(Vector2i.RIGHT, true)
		check.call(left == Vector2i(dir.y,-dir.x) and right == -left and trace.world_direction(Vector2i.UP, true) == dir and trace.world_direction(Vector2i.UP, false) == Vector2i.UP, "chase keys are rider-relative at bearing %s; overhead keys stay absolute" % dir)
	field.free()
