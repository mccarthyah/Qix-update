shader_type spatial;
render_mode unshaded, cull_disabled;

// Red = 0 (open), 127/255 (bank) or 254/255 (precision bank).
uniform sampler2D ownership : filter_nearest, repeat_disable;
uniform vec2 field_size = vec2(1.0);
uniform vec2 shuttle_at;
uniform vec2 ripple_at;
uniform vec2 ripple_radii;
uniform vec2 spark_a;
uniform vec2 spark_b;
varying vec2 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float grid(vec2 coord, float width) {
	vec2 aa = max(fwidth(coord), vec2(.0001));
	vec2 dist = abs(fract(coord + .5) - .5) / aa;
	vec2 line = 1.0 - smoothstep(vec2(width), vec2(width + 1.0), dist);
	line *= 1.0 - smoothstep(vec2(.28), vec2(.9), aa);
	return max(line.x, line.y);
}

float ink(vec2 cell) {
	return texture(ownership, (cell + .5) / field_size).r;
}

float exposed_edge(vec2 neighbor, float distance_to_edge, float aa) {
	return float(ink(neighbor) < .2) * (1.0 - smoothstep(.025, .05 + aa, distance_to_edge));
}

void fragment() {
	vec2 cell = floor(p);
	float owned = ink(cell);
	vec3 c = mix(vec3(.045, .064, .098), vec3(.09, .12, .16), .5 + .5 * sin(p.x * .057 + p.y * .093));
	c += vec3(.045, .09, .105) * grid(p, .30) + vec3(.063, .12, .135) * grid(p / 4.0, .55);
	vec2 mark = abs(fract((p + 4.0) / 8.0) - .5) * 8.0;
	c += vec3(.12, .20, .21) * float((mark.x < .19 && mark.y < .034) || (mark.y < .19 && mark.x < .034));
	if (owned > .2) {
		vec3 thread = owned > .72 ? vec3(.67, .50, 1.0) : vec3(.30, .93, .77);
		float warp = sin(6.283 * p.x * 2.0) * cos(6.283 * p.y * 2.0);
		warp *= 1.0 - smoothstep(.08, .32, length(fwidth(p)));
		c = thread * (.14 + .06 * warp + .18 * grid(p * 2.0, .52));
		vec2 f = fract(p);
		vec2 aa = max(fwidth(p), vec2(.012));
		float left = exposed_edge(cell - vec2(1, 0), f.x, aa.x);
		float right = exposed_edge(cell + vec2(1, 0), 1.0 - f.x, aa.x);
		float far_edge = exposed_edge(cell - vec2(0, 1), f.y, aa.y);
		float near_edge = exposed_edge(cell + vec2(0, 1), 1.0 - f.y, aa.y);
		c = mix(c, thread, max(max(left, right), max(far_edge, near_edge)));
	}
	// Show the footprint of the floating hazard, not just its elevated tip.
	float r = length((p - ripple_at) / max(ripple_radii, vec2(.01)));
	float footprint = 1.0 - smoothstep(.014, .07 + fwidth(r), abs(r - 1.0));
	c += vec3(.30, .045, .23) * (exp(-2.9 * r * r) + .24 * footprint);
	float rim = min(distance(p, spark_a), distance(p, spark_b));
	c += vec3(.49, .29, .07) * exp(-1.4 * rim * rim);
	c += vec3(.015, .15, .12) * exp(-.72 * dot(p - shuttle_at, p - shuttle_at));
	ALBEDO = c;
}
