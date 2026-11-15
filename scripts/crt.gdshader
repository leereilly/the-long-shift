shader_type canvas_item;
uniform vec3 glass_color = vec3(1.0, 0.87, 0.68);
uniform vec3 reflection_color = vec3(0.8, 0.55, 0.28);
uniform vec3 bezel_color = vec3(0.025, 0.014, 0.008);
uniform vec3 burn_color = vec3(1.0, 0.48, 0.1);
uniform vec3 noise_color = vec3(1.0, 0.58, 0.22);
uniform bool monochrome_enabled = false;
uniform vec4 monochrome_color : source_color = vec4(1.0);
render_mode unshaded, blend_disabled;

uniform sampler2D source_texture : repeat_disable, filter_linear;
uniform sampler2D effects_texture : repeat_disable, filter_linear;
uniform sampler2D history_texture : repeat_disable, filter_linear;
uniform sampler2D burn_texture : repeat_disable, filter_linear;
uniform bool effects_enabled = true;
uniform bool animated = false;
uniform bool history_valid = false;
uniform bool hdr_effects_enabled = false;
uniform bool linear_pipeline = false;
uniform float output_max_linear_value = 1.0;
uniform float phosphor_brightness : hint_range(0.0, 1.0) = 0.65;
uniform float clock = 0.0;
uniform vec2 source_size = vec2(1440.0, 900.0);
uniform vec2 motion_vector = vec2(0.0);

uniform bool curvature_enabled = true;
uniform float curvature = 0.5;
uniform float curvature_x = 0.08;
uniform float curvature_y = 0.08;
uniform float corner_distortion = 0.015;
uniform float edge_stretch = 0.0;
uniform float overscan = 0.0;
uniform bool rounded_corners = true;
uniform float corner_radius = 0.05;
uniform bool alignment_enabled = true;
uniform float offset_x = 0.0;
uniform float offset_y = 0.0;
uniform float scale_x = 1.0;
uniform float scale_y = 1.0;
uniform float image_rotation = 0.0;
uniform bool drift_enabled = true;
uniform float drift_amount = 0.0004;
uniform float drift_speed = 0.08;

uniform bool vignette_enabled = true;
uniform float vignette = 0.16;
uniform float corner_darkness = 0.12;
uniform bool reflection_enabled = true;
uniform float reflection = 0.025;
uniform float edge_shadow = 0.14;
uniform float glass_tint = 0.06;
uniform float bezel_shadow = 0.18;

uniform bool glow_enabled = true;
uniform float warm_highlights : hint_range(0.0, 1.0) = 0.85;
uniform float glow_intensity = 0.3;
uniform float glow_radius = 2.0;
uniform float glow_threshold = 0.45;
uniform float bloom_softness = 0.25;
uniform float motion_blur = 0.25;
uniform float trail_intensity = 0.28;

uniform bool burn_enabled = true;
uniform float burn_in = 0.25;
uniform float burn_pattern = 0.0;
uniform float burn_x = 0.0;
uniform float burn_y = 0.0;
uniform float burn_softness = 1.0;

uniform bool scanlines_enabled = true;
uniform float scanlines = 0.5;
uniform float scan_density = 450.0;
uniform float scan_thickness = 0.48;
uniform float scan_darkness = 0.32;
uniform float scan_sharpness = 0.65;
uniform bool roll_enabled = true;
uniform float roll_speed = 0.07;
uniform float roll_height = 0.16;
uniform float roll_brightness = 0.025;
uniform float roll_direction = 1.0;
uniform bool scan_instability_enabled = true;
uniform float scan_instability = 0.04;
uniform float scan_instability_speed = 1.3;

uniform bool jitter_enabled = true;
uniform float jitter_intensity = 0.4;
uniform float jitter_frequency = 0.4;
uniform float jitter_band = 18.0;
uniform bool tear_enabled = true;
uniform float tear_intensity = 0.003;
uniform float tear_frequency = 0.08;
uniform float tear_duration = 0.07;
uniform float tear_thickness = 0.025;
uniform float tear_pulse = 0.0;
uniform float tear_band_position = 0.5;
uniform float crash_signal = 0.0;
uniform bool hold_enabled = true;
uniform float hold_frequency = 0.025;
uniform float hold_displacement = 0.012;
uniform float hold_recovery = 6.0;
uniform bool ghost_enabled = true;
uniform float ghost_strength = 0.035;
uniform float ghost_separation = 3.0;
uniform float ghost_samples = 2.0;
uniform bool noise_enabled = true;
uniform float noise_intensity = 0.008;
uniform float noise_grain = 1.0;

// The authored CRT response is sRGB; HDR viewport textures and output are linear.
vec3 to_linear(vec3 value) {
	return mix(value / 12.92, pow((value + 0.055) / 1.055, vec3(2.4)),
		step(vec3(0.04045), value));
}

vec3 to_srgb(vec3 value) {
	return mix(value * 12.92, 1.055 * pow(max(value, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055,
		step(vec3(0.0031308), value));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 glass_geometry(vec2 uv) {
	vec2 p = uv * 2.0 - 1.0;
	if (curvature_enabled) {
		vec2 p2 = p * p;
		p *= 1.0 + curvature * (vec2(curvature_x, curvature_y) * dot(p, p)
			+ corner_distortion * p2.x * p2.y);
		p *= 1.0 - edge_stretch * pow(max(abs(p.x), abs(p.y)), 2.0);
		p *= 1.0 - overscan;
	}
	if (alignment_enabled) {
		float a = radians(image_rotation);
		p.x *= source_size.x / source_size.y;
		p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
		p.x /= source_size.x / source_size.y;
		p /= vec2(scale_x, scale_y);
		p -= vec2(offset_x, offset_y) * 2.0;
	}
	return p * 0.5 + 0.5;
}

// A randomized event per interval: independent of frame rate, not a per-frame chance.
vec2 event_phase(float frequency, float salt) {
	float period = 1.0 / max(frequency, 0.00001);
	float interval = floor(clock / period);
	float start = hash(vec2(interval, salt)) * period * 0.65;
	return vec2(clock - interval * period - start, interval);
}

vec2 analog_displacement(vec2 uv) {
	if (animated) {
		if (alignment_enabled && drift_enabled) {
			uv.y += sin(clock * drift_speed * 6.2831853) * drift_amount;
		}
		if (jitter_enabled && jitter_frequency > 0.0 && jitter_intensity > 0.0) {
			vec2 phase = event_phase(jitter_frequency, 3.1);
			float row = floor(uv.y * source_size.y / jitter_band);
			if (phase.x >= 0.0 && phase.x < 0.045) {
				uv.x += (hash(vec2(row, phase.y)) - 0.5) * jitter_intensity / source_size.x;
			}
		}
		if (tear_enabled && tear_frequency > 0.0 && tear_intensity > 0.0) {
			float mask = 1.0 - smoothstep(tear_thickness * 0.4, tear_thickness * 0.5, abs(uv.y - tear_band_position));
			uv.x += tear_intensity * mask * tear_pulse;
		}
		uv.x += sin(uv.y * 90.0 + clock * 80.0) * crash_signal * 0.012;
		if (hold_enabled && hold_frequency > 0.0 && hold_displacement > 0.0) {
			vec2 phase = event_phase(hold_frequency, 19.2);
			if (phase.x >= 0.0 && phase.x < 6.0 / hold_recovery) {
				float jump = hold_displacement * exp(-phase.x * hold_recovery)
					* (1.0 + 0.35 * sin(phase.x * 24.0));
				uv.y = fract(uv.y + jump);
			}
		}
	}
	return uv;
}

vec3 read_source(vec2 uv) {
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	vec3 value = texture(source_texture, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
	return (linear_pipeline ? to_srgb(value) : value) * inside;
}

float warm_highlight_mask(vec3 value) {
	float peak = max(value.r, max(value.g, value.b));
	float warmth = smoothstep(0.08, 0.35, value.r - value.b)
		* smoothstep(0.2, 0.45, value.g / max(value.r, 0.0001));
	return warmth * smoothstep(0.2, 0.85, peak) * warm_highlights;
}

vec3 bright_phosphor(vec3 value) {
	// A soft SDR shoulder brightens warm phosphor without clipping it to white.
	vec3 lifted = vec3(1.0) - pow(max(vec3(1.0) - value, vec3(0.0)), vec3(2.4));
	return mix(value, lifted, warm_highlight_mask(value));
}

vec3 phosphor_signal(vec2 uv) {
	vec3 signal = read_source(uv);
	vec2 shutter = motion_vector * motion_blur * 2.0;
	float flight_area = smoothstep(0.13, 0.22, uv.y) * (1.0 - smoothstep(0.78, 0.87, uv.y));
	shutter *= flight_area;
	if (animated && motion_blur > 0.0 && dot(shutter, shutter) > 0.00000001) {
		signal = signal * 0.6 + (read_source(uv + shutter) + read_source(uv - shutter)) * 0.2;
	}
	if (history_valid) {
		vec3 history = texture(history_texture, uv).rgb;
		signal = max(signal, (linear_pipeline ? to_srgb(history) : history) * trail_intensity);
	}
	if (ghost_enabled && ghost_strength > 0.0) {
		for (int i = 1; i <= 3; i++) {
			if (float(i) <= ghost_samples) {
				signal += read_source(uv - vec2(float(i) * ghost_separation / source_size.x, 0.0))
					* ghost_strength / float(i);
			}
		}
	}
	return bright_phosphor(signal);
}

vec3 glow_sample(vec2 uv) {
	vec3 value = read_source(uv);
	float peak = max(value.r, max(value.g, value.b));
	return bright_phosphor(value) * (1.0 + warm_highlight_mask(value) * 1.5)
		* smoothstep(glow_threshold, glow_threshold + bloom_softness, peak);
}

vec3 phosphor_glow(vec2 uv) {
	vec3 halo = vec3(0.0);
	if (glow_enabled && glow_intensity > 0.0) {
		vec2 r = vec2(glow_radius) / source_size;
		float outer_weight = mix(0.15, 0.75, bloom_softness);
		halo = glow_sample(uv + vec2(r.x, 0.0)) + glow_sample(uv - vec2(r.x, 0.0));
		halo += glow_sample(uv + vec2(0.0, r.y)) + glow_sample(uv - vec2(0.0, r.y));
		halo += (glow_sample(uv + r) + glow_sample(uv - r)
			+ glow_sample(uv + vec2(r.x, -r.y)) + glow_sample(uv + vec2(-r.x, r.y))) * outer_weight;
		// A faint outer halo adds apparent brightness on SDR displays, including web.
		vec2 outer = r * 3.0;
		halo += (glow_sample(uv + vec2(outer.x, 0.0)) + glow_sample(uv - vec2(outer.x, 0.0))
			+ glow_sample(uv + vec2(0.0, outer.y)) + glow_sample(uv - vec2(0.0, outer.y)))
			* warm_highlights * 0.35;
		halo *= glow_intensity / (4.0 + 4.0 * outer_weight);
	}
	return halo;
}

float permanent_burn(vec2 uv) {
	uv -= vec2(burn_x, burn_y);
	if (burn_pattern < 0.5) {
		vec2 r = vec2(burn_softness) / vec2(textureSize(burn_texture, 0));
		float mark = texture(burn_texture, uv).a * 0.4;
		mark += (texture(burn_texture, uv + vec2(r.x, 0.0)).a
			+ texture(burn_texture, uv - vec2(r.x, 0.0)).a
			+ texture(burn_texture, uv + vec2(0.0, r.y)).a
			+ texture(burn_texture, uv - vec2(0.0, r.y)).a) * 0.15;
		return mark;
	}
	float width = 0.001 + burn_softness / source_size.y;
	if (burn_pattern < 1.5) {
		vec2 grid = abs(fract(uv * vec2(16.0, 10.0) + 0.5) - 0.5);
		return (1.0 - smoothstep(0.0, width * 12.0, min(grid.x, grid.y))) * 0.4;
	}
	float bars = 1.0 - smoothstep(width, width * 2.0, min(abs(uv.y - 0.12), abs(uv.y - 0.88)));
	float instrument = 1.0 - smoothstep(width, width * 2.0, abs(length((uv - vec2(0.75, 0.5)) * vec2(1.6, 1.0)) - 0.25));
	return max(bars * 0.6, instrument * 0.35);
}

float scanline_mask(vec2 uv) {
	float mask = 1.0;
	if (scanlines_enabled && scanlines > 0.0) {
		float phase = uv.y * min(scan_density, source_size.y * 0.5);
		if (animated && scan_instability_enabled) {
			phase += sin(uv.y * 43.0 + clock * scan_instability_speed * 6.2831853) * scan_instability;
		}
		float wave = 0.5 + 0.5 * cos(phase * 6.2831853);
		float softness = mix(0.45, 0.025, scan_sharpness);
		float stripe = smoothstep(scan_thickness - softness, scan_thickness + softness, wave);
		mask -= stripe * scan_darkness * scanlines;
	}
	if (animated && roll_enabled && roll_brightness > 0.0) {
		float d = abs(fract(uv.y - clock * roll_speed * roll_direction) - 0.5);
		mask += (1.0 - smoothstep(0.0, roll_height * 0.5, d)) * roll_brightness;
	}
	return mask;
}

vec3 glass_surface(vec3 image, vec2 uv, vec2 warped) {
	vec2 p = uv * 2.0 - 1.0;
	float radial = dot(p, p) * 0.5;
	if (vignette_enabled) {
		image *= 1.0 - vignette * pow(radial, 1.5);
	}
	image *= 1.0 - corner_darkness * pow(abs(p.x * p.y), 2.0);
	float edge = max(abs(warped.x * 2.0 - 1.0), abs(warped.y * 2.0 - 1.0));
	image *= 1.0 - edge_shadow * smoothstep(0.75, 1.0, edge);
	image *= 1.0 - bezel_shadow * smoothstep(0.94, 1.0, edge);
	image *= mix(vec3(1.0), glass_color, glass_tint);
	if (reflection_enabled && reflection > 0.0) {
		float reflection_band = exp(-pow((uv.x * 0.7 + uv.y - 0.25) * 5.0, 2.0));
		image += reflection_color * reflection * reflection_band;
	}
	vec2 q = abs(warped * 2.0 - 1.0) - (vec2(1.0) - vec2(corner_radius));
	float distance_to_glass = rounded_corners
		? length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner_radius
		: edge - 1.0;
	float mask = 1.0 - smoothstep(-2.0 / source_size.y, 0.0, distance_to_glass);
	return mix(bezel_color, image, mask);
}

void fragment() {
	if (!effects_enabled) {
		COLOR = vec4(texture(source_texture, UV).rgb, 1.0);
	} else {
		vec2 warped = glass_geometry(UV);
		vec2 uv = analog_displacement(warped);
		vec3 signal = phosphor_signal(uv);
		vec3 halo = phosphor_glow(uv);
		vec3 image = signal + halo * (vec3(1.0)
			- clamp(signal, vec3(0.0), vec3(1.0))
			* min(warm_highlight_mask(read_source(uv)) * 2.0, 1.0));
		if (burn_enabled && burn_in > 0.0) {
			image += burn_color * permanent_burn(warped) * burn_in * 0.065;
		}
		image *= scanline_mask(uv);
		if (animated && noise_enabled && noise_intensity > 0.0) {
			float grain = hash(floor(UV * source_size / noise_grain) + floor(clock * 30.0));
			image += noise_color * (grain - 0.5) * noise_intensity;
		}
		image = max(glass_surface(image, UV, warped), vec3(0.0));
		if (monochrome_enabled) {
			vec3 phosphor = linear_pipeline ? to_srgb(monochrome_color.rgb) : monochrome_color.rgb;
			float peak = max(phosphor.r, max(phosphor.g, phosphor.b));
			float brightness = min(max(image.r, max(image.g, image.b)), 1.0);
			image = phosphor * brightness / max(peak, 0.00001);
		}
		image = clamp(image, vec3(0.0), vec3(1.0));
		if (linear_pipeline) {
			image = to_linear(image);
			float effect = hdr_effects_enabled ? texture(effects_texture, uv).a : 0.0;
			// Do not brighten instruments when world effects pass behind the HUD.
			effect *= smoothstep(0.13, 0.22, uv.y) * (1.0 - smoothstep(0.78, 0.87, uv.y));
			image *= 1.0 + (output_max_linear_value - 1.0) * effect * phosphor_brightness;
			COLOR = vec4(min(image, vec3(output_max_linear_value)), 1.0);
		} else {
			COLOR = vec4(clamp(image, vec3(0.0), vec3(1.0)), 1.0);
		}
	}
}
