extends Control
## Only the static territory mesh is cached; both modes render their live model.
const Lattice = preload("res://game/lattice_run.gd")
const Wake = preload("res://game/wake_run.gd")
const Trace = preload("res://game/run.gd")
const PLATE = preload("res://assets/art/field.svg")
const DEMO = preload("res://assets/art/attract.svg")
const RIBBON = preload("res://assets/art/ripple.svg")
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

var run: Lattice
var origin := Vector2.ZERO
var clock := 0.0
var low_motion := false
var fills: Array[Rect2] = []
var inks: Array[int] = []
var hatches := [PackedVector2Array(), PackedVector2Array()]
var edges := [PackedVector2Array(), PackedVector2Array()]

func setup(model: Lattice) -> void:
	if run != null: run.territory_changed.disconnect(_cache_territory)
	run = model
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	run.territory_changed.connect(_cache_territory)
	clip_contents = true
	_cache_territory()
	queue_redraw()

func _process(delta: float) -> void:
	if run == null: return
	if run.state == "ready" or run.state == "playing": clock += delta
	queue_redraw()

func _pos(v: Vector2) -> Vector2:
	return GLASS.position + v * UNIT

func _cache_territory() -> void:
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
	var scale_factor := Vector2.ONE * minf(size.x / DESIGN.x, size.y / DESIGN.y)
	origin = (size - DESIGN * scale_factor) * .5
	draw_set_transform(origin, 0, scale_factor)
	draw_texture_rect(LOOM if run.is_duel() else PLATE, Rect2(Vector2.ZERO, DESIGN), false)
	if run.state == "ready":
		if run.is_duel():
			_draw_study()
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
	if run is Wake: _draw_duel(run as Wake, scale_factor)
	else: _draw_trace(run as Trace, scale_factor)
	if run.gain_glow > 0.0 and run.last_gain > 0:
		var label_pos := _pos(run.last_bank) + Vector2(10, -12 if low_motion else -12 - 18 * (1.25 - run.gain_glow))
		label_pos = label_pos.clamp(Vector2(28, 39), Vector2(900, 445))
		draw_string(MONO, label_pos, "+%d" % run.last_gain, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(MINT, minf(1, run.gain_glow * 2)))

func _draw_trace(trace: Trace, scale_factor: Vector2) -> void:
	if trace.trail.size() >= 2:
		var points := PackedVector2Array()
		for p in trace.trail: points.append(_pos(p))
		var ink := IRIS if trace.precision else MINT
		draw_polyline(points, Color(ink, .08), 11, true)
		draw_polyline(points, Color(ink, .3), 5, true)
		draw_polyline(points, ink.lightened(.4), 2, true)
	_ribbon(_pos(trace.ripple), Vector2(118, 88), sin(trace.sector_time * .9) * .23, scale_factor)
	_spark(_pos(trace.rim_point(trace.sparks_a)))
	_spark(_pos(trace.rim_point(trace.sparks_b)))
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
	if low_motion:
		draw_texture_rect(RIBBON, art_rect, false)
	else:
		# A changing family of four straight beams, swept through two independently
		# rotating axes. Its silhouette continuously folds rather than spinning a sprite.
		draw_texture_rect(AURA, art_rect, false)
		var phase := clock * .6 if run.state == "ready" else run.sector_time * 1.5
		var count := 30 if run.state == "ready" else 20
		for i in count:
			var t := float(i) / (count - 1)
			var c := Vector2(86 + 146 * t, 138 - 41 * t - 8 * sin(t * TAU)) - Vector2(160, 120)
			c.y += 8 * sin(phase * .8) * (2 * t - 1)
			var a := -1.03 + 2.16 * t + .23 * sin(phase + .4 * t)
			var b := 1.43 - 2.21 * t - .25 * sin(phase * .78 - .5 * t)
			var u := Vector2(47 * cos(a), 58 * sin(a))
			var v := Vector2(40 * cos(b), 38 * sin(b))
			var points := PackedVector2Array([c - u - v, c + u - v, c + u + v, c - u + v, c - u - v])
			var tint := Color("a164ff").lerp(Color("ff5ac7"), minf(1, t * 2))
			if t > .5: tint = Color("ff5ac7").lerp(Color("ff9cd9"), (t - .5) * 2)
			draw_polyline(points, Color(tint, .065), 6.5, true)
			draw_polyline(points, Color(tint, .90), 1.35 if count == 30 else 2.5, true)
	draw_set_transform(origin, 0, scale_factor)

func _tag(p: Vector2, left: bool) -> void:
	var start := p + Vector2(-7 if left else 7, -8 if p.y > 60 else 8)
	var end := start + Vector2(-10 if left else 10, -12 if p.y > 60 else 12)
	var x := clampf(end.x - 27 if left else end.x, 24, 943)
	draw_line(start, end, Color(MINT, .57), 1, true)
	draw_rect(Rect2(x, end.y - 8, 27, 16), Color("153538"))
	draw_rect(Rect2(x, end.y - 8, 27, 16), Color(MINT, .5), false, 1)
	draw_string(MONO, Vector2(x + 6, end.y + 4), "P1", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MINT)

func _spark(p: Vector2) -> void:
	draw_circle(p, 16, Color(GOLD, .05), true, -1, true)
	var points := PackedVector2Array()
	for i in 16:
		var radius := 9.5 if i % 4 == 0 else (6.7 if i % 2 == 0 else 2.7)
		points.append(p + Vector2.from_angle(i * TAU / 16.0) * radius)
	draw_colored_polygon(points, GOLD)
	draw_circle(p, 2.2, Color("fff1bd"), true, -1, true)

func _draw_study() -> void:
	draw_texture_rect(STUDY, Rect2(Vector2.ZERO, DESIGN), false)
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
