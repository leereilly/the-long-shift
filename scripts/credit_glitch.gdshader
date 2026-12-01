shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec4 phosphor : source_color = vec4(1.0);
uniform float strength = 0.0;
uniform float clock = 0.0;
uniform float tear_pixels = 0.0;
uniform float noise_amount = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float frame = floor(clock * 60.0);
	float row = floor(FRAGCOORD.y / 12.0);
	float band = hash(vec2(row, frame));
	float displacement = (band - 0.5) * 2.0 * step(0.48, band) * tear_pixels * strength;
	vec2 uv = SCREEN_UV + vec2(displacement * SCREEN_PIXEL_SIZE.x, 0.0);
	vec4 picture = texture(screen_texture, clamp(uv, vec2(0.0), vec2(1.0)));
	float grain = hash(vec2(floor(FRAGCOORD.x / 3.0), floor(FRAGCOORD.y / 2.0) + frame * 19.0));
	float static_band = step(0.84, hash(vec2(floor(FRAGCOORD.y / 3.0), frame)));
	float noise = step(0.62, grain) * static_band * noise_amount * strength;
	COLOR = vec4(mix(picture.rgb, phosphor.rgb, noise), picture.a);
}
