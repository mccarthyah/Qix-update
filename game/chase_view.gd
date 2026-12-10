extends SubViewport
## An optical view onto the SAME lattice. No physics bodies, game timers or
## input here. One unit in X/Z is one edge in the simulation.
const Game = preload("res://game/patrolled_run.gd")
const Wake = preload("res://game/wake_run.gd")
const MeshPen = preload("res://game/loom_mesh.gd")
const Ripple = preload("res://game/ripple_shape.gd")
const FLOOR = preload("res://game/loom_floor.gdshader")
const SKY = preload("res://game/loom_sky.gdshader")
const WAKE_INK := Color("7dfad6")
const RIVAL_INK := Color("ff965d")
const PRECISION_INK := Color("bd9dff")
const PREVIEW_TRAIL := [Vector2(31,44),Vector2(31,40),Vector2(44,40),Vector2(44,33)]
const PREVIEW_RIVAL := [Vector2(72,6),Vector2(72,17),Vector2(61,17),Vector2(61,22),Vector2(51,22)]

var stage := Node3D.new()
var camera := Camera3D.new()
var solid := StandardMaterial3D.new()
var glass: StandardMaterial3D
var floor_mat := ShaderMaterial.new()
var ownership: ImageTexture
var rider: MeshInstance3D
var opponent: MeshInstance3D
var knot := MultiMeshInstance3D.new()
var afterglow := MultiMeshInstance3D.new()
var sparks: Array[MeshInstance3D] = []
var ribbons: MeshInstance3D
var subject := Vector2.ZERO
var facing := Vector2.UP
var target_yaw := 0.0
var aim_yaw := 0.0
var state_before := ""
var elapsed_before := 0.0
var clock := 0.0
var model_stamp := -1.0
var last_rib_phase := -INF
var map_player := Vector2.ZERO
var map_rival := Vector2.ZERO
var map_ripple := Vector2.ZERO
var map_sparks := PackedVector2Array([Vector2.ZERO,Vector2.ZERO])

func _ready() -> void:
	own_world_3d = true
	handle_input_locally = false
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(stage)
	solid.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	solid.vertex_color_use_as_albedo = true
	solid.vertex_color_is_srgb = true
	solid.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass = solid.duplicate()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var skymat := ShaderMaterial.new()
	skymat.shader = SKY
	env.sky = Sky.new()
	env.sky.sky_material = skymat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_density = .006
	env.fog_light_color = Color("66768c")
	env.fog_sky_affect = 0.0
	var background := WorldEnvironment.new()
	background.environment = env
	stage.add_child(background)
	var board := PlaneMesh.new()
	board.size = Vector2(Game.W, Game.H)
	floor_mat.shader = FLOOR
	floor_mat.set_shader_parameter("field_size", board.size)
	var plane := _piece(board, floor_mat)
	plane.position = Vector3(Game.W*.5, 0, Game.H*.5)
	_fixtures()
	rider = _piece(MeshPen.new().shuttle(false), solid)
	opponent = _piece(MeshPen.new().shuttle(true), solid)
	var crown := MeshPen.new().patrol()
	for i in 2: sparks.append(_piece(crown, solid))
	_instances(afterglow, crown, 8)
	for i in 8: afterglow.multimesh.set_instance_color(i, Color.WHITE.darkened(.14 * (i % 4)))
	# One static rod mesh, instanced along the animated cross-sections. No
	# topology rebuild or new GPU mesh for each pulse of the field enemy.
	var wire := MeshPen.new()
	wire.rod(Vector3.DOWN * .5, Vector3.UP * .5, 1, Color.WHITE)
	_instances(knot, wire.finish(), (2 * Ripple.RIBS - 1) * 4)
	knot.custom_aabb = AABB(Vector3(-4.5,-2.6,-2.6),Vector3(9,5.2,5.2))
	ribbons = _piece(null, glass)
	camera.near = .15
	camera.far = 240
	camera.fov = 59
	stage.add_child(camera)
	camera.current = true

func _instances(batch: MultiMeshInstance3D, mesh: Mesh, count: int) -> void:
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.use_colors = true
	batch.multimesh.mesh = mesh
	batch.multimesh.instance_count = count
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.material_override = solid
	stage.add_child(batch)

func _piece(mesh: Mesh, material: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(piece)
	return piece

static func world(p: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(p.x,height,p.y)

func _fixtures() -> void:
	var pen := MeshPen.new()
	var width := float(Game.W)
	var depth := float(Game.H)
	# Bevelled outer table; the edge itself is low enough to ride along and
	# never screens the player from the follow camera, even at a corner.
	pen.box(Vector3(width*.5,-.74,depth*.5),Vector3(width+.52,1.42,depth+.52),Color("283749"))
	for z: float in [0.0,depth]:
		pen.box(Vector3(width*.5,.025,z),Vector3(width+.12,.08,.16),Color("99efce"))
		for x in range(0, Game.W+1, 2):
			var size_z := .65 if x%8==0 else .26
			var dz := 1.0 if z==0 else -1.0
			pen.box(Vector3(x,.012,z+dz*(size_z*.5+.16)),Vector3(.055,.022,size_z),Color("93c6ba"))
	for x: float in [0.0,width]:
		pen.box(Vector3(x,.025,depth*.5),Vector3(.16,.08,depth),Color("99efce"))
		for z in range(0, Game.H+1, 2):
			var size_x := .65 if z%8==0 else .26
			var dx := 1.0 if x==0 else -1.0
			pen.box(Vector3(x+dx*(size_x*.5+.16),.012,z),Vector3(size_x,.022,.055),Color("93c6ba"))
	# A service deck under the suspended field gives coasting on a rim a
	# sense of speed even on the OUTSIDE of a corner. Supports stay below
	# the play surface, so the camera never drives through scenery.
	pen.box(Vector3(width*.5,-6.2,depth*.5),Vector3(width+110,1,depth+110),Color("1a1e31"))
	for x in range(-44, Game.W + 45, 8):
		pen.box(Vector3(x,-5.64,depth*.5),Vector3(.09,.04,depth+90),Color("354052"))
	for z in range(-44, Game.H + 45, 8):
		pen.box(Vector3(width*.5,-5.64,z),Vector3(width+90,.04,.09),Color("354052"))
	# Out beyond the arena: paired warp towers, suspended wire spans, lit
	# bobbin collars and low machine blocks. All geometry is authored here.
	for side in 4:
		var widthwise := side % 2 == 0
		var length := width if widthwise else depth
		var normal: Vector2 = [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT][side]
		var along := Vector2.RIGHT if widthwise else Vector2.DOWN
		var start := Vector2(width if side==1 else 0., depth if side==2 else 0.) + normal * 13.
		var last := Vector3.ZERO
		var rail_start := start - normal * 13.
		for n in range(ceili(length / 4.)):
			var lug := rail_start + along * (n*4. + 1.0)
			var eye := world(lug + normal*.61,-.48)
			pen.rod(eye,world(lug + normal*1.4,-3.6),.19,Color("486170"))
			pen.rod(eye-world(along*.38),eye+world(along*.38),.075,Color("77c6a7") if n%4==0 else Color("6d8791"))
		for n in range(ceili(length/11.0)+3):
			var foot := start + along * (11.0*n-10.0)
			var h := 4.2 + 2.4*sin(n*2.5+side) + (4.0 if n%4==0 else 0.0)
			var v := world(foot,h)
			pen.box(world(foot,h*.5-2.),Vector3(1.25,h+4,1.25),Color("324050"))
			pen.box(v,Vector3(2.3,.33,2.3),Color("718790"))
			pen.box(v+Vector3.UP*.24,Vector3(1.5,.14,1.5),Color("e7ad85") if n%3==0 else Color("77cbbb"))
			var face := v - world(normal*.65)
			pen.rod(face-Vector3.UP*3.6,face-Vector3.UP*.35,.06,Color("8eafb2"))
			pen.box(world(foot,-3.4),Vector3(2.4,4.5,2.4),Color("48536a"))
			if n>0:
				var mid := last.lerp(v,.5)-Vector3.UP*1.35
				for drop: float in [0.,.48]:
					var d := Vector3.UP*drop
					pen.rod(last-d,mid-d,.046,Color("637688"))
					pen.rod(mid-d,v-d,.046,Color("637688"))
			last = v
			var block := foot + normal * (13.+5.*sin(n+side)) + along * 3.5
			pen.box(world(block,h*.6-3.),Vector3(6,h*1.2+5,7),Color("30374b"))
			pen.box(world(block,h*1.2-.35),Vector3(5,.15,6),Color("72617d"))
			for k in 3:
				var face_at := block - normal * (3.55 if widthwise else 3.05)
				var slit := world(face_at, h*.8 - k*.5)
				pen.rod(slit-world(along*2.2),slit+world(along*2.2),.044,Color("ac8a8a"))
				pen.box(world(block+along*(k-1)*1.25+normal*-.5,h*1.2+.9), Vector3(.45,2.4,.52),Color("475066"))
	_piece(pen.finish(), solid)

func cache_ground(run: Game) -> void:
	var bytes := PackedByteArray()
	bytes.resize(Game.W * Game.H)
	for i in bytes.size(): bytes[i] = int(run.cells[i])*127
	var image := Image.create_from_data(Game.W, Game.H, false, Image.FORMAT_L8, bytes)
	if ownership == null:
		ownership = ImageTexture.create_from_image(image)
		floor_mat.set_shader_parameter("ownership", ownership)
	else: ownership.update(image)
	model_stamp = -1

func activate(on: bool) -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	state_before = ""
	model_stamp = -1

func _filament(pen: MeshPen, a: Vector2, b: Vector2, ink: Color, height: float) -> void:
	if a.distance_squared_to(b) < .00001: return
	var lo := world(a,.035)
	var end := world(b,.035)
	var h := Vector3.UP * height
	# Clear ribbon, two distinct selvedges. The strands are deliberately
	# narrow across the ground: it is the grid line that is dangerous.
	pen.quad(lo,end,end+h,lo+h,Color(ink,.29))
	pen.rod(lo+h,end+h,.033,Color(ink.lightened(.26),.97))
	pen.rod(lo,end,.027,Color(ink,.8))

func _player_wall(pen: MeshPen, trail: Array, head: Vector2, ink: Color) -> void:
	if trail.size()<2: return
	# Collapse long straight stretches for rendering only.
	var a := Vector2(trail[0])
	for i in range(1, trail.size()-1):
		var p := Vector2(trail[i])
		if Vector2(trail[i+1]-trail[i]) != Vector2(trail[i]-trail[i-1]):
			_filament(pen,a,p,ink,.79)
			a=p
	_filament(pen,a,head,ink,.79)

func _walls(run: Game, standby: bool) -> void:
	var pen := MeshPen.new()
	if standby:
		_player_wall(pen,PREVIEW_TRAIL,map_player,WAKE_INK)
		if run.is_duel():
			for i in range(1, PREVIEW_RIVAL.size()):
				_filament(pen, PREVIEW_RIVAL[i-1],PREVIEW_RIVAL[i],RIVAL_INK,.58)
	else:
		_player_wall(pen,run.trail,map_player,PRECISION_INK if run.precision else WAKE_INK)
		if run is Wake:
			var duel := run as Wake
			for s in duel.rival_wake:
				var a := Vector2(s.a)
				var b := map_rival if s.b==duel.rival and s.a==duel.previous_rival else Vector2(s.b)
				var life := float(s.expiry-duel.beat)/Wake.WAKE_TICKS
				if life<.4: b = a.lerp(b,.57) # gaps, not just desaturation
				_filament(pen,a,b,RIVAL_INK,.32+life*.38)
	ribbons.mesh = pen.finish() if not pen.points.is_empty() else null

func _link(slot: int, a: Vector3, b: Vector3, radius: float, ink: Color) -> void:
	var axis := b - a
	var up := axis.normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < .95 else Vector3.RIGHT).normalized()
	var frame := Basis(side * radius, axis, side.cross(up) * radius)
	knot.multimesh.set_instance_transform(slot, Transform3D(frame, (a+b)*.5))
	if last_rib_phase == -INF: knot.multimesh.set_instance_color(slot, ink)

func _flex_ripple(phase: float) -> void:
	var prev := PackedVector3Array()
	var slot := 0
	for i in Ripple.RIBS:
		var t := float(i) / (Ripple.RIBS-1)
		var ring := Ripple.rib(t, phase)
		var ink := Ripple.tint(t)
		for j in 4:
			_link(slot, ring[j], ring[(j+1)%4], .042, ink)
			slot += 1
			if i > 0:
				_link(slot, prev[j], ring[j], .032, ink.lightened(.18))
				slot += 1
		prev = ring

func follow(run: Game, delta: float, reduced: bool, pixels: Vector2) -> void:
	var ratio := minf(1.,minf(1280./maxf(pixels.x,1),800./maxf(pixels.y,1)))
	var target_size := Vector2i((pixels*ratio).round()).max(Vector2i(2,2))
	if size!=target_size: size = target_size
	var standby := run.state=="ready"
	var moving := run.state=="playing" or standby
	var reset := state_before=="" or state_before!=run.state or run.elapsed<elapsed_before
	state_before=run.state
	elapsed_before=run.elapsed
	if moving and not reduced: clock += delta
	map_player = PREVIEW_TRAIL.back() if standby else run.rider_position()
	facing = Vector2.UP if standby else Vector2(run.heading)
	# Suppress any fly-through on replay, life loss or changing ruleset/lens.
	var snap := reset or reduced or subject.distance_squared_to(map_player)>25.
	subject = map_player if snap or run.is_duel() else subject.lerp(map_player,1.-exp(-34.*delta))
	map_ripple = Vector2(36,15)+Vector2(sin(clock*.47)*1.4,cos(clock*.36)*.7) if standby else run.ripple_position()
	var orient := atan2(-facing.x,-facing.y)
	target_yaw = orient if snap else lerp_angle(target_yaw,orient,1.-exp(-24.*delta))
	aim_yaw = orient if snap else lerp_angle(aim_yaw,orient,1.-exp(-12.*delta))
	rider.position = world(subject)
	rider.rotation.y = target_yaw
	rider.rotation.z = 0. if snap else clampf(angle_difference(aim_yaw, orient) * .19, -.21, .21)
	var forward := Vector3(-sin(aim_yaw),0,-cos(aim_yaw))
	camera.position = rider.position - forward*5.7 + Vector3.UP*2.9
	camera.look_at(rider.position+forward*4.4+Vector3.UP*.37,Vector3.UP)
	if run is Wake:
		var duel := run as Wake
		opponent.visible=true
		map_rival=PREVIEW_RIVAL.back() if standby else duel.visual_position(duel.previous_rival,duel.rival)
		opponent.position=world(map_rival)
		opponent.rotation.y=PI*.5 if standby else atan2(-duel.rival_heading.x,-duel.rival_heading.y)
	else: opponent.visible=false
	for i in 2:
		var d := (Game.W*.85 if i==0 else Game.W+Game.H+14.) if standby else run.spark_distance(i==0)
		if standby: d += clock*(3. if i==0 else -3.)
		map_sparks[i]=run.rim_point(d)
		sparks[i].position=world(map_sparks[i])
		sparks[i].rotation.y = clock*1.9 + i*PI
		for j in 4:
			var breadcrumb := run.rim_point(d - (j+1)*.58 * (1 if i==0 else -1))
			var frame := Basis.IDENTITY.scaled(Vector3.ONE * (.34-j*.065))
			afterglow.multimesh.set_instance_transform(i*4+j, Transform3D(frame,world(breadcrumb,.08)))
	knot.position=world(map_ripple,1.55*run.ripple_scale)
	knot.scale=Vector3.ONE*run.ripple_scale
	knot.rotation.y=.22*sin(clock*.68)
	var phase := 0.7 if reduced else floorf(clock*20.)/20.
	if phase!=last_rib_phase:
		_flex_ripple(phase)
		last_rib_phase=phase
	# Bounded upload cadence, independent of simulation ticks. Standby and
	# frozen states need no per-frame trail mesh rebuild.
	var stamp := -2.0 if standby else floorf(run.elapsed*40.)
	if stamp!=model_stamp or reset:
		_walls(run,standby)
		model_stamp=stamp
	floor_mat.set_shader_parameter("shuttle_at",subject)
	floor_mat.set_shader_parameter("ripple_at",map_ripple)
	floor_mat.set_shader_parameter("ripple_radii", Game.RIPPLE_RADII * run.ripple_scale)
	floor_mat.set_shader_parameter("spark_a", map_sparks[0])
	floor_mat.set_shader_parameter("spark_b", map_sparks[1])
