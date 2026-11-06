shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D source_texture : repeat_disable, filter_linear;
uniform sampler2D previous_texture : repeat_disable, filter_linear;
uniform bool previous_valid = false;
uniform bool linear_pipeline = false;
uniform float decay = 0.9;
uniform float threshold = 0.3;
uniform float brightness_cap = 1.0;
uniform float frame_index = 0.0;

vec3 to_linear(vec3 value) {
	return mix(value / 12.92, pow((value + 0.055) / 1.055, vec3(2.4)),
		step(vec3(0.04045), value));
}

vec3 to_srgb(vec3 value) {
	return mix(value * 12.92, 1.055 * pow(max(value, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055,
		step(vec3(0.0031308), value));
}

void fragment() {
	vec3 source = texture(source_texture, UV).rgb;
	if (linear_pipeline) {
		source = to_srgb(source);
	}
	float peak = max(source.r, max(source.g, source.b));
	vec3 excitation = source * smoothstep(threshold, threshold + 0.1, peak);
	vec3 previous = vec3(0.0);
	if (previous_valid) {
		previous = texture(previous_texture, UV).rgb * decay;
		if (linear_pipeline) {
			previous = to_srgb(texture(previous_texture, UV).rgb) * decay;
		}
		// Unbiased sub-LSB dithering prevents 8-bit feedback from sticking above zero.
		float dither = fract(sin(dot(FRAGCOORD.xy + frame_index, vec2(127.1, 311.7))) * 43758.5453) - 0.5;
		if (!linear_pipeline) {
			previous = max(previous + vec3(dither / 255.0), vec3(0.0));
		}
	}
	// Peak hold, not additive accumulation: stationary HUD text cannot run away.
	vec3 history = min(max(excitation, previous), vec3(brightness_cap));
	COLOR = vec4(linear_pipeline ? to_linear(history) : history, 1.0);
}
