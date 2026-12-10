extends RefCounted
## Cross-sections of a twisting, luminous filament. Both lenses look at this
## same original shape; the collision ellipse belongs to the simulation.
const RIBS := 21

static func rib(t: float, phase: float) -> PackedVector3Array:
	var u := t * 2.0 - 1.0
	var spine := Vector3(3.55 * u, .24 * sin(phase + t * TAU), .47 * sin(t * TAU - phase * .67))
	var width := .18 + 1.12 * sin(PI * t) ** .7
	var twist := t * 3.7 + phase * .56 + .52 * sin(phase * 1.1 + 3.1 * t)
	var ring := PackedVector3Array()
	for j in 4:
		var a := twist + j * TAU / 4.0
		ring.append(spine + width * Vector3(.39 * cos(a + t), 1.03 * sin(a), 1.17 * cos(a)))
	return ring

static func tint(t: float) -> Color:
	if t < .52: return Color("8b83ff").lerp(Color("ff62d4"), t / .52)
	return Color("ff62d4").lerp(Color("ffd7f3"), (t - .52) / .48)
