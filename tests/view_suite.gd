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
	var wake := Wake.new()
	wake.rng.seed = 15
	wake.start_run()
	var field := Field.new()
	field.setup(wake)
	root.add_child(field)
	field.size = Vector2(800, 380)
	check.call(not field.chase and field.lens == null, "overhead is the default; it does not allocate a 3D world")
	wake.tick(Wake.STEP * 4, Vector2i.ZERO, false, false)
	wake.queue_turn(Vector2i.UP)
	field.set_lens(true)
	var lens := field.lens
	lens.follow(wake, .1, true, field.size)
	check.call(wake.queued == Vector2i.UP and wake.beat == 4 and behind(lens, Vector2i.RIGHT), "enter the chase camera behind the rider without consuming a buffered turn")
	check.call(lens.ribbons.mesh == null and lens.sparks.size() == 2, "coasting in chase shows both rim enemies and no stray wake")
	wake.tick(Wake.STEP*2.5, Vector2i.ZERO, false, false)
	lens.follow(wake, .1, true, field.size)
	check.call(lens.rider.position.is_equal_approx(Chase.world(wake.rider_position())) and behind(lens, Vector2i.UP), "the chase lens follows the moving player and turns with its new bearing")
	check.call(lens.map_ripple == wake.ripple_position() and lens.map_sparks[1] == wake.rim_point(wake.spark_distance(false)), "perspective hazards and north-up radar use the live interpolated positions")
	var live := wake.trail.duplicate()
	var beat := wake.beat
	wake.queue_turn(Vector2i.LEFT)
	field.set_lens(false)
	check.call(lens.render_target_update_mode == SubViewport.UPDATE_DISABLED and wake.trail == live and wake.beat == beat and wake.queued == Vector2i.LEFT and wake.lives == 3, "leaving chase mid-cut stops the offscreen render, not the run")
	wake.toggle_pause()
	field.set_lens(true)
	lens.follow(wake, .1, false, field.size)
	check.call(field.lens == lens and wake.state == "paused" and wake.trail == live, "switch while paused without resuming or allocating a second view")

	check.call(lens.ribbons.mesh != null, "the player's live wake is still visible in chase")
	wake.primary()
	wake.queue_turn(Vector2i.LEFT)
	wake.tick(Wake.STEP * 3, Vector2i.ZERO, false, false)
	wake.queue_turn(Vector2i.DOWN)
	wake.tick(Wake.STEP * 2, Vector2i.ZERO, false, false)
	lens.follow(wake, .1, true, field.size)
	check.call(wake.banks == 1 and lens.ribbons.mesh == null, "banking clears the only wake wall in the chase view")

	var trace := Trace.new()
	trace.start_run()
	field.setup(trace)
	trace.step(trace.world_direction(Vector2i.LEFT, true), true)
	lens.follow(trace, .1, true, field.size)
	check.call(trace.heading == Vector2i.UP and behind(lens, Vector2i.UP), "Free Trace follows its own tracer in the same chase lens")
	for dir: Vector2i in Wake.DIRS:
		trace.heading = dir
		var left := trace.world_direction(Vector2i.LEFT, true)
		var right := trace.world_direction(Vector2i.RIGHT, true)
		check.call(left == Vector2i(dir.y,-dir.x) and right == -left and trace.world_direction(Vector2i.UP, true) == dir and trace.world_direction(Vector2i.UP, false) == Vector2i.UP, "chase keys are rider-relative at bearing %s; overhead keys stay absolute" % dir)
	field.free()
