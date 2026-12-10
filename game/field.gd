extends Control
## Only the static territory mesh is cached; both modes render their live model.
const Lattice = preload("res://game/lattice_run.gd")
const Game = preload("res://game/patrolled_run.gd")
const Chase = preload("res://game/chase_view.gd")
const Ripple = preload("res://game/ripple_shape.gd")
const Wake = preload("res://game/wake_run.gd")
const Trace = preload("res://game/run.gd")
const PLATE = preload("res://assets/art/field.svg")
const DEMO = preload("res://assets/art/attract.svg")
const AURA = preload("res://assets/art/aura.svg")
const LOOM = preload("res://assets/art/loom-field.svg")
const STUDY = preload("res://assets/art/loom-attract.svg")
const SHUTTLE = preload("res://assets/art/shuttle.svg")
const RIVAL = preload("res://assets/art/rival.svg")
const EMBER := Color("ffac7e")
const MONO = preload("res://assets/fonts/mono.ttf")
const DESIGN := Vector2(1000, 480)
const GLASS := Rect2(22, 19, 956, 442)
const UNIT := Vector2(956.0 / Lattice.W, 442.0 / Lattice.H)
const MINT := Color("63eed7")
const IRIS := Color("b499ff")
const GOLD := Color("ffbc66")

var run: Game
var chase := false
var lens: Chase
var origin := Vector2.ZERO
var clock := 0.0
var low_motion := false
var fills: Array[Rect2] = []
var inks: Array[int] = []
var hatches := [PackedVector2Array(), PackedVector2Array()]
var edges := [PackedVector2Array(), PackedVector2Array()]

func setup(model: Game) -> void:
	if run != null: run.territory_changed.disconnect(_cache_territory)
	run = model
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	run.territory_changed.connect(_cache_territory)
	clip_contents = true
	_cache_territory()
	if lens != null: lens.activate(chase)
	queue_redraw()

func _ready() -> void:
	if chase: set_lens(true)

func set_lens(on: bool) -> void:
	chase = on
	if not is_inside_tree(): return
	if on and lens == null:
		lens = Chase.new()
		add_child(lens)
		lens.cache_ground(run)
	if lens != null: lens.activate(on)
	queue_redraw()

func _process(delta: float) -> void:
	if run == null: return
	if run.state == "ready" or run.state == "playing": clock += delta
	if chase and lens != null:
		lens.follow(run, delta, low_motion, size * get_global_transform_with_canvas().get_scale())
	queue_redraw()

func _pos(v: Vector2) -> Vector2:
	return GLASS.position + v * UNIT

func _cache_territory() -> void:
	if lens != null: lens.cache_ground(run)
	fills.clear()
	inks.clear()
	hatches = [PackedVector2Array(), PackedVector2Array()]
	edges = [PackedVector2Array(), PackedVector2Array()]
	# Cache horizontal spans and boundary geometry only when a loop is closed.
	for y in Lattice.H:
		var x := 0
		while x < Lattice.W:
			var ink := int(run.cells[y * Lattice.W + x])
			if ink == 0:
				x += 1
				continue
			var left := x
			while x < Lattice.W and run.cells[y * Lattice.W + x] == ink:
				var at := _pos(Vector2(x, y))
				for side: Vector2i in Lattice.DIRS:
					var nx := x + side.x
					var ny := y + side.y
					if nx >= 0 and ny >= 0 and nx < Lattice.W and ny < Lattice.H and run.cells[ny * Lattice.W + nx] != 0: continue
					var edge_start := at + Vector2(UNIT.x if side.x > 0 else 0.0, UNIT.y if side.y > 0 else 0.0)
					edges[ink - 1].append(edge_start)
					edges[ink - 1].append(edge_start + Vector2(0, UNIT.y) if side.x else edge_start + Vector2(UNIT.x, 0))
				x += 1
			var rect := Rect2(_pos(Vector2(left, y)), Vector2((x - left) * UNIT.x, UNIT.y))
			fills.append(rect)
			inks.append(ink)
			if run.is_duel():
				for t in [.25, .75]:
					var yy := rect.position.y + UNIT.y * float(t)
					hatches[0].append(Vector2(rect.position.x, yy))
					hatches[0].append(Vector2(rect.end.x, yy))
				for col in range(left, x):
					var xx := GLASS.position.x + (col + .5) * UNIT.x
					var yy := rect.position.y + ((col + y) % 2) * UNIT.y * .35
					hatches[0].append(Vector2(xx, yy))
					hatches[0].append(Vector2(xx, yy + UNIT.y * .64))
				continue
			var k := floorf((rect.position.x - rect.end.y) / 9.0) * 9.0
			while k <= rect.end.x - rect.position.y:
				var a := maxf(rect.position.x, rect.position.y + k)
				var b := minf(rect.end.x, rect.end.y + k)
				if b > a:
					hatches[ink - 1].append(Vector2(a, a - k))
					hatches[ink - 1].append(Vector2(b, b - k))
				k += 9.0

func _draw() -> void:
	if run == null or size.x <= 0 or size.y <= 0: return
	if chase and lens != null:
		draw_texture_rect(lens.get_texture(), Rect2(Vector2.ZERO, size), false)
		_chase_overlay()
		return
	var scale_factor := Vector2.ONE * minf(size.x / DESIGN.x, size.y / DESIGN.y)
	origin = (size - DESIGN * scale_factor) * .5
	draw_set_transform(origin, 0, scale_factor)
	draw_texture_rect(LOOM if run.is_duel() else PLATE, Rect2(Vector2.ZERO, DESIGN), false)
	if run.state == "ready":
		if run.is_duel():
			_draw_study(scale_factor)
			return
		draw_texture_rect(DEMO, Rect2(Vector2.ZERO, DESIGN), false)
		var phase := 0.0 if low_motion else clock * .36
		var center := Vector2(520 + sin(phase) * 8, 225 + sin(phase * .82) * 6)
		_ribbon(center, Vector2(356, 267), -.16 + sin(phase * .6) * .06, scale_factor)
		_tag(Vector2(237, 307), true)
		draw_string(MONO, Vector2(40, 46), "SECTOR_01", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("77849c"))
		return
	for i in fills.size():
		draw_rect(fills[i], Color("10363d") if inks[i] == 1 else Color("302440"))
	for n in 2:
		var col := MINT if n == 0 else IRIS
		if hatches[n].size(): draw_multiline(hatches[n], Color(col, .28), .9, true)
		if edges[n].size(): draw_multiline(edges[n], Color(col, .94), 1.55, true)
	_draw_hazards(scale_factor)
	if run is Wake: _draw_duel(run as Wake, scale_factor)
	else: _draw_trace(run as Trace)
	if run.gain_glow > 0.0 and run.last_gain > 0:
		var label_pos := _pos(run.last_bank) + Vector2(10, -12 if low_motion else -12 - 18 * (1.25 - run.gain_glow))
		label_pos = label_pos.clamp(Vector2(28, 39), Vector2(900, 445))
		draw_string(MONO, label_pos, "+%d" % run.last_gain, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(MINT, minf(1, run.gain_glow * 2)))

func _draw_trace(trace: Trace) -> void:
	if trace.trail.size() >= 2:
		var points := PackedVector2Array()
		for p in trace.trail: points.append(_pos(p))
		var ink := IRIS if trace.precision else MINT
		draw_polyline(points, Color(ink, .08), 11, true)
		draw_polyline(points, Color(ink, .3), 5, true)
		draw_polyline(points, ink.lightened(.4), 2, true)
	var p := _pos(trace.player)
	var pulse := 1.0 + .12 * sin(clock * 5.0)
	draw_circle(p, 18 * pulse, Color(MINT, .055), true, -1, true)
	if trace.invincible > 0: draw_arc(p, 12 + pulse * 2, 0, TAU, 28, Color(MINT, .40), 1, true)
	var diamond := PackedVector2Array([p + Vector2(0, -8), p + Vector2(8, 0), p + Vector2(0, 8), p + Vector2(-8, 0), p + Vector2(0, -8)])
	draw_colored_polygon(diamond.slice(0, 4), Color("163c42"))
	draw_polyline(diamond, MINT, 2, true)
	draw_colored_polygon(PackedVector2Array([p + Vector2.UP * 3.7, p + Vector2.RIGHT * 3.7, p + Vector2.DOWN * 3.7, p + Vector2.LEFT * 3.7]), Color("c1ffef"))
	if trace.elapsed < 6.0 and trace.trail.is_empty(): _tag(p, false)

func _ribbon(center: Vector2, extent: Vector2, angle: float, scale_factor: Vector2) -> void:
	var local_scale := scale_factor * extent / Vector2(320, 240)
	draw_set_transform(origin + center * scale_factor, angle, local_scale)
	var art_rect := Rect2(-160, -120, 320, 240)
	draw_texture_rect(AURA, art_rect, false)
	var phase := .7 if low_motion else (clock*.61 if run.state == "ready" else run.sector_time)
	var prev := PackedVector2Array()
	for i in Ripple.RIBS:
		var t := float(i)/(Ripple.RIBS-1)
		var ring := PackedVector2Array()
		for v in Ripple.rib(t, phase): ring.append(Vector2(v.x*35 + v.y*4, v.z*40 - v.y*30))
		ring.append(ring[0])
		var tint := Ripple.tint(t)
		draw_polyline(ring,Color(tint,.105),7.5,true)
		draw_polyline(ring,tint,2.3,true)
		if not prev.is_empty():
			for j in 4: draw_line(prev[j],ring[j],tint.lightened(.23),1.25,true)
		if i % 5 == 1: draw_circle(ring[1],2.3,Color("ffedff"),true,-1,true)
		prev = ring
	draw_set_transform(origin, 0, scale_factor)

func _tag(p: Vector2, left: bool) -> void:
	var start := p + Vector2(-7 if left else 7, -8 if p.y > 60 else 8)
	var end := start + Vector2(-10 if left else 10, -12 if p.y > 60 else 12)
	var x := clampf(end.x - 27 if left else end.x, 24, 943)
	draw_line(start, end, Color(MINT, .57), 1, true)
	draw_rect(Rect2(x, end.y - 8, 27, 16), Color("153538"))
	draw_rect(Rect2(x, end.y - 8, 27, 16), Color(MINT, .5), false, 1)
	draw_string(MONO, Vector2(x + 6, end.y + 4), "P1", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MINT)

func _draw_hazards(scale_factor: Vector2) -> void:
	var center := _pos(run.ripple_position())
	var extent := Vector2(98,76) * run.ripple_scale
	_ribbon(center,extent,0.0 if low_motion else .14*sin(run.sector_time*.71),scale_factor)
	for i in 2: _rim_spark(run.spark_distance(i==0), i==0)

func _rim_spark(distance: float, clockwise: bool) -> void:
	var p := _pos(run.rim_point(distance))
	var sign_dir := 1.0 if clockwise else -1.0
	for n in range(1,5):
		var tail := _pos(run.rim_point(distance-n*.55*sign_dir))
		draw_circle(tail,3.0-n*.32,Color(GOLD,.57-n*.085),true,-1,true)
	draw_circle(p,15,Color(GOLD,.11),true,-1,true)
	var pts := PackedVector2Array()
	for j in 8:
		var angle := j*PI/4.0 + (0. if low_motion else clock*1.8*sign_dir)
		pts.append(p+Vector2.from_angle(angle)*(10.0 if j%2==0 else 4.0))
	draw_colored_polygon(pts,Color("ffba58"))
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*4,p+Vector2.RIGHT*4,p+Vector2.DOWN*4,p+Vector2.LEFT*4]),Color("fff4ca"))

func _draw_study(scale_factor: Vector2) -> void:
	draw_texture_rect(STUDY, Rect2(Vector2.ZERO, DESIGN), false)
	var phase := 0. if low_motion else clock
	var ripple_at := Vector2(230+16*sin(phase*.49),142+9*cos(phase*.6))
	_ribbon(ripple_at, Vector2(175,112),-.15, scale_factor)
	draw_line(ripple_at+Vector2(46,-14),Vector2(307,101),Color("91799f"),1,true)
	draw_string(MONO,Vector2(312,102),"03  RIPPLE",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("f6b9e6"))
	_rim_spark(75+phase*3.7,true)
	_rim_spark(232-phase*3.4,false)
	draw_string(MONO, Vector2(40, 46), "PLATE 01   /   ELECTRIC LOOM", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("87a19e"))
	draw_string(MONO, Vector2(673, 99), "01  SHUTTLE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MINT)
	draw_string(MONO, Vector2(433, 309), "WARP FILAMENT", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("93b7ba"))
	draw_string(MONO, Vector2(603, 398), "02  RIVAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, EMBER)
	draw_string(MONO, Vector2(822, 442), "FIG. A  /  STANDBY", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("87969e"))
	if not low_motion:
		var f := fmod(clock * .44, 1.0)
		var p := Vector2(lerpf(129, 254, f), 312)
		draw_line(p - Vector2(10, 0), p, Color(MINT, sin(f * PI) * .75), 2, true)
		draw_circle(p, 3.0, Color(MINT, sin(f * PI) * .45), true, -1, true)

func _draw_duel(duel: Wake, scale_factor: Vector2) -> void:
	var head := _pos(duel.visual_position(duel.previous_player, duel.player))
	var opponent := _pos(duel.visual_position(duel.previous_rival, duel.rival))
	for strand in duel.rival_wake:
		var a := _pos(strand.a)
		var b := _pos(strand.b)
		if strand.b == duel.rival and strand.a == duel.previous_rival: b = opponent
		var life := clampf(float(strand.expiry - duel.beat) / Wake.WAKE_TICKS, 0, 1)
		var col := Color(EMBER, .42 + .58 * life)
		var side := (b - a).normalized().orthogonal() * 2.0
		if life < .4:
			# Gaps signal imminent expiry even without colour vision.
			draw_line(a + side, a.lerp(b, .65) + side, col, 1.8, true)
			draw_line(a.lerp(b, .35) - side, b - side, col, 1.4, true)
		else:
			draw_line(a, b, Color(EMBER, .12), 8, true)
			draw_line(a + side, b + side, col, 1.75, true)
			draw_line(a - side, b - side, col, 1.15, true)
	if duel.trail.size() > 1:
		var path := PackedVector2Array()
		for i in range(duel.trail.size() - 1): path.append(_pos(duel.trail[i]))
		path.append(head)
		draw_polyline(path, Color(MINT, .08), 12, true)
		draw_polyline(path, Color(MINT, .32), 5, true)
		draw_polyline(path, Color("baffdf"), 2, true)
		var latch := _pos(duel.anchor)
		draw_circle(latch, 5, Color("194847"), true, -1, true)
		draw_arc(latch, 6, 0, TAU, 24, MINT, 1.3, true)
	_draw_rider(SHUTTLE, head, duel.heading, MINT, scale_factor)
	_draw_rider(RIVAL, opponent, duel.rival_heading, EMBER, scale_factor)
	if duel.beat < duel.stalled_until:
		draw_arc(opponent, 20, .3, 2.65, 24, EMBER, 1.6, true)
		draw_arc(opponent, 20, 3.45, 5.8, 24, EMBER, 1.6, true)
		draw_string(MONO, (opponent + Vector2(19, -14)).clamp(Vector2(25, 42), Vector2(916, 448)), "STALL", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, EMBER)
	if duel.banks == 0 and duel.elapsed < 7 and duel.trail.is_empty(): _tag(head, false)

func _draw_rider(sprite: Texture2D, at: Vector2, facing: Vector2i, color: Color, scale_factor: Vector2) -> void:
	draw_circle(at, 16.0, Color(color, .065), true, -1, true)
	draw_set_transform(origin + at * scale_factor, Vector2(facing).angle(), scale_factor)
	draw_texture_rect(sprite, Rect2(-16, -7.5, 32, 15), false)
	draw_set_transform(origin, 0, scale_factor)

func _map_point(v: Vector2, r: Rect2) -> Vector2:
	return r.position + v * r.size / Vector2(Lattice.W,Lattice.H)

func _chase_overlay() -> void:
	# North-up tactical plot; nothing behind the chase camera is unknowable.
	var density := clampf(DisplayServer.screen_get_scale(), 1, 2) if OS.has_feature("web") else 1.0
	var logical := size / density
	var compact := logical.x < 580
	var k := clampf(minf(logical.x/860., logical.y/390.), .75, 1.75)
	if compact: k = clampf(logical.x / 420., .68, 1.)
	k *= density
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE*k)
	var canvas := size/k
	var map_size := Vector2(108, 49.5) if compact else Vector2(155, 71)
	var card_size := map_size + Vector2(16, 29)
	var card := Rect2(Vector2(canvas.x - card_size.x - 12, 12), card_size)
	var map := Rect2(card.position + Vector2(8, 21), map_size)
	draw_rect(card,Color("0b131ced"))
	draw_rect(card,Color("526674"),false,1)
	draw_string(MONO,card.position+Vector2(8,14),"MAP  /  N UP" if compact else "TACTICAL  /  N UP",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("c5d8dc"))
	draw_rect(map,Color("182632"))
	for i in fills.size():
		var span := fills[i]
		var start := _map_point((span.position-GLASS.position)/UNIT,map)
		draw_rect(Rect2(start,span.size/GLASS.size*map.size),Color("29675f") if inks[i]==1 else Color("665381"))
	draw_rect(map,Color("749b9d"),false,1)
	var line := PackedVector2Array()
	if run.state == "ready":
		for pt in Chase.PREVIEW_TRAIL: line.append(_map_point(pt,map))
	else:
		for pt in run.trail: line.append(_map_point(pt,map))
	if line.size()>1: draw_polyline(line,MINT,1.3,true)
	if run is Wake:
		var duel := run as Wake
		if run.state == "ready":
			for i in range(1,Chase.PREVIEW_RIVAL.size()): draw_line(_map_point(Chase.PREVIEW_RIVAL[i-1],map),_map_point(Chase.PREVIEW_RIVAL[i],map),EMBER,1,true)
		else:
			for s in duel.rival_wake: draw_line(_map_point(s.a,map),_map_point(s.b,map),Color(EMBER,.65),1,true)
		draw_rect(Rect2(_map_point(lens.map_rival,map)-Vector2(2,2),Vector2(4,4)),EMBER)
	for spark in lens.map_sparks: draw_circle(_map_point(spark,map),2.5,GOLD,true,-1,true)
	var knot := _map_point(lens.map_ripple,map)
	draw_colored_polygon(PackedVector2Array([knot+Vector2.UP*3.7,knot+Vector2.RIGHT*3.7,knot+Vector2.DOWN*3.7,knot+Vector2.LEFT*3.7]),Color("ff84da"))
	var p := _map_point(lens.map_player,map)
	var f := lens.facing
	draw_colored_polygon(PackedVector2Array([p+f*5,p-f*3+f.orthogonal()*3,p-f*3-f.orthogonal()*3]),Color("ceffeb"))
	draw_rect(Rect2(12,12,106 if compact else 150,42),Color("0c141fe0"))
	draw_rect(Rect2(12,12,3,42),MINT)
	draw_string(MONO,Vector2(24,28),"CAM 02 / CHASE" if compact else "LENS 02   /   CHASE",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("b9f9e4"))
	var bearing := ["EAST","SOUTH","WEST","NORTH"][posmod(roundi(f.angle()/(PI*.5)),4)] as String
	draw_string(MONO,Vector2(24,44),"STANDBY FEED" if run.state=="ready" else ("HDG  " if compact else "HEADING   ") + bearing,HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("c9d4dd"))
