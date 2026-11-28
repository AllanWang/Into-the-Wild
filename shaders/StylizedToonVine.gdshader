// High-contrast stylized toon botanical shader (Zero grass PNGs, zero camo noise).
// Matches the game's toon art direction using hue-shifted 3-band cel shading,
// crisp SPECULAR_TOON-style highlights, sunlit rim, and cloud-shadow parity:
//   COLOR.r : spine / petal progress u (0.0 root -> 1.0 tip)
//   COLOR.g : dorsal crest weight (0.0 body -> 1.0 ridge crest)
//   COLOR.b : subtle baked crease factor (0.72..1.0)
//   COLOR.a : part ID (0.00 vine/husk, 0.50 petal, 1.00 golden core)

shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/clouds.gdshaderinc"

group_uniforms botanical_gradient;
uniform vec4 root_color : source_color = vec4(0.32, 0.20, 0.12, 1.0);
uniform vec4 mid_color : source_color = vec4(0.24, 0.36, 0.16, 1.0);
uniform vec4 tip_color : source_color = vec4(0.22, 0.62, 0.24, 1.0);
uniform float top_tint_amount : hint_range(0.0, 1.0) = 0.28;
uniform float groove_strength : hint_range(0.0, 0.5) = 0.14;

uniform vec4 petal_base_color : source_color = vec4(0.11, 0.36, 0.18, 1.0);
uniform vec4 petal_tip_color : source_color = vec4(0.34, 0.72, 0.25, 1.0);
uniform vec4 petal_edge_tint : source_color = vec4(0.76, 0.92, 0.36, 1.0);

uniform vec4 crest_color : source_color = vec4(0.56, 0.88, 0.32, 1.0);
uniform vec4 core_color : source_color = vec4(1.00, 0.78, 0.18, 1.0);
uniform float core_emit_strength : hint_range(0.0, 1.5) = 0.22;

group_uniforms toon_shading;
uniform int cuts : hint_range(1, 6) = 3;
uniform float wrap : hint_range(-0.5, 1.0) = 0.22;
uniform float band_softness : hint_range(0.01, 0.35) = 0.08;
uniform vec4 shadow_color : source_color = vec4(0.40, 0.34, 0.44, 1.0);
uniform vec4 highlight_tint : source_color = vec4(1.16, 1.12, 0.88, 1.0);
uniform bool use_cloud_shadows = true;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.35;

uniform vec4 spec_color : source_color = vec4(1.0, 0.96, 0.78, 1.0);
uniform float spec_threshold : hint_range(0.5, 0.99) = 0.92;
uniform float spec_strength : hint_range(0.0, 1.5) = 0.0;

uniform vec4 rim_color : source_color = vec4(0.88, 0.96, 0.56, 1.0);
uniform float rim_strength : hint_range(0.0, 1.5) = 0.14;

uniform vec4 ink_color : source_color = vec4(0.14, 0.09, 0.05, 1.0);
uniform float ink_strength : hint_range(0.0, 1.0) = 0.0;
uniform float ink_width : hint_range(0.05, 0.45) = 0.22;

group_uniforms sway;
uniform float wind_strength : hint_range(0.0, 0.25) = 0.032;
uniform float wind_speed : hint_range(0.0, 4.0) = 1.6;

varying vec4 v_color;
varying vec2 v_uv;
varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_view_normal;

void vertex() {
	v_color = COLOR;
	v_uv = UV;

	vec3 w0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (wind_strength > 0.0005 && COLOR.r > 0.05) {
		float w_phase = TIME * wind_speed + w0.x * 0.45 + w0.z * 0.45 - COLOR.r * 2.1;
		float sway = pow(COLOR.r, 1.35) * wind_strength;
		VERTEX.x += sin(w_phase) * sway;
		VERTEX.z += cos(w_phase * 0.85) * sway * 0.65;
	}

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_view_normal = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 view_n = normalize(v_view_normal);
	NORMAL = FRONT_FACING ? view_n : -view_n;

	float u = clamp(v_color.r, 0.0, 1.0);
	float crest_w = clamp(v_color.g, 0.0, 1.0);
	float pid = clamp(v_color.a, 0.0, 1.0);

	float w_body = 1.0 - smoothstep(0.18, 0.36, pid);
	float w_leaf = smoothstep(0.22, 0.38, pid) * (1.0 - smoothstep(0.66, 0.84, pid));
	float w_core = smoothstep(0.70, 0.88, pid);

	// Clean 3-stop botanical gradient from soil base -> mid stalk -> tip (zero blocky camo noise)
	vec3 vine_col = mix(root_color.rgb, mid_color.rgb, smoothstep(0.04, 0.46, u));
	vine_col = mix(vine_col, tip_color.rgb, smoothstep(0.46, 0.92, u));
	vine_col = mix(vine_col, tip_color.rgb, smoothstep(0.35, 0.85, v_world_normal.y) * top_tint_amount);

	// Sculpted longitudinal ribs + glowing/bright dorsal wave crest
	float groove = 0.5 + 0.5 * sin(v_uv.x * 18.84955 + sin(u * 5.0) * 0.6);
	vine_col *= (1.0 - groove_strength * smoothstep(0.55, 0.95, groove) * w_body);
	vine_col = mix(vine_col, crest_color.rgb, crest_w * 0.55);

	// Petal gradient + crisp outer rim warmth
	float midrib = 1.0 - smoothstep(0.06, 0.22, abs(v_uv.x - 0.5) * 2.0);
	float edge_x = smoothstep(0.62, 0.98, abs(v_uv.x - 0.5) * 2.0);
	vec3 leaf_col = mix(petal_base_color.rgb, petal_tip_color.rgb, smoothstep(0.06, 0.86, u));
	leaf_col = mix(leaf_col, petal_edge_tint.rgb, max(edge_x * 0.38, midrib * 0.22) * u);

	vec3 base_col = vine_col * w_body + leaf_col * w_leaf + core_color.rgb * w_core;
	float ao = mix(1.0, mix(0.72, 1.0, clamp(v_color.b, 0.0, 1.0)), ao_strength);
	ALBEDO = base_col * mix(ao, 1.0, w_core);

	if (ink_strength > 0.001) {
		float ndv_ink = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float ink_m = (1.0 - smoothstep(ink_width * 0.42, ink_width, ndv_ink)) * ink_strength * (1.0 - w_core * 0.65);
		ALBEDO = mix(ALBEDO, ink_color.rgb, ink_m);
	}

	float pulse = 0.80 + 0.20 * sin(TIME * 2.4 - u * 4.0);
	EMISSION = core_color.rgb * (w_core * core_emit_strength * 0.16)
		+ crest_color.rgb * (crest_w * 0.12 * pulse);
}

void light() {
	float NdotL = dot(NORMAL, LIGHT);
	float diffuse_amount = NdotL + (ATTENUATION - 1.0) + wrap;

	if (LIGHT_IS_DIRECTIONAL && use_cloud_shadows) {
		diffuse_amount = min(diffuse_amount, get_cloud_noise(v_world_pos));
	}

	float cuts_f = max(float(cuts), 1.0);
	float scaled = clamp(diffuse_amount, 0.0, 1.0) * cuts_f;
	float b_idx = floor(scaled);
	float frac = fract(scaled);
	float soft = clamp(band_softness * cuts_f, 0.01, 0.45);
	float ramp = clamp((b_idx + smoothstep(0.5 - soft, 0.5 + soft, frac)) / cuts_f, 0.0, 1.0);

	// Hue-shifted colorful cel shadow & warm sunlight highlight
	vec3 shade_col = mix(ALBEDO.rgb * shadow_color.rgb, ALBEDO.rgb, smoothstep(0.0, 0.55, ramp));
	shade_col = mix(shade_col, ALBEDO.rgb * highlight_tint.rgb, smoothstep(0.62, 1.0, ramp));
	vec3 diffuse = shade_col * LIGHT_COLOR / PI * mix(0.54, 1.18, ramp);

	// Optional crisp stepped toon specular (disabled when spec_strength == 0.0 for matte look)
	if (spec_strength > 0.001) {
		vec3 H = normalize(LIGHT + VIEW);
		float ndh = max(dot(NORMAL, H), 0.0);
		float spec_band = smoothstep(spec_threshold - 0.025, spec_threshold + 0.025, ndh);
		float spec = spec_band * spec_strength * smoothstep(0.05, 0.35, NdotL) * ATTENUATION;
		SPECULAR_LIGHT += spec_color.rgb * LIGHT_COLOR / PI * spec;
	}

	// Crisp silhouette separation rim
	float fresnel = clamp(1.0 - max(dot(NORMAL, VIEW), 0.0), 0.0, 1.0);
	float rim_mask = smoothstep(0.54, 0.72, fresnel) * rim_strength * smoothstep(-0.15, 0.55, NdotL);
	diffuse += rim_color.rgb * LIGHT_COLOR / PI * rim_mask;

	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, diffuse);
}
