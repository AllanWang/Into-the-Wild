class_name WoodyBriarVisuals
extends RefCounted

## Production Matte Woody Briar Botanical Visuals (Zero Grass PNGs, 1 Draw Call per Asset).
## Provides pure-matte 3-cut toon materials (StylizedToonVine / StylizedToonVineWhip),
## grounded ContactShadow assets, and cached procedural meshes for:
##  - 1-DC GPU Illaoi Whip Slam (36x16 smooth curve)
##  - 1-DC Spawner Vine (34x16 clean stalk, no distracting orb)
##  - 1-DC Rounded Briarbloom Matriarch (Open Vulnerable & Closed Armored Bud)
##  - 1-DC Meadow Vine Barrier (4 smooth interwoven arches)

const VINE_SHADER: Shader = preload("res://shaders/StylizedToonVine.gdshader")
const WHIP_SHADER: Shader = preload("res://shaders/StylizedToonVineWhip.gdshader")
const CONTACT_SHADOW_SHADER: Shader = preload("res://shaders/ContactShadow.gdshader")

static var _matte_vine_mat: ShaderMaterial = null
static var _contact_mesh: PlaneMesh = null
static var _contact_mat: ShaderMaterial = null

static var _whip_unit_mesh: ArrayMesh = null
static var _spawner_mesh: ArrayMesh = null
static var _boss_open_mesh: ArrayMesh = null
static var _boss_closed_mesh: ArrayMesh = null
static var _barrier_unit_mesh: ArrayMesh = null


static func _apply_woody_briar_uniforms(m: ShaderMaterial, is_whip: bool) -> void:
	m.set_shader_parameter("cuts", 3)
	m.set_shader_parameter("wrap", 0.24)
	m.set_shader_parameter("band_softness", 0.06)
	m.set_shader_parameter("use_cloud_shadows", true)
	m.set_shader_parameter("top_tint_amount", 0.16)
	m.set_shader_parameter("groove_strength", 0.03)

	m.set_shader_parameter("root_color", Color(0.32, 0.20, 0.12, 1.0))
	m.set_shader_parameter("mid_color", Color(0.24, 0.36, 0.16, 1.0))
	m.set_shader_parameter("tip_color", Color(0.22, 0.62, 0.24, 1.0))
	m.set_shader_parameter("crest_color", Color(0.56, 0.88, 0.32, 1.0))
	m.set_shader_parameter("shadow_color", Color(0.44, 0.36, 0.44, 1.0))
	m.set_shader_parameter("highlight_tint", Color(1.18, 1.14, 0.86, 1.0))

	m.set_shader_parameter("spec_color", Color(1.0, 0.96, 0.78, 1.0))
	m.set_shader_parameter("spec_threshold", 0.92)
	m.set_shader_parameter("spec_strength", 0.0)
	m.set_shader_parameter("rim_color", Color(0.84, 0.94, 0.44, 1.0))
	m.set_shader_parameter("rim_strength", 0.14)
	m.set_shader_parameter("ink_color", Color(0.14, 0.09, 0.05, 1.0))
	m.set_shader_parameter("ink_strength", 0.0)
	m.set_shader_parameter("ink_width", 0.22)

	if not is_whip:
		m.set_shader_parameter("petal_base_color", Color(0.11, 0.36, 0.18, 1.0))
		m.set_shader_parameter("petal_tip_color", Color(0.34, 0.72, 0.25, 1.0))
		m.set_shader_parameter("petal_edge_tint", Color(0.76, 0.92, 0.36, 1.0))
		m.set_shader_parameter("core_color", Color(1.00, 0.78, 0.18, 1.0))
		m.set_shader_parameter("core_emit_strength", 0.22)
	else:
		m.set_shader_parameter("contour_color", Color(0.10, 0.08, 0.06, 1.0))
		m.set_shader_parameter("spiral_tip", 0.18)
		m.set_shader_parameter("crest_height", 0.14)
		m.set_shader_parameter("idle_alpha", 1.0)
		m.set_shader_parameter("impact_alpha", 0.90)
		m.set_shader_parameter("retract_t", 0.0)


static func get_matte_vine_material() -> ShaderMaterial:
	if _matte_vine_mat != null:
		return _matte_vine_mat
	_matte_vine_mat = ShaderMaterial.new()
	_matte_vine_mat.shader = VINE_SHADER
	_apply_woody_briar_uniforms(_matte_vine_mat, false)
	return _matte_vine_mat


static func create_matte_whip_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WHIP_SHADER
	m.render_priority = 2
	_apply_woody_briar_uniforms(m, true)
	return m


static func get_contact_shadow_mesh() -> PlaneMesh:
	if _contact_mesh != null:
		return _contact_mesh
	_contact_mesh = PlaneMesh.new()
	_contact_mesh.size = Vector2(1.0, 1.0)
	return _contact_mesh


static func get_contact_shadow_material() -> ShaderMaterial:
	if _contact_mat != null:
		return _contact_mat
	_contact_mat = ShaderMaterial.new()
	_contact_mat.render_priority = -1
	_contact_mat.shader = CONTACT_SHADOW_SHADER
	_contact_mat.set_shader_parameter("shadow_color", Color(0.04, 0.08, 0.04, 0.46))
	return _contact_mat


static func _add_tri(
	st: SurfaceTool,
	v0: Vector3,
	v1: Vector3,
	v2: Vector3,
	n0: Vector3,
	n1: Vector3,
	n2: Vector3,
	uv0: Vector2,
	uv1: Vector2,
	uv2: Vector2,
	c0: Color,
	c1: Color,
	c2: Color,
	outward_hint: Vector3
) -> void:
	var flip: bool = (v1 - v0).cross(v2 - v0).dot(outward_hint) > 0.0
	st.set_color(c0)
	st.set_uv(uv0)
	st.set_normal(n0)
	st.add_vertex(v0)
	if flip:
		st.set_color(c2)
		st.set_uv(uv2)
		st.set_normal(n2)
		st.add_vertex(v2)
		st.set_color(c1)
		st.set_uv(uv1)
		st.set_normal(n1)
		st.add_vertex(v1)
	else:
		st.set_color(c1)
		st.set_uv(uv1)
		st.set_normal(n1)
		st.add_vertex(v1)
		st.set_color(c2)
		st.set_uv(uv2)
		st.set_normal(n2)
		st.add_vertex(v2)


static func _append_sculpted_tube(
	st: SurfaceTool,
	spine: PackedVector3Array,
	radii: PackedFloat32Array,
	sides: int,
	crest_amp: float,
	crest_waves: float,
	crest_sharp: float,
	flute_amp: float,
	part_id: float,
	ao_min: float,
	dorsal_dir_hint: Vector3 = Vector3(0.0, 0.0, -1.0),
	close_tip: bool = true
) -> void:
	var n_pts: int = spine.size()
	if n_pts < 2:
		return

	var tangents: Array[Vector3] = []
	for i in range(n_pts):
		var tv: Vector3
		if i == 0:
			tv = (spine[1] - spine[0]).normalized()
		elif i == n_pts - 1:
			tv = (spine[n_pts - 1] - spine[n_pts - 2]).normalized()
		else:
			tv = ((spine[i] - spine[i - 1]).normalized() + (spine[i + 1] - spine[i]).normalized()).normalized()
		if tv.length_squared() < 1e-6:
			tv = Vector3.UP
		tangents.append(tv)

	var d_init := (dorsal_dir_hint - tangents[0] * dorsal_dir_hint.dot(tangents[0]))
	if d_init.length_squared() < 1e-4:
		d_init = Vector3.RIGHT.cross(tangents[0])
	var n_vec: Vector3 = d_init.normalized()
	var b_vec: Vector3 = tangents[0].cross(n_vec).normalized()

	var rings_v: Array = []
	var rings_n: Array = []
	var rings_uv: Array = []
	var rings_c: Array = []

	for i in range(n_pts):
		var t: float = float(i) / float(n_pts - 1)
		var tan_i: Vector3 = tangents[i]
		if i > 0:
			var axis: Vector3 = tangents[i - 1].cross(tan_i)
			if axis.length_squared() > 1e-8:
				n_vec = n_vec.rotated(axis.normalized(), tangents[i - 1].angle_to(tan_i))
			n_vec = (n_vec - tan_i * n_vec.dot(tan_i)).normalized()
			b_vec = tan_i.cross(n_vec).normalized()

		var crest_env: float = smoothstep(0.10, 0.24, t) * (1.0 - smoothstep(0.78, 0.95, t))
		var crest_wave: float = pow(0.5 + 0.5 * sin(t * crest_waves * TAU), crest_sharp) if crest_waves > 0.1 else 1.0
		var r_base: float = radii[i]

		var rv: Array[Vector3] = []
		var rn: Array[Vector3] = []
		var ruv: Array[Vector2] = []
		var rc: Array[Color] = []

		for si in range(sides + 1):
			var s_u: float = float(si % sides) / float(sides)
			var ang: float = s_u * TAU
			var c_a: float = cos(ang)
			var s_a: float = sin(ang)
			var dorsal_focus: float = pow(clampf((c_a - 0.35) / 0.65, 0.0, 1.0), 1.45)
			var cw: float = crest_env * crest_wave * dorsal_focus
			var flute: float = 1.0 + flute_amp * sin(ang * 4.0 + t * 2.5)
			var rad: float = r_base * flute + crest_amp * cw
			var dir_r: Vector3 = (n_vec * c_a + b_vec * s_a).normalized()
			rv.append(spine[i] + dir_r * rad)
			rn.append(dir_r)
			ruv.append(Vector2(s_u, t * 4.0))
			var ao_v: float = lerpf(ao_min, 1.0, smoothstep(0.0, 0.30, t)) * (0.88 + 0.12 * maxf(0.0, dir_r.y))
			rc.append(Color(t, cw if crest_amp > 0.001 else 0.0, ao_v, part_id))

		rings_v.append(rv)
		rings_n.append(rn)
		rings_uv.append(ruv)
		rings_c.append(rc)

	for i in range(n_pts - 1):
		var c_mid: Vector3 = 0.5 * (spine[i] + spine[i + 1])
		for si in range(sides):
			var v00: Vector3 = rings_v[i][si]
			var v10: Vector3 = rings_v[i][si + 1]
			var v01: Vector3 = rings_v[i + 1][si]
			var v11: Vector3 = rings_v[i + 1][si + 1]
			var mid: Vector3 = 0.25 * (v00 + v10 + v01 + v11)
			var out_h: Vector3 = (mid - c_mid).normalized()
			_add_tri(st, v00, v01, v11, rings_n[i][si], rings_n[i + 1][si], rings_n[i + 1][si + 1], rings_uv[i][si], rings_uv[i + 1][si], rings_uv[i + 1][si + 1], rings_c[i][si], rings_c[i + 1][si], rings_c[i + 1][si + 1], out_h)
			_add_tri(st, v00, v11, v10, rings_n[i][si], rings_n[i + 1][si + 1], rings_n[i][si + 1], rings_uv[i][si], rings_uv[i + 1][si + 1], rings_uv[i][si + 1], rings_c[i][si], rings_c[i + 1][si + 1], rings_c[i][si + 1], out_h)

	if close_tip:
		var last_p: Vector3 = spine[n_pts - 1]
		var apex: Vector3 = last_p + tangents[n_pts - 1] * maxf(0.02, radii[n_pts - 1] * 0.95)
		var c_tip := Color(1.0, 0.20 if crest_amp > 0.001 else 0.0, 1.0, part_id)
		for si in range(sides):
			var a0: Vector3 = rings_v[n_pts - 1][si]
			var a1: Vector3 = rings_v[n_pts - 1][si + 1]
			_add_tri(st, a0, apex, a1, rings_n[n_pts - 1][si], tangents[n_pts - 1], rings_n[n_pts - 1][si + 1], rings_uv[n_pts - 1][si], Vector2(0.5, 4.0), rings_uv[n_pts - 1][si + 1], rings_c[n_pts - 1][si], c_tip, rings_c[n_pts - 1][si + 1], tangents[n_pts - 1])


static func _append_lotus_petal(
	st: SurfaceTool,
	azimuth: float,
	r_start: float,
	y_start: float,
	r_mid: float,
	y_mid: float,
	r_end: float,
	y_end: float,
	width_max: float,
	cup_in: float,
	part_id: float,
	ao_base: float
) -> void:
	var rad_dir := Vector3(sin(azimuth), 0.0, cos(azimuth))
	var tan_dir := Vector3(cos(azimuth), 0.0, -sin(azimuth))
	var slices: int = 12
	var rows: Array = []

	var eval_ry := func(t: float) -> Vector2:
		var omt: float = 1.0 - t
		var r_v: float = omt * omt * r_start + 2.0 * omt * t * r_mid + t * t * r_end
		var y_v: float = omt * omt * y_start + 2.0 * omt * t * y_mid + t * t * y_end
		return Vector2(r_v, y_v)

	for i in range(slices + 1):
		var t: float = float(i) / float(slices)
		var ry: Vector2 = eval_ry.call(t)
		var ry_n: Vector2 = eval_ry.call(minf(1.0, t + 0.03))
		var ry_p: Vector2 = eval_ry.call(maxf(0.0, t - 0.03))
		var dr_dy: Vector2 = (ry_n - ry_p).normalized()
		var out_ry := Vector2(dr_dy.y, -dr_dy.x)
		var base_out: Vector3 = (rad_dir * out_ry.x + Vector3(0.0, out_ry.y, 0.0)).normalized()

		var w_prof: float = sin(pow(t, 0.62) * PI) * lerpf(0.45, 1.0, smoothstep(0.0, 0.25, t))
		var hw: float = width_max * 0.5 * maxf(0.0, w_prof)
		var cup: float = cup_in * sin(t * PI)

		var center_p: Vector3 = rad_dir * ry.x + Vector3(0.0, ry.y, 0.0) + base_out * (cup * 0.22)
		var left_p: Vector3 = rad_dir * ry.x + Vector3(0.0, ry.y, 0.0) - tan_dir * hw - base_out * (cup * 0.55)
		var right_p: Vector3 = rad_dir * ry.x + Vector3(0.0, ry.y, 0.0) + tan_dir * hw - base_out * (cup * 0.55)

		var nc: Vector3 = base_out
		var nl: Vector3 = (base_out - tan_dir * 0.34).normalized()
		var nr: Vector3 = (base_out + tan_dir * 0.34).normalized()
		var ao_v: float = lerpf(ao_base, 1.0, smoothstep(0.0, 0.45, t))

		rows.append({
			"t": t,
			"l": left_p, "c": center_p, "r": right_p,
			"nl": nl, "nc": nc, "nr": nr,
			"out_h": base_out,
			"col": Color(t, 0.0, ao_v, part_id)
		})

	for i in range(slices):
		var a: Dictionary = rows[i]
		var b: Dictionary = rows[i + 1]
		var t0: float = a["t"]
		var t1: float = b["t"]
		var hint: Vector3 = (a["out_h"] + b["out_h"]).normalized()
		if i == slices - 1:
			_add_tri(st, a["l"], b["c"], a["c"], a["nl"], b["nc"], a["nc"], Vector2(0.0, t0), Vector2(0.5, t1), Vector2(0.5, t0), a["col"], b["col"], a["col"], hint)
			_add_tri(st, a["c"], b["c"], a["r"], a["nc"], b["nc"], a["nr"], Vector2(0.5, t0), Vector2(0.5, t1), Vector2(1.0, t0), a["col"], b["col"], a["col"], hint)
		else:
			_add_tri(st, a["l"], b["l"], b["c"], a["nl"], b["nl"], b["nc"], Vector2(0.0, t0), Vector2(0.0, t1), Vector2(0.5, t1), a["col"], b["col"], b["col"], hint)
			_add_tri(st, a["l"], b["c"], a["c"], a["nl"], b["nc"], a["nc"], Vector2(0.0, t0), Vector2(0.5, t1), Vector2(0.5, t0), a["col"], b["col"], a["col"], hint)
			_add_tri(st, a["c"], b["c"], b["r"], a["nc"], b["nc"], b["nr"], Vector2(0.5, t0), Vector2(0.5, t1), Vector2(1.0, t1), a["col"], b["col"], b["col"], hint)
			_add_tri(st, a["c"], b["r"], a["r"], a["nc"], b["nr"], a["nr"], Vector2(0.5, t0), Vector2(1.0, t1), Vector2(1.0, t0), a["col"], b["col"], a["col"], hint)


static func _append_smooth_sphere_orb(
	st: SurfaceTool,
	center: Vector3,
	radii: Vector3,
	rings_c: int,
	segs_c: int,
	part_id: float
) -> void:
	var grid_v: Array = []
	var grid_n: Array = []
	for ri in range(rings_c + 1):
		var phi: float = (float(ri) / float(rings_c)) * PI
		var rv: Array[Vector3] = []
		var rn: Array[Vector3] = []
		for si in range(segs_c + 1):
			var theta: float = (float(si % segs_c) / float(segs_c)) * TAU
			var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			rv.append(center + Vector3(dir.x * radii.x, dir.y * radii.y, dir.z * radii.z))
			rn.append(dir.normalized())
		grid_v.append(rv)
		grid_n.append(rn)
	var col := Color(0.95, 0.0, 1.0, part_id)
	for ri in range(rings_c):
		for si in range(segs_c):
			var v00: Vector3 = grid_v[ri][si]
			var v10: Vector3 = grid_v[ri][si + 1]
			var v01: Vector3 = grid_v[ri + 1][si]
			var v11: Vector3 = grid_v[ri + 1][si + 1]
			var n00: Vector3 = grid_n[ri][si]
			var n10: Vector3 = grid_n[ri][si + 1]
			var n01: Vector3 = grid_n[ri + 1][si]
			var n11: Vector3 = grid_n[ri + 1][si + 1]
			var out_h: Vector3 = (n00 + n10 + n01 + n11).normalized()
			if ri < rings_c - 1:
				_add_tri(st, v00, v01, v11, n00, n01, n11, Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5), col, col, col, out_h)
			if ri > 0:
				_add_tri(st, v00, v11, v10, n00, n11, n10, Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5), col, col, col, out_h)


static func _append_compact_roots(st: SurfaceTool, count: int, reach: float, start_r: float) -> void:
	for i in range(count):
		var ang: float = float(i) * (TAU / float(count)) + 0.30
		var sp := PackedVector3Array()
		var rads := PackedFloat32Array()
		var steps: int = 8
		for k in range(steps):
			var t: float = float(k) / float(steps - 1)
			var curl_a: float = ang + sin(t * 2.2) * 0.45
			var d := Vector3(sin(curl_a), 0.0, cos(curl_a))
			var y: float = lerpf(0.18, -0.10, pow(t, 1.1)) + sin(t * PI) * 0.08
			sp.append(Vector3(0.0, y, 0.0) + d * lerpf(0.16, reach, t))
			rads.append(lerpf(start_r, start_r * 0.25, pow(t, 0.8)))
		_append_sculpted_tube(st, sp, rads, 8, 0.0, 0.0, 1.0, 0.02, 0.0, 0.78, Vector3.UP, false)


static func _make_hook_spine(height: float, curl_strength: float, spiral_turns: float, steps: int) -> PackedVector3Array:
	var sp := PackedVector3Array()
	for i in range(steps):
		var u: float = float(i) / float(maxi(1, steps - 1))
		var tip_curl: float = clampf((u - 0.50) / 0.50, 0.0, 1.0)
		var z_prog: float = clampf((u - 0.22) / 0.78, 0.0, 1.0)
		var y: float = height * (sin(u * 2.25) * 0.78 + 0.22 * u - pow(tip_curl, 1.45) * (0.36 * curl_strength))
		var z: float = height * (-0.28 * sin(u * PI * 0.82) + pow(z_prog, 1.50) * 0.58)
		var x: float = sin(u * PI * 1.25) * (0.28 * height * curl_strength * 0.35)
		if spiral_turns > 0.05 and u > 0.75:
			var st_u: float = (u - 0.75) / 0.25
			var s_ang: float = st_u * spiral_turns * PI
			z -= height * 0.16 * sin(s_ang)
			y -= height * 0.10 * (1.0 - cos(s_ang))
		sp.append(Vector3(x, maxf(0.02, y), z))
	return sp


static func _make_hook_radii(steps: int, r_base: float, r_tip: float) -> PackedFloat32Array:
	var arr := PackedFloat32Array()
	for i in range(steps):
		var u: float = float(i) / float(maxi(1, steps - 1))
		var base_flare: float = 1.0 + 0.32 * pow(clampf(1.0 - u / 0.10, 0.0, 1.0), 2.0)
		var mid_swell: float = 1.0 + 0.12 * sin(u * PI)
		arr.append(lerpf(r_base, r_tip, pow(u, 0.85)) * base_flare * mid_swell)
	return arr


static func get_whip_unit_mesh() -> ArrayMesh:
	if _whip_unit_mesh != null:
		return _whip_unit_mesh

	var rings: int = 36
	var sides: int = 16
	var wave_count: float = 5.0
	var sharp_pow: float = 1.5

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ring_pos: Array = []
	var ring_nrm: Array = []
	var ring_uv: Array = []
	var ring_col: Array = []

	for ri in range(rings + 1):
		var u: float = float(ri) / float(rings)
		var env: float = smoothstep(0.10, 0.24, u) * (1.0 - smoothstep(0.76, 0.94, u))
		var wave_v: float = pow(0.5 + 0.5 * sin(u * wave_count * TAU), sharp_pow)
		var rp: Array[Vector3] = []
		var rn: Array[Vector3] = []
		var ruv: Array[Vector2] = []
		var rc: Array[Color] = []

		for si in range(sides + 1):
			var s_u: float = float(si % sides) / float(sides)
			var theta: float = s_u * TAU
			var cx: float = cos(theta)
			var cz: float = sin(theta)
			var socket_flare: float = 1.0 + 0.24 * pow(clampf(1.0 - u / 0.09, 0.0, 1.0), 2.0)
			var ridge_angle_w: float = pow(clampf((cz - 0.30) / 0.70, 0.0, 1.0), 1.4)
			var crest_mask: float = env * wave_v * ridge_angle_w
			var flute: float = 0.5 + 0.5 * sin(theta * 4.0)
			var tip_mask: float = smoothstep(0.72, 1.0, u)

			rp.append(Vector3(cx * socket_flare, u, cz * socket_flare))
			rn.append(Vector3(cx, 0.0, cz).normalized())
			ruv.append(Vector2(s_u, u * 4.0))
			rc.append(Color(u, crest_mask, flute, tip_mask))

		ring_pos.append(rp)
		ring_nrm.append(rn)
		ring_uv.append(ruv)
		ring_col.append(rc)

	for ri in range(rings):
		var y_mid: float = (float(ri) + 0.5) / float(rings)
		for si in range(sides):
			var v00: Vector3 = ring_pos[ri][si]
			var v10: Vector3 = ring_pos[ri][si + 1]
			var v01: Vector3 = ring_pos[ri + 1][si]
			var v11: Vector3 = ring_pos[ri + 1][si + 1]
			var mid: Vector3 = 0.25 * (v00 + v10 + v01 + v11)
			var out_h: Vector3 = (mid - Vector3(0.0, y_mid, 0.0)).normalized()
			_add_tri(st, v00, v01, v11, ring_nrm[ri][si], ring_nrm[ri + 1][si], ring_nrm[ri + 1][si + 1], ring_uv[ri][si], ring_uv[ri + 1][si], ring_uv[ri + 1][si + 1], ring_col[ri][si], ring_col[ri + 1][si], ring_col[ri + 1][si + 1], out_h)
			_add_tri(st, v00, v11, v10, ring_nrm[ri][si], ring_nrm[ri + 1][si + 1], ring_nrm[ri][si + 1], ring_uv[ri][si], ring_uv[ri + 1][si + 1], ring_uv[ri][si + 1], ring_col[ri][si], ring_col[ri + 1][si + 1], ring_col[ri][si + 1], out_h)

	var apex := Vector3(0.0, 1.0, 0.0)
	var c_apex := Color(1.0, 0.0, 0.5, 1.0)
	for si in range(sides):
		var a0: Vector3 = ring_pos[rings][si]
		var a1: Vector3 = ring_pos[rings][si + 1]
		_add_tri(st, a0, apex, a1, ring_nrm[rings][si], Vector3.UP, ring_nrm[rings][si + 1], ring_uv[rings][si], Vector2(0.5, 4.0), ring_uv[rings][si + 1], ring_col[rings][si], c_apex, ring_col[rings][si + 1], Vector3.UP)

	_whip_unit_mesh = st.commit()
	return _whip_unit_mesh


static func get_spawner_vine_mesh() -> ArrayMesh:
	if _spawner_mesh != null:
		return _spawner_mesh
	var sp_st := SurfaceTool.new()
	sp_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sp_pts: PackedVector3Array = _make_hook_spine(3.55, 1.0, 0.22, 34)
	var sp_rads: PackedFloat32Array = _make_hook_radii(34, 0.48, 0.07)
	_append_sculpted_tube(sp_st, sp_pts, sp_rads, 16, 0.11, 4.5, 1.5, 0.03, 0.0, 0.78, Vector3(0.0, 0.0, -1.0), true)
	_append_compact_roots(sp_st, 4, 0.94, 0.18)
	for l_i in range(4):
		var ang: float = float(l_i) * (TAU / 4.0) + 0.40
		_append_lotus_petal(sp_st, ang, 0.34, 0.14, 0.74, 0.42, 0.86, 0.34, 0.56, 0.10, 0.5, 0.82)
	_spawner_mesh = sp_st.commit()
	return _spawner_mesh


static func _build_briarbloom_boss_mesh(is_closed: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var bulb_sp := PackedVector3Array([
		Vector3(0.0, -0.05, 0.0),
		Vector3(0.0, 0.24, 0.0),
		Vector3(0.0, 0.58, 0.0),
		Vector3(0.0, 0.90, 0.0),
		Vector3(0.0, 1.12, 0.0)
	])
	var bulb_rads := PackedFloat32Array([0.68, 0.94, 1.02, 0.92, 0.68])
	_append_sculpted_tube(st, bulb_sp, bulb_rads, 18, 0.0, 0.0, 1.0, 0.025, 0.0, 0.78, Vector3(0.0, 0.0, -1.0), false)
	_append_compact_roots(st, 5, 1.06, 0.20)

	if is_closed:
		_append_smooth_sphere_orb(st, Vector3(0.0, 1.15, 0.0), Vector3(0.32, 0.34, 0.32), 10, 14, 1.0)
	else:
		_append_smooth_sphere_orb(st, Vector3(0.0, 1.28, 0.0), Vector3(0.58, 0.52, 0.58), 12, 18, 1.0)

	for i in range(6):
		var a_out: float = float(i) * (TAU / 6.0) + 0.26
		var a_in: float = a_out + (TAU / 12.0)
		if is_closed:
			_append_lotus_petal(st, a_out, 0.88, 0.38, 1.05, 1.22, 0.02, 2.00, 0.94, 0.10, 0.5, 0.84)
			_append_lotus_petal(st, a_in, 0.78, 0.54, 0.94, 1.32, 0.02, 2.08, 0.82, 0.10, 0.5, 0.88)
		else:
			_append_lotus_petal(st, a_out, 0.78, 0.56, 1.14, 0.92, 1.12, 1.20, 0.70, 0.14, 0.5, 0.82)
			_append_lotus_petal(st, a_in, 0.60, 0.86, 1.06, 1.22, 1.08, 1.48, 0.62, 0.14, 0.5, 0.86)

	return st.commit()


static func get_briarbloom_open_mesh() -> ArrayMesh:
	if _boss_open_mesh != null:
		return _boss_open_mesh
	_boss_open_mesh = _build_briarbloom_boss_mesh(false)
	return _boss_open_mesh


static func get_briarbloom_closed_mesh() -> ArrayMesh:
	if _boss_closed_mesh != null:
		return _boss_closed_mesh
	_boss_closed_mesh = _build_briarbloom_boss_mesh(true)
	return _boss_closed_mesh


static func get_vine_barrier_unit_mesh() -> ArrayMesh:
	if _barrier_unit_mesh != null:
		return _barrier_unit_mesh
	var bar_st := SurfaceTool.new()
	bar_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arch_xs: Array[float] = [-1.20, -0.38, 0.44, 1.22]
	var arch_hs: Array[float] = [1.45, 1.85, 1.72, 1.38]
	for a_i in range(4):
		var ax: float = arch_xs[a_i]
		var ah: float = arch_hs[a_i]
		var z_off: float = 0.16 if (a_i % 2 == 0) else -0.16
		var a_sp := PackedVector3Array()
		var a_r := PackedFloat32Array()
		for k in range(22):
			var kt: float = float(k) / 21.0
			var theta: float = kt * PI
			var px: float = ax + cos(theta) * (0.58 if a_i % 2 == 0 else -0.58)
			var py: float = sin(theta) * ah - 0.06
			var pz: float = z_off + sin(theta) * (0.28 if a_i % 2 == 0 else -0.28)
			a_sp.append(Vector3(px, py, pz))
			a_r.append(lerpf(0.21, 0.16, sin(kt * PI)) * (0.88 + 0.24 * sin(kt * PI)))
		_append_sculpted_tube(bar_st, a_sp, a_r, 12, 0.0, 2.0, 1.0, 0.02, 0.0, 0.82, Vector3.UP, false)
	_barrier_unit_mesh = bar_st.commit()
	return _barrier_unit_mesh
