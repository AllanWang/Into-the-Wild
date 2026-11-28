// 1-Draw-Call GPU Illaoi Whip Slam with High-Contrast Hue-Shifted Toon Shading.
// Zero external textures (no grass PNGs, no camo blotches). Matches StylizedToonVine
// with hue-shifted 3-band cel color gradients, stepped specular, cloud shadows,
// and readable translucent ground impact over crimson EnemyHazard ribbons.

shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_always;

#include "res://shaders/clouds.gdshaderinc"

group_uniforms slam_kinematics;
uniform float slam_phase : hint_range(0.0, 2.0) = 0.0;
uniform float slam_reach : hint_range(4.0, 26.0) = 10.5;
uniform float slam_width : hint_range(1.0, 5.0) = 2.6;
uniform float idle_height : hint_range(1.5, 6.0) = 3.8;
uniform float emerge_t : hint_range(0.0, 1.0) = 1.0;
uniform float retract_t : hint_range(0.0, 1.0) = 0.0;
uniform float spiral_tip : hint_range(0.0, 1.0) = 0.18;
uniform float base_radius : hint_range(0.2, 1.0) = 0.52;
uniform float tip_radius : hint_range(0.02, 0.25) = 0.06;
uniform float crest_height : hint_range(0.0, 0.55) = 0.20;

group_uniforms botanical_gradient_and_alpha;
uniform vec4 root_color : source_color = vec4(0.32, 0.20, 0.12, 1.0);
uniform vec4 mid_color : source_color = vec4(0.24, 0.36, 0.16, 1.0);
uniform vec4 tip_color : source_color = vec4(0.22, 0.62, 0.24, 1.0);
uniform float top_tint_amount : hint_range(0.0, 1.0) = 0.28;
uniform float groove_strength : hint_range(0.0, 0.5) = 0.14;
uniform vec4 crest_color : source_color = vec4(0.56, 0.88, 0.32, 1.0);
uniform vec4 sap_charge_color : source_color = vec4(0.98, 0.52, 0.22, 1.0);
uniform float idle_alpha : hint_range(0.2, 1.0) = 1.0;
uniform float impact_alpha : hint_range(0.2, 1.0) = 0.90;

group_uniforms toon_shading;
uniform int cuts : hint_range(1, 6) = 3;
uniform float wrap : hint_range(-0.5, 1.0) = 0.22;
uniform float band_softness : hint_range(0.01, 0.35) = 0.08;
uniform vec4 shadow_color : source_color = vec4(0.40, 0.34, 0.44, 1.0);
uniform vec4 highlight_tint : source_color = vec4(1.16, 1.12, 0.88, 1.0);
uniform bool use_cloud_shadows = true;

uniform vec4 spec_color : source_color = vec4(1.0, 0.96, 0.78, 1.0);
uniform float spec_threshold : hint_range(0.5, 0.99) = 0.92;
uniform float spec_strength : hint_range(0.0, 1.5) = 0.0;

uniform vec4 rim_color : source_color = vec4(0.88, 0.96, 0.56, 1.0);
uniform float rim_strength : hint_range(0.0, 1.5) = 0.14;
uniform vec4 contour_color : source_color = vec4(0.06, 0.10, 0.08, 1.0);

uniform vec4 ink_color : source_color = vec4(0.14, 0.09, 0.05, 1.0);
uniform float ink_strength : hint_range(0.0, 1.0) = 0.0;
uniform float ink_width : hint_range(0.05, 0.45) = 0.22;

varying vec4 v_color;
varying vec2 v_uv;
varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_flat_w;
varying float v_charge;
varying float v_remain;

float ease3(float x) {
	float c = clamp(x, 0.0, 1.0);
	return c * c * (3.0 - 2.0 * c);
}

float compute_ground_weight(float phase) {
	float w_in = smoothstep(0.60, 0.75, phase);
	float w_out = 1.0 - smoothstep(1.62, 1.92, phase);
	return clamp(w_in * w_out, 0.0, 1.0);
}

vec3 eval_whip_spine(float u, float phase, float t_now) {
	float r_antic = sin(clamp(retract_t / 0.24, 0.0, 1.0) * 3.14159);
	float r_pull = clamp((retract_t - 0.16) / 0.84, 0.0, 1.0);
	float r_ease = r_pull * r_pull;
	float remain = 1.0 - r_ease;

	float coil_extra = 0.0;
	if (phase > 0.0 && phase <= 0.55) {
		float p = phase / 0.55;
		coil_extra = sin(p * 1.570796);
	} else if (phase > 0.55 && phase < 0.72) {
		coil_extra = (1.0 - (phase - 0.55) / 0.17);
	}
	coil_extra += r_antic * 0.45 + r_ease * 0.85;

	float w_ground = compute_ground_weight(phase);
	float u_eff = u * mix(0.18, 1.0, remain);

	float tip_curl = clamp((u_eff - 0.50) / 0.50, 0.0, 1.0);
	float z_prog = clamp((u_eff - 0.22) / 0.78, 0.0, 1.0);
	float h_y = idle_height * (sin(u_eff * 2.25) * 0.78 + 0.22 * u_eff - pow(tip_curl, 1.45) * (0.36 + coil_extra * 0.14));
	float h_z = idle_height * (-0.30 * sin(u_eff * 2.576) * (1.0 + coil_extra * 0.68) + pow(z_prog, 1.50) * (0.58 - coil_extra * 0.16));
	float h_x = idle_height * (0.32 * sin(u_eff * 3.14159 * 1.15) - 0.15 * sin(u_eff * 6.28318 * 0.85)) * (1.0 + coil_extra * 0.35);
	if (spiral_tip > 0.02 && u_eff > 0.74) {
		float su = (u_eff - 0.74) / 0.26;
		h_z -= spiral_tip * idle_height * 0.20 * sin(su * 3.0);
		h_y -= spiral_tip * idle_height * 0.12 * (1.0 - cos(su * 3.14159));
		h_x += spiral_tip * idle_height * 0.16 * sin(su * 2.5);
	}
	float idle_sway = sin(t_now * 2.2 - u_eff * 3.2) * (0.05 + 0.10 * u_eff) * (1.0 - w_ground);
	vec3 p_coil = vec3(h_x + idle_sway, max(0.02, h_y), h_z);

	float bounce_y = 0.0;
	if (phase >= 1.0 && phase < 1.35) {
		float b_t = phase - 1.0;
		bounce_y = exp(-b_t * 11.0) * abs(sin(b_t * 32.0)) * 0.18 * sin(u * 3.14159);
	}

	// Two-stage Base Slam -> Ground Surge: slam down short (~4.4m) first, then surge forward along grass.
	float surge_t = 0.0;
	if (phase > 0.72 && phase <= 1.0) {
		float st = clamp((phase - 0.72) / 0.28, 0.0, 1.0);
		surge_t = 1.0 - pow(1.0 - st, 2.2);
	} else if (phase > 1.0 && phase <= 1.35) {
		surge_t = 1.0;
	} else if (phase > 1.35) {
		float rt = clamp((phase - 1.35) / 0.34, 0.0, 1.0);
		surge_t = 1.0 - ease3(rt);
	}
	float down_w = 0.0;
	if (phase > 0.55 && phase <= 0.74) {
		down_w = ease3((phase - 0.55) / 0.19);
	} else if (phase > 0.74 && phase <= 1.64) {
		down_w = 1.0;
	} else if (phase > 1.64) {
		down_w = 1.0 - ease3((phase - 1.64) / 0.36);
	}
	float z_cur = mix(4.4, slam_reach, surge_t);
	float surge_ripple = sin(surge_t * 3.14159) * exp(-pow((u - surge_t) * 3.4, 2.0)) * 0.34;
	vec3 p_short = vec3(0.0, mix(0.32, 0.24, u) + surge_ripple + bounce_y, u * z_cur);

	vec3 pos = mix(p_coil, p_short, down_w);
	float chop_arc = sin(down_w * 3.14159) * (0.45 + 0.55 * u) * (1.0 - surge_t * 0.8);
	pos.y += chop_arc * 0.85;
	pos *= mix(0.18 + 0.82 * emerge_t, 1.0, w_ground);
	pos *= mix(mix(0.08, 1.0, pow(remain, 0.85)), 1.0, w_ground);
	pos.y += r_antic * 0.22 * u * (1.0 - w_ground);
	pos.y -= 0.24 * r_ease * (1.0 - w_ground);
	return pos;
}

void vertex() {
	v_color = COLOR;
	v_uv = UV;

	float u = clamp(VERTEX.y, 0.0, 1.0);
	float cx = VERTEX.x;
	float cz = VERTEX.z;
	float w = compute_ground_weight(slam_phase);
	v_flat_w = w;

	float t_now = TIME;
	vec3 P0 = eval_whip_spine(u, slam_phase, t_now);
	vec3 P_prev = eval_whip_spine(max(0.0, u - 0.015), slam_phase, t_now);
	vec3 P_next = eval_whip_spine(min(1.0, u + 0.015), slam_phase, t_now);
	vec3 T_raw = P_next - P_prev;
	vec3 T = length(T_raw) > 0.0001 ? normalize(T_raw) : vec3(0.0, 1.0, 0.0);

	vec3 ref_x = abs(T.x) > 0.92 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 N_up = normalize(cross(T, ref_x));
	vec3 R_side = normalize(cross(T, N_up));

	float r_coil = mix(base_radius, tip_radius, pow(u, 0.85)) * (1.0 + 0.14 * sin(u * 3.14159));
	if (u > 0.93) {
		float tip_t = (u - 0.93) / 0.07;
		r_coil *= sqrt(max(0.02, 1.0 - tip_t * tip_t * 0.96));
	}

	float r_pull = clamp((retract_t - 0.16) / 0.84, 0.0, 1.0);
	float r_ease = r_pull * r_pull;
	float remain = 1.0 - r_ease;
	v_remain = remain;

	float emerge_rad = mix(0.32 + 0.68 * emerge_t, 1.0, w);
	float retract_rad = mix(mix(0.06, 1.0, pow(remain, 0.72)), 1.0, w);
	float life_rad = emerge_rad * retract_rad;

	float tip_flare = 1.0 - 0.34 * pow(u, 2.6);
	float base_comp = 1.0 + 0.24 * pow(clamp(1.0 - u / 0.09, 0.0, 1.0), 2.0);
	float rad_x = mix(r_coil, (slam_width * 0.36 * tip_flare) / base_comp, w) * life_rad;
	float rad_y = mix(r_coil, mix(0.36, 0.22, u), w) * life_rad;
	float crest_push = COLOR.g * crest_height * mix(1.0, 0.72, w) * life_rad;

	vec3 local_pos = P0 + R_side * (cx * rad_x) + N_up * (cz * rad_y + max(0.0, cz) * crest_push);
	vec2 r_cz = vec2(cx, cz);
	float n_rad_y = mix(rad_y + crest_push * 0.35, max(rad_y, rad_x * 0.72), w);
	vec3 local_n = length(r_cz) > 0.001
		? normalize(R_side * (cx / max(rad_x, 0.005)) + N_up * (cz / max(n_rad_y, 0.005)))
		: (u > 0.5 ? T : -T);

	float tw = (r_ease * 2.6 + u * r_ease * 1.4) * (1.0 - w);
	float ct = cos(tw);
	float st = sin(tw);
	local_pos.xz = vec2(local_pos.x * ct - local_pos.z * st, local_pos.x * st + local_pos.z * ct);
	local_n.xz = vec2(local_n.x * ct - local_n.z * st, local_n.x * st + local_n.z * ct);

	VERTEX = local_pos;
	NORMAL = local_n;

	v_world_pos = (MODEL_MATRIX * vec4(local_pos, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(local_n, 0.0)).xyz);

	float charge = 0.0;
	if (slam_phase > 0.0 && slam_phase <= 0.55) {
		charge = smoothstep(0.05, 0.55, slam_phase);
	} else if (slam_phase > 0.55 && slam_phase <= 1.35) {
		charge = 1.0;
	} else if (slam_phase > 1.35) {
		charge = clamp(1.0 - (slam_phase - 1.35) / 0.45, 0.0, 1.0);
	}
	v_charge = charge;
}

void fragment() {
	float u = clamp(v_color.r, 0.0, 1.0);
	float crest_w = clamp(v_color.g, 0.0, 1.0);
	float slam_t = smoothstep(0.60, 0.96, v_flat_w);

	vec3 base_col = mix(root_color.rgb, mid_color.rgb, smoothstep(0.04, 0.46, u));
	base_col = mix(base_col, tip_color.rgb, smoothstep(0.46, 0.92, u));
	base_col = mix(base_col, tip_color.rgb, smoothstep(0.35, 0.85, v_world_normal.y) * top_tint_amount * (1.0 - slam_t * 0.85));

	float groove = 0.5 + 0.5 * sin(v_uv.x * 18.84955 + sin(u * 5.0) * 0.6);
	base_col *= (1.0 - groove_strength * smoothstep(0.55, 0.95, groove));
	base_col = mix(base_col, tip_color.rgb, crest_w * 0.08);

	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float slam_rim_contour = (1.0 - smoothstep(0.16, 0.36, ndv)) * slam_t * 0.24 * (1.0 - crest_w * 0.45);
	float idle_ink = (ink_strength > 0.001)
		? (1.0 - smoothstep(ink_width * 0.42, ink_width, ndv)) * ink_strength * (1.0 - slam_t) * (1.0 - crest_w * 0.45)
		: 0.0;
	ALBEDO = mix(base_col, mix(ink_color.rgb, contour_color.rgb, slam_t), max(idle_ink, slam_rim_contour));

	float rim_op = (1.0 - ndv) * 0.06 * slam_t;
	float alpha_slam = mix(idle_alpha, clamp(impact_alpha + rim_op, 0.78, 0.97), slam_t);
	EMISSION = vec3(0.0);
	ALPHA = alpha_slam * smoothstep(0.0, 0.08, emerge_t) * smoothstep(0.0, 0.22, v_remain);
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

	vec3 shade_col = mix(ALBEDO.rgb * shadow_color.rgb, ALBEDO.rgb, smoothstep(0.0, 0.55, ramp));
	shade_col = mix(shade_col, ALBEDO.rgb * highlight_tint.rgb, smoothstep(0.62, 1.0, ramp));
	vec3 diffuse = shade_col * LIGHT_COLOR / PI * mix(0.54, 1.18, ramp);

	if (spec_strength > 0.001) {
		vec3 H = normalize(LIGHT + VIEW);
		float ndh = max(dot(NORMAL, H), 0.0);
		float spec_band = smoothstep(spec_threshold - 0.025, spec_threshold + 0.025, ndh);
		float spec = spec_band * spec_strength * smoothstep(0.05, 0.35, NdotL) * ATTENUATION;
		SPECULAR_LIGHT += spec_color.rgb * LIGHT_COLOR / PI * spec;
	}

	float fresnel = clamp(1.0 - max(dot(NORMAL, VIEW), 0.0), 0.0, 1.0);
	float rim_mask = smoothstep(0.54, 0.72, fresnel) * rim_strength * smoothstep(-0.15, 0.55, NdotL) * (1.0 + 0.25 * v_flat_w);
	diffuse += rim_color.rgb * LIGHT_COLOR / PI * rim_mask;

	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, diffuse);
}
