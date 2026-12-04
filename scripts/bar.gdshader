// Fortschrittsbalken über Maschinen: zeigt immer zur Kamera (Billboard).
// Pro Maschine eigene Werte über Instanz-Uniforms (progress, fill_color).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

instance uniform float progress = 0.0;
instance uniform vec4 fill_color : source_color = vec4(0.38, 0.78, 1.0, 1.0);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = UV;
	vec3 col = vec3(0.04, 0.06, 0.11);
	if (uv.x > 0.025 && uv.x < 0.975 && uv.y > 0.18 && uv.y < 0.82) {
		float x = (uv.x - 0.025) / 0.95;
		col = x <= progress ? fill_color.rgb : vec3(0.2, 0.23, 0.3);
		// leichter Glanz oben
		col += vec3(0.12) * smoothstep(0.5, 0.25, uv.y);
	}
	ALBEDO = col;
}
