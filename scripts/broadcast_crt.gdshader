shader_type canvas_item;
render_mode unshaded;

uniform vec4 case_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 phosphor_color : source_color = vec4(1.0);
uniform bool tracking_enabled = true;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Bend the scanlines across the glass while leaving the underlying picture readable.
	float lines = min(144.0, 0.26 / fwidth(UV.y));
	float row = 0.5 + p.y * (0.5 + 0.015 * p.x * p.x);
	float scanline = pow(0.5 + 0.5 * cos(TAU * row * lines), 2.0);
	float shade = 0.32 * scanline + 0.08 * dot(p * p, p * p);
	float tracking_glow = 0.0;
	if (tracking_enabled) {
		float tracking = row - (fract(TIME * 0.23) * 1.24 - 0.12);
		shade += 0.11 * (1.0 - smoothstep(0.0, 0.06, abs(tracking)));
		tracking_glow = 0.03 * (1.0 - smoothstep(0.0, 0.012, abs(tracking + 0.025)));
	}

	vec2 glass = (UV - 0.5) * vec2(16.0 / 9.0, 1.0);
	vec2 edge = abs(glass) - vec2(0.883, 0.494) + 0.075;
	float glass_edge = length(max(edge, 0.0)) + min(max(edge.x, edge.y), 0.0) - 0.075;
	float aa = fwidth(glass_edge);
	float tube_mask = 1.0 - smoothstep(-aa, aa, glass_edge);
	float rim = 1.0 - smoothstep(0.0, 0.008, abs(glass_edge + 0.008));
	float rim_glow = rim * mix(0.10, 0.27, 1.0 - UV.y);

	// Composite only shadows and reflections so no viewport copy can crop the ticker.
	float shadow = mix(1.0, shade, tube_mask);
	float glow = (rim_glow + tracking_glow) * tube_mask;
	float alpha = shadow * (1.0 - glow) + glow;
	vec3 color = (case_color.rgb * shadow * (1.0 - glow) + phosphor_color.rgb * glow) / max(alpha, 0.001);
	COLOR = vec4(color, alpha);
}
