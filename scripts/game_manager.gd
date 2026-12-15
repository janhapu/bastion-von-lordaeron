class_name GameManager
extends Node3D

const SAVE_PATH := "user://campaign_save.json"
const PROFILES_PATH := "user://profiles_v2.json"
const WEB_STORAGE_KEY := "bastion_lordaeron_profiles_v2"
const BOSS_BOUNTY_MAX_BONUS_LIVES := 10
const MUTATORS := {
	"gold_rush": {
		"name": "Goldrausch",
		"desc": "+35% Beute, Feinde +22% LP",
		"accent": Color(1.0, 0.84, 0.25),
	},
	"blitz_assault": {
		"name": "Blitzsturm",
		"desc": "Feinde +18% Tempo, Tuerme +20% Feuertempo",
		"accent": Color(0.35, 0.90, 1.0),
	},
	"shadow_fog": {
		"name": "Schattennebel",
		"desc": "-25% Enttarn-Dauer, Arkan/Schrein -20% Kosten",
		"accent": Color(0.75, 0.56, 1.0),
	},
	"iron_fortress": {
		"name": "Eisenwall",
		"desc": "Feinde +2 Ruestung, Magietuerme +20% Schaden",
		"accent": Color(1.0, 0.62, 0.24),
	},
	"boss_bounty": {
		"name": "Kopfgeldjagd",
		"desc": "Bosse geben +150% Gold & +1 Leben (max +10)",
		"accent": Color(1.0, 0.38, 0.28),
	},
	"arcane_surge": {
		"name": "Arkan-Woge",
		"desc": "Tuerme +18% Reichw. & +15% Dmg, Feinde +25% LP",
		"accent": Color(0.45, 0.78, 1.0),
	},
}

var current_level_idx := 0
var selected_menu_level_idx := 0
var difficulty_idx := 1 # 0=Rekrut, 1=Kommandant, 2=Kriegsherr, 3=Alptraum
var selected_menu_diff_idx := 1
var in_main_menu := true
var has_active_match := false
var _paused_speed_mult := 1.0
var auto_wave_enabled := true
var default_speed_mult := 1.0
var active_mutator := ""

var level_def: Dictionary = {}
var gold := 220
var _start_lives := 20
var lives := 20
var speed_mult := 1.0
var game_over := false

var current_wave_idx := 0
var wave_active := false
var wave_countdown := 0.0
var _spawn_queue: Array[Dictionary] = []
var _spawn_timer := 0.0
var _spawn_round_robin := 0

var towers_by_tile: Dictionary = {}
var selected_tower: Tower = null
var active_build_id := ""

# Stats & Campaign Mission Telemetry
var total_kills := 0
var total_leaked := 0
var total_gold_earned := 220
var total_gold_spent := 0
var towers_built_count := 0
var evolutions_done_count := 0
var air_leaks := 0
var mech_kills := 0
var ethereal_kills := 0
var boss_wyrm_kills := 0
var boss_kills := 0
var tier2_plus_evolutions := 0
var dynamic_breaches_survived := 0
var surprises_survived := 0
var _wave_surprise: Dictionary = {}
var _wave_surprise_text := ""
var _wave_speed_mult := 1.0
var _wave_bounty_mult := 1.0
var _wave_hp_mult := 1.0
var _forced_portals_this_wave: Array[int] = []
var evolution_log: Array[String] = []
var wave_logs: Array[Dictionary] = []
var campaign_stars: Dictionary = {}
var campaign_stars_by_diff: Dictionary = {}
var active_profile_name := "Kommandant"
var unlocked_level := 0
var unlock_all_levels := false
var profiles: Dictionary = {}

var map_builder: MapBuilder
var rts_cam: RTSCamera
var enemies_node: Node3D
var towers_node: Node3D
var proj_manager: ProjectileManager
var audio_mgr: AudioManager
var bank_mgr: BankManager
var hud: GameHUD

var _sun: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _sky_mat: ProceduralSkyMaterial
var _env: Environment

var _ghost_root: Node3D
var _ghost_model_holder: Node3D
var _ghost_pad: MeshInstance3D
var _ghost_range: MeshInstance3D
var _ghost_valid := false


func _ready() -> void:
	_setup_environment()
	_setup_nodes()
	_load_progress()
	_connect_signals()

	var is_playtest := false
	if OS.is_debug_build() or OS.has_feature("editor"):
		for arg in OS.get_cmdline_user_args():
			if arg == "--playtest":
				is_playtest = true
				break

	if is_playtest and ResourceLoader.exists("res://scripts/playtest_driver.gd"):
		load_level(0, difficulty_idx, false)
		var pt_script := load("res://scripts/playtest_driver.gd") as Script
		if pt_script:
			var pt: Node = pt_script.new()
			pt.name = "PlaytestDriver"
			add_child(pt)
			pt.call("start_playtest", self)
	else:
		open_main_menu()


func _setup_environment() -> void:
	_sun = DirectionalLight3D.new()
	_sun.name = "SunLight"
	_sun.light_color = Color(1.0, 0.93, 0.78)
	_sun.light_energy = 1.65
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.4
	_sun.directional_shadow_max_distance = 220.0
	_sun.directional_shadow_blend_splits = true
	_sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	add_child(_sun)

	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "FillLight"
	_fill_light.light_color = Color(0.58, 0.74, 0.98)
	_fill_light.light_energy = 0.20
	_fill_light.shadow_enabled = false
	_fill_light.rotation_degrees = Vector3(-32.0, -142.0, 0.0)
	add_child(_fill_light)

	_sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = _sky_mat

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_color = Color(0.52, 0.62, 0.80)
	_env.ambient_light_energy = 0.58
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.glow_enabled = true
	_env.glow_intensity = 0.24
	_env.glow_bloom = 0.06
	_env.glow_hdr_threshold = 1.55
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_depth_begin = 95.0
	_env.fog_depth_end = 220.0
	_env.fog_sky_affect = 0.20
	_env.adjustment_enabled = true
	_env.adjustment_brightness = 0.96
	_env.adjustment_contrast = 1.10
	_env.adjustment_saturation = 1.14

	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)


func _setup_nodes() -> void:
	audio_mgr = AudioManager.new()
	add_child(audio_mgr)

	bank_mgr = BankManager.new()

	map_builder = MapBuilder.new()
	add_child(map_builder)

	rts_cam = RTSCamera.new()
	add_child(rts_cam)

	enemies_node = Node3D.new()
	enemies_node.name = "Enemies"
	add_child(enemies_node)

	towers_node = Node3D.new()
	towers_node.name = "Towers"
	add_child(towers_node)

	proj_manager = ProjectileManager.new()
	add_child(proj_manager)
	proj_manager.setup(enemies_node)

	hud = GameHUD.new()
	add_child(hud)
	hud.setup(self, rts_cam, map_builder, enemies_node, towers_node, bank_mgr, audio_mgr)

	_build_placement_ghost()


func _build_placement_ghost() -> void:
	_ghost_root = Node3D.new()
	_ghost_root.visible = false
	add_child(_ghost_root)

	_ghost_model_holder = Node3D.new()
	_ghost_root.add_child(_ghost_model_holder)

	_ghost_pad = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(MapBuilder.TILE_SIZE * 0.92, MapBuilder.TILE_SIZE * 0.92)
	_ghost_pad.mesh = pm
	_ghost_pad.position.y = 0.12
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 1.0, 0.45, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(0.25, 1.0, 0.45)
	mat.emission_energy_multiplier = 1.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_pad.material_override = mat
	_ghost_root.add_child(_ghost_pad)

	_ghost_range = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.height = 0.04
	cm.radial_segments = 48
	_ghost_range.mesh = cm
	_ghost_range.position.y = 0.10
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.35, 0.85, 1.0, 0.16)
	rmat.emission_enabled = true
	rmat.emission = Color(0.35, 0.85, 1.0)
	rmat.emission_energy_multiplier = 0.5
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_range.material_override = rmat
	_ghost_root.add_child(_ghost_range)


func _connect_signals() -> void:
	hud.build_requested.connect(enter_build_mode)
	hud.evolve_requested.connect(evolve_selected_tower)
	hud.overcharge_requested.connect(overcharge_selected_tower)
	hud.sell_requested.connect(sell_selected_tower)
	hud.target_mode_cycled.connect(_on_cycle_target_mode)
	hud.next_wave_requested.connect(call_next_wave)
	hud.speed_toggled.connect(toggle_speed)
	hud.restart_requested.connect(func(): load_level(current_level_idx, difficulty_idx, false))
	hud.next_level_requested.connect(func(): load_level(mini(current_level_idx + 1, CampaignData.get_level_count() - 1), difficulty_idx, false))
	hud.level_selected.connect(func(idx: int): load_level(idx, difficulty_idx, false))
	hud.menu_open_requested.connect(open_main_menu)
	hud.menu_resume_requested.connect(resume_from_main_menu)
	hud.menu_preview_requested.connect(preview_level_in_menu)
	hud.menu_difficulty_changed.connect(func(d_idx: int):
		selected_menu_diff_idx = clampi(d_idx, 0, DifficultyData.get_count() - 1)
		if not has_active_match:
			difficulty_idx = selected_menu_diff_idx
		_save_progress()
		_refresh_hud()
	)
	hud.menu_start_requested.connect(func(l_idx: int, d_idx: int):
		if is_level_unlocked(l_idx):
			load_level(l_idx, d_idx, false)
		else:
			hud.show_banner("Level %d ist noch gesperrt! Erst Level %d gewinnen oder 'Alle Level frei' aktivieren." % [l_idx + 1, l_idx], 2.5)
	)
	hud.settings_changed.connect(_on_settings_changed)
	hud.reset_progress_requested.connect(_reset_progress)
	hud.profile_selected.connect(func(pname: String): select_or_create_profile(pname))
	hud.profile_created.connect(func(pname: String): select_or_create_profile(pname))
	hud.unlock_all_toggled.connect(set_unlock_all_levels)
	hud.save_code_export_requested.connect(func():
		var code := export_save_code()
		hud.set_save_code_result(code, "Spielstand-Code erzeugt & in Zwischenablage kopiert!", true)
	)
	hud.save_code_import_requested.connect(func(code_txt: String):
		var res := import_save_code(code_txt)
		hud.set_save_code_result(code_txt if not bool(res["ok"]) else "", str(res["message"]), bool(res["ok"]))
	)
	hud.deposit_requested.connect(deposit_in_bank)
	hud.minimap_clicked.connect(func(wp: Vector3): rts_cam.focus_on(wp))
	proj_manager.floating_text_requested.connect(func(pos: Vector3, txt: String, col: Color, big: bool): hud.add_floating_text(pos, txt, col, big))
	bank_mgr.deposit_matured.connect(_on_bank_matured)


func _set_simulation_paused(paused: bool) -> void:
	var mode := Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	if enemies_node:
		enemies_node.process_mode = mode
	if towers_node:
		towers_node.process_mode = mode
	if proj_manager:
		proj_manager.process_mode = mode


func open_main_menu() -> void:
	in_main_menu = true
	active_build_id = ""
	_ghost_root.visible = false
	map_builder.set_build_overlay_visible(false)
	select_tower(null)
	if has_active_match and not game_over:
		_paused_speed_mult = speed_mult
		Engine.time_scale = 1.0
		_set_simulation_paused(true)
		rts_cam.set_menu_orbit(false)
		rts_cam.set_input_locked(true)
		selected_menu_level_idx = current_level_idx
		selected_menu_diff_idx = difficulty_idx
	else:
		has_active_match = false
		Engine.time_scale = 1.0
		speed_mult = 1.0
		_set_simulation_paused(false)
		rts_cam.set_input_locked(false)
		preview_level_in_menu(selected_menu_level_idx)
	hud.set_main_menu_visible(true)
	_refresh_hud()


func resume_from_main_menu() -> void:
	if not in_main_menu or not has_active_match or game_over:
		return
	in_main_menu = false
	_set_simulation_paused(false)
	speed_mult = _paused_speed_mult
	Engine.time_scale = speed_mult
	rts_cam.set_menu_orbit(false)
	rts_cam.set_input_locked(false)
	hud.set_main_menu_visible(false)
	audio_mgr.play("ui_click", -12.0)
	_refresh_hud()


func preview_level_in_menu(idx: int) -> void:
	if not is_level_unlocked(idx):
		audio_mgr.play("ui_click", -14.0)
		return
	selected_menu_level_idx = clampi(idx, 0, CampaignData.get_level_count() - 1)
	if has_active_match and not game_over:
		audio_mgr.play("ui_click", -14.0)
		_refresh_hud()
		return
	load_level(selected_menu_level_idx, selected_menu_diff_idx, true)


func load_level(idx: int, diff_idx: int = -1, menu_preview_mode: bool = false) -> void:
	_set_simulation_paused(false)
	rts_cam.set_input_locked(false)
	if diff_idx >= 0:
		difficulty_idx = clampi(diff_idx, 0, DifficultyData.get_count() - 1)
		selected_menu_diff_idx = difficulty_idx
	current_level_idx = clampi(idx, 0, CampaignData.get_level_count() - 1)
	selected_menu_level_idx = current_level_idx
	in_main_menu = menu_preview_mode
	has_active_match = not menu_preview_mode
	level_def = CampaignData.get_level(current_level_idx)
	var ddef := DifficultyData.get_diff(difficulty_idx)
	active_mutator = str(level_def.get("mutator", ""))
	Tower.mutator_dmg_mult = 1.15 if active_mutator == "arcane_surge" else 1.0
	Tower.mutator_speed_mult = 1.20 if active_mutator == "blitz_assault" else 1.0
	Tower.mutator_range_mult = 1.18 if active_mutator == "arcane_surge" else 1.0
	Tower.mutator_magic_bonus = 1.20 if active_mutator == "iron_fortress" else 1.0
	Enemy.mutator_reveal_mult = 0.75 if active_mutator == "shadow_fog" else 1.0

	for c in enemies_node.get_children():
		c.queue_free()
	for c in towers_node.get_children():
		c.queue_free()
	towers_by_tile.clear()
	proj_manager.clear_all()
	selected_tower = null
	active_build_id = ""
	_ghost_root.visible = false

	gold = int(round(float(level_def["start_gold"]) * float(ddef["gold_mult"])))
	_start_lives = maxi(5, int(level_def["start_lives"]) + int(ddef["lives_delta"]))
	lives = _start_lives
	speed_mult = default_speed_mult if not menu_preview_mode else 1.0
	_paused_speed_mult = speed_mult
	Engine.time_scale = speed_mult
	game_over = false
	current_wave_idx = 0
	wave_active = false
	wave_countdown = 0.0
	_spawn_queue.clear()
	_spawn_timer = 0.0
	_spawn_round_robin = 0

	total_kills = 0
	total_leaked = 0
	total_gold_earned = gold
	total_gold_spent = 0
	towers_built_count = 0
	evolutions_done_count = 0
	air_leaks = 0
	mech_kills = 0
	ethereal_kills = 0
	boss_wyrm_kills = 0
	boss_kills = 0
	tier2_plus_evolutions = 0
	dynamic_breaches_survived = 0
	surprises_survived = 0
	_wave_surprise = {}
	_wave_surprise_text = ""
	_wave_speed_mult = 1.0
	_wave_bounty_mult = 1.0
	_wave_hp_mult = 1.0
	_forced_portals_this_wave.clear()
	evolution_log.clear()
	wave_logs.clear()
	bank_mgr.reset()
	bank_mgr.set_interest_bonus(float(ddef["interest_bonus"]))

	_apply_biome_environment(level_def["biome"])
	map_builder.build_map(level_def)
	if not menu_preview_mode:
		_check_dynamic_path_announcements(1)
	var p1_plan := get_wave_portal_plan(0)
	map_builder.set_active_portals(p1_plan["active"])

	var map_w := float(map_builder.grid_w) * MapBuilder.TILE_SIZE
	var map_h := float(map_builder.grid_h) * MapBuilder.TILE_SIZE
	rts_cam.configure_for_map(map_w, map_h)
	rts_cam.set_menu_orbit(menu_preview_mode)
	_env.fog_depth_begin = maxf(95.0, rts_cam._overview_zoom * 1.35)
	_env.fog_depth_end = _env.fog_depth_begin + 150.0

	hud.hide_end_screen()
	hud.set_main_menu_visible(menu_preview_mode)
	if not menu_preview_mode:
		var lvl_num := int(level_def["id"])
		var unlock_note := ""
		if not unlock_all_levels:
			if lvl_num == 2:
				unlock_note = " | +NEU: Greifen-Flak"
			elif lvl_num == 3:
				unlock_note = " | +NEU: Arkan & Frost"
			elif lvl_num == 4:
				unlock_note = " | +NEU: Schrein"
		hud.show_wave_announcement(get_wave_intel(0), "LEVEL %d (%s)%s - VORSCHAU W1" % [lvl_num, ddef["name"], unlock_note], 6.5)
	_refresh_hud()


func _apply_biome_environment(biome_id: String) -> void:
	var b := CampaignData.get_biome(biome_id)
	_sun.light_color = b["sun_color"]
	_sun.light_energy = float(b["sun_energy"]) * 0.86
	_sky_mat.sky_top_color = b["sky_top"]
	_sky_mat.sky_horizon_color = b["sky_horizon"]
	_env.ambient_light_energy = float(b["ambient_energy"]) * 0.78
	_env.fog_light_color = b["sky_horizon"]
	if _fill_light:
		_fill_light.light_color = Color(b["sky_top"]).lerp(Color(0.75, 0.85, 1.0), 0.45)


func _process(delta: float) -> void:
	if game_over or in_main_menu:
		return

	if wave_active:
		if not _spawn_queue.is_empty():
			_spawn_timer -= delta
			while _spawn_timer <= 0.0 and not _spawn_queue.is_empty():
				var item: Dictionary = _spawn_queue.pop_front()
				var p_idx: int = int(item.get("portal", _spawn_round_robin % maxi(1, map_builder.get_path_count())))
				_spawn_round_robin += 1
				_spawn_enemy(item["type"], float(item["hp_mult"]), p_idx, 0.0)
				if not _spawn_queue.is_empty():
					_spawn_timer += float(_spawn_queue[0]["interval"]) + float(_spawn_queue[0].get("extra_delay", 0.0))
		elif enemies_node.get_child_count() == 0:
			_on_wave_cleared()
	elif auto_wave_enabled and current_wave_idx > 0 and current_wave_idx < _get_total_waves():
		wave_countdown -= delta
		if wave_countdown <= 0.0:
			call_next_wave()

	_update_ghost_under_mouse()
	_refresh_hud()


func _unhandled_input(event: InputEvent) -> void:
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit:
		return
	if in_main_menu:
		if event is InputEventKey:
			var ek_menu := event as InputEventKey
			if ek_menu.pressed and not ek_menu.echo and (ek_menu.keycode == KEY_ESCAPE or ek_menu.keycode == KEY_M):
				if has_active_match and not game_over:
					resume_from_main_menu()
					get_viewport().set_input_as_handled()
		return
	if game_over:
		return

	if event is InputEventKey:
		var ek := event as InputEventKey
		if ek.pressed and not ek.echo:
			match ek.keycode:
				KEY_1:
					enter_build_mode(TowerData.BASE_BUILD_ORDER[0])
				KEY_2:
					enter_build_mode(TowerData.BASE_BUILD_ORDER[1])
				KEY_3:
					enter_build_mode(TowerData.BASE_BUILD_ORDER[2])
				KEY_4:
					enter_build_mode(TowerData.BASE_BUILD_ORDER[3])
				KEY_5:
					enter_build_mode(TowerData.BASE_BUILD_ORDER[4])
				KEY_6:
					enter_build_mode(TowerData.BASE_BUILD_ORDER[5])
				KEY_Q:
					_trigger_evolution_hotkey(0)
				KEY_W:
					if active_build_id == "" and is_instance_valid(selected_tower):
						_trigger_evolution_hotkey(1)
				KEY_E:
					_trigger_evolution_hotkey(2)
				KEY_R:
					_trigger_evolution_hotkey(3)
				KEY_F:
					rts_cam.fit_entire_map()
				KEY_EQUAL, KEY_KP_ADD:
					rts_cam.zoom_step(-6.0)
				KEY_MINUS, KEY_KP_SUBTRACT:
					rts_cam.zoom_step(6.0)
				KEY_B:
					hud.toggle_bank_modal()
				KEY_T:
					hud.toggle_stammbaum_modal()
				KEY_I:
					hud.toggle_wave_intel_panel()
				KEY_M:
					open_main_menu()
				KEY_SPACE:
					call_next_wave()
				KEY_TAB:
					toggle_speed()
				KEY_ESCAPE:
					cancel_modes()

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			cancel_modes()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.device == InputEvent.DEVICE_ID_EMULATION:
				if not mb.pressed and not rts_cam.was_recent_touch_drag():
					_handle_world_click(mb.position)
			elif mb.pressed:
				_handle_world_click(mb.position)


func _handle_world_click(screen_pos: Vector2) -> void:
	var hit_pos := _raycast_ground(screen_pos)
	if hit_pos != Vector3(-999, -999, -999):
		var tile := map_builder.world_to_tile(hit_pos)
		if active_build_id != "":
			if build_tower(active_build_id, tile):
				if not Input.is_key_pressed(KEY_SHIFT):
					cancel_modes()
		else:
			_select_tile(tile)


func _raycast_ground(screen_pos: Vector2) -> Vector3:
	var cam := rts_cam.get_camera()
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.001:
		return Vector3(-999, -999, -999)
	for tier in range(map_builder.max_elevation_tier, -1, -1):
		var plane_y := MapBuilder.PLATEAU_Y + float(tier) * MapBuilder.ELEV_STEP
		var t := (plane_y - origin.y) / dir.y
		if t > 0.0:
			var hit := origin + dir * t
			var tile := map_builder.world_to_tile(hit)
			if map_builder.is_in_bounds(tile) and map_builder.get_tile_elevation(tile) == tier:
				return hit
	var t0 := (MapBuilder.PLATEAU_Y - origin.y) / dir.y
	if t0 <= 0.0:
		return Vector3(-999, -999, -999)
	return origin + dir * t0


func _update_ghost_under_mouse() -> void:
	if active_build_id == "":
		return
	var mp := get_viewport().get_mouse_position()
	var hit := _raycast_ground(mp)
	if hit == Vector3(-999, -999, -999):
		return
	var tile := map_builder.world_to_tile(hit)
	if map_builder.is_in_bounds(tile):
		show_build_preview(active_build_id, tile)


func get_boss_bounty_life_cap() -> int:
	return _start_lives + BOSS_BOUNTY_MAX_BONUS_LIVES


func _get_mutator_enemy_mods() -> Dictionary:
	return {
		"hp_mult": 1.22 if active_mutator == "gold_rush" else (1.25 if active_mutator == "arcane_surge" else 1.0),
		"spd_mult": 1.18 if active_mutator == "blitz_assault" else 1.0,
		"armor_bonus": 2.0 if active_mutator == "iron_fortress" else 0.0,
	}


static func get_mutator_info(mid: String) -> Dictionary:
	return MUTATORS.get(mid, {})


func is_tower_unlocked_for_level(tower_id: String) -> bool:
	return unlock_all_levels or int(level_def.get("id", 1)) >= TowerData.get_unlock_level(tower_id)


func get_build_cost(tower_id: String) -> int:
	var cost := int(TowerData.get_def(tower_id)["direct_cost"])
	if active_mutator == "shadow_fog" and (tower_id == "arcane" or tower_id == "sanctum"):
		return int(round(float(cost) * 0.80))
	return cost


func show_build_preview(tower_id: String, tile: Vector2i) -> void:
	var def := TowerData.get_def(tower_id)
	var cost := get_build_cost(tower_id)
	_ghost_valid = map_builder.is_buildable(tile) and not towers_by_tile.has(tile) and gold >= cost

	var surf_y := map_builder.get_surface_y(tile)
	var elev := map_builder.get_tile_elevation(tile)
	_ghost_root.visible = true
	_ghost_root.position = map_builder.tile_to_world(tile.x, tile.y, surf_y)

	var pad_mat := _ghost_pad.material_override as StandardMaterial3D
	var col := Color(0.24, 0.96, 0.44) if _ghost_valid else Color(0.96, 0.24, 0.20)
	pad_mat.albedo_color = Color(col.r, col.g, col.b, 0.52)
	pad_mat.emission = col

	var cm := _ghost_range.mesh as CylinderMesh
	var rtype := map_builder.get_rune_at(tile)
	var elev_rm := 1.0 + 0.12 * float(elev)
	var r_mult := Tower.mutator_range_mult * (1.25 if rtype == "range" else 1.0) * elev_rm
	var r := float(def["range"]) * r_mult
	cm.top_radius = r
	cm.bottom_radius = r


func enter_build_mode(tower_id: String) -> void:
	if not is_tower_unlocked_for_level(tower_id):
		var tdef := TowerData.get_def(tower_id)
		hud.show_banner("%s wird ab Level %d freigeschaltet! (oder 'Alle Level frei')" % [tdef["name"], TowerData.get_unlock_level(tower_id)], 2.4)
		return
	if active_build_id == tower_id:
		cancel_modes()
		return
	select_tower(null)
	active_build_id = tower_id
	map_builder.set_build_overlay_visible(true)
	_load_ghost_mesh(tower_id)
	_refresh_hud()


func _load_ghost_mesh(tower_id: String) -> void:
	for c in _ghost_model_holder.get_children():
		c.queue_free()
	var def := TowerData.get_def(tower_id)
	var scene := load(def["model"]) as PackedScene
	var inst := scene.instantiate()
	_ghost_model_holder.add_child(inst)
	_apply_ghost_tint(inst)


func _apply_ghost_tint(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.45, 0.86, 1.0, 0.55)
		mat.emission_enabled = true
		mat.emission = Color(0.32, 0.72, 1.0)
		mat.emission_energy_multiplier = 0.5
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_override = mat
	for c in node.get_children():
		_apply_ghost_tint(c)


func cancel_modes() -> void:
	active_build_id = ""
	_ghost_root.visible = false
	map_builder.set_build_overlay_visible(false)
	select_tower(null)
	hud.close_all_modals()
	_refresh_hud()


func build_tower(tower_id: String, tile: Vector2i, bypass_unlock: bool = false) -> bool:
	if not bypass_unlock and not is_tower_unlocked_for_level(tower_id):
		return false
	if not map_builder.is_buildable(tile) or towers_by_tile.has(tile):
		return false
	var def := TowerData.get_def(tower_id)
	var cost := get_build_cost(tower_id)
	if gold < cost:
		hud.show_banner("Nicht genug Gold! (%dg benoetigt)" % cost, 1.8)
		return false

	gold -= cost
	total_gold_spent += cost
	towers_built_count += 1
	if int(def["tier"]) >= 2:
		tier2_plus_evolutions += 1

	var surf_y := map_builder.get_surface_y(tile)
	var elev := map_builder.get_tile_elevation(tile)
	var t := Tower.new()
	t.position = map_builder.tile_to_world(tile.x, tile.y, surf_y + 0.08)
	towers_node.add_child(t)
	var pad_scene := load("res://assets/models/env/build_pad.glb") as PackedScene
	if pad_scene:
		var pad := pad_scene.instantiate()
		pad.position = Vector3(0.0, -0.08, 0.0)
		pad.scale = Vector3(0.96, 0.72, 0.96)
		t.add_child(pad)
	t.setup(tower_id, tile, enemies_node, proj_manager, audio_mgr)
	t.total_invested = cost
	var rtype := map_builder.get_rune_at(tile)
	if rtype != "":
		t.set_rune_bonus(rtype)
	if elev > 0:
		t.set_elevation_tier(elev)
	towers_by_tile[tile] = t

	audio_mgr.play("build", -6.0)
	hud.add_floating_text(t.position + Vector3(0.0, 3.6, 0.0), "-%dg" % cost, Color(1.0, 0.85, 0.30))
	if elev > 0:
		hud.add_floating_text(t.position + Vector3(0.0, 4.3, 0.0), "HOEHENVORTEIL E%d! +%d%% DMG/RW" % [elev, elev * 10], Color(0.55, 0.90, 1.0), true)
	if rtype == "power":
		hud.add_floating_text(t.position + Vector3(0.0, 4.9, 0.0), "MACHT-RUNE! +35% SCHADEN", Color(1.0, 0.42, 0.22), true)
	elif rtype == "haste":
		hud.add_floating_text(t.position + Vector3(0.0, 4.9, 0.0), "EILE-RUNE! +30% TEMPO", Color(0.28, 0.90, 1.0), true)
	elif rtype == "range":
		hud.add_floating_text(t.position + Vector3(0.0, 4.9, 0.0), "WEITSICHT-RUNE! +25% REICHW.", Color(0.35, 1.0, 0.50), true)
	select_tower(t)
	_refresh_hud()
	return true


func _select_tile(tile: Vector2i) -> void:
	if towers_by_tile.has(tile):
		select_tower(towers_by_tile[tile])
	else:
		select_tower(null)


func select_tower(tower: Tower) -> void:
	if is_instance_valid(selected_tower):
		selected_tower.set_selected(false)
	selected_tower = tower
	if is_instance_valid(selected_tower):
		selected_tower.set_selected(true)
	_refresh_hud()


func evolve_selected_tower(target_id: String) -> bool:
	if not is_instance_valid(selected_tower):
		return false
	var cur_def := TowerData.get_def(selected_tower.tower_id)
	var evolves: Array = cur_def["evolves_to"]
	if not evolves.has(target_id):
		return false
	var target_def := TowerData.get_def(target_id)
	var cost := int(target_def["cost"])
	if gold < cost:
		hud.show_banner("Nicht genug Gold fuer %s (%dg)!" % [target_def["name"], cost], 1.8)
		return false

	var old_id := selected_tower.tower_id
	gold -= cost
	total_gold_spent += cost
	evolutions_done_count += 1
	tier2_plus_evolutions += 1
	evolution_log.append("%s -> %s" % [old_id, target_id])
	selected_tower.evolve_to(target_id)
	hud.add_floating_text(selected_tower.position + Vector3(0.0, 5.2, 0.0), "%s!" % target_def["name"], target_def["accent"], true)
	_refresh_hud()
	return true


func overcharge_selected_tower() -> bool:
	if not is_instance_valid(selected_tower) or not selected_tower.can_overcharge():
		return false
	var cost := selected_tower.get_next_overcharge_cost()
	if gold < cost:
		hud.show_banner("Nicht genug Gold fuer Meister-Rang (%dg)!" % cost, 1.8)
		return false
	gold -= cost
	total_gold_spent += cost
	evolutions_done_count += 1
	selected_tower.upgrade_overcharge()
	evolution_log.append("%s -> Rank %d" % [selected_tower.tower_id, selected_tower.overcharge_rank])
	hud.add_floating_text(selected_tower.position + Vector3(0.0, 5.6, 0.0), "MEISTER-RANG %d!" % selected_tower.overcharge_rank, Color(1.0, 0.85, 0.25), true)
	_refresh_hud()
	return true


func sell_selected_tower() -> void:
	if not is_instance_valid(selected_tower):
		return
	var refund := selected_tower.get_sell_value()
	var pos := selected_tower.position
	towers_by_tile.erase(selected_tower.grid_pos)
	selected_tower.queue_free()
	selected_tower = null
	gold += refund
	total_gold_earned += refund
	audio_mgr.play("sell", -6.0)
	hud.add_floating_text(pos + Vector3(0.0, 3.0, 0.0), "+%dg" % refund, Color(1.0, 0.88, 0.28), true)
	_refresh_hud()


func deposit_in_bank(amount: int, waves: int) -> bool:
	if game_over or in_main_menu:
		return false
	if not bank_mgr.can_deposit_custom(amount, waves, gold):
		hud.show_banner("Einzahlung nicht moeglich (mind. 50g, max. verfuegbares Gold)!", 1.8)
		return false
	var dep := bank_mgr.create_custom_deposit(amount, waves)
	gold -= int(dep["amount"])
	audio_mgr.play("bank_deposit", -5.0)
	var unit := "Welle" if int(dep["waves_total"]) == 1 else "Wellen"
	hud.show_banner("Bank: %dg fuer %d %s angelegt -> Auszahlung %dg (+%dg Zins)!" % [int(dep["amount"]), int(dep["waves_total"]), unit, int(dep["payout"]), int(dep["interest"])], 2.8)
	_refresh_hud()
	return true


func _on_bank_matured(payout: int, interest: int, plan_name: String) -> void:
	gold += payout
	total_gold_earned += interest
	audio_mgr.play("bank_payout", -4.0)
	var bank_world := map_builder.get_bank_world() + Vector3(0.0, 4.0, 0.0)
	hud.add_floating_text(bank_world, "+%dg (%s)" % [payout, plan_name], Color(1.0, 0.90, 0.25), true)
	hud.show_banner("Bank-Auszahlung: +%dg (davon +%dg Zinsen)!" % [payout, interest], 3.0)


func _trigger_evolution_hotkey(idx: int) -> void:
	if not is_instance_valid(selected_tower):
		return
	var def := TowerData.get_def(selected_tower.tower_id)
	var evolves: Array = def["evolves_to"]
	if idx < evolves.size():
		evolve_selected_tower(evolves[idx])
	elif idx == 0 and selected_tower.can_overcharge():
		overcharge_selected_tower()


func _on_cycle_target_mode() -> void:
	if is_instance_valid(selected_tower):
		selected_tower.cycle_target_mode()
		_refresh_hud()


func _check_dynamic_path_announcements(upcoming_wave_num: int) -> void:
	var ddefs := map_builder.get_dynamic_path_defs()
	for di in range(ddefs.size()):
		if map_builder.is_dynamic_path_activated(di) or map_builder.is_dynamic_path_announced(di):
			continue
		var dd: Dictionary = ddefs[di]
		if upcoming_wave_num >= int(dd.get("announce_wave", 999)):
			var info := map_builder.announce_dynamic_path(di)
			if not info.is_empty():
				hud.add_floating_text(info["spawn_world"] + Vector3(0.0, 3.8, 0.0), "WARNUNG: %s (W%d)!" % [info["name"], int(info["unlock_wave"])], Color(1.0, 0.42, 0.24), true)


func _activate_due_dynamic_paths(starting_wave_num: int) -> Array[int]:
	var opened: Array[int] = []
	var ddefs := map_builder.get_dynamic_path_defs()
	for di in range(ddefs.size()):
		if map_builder.is_dynamic_path_activated(di):
			continue
		var dd: Dictionary = ddefs[di]
		if starting_wave_num >= int(dd.get("unlock_wave", 999)):
			var res := map_builder.activate_dynamic_path(di)
			if not res.is_empty():
				for btile: Vector2i in res.get("breached_tiles", []):
					if towers_by_tile.has(btile):
						var old_t: Tower = towers_by_tile[btile]
						var refund := old_t.total_invested
						var tpos := old_t.position
						if selected_tower == old_t:
							select_tower(null)
						towers_by_tile.erase(btile)
						old_t.queue_free()
						gold += refund
						total_gold_earned += refund
						hud.add_floating_text(tpos + Vector3(0.0, 3.6, 0.0), "+%dg Rueckerstattung (Durchbruch)!" % refund, Color(1.0, 0.90, 0.35), true)
				proj_manager.spawn_evolution_vfx(res["spawn_world"], Color(1.0, 0.28, 0.18))
				hud.add_floating_text(res["spawn_world"] + Vector3(0.0, 4.6, 0.0), "NEUER WEG: %s!" % res["name"], Color(1.0, 0.36, 0.22), true)
				opened.append(int(res["portal_idx"]))
	return opened


func get_wave_portal_plan(wave_zero_idx: int) -> Dictionary:
	var p_cnt := maxi(1, map_builder.get_path_count())
	if p_cnt <= 1:
		return {"active": [0], "mode": "single", "label": ""}
	var waves: Array = level_def.get("waves", [])
	var idx := clampi(wave_zero_idx, 0, maxi(0, waves.size() - 1))
	var has_boss := false
	if idx < waves.size():
		for grp in waves[idx]["groups"]:
			if bool(WaveData.get_enemy_def(str(grp["type"]))["is_boss"]):
				has_boss = true
				break
	var is_last := not waves.is_empty() and idx >= waves.size() - 1
	var plan: Dictionary
	if is_last or (has_boss and idx >= 4):
		var all_p: Array[int] = []
		for i in range(p_cnt):
			all_p.append(i)
		plan = {"active": all_p, "mode": "all", "label": "ALLE %d TORE!" % p_cnt}
	else:
		var slot := idx % 5
		match slot:
			0:
				var pA := idx % p_cnt
				if p_cnt >= 5:
					var pB := (pA + 1) % p_cnt
					plan = {"active": [pA, pB], "mode": "group_split", "label": "Tore %d & %d" % [pA + 1, pB + 1]}
				else:
					plan = {"active": [pA], "mode": "single", "label": "Nur Tor %d" % (pA + 1)}
			1:
				var pA := idx % p_cnt
				plan = {"active": [pA], "mode": "single", "label": "Nur Tor %d (Wechsel!)" % (pA + 1)}
			2:
				var pA := idx % p_cnt
				var pB := (pA + 1) % p_cnt
				plan = {"active": [pA, pB], "mode": "staggered", "label": "Tor %d -> dann Tor %d (gestaffelt)" % [pA + 1, pB + 1]}
			3:
				var act: Array[int] = []
				var take := mini(p_cnt, 3 if p_cnt >= 4 else 2)
				var nums := PackedStringArray()
				for k in range(take):
					var pi := (idx + k) % p_cnt
					act.append(pi)
					nums.append("%d" % (pi + 1))
				plan = {"active": act, "mode": "group_split", "label": "Flanken: Tore %s" % " & ".join(nums)}
			4:
				var pA := (idx + 1) % p_cnt
				if p_cnt >= 4:
					var pB := (pA + 2) % p_cnt
					plan = {"active": [pA, pB], "mode": "staggered", "label": "Ueberraschung: Tor %d -> %d!" % [pA + 1, pB + 1]}
				else:
					plan = {"active": [pA], "mode": "single", "label": "Ueberraschung: Tor %d!" % (pA + 1)}
			_:
				plan = {"active": [0], "mode": "single", "label": "Nur Tor 1"}

	if not _forced_portals_this_wave.is_empty():
		var act_list: Array = (plan["active"] as Array).duplicate()
		var new_nums := PackedStringArray()
		for fp in _forced_portals_this_wave:
			if not act_list.has(fp):
				act_list.append(fp)
			new_nums.append("%d" % (fp + 1))
		plan["active"] = act_list
		if act_list.size() > 1 and str(plan["mode"]) == "single":
			plan["mode"] = "group_split"
		plan["label"] = "NEUER DURCHBRUCH (Tor %s)! + %s" % [" & ".join(new_nums), str(plan["label"])]
	return plan


func call_next_wave() -> void:
	if game_over or in_main_menu or current_wave_idx >= _get_total_waves():
		return
	if current_wave_idx > 0 and (wave_active or wave_countdown > 0.0):
		gold += 15
		total_gold_earned += 15
		var sp0: Vector2i = map_builder.paths[0][0]
		hud.add_floating_text(map_builder.tile_to_world(sp0.x, sp0.y, map_builder.get_road_y(sp0) + 3.0), "+15g Vorlauf-Bonus!", Color(1.0, 0.88, 0.30), true)

	var starting_wave_num := current_wave_idx + 1
	_forced_portals_this_wave = _activate_due_dynamic_paths(starting_wave_num)
	_check_dynamic_path_announcements(starting_wave_num)

	var waves: Array = level_def["waves"]
	var wdef: Dictionary = waves[current_wave_idx]
	var plan := get_wave_portal_plan(current_wave_idx)
	var act_portals: Array = plan["active"]
	var p_mode: String = str(plan["mode"])
	map_builder.set_active_portals(act_portals)
	current_wave_idx += 1
	wave_active = true
	wave_countdown = 0.0

	var has_boss := not _forced_portals_this_wave.is_empty()
	var raw_items: Array[Dictionary] = []
	var groups: Array = wdef["groups"]
	for g_idx in range(groups.size()):
		var grp: Dictionary = groups[g_idx]
		var gtype: String = grp["type"]
		if bool(WaveData.get_enemy_def(gtype)["is_boss"]):
			has_boss = true
		var count := int(grp["count"])
		for i in range(count):
			var assigned_p: int = int(act_portals[0])
			if p_mode == "group_split" and act_portals.size() > 1:
				assigned_p = int(act_portals[g_idx % act_portals.size()]) if groups.size() > 1 else int(act_portals[i % act_portals.size()])
			elif p_mode == "all" and act_portals.size() > 1:
				assigned_p = int(act_portals[(raw_items.size()) % act_portals.size()])
			raw_items.append({
				"type": gtype,
				"interval": float(grp["interval"]),
				"hp_mult": float(wdef["hp_mult"]),
				"portal": assigned_p,
				"extra_delay": 0.0,
			})

	if p_mode == "staggered" and act_portals.size() >= 2 and raw_items.size() >= 2:
		var split_idx := raw_items.size() / 2
		var p_first: int = int(act_portals[0])
		var p_second: int = int(act_portals[1])
		for ri in range(raw_items.size()):
			raw_items[ri]["portal"] = p_first if ri < split_idx else p_second
		raw_items[split_idx]["extra_delay"] = 2.4

	_wave_speed_mult = 1.0
	_wave_bounty_mult = 1.0
	_wave_hp_mult = 1.0
	_wave_surprise_text = ""
	_wave_surprise = wdef.get("surprise", {})
	if not _wave_surprise.is_empty():
		var sk := str(_wave_surprise.get("kind", ""))
		match sk:
			"ambush":
				var amb_p := -1
				for pi in range(map_builder.get_path_count()):
					if not act_portals.has(pi):
						amb_p = pi
				if amb_p < 0:
					amb_p = map_builder.get_path_count() - 1
				var amb_type := str(_wave_surprise.get("type", "orc"))
				var amb_cnt := int(_wave_surprise.get("count", 6))
				for ai in range(amb_cnt):
					raw_items.append({
						"type": amb_type,
						"interval": 0.55,
						"hp_mult": float(wdef["hp_mult"]),
						"portal": amb_p,
						"extra_delay": 5.0 if ai == 0 else 0.0,
					})
				if not act_portals.has(amb_p):
					act_portals.append(amb_p)
					map_builder.set_active_portals(act_portals)
				_wave_surprise_text = "HINTERHALT aus Tor %d: %dx %s!" % [amb_p + 1, amb_cnt, str(WaveData.get_enemy_def(amb_type)["name"])]
				has_boss = true
			"rush":
				_wave_speed_mult = float(_wave_surprise.get("speed", 1.35))
				_wave_surprise_text = "STURMLAUF: Alle Gegner sind +%d%% schneller!" % int(round((_wave_speed_mult - 1.0) * 100.0))
			"goldrain":
				_wave_bounty_mult = float(_wave_surprise.get("bounty", 2.0))
				_wave_hp_mult = float(_wave_surprise.get("hp", 1.15))
				_wave_surprise_text = "GOLDREGEN: Doppelte Beute, Gegner +%d%% LP!" % int(round((_wave_hp_mult - 1.0) * 100.0))
			"supply":
				_wave_surprise_text = "NACHSCHUB-KISTE: +%dg nach dieser Welle!" % int(_wave_surprise.get("gold", 150))
			"bloodmoon":
				_wave_hp_mult = float(_wave_surprise.get("hp", 1.20))
				_wave_surprise_text = "BLUTMOND: Gegner +%d%% LP, Belohnung +%d Leben & +%dg!" % [
					int(round((_wave_hp_mult - 1.0) * 100.0)),
					int(_wave_surprise.get("lives", 2)),
					int(_wave_surprise.get("gold", 150)),
				]
		var sp_idx := int(act_portals[0]) if not act_portals.is_empty() else 0
		var sp_pos: Vector3 = map_builder.get_portal_world_positions()[clampi(sp_idx, 0, maxi(0, map_builder.get_portal_world_positions().size() - 1))]
		hud.add_floating_text(sp_pos + Vector3(0.0, 5.0, 0.0), "UEBERRASCHUNG! " + _wave_surprise_text, Color(0.86, 0.52, 1.0), true)

	for ri in raw_items:
		_spawn_queue.append(ri)

	if not _spawn_queue.is_empty():
		_spawn_timer = 0.15

	audio_mgr.play("wave_boss" if has_boss else "wave", -4.0)
	var intel := get_wave_intel(current_wave_idx - 1)
	var status_tag := "BOSS-ANGRIFF!" if has_boss else "ANGRIFF LAEUFT!"
	hud.show_wave_announcement(intel, status_tag, 5.5)
	_refresh_hud()


func _spawn_enemy(enemy_type: String, hp_mult: float, p_idx: int, start_dist: float) -> void:
	var ddef := DifficultyData.get_diff(difficulty_idx)
	var mmods := _get_mutator_enemy_mods()
	var e := Enemy.new()
	enemies_node.add_child(e)
	e.setup(enemy_type, hp_mult * float(ddef["hp_mult"]) * float(mmods["hp_mult"]) * _wave_hp_mult, map_builder, p_idx, start_dist, float(ddef["speed_mult"]) * float(mmods["spd_mult"]) * _wave_speed_mult, float(ddef["armor_mult"]))
	if float(mmods["armor_bonus"]) > 0.0:
		e.armor += float(mmods["armor_bonus"])
	e.died.connect(_on_enemy_died)
	e.leaked.connect(_on_enemy_leaked)
	e.healed_pulse.connect(func(pos: Vector3, rad: float): proj_manager.spawn_heal_vfx(pos, rad))
	e.summoned_units.connect(_on_enemy_summoned)


func _on_enemy_summoned(summoner: Enemy, unit_type: String, cnt: int) -> void:
	if not is_instance_valid(summoner) or summoner.is_dead:
		return
	var w_idx := clampi(current_wave_idx - 1, 0, maxi(0, (level_def.get("waves", []) as Array).size() - 1))
	var waves: Array = level_def.get("waves", [])
	var hp_mult := float(waves[w_idx]["hp_mult"]) * 0.72 if w_idx < waves.size() else 1.0
	for k in range(cnt):
		var sd := maxf(0.0, summoner.path_distance - 0.8 - float(k) * 0.85)
		_spawn_enemy(unit_type, hp_mult, summoner.path_idx, sd)
	proj_manager.spawn_heal_vfx(summoner.global_position + Vector3(0.0, 0.5, 0.0), 2.5)
	hud.add_floating_text(summoner.global_position + Vector3(0.0, 3.0, 0.0), "BESCHWOERUNG!", Color(0.80, 0.48, 1.0), true)


func _on_enemy_died(e: Enemy, killer: Node) -> void:
	total_kills += 1
	if e.is_mechanical:
		mech_kills += 1
	if e.is_ethereal:
		ethereal_kills += 1
	if e.enemy_id == "frost_wyrm":
		boss_wyrm_kills += 1
	if e.is_boss:
		boss_kills += 1

	var bounty_mult := 1.0
	for c in towers_node.get_children():
		if c is Tower:
			var t := c as Tower
			var tdef := TowerData.get_def(t.tower_id)
			var br := float(tdef["bounty_aura_radius"])
			if br > 0.0 and e.global_position.distance_to(t.global_position) <= br:
				bounty_mult = maxf(bounty_mult, 1.0 + float(tdef["bounty_bonus_mult"]))
	if active_mutator == "gold_rush":
		bounty_mult *= 1.35
	if active_mutator == "boss_bounty" and e.is_boss:
		bounty_mult *= 2.5
		var life_cap := get_boss_bounty_life_cap()
		if lives < life_cap:
			lives = mini(lives + 1, life_cap)
			hud.add_floating_text(e.global_position + Vector3(0.0, 3.6, 0.0), "+1 LEBEN! KOPFGELD!", Color(0.35, 1.0, 0.55), true)
		else:
			hud.add_floating_text(e.global_position + Vector3(0.0, 3.6, 0.0), "KOPFGELD! +150% GOLD!", Color(1.0, 0.82, 0.30), true)

	bounty_mult *= _wave_bounty_mult
	var gained := int(round(float(e.bounty) * bounty_mult))
	gold += gained
	total_gold_earned += gained

	if is_instance_valid(killer) and killer is Tower:
		(killer as Tower).record_kill()

	if e.drops_on_death != "" and e.drops_count > 0:
		var w_idx := maxi(0, current_wave_idx - 1)
		var waves: Array = level_def["waves"]
		var hp_mult := float(waves[w_idx]["hp_mult"]) * 0.85
		for k in range(e.drops_count):
			var offset_d := maxf(0.0, e.path_distance + float(k - 1) * 0.9)
			_spawn_enemy(e.drops_on_death, hp_mult, e.path_idx, offset_d)
		hud.add_floating_text(e.global_position + Vector3(0.0, 2.8, 0.0), "Abwurf!", Color(1.0, 0.65, 0.25), true)

	if e.is_mechanical:
		audio_mgr.play("death_mech", -8.0)
	elif e.is_ethereal:
		audio_mgr.play("death_ghost", -8.0)
	audio_mgr.play("gold", -15.0)
	hud.add_floating_text(e.global_position + Vector3(0.0, 2.2, 0.0), "+%dg" % gained, Color(1.0, 0.88, 0.25))


func _on_enemy_leaked(e: Enemy) -> void:
	total_leaked += 1
	if e.is_flying:
		air_leaks += 1
	lives = maxi(0, lives - e.lives_cost)
	audio_mgr.play("leak", -6.0)
	var cit := map_builder.citadel_coord
	hud.add_floating_text(map_builder.tile_to_world(cit.x, cit.y, 3.2), "-%d Leben!" % e.lives_cost, Color(1.0, 0.28, 0.25), true)
	if lives <= 0 and not game_over:
		_end_game(false)


func _on_wave_cleared() -> void:
	wave_active = false
	var bonus := 32 + current_wave_idx * 7
	gold += bonus
	total_gold_earned += bonus

	if not _wave_surprise.is_empty():
		surprises_survived += 1
		if str(_wave_surprise.get("kind", "")) == "supply":
			var sg := int(_wave_surprise.get("gold", 150))
			gold += sg
			total_gold_earned += sg
			hud.add_floating_text(map_builder.get_bank_world() + Vector3(0.0, 4.4, 0.0), "NACHSCHUB-KISTE! +%dg" % sg, Color(1.0, 0.88, 0.30), true)
		elif str(_wave_surprise.get("kind", "")) == "bloodmoon":
			var bg := int(_wave_surprise.get("gold", 150))
			var bl := int(_wave_surprise.get("lives", 2))
			var cap := get_boss_bounty_life_cap() if active_mutator == "boss_bounty" else (_start_lives + 6)
			lives = mini(cap, lives + bl)
			gold += bg
			total_gold_earned += bg
			hud.add_floating_text(map_builder.get_bank_world() + Vector3(0.0, 4.4, 0.0), "BLUTMOND BESIEGT! +%d Leben & +%dg" % [bl, bg], Color(1.0, 0.42, 0.45), true)
	_wave_surprise = {}
	_wave_surprise_text = ""
	_wave_speed_mult = 1.0
	_wave_bounty_mult = 1.0
	_wave_hp_mult = 1.0

	var vault_gold := 0
	for c in towers_node.get_children():
		if c is Tower:
			var t := c as Tower
			vault_gold += int(TowerData.get_def(t.tower_id)["gold_per_wave"])
	if vault_gold > 0:
		gold += vault_gold
		total_gold_earned += vault_gold

	bank_mgr.advance_wave()

	wave_logs.append({
		"wave": current_wave_idx,
		"gold": gold,
		"lives": lives,
		"kills": total_kills,
		"leaked": total_leaked,
		"towers": towers_node.get_child_count(),
		"bank_locked": bank_mgr.get_locked_principal(),
		"bank_interest": bank_mgr.total_interest_earned,
	})

	var cit := map_builder.citadel_coord
	var msg := "Welle %d geschafft! +%dg" % [current_wave_idx, bonus + vault_gold]
	hud.add_floating_text(map_builder.tile_to_world(cit.x, cit.y, 4.0), msg, Color(0.42, 1.0, 0.52), true)

	if current_wave_idx >= _get_total_waves():
		if not _forced_portals_this_wave.is_empty():
			dynamic_breaches_survived += _forced_portals_this_wave.size()
			_forced_portals_this_wave.clear()
		_end_game(true)
	else:
		if not _forced_portals_this_wave.is_empty():
			dynamic_breaches_survived += _forced_portals_this_wave.size()
			_forced_portals_this_wave.clear()
		audio_mgr.play("wave_clear", -6.0)
		if auto_wave_enabled:
			wave_countdown = 10.0
		_check_dynamic_path_announcements(current_wave_idx + 1)
		var next_plan := get_wave_portal_plan(current_wave_idx)
		map_builder.set_active_portals(next_plan["active"])
		hud.show_wave_announcement(get_wave_intel(current_wave_idx), "NAECHSTE WELLE (VORSCHAU)", 6.0)
	_refresh_hud()


func toggle_speed() -> void:
	if speed_mult < 1.5:
		speed_mult = 2.0
	elif speed_mult < 2.5:
		speed_mult = 3.0
	else:
		speed_mult = 1.0
	Engine.time_scale = speed_mult
	_refresh_hud()


func _on_settings_changed(vol: float, is_muted: bool, auto_w: bool, def_speed: float) -> void:
	audio_mgr.master_volume = vol
	audio_mgr.muted = is_muted
	auto_wave_enabled = auto_w
	default_speed_mult = clampf(def_speed, 1.0, 3.0)
	_save_progress()


func sanitize_profile_name(raw: String) -> String:
	var trimmed := raw.strip_edges()
	var out := ""
	var last_space := false
	for i in range(trimmed.length()):
		var ch := trimmed.substr(i, 1)
		var code := ch.unicode_at(0)
		var ok := (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or ch in ["_", "-", " ", "ä", "ö", "ü", "Ä", "Ö", "Ü", "ß"]
		if ok:
			if ch == " ":
				if not last_space and out.length() > 0:
					out += " "
				last_space = true
			else:
				out += ch
				last_space = false
			if out.length() >= 20:
				break
	return out.strip_edges()


func is_level_unlocked(idx: int) -> bool:
	var max_idx := CampaignData.get_level_count() - 1
	var clamped := clampi(idx, 0, max_idx)
	return unlock_all_levels or clamped <= unlocked_level or int(campaign_stars.get(clamped, 0)) > 0


func get_max_unlocked_level() -> int:
	var max_idx := CampaignData.get_level_count() - 1
	if unlock_all_levels:
		return max_idx
	var best := clampi(unlocked_level, 0, max_idx)
	for k in campaign_stars.keys():
		var ki := int(k)
		if int(campaign_stars[k]) > 0 and ki + 1 > best:
			best = mini(ki + 1, max_idx)
	return best


func get_profile_names() -> Array[String]:
	var names: Array[String] = []
	for k in profiles.keys():
		names.append(str(k))
	names.sort()
	return names


func _get_total_stars() -> int:
	var tot := 0
	for k in campaign_stars.keys():
		tot += clampi(int(campaign_stars[k]), 0, 3)
	return tot


func get_profile_state() -> Dictionary:
	return {
		"active_name": active_profile_name,
		"profiles": get_profile_names(),
		"unlocked_level": get_max_unlocked_level(),
		"unlock_all": unlock_all_levels,
		"total_stars": _get_total_stars(),
	}


func _make_empty_profile_dict() -> Dictionary:
	return {
		"difficulty_idx": 1,
		"selected_menu_level_idx": 0,
		"unlocked_level": 0,
		"unlock_all": false,
		"campaign_stars": {},
		"campaign_stars_by_diff": {},
	}


func _sync_active_profile_to_dict() -> void:
	var stars_str := {}
	for k in campaign_stars.keys():
		stars_str[str(k)] = clampi(int(campaign_stars[k]), 0, 3)
	profiles[active_profile_name] = {
		"difficulty_idx": difficulty_idx,
		"selected_menu_level_idx": selected_menu_level_idx,
		"unlocked_level": unlocked_level,
		"unlock_all": unlock_all_levels,
		"campaign_stars": stars_str,
		"campaign_stars_by_diff": campaign_stars_by_diff.duplicate(),
	}


func _apply_profile_dict(pname: String) -> void:
	var max_lvl := CampaignData.get_level_count()
	var pdict: Dictionary = profiles.get(pname, _make_empty_profile_dict())
	active_profile_name = pname
	difficulty_idx = clampi(int(pdict.get("difficulty_idx", 1)), 0, DifficultyData.get_count() - 1)
	selected_menu_diff_idx = difficulty_idx
	unlock_all_levels = bool(pdict.get("unlock_all", false))
	campaign_stars.clear()
	var raw_stars: Variant = pdict.get("campaign_stars", {})
	if typeof(raw_stars) == TYPE_DICTIONARY:
		for k in (raw_stars as Dictionary).keys():
			var ki := int(k)
			if ki >= 0 and ki < max_lvl:
				campaign_stars[ki] = clampi(int((raw_stars as Dictionary)[k]), 0, 3)
	campaign_stars_by_diff.clear()
	var raw_sd: Variant = pdict.get("campaign_stars_by_diff", {})
	if typeof(raw_sd) == TYPE_DICTIONARY:
		var cnt := 0
		for k in (raw_sd as Dictionary).keys():
			if cnt >= 256:
				break
			campaign_stars_by_diff[str(k)] = clampi(int((raw_sd as Dictionary)[k]), 0, 3)
			cnt += 1
	unlocked_level = clampi(int(pdict.get("unlocked_level", 0)), 0, max_lvl - 1)
	unlocked_level = maxi(unlocked_level, get_max_unlocked_level()) if not unlock_all_levels else unlocked_level
	selected_menu_level_idx = clampi(int(pdict.get("selected_menu_level_idx", 0)), 0, max_lvl - 1)
	if not is_level_unlocked(selected_menu_level_idx):
		selected_menu_level_idx = 0


func select_or_create_profile(raw_name: String) -> String:
	var clean := sanitize_profile_name(raw_name)
	if clean == "":
		hud.show_banner("Bitte gueltigen Spielernamen eingeben (Buchstaben/Zahlen, max. 20 Zeichen).", 2.2)
		return ""
	_sync_active_profile_to_dict()
	var is_new := not profiles.has(clean)
	if is_new:
		profiles[clean] = _make_empty_profile_dict()
	_apply_profile_dict(clean)
	_save_progress()
	if in_main_menu and not has_active_match:
		load_level(selected_menu_level_idx, selected_menu_diff_idx, true)
	else:
		_refresh_hud()
	hud.show_banner(("Neues Profil '%s' angelegt!" if is_new else "Profil '%s' geladen!") % clean, 2.0)
	return clean


func set_unlock_all_levels(enabled: bool) -> void:
	unlock_all_levels = enabled
	if not unlock_all_levels and not is_level_unlocked(selected_menu_level_idx):
		selected_menu_level_idx = get_max_unlocked_level()
	_save_progress()
	_refresh_hud()
	hud.show_banner(("Alle %d Level freigeschaltet!" % CampaignData.get_level_count()) if enabled else "Kampagnen-Freischaltung aktiv (Siege schalten Level frei).", 2.0)


func export_save_code() -> String:
	_sync_active_profile_to_dict()
	var stars_str := {}
	for k in campaign_stars.keys():
		stars_str[str(k)] = clampi(int(campaign_stars[k]), 0, 3)
	var payload := {
		"v": 2,
		"n": active_profile_name,
		"u": unlocked_level,
		"a": unlock_all_levels,
		"s": stars_str,
		"sd": campaign_stars_by_diff,
	}
	var bytes := JSON.stringify(payload).to_utf8_buffer()
	var code := "BVL2:" + Marshalls.raw_to_base64(bytes)
	if not OS.has_feature("headless"):
		DisplayServer.clipboard_set(code)
	return code


func import_save_code(raw_code: String) -> Dictionary:
	var cleaned := raw_code.strip_edges()
	if cleaned.length() < 8 or cleaned.length() > 8192 or not cleaned.begins_with("BVL2:"):
		return {"ok": false, "message": "Ungueltiger Code (muss mit 'BVL2:' beginnen)."}
	var b64 := cleaned.substr(5)
	var raw_bytes := Marshalls.base64_to_raw(b64)
	if raw_bytes.is_empty():
		return {"ok": false, "message": "Spielstand-Code konnte nicht dekodiert werden."}
	var parsed: Variant = JSON.parse_string(raw_bytes.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "message": "Spielstand-Code beschaedigt (kein gueltiges Format)."}
	var d: Dictionary = parsed
	if int(d.get("v", 0)) != 2:
		return {"ok": false, "message": "Unbekannte Spielstand-Version."}
	var pname := sanitize_profile_name(str(d.get("n", "Spieler")))
	if pname == "":
		pname = "Spieler"
	var max_lvl := CampaignData.get_level_count()
	var new_stars := {}
	if typeof(d.get("s", null)) == TYPE_DICTIONARY:
		for k in (d["s"] as Dictionary).keys():
			var ki := int(k)
			if ki >= 0 and ki < max_lvl:
				new_stars[str(ki)] = clampi(int((d["s"] as Dictionary)[k]), 0, 3)
	var new_sd := {}
	if typeof(d.get("sd", null)) == TYPE_DICTIONARY:
		var cnt := 0
		for k in (d["sd"] as Dictionary).keys():
			if cnt >= 256:
				break
			new_sd[str(k)] = clampi(int((d["sd"] as Dictionary)[k]), 0, 3)
			cnt += 1
	var unl := clampi(int(d.get("u", 0)), 0, max_lvl - 1)
	var unl_all := bool(d.get("a", false))
	_sync_active_profile_to_dict()
	profiles[pname] = {
		"difficulty_idx": difficulty_idx,
		"selected_menu_level_idx": mini(unl, max_lvl - 1),
		"unlocked_level": unl,
		"unlock_all": unl_all,
		"campaign_stars": new_stars,
		"campaign_stars_by_diff": new_sd,
	}
	_apply_profile_dict(pname)
	_save_progress()
	if in_main_menu and not has_active_match:
		load_level(selected_menu_level_idx, selected_menu_diff_idx, true)
	else:
		_refresh_hud()
	return {"ok": true, "message": "Profil '%s' (Freigeschaltet: %d/%d) erfolgreich geladen!" % [pname, get_max_unlocked_level() + 1, max_lvl]}


func _reset_progress() -> void:
	campaign_stars.clear()
	campaign_stars_by_diff.clear()
	unlocked_level = 0
	unlock_all_levels = false
	selected_menu_level_idx = 0
	_save_progress()
	if in_main_menu and not has_active_match:
		load_level(0, selected_menu_diff_idx, true)
	else:
		_refresh_hud()


func _build_save_envelope() -> Dictionary:
	_sync_active_profile_to_dict()
	return {
		"version": 2,
		"active_profile": active_profile_name,
		"master_volume": audio_mgr.master_volume,
		"muted": audio_mgr.muted,
		"auto_wave_enabled": auto_wave_enabled,
		"default_speed_mult": default_speed_mult,
		"profiles": profiles,
	}


func _is_safe_b64(s: String) -> bool:
	if s.is_empty():
		return false
	for i in range(s.length()):
		var c := s.unicode_at(i)
		var ok := (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 43 or c == 47 or c == 61
		if not ok:
			return false
	return true


func _save_progress() -> void:
	var envelope := _build_save_envelope()
	var json_str := JSON.stringify(envelope, "\t")
	var tmp_path := PROFILES_PATH + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f:
		f.store_string(json_str)
		f.close()
		var dir := DirAccess.open("user://")
		if dir and dir.rename(tmp_path.get_file(), PROFILES_PATH.get_file()) == OK:
			pass
		else:
			var f_direct := FileAccess.open(PROFILES_PATH, FileAccess.WRITE)
			if f_direct:
				f_direct.store_string(json_str)
				f_direct.close()
	else:
		var f_direct2 := FileAccess.open(PROFILES_PATH, FileAccess.WRITE)
		if f_direct2:
			f_direct2.store_string(json_str)
			f_direct2.close()

	if OS.has_feature("web"):
		var b64 := Marshalls.raw_to_base64(JSON.stringify(envelope).to_utf8_buffer())
		if _is_safe_b64(b64):
			JavaScriptBridge.eval("try { window.localStorage.setItem('%s', '%s'); } catch(e) {}" % [WEB_STORAGE_KEY, b64])


func _apply_loaded_envelope(d: Dictionary) -> void:
	audio_mgr.master_volume = clampf(float(d.get("master_volume", 0.85)), 0.0, 1.0)
	audio_mgr.muted = bool(d.get("muted", false))
	auto_wave_enabled = bool(d.get("auto_wave_enabled", true))
	default_speed_mult = clampf(float(d.get("default_speed_mult", 1.0)), 1.0, 3.0)
	profiles.clear()
	if typeof(d.get("profiles", null)) == TYPE_DICTIONARY:
		var raw_profs: Dictionary = d["profiles"]
		var count_p := 0
		for k in raw_profs.keys():
			if count_p >= 32:
				break
			var clean := sanitize_profile_name(str(k))
			if clean != "" and typeof(raw_profs[k]) == TYPE_DICTIONARY:
				profiles[clean] = raw_profs[k]
				count_p += 1
	if profiles.is_empty():
		profiles["Kommandant"] = _make_empty_profile_dict()
	var req_active := sanitize_profile_name(str(d.get("active_profile", "Kommandant")))
	if not profiles.has(req_active):
		req_active = get_profile_names()[0]
	_apply_profile_dict(req_active)


func _load_progress() -> void:
	if OS.has_feature("web"):
		var web_raw: Variant = JavaScriptBridge.eval("(function(){ try { return window.localStorage.getItem('%s') || ''; } catch(e) { return ''; } })()" % WEB_STORAGE_KEY)
		var b64 := str(web_raw) if web_raw != null else ""
		if b64 != "" and b64.length() <= 131072:
			var bytes := Marshalls.base64_to_raw(b64)
			if not bytes.is_empty():
				var parsed_web: Variant = JSON.parse_string(bytes.get_string_from_utf8())
				if typeof(parsed_web) == TYPE_DICTIONARY and int((parsed_web as Dictionary).get("version", 0)) == 2:
					_apply_loaded_envelope(parsed_web as Dictionary)
					return

	if FileAccess.file_exists(PROFILES_PATH):
		var pf := FileAccess.open(PROFILES_PATH, FileAccess.READ)
		if pf:
			if pf.get_length() <= 131072:
				var parsed_p: Variant = JSON.parse_string(pf.get_as_text())
				pf.close()
				if typeof(parsed_p) == TYPE_DICTIONARY and int((parsed_p as Dictionary).get("version", 0)) == 2:
					_apply_loaded_envelope(parsed_p as Dictionary)
					return
			else:
				pf.close()

	# Migrate legacy save or bootstrap fresh default profile
	profiles.clear()
	profiles["Kommandant"] = _make_empty_profile_dict()
	active_profile_name = "Kommandant"
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f and f.get_length() <= 65536:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				var d: Dictionary = parsed
				difficulty_idx = clampi(int(d.get("difficulty_idx", 1)), 0, DifficultyData.get_count() - 1)
				selected_menu_diff_idx = difficulty_idx
				selected_menu_level_idx = clampi(int(d.get("selected_menu_level_idx", 0)), 0, CampaignData.get_level_count() - 1)
				audio_mgr.master_volume = clampf(float(d.get("master_volume", 0.85)), 0.0, 1.0)
				audio_mgr.muted = bool(d.get("muted", false))
				auto_wave_enabled = bool(d.get("auto_wave_enabled", true))
				if d.has("default_speed_mult"):
					default_speed_mult = clampf(float(d.get("default_speed_mult", 1.0)), 1.0, 3.0)
				elif bool(d.get("default_speed_2x", false)):
					default_speed_mult = 2.0
				var max_lvl := CampaignData.get_level_count()
				if typeof(d.get("campaign_stars", null)) == TYPE_DICTIONARY:
					for k in (d["campaign_stars"] as Dictionary).keys():
						var k_int := int(k)
						if k_int >= 0 and k_int < max_lvl:
							var st := clampi(int((d["campaign_stars"] as Dictionary)[k]), 0, 3)
							campaign_stars[k_int] = st
							if st > 0:
								unlocked_level = maxi(unlocked_level, mini(k_int + 1, max_lvl - 1))
				if typeof(d.get("campaign_stars_by_diff", null)) == TYPE_DICTIONARY:
					var count_d := 0
					for k in (d["campaign_stars_by_diff"] as Dictionary).keys():
						if count_d >= 256:
							break
						campaign_stars_by_diff[str(k)] = clampi(int((d["campaign_stars_by_diff"] as Dictionary)[k]), 0, 3)
						count_d += 1
		elif f:
			f.close()
	_sync_active_profile_to_dict()


func get_mission_status() -> Dictionary:
	var mid: String = level_def.get("mission_id", "")
	var mdesc: String = level_def.get("mission_desc", "")
	var done := false
	var prog := ""
	match mid:
		"l1_basics":
			done = lives >= 15 and tier2_plus_evolutions >= 2
			prog = "Leben %d/15 | Stufe2+ %d/2" % [lives, tier2_plus_evolutions]
		"no_air_leaks":
			done = air_leaks == 0
			prog = "Luft-Lecks: %d (Ziel: 0)" % air_leaks
		"kill_mechs":
			done = mech_kills >= 8
			prog = "Mechs zerstoert: %d / 8" % mech_kills
		"kill_ethereal":
			done = ethereal_kills >= 12
			prog = "Geister gebannt: %d / 12" % ethereal_kills
		"bank_interest":
			done = bank_mgr.total_interest_earned >= 100
			prog = "Bank-Zinsen: %dg / 100g" % bank_mgr.total_interest_earned
		"dual_defense":
			done = lives >= 12
			prog = "Zitadelle Leben: %d / 12" % lives
		"slay_frostwyrm":
			done = boss_wyrm_kills >= 1
			prog = "Frostwyrm besiegt: %d / 1" % boss_wyrm_kills
		"tier3_count":
			var cnt := _count_tier3_towers()
			done = cnt >= 4
			prog = "Meistertuerme (Stufe 3): %d / 4" % cnt
		"distinct_tier3":
			var dcnt := _count_distinct_tier3_towers()
			done = dcnt >= 4
			prog = "Versch. Stufe-3-Tuerme: %d / 4" % dcnt
		"kill_bosses_3":
			done = boss_kills >= 3
			prog = "Bosse besiegt: %d / 3" % boss_kills
		"kill_bosses_5":
			done = boss_kills >= 5
			prog = "Bosse besiegt: %d / 5" % boss_kills
		"overcharge_3":
			var occ := _count_overcharged_towers()
			done = occ >= 3
			prog = "Meister-Raenge: %d / 3" % occ
		"bank_tycoon":
			done = bank_mgr.total_interest_earned >= 250
			prog = "Bank-Zinsen: %dg / 250g" % bank_mgr.total_interest_earned
		"flawless_citadel":
			done = lives >= 18
			prog = "Zitadelle Leben: %d / 18" % lives
		"high_ground_3":
			var hg := _count_high_ground_towers()
			done = hg >= 3
			prog = "Hoehen-Tuerme (E1/E2): %d / 3" % hg
		"surprise_hunter":
			done = surprises_survived >= 5 and lives >= 10
			prog = "Ueberraschungen %d/5 | Leben %d/10" % [surprises_survived, lives]
		"survive_breaches":
			var need_b := maxi(1, map_builder.get_dynamic_path_defs().size())
			done = dynamic_breaches_survived >= need_b and lives >= 12
			prog = "Durchbrueche %d/%d | Leben %d/12" % [dynamic_breaches_survived, need_b, lives]
		"grand_finale":
			done = boss_kills >= 6 and lives >= 10
			prog = "Bosse %d/6 | Leben %d/10" % [boss_kills, lives]
		_:
			done = total_kills > 0
			prog = "Alle Wellen bezwingen"
	return {"desc": mdesc, "done": done, "progress": prog}


func _count_high_ground_towers() -> int:
	var cnt := 0
	for c in towers_node.get_children():
		if c is Tower:
			if (c as Tower).elevation_tier >= 1:
				cnt += 1
	return cnt


func _count_overcharged_towers() -> int:
	var cnt := 0
	for c in towers_node.get_children():
		if c is Tower:
			if (c as Tower).overcharge_rank >= 1:
				cnt += 1
	return cnt


func _count_tier3_towers() -> int:
	var cnt := 0
	for c in towers_node.get_children():
		if c is Tower:
			if int(TowerData.get_def((c as Tower).tower_id)["tier"]) == 3:
				cnt += 1
	return cnt


func _count_distinct_tier3_towers() -> int:
	var seen := {}
	for c in towers_node.get_children():
		if c is Tower:
			var tid := (c as Tower).tower_id
			if int(TowerData.get_def(tid)["tier"]) == 3:
				seen[tid] = true
	return seen.size()


func _get_total_waves() -> int:
	if level_def.has("waves"):
		return (level_def["waves"] as Array).size()
	return 1


func _end_game(victory: bool) -> void:
	game_over = true
	Engine.time_scale = 1.0
	audio_mgr.play("victory" if victory else "defeat", -4.0)
	var mstat := get_mission_status()
	var stars := 0
	if victory:
		stars = 1
		if lives >= 12:
			stars += 1
		if bool(mstat["done"]):
			stars += 1
		var prev := int(campaign_stars.get(current_level_idx, 0))
		campaign_stars[current_level_idx] = maxi(prev, stars)
		var dkey := "%d_%d" % [current_level_idx, difficulty_idx]
		campaign_stars_by_diff[dkey] = maxi(int(campaign_stars_by_diff.get(dkey, 0)), stars)
		unlocked_level = maxi(unlocked_level, mini(current_level_idx + 1, CampaignData.get_level_count() - 1))
		_save_progress()

	var mvp_name := "Keine"
	var mvp_dmg := 0
	for c in towers_node.get_children():
		if c is Tower:
			var t := c as Tower
			if int(round(t.total_damage)) > mvp_dmg:
				mvp_dmg = int(round(t.total_damage))
				mvp_name = TowerData.get_def(t.tower_id)["name"]

	var has_next := victory and current_level_idx < CampaignData.get_level_count() - 1
	hud.show_end_screen(victory, current_wave_idx if victory else maxi(0, current_wave_idx - 1), _get_total_waves(), total_kills, towers_built_count, evolutions_done_count, mvp_name, mvp_dmg, stars, mstat, has_next, difficulty_idx)


func get_wave_intel(wave_zero_idx: int) -> Dictionary:
	var waves: Array = level_def.get("waves", [])
	if waves.is_empty():
		return {}
	var idx := clampi(wave_zero_idx, 0, waves.size() - 1)
	var wdef: Dictionary = waves[idx]
	var ddef := DifficultyData.get_diff(difficulty_idx)
	var mmods := _get_mutator_enemy_mods()
	var hp_scale := float(wdef["hp_mult"]) * float(ddef["hp_mult"]) * float(mmods["hp_mult"])
	var spd_scale := float(ddef["speed_mult"]) * float(mmods["spd_mult"])
	var arm_scale := float(ddef["armor_mult"])
	var arm_bonus := float(mmods["armor_bonus"])

	var agg := {}
	var order: Array[String] = []
	var has_boss := false
	for grp in wdef["groups"]:
		var eid: String = grp["type"]
		var cnt := int(grp["count"])
		if not agg.has(eid):
			agg[eid] = 0
			order.append(eid)
		agg[eid] = int(agg[eid]) + cnt

	var units := []
	for eid in order:
		var ed := WaveData.get_enemy_def(eid)
		if bool(ed["is_boss"]):
			has_boss = true
		var base_bounty := int(ed["bounty"])
		var shown_bounty := int(round(float(base_bounty) * (1.35 if active_mutator == "gold_rush" else (2.5 if active_mutator == "boss_bounty" and bool(ed["is_boss"]) else 1.0))))
		units.append({
			"id": eid,
			"count": int(agg[eid]),
			"name": ed["name"],
			"class_tag": ed["class_tag"],
			"hp": int(round(float(ed["hp"]) * hp_scale)),
			"armor": round((float(ed["armor"]) * arm_scale + arm_bonus) * 10.0) / 10.0,
			"speed": round(float(ed["speed"]) * spd_scale * 10.0) / 10.0,
			"bounty": shown_bounty,
			"lives_cost": int(ed["lives_cost"]),
			"is_boss": bool(ed["is_boss"]),
			"is_flying": bool(ed["is_flying"]),
			"is_mechanical": bool(ed["is_mechanical"]),
			"is_ethereal": bool(ed["is_ethereal"]),
			"is_stealthed": bool(ed.get("is_stealthed", false)),
			"trait": WaveData.get_enemy_trait(eid),
		})
	var dyn_warn := ""
	var ddefs := map_builder.get_dynamic_path_defs()
	for di in range(ddefs.size()):
		if map_builder.is_dynamic_path_activated(di):
			continue
		var dd: Dictionary = ddefs[di]
		var uw := int(dd.get("unlock_wave", 999))
		var aw := int(dd.get("announce_wave", 999))
		var dname := str(dd.get("name", "Geheim-Weg"))
		if idx + 1 == uw:
			dyn_warn = "DURCHBRUCH JETZT! '%s' oeffnet sich als neuer Weg + Portal!" % dname
			break
		elif idx + 1 >= aw and idx + 1 < uw and dyn_warn == "":
			dyn_warn = "WEG-WARNUNG: In Welle %d bricht '%s' auf (roter Riss auf Karte)!" % [uw, dname]
	var sur_txt := ""
	if wdef.has("surprise"):
		if wave_active and idx == current_wave_idx - 1 and _wave_surprise_text != "":
			sur_txt = _wave_surprise_text
		else:
			sur_txt = "??? Diese Welle birgt eine UEBERRASCHUNG ???"
	var p_plan := get_wave_portal_plan(idx)
	return {
		"surprise_text": sur_txt,
		"wave_num": idx + 1,
		"total_waves": waves.size(),
		"title": wdef["title"],
		"has_boss": has_boss,
		"units": units,
		"portal_label": str(p_plan.get("label", "")),
		"active_portals": p_plan.get("active", [0]),
		"dynamic_warning": dyn_warn,
	}


func _refresh_hud() -> void:
	var wtitle := "Bereit zur Verteidigung"
	var waves: Array = level_def.get("waves", [])
	if current_wave_idx > 0 and current_wave_idx <= waves.size():
		wtitle = waves[current_wave_idx - 1]["title"]
	var preview_idx := current_wave_idx - 1 if wave_active and current_wave_idx > 0 else mini(current_wave_idx, maxi(0, waves.size() - 1))
	var remaining_waves := maxi(0, waves.size() - current_wave_idx)
	hud.update_state(level_def, gold, lives, current_wave_idx, _get_total_waves(), wtitle, wave_active, wave_countdown, speed_mult, selected_tower, active_build_id, get_mission_status(), campaign_stars, difficulty_idx, selected_menu_level_idx, auto_wave_enabled, default_speed_mult, get_wave_intel(preview_idx), remaining_waves, has_active_match and not game_over, selected_menu_diff_idx, get_profile_state())
