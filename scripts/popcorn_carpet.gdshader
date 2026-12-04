// Popcorn-Teppich: zeichnet dichtes Popcorn auf den Saalboden. Die Maske (eine
// Zelle = 20 cm) sagt, wo noch Popcorn liegt. Am Rand von gefegten Streifen werden
// die Stücke kleiner und lückiger, so entstehen weiche, sichtbare Bahnen.
shader_type spatial;
render_mode depth_draw_opaque, cull_back;

uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 size = vec2(18.0, 22.0);
// Popcorn-Stücke pro Meter.
uniform float density = 8.0;
uniform vec3 light_color : source_color = vec3(1.0, 0.95, 0.78);
uniform vec3 toast_color : source_color = vec3(0.93, 0.74, 0.42);
uniform vec3 base_color : source_color = vec3(0.78, 0.66, 0.45);

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

void fragment() {
	vec2 world = (UV - 0.5) * size;
	float m = texture(mask, UV).r;
	vec2 p = world * density;
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	float best = -1.0;
	vec2 dir = vec2(0.0);
	float tone = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 h = hash2(ip + g);
			vec2 c = g + 0.15 + 0.7 * h - fp;
			// Am Streifenrand schrumpfen die Stücke, jedes bei einem etwas anderen Wert.
			float keep = smoothstep(0.1, 0.75, m + (h.y - 0.5) * 0.35);
			float r = (0.5 + 0.35 * fract(h.x * 7.31)) * keep;
			float d = length(c);
			float v = 1.0 - d / max(r, 0.001);
			if (r > 0.02 && v > best) {
				best = v;
				dir = c / max(d, 0.001);
				tone = fract(h.x * 13.7 + h.y * 3.1);
			}
		}
	}
	float dome = sqrt(clamp(best, 0.0, 1.0));
	bool piece = best > 0.0;
	// Wo noch voll ist, ist der Boden ganz bedeckt (Krümel zwischen den Stücken).
	bool filled = m > 0.62;
	vec3 col = mix(light_color, toast_color, smoothstep(0.55, 1.0, tone) * 0.8);
	if (piece) {
		ALBEDO = col * (0.72 + 0.28 * dome);
		NORMAL_MAP = vec3(-dir.x * (1.0 - dome) * 0.45 + 0.5, dir.y * (1.0 - dome) * 0.45 + 0.5, 1.0);
	} else {
		ALBEDO = base_color * (0.8 + 0.2 * hash2(floor(world * 40.0)).x);
	}
	ROUGHNESS = 0.9;
	ALPHA = (piece || filled) ? 1.0 : 0.0;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
