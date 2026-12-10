extends Control
## Renderer uses the same plate and wireframe artwork as the instant-loading web poster.
const Run = preload("res://game/run.gd")
const PLATE = preload("res://assets/art/field.svg")
const DEMO = preload("res://assets/art/attract.svg")
const RIBBON = preload("res://assets/art/qix.svg")
const AURA = preload("res://assets/art/aura.svg")
const MONO = preload("res://assets/fonts/mono.ttf")
const DESIGN := Vector2(1000, 480)
const GLASS := Rect2(22, 19, 956, 442)
const UNIT := Vector2(956.0 / Run.W, 442.0 / Run.H)
const MINT := Color("63eed7")
const IRIS := Color("b499ff")
const GOLD := Color("ffbc66")

var run: Run
var origin := Vector2.ZERO
var clock := 0.0
var low_motion := false
var fills: Array[Rect2] = []
var inks: Array[int] = []
var hatches := [PackedVector2Array(), PackedVector2Array()]
var edges := [PackedVector2Array(), PackedVector2Array()]

func setup(model: Run) -> void:
	run = model
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	run.territory_changed.connect(_cache_territory)
	clip_contents = true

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
	for y in Run.H:
		var x := 0
		while x < Run.W:
			var ink := int(run.cells[y * Run.W + x])
			if ink == 0:
				x += 1
				continue
			var left := x
			while x < Run.W and run.cells[y * Run.W + x] == ink:
				var at := _pos(Vector2(x, y))
				for side: Vector2i in Run.DIRS:
					var nx := x + side.x
					var ny := y + side.y
					if nx >= 0 and ny >= 0 and nx < Run.W and ny < Run.H and run.cells[ny * Run.W + nx] != 0: continue
					var edge_start := at + Vector2(UNIT.x if side.x > 0 else 0.0, UNIT.y if side.y > 0 else 0.0)
					edges[ink - 1].append(edge_start)
					edges[ink - 1].append(edge_start + Vector2(0, UNIT.y) if side.x else edge_start + Vector2(UNIT.x, 0))
				x += 1
			var rect := Rect2(_pos(Vector2(left, y)), Vector2((x - left) * UNIT.x, UNIT.y))
			fills.append(rect)
			inks.append(ink)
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
	draw_texture_rect(PLATE, Rect2(Vector2.ZERO, DESIGN), false)
	if run.state == "ready":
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
	if run.trail.size() >= 2:
		var points := PackedVector2Array()
		for p in run.trail: points.append(_pos(p))
		var ink := IRIS if run.precision else MINT
		draw_polyline(points, Color(ink, .08), 11, true)
		draw_polyline(points, Color(ink, .3), 5, true)
		draw_polyline(points, ink.lightened(.4), 2, true)
	_ribbon(_pos(run.qix), Vector2(118, 88), sin(run.sector_time * .9) * .23, scale_factor)
	_spark(_pos(run.rim_point(run.sparx_a)))
	_spark(_pos(run.rim_point(run.sparx_b)))
	var p := _pos(run.player)
	var pulse := 1.0 + .12 * sin(clock * 5.0)
	draw_circle(p, 18 * pulse, Color(MINT, .055), true, -1, true)
	if run.invincible > 0: draw_arc(p, 12 + pulse * 2, 0, TAU, 28, Color(MINT, .40), 1, true)
	var diamond := PackedVector2Array([p + Vector2(0, -8), p + Vector2(8, 0), p + Vector2(0, 8), p + Vector2(-8, 0), p + Vector2(0, -8)])
	draw_colored_polygon(diamond.slice(0, 4), Color("163c42"))
	draw_polyline(diamond, MINT, 2, true)
	draw_colored_polygon(PackedVector2Array([p + Vector2.UP * 3.7, p + Vector2.RIGHT * 3.7, p + Vector2.DOWN * 3.7, p + Vector2.LEFT * 3.7]), Color("c1ffef"))
	if run.elapsed < 6.0 and run.trail.is_empty(): _tag(p, false)
	if run.gain_glow > 0.0 and run.last_gain > 0:
		var label_pos := _pos(run.anchor) + Vector2(10, -12 - 18 * (1.25 - run.gain_glow))
		label_pos = label_pos.clamp(Vector2(28, 39), Vector2(900, 445))
		draw_string(MONO, label_pos, "+%d" % run.last_gain, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(MINT, minf(1, run.gain_glow * 2)))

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
