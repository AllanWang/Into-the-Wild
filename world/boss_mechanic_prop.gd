class_name BossMechanicProp
extends StaticBody3D

## Interactive 3D Boss Arena Prop supporting:
## - BASALT_PILLAR: Solid destructible lava pillar (shatters boss Monolith Armor on Bull-Rush impact)
## - VINE_SPAWNER: Coiled briar vine pillar spawning verdant swarmers while Briarbloom Matriarch stays impervious
## - SPORE_SAC: Swelling toxic pod that pops harmlessly if focused or erupts room-wide at 4.5s
## - ICE_OBELISK: Solid crystalline pillar casting a safe Whiteout shelter shadow & shattering on Lance/Dash
## - SLAM_VINE: Temporary Illaoi-style briar lash stalk that erupts near a player, winds up, and slams forward

enum PropKind {
	BASALT_PILLAR = 0,
	VINE_SPAWNER = 1,
	SPORE_SAC = 2,
	ICE_OBELISK = 3,
	SLAM_VINE = 4
}

const HazardScript = preload("res://world/enemy_hazard_effect.gd")
const WoodyBriarScript = preload("res://world/woody_briar_visuals.gd")
const OVERHEAD_BAR_SHADER: Shader = preload("res://shaders/OverheadBar.gdshader")
const HAZARD_SHADER: Shader = preload("res://shaders/EnemyHazard.gdshader")

signal prop_destroyed(prop: BossMechanicProp, was_player_cleared: bool)
signal pillar_impacted(prop: BossMechanicProp, shattered: bool)
signal obelisk_shattered(prop: BossMechanicProp, world_pos: Vector3)
signal spore_detonated(prop: BossMechanicProp, world_pos: Vector3)
signal vine_spawn_requested(prop: BossMechanicProp, world_pos: Vector3)

var prop_kind: int = PropKind.BASALT_PILLAR
var anchor_index: int = -1
var _boss_node: Node3D = null
var _players_root: Node3D = null
var _is_cleaned_up: bool = false
var _elapsed: float = 0.0

# Pillar durability
var _durability: int = 2
var _max_durability: int = 2

# Vine / Spore gameplay timers
var spawn_interval: float = 2.8
var _ability_timer: float = 2.0
var _fuse_timer: float = 0.0
var _fuse_duration: float = 4.5
var _hit_flash_timer: float = 0.0
var _slam_state: int = 0
var _slam_timer: float = 0.0
var _slam_duration: float = 1.0
var _slam_target_reach: float = 20.6
var _slam_target_width: float = 2.6
var _target_slam_yaw: float = 0.0
var _slam_yaw_initialized: bool = false
var _last_slam_phase: float = 0.0
var _auto_retract_after_slam: bool = false
var _emerge_t: float = 1.0
var _spawner_pulse_t: float = 0.0
var _retracting: bool = false
var _death_retracting: bool = false
var _retract_timer: float = 0.0

# Components
var health_comp: HealthComponent = null
var hurtbox_comp: HurtboxComponent = null
var _body_col: CollisionShape3D = null
var _hurt_col: CollisionShape3D = null

# Visuals
var _visual_root: Node3D = null
var _main_mesh: MeshInstance3D = null
var _accent_mesh: MeshInstance3D = null
var _spawner_vine_mesh: MeshInstance3D = null
var _spawner_contact_shadow: MeshInstance3D = null
var _slam_pivot: Node3D = null
var _slam_whip_mesh: MeshInstance3D = null
var _slam_whip_mat: ShaderMaterial = null
var _slam_contact_shadow: MeshInstance3D = null
var _ring_disc: MeshInstance3D = null
var _shelter_pivot: Node3D = null
var _shelter_mesh: MeshInstance3D = null
var _hp_bar_root: Node3D = null
var _hp_fill_mesh: MeshInstance3D = null
var _hp_bar_mat: ShaderMaterial = null
var _ring_mat: ShaderMaterial = null
var _main_mat_normal: StandardMaterial3D = null

static var _mesh_hex_pillar: CylinderMesh = null
static var _mesh_ice_spire: CylinderMesh = null
static var _mesh_sac: SphereMesh = null
static var _mesh_torus_band: TorusMesh = null
static var _mesh_floor_plane: PlaneMesh = null
static var _mesh_shelter_plane: PlaneMesh = null
static var _mesh_hp_quad: QuadMesh = null

static var _mat_basalt: StandardMaterial3D = null
static var _mat_basalt_cracked: StandardMaterial3D = null
static var _mat_magma_glow: StandardMaterial3D = null
static var _mat_spore: StandardMaterial3D = null
static var _mat_ice: StandardMaterial3D = null
static var _mat_ice_core: StandardMaterial3D = null
static var _mat_shelter: StandardMaterial3D = null
static var _mat_hit_flash: StandardMaterial3D = null
static var _base_hp_bar_mat: ShaderMaterial = null


static func _ensure_shared() -> void:
	if _mesh_hex_pillar != null:
		return

	_mesh_hex_pillar = CylinderMesh.new()
	_mesh_hex_pillar.top_radius = 1.02
	_mesh_hex_pillar.bottom_radius = 1.18
	_mesh_hex_pillar.height = 3.5
	_mesh_hex_pillar.radial_segments = 6

	_mesh_ice_spire = CylinderMesh.new()
	_mesh_ice_spire.top_radius = 0.08
	_mesh_ice_spire.bottom_radius = 0.96
	_mesh_ice_spire.height = 3.3
	_mesh_ice_spire.radial_segments = 5

	_mesh_sac = SphereMesh.new()
	_mesh_sac.radius = 0.65
	_mesh_sac.height = 1.3
	_mesh_sac.radial_segments = 14
	_mesh_sac.rings = 10

	_mesh_torus_band = TorusMesh.new()
	_mesh_torus_band.inner_radius = 1.02
	_mesh_torus_band.outer_radius = 1.24
	_mesh_torus_band.rings = 18
	_mesh_torus_band.ring_segments = 6

	_mesh_floor_plane = PlaneMesh.new()
	_mesh_floor_plane.size = Vector2(2.0, 2.0)

	_mesh_shelter_plane = PlaneMesh.new()
	_mesh_shelter_plane.size = Vector2(2.8, 9.5)

	_mesh_hp_quad = QuadMesh.new()
	_mesh_hp_quad.size = Vector2(1.0, 1.0)

	_mat_basalt = _make_toon_mat(Color(0.20, 0.17, 0.21), Color(0.28, 0.10, 0.04), 0.55)
	_mat_basalt_cracked = _make_toon_mat(Color(0.32, 0.18, 0.16), Color(0.95, 0.36, 0.08), 1.35)
	_mat_magma_glow = _make_unshaded_mat(Color(1.0, 0.56, 0.16, 0.95), false)
	_mat_spore = _make_toon_mat(Color(0.48, 0.94, 0.34), Color(0.26, 0.55, 0.12), 1.15)
	_mat_ice = _make_toon_mat(Color(0.68, 0.94, 1.0), Color(0.18, 0.54, 0.78), 0.90)
	_mat_ice_core = _make_unshaded_mat(Color(0.56, 0.94, 1.0, 0.92), false)
	_mat_shelter = _make_unshaded_mat(Color(0.14, 0.82, 0.98, 0.34), true)
	_mat_hit_flash = _make_unshaded_mat(Color(1.0, 0.98, 0.92, 1.0), false)

	_base_hp_bar_mat = ShaderMaterial.new()
	_base_hp_bar_mat.shader = OVERHEAD_BAR_SHADER
	_base_hp_bar_mat.set_shader_parameter("fill_color", Color(0.96, 0.32, 0.38, 0.96))
	_base_hp_bar_mat.set_shader_parameter("bg_color", Color(0.05, 0.07, 0.11, 0.86))
	_base_hp_bar_mat.set_shader_parameter("border_color", Color(0.92, 0.89, 0.84, 0.38))


static func _make_toon_mat(albedo: Color, emission: Color, emit_energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.albedo_color = albedo
	mat.roughness = 0.35
	mat.emission_enabled = true
	mat.emission = emission
	mat.emission_energy_multiplier = emit_energy
	return mat


static func _make_unshaded_mat(col: Color, alpha_blend: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	if alpha_blend:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _shadow_mode() -> GeometryInstance3D.ShadowCastingSetting:
	return GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if OS.has_feature("web") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _init() -> void:
	_ensure_shared()
	collision_layer = 1
	collision_mask = 0


func _ensure_nodes() -> void:
	if _visual_root != null:
		return

	_body_col = CollisionShape3D.new()
	_body_col.name = "CollisionShape3D"
	var body_cyl := CylinderShape3D.new()
	body_cyl.radius = 1.0
	body_cyl.height = 3.2
	_body_col.shape = body_cyl
	_body_col.position = Vector3(0.0, 1.6, 0.0)
	add_child(_body_col)

	health_comp = HealthComponent.new()
	health_comp.name = "HealthComponent"
	add_child(health_comp)
	health_comp.health_changed.connect(_on_health_changed)
	health_comp.died.connect(_on_died)

	hurtbox_comp = HurtboxComponent.new()
	hurtbox_comp.name = "HurtboxComponent"
	hurtbox_comp.health_component = health_comp
	_hurt_col = CollisionShape3D.new()
	_hurt_col.name = "CollisionShape3D"
	var hurt_cyl := CylinderShape3D.new()
	hurt_cyl.radius = 0.9
	hurt_cyl.height = 2.6
	_hurt_col.shape = hurt_cyl
	_hurt_col.position = Vector3(0.0, 1.3, 0.0)
	hurtbox_comp.add_child(_hurt_col)
	add_child(hurtbox_comp)

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	_main_mesh = MeshInstance3D.new()
	_main_mesh.name = "MainMesh"
	_main_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(_main_mesh)

	_accent_mesh = MeshInstance3D.new()
	_accent_mesh.name = "AccentMesh"
	_accent_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(_accent_mesh)

	_spawner_vine_mesh = MeshInstance3D.new()
	_spawner_vine_mesh.name = "SpawnerVineMesh"
	_spawner_vine_mesh.mesh = WoodyBriarScript.get_spawner_vine_mesh()
	_spawner_vine_mesh.material_override = WoodyBriarScript.get_matte_vine_material()
	_spawner_vine_mesh.cast_shadow = _shadow_mode()
	_spawner_vine_mesh.visible = false
	_visual_root.add_child(_spawner_vine_mesh)

	_spawner_contact_shadow = MeshInstance3D.new()
	_spawner_contact_shadow.name = "SpawnerContactShadow"
	_spawner_contact_shadow.mesh = WoodyBriarScript.get_contact_shadow_mesh()
	_spawner_contact_shadow.material_override = WoodyBriarScript.get_contact_shadow_material()
	_spawner_contact_shadow.position = Vector3(0.0, 0.03, 0.0)
	_spawner_contact_shadow.scale = Vector3(2.1, 1.0, 2.1)
	_spawner_contact_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spawner_contact_shadow.visible = false
	_visual_root.add_child(_spawner_contact_shadow)

	_slam_pivot = Node3D.new()
	_slam_pivot.name = "SlamPivot"
	_slam_pivot.position = Vector3.ZERO
	_slam_pivot.visible = false
	_visual_root.add_child(_slam_pivot)

	_slam_whip_mat = WoodyBriarScript.create_matte_whip_material()
	_slam_whip_mesh = MeshInstance3D.new()
	_slam_whip_mesh.name = "SlamWhipMesh"
	_slam_whip_mesh.mesh = WoodyBriarScript.get_whip_unit_mesh()
	_slam_whip_mesh.material_override = _slam_whip_mat
	_slam_whip_mesh.custom_aabb = AABB(Vector3(-4.0, -2.0, -6.0), Vector3(8.0, 12.0, 32.0))
	_slam_whip_mesh.cast_shadow = _shadow_mode()
	_slam_pivot.add_child(_slam_whip_mesh)

	_slam_contact_shadow = MeshInstance3D.new()
	_slam_contact_shadow.name = "SlamContactShadow"
	_slam_contact_shadow.mesh = WoodyBriarScript.get_contact_shadow_mesh()
	_slam_contact_shadow.material_override = WoodyBriarScript.get_contact_shadow_material()
	_slam_contact_shadow.position = Vector3(0.0, 0.03, 0.0)
	_slam_contact_shadow.scale = Vector3(1.6, 1.0, 1.6)
	_slam_contact_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slam_pivot.add_child(_slam_contact_shadow)

	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = HAZARD_SHADER
	_ring_mat.set_shader_parameter("inner_ratio", 0.0)
	_ring_mat.set_shader_parameter("hazard_stage", 0)
	_ring_mat.set_shader_parameter("fade_out", 1.0)

	_ring_disc = MeshInstance3D.new()
	_ring_disc.name = "FloorRingDisc"
	_ring_disc.mesh = _mesh_floor_plane
	_ring_disc.material_override = _ring_mat
	_ring_disc.position = Vector3(0.0, 0.04, 0.0)
	_ring_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_disc.visible = false
	add_child(_ring_disc)

	_shelter_pivot = Node3D.new()
	_shelter_pivot.name = "ShelterPivot"
	_shelter_pivot.visible = false
	add_child(_shelter_pivot)

	_shelter_mesh = MeshInstance3D.new()
	_shelter_mesh.name = "ShelterShadowMesh"
	_shelter_mesh.mesh = _mesh_shelter_plane
	_shelter_mesh.material_override = _mat_shelter
	_shelter_mesh.position = Vector3(0.0, 0.042, 4.9)
	_shelter_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shelter_pivot.add_child(_shelter_mesh)

	_hp_bar_root = Node3D.new()
	_hp_bar_root.name = "HPBarRoot"
	_hp_bar_root.position = Vector3(0.0, 2.9, 0.0)
	_hp_bar_root.visible = false
	add_child(_hp_bar_root)

	_hp_bar_mat = _base_hp_bar_mat.duplicate() as ShaderMaterial
	_hp_fill_mesh = MeshInstance3D.new()
	_hp_fill_mesh.name = "HPFill"
	_hp_fill_mesh.mesh = _mesh_hp_quad
	_hp_fill_mesh.material_override = _hp_bar_mat
	_hp_fill_mesh.scale = Vector3(1.25, 0.11, 1.0)
	_hp_fill_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar_root.add_child(_hp_fill_mesh)


func configure(
	p_kind: int,
	p_pos: Vector3,
	p_boss: Node3D,
	p_players_root: Node3D,
	p_hp: float = 100.0,
	p_anchor_idx: int = -1
) -> void:
	_ensure_shared()
	_ensure_nodes()
	prop_kind = p_kind
	anchor_index = p_anchor_idx
	_boss_node = p_boss
	_players_root = p_players_root
	_is_cleaned_up = false
	_elapsed = 0.0
	_hit_flash_timer = 0.0
	_fuse_timer = 0.0
	spawn_interval = 2.8
	_ability_timer = 1.4 + float(maxi(0, p_anchor_idx) % 5) * 0.45
	_slam_state = 0
	_slam_timer = 0.0
	_slam_duration = 1.0
	_slam_target_reach = 20.6
	_slam_target_width = 2.6
	_slam_yaw_initialized = false
	_last_slam_phase = 0.0
	_auto_retract_after_slam = false
	_emerge_t = 1.0
	_spawner_pulse_t = 0.0
	_retracting = false
	_death_retracting = false
	_retract_timer = 0.0

	global_position = Vector3(p_pos.x, 0.0, p_pos.z)
	if is_inside_tree():
		reset_physics_interpolation()

	_spawner_vine_mesh.visible = false
	_spawner_vine_mesh.material_override = WoodyBriarScript.get_matte_vine_material()
	_spawner_vine_mesh.rotation = Vector3.ZERO
	_spawner_contact_shadow.visible = false
	_slam_pivot.visible = false
	_slam_pivot.position = Vector3.ZERO
	_slam_pivot.rotation = Vector3.ZERO
	_slam_whip_mesh.cast_shadow = _shadow_mode()
	_slam_contact_shadow.visible = true
	_ring_disc.visible = false
	_shelter_pivot.visible = false
	_hp_bar_root.visible = false
	_visual_root.scale = Vector3.ONE
	_visual_root.position = Vector3.ZERO
	_visual_root.rotation = Vector3.ZERO

	var is_targetable: bool = false
	var body_cyl: CylinderShape3D = _body_col.shape as CylinderShape3D
	var hurt_cyl: CylinderShape3D = _hurt_col.shape as CylinderShape3D

	match prop_kind:
		PropKind.BASALT_PILLAR:
			_durability = 2
			_max_durability = 2
			collision_layer = 1
			body_cyl.radius = 1.15
			body_cyl.height = 3.5
			_body_col.position = Vector3(0.0, 1.75, 0.0)
			_body_col.set_deferred("disabled", false)
			_main_mesh.visible = true
			_main_mesh.mesh = _mesh_hex_pillar
			_main_mesh.position = Vector3(0.0, 1.75, 0.0)
			_main_mesh.scale = Vector3.ONE
			_main_mat_normal = _mat_basalt
			_main_mesh.material_override = _mat_basalt
			_accent_mesh.mesh = _mesh_torus_band
			_accent_mesh.material_override = _mat_magma_glow
			_accent_mesh.position = Vector3(0.0, 1.85, 0.0)
			_accent_mesh.rotation_degrees = Vector3.ZERO
			_accent_mesh.scale = Vector3(1.06, 1.0, 1.06)
			_accent_mesh.visible = true

		PropKind.VINE_SPAWNER:
			is_targetable = true
			collision_layer = 4
			body_cyl.radius = 0.92
			body_cyl.height = 3.8
			_body_col.position = Vector3(0.0, 1.9, 0.0)
			_body_col.set_deferred("disabled", false)
			hurt_cyl.radius = 1.15
			hurt_cyl.height = 4.0
			_hurt_col.position = Vector3(0.0, 2.0, 0.0)
			_main_mesh.visible = false
			_accent_mesh.visible = false
			_spawner_vine_mesh.material_override = WoodyBriarScript.get_matte_vine_material()
			_spawner_vine_mesh.rotation.y = float(maxi(0, anchor_index)) * 1.25
			_spawner_vine_mesh.visible = true
			_spawner_contact_shadow.visible = true
			_ring_mat.set_shader_parameter("hazard_color", Color(0.28, 0.94, 0.38, 1.0))
			_ring_mat.set_shader_parameter("border_danger_color", Color(0.86, 1.0, 0.34, 1.0))
			_ring_mat.set_shader_parameter("progress", 0.0)
			_ring_disc.scale = Vector3(3.0, 1.0, 3.0)
			_ring_disc.visible = true
			_hp_bar_root.position = Vector3(0.0, 4.65, 0.0)

		PropKind.SPORE_SAC:
			is_targetable = true
			_fuse_duration = 4.5
			collision_layer = 4
			body_cyl.radius = 0.68
			body_cyl.height = 1.6
			_body_col.position = Vector3(0.0, 0.8, 0.0)
			_body_col.set_deferred("disabled", false)
			hurt_cyl.radius = 0.85
			hurt_cyl.height = 1.8
			_hurt_col.position = Vector3(0.0, 0.9, 0.0)
			_main_mesh.visible = true
			_main_mesh.mesh = _mesh_sac
			_main_mesh.position = Vector3(0.0, 0.85, 0.0)
			_main_mesh.scale = Vector3.ONE * 0.65
			_main_mat_normal = _mat_spore
			_main_mesh.material_override = _mat_spore
			_accent_mesh.visible = false
			_ring_mat.set_shader_parameter("hazard_color", Color(0.42, 0.98, 0.44, 1.0))
			_ring_mat.set_shader_parameter("border_danger_color", Color(1.0, 0.22, 0.34, 1.0))
			_ring_mat.set_shader_parameter("progress", 0.0)
			_ring_disc.scale = Vector3(7.2, 1.0, 7.2)
			_ring_disc.visible = true
			_hp_bar_root.position = Vector3(0.0, 2.25, 0.0)

		PropKind.ICE_OBELISK:
			collision_layer = 1
			body_cyl.radius = 0.95
			body_cyl.height = 3.3
			_body_col.position = Vector3(0.0, 1.65, 0.0)
			_body_col.set_deferred("disabled", false)
			_main_mesh.visible = true
			_main_mesh.mesh = _mesh_ice_spire
			_main_mesh.position = Vector3(0.0, 1.65, 0.0)
			_main_mesh.scale = Vector3.ONE
			_main_mat_normal = _mat_ice
			_main_mesh.material_override = _mat_ice
			_accent_mesh.mesh = _mesh_torus_band
			_accent_mesh.material_override = _mat_ice_core
			_accent_mesh.position = Vector3(0.0, 1.25, 0.0)
			_accent_mesh.rotation_degrees = Vector3.ZERO
			_accent_mesh.scale = Vector3(0.76, 1.0, 0.76)
			_accent_mesh.visible = true

		PropKind.SLAM_VINE:
			is_targetable = false
			collision_layer = 0
			_body_col.set_deferred("disabled", true)
			_main_mesh.visible = false
			_accent_mesh.visible = false
			_slam_pivot.visible = true
			_slam_pivot.position = Vector3.ZERO
			_emerge_t = 0.0
			if _slam_whip_mat:
				_slam_whip_mat.set_shader_parameter("slam_phase", 0.0)
				_slam_whip_mat.set_shader_parameter("emerge_t", 0.0)
				_slam_whip_mat.set_shader_parameter("retract_t", 0.0)
				_slam_whip_mat.set_shader_parameter("slam_reach", _slam_target_reach)
				_slam_whip_mat.set_shader_parameter("slam_width", _slam_target_width)
			_ring_mat.set_shader_parameter("hazard_color", Color(0.32, 0.96, 0.42, 1.0))
			_ring_mat.set_shader_parameter("border_danger_color", Color(1.0, 0.22, 0.30, 1.0))
			_ring_mat.set_shader_parameter("progress", 0.15)
			_ring_disc.scale = Vector3(1.65, 1.0, 1.65)
			_ring_disc.visible = true

	if is_targetable:
		if not is_in_group("active_enemies"):
			add_to_group("active_enemies")
		hurtbox_comp.set_active_deferred(true)
		health_comp.setup_max_health(maxf(10.0, p_hp))
		if _hp_bar_mat:
			_hp_bar_mat.set_shader_parameter("fill_ratio", 1.0)
		_hp_bar_root.visible = true
	else:
		if is_in_group("active_enemies"):
			remove_from_group("active_enemies")
		hurtbox_comp.set_active_deferred(false)
		_hp_bar_root.visible = false

	set_process(true)


func is_targetable_prop() -> bool:
	if _is_cleaned_up or _retracting or _death_retracting:
		return false
	return (
		prop_kind == PropKind.VINE_SPAWNER
		or prop_kind == PropKind.SPORE_SAC
	)


func apply_combat_hit(
	raw_damage: float,
	hit_dir: Vector3,
	_proc_coeff: float,
	_shooter_stats: Object,
	_attacker_pos: Vector3 = Vector3.INF
) -> void:
	if _is_cleaned_up or not is_targetable_prop():
		return
	if health_comp == null or health_comp.is_dead:
		return
	_hit_flash_timer = 0.08
	if prop_kind == PropKind.VINE_SPAWNER and _spawner_vine_mesh:
		_spawner_vine_mesh.material_override = _mat_hit_flash
	elif _main_mesh:
		_main_mesh.material_override = _mat_hit_flash
	if _visual_root:
		_visual_root.scale = Vector3(1.12, 0.90, 1.12)
	health_comp.take_damage(raw_damage, hit_dir)


func take_boss_charge_impact() -> bool:
	if _is_cleaned_up or prop_kind != PropKind.BASALT_PILLAR:
		return false
	_durability -= 1
	var shattered: bool = _durability <= 0
	if not shattered:
		_main_mat_normal = _mat_basalt_cracked
		if _main_mesh:
			_main_mesh.material_override = _mat_basalt_cracked
		_visual_root.scale = Vector3(1.15, 0.88, 1.15)
		pillar_impacted.emit(self, false)
	else:
		pillar_impacted.emit(self, true)
		_finish_destroy(true)
	return shattered


func on_lance_hit(_hit_pos: Vector3) -> void:
	if _is_cleaned_up or prop_kind != PropKind.ICE_OBELISK:
		return
	var pos: Vector3 = global_position
	obelisk_shattered.emit(self, pos)
	_finish_destroy(true)


func set_whiteout_shadow(active: bool, boss_pos: Vector3) -> void:
	if _shelter_pivot == null or prop_kind != PropKind.ICE_OBELISK:
		return
	if not active:
		_shelter_pivot.visible = false
		return
	var away: Vector3 = global_position - boss_pos
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.FORWARD
	else:
		away = away.normalized()
	_shelter_pivot.rotation.y = atan2(away.x, away.z)
	_shelter_pivot.visible = true


func set_vine_spawn_interval(interval_s: float) -> void:
	spawn_interval = maxf(1.2, interval_s)
	_ability_timer = minf(_ability_timer, spawn_interval * (0.45 + 0.10 * float(maxi(0, anchor_index) % 5)))


func trigger_vine_slam(
	aim_dir: Vector3,
	telegraph_s: float,
	ribbon_length: float = 22.0,
	ribbon_width: float = 2.6
) -> void:
	if _is_cleaned_up or prop_kind != PropKind.SLAM_VINE or _slam_pivot == null:
		return
	var flat_d := Vector3(aim_dir.x, 0.0, aim_dir.z)
	if flat_d.length_squared() < 0.0001:
		flat_d = Vector3.FORWARD
	else:
		flat_d = flat_d.normalized()
	_target_slam_yaw = atan2(flat_d.x, flat_d.z)
	if not _slam_yaw_initialized:
		_slam_pivot.rotation.y = _target_slam_yaw
		_slam_yaw_initialized = true
	_slam_target_reach = clampf(ribbon_length * 0.96, 8.0, 24.0)
	_slam_target_width = clampf(ribbon_width, 1.8, 3.6)
	_slam_state = 1
	_slam_timer = 0.0
	_slam_duration = maxf(0.40, telegraph_s)
	if _slam_whip_mat:
		_slam_whip_mat.set_shader_parameter("slam_reach", _slam_target_reach)
		_slam_whip_mat.set_shader_parameter("slam_width", _slam_target_width)
	if _slam_whip_mesh:
		_slam_whip_mesh.cast_shadow = _shadow_mode()
	if _slam_contact_shadow:
		_slam_contact_shadow.visible = true


func set_auto_retract_after_slam(enabled: bool) -> void:
	_auto_retract_after_slam = enabled


func retract_and_free() -> void:
	if _is_cleaned_up or _retracting or _death_retracting:
		return
	_retracting = true
	_retract_timer = 0.0


func _process(delta: float) -> void:
	if _is_cleaned_up:
		return
	_elapsed += delta

	if _retracting:
		_retract_timer += delta
		if prop_kind == PropKind.SLAM_VINE and _slam_pivot:
			var rt: float = clampf(_retract_timer / 0.48, 0.0, 1.0)
			if _slam_whip_mat:
				_slam_whip_mat.set_shader_parameter("emerge_t", 1.0)
				_slam_whip_mat.set_shader_parameter("retract_t", rt)
				var phase_decayed: float = lerpf(_last_slam_phase, 0.0, clampf(rt / 0.25, 0.0, 1.0))
				_slam_whip_mat.set_shader_parameter("slam_phase", phase_decayed)
			if _slam_contact_shadow:
				_slam_contact_shadow.scale = Vector3.ONE * lerpf(1.6, 0.2, rt)
				_slam_contact_shadow.visible = (rt < 0.78)
			if _ring_disc:
				_ring_disc.scale = Vector3.ONE * lerpf(1.65, 0.30, rt)
			if _ring_mat:
				_ring_mat.set_shader_parameter("fade_out", clampf(1.0 - rt, 0.0, 1.0))
			if _retract_timer >= 0.48:
				_finish_destroy(false)
			return
		var dur_v: float = 0.36 if prop_kind == PropKind.VINE_SPAWNER else 0.26
		var rt_v: float = clampf(_retract_timer / dur_v, 0.0, 1.0)
		var ease_in_v: float = rt_v * rt_v
		if prop_kind == PropKind.VINE_SPAWNER:
			if _spawner_vine_mesh:
				_spawner_vine_mesh.rotation.y += delta * 7.5
			if _visual_root:
				_visual_root.scale = Vector3.ONE * lerpf(1.0, 0.05, ease_in_v)
			if _ring_disc:
				_ring_disc.scale = Vector3.ONE * lerpf(3.0, 0.30, rt_v)
			if _ring_mat:
				_ring_mat.set_shader_parameter("fade_out", clampf(1.0 - rt_v, 0.0, 1.0))
		elif _visual_root:
			_visual_root.scale = _visual_root.scale.lerp(Vector3.ONE * 0.05, clampf(14.0 * delta, 0.0, 1.0))
		if _retract_timer >= dur_v:
			if _death_retracting:
				_is_cleaned_up = true
				set_process(false)
				visible = false
				queue_free()
			else:
				_finish_destroy(false)
		return

	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0.0:
			if prop_kind == PropKind.VINE_SPAWNER and _spawner_vine_mesh:
				_spawner_vine_mesh.material_override = WoodyBriarScript.get_matte_vine_material()
			elif _main_mesh and _main_mat_normal:
				_main_mesh.material_override = _main_mat_normal

	if _visual_root and prop_kind != PropKind.SLAM_VINE:
		_visual_root.scale = _visual_root.scale.lerp(Vector3.ONE, clampf(12.0 * delta, 0.0, 1.0))

	match prop_kind:
		PropKind.VINE_SPAWNER:
			_ability_timer -= delta
			var denom: float = maxf(1.0, spawn_interval)
			var charge: float = clampf(1.0 - _ability_timer / denom, 0.0, 1.0)
			if _ring_mat:
				_ring_mat.set_shader_parameter("progress", charge)
			if _ability_timer <= 0.0:
				_ability_timer = denom
				_spawner_pulse_t = 1.0
				if _visual_root:
					_visual_root.scale = Vector3(1.16, 0.88, 1.16)
				vine_spawn_requested.emit(self, global_position)
			_spawner_pulse_t = maxf(0.0, _spawner_pulse_t - delta * 1.8)
			if _spawner_vine_mesh:
				var p_swell: float = charge * 0.04 + _spawner_pulse_t * 0.06
				_spawner_vine_mesh.scale = Vector3(1.0 + p_swell, 1.0 - p_swell * 0.45, 1.0 + p_swell)

		PropKind.SLAM_VINE:
			if _slam_pivot:
				if _emerge_t < 1.0:
					_emerge_t = minf(1.0, _emerge_t + delta / 0.28)
				var e_inv: float = 1.0 - _emerge_t
				var e_ease: float = 1.0 - (e_inv * e_inv * e_inv)
				_slam_pivot.rotation.y = lerp_angle(_slam_pivot.rotation.y, _target_slam_yaw, clampf(10.0 * delta, 0.0, 1.0))

				var slam_phase_val: float = 0.0
				var on_ground: bool = false
				if _slam_state == 0:
					slam_phase_val = 0.0
					if _ring_mat:
						_ring_mat.set_shader_parameter("progress", 0.15)
				elif _slam_state == 1:
					_slam_timer += delta
					var t: float = clampf(_slam_timer / _slam_duration, 0.0, 1.0)
					if t < 0.64:
						var w_t: float = clampf(t / 0.64, 0.0, 1.0)
						var w_ease: float = w_t * w_t * (3.0 - 2.0 * w_t)
						slam_phase_val = lerpf(0.0, 0.55, w_ease)
					else:
						var s_t: float = clampf((t - 0.64) / 0.36, 0.0, 1.0)
						slam_phase_val = lerpf(0.55, 1.00, s_t)
						on_ground = s_t >= 0.72
					if _ring_mat:
						_ring_mat.set_shader_parameter("progress", t)
					if _slam_timer >= _slam_duration:
						_slam_state = 2
						_slam_timer = 0.0
				elif _slam_state == 2:
					_slam_timer += delta
					if _slam_timer < 0.22:
						slam_phase_val = lerpf(1.00, 1.35, clampf(_slam_timer / 0.22, 0.0, 1.0))
						on_ground = true
					elif _slam_timer < 0.62:
						slam_phase_val = lerpf(1.35, 2.00, clampf((_slam_timer - 0.22) / 0.40, 0.0, 1.0))
					else:
						slam_phase_val = 0.0
						_slam_state = 0
						if _auto_retract_after_slam:
							_last_slam_phase = 0.0
							if _slam_whip_mat:
								_slam_whip_mat.set_shader_parameter("emerge_t", e_ease)
								_slam_whip_mat.set_shader_parameter("slam_phase", 0.0)
							retract_and_free()
							return
					if _ring_mat:
						_ring_mat.set_shader_parameter("progress", 1.0 if _slam_timer < 0.28 else 0.15)

				_last_slam_phase = slam_phase_val
				if _slam_whip_mat:
					_slam_whip_mat.set_shader_parameter("emerge_t", e_ease)
					_slam_whip_mat.set_shader_parameter("slam_phase", slam_phase_val)
				if _slam_whip_mesh:
					_slam_whip_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on_ground else _shadow_mode()
				if _slam_contact_shadow:
					_slam_contact_shadow.visible = (not on_ground and _emerge_t > 0.25)

		PropKind.SPORE_SAC:
			_fuse_timer += delta
			var prog: float = clampf(_fuse_timer / maxf(0.5, _fuse_duration), 0.0, 1.0)
			if _main_mesh:
				var s_val: float = lerpf(0.65, 1.45, prog)
				_main_mesh.scale = Vector3.ONE * s_val
				_main_mesh.position.y = 0.85 * s_val
			if _ring_mat:
				_ring_mat.set_shader_parameter("progress", prog)
			if _fuse_timer >= _fuse_duration:
				var pos: Vector3 = global_position
				if ProjectilePool and ProjectilePool.has_method("spawn_enemy_ground_hazard") and _players_root != null:
					ProjectilePool.call(
						"spawn_enemy_ground_hazard",
						HazardScript.HazardMode.GROUND_QUAKE,
						pos,
						pos,
						7.2,
						0.0,
						16.0,
						0.22,
						0.45,
						Color(0.45, 0.98, 0.42),
						0.42,
						_players_root
					)
				spore_detonated.emit(self, pos)
				_finish_destroy(false)


func _find_nearest_player() -> Node3D:
	if _players_root == null or not is_instance_valid(_players_root):
		return null
	var best: Node3D = null
	var best_d2: float = INF
	for i in range(_players_root.get_child_count()):
		var p3d: Node3D = _players_root.get_child(i) as Node3D
		if p3d == null or not p3d.visible:
			continue
		var d2: float = global_position.distance_squared_to(p3d.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = p3d
	return best


func _on_health_changed(cur_hp: float, max_hp: float) -> void:
	if _hp_bar_mat:
		_hp_bar_mat.set_shader_parameter("fill_ratio", clampf(cur_hp / maxf(1.0, max_hp), 0.0, 1.0))


func _on_died() -> void:
	if prop_kind == PropKind.VINE_SPAWNER and not _is_cleaned_up and not _death_retracting:
		_death_retracting = true
		_retracting = true
		_retract_timer = 0.0
		if is_in_group("active_enemies"):
			remove_from_group("active_enemies")
		if _body_col:
			_body_col.set_deferred("disabled", true)
		if hurtbox_comp:
			hurtbox_comp.set_active_deferred(false)
		if _hp_bar_root:
			_hp_bar_root.visible = false
		if _spawner_vine_mesh:
			_spawner_vine_mesh.material_override = WoodyBriarScript.get_matte_vine_material()
		prop_destroyed.emit(self, true)
		return
	_finish_destroy(true)


func _finish_destroy(was_player_cleared: bool) -> void:
	if _is_cleaned_up:
		return
	_is_cleaned_up = true
	if is_in_group("active_enemies"):
		remove_from_group("active_enemies")
	set_process(false)
	visible = false
	if _body_col:
		_body_col.set_deferred("disabled", true)
	if hurtbox_comp:
		hurtbox_comp.set_active_deferred(false)
	prop_destroyed.emit(self, was_player_cleared)
	queue_free()


func cleanup_and_free() -> void:
	if _is_cleaned_up:
		return
	_is_cleaned_up = true
	if is_in_group("active_enemies"):
		remove_from_group("active_enemies")
	set_process(false)
	visible = false
	if _body_col:
		_body_col.set_deferred("disabled", true)
	if hurtbox_comp:
		hurtbox_comp.set_active_deferred(false)
	queue_free()
