shader_type canvas_item;
render_mode unshaded;

uniform vec4 phosphor_color : source_color = vec4(1.0);
uniform vec4 backdrop_ink : source_color = vec4(0.0);
uniform float ink_value = 0.0;
uniform bool linear_pipeline = false;

vec3 to_srgb(vec3 value) {
	return mix(value * 12.92, 1.055 * pow(max(value, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055,
		step(vec3(0.0031308), value));
}

vec3 to_linear(vec3 value) {
	return mix(value / 12.92, pow((value + 0.055) / 1.055, vec3(2.4)),
		step(vec3(0.04045), value));
}

void fragment() {
	vec3 source = linear_pipeline ? to_srgb(COLOR.rgb) : COLOR.rgb;
	vec3 phosphor = linear_pipeline ? to_srgb(phosphor_color.rgb) : phosphor_color.rgb;
	float brightness = max(source.r, max(source.g, source.b));
	float peak = max(phosphor.r, max(phosphor.g, phosphor.b));
	float original_ink = 18.0 / 255.0;
	float value = brightness <= original_ink
		? brightness * ink_value / original_ink
		: mix(ink_value, peak, (brightness - original_ink) / (1.0 - original_ink));
	vec3 themed = phosphor * value / max(peak, 0.00001);
	if (backdrop_ink.a > 0.0) {
		vec3 dark = linear_pipeline ? to_srgb(backdrop_ink.rgb) : backdrop_ink.rgb;
		// Keep the brightest part of the photo below the menu text and wordmark.
		themed = mix(dark, phosphor * 0.74, brightness);
	}
	COLOR.rgb = linear_pipeline ? to_linear(themed) : themed;
}
