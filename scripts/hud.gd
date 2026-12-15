class_name GameHUD
extends CanvasLayer

signal build_requested(tower_id: String)
signal evolve_requested(target_id: String)
signal overcharge_requested
signal sell_requested
signal target_mode_cycled
signal next_wave_requested
signal speed_toggled
signal restart_requested
signal next_level_requested
signal level_selected(level_idx: int)
signal deposit_requested(amount: int, waves: int)
signal minimap_clicked(world_pos: Vector3)

signal menu_open_requested
signal menu_resume_requested
signal menu_preview_requested(level_idx: int)
signal menu_difficulty_changed(diff_idx: int)
signal menu_start_requested(level_idx: int, diff_idx: int)
signal settings_changed(vol: float, is_muted: bool, auto_wave: bool, default_speed: float)
signal reset_progress_requested
signal profile_selected(profile_name: String)
signal profile_created(profile_name: String)
signal unlock_all_toggled(enabled: bool)
signal save_code_export_requested
signal save_code_import_requested(code_text: String)

const RUNE_INFO := {
	"power": {
		"name": "Macht-Rune",
		"color_label": "Orange",
		"bonus": "+35% Schaden",
		"accent": Color(1.0, 0.44, 0.20),
	},
	"haste": {
		"name": "Eile-Rune",
		"color_label": "Cyan",
		"bonus": "+30% Tempo",
		"accent": Color(0.24, 0.90, 1.0),
	},
	"range": {
		"name": "Weitsicht-Rune",
		"color_label": "Gruen",
		"bonus": "+25% Reichweite",
		"accent": Color(0.35, 1.0, 0.50),
	},
}

class FloatText:
	var world_pos: Vector3
	var text: String
	var color: Color
	var timer := 1.0
	var max_timer := 1.0
	var big := false

var _game: Node
var _cam: RTSCamera
var _map: MapBuilder
var _enemies_node: Node3D
var _towers_node: Node3D
var _bank: BankManager
var _audio: AudioManager

var _battle_ui_root: Control
var _overlay_canvas: Control
var _minimap: Control

var _lbl_level: Label
var _lbl_diff_badge: Label
var _lbl_gold: Label
var _lbl_lives: Label
var _lbl_wave: Label
var _btn_wave: Button
var _btn_speed: Button
var _btn_bank: Button

var _mission_label: Label
var _mutator_panel: PanelContainer
var _mutator_label: Label
var _last_mutator_id := "__init__"
var _rune_tooltip_panel: PanelContainer
var _rune_tip_title: Label
var _rune_tip_bonus: Label
var _rune_tip_status: Label
var _last_rune_tip_sig := ""
var _zoom_slider: HSlider
var _updating_zoom_slider := false

var _lbl_sel_title: Label
var _lbl_sel_breadcrumb: Label
var _lbl_sel_stats: Label
var _lbl_sel_special: Label
var _btn_target_mode: Button
var _btn_sell: Button

var _cmd_title: Label
var _cmd_hint: Label
var _cmd_grid: GridContainer
var _cmd_buttons: Array[Button] = []
var _cmd_actions: Array[Callable] = []

var _banner_panel: PanelContainer
var _banner_label: Label
var _banner_timer := 0.0

var _wave_intel_panel: PanelContainer
var _wave_intel_title: Label
var _wave_intel_rows: VBoxContainer
var _wave_intel_timer := 0.0
var _wave_intel_manual := false

var _help_panel: PanelContainer
var _bank_modal: PanelContainer
var _bank_summary_lbl: Label
var _bank_amt_lbl: Label
var _bank_amount_slider: HSlider
var _bank_wave_btns: Array[Button] = []
var _bank_warn_lbl: Label
var _bank_preview_lbl: Label
var _bank_commit_btn: Button
var _bank_active_lbl: Label
var _tree_modal: PanelContainer

var _end_modal: PanelContainer
var _end_title: Label
var _end_body: Label
var _btn_next_level: Button

# MAIN MENU
var _main_menu_root: Control
var _menu_tab_btns: Array[Button] = []
var _menu_pages: Array[Control] = []
var _menu_diff_btns: Array[Button] = []
var _menu_diff_info: Label
var _menu_level_btns: Array[Button] = []
var _menu_start_summary: Label
var _menu_vol_slider: HSlider
var _menu_mute_btn: Button
var _menu_autowave_btn: Button
var _menu_speed_btn: Button
var _btn_menu_resume: Button
var _btn_menu_start: Button
var _menu_can_resume := false
var _menu_profile_label: Label
var _menu_profile_opt: OptionButton
var _menu_profile_input: LineEdit
var _menu_unlock_all_btn: Button
var _menu_settings_unlock_btn: Button
var _menu_save_code_input: LineEdit
var _menu_save_code_status: Label
var _updating_profile_opt := false
var _profile_state_cache: Dictionary = {}

# RESPONSIVE & MOBILE PORTRAIT REFS
var _top_bar: PanelContainer
var _top_bar_box: BoxContainer
var _top_info_row: HBoxContainer
var _top_btn_row: HBoxContainer
var _btn_tree: Button
var _btn_intel: Button
var _btn_help: Button
var _btn_menu_top: Button
var _mission_row: HBoxContainer
var _zoom_panel: PanelContainer
var _zoom_lbl: Label
var _btn_fit: Button
var _btn_map_toggle: Button
var _portrait_map_visible := false
var _bottom_box: BoxContainer
var _map_panel: PanelContainer
var _insp_panel: PanelContainer
var _cmd_panel: PanelContainer
var _help_rune_row: BoxContainer
var _tree_cols_boxes: Array[BoxContainer] = []
var _bank_amt_row: BoxContainer
var _end_btn_row: BoxContainer

var _menu_frame: PanelContainer
var _menu_hdr_box: BoxContainer
var _menu_sub_lbl: Label
var _menu_title_lbl: Label
var _menu_prof_box: BoxContainer
var _menu_prof_controls: BoxContainer
var _menu_prof_row1: HBoxContainer
var _menu_prof_sel_lbl: Label
var _menu_prof_row2: HBoxContainer
var _menu_body_box: BoxContainer
var _menu_nav_panel: PanelContainer
var _menu_nav_box: BoxContainer
var _menu_nav_spacer: Control
var _menu_diff_hdr_lbl: Label
var _menu_diff_grid: GridContainer
var _menu_lvl_hdr_box: BoxContainer
var _menu_lvl_hdr_lbl: Label
var _menu_lvl_grid: GridContainer
var _menu_lex_grid: GridContainer
var _menu_vol_box: BoxContainer
var _menu_opt_box: BoxContainer
var _menu_prog_box: BoxContainer
var _menu_save_box: BoxContainer
var _menu_vol_lbl: Label
var _menu_btn_prof_new: Button
var _menu_btn_reset: Button
var _menu_btn_code_exp: Button
var _menu_btn_code_imp: Button

var _float_texts: Array[FloatText] = []
var _gold_cache := 220
var _selected_tower: Tower = null
var _active_build_id := ""
var _menu_diff_idx := 1
var _menu_level_idx := 0
var _auto_wave_cache := true
var _def_speed_cache := 1.0
var _wave_intel_cache: Dictionary = {}
var _bank_sel_amount := 100
var _bank_sel_waves := 2
var _bank_remaining_waves := 5
var _updating_bank_slider := false
var _last_cmd_sig := ""
var _last_speed_int := -1


func setup(game: Node, cam: RTSCamera, map_ref: MapBuilder, enemies: Node3D, towers: Node3D, bank_ref: BankManager, audio_ref: AudioManager) -> void:
	_game = game
	_cam = cam
	_map = map_ref
	_enemies_node = enemies
	_towers_node = towers
	_bank = bank_ref
	_audio = audio_ref
	_build_ui()
	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()
	_apply_responsive_layout.call_deferred()


func set_main_menu_visible(vis: bool) -> void:
	if _main_menu_root:
		_main_menu_root.visible = vis
	if _battle_ui_root:
		_battle_ui_root.visible = not vis
	if vis:
		close_all_modals()


func select_main_menu_tab(tab_idx: int) -> void:
	for i in range(_menu_pages.size()):
		_menu_pages[i].visible = (i == tab_idx)
		_style_button(_menu_tab_btns[i], Color(0.92, 0.74, 0.28) if i == tab_idx else Color(0.45, 0.65, 0.90), i == tab_idx)
	if _audio and _main_menu_root and _main_menu_root.visible:
		_audio.play("ui_click", -14.0)


func show_banner(text: String, duration: float = 2.6) -> void:
	if _wave_intel_panel and _wave_intel_panel.visible and not _wave_intel_manual:
		_wave_intel_panel.visible = false
	_banner_label.text = text
	_banner_panel.visible = true
	_banner_timer = duration


func show_wave_announcement(intel: Dictionary, status_tag: String, duration: float = 5.8) -> void:
	if intel.is_empty():
		return
	if _banner_panel:
		_banner_panel.visible = false
	_wave_intel_cache = intel
	_populate_wave_intel_panel(intel, status_tag)
	_wave_intel_panel.visible = true
	_wave_intel_manual = false
	_wave_intel_timer = duration


func toggle_wave_intel_panel() -> void:
	if _wave_intel_panel.visible:
		_wave_intel_panel.visible = false
		_wave_intel_manual = false
	else:
		if not _wave_intel_cache.is_empty():
			_populate_wave_intel_panel(_wave_intel_cache, "WELLEN-ANALYSE")
			_wave_intel_panel.visible = true
			_wave_intel_manual = true
	if _audio:
		_audio.play("ui_click", -14.0)


func _populate_wave_intel_panel(intel: Dictionary, status_tag: String) -> void:
	if not _wave_intel_title or not _wave_intel_rows:
		return
	var has_boss := bool(intel.get("has_boss", false))
	var mobile := _is_mobile_mode()
	if mobile:
		_wave_intel_title.text = "W%d/%d: %s (%s)" % [
			int(intel.get("wave_num", 1)), int(intel.get("total_waves", 1)), intel.get("title", ""), status_tag
		]
	else:
		_wave_intel_title.text = "WELLE %d/%d: %s  |  %s" % [
			int(intel.get("wave_num", 1)), int(intel.get("total_waves", 1)), intel.get("title", ""), status_tag
		]
	_wave_intel_title.add_theme_font_size_override("font_size", 13 if mobile else 15)
	_wave_intel_title.add_theme_color_override("font_color", Color(1.0, 0.42, 0.28) if has_boss else Color(1.0, 0.88, 0.34))
	for c in _wave_intel_rows.get_children():
		c.queue_free()
	var sur_t := str(intel.get("surprise_text", ""))
	if sur_t != "":
		var slbl := Label.new()
		slbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		slbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slbl.add_theme_font_size_override("font_size", 11 if mobile else 12)
		slbl.add_theme_color_override("font_color", Color(0.86, 0.52, 1.0))
		slbl.text = sur_t
		_wave_intel_rows.add_child(slbl)
	var dwarn := str(intel.get("dynamic_warning", ""))
	if dwarn != "":
		var wlbl := Label.new()
		wlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wlbl.add_theme_font_size_override("font_size", 11 if mobile else 12)
		wlbl.add_theme_color_override("font_color", Color(1.0, 0.36, 0.24))
		wlbl.text = dwarn
		_wave_intel_rows.add_child(wlbl)
	var p_label := str(intel.get("portal_label", ""))
	if p_label != "":
		var plbl := Label.new()
		plbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		plbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plbl.add_theme_font_size_override("font_size", 11 if mobile else 12)
		plbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.30))
		plbl.text = "Tore: %s" % p_label
		_wave_intel_rows.add_child(plbl)
	for u in intel.get("units", []):
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 11 if mobile else 12)
		if mobile:
			lbl.text = "%dx %s [%s] | LP %d | R %.0f | %dg" % [
				int(u["count"]), u["name"], u["class_tag"], int(u["hp"]), float(u["armor"]), int(u["bounty"])
			]
		else:
			lbl.text = "%dx %s [%s]  |  LP: %d  |  Ruest: %.1f  |  Tempo: %.1f  |  Beute: %dg  |  %s" % [
				int(u["count"]), u["name"], u["class_tag"], int(u["hp"]), float(u["armor"]), float(u["speed"]), int(u["bounty"]), u["trait"]
			]
		var col := Color(0.95, 0.92, 0.82)
		if bool(u["is_boss"]):
			col = Color(1.0, 0.45, 0.32)
		elif bool(u.get("is_stealthed", false)):
			col = Color(0.66, 0.78, 1.0)
		elif bool(u["is_flying"]):
			col = Color(0.48, 0.92, 1.0)
		elif bool(u["is_mechanical"]):
			col = Color(1.0, 0.68, 0.28)
		elif bool(u["is_ethereal"]):
			col = Color(0.86, 0.58, 1.0)
		elif str(u["class_tag"]) == "HEILER":
			col = Color(0.45, 1.0, 0.55)
		lbl.add_theme_color_override("font_color", col)
		_wave_intel_rows.add_child(lbl)


func add_floating_text(world_pos: Vector3, text: String, color: Color, big: bool = false) -> void:
	var ft := FloatText.new()
	ft.world_pos = world_pos
	ft.text = text
	ft.color = color
	ft.big = big
	ft.timer = 1.15 if big else 0.90
	ft.max_timer = ft.timer
	_float_texts.append(ft)


func close_all_modals() -> void:
	if _help_panel:
		_help_panel.visible = false
	if _bank_modal:
		_bank_modal.visible = false
	if _tree_modal:
		_tree_modal.visible = false
	if _wave_intel_panel:
		_wave_intel_panel.visible = false
		_wave_intel_manual = false
	if _rune_tooltip_panel:
		_rune_tooltip_panel.visible = false


func toggle_bank_modal() -> void:
	var next := not _bank_modal.visible
	close_all_modals()
	_bank_modal.visible = next
	if next:
		_refresh_bank_modal()
	if _audio:
		_audio.play("ui_click", -14.0)


func toggle_stammbaum_modal() -> void:
	var next := not _tree_modal.visible
	close_all_modals()
	_tree_modal.visible = next
	if _audio:
		_audio.play("ui_click", -14.0)


func hide_end_screen() -> void:
	if _end_modal:
		_end_modal.visible = false
	_float_texts.clear()
	_banner_timer = 0.0
	if _banner_panel:
		_banner_panel.visible = false
	_last_rune_tip_sig = ""
	if _rune_tooltip_panel:
		_rune_tooltip_panel.visible = false


func update_state(level_def: Dictionary, gold: int, lives: int, wave_idx: int, total_waves: int, wave_title: String, wave_active: bool, countdown: float, speed_mult: float, selected_tower: Tower, active_build_id: String, mission_status: Dictionary, campaign_stars: Dictionary, diff_idx: int, menu_level_idx: int, auto_wave: bool, def_speed: float, wave_intel: Dictionary = {}, remaining_waves: int = 0, menu_can_resume: bool = false, menu_diff_idx: int = -1, profile_state: Dictionary = {}) -> void:
	_gold_cache = gold
	_selected_tower = selected_tower
	_active_build_id = active_build_id
	_menu_diff_idx = menu_diff_idx if menu_diff_idx >= 0 else diff_idx
	_menu_level_idx = menu_level_idx
	_menu_can_resume = menu_can_resume
	_auto_wave_cache = auto_wave
	_def_speed_cache = def_speed
	if not profile_state.is_empty():
		_profile_state_cache = profile_state
	if not wave_intel.is_empty():
		_wave_intel_cache = wave_intel
	_bank_remaining_waves = remaining_waves

	var ddef := DifficultyData.get_diff(diff_idx)
	var pname := str(_profile_state_cache.get("active_name", "Kommandant"))
	var mobile := _is_mobile_mode()
	_lbl_level.text = ("L%d" % int(level_def.get("id", 1))) if mobile else ("L%d: %s" % [int(level_def.get("id", 1)), level_def.get("name", "")])
	_lbl_diff_badge.text = "[%s | %s]" % [ddef["name"], pname]
	_lbl_diff_badge.add_theme_color_override("font_color", ddef["accent"])

	var locked := _bank.get_locked_principal() if _bank else 0
	if mobile:
		_lbl_gold.text = "%dg" % gold if locked == 0 else ("%dg (+%d)" % [gold, locked])
		_lbl_lives.text = "Leben %d" % lives
		_lbl_wave.text = "W %d/%d" % [maxi(1, wave_idx), total_waves]
	else:
		_lbl_gold.text = "Gold: %d" % gold if locked == 0 else ("Gold: %d (+%dg Bank)" % [gold, locked])
		_lbl_lives.text = "Leben: %d" % lives
		_lbl_wave.text = "Welle %d/%d (%s)" % [maxi(1, wave_idx), total_waves, wave_title]
	_lbl_lives.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35) if lives <= 6 else Color(0.98, 0.92, 0.78))

	if _bank:
		var dep_cnt := _bank.active_deposits.size()
		if mobile:
			_btn_bank.text = "Bank" if dep_cnt == 0 else ("Bank(%d)" % dep_cnt)
		else:
			_btn_bank.text = "Bank [B]" if dep_cnt == 0 else ("Bank (%d) [B]" % dep_cnt)

	var m_done := bool(mission_status.get("done", false))
	if _get_ui_mode() == "mobile_portrait":
		_mission_label.text = "Ziel: %s" % mission_status.get("progress", "")
	else:
		_mission_label.text = "Aufgabe: %s  |  %s" % [mission_status.get("desc", ""), mission_status.get("progress", "")]
	_mission_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55) if m_done else Color(0.96, 0.88, 0.68))

	var mut_id := str(level_def.get("mutator", ""))
	if _mutator_panel and _mutator_label:
		if _get_ui_mode() == "mobile_portrait":
			_mutator_panel.visible = false
		elif mut_id != "":
			var minfo := GameManager.get_mutator_info(mut_id)
			if not minfo.is_empty():
				_mutator_panel.visible = true
				if mut_id != _last_mutator_id:
					_last_mutator_id = mut_id
					var m_acc: Color = minfo.get("accent", Color(0.85, 0.70, 0.35))
					_mutator_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.13, 0.88), m_acc, 1))
					_mutator_label.add_theme_color_override("font_color", m_acc.lightened(0.18))
					_mutator_label.text = "Regel: %s" % minfo["name"] if _is_mobile_mode() else "Regel: %s (%s)" % [minfo["name"], minfo["desc"]]
			else:
				_mutator_panel.visible = false
				_last_mutator_id = ""
		else:
			_mutator_panel.visible = false
			_last_mutator_id = ""

	if wave_idx >= total_waves and wave_active:
		_btn_wave.text = "Endwelle" if mobile else "Endwelle aktiv"
		_btn_wave.disabled = true
	elif wave_active:
		_btn_wave.text = "Naechste +15g" if mobile else "Naechste (+15g)"
		_btn_wave.disabled = (wave_idx >= total_waves)
	elif countdown > 0.0:
		_btn_wave.text = ("Welle (%ds)" % int(ceil(countdown))) if mobile else ("Welle (%ds | +15g)" % int(ceil(countdown)))
		_btn_wave.disabled = false
	else:
		_btn_wave.text = ("Welle %d >" % (wave_idx + 1)) if mobile else ("Welle %d starten" % (wave_idx + 1))
		_btn_wave.disabled = false

	var sp_int := int(round(speed_mult))
	if sp_int != _last_speed_int:
		_last_speed_int = sp_int
		_btn_speed.text = "%dx" % sp_int
		var sp_col := Color(0.45, 0.72, 0.96) if sp_int <= 1 else (Color(1.0, 0.78, 0.25) if sp_int == 2 else Color(1.0, 0.42, 0.22))
		_style_button(_btn_speed, sp_col, sp_int > 1)

	if is_instance_valid(_cam) and _zoom_slider:
		_updating_zoom_slider = true
		_zoom_slider.value = _cam.get_zoom_ratio()
		_updating_zoom_slider = false

	_refresh_inspector_and_command_card()
	if _bank_modal.visible:
		_refresh_bank_modal()
	if _main_menu_root.visible:
		_refresh_main_menu(campaign_stars, _profile_state_cache)


func show_end_screen(victory: bool, waves_cleared: int, total_waves: int, total_kills: int, towers_built: int, evolutions_done: int, mvp_name: String, mvp_dmg: int, stars: int, mission_status: Dictionary, has_next_level: bool, diff_idx: int) -> void:
	close_all_modals()
	_end_modal.visible = true
	var ddef := DifficultyData.get_diff(diff_idx)
	if victory:
		_end_title.text = "SIEG (%s)! %s" % [ddef["name"], "* ".repeat(stars).strip_edges()]
		_end_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.32))
	else:
		_end_title.text = "NIEDERLAGE (%s) - ZITADELLE GEFALLEN" % ddef["name"]
		_end_title.add_theme_color_override("font_color", Color(1.0, 0.36, 0.32))
	var m_state := "ERFUELLT" if bool(mission_status.get("done", false)) else "Nicht erfuellt"
	_end_body.text = "Wellen: %d / %d  |  Besiegte Feinde: %d\nTuerme gebaut: %d  |  Entwicklungen: %d\nAufgabe (%s): %s\nBester Turm (MVP): %s (%d Schaden)" % [
		waves_cleared, total_waves, total_kills, towers_built, evolutions_done, m_state, mission_status.get("progress", ""), mvp_name, mvp_dmg
	]
	_btn_next_level.visible = has_next_level


func _process(delta: float) -> void:
	var unscaled_dt := delta / maxf(0.05, Engine.time_scale)
	if _banner_timer > 0.0:
		_banner_timer -= unscaled_dt
		if _banner_timer <= 0.0:
			_banner_panel.visible = false

	if _wave_intel_panel and _wave_intel_panel.visible and not _wave_intel_manual and _wave_intel_timer > 0.0:
		_wave_intel_timer -= unscaled_dt
		if _wave_intel_timer <= 0.0:
			_wave_intel_panel.visible = false

	for i in range(_float_texts.size() - 1, -1, -1):
		var ft := _float_texts[i]
		ft.timer -= unscaled_dt
		ft.world_pos.y += unscaled_dt * 1.65
		if ft.timer <= 0.0:
			_float_texts.remove_at(i)

	if _overlay_canvas and _battle_ui_root.visible:
		_overlay_canvas.queue_redraw()
	if _minimap and _battle_ui_root.visible:
		_minimap.queue_redraw()
	_update_rune_hover_tooltip()


func _make_panel_style(bg := Color(0.06, 0.08, 0.12, 0.94), border := Color(0.82, 0.64, 0.26, 0.96), border_w := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w + 1
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.58)
	sb.shadow_size = 7
	sb.shadow_offset = Vector2(0, 3)
	return sb


func _make_button_style(bg: Color, border: Color, bottom_bevel := 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = bottom_bevel
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


func _style_button(btn: Button, accent: Color, active: bool = false) -> void:
	var base := Color(0.11, 0.15, 0.21, 0.96) if not active else Color(0.20, 0.28, 0.39, 0.98)
	var border := accent.lightened(0.08) if active else accent.darkened(0.22)
	btn.add_theme_stylebox_override("normal", _make_button_style(base, border, 3))
	btn.add_theme_stylebox_override("hover", _make_button_style(base.lightened(0.14), accent.lightened(0.22), 3))
	btn.add_theme_stylebox_override("pressed", _make_button_style(base.darkened(0.16), accent, 1))
	btn.add_theme_stylebox_override("disabled", _make_button_style(Color(0.08, 0.09, 0.12, 0.80), Color(0.32, 0.31, 0.29, 0.55), 2))


func _build_ui() -> void:
	_battle_ui_root = Control.new()
	_battle_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_battle_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_battle_ui_root)

	_overlay_canvas = Control.new()
	_overlay_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_canvas.draw.connect(_draw_world_overlay)
	_battle_ui_root.add_child(_overlay_canvas)

	# TOP BAR
	_top_bar = PanelContainer.new()
	_top_bar.add_theme_stylebox_override("panel", _make_panel_style())
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_left = 10
	_top_bar.offset_top = 8
	_top_bar.offset_right = -10
	_top_bar.offset_bottom = 54
	_battle_ui_root.add_child(_top_bar)

	_top_bar_box = BoxContainer.new()
	_top_bar_box.vertical = false
	_top_bar_box.add_theme_constant_override("separation", 8)
	_top_bar.add_child(_top_bar_box)

	_top_info_row = HBoxContainer.new()
	_top_info_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_info_row.add_theme_constant_override("separation", 8)
	_top_bar_box.add_child(_top_info_row)

	_lbl_level = Label.new()
	_lbl_level.add_theme_font_size_override("font_size", 13)
	_lbl_level.add_theme_color_override("font_color", Color(0.94, 0.78, 0.34))
	_top_info_row.add_child(_lbl_level)

	_lbl_diff_badge = Label.new()
	_lbl_diff_badge.add_theme_font_size_override("font_size", 12)
	_top_info_row.add_child(_lbl_diff_badge)

	_lbl_gold = Label.new()
	_lbl_gold.add_theme_font_size_override("font_size", 13)
	_lbl_gold.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
	_top_info_row.add_child(_lbl_gold)

	_lbl_lives = Label.new()
	_lbl_lives.add_theme_font_size_override("font_size", 13)
	_top_info_row.add_child(_lbl_lives)

	_lbl_wave = Label.new()
	_lbl_wave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_wave.clip_text = true
	_lbl_wave.add_theme_font_size_override("font_size", 12)
	_lbl_wave.add_theme_color_override("font_color", Color(0.78, 0.90, 1.0))
	_top_info_row.add_child(_lbl_wave)

	_top_btn_row = HBoxContainer.new()
	_top_btn_row.add_theme_constant_override("separation", 6)
	_top_bar_box.add_child(_top_btn_row)

	_btn_bank = Button.new()
	_btn_bank.text = "Bank [B]"
	_btn_bank.clip_text = true
	_btn_bank.custom_minimum_size = Vector2(86, 30)
	_style_button(_btn_bank, Color(1.0, 0.84, 0.28))
	_btn_bank.pressed.connect(toggle_bank_modal)
	_top_btn_row.add_child(_btn_bank)

	_btn_tree = Button.new()
	_btn_tree.text = "Stammbaum [T]"
	_btn_tree.custom_minimum_size = Vector2(114, 30)
	_style_button(_btn_tree, Color(0.45, 0.78, 1.0))
	_btn_tree.pressed.connect(toggle_stammbaum_modal)
	_top_btn_row.add_child(_btn_tree)

	_btn_menu_top = Button.new()
	_btn_menu_top.text = "Menue [M]"
	_btn_menu_top.clip_text = true
	_btn_menu_top.custom_minimum_size = Vector2(90, 30)
	_style_button(_btn_menu_top, Color(0.56, 0.88, 0.52))
	_btn_menu_top.pressed.connect(func(): menu_open_requested.emit())
	_top_btn_row.add_child(_btn_menu_top)

	_btn_intel = Button.new()
	_btn_intel.text = "Welle-Info [I]"
	_btn_intel.clip_text = true
	_btn_intel.custom_minimum_size = Vector2(102, 30)
	_style_button(_btn_intel, Color(0.76, 0.62, 1.0))
	_btn_intel.pressed.connect(toggle_wave_intel_panel)
	_top_btn_row.add_child(_btn_intel)

	_btn_wave = Button.new()
	_btn_wave.clip_text = true
	_btn_wave.custom_minimum_size = Vector2(138, 30)
	_style_button(_btn_wave, Color(0.86, 0.66, 0.24))
	_btn_wave.pressed.connect(func(): next_wave_requested.emit())
	_top_btn_row.add_child(_btn_wave)

	_btn_speed = Button.new()
	_btn_speed.custom_minimum_size = Vector2(46, 30)
	_style_button(_btn_speed, Color(0.45, 0.72, 0.96))
	_btn_speed.pressed.connect(func(): speed_toggled.emit())
	_top_btn_row.add_child(_btn_speed)

	_btn_help = Button.new()
	_btn_help.text = "?"
	_btn_help.custom_minimum_size = Vector2(30, 30)
	_style_button(_btn_help, Color(0.65, 0.62, 0.54))
	_btn_help.pressed.connect(func():
		var nxt := not _help_panel.visible
		close_all_modals()
		_help_panel.visible = nxt
	)
	_top_btn_row.add_child(_btn_help)

	# MISSION & MUTATOR PILLS (separated cleanly, clear of top-right zoom bar)
	_mission_row = HBoxContainer.new()
	_mission_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_mission_row.offset_left = 10
	_mission_row.offset_top = 60
	_mission_row.offset_right = -345
	_mission_row.offset_bottom = 96
	_mission_row.add_theme_constant_override("separation", 8)
	_mission_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_ui_root.add_child(_mission_row)

	var mission_panel := PanelContainer.new()
	mission_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mission_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.13, 0.86), Color(0.68, 0.54, 0.24, 0.84), 1))
	mission_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mission_row.add_child(mission_panel)

	_mission_label = Label.new()
	_mission_label.clip_text = true
	_mission_label.add_theme_font_size_override("font_size", 12)
	_mission_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission_panel.add_child(_mission_label)

	_mutator_panel = PanelContainer.new()
	_mutator_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.13, 0.86), Color(0.75, 0.62, 0.30, 0.84), 1))
	_mutator_panel.visible = false
	_mutator_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mission_row.add_child(_mutator_panel)

	_mutator_label = Label.new()
	_mutator_label.clip_text = false
	_mutator_label.add_theme_font_size_override("font_size", 12)
	_mutator_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mutator_panel.add_child(_mutator_label)

	# FLOATING ZOOM BAR
	_zoom_panel = PanelContainer.new()
	_zoom_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.13, 0.88), Color(0.68, 0.54, 0.24, 0.88), 1))
	_zoom_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_zoom_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_zoom_panel.offset_left = -335
	_zoom_panel.offset_top = 60
	_zoom_panel.offset_right = -10
	_zoom_panel.offset_bottom = 98
	_battle_ui_root.add_child(_zoom_panel)

	var zh := HBoxContainer.new()
	zh.add_theme_constant_override("separation", 6)
	_zoom_panel.add_child(zh)

	_zoom_lbl = Label.new()
	_zoom_lbl.text = "Zoom:"
	_zoom_lbl.add_theme_font_size_override("font_size", 12)
	_zoom_lbl.add_theme_color_override("font_color", Color(0.92, 0.80, 0.42))
	zh.add_child(_zoom_lbl)

	var btn_z_in := Button.new()
	btn_z_in.text = "+"
	btn_z_in.custom_minimum_size = Vector2(28, 24)
	_style_button(btn_z_in, Color(0.55, 0.78, 0.96))
	btn_z_in.pressed.connect(func(): _cam.zoom_step(-8.0))
	zh.add_child(btn_z_in)

	_zoom_slider = HSlider.new()
	_zoom_slider.min_value = 0.0
	_zoom_slider.max_value = 1.0
	_zoom_slider.step = 0.02
	_zoom_slider.value = 0.86
	_zoom_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_zoom_slider.value_changed.connect(func(v: float):
		if not _updating_zoom_slider and is_instance_valid(_cam):
			_cam.set_zoom_ratio(v)
	)
	zh.add_child(_zoom_slider)

	var btn_z_out := Button.new()
	btn_z_out.text = "-"
	btn_z_out.custom_minimum_size = Vector2(28, 24)
	_style_button(btn_z_out, Color(0.55, 0.78, 0.96))
	btn_z_out.pressed.connect(func(): _cam.zoom_step(8.0))
	zh.add_child(btn_z_out)

	_btn_fit = Button.new()
	_btn_fit.text = "Ganze Karte [F]"
	_btn_fit.custom_minimum_size = Vector2(114, 24)
	_style_button(_btn_fit, Color(0.90, 0.72, 0.28))
	_btn_fit.pressed.connect(func(): _cam.fit_entire_map(false))
	zh.add_child(_btn_fit)

	_btn_map_toggle = Button.new()
	_btn_map_toggle.text = "Karte"
	_btn_map_toggle.custom_minimum_size = Vector2(56, 24)
	_btn_map_toggle.visible = false
	_style_button(_btn_map_toggle, Color(0.45, 0.78, 0.98))
	_btn_map_toggle.pressed.connect(func():
		_portrait_map_visible = not _portrait_map_visible
		_apply_responsive_layout()
	)
	zh.add_child(_btn_map_toggle)

	# CENTER BANNER & WAVE INTEL ANNOUNCEMENT
	_banner_panel = PanelContainer.new()
	_banner_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.13, 0.90), Color(0.84, 0.65, 0.25, 0.92), 2))
	_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_panel.offset_left = -330
	_banner_panel.offset_right = 330
	_banner_panel.offset_top = 102
	_banner_panel.offset_bottom = 138
	_banner_panel.visible = false
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_ui_root.add_child(_banner_panel)

	_banner_label = Label.new()
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_label.add_theme_font_size_override("font_size", 15)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	_banner_panel.add_child(_banner_label)

	_wave_intel_panel = PanelContainer.new()
	_wave_intel_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.13, 0.92), Color(0.90, 0.70, 0.26, 0.95), 2))
	_wave_intel_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_wave_intel_panel.offset_left = -350
	_wave_intel_panel.offset_right = 350
	_wave_intel_panel.offset_top = 102
	_wave_intel_panel.offset_bottom = 148
	_wave_intel_panel.visible = false
	_wave_intel_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_ui_root.add_child(_wave_intel_panel)

	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 3)
	_wave_intel_panel.add_child(wv)
	_wave_intel_title = Label.new()
	_wave_intel_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_intel_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wave_intel_title.add_theme_font_size_override("font_size", 15)
	wv.add_child(_wave_intel_title)
	_wave_intel_rows = VBoxContainer.new()
	_wave_intel_rows.add_theme_constant_override("separation", 2)
	wv.add_child(_wave_intel_rows)

	# BOTTOM BAR CONTAINER
	_bottom_box = BoxContainer.new()
	_bottom_box.vertical = false
	_bottom_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom_box.offset_left = 10
	_bottom_box.offset_right = -10
	_bottom_box.offset_top = -222
	_bottom_box.offset_bottom = -8
	_bottom_box.add_theme_constant_override("separation", 10)
	_bottom_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_ui_root.add_child(_bottom_box)

	# 1) BOTTOM-LEFT MINIMAP
	_map_panel = PanelContainer.new()
	_map_panel.custom_minimum_size = Vector2(215, 208)
	_map_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_bottom_box.add_child(_map_panel)

	var map_vbox := VBoxContainer.new()
	map_vbox.add_theme_constant_override("separation", 4)
	_map_panel.add_child(map_vbox)

	var map_lbl := Label.new()
	map_lbl.text = "KARTE (Klick = Fokus)"
	map_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_lbl.add_theme_font_size_override("font_size", 11)
	map_lbl.add_theme_color_override("font_color", Color(0.90, 0.76, 0.38))
	map_vbox.add_child(map_lbl)

	_minimap = Control.new()
	_minimap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_minimap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_minimap.draw.connect(_draw_minimap)
	_minimap.gui_input.connect(_on_minimap_input)
	map_vbox.add_child(_minimap)

	# 2) BOTTOM-CENTER INSPECTOR
	_insp_panel = PanelContainer.new()
	_insp_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insp_panel.clip_contents = true
	_insp_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_bottom_box.add_child(_insp_panel)

	var insp_vbox := VBoxContainer.new()
	insp_vbox.add_theme_constant_override("separation", 5)
	_insp_panel.add_child(insp_vbox)

	_lbl_sel_title = Label.new()
	_lbl_sel_title.clip_text = true
	_lbl_sel_title.add_theme_font_size_override("font_size", 17)
	_lbl_sel_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	insp_vbox.add_child(_lbl_sel_title)

	_lbl_sel_breadcrumb = Label.new()
	_lbl_sel_breadcrumb.clip_text = true
	_lbl_sel_breadcrumb.add_theme_font_size_override("font_size", 12)
	_lbl_sel_breadcrumb.add_theme_color_override("font_color", Color(0.68, 0.85, 1.0))
	insp_vbox.add_child(_lbl_sel_breadcrumb)

	_lbl_sel_stats = Label.new()
	_lbl_sel_stats.clip_text = true
	_lbl_sel_stats.add_theme_font_size_override("font_size", 12)
	_lbl_sel_stats.add_theme_color_override("font_color", Color(0.94, 0.90, 0.80))
	insp_vbox.add_child(_lbl_sel_stats)

	_lbl_sel_special = Label.new()
	_lbl_sel_special.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lbl_sel_special.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_sel_special.add_theme_font_size_override("font_size", 12)
	_lbl_sel_special.add_theme_color_override("font_color", Color(0.76, 0.88, 0.72))
	insp_vbox.add_child(_lbl_sel_special)

	var insp_actions := HBoxContainer.new()
	insp_actions.add_theme_constant_override("separation", 8)
	insp_vbox.add_child(insp_actions)

	_btn_target_mode = Button.new()
	_btn_target_mode.custom_minimum_size = Vector2(138, 30)
	_style_button(_btn_target_mode, Color(0.45, 0.72, 0.95))
	_btn_target_mode.pressed.connect(func(): target_mode_cycled.emit())
	insp_actions.add_child(_btn_target_mode)

	_btn_sell = Button.new()
	_btn_sell.custom_minimum_size = Vector2(150, 30)
	_style_button(_btn_sell, Color(0.88, 0.36, 0.28))
	_btn_sell.pressed.connect(func(): sell_requested.emit())
	insp_actions.add_child(_btn_sell)

	# 3) BOTTOM-RIGHT COMMAND CARD
	_cmd_panel = PanelContainer.new()
	_cmd_panel.custom_minimum_size = Vector2(540, 208)
	_cmd_panel.clip_contents = true
	_cmd_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_bottom_box.add_child(_cmd_panel)

	var cmd_vbox := VBoxContainer.new()
	cmd_vbox.add_theme_constant_override("separation", 5)
	_cmd_panel.add_child(cmd_vbox)

	var cmd_head := HBoxContainer.new()
	cmd_vbox.add_child(cmd_head)

	_cmd_title = Label.new()
	_cmd_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cmd_title.clip_text = true
	_cmd_title.add_theme_font_size_override("font_size", 13)
	_cmd_title.add_theme_color_override("font_color", Color(0.95, 0.80, 0.36))
	cmd_head.add_child(_cmd_title)

	_cmd_hint = Label.new()
	_cmd_hint.add_theme_font_size_override("font_size", 11)
	_cmd_hint.add_theme_color_override("font_color", Color(0.75, 0.78, 0.84))
	cmd_head.add_child(_cmd_hint)

	_cmd_grid = GridContainer.new()
	_cmd_grid.columns = 2
	_cmd_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cmd_grid.add_theme_constant_override("h_separation", 6)
	_cmd_grid.add_theme_constant_override("v_separation", 6)
	cmd_vbox.add_child(_cmd_grid)

	for i in range(6):
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 12)
		var slot := i
		b.pressed.connect(func(): _on_cmd_button_pressed(slot))
		_cmd_grid.add_child(b)
		_cmd_buttons.append(b)
		_cmd_actions.append(Callable())

	_build_rune_tooltip()
	_build_help_modal()
	_build_bank_modal()
	_build_stammbaum_modal()
	_build_end_modal()
	_build_main_menu()


func _build_main_menu() -> void:
	_main_menu_root = Control.new()
	_main_menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_main_menu_root.visible = false
	add_child(_main_menu_root)

	# Subtle dark vignette behind center menu so orbiting 3D Warcraft valley stays alive!
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.05, 0.08, 0.56)
	_main_menu_root.add_child(bg)

	_menu_frame = PanelContainer.new()
	_menu_frame.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.12, 0.94), Color(0.88, 0.68, 0.24, 0.96), 3))
	_menu_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_frame.offset_left = 26
	_menu_frame.offset_top = 20
	_menu_frame.offset_right = -26
	_menu_frame.offset_bottom = -20
	_main_menu_root.add_child(_menu_frame)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	_menu_frame.add_child(root_v)

	# HEADER
	_menu_hdr_box = BoxContainer.new()
	_menu_hdr_box.vertical = false
	_menu_hdr_box.add_theme_constant_override("separation", 10)
	root_v.add_child(_menu_hdr_box)

	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_hdr_box.add_child(title_v)
	_menu_title_lbl = Label.new()
	_menu_title_lbl.text = "BASTION VON LORDAERON - HAUPTMENUE"
	_menu_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_title_lbl.add_theme_font_size_override("font_size", 24)
	_menu_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.32))
	title_v.add_child(_menu_title_lbl)
	_menu_sub_lbl = Label.new()
	_menu_sub_lbl.text = "Warcraft-3D-Tower-Defense  |  20 Kampagnen-Level (1-6 Portale)  |  14 Spezialtuerme in 5 Pfaden  |  4 Schwierigkeiten  |  1x/2x/3x Tempo  |  Exp. Bank"
	_menu_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_sub_lbl.add_theme_font_size_override("font_size", 12)
	_menu_sub_lbl.add_theme_color_override("font_color", Color(0.75, 0.84, 0.96))
	title_v.add_child(_menu_sub_lbl)

	var hdr_btn_row := HBoxContainer.new()
	hdr_btn_row.add_theme_constant_override("separation", 8)
	_menu_hdr_box.add_child(hdr_btn_row)

	_btn_menu_resume = Button.new()
	_btn_menu_resume.text = "ZURUECK ZUM SPIEL [ESC]"
	_btn_menu_resume.custom_minimum_size = Vector2(220, 44)
	_btn_menu_resume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_menu_resume.add_theme_font_size_override("font_size", 14)
	_style_button(_btn_menu_resume, Color(0.28, 0.90, 0.48), true)
	_btn_menu_resume.visible = false
	_btn_menu_resume.pressed.connect(func(): menu_resume_requested.emit())
	hdr_btn_row.add_child(_btn_menu_resume)

	_btn_menu_start = Button.new()
	_btn_menu_start.text = "SCHLACHT STARTEN ->"
	_btn_menu_start.custom_minimum_size = Vector2(210, 44)
	_btn_menu_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_menu_start.add_theme_font_size_override("font_size", 15)
	_style_button(_btn_menu_start, Color(1.0, 0.80, 0.22), true)
	_btn_menu_start.pressed.connect(func(): menu_start_requested.emit(_menu_level_idx, _menu_diff_idx))
	hdr_btn_row.add_child(_btn_menu_start)

	# PROFILE BAR (Persistent across all tabs, wraps cleanly in mobile portrait)
	var prof_panel := PanelContainer.new()
	prof_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.11, 0.17, 0.96), Color(0.45, 0.65, 0.92, 0.75), 1))
	root_v.add_child(prof_panel)

	_menu_prof_box = BoxContainer.new()
	_menu_prof_box.vertical = false
	_menu_prof_box.add_theme_constant_override("separation", 8)
	prof_panel.add_child(_menu_prof_box)

	_menu_profile_label = Label.new()
	_menu_profile_label.text = "Spieler: Kommandant  |  Freigeschaltet: 1/20  |  Sterne: 0/60"
	_menu_profile_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_profile_label.clip_text = true
	_menu_profile_label.add_theme_font_size_override("font_size", 13)
	_menu_profile_label.add_theme_color_override("font_color", Color(0.95, 0.90, 0.72))
	_menu_prof_box.add_child(_menu_profile_label)

	_menu_prof_controls = BoxContainer.new()
	_menu_prof_controls.vertical = false
	_menu_prof_controls.add_theme_constant_override("separation", 6)
	_menu_prof_box.add_child(_menu_prof_controls)

	_menu_prof_row1 = HBoxContainer.new()
	_menu_prof_row1.add_theme_constant_override("separation", 6)
	_menu_prof_controls.add_child(_menu_prof_row1)

	_menu_prof_sel_lbl = Label.new()
	_menu_prof_sel_lbl.text = "Profil:"
	_menu_prof_sel_lbl.add_theme_font_size_override("font_size", 12)
	_menu_prof_sel_lbl.add_theme_color_override("font_color", Color(0.75, 0.84, 0.96))
	_menu_prof_row1.add_child(_menu_prof_sel_lbl)

	_menu_profile_opt = OptionButton.new()
	_menu_profile_opt.custom_minimum_size = Vector2(165, 32)
	_menu_profile_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_profile_opt.add_theme_font_size_override("font_size", 12)
	_menu_profile_opt.item_selected.connect(func(sel_idx: int):
		if _updating_profile_opt:
			return
		var chosen := _menu_profile_opt.get_item_text(sel_idx)
		if chosen != "":
			profile_selected.emit(chosen)
	)
	_menu_prof_row1.add_child(_menu_profile_opt)

	_menu_prof_row2 = HBoxContainer.new()
	_menu_prof_row2.add_theme_constant_override("separation", 6)
	_menu_prof_controls.add_child(_menu_prof_row2)

	_menu_profile_input = LineEdit.new()
	_menu_profile_input.custom_minimum_size = Vector2(180, 32)
	_menu_profile_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_profile_input.max_length = 20
	_menu_profile_input.placeholder_text = "Neuer Spielername..."
	_menu_profile_input.add_theme_font_size_override("font_size", 12)
	_menu_profile_input.text_submitted.connect(func(txt: String):
		var t := txt.strip_edges()
		if t != "":
			profile_created.emit(t)
			_menu_profile_input.text = ""
	)
	_menu_prof_row2.add_child(_menu_profile_input)

	_menu_btn_prof_new = Button.new()
	_menu_btn_prof_new.text = "Profil anlegen / laden"
	_menu_btn_prof_new.custom_minimum_size = Vector2(160, 32)
	_menu_btn_prof_new.add_theme_font_size_override("font_size", 12)
	_style_button(_menu_btn_prof_new, Color(0.38, 0.78, 0.98))
	_menu_btn_prof_new.pressed.connect(func():
		var t := _menu_profile_input.text.strip_edges()
		if t != "":
			profile_created.emit(t)
			_menu_profile_input.text = ""
	)
	_menu_prof_row2.add_child(_menu_btn_prof_new)

	# BODY SPLIT: Left Nav Rail (or Top Bar in portrait) + Content Stack
	_menu_body_box = BoxContainer.new()
	_menu_body_box.vertical = false
	_menu_body_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_menu_body_box.add_theme_constant_override("separation", 10)
	root_v.add_child(_menu_body_box)

	_menu_nav_panel = PanelContainer.new()
	_menu_nav_panel.custom_minimum_size = Vector2(205, 0)
	_menu_nav_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.11, 0.16, 0.95), Color(0.55, 0.45, 0.22), 2))
	_menu_body_box.add_child(_menu_nav_panel)

	_menu_nav_box = BoxContainer.new()
	_menu_nav_box.vertical = true
	_menu_nav_box.add_theme_constant_override("separation", 6)
	_menu_nav_panel.add_child(_menu_nav_box)

	var tab_names := ["Kampagne & Start", "Turm-Stammbaum", "Gegner-Lexikon", "Einstellungen & Hilfe"]
	for i in range(tab_names.size()):
		var tb := Button.new()
		tb.text = tab_names[i]
		tb.custom_minimum_size = Vector2(0, 40)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tb.add_theme_font_size_override("font_size", 13)
		var idx := i
		tb.pressed.connect(func(): select_main_menu_tab(idx))
		_menu_nav_box.add_child(tb)
		_menu_tab_btns.append(tb)

	_menu_nav_spacer = Control.new()
	_menu_nav_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_menu_nav_box.add_child(_menu_nav_spacer)

	_menu_start_summary = Label.new()
	_menu_start_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_start_summary.add_theme_font_size_override("font_size", 12)
	_menu_start_summary.add_theme_color_override("font_color", Color(0.92, 0.88, 0.74))
	_menu_nav_box.add_child(_menu_start_summary)

	var content_holder := Control.new()
	content_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_menu_body_box.add_child(content_holder)

	# TAB 0: KAMPAGNE & SCHWIERIGKEITSGRAD
	var page_camp := VBoxContainer.new()
	page_camp.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_camp.add_theme_constant_override("separation", 8)
	content_holder.add_child(page_camp)
	_menu_pages.append(page_camp)

	_menu_diff_hdr_lbl = Label.new()
	_menu_diff_hdr_lbl.text = "1. SCHWIERIGKEITSGRAD WAEHLEN:"
	_menu_diff_hdr_lbl.add_theme_font_size_override("font_size", 14)
	_menu_diff_hdr_lbl.add_theme_color_override("font_color", Color(0.96, 0.82, 0.34))
	page_camp.add_child(_menu_diff_hdr_lbl)

	_menu_diff_grid = GridContainer.new()
	_menu_diff_grid.columns = DifficultyData.get_count()
	_menu_diff_grid.add_theme_constant_override("h_separation", 8)
	_menu_diff_grid.add_theme_constant_override("v_separation", 6)
	page_camp.add_child(_menu_diff_grid)

	for i in range(DifficultyData.get_count()):
		var dd := DifficultyData.get_diff(i)
		var db := Button.new()
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.custom_minimum_size = Vector2(0, 42)
		db.clip_text = false
		db.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		db.text = "%s (%s)" % [dd["name"], dd["subtitle"]]
		db.add_theme_font_size_override("font_size", 12)
		var idx := i
		db.pressed.connect(func(): menu_difficulty_changed.emit(idx))
		_menu_diff_grid.add_child(db)
		_menu_diff_btns.append(db)

	_menu_diff_info = Label.new()
	_menu_diff_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_diff_info.add_theme_font_size_override("font_size", 12)
	_menu_diff_info.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
	page_camp.add_child(_menu_diff_info)

	_menu_lvl_hdr_box = BoxContainer.new()
	_menu_lvl_hdr_box.vertical = false
	_menu_lvl_hdr_box.add_theme_constant_override("separation", 8)
	page_camp.add_child(_menu_lvl_hdr_box)

	_menu_lvl_hdr_lbl = Label.new()
	_menu_lvl_hdr_lbl.text = "2. KAMPAGNEN-LEVEL WAEHLEN (Siege schalten naechstes Level frei):"
	_menu_lvl_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_lvl_hdr_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_lvl_hdr_lbl.add_theme_font_size_override("font_size", 13)
	_menu_lvl_hdr_lbl.add_theme_color_override("font_color", Color(0.96, 0.82, 0.34))
	_menu_lvl_hdr_box.add_child(_menu_lvl_hdr_lbl)

	_menu_unlock_all_btn = Button.new()
	_menu_unlock_all_btn.text = "Alle Level frei: AUS"
	_menu_unlock_all_btn.custom_minimum_size = Vector2(185, 30)
	_menu_unlock_all_btn.add_theme_font_size_override("font_size", 12)
	_style_button(_menu_unlock_all_btn, Color(0.50, 0.78, 0.98))
	_menu_unlock_all_btn.pressed.connect(func():
		var cur_all := bool(_profile_state_cache.get("unlock_all", false))
		unlock_all_toggled.emit(not cur_all)
	)
	_menu_lvl_hdr_box.add_child(_menu_unlock_all_btn)

	var lvl_scroll := ScrollContainer.new()
	lvl_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_camp.add_child(lvl_scroll)

	_menu_lvl_grid = GridContainer.new()
	_menu_lvl_grid.columns = 2
	_menu_lvl_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_lvl_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_menu_lvl_grid.add_theme_constant_override("h_separation", 8)
	_menu_lvl_grid.add_theme_constant_override("v_separation", 8)
	lvl_scroll.add_child(_menu_lvl_grid)

	for i in range(CampaignData.get_level_count()):
		var lb := Button.new()
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.custom_minimum_size = Vector2(0, 68)
		lb.clip_text = false
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		lb.add_theme_font_size_override("font_size", 12)
		var idx := i
		lb.pressed.connect(func(): menu_preview_requested.emit(idx))
		_menu_lvl_grid.add_child(lb)
		_menu_level_btns.append(lb)

	# TAB 1: TURM-STAMMBAUM (Embedded)
	var page_tree := ScrollContainer.new()
	page_tree.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_tree.visible = false
	content_holder.add_child(page_tree)
	_menu_pages.append(page_tree)
	var tree_inner := VBoxContainer.new()
	tree_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree_inner.add_theme_constant_override("separation", 8)
	page_tree.add_child(tree_inner)
	_populate_stammbaum_contents(tree_inner)

	# TAB 2: GEGNER-LEXIKON
	var page_lex := ScrollContainer.new()
	page_lex.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_lex.visible = false
	content_holder.add_child(page_lex)
	_menu_pages.append(page_lex)

	_menu_lex_grid = GridContainer.new()
	_menu_lex_grid.columns = 3
	_menu_lex_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_lex_grid.add_theme_constant_override("h_separation", 8)
	_menu_lex_grid.add_theme_constant_override("v_separation", 8)
	page_lex.add_child(_menu_lex_grid)

	var lex_info := {
		"goblin": "Flinker Schwarm. Konter: Waldläufer, Kanone.",
		"orc": "Gepanzert. Konter: Arkan, Scharfschuetze, Mörser.",
		"shield_orc": "Regenerierender Schild! Konter: Arkan, Frost, Sturm-EMP.",
		"skeleton": "Untoter Standard-Infanterist. Konter: Alle.",
		"ghost": "-48% phys. Schaden! Konter: Runenturm, Arkan, Frost.",
		"gargoyle": "Fliegt ueber Boden-Kanonen! Konter: Greifen-Flak, Flak-Bastion.",
		"zeppelin": "Fliegt & wirft 2 Goblins ab! Konter: Greifen-Flak, Zwergen-Flak.",
		"steam_tank": "70% Slow-Resistenz, 9.5 Ruestung! Konter: Sturm-EMP, Mörser.",
		"shredder": "Schneller Mech-Laeufer. Konter: Sturm-EMP, Flak-Bastion.",
		"shaman": "Heilt Verbuendete! Konter: Drachenfeuer, Runenturm (Anti-Heil).",
		"necromancer": "Beschwoert alle 5.5s 2 Skelette! Konter: Sniper, Drachenfeuer.",
		"splitter_golem": "Zerfaellt bei Tod in 3 flinke Stein-Splitter! Konter: AoE, Blizzard.",
		"demon": "Schwerer Elite-Daemon (3 Leben). Konter: Scharfschuetze, Sturm.",
		"boss_lord": "Hoellenfuerst (10 Leben). Konter: Runen-Sproede + Scharfschuetze.",
		"frost_wyrm": "Fliegender Eis-Boss (10 Leben)! Konter: Greifen-Flak + Kommando-Aura.",
		"phantom": "UNSICHTBAR! Nur Arkan/Schrein sehen & enttarnen ihn fuer alle.",
		"phantom_lord": "TARN-BOSS (6 Leben): Unsichtbar & Aether! Konter: Schrein + Runenturm.",
		"mech_colossus": "MECH-BOSS (6 Leben): 11.5 Ruestung! Konter: Sturm-EMP + Moerser.",
		"banshee": "Fliegt & ist Aether! Konter: Greifen-Flak, Arkan.",
		"bone_knight": "Regenerierender Schild + 7 Ruestung. Konter: Arkan, Frost.",
		"plague_carrier": "Setzt bei Tod 4 Goblins frei! Konter: AoE, Kanone.",
		"siege_golem": "12 Ruestung, Schild, laesst 2 Schredder zurueck! Konter: Sturm-EMP, Moerser.",
		"wisp_swarm": "Extrem schnelle Aether-Schwaerme. Konter: AoE, Blitz.",
		"lich_king": "BOSS (8 Leben): Beschwoert Skelette! Konter: Sniper, Drachenfeuer.",
		"inferno_drake": "FLUG-BOSS (9 Leben): Laesst 4 Gargoyles fallen! Konter: Flak + Aura.",
	}
	for eid in ["goblin", "orc", "shield_orc", "skeleton", "ghost", "phantom", "gargoyle", "zeppelin", "steam_tank", "shredder", "shaman", "necromancer", "splitter_golem", "banshee", "bone_knight", "plague_carrier", "wisp_swarm", "siege_golem", "demon", "phantom_lord", "mech_colossus", "boss_lord", "frost_wyrm", "lich_king", "inferno_drake"]:
		var ed := WaveData.get_enemy_def(eid)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ccol := Color(0.55, 0.72, 1.0) if bool(ed.get("is_stealthed", false)) else (Color(0.45, 0.90, 1.0) if bool(ed["is_flying"]) else (Color(1.0, 0.62, 0.22) if bool(ed["is_mechanical"]) else (Color(0.84, 0.56, 1.0) if bool(ed["is_ethereal"]) else Color(0.75, 0.62, 0.30))))
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.12, 0.17), ccol, 2))
		_menu_lex_grid.add_child(card)
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.text = "%s [%s]\nLP: %.0f | Ruestung: %.1f | Tempo: %.1f | Beute: %dg\n%s" % [
			ed["name"], ed["class_tag"], float(ed["hp"]), float(ed["armor"]), float(ed["speed"]), int(ed["bounty"]), lex_info.get(eid, "")
		]
		card.add_child(lbl)

	# TAB 3: EINSTELLUNGEN, SPIELSTAND & HILFE
	var page_set_scroll := ScrollContainer.new()
	page_set_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	page_set_scroll.visible = false
	content_holder.add_child(page_set_scroll)
	_menu_pages.append(page_set_scroll)

	var page_set := VBoxContainer.new()
	page_set.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_set.add_theme_constant_override("separation", 10)
	page_set_scroll.add_child(page_set)

	var stitle := Label.new()
	stitle.text = "SPIEL-EINSTELLUNGEN & STEUERUNG"
	stitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stitle.add_theme_font_size_override("font_size", 16)
	stitle.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	page_set.add_child(stitle)

	_menu_vol_box = BoxContainer.new()
	_menu_vol_box.vertical = false
	_menu_vol_box.add_theme_constant_override("separation", 10)
	page_set.add_child(_menu_vol_box)
	_menu_vol_lbl = Label.new()
	_menu_vol_lbl.text = "Effekt-Lautstaerke:"
	_menu_vol_lbl.custom_minimum_size = Vector2(180, 0)
	_menu_vol_box.add_child(_menu_vol_lbl)
	_menu_vol_slider = HSlider.new()
	_menu_vol_slider.min_value = 0.0
	_menu_vol_slider.max_value = 1.0
	_menu_vol_slider.step = 0.05
	_menu_vol_slider.value = _audio.master_volume if _audio else 0.85
	_menu_vol_slider.custom_minimum_size = Vector2(160, 24)
	_menu_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_vol_slider.value_changed.connect(func(_v: float): _emit_settings())
	_menu_vol_box.add_child(_menu_vol_slider)

	_menu_mute_btn = Button.new()
	_menu_mute_btn.custom_minimum_size = Vector2(140, 32)
	_style_button(_menu_mute_btn, Color(0.55, 0.78, 0.96))
	_menu_mute_btn.pressed.connect(func():
		if _audio:
			_audio.muted = not _audio.muted
		_emit_settings()
	)
	_menu_vol_box.add_child(_menu_mute_btn)

	_menu_opt_box = BoxContainer.new()
	_menu_opt_box.vertical = false
	_menu_opt_box.add_theme_constant_override("separation", 10)
	page_set.add_child(_menu_opt_box)

	_menu_autowave_btn = Button.new()
	_menu_autowave_btn.custom_minimum_size = Vector2(220, 36)
	_menu_autowave_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(_menu_autowave_btn, Color(0.45, 0.86, 0.55))
	_menu_autowave_btn.pressed.connect(func():
		_auto_wave_cache = not _auto_wave_cache
		_emit_settings()
	)
	_menu_opt_box.add_child(_menu_autowave_btn)

	_menu_speed_btn = Button.new()
	_menu_speed_btn.custom_minimum_size = Vector2(200, 36)
	_menu_speed_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(_menu_speed_btn, Color(0.90, 0.72, 0.28))
	_menu_speed_btn.pressed.connect(func():
		if _def_speed_cache < 1.5:
			_def_speed_cache = 2.0
		elif _def_speed_cache < 2.5:
			_def_speed_cache = 3.0
		else:
			_def_speed_cache = 1.0
		_emit_settings()
	)
	_menu_opt_box.add_child(_menu_speed_btn)

	_menu_prog_box = BoxContainer.new()
	_menu_prog_box.vertical = false
	_menu_prog_box.add_theme_constant_override("separation", 10)
	page_set.add_child(_menu_prog_box)

	_menu_settings_unlock_btn = Button.new()
	_menu_settings_unlock_btn.text = "Alle %d Level freischalten: AUS" % CampaignData.get_level_count()
	_menu_settings_unlock_btn.custom_minimum_size = Vector2(220, 34)
	_menu_settings_unlock_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(_menu_settings_unlock_btn, Color(0.45, 0.78, 0.98))
	_menu_settings_unlock_btn.pressed.connect(func():
		var cur_all := bool(_profile_state_cache.get("unlock_all", false))
		unlock_all_toggled.emit(not cur_all)
	)
	_menu_prog_box.add_child(_menu_settings_unlock_btn)

	_menu_btn_reset = Button.new()
	_menu_btn_reset.text = "Profil-Fortschritt zuruecksetzen"
	_menu_btn_reset.custom_minimum_size = Vector2(220, 34)
	_menu_btn_reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(_menu_btn_reset, Color(0.92, 0.34, 0.28))
	_menu_btn_reset.pressed.connect(func(): reset_progress_requested.emit())
	_menu_prog_box.add_child(_menu_btn_reset)

	var save_box := PanelContainer.new()
	save_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.11, 0.17), Color(0.88, 0.70, 0.28), 1))
	page_set.add_child(save_box)
	var save_v := VBoxContainer.new()
	save_v.add_theme_constant_override("separation", 6)
	save_box.add_child(save_v)

	var save_lbl := Label.new()
	save_lbl.text = "SPIELSTAND-CODE (CHROME / GERAETE WECHSELN & TEILEN)"
	save_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save_lbl.add_theme_font_size_override("font_size", 13)
	save_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	save_v.add_child(save_lbl)

	_menu_save_box = BoxContainer.new()
	_menu_save_box.vertical = false
	_menu_save_box.add_theme_constant_override("separation", 8)
	save_v.add_child(_menu_save_box)

	_menu_save_code_input = LineEdit.new()
	_menu_save_code_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_save_code_input.custom_minimum_size = Vector2(160, 32)
	_menu_save_code_input.placeholder_text = "BVL2:... Code hier einfuegen oder Code erzeugen"
	_menu_save_code_input.add_theme_font_size_override("font_size", 12)
	_menu_save_box.add_child(_menu_save_code_input)

	_menu_btn_code_exp = Button.new()
	_menu_btn_code_exp.text = "Code erzeugen & kopieren"
	_menu_btn_code_exp.custom_minimum_size = Vector2(180, 32)
	_style_button(_menu_btn_code_exp, Color(0.95, 0.78, 0.25))
	_menu_btn_code_exp.pressed.connect(func(): save_code_export_requested.emit())
	_menu_save_box.add_child(_menu_btn_code_exp)

	_menu_btn_code_imp = Button.new()
	_menu_btn_code_imp.text = "Code laden"
	_menu_btn_code_imp.custom_minimum_size = Vector2(110, 32)
	_style_button(_menu_btn_code_imp, Color(0.38, 0.88, 0.52))
	_menu_btn_code_imp.pressed.connect(func(): save_code_import_requested.emit(_menu_save_code_input.text))
	_menu_save_box.add_child(_menu_btn_code_imp)

	_menu_save_code_status = Label.new()
	_menu_save_code_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_save_code_status.text = "Hinweis: Spielstaende werden im Browser automatisch unter deinem Profilnamen gespeichert."
	_menu_save_code_status.add_theme_font_size_override("font_size", 11)
	_menu_save_code_status.add_theme_color_override("font_color", Color(0.76, 0.84, 0.94))
	save_v.add_child(_menu_save_code_status)

	var help_box := PanelContainer.new()
	help_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	help_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.11, 0.16), Color(0.45, 0.65, 0.90), 1))
	page_set.add_child(help_box)
	var htxt := Label.new()
	htxt.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	htxt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	htxt.add_theme_font_size_override("font_size", 12)
	htxt.text = "STEUERUNG IM GEFECHT:\n- Kamera & Zoom: WASD/Pfeile, Mausrad, mittleres Ziehen, Zoom-Leiste oben rechts oder [F] fuer Ganze Karte\n- Turmbau [1-5] & Entwicklung [Q/W]: Klare lineare Ausbauten oder max. 2 Spezialisierungen je Turmpfad\n- Kraft-Runen (farbige Kreise): Orange = +35% Schaden | Cyan = +30% Tempo | Gruen = +25% Reichweite (Maus ueber Kreis = Info)\n- Tarnung [UNSICHTBAR]: Phantom-Geister sehen nur [4] Arkan & [5] Schrein (Schrein/Runen-Aura enttarnt fuer ALLE!)\n- Bank [B]: Frei waehlbarer Goldbetrag fuer 1-6 Wellen -> exponentielle Zinsen (+8% bis +277%!)\n- Welle-Info [I] & Stammbaum [T] | Welle rufen: [Leertaste] (+15g) | Tempo 1x/2x/3x: [Tab] | Menue / Pause: [M] / [ESC]"
	help_box.add_child(htxt)

	select_main_menu_tab(0)


func _emit_settings() -> void:
	var vol := _menu_vol_slider.value if _menu_vol_slider else 0.85
	var muted := _audio.muted if _audio else false
	settings_changed.emit(vol, muted, _auto_wave_cache, _def_speed_cache)
	_refresh_settings_buttons()


func _refresh_settings_buttons() -> void:
	if _menu_mute_btn and _audio:
		_menu_mute_btn.text = "Ton: AUS" if _audio.muted else "Ton: EIN"
	if _menu_autowave_btn:
		_menu_autowave_btn.text = "Auto-Start naechste Welle: EIN" if _auto_wave_cache else "Auto-Start naechste Welle: AUS"
	if _menu_speed_btn:
		_menu_speed_btn.text = "Start-Tempo: %dx" % int(round(_def_speed_cache))


func set_save_code_result(code_txt: String, msg: String, ok: bool) -> void:
	if _menu_save_code_input and code_txt != "":
		_menu_save_code_input.text = code_txt
		_menu_save_code_input.select_all()
	if _menu_save_code_status:
		_menu_save_code_status.text = msg
		_menu_save_code_status.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55) if ok else Color(1.0, 0.42, 0.38))


func _refresh_main_menu(campaign_stars: Dictionary, profile_state: Dictionary = {}) -> void:
	var pname := str(profile_state.get("active_name", "Kommandant"))
	var unlocked_idx := int(profile_state.get("unlocked_level", 0))
	var unlock_all := bool(profile_state.get("unlock_all", false))
	var tot_stars := int(profile_state.get("total_stars", 0))
	var max_lvls := CampaignData.get_level_count()
	var shown_unlocked := max_lvls if unlock_all else clampi(unlocked_idx + 1, 1, max_lvls)
	var mobile := _is_mobile_mode()
	if _menu_profile_label:
		if mobile:
			_menu_profile_label.text = "%s  |  %d/%d Lvl  |  %d/%d*" % [pname, shown_unlocked, max_lvls, tot_stars, max_lvls * 3]
		else:
			_menu_profile_label.text = "Spieler: %s  |  Freigeschaltet: %d/%d  |  Sterne: %d/%d" % [pname, shown_unlocked, max_lvls, tot_stars, max_lvls * 3]
	if _menu_profile_opt:
		var plist: Array = profile_state.get("profiles", [pname])
		_updating_profile_opt = true
		_menu_profile_opt.clear()
		var active_i := 0
		for pi in range(plist.size()):
			var pn := str(plist[pi])
			_menu_profile_opt.add_item(pn)
			if pn == pname:
				active_i = pi
		if _menu_profile_opt.item_count > 0:
			_menu_profile_opt.select(active_i)
		_updating_profile_opt = false
	if _menu_unlock_all_btn:
		_menu_unlock_all_btn.text = "Alle Level frei: EIN" if unlock_all else "Alle Level frei: AUS"
		_style_button(_menu_unlock_all_btn, Color(0.35, 0.90, 0.55) if unlock_all else Color(0.50, 0.78, 0.98), unlock_all)
	if _menu_settings_unlock_btn:
		var tot_lvls := CampaignData.get_level_count()
		_menu_settings_unlock_btn.text = ("Alle %d Level freischalten: EIN" % tot_lvls) if unlock_all else ("Alle %d Level freischalten: AUS" % tot_lvls)
		_style_button(_menu_settings_unlock_btn, Color(0.35, 0.90, 0.55) if unlock_all else Color(0.45, 0.78, 0.98), unlock_all)

	for i in range(_menu_diff_btns.size()):
		var dd := DifficultyData.get_diff(i)
		_style_button(_menu_diff_btns[i], dd["accent"], i == _menu_diff_idx)
	var cur_d := DifficultyData.get_diff(_menu_diff_idx)
	if mobile:
		_menu_diff_info.text = "%s: %s" % [cur_d["name"], DifficultyData.format_modifiers(_menu_diff_idx)]
	else:
		_menu_diff_info.text = "%s: %s\nWerte: %s" % [cur_d["name"], cur_d["desc"], DifficultyData.format_modifiers(_menu_diff_idx)]

	for i in range(_menu_level_btns.size()):
		var ldef := CampaignData.get_level(i)
		var lvl_id := int(ldef["id"])
		var stars := int(campaign_stars.get(i, 0))
		var is_unlocked := unlock_all or i <= unlocked_idx or stars > 0
		var portals := (ldef["paths"] as Array).size()
		var gates := (ldef["citadels"] as Array).size() if ldef.has("citadels") else 1
		var gate_word := "Tor" if gates == 1 else "Tore"
		var mut_id := str(ldef.get("mutator", ""))
		var mut_info := GameManager.get_mutator_info(mut_id) if mut_id != "" else {}
		var info_line: String = str(ldef["classes_hint"])
		if not mut_info.is_empty() and not mobile:
			info_line += "  |  Regel: %s" % mut_info["name"]
		var has_elev := not (ldef.get("elevations", []) as Array).is_empty()
		var dyn_cnt := (ldef.get("dynamic_paths", []) as Array).size()
		var feat_hint := ""
		if has_elev:
			feat_hint += " | EBENEN"
		if dyn_cnt > 0:
			feat_hint += " | +%d GEHEIM-WEG" % dyn_cnt
		var unlock_hint := ""
		if not unlock_all:
			if lvl_id == 2:
				unlock_hint = " | +NEU: Greifen-Flak"
			elif lvl_id == 3:
				unlock_hint = " | +NEU: Arkan & Frost"
			elif lvl_id == 4:
				unlock_hint = " | +NEU: Schrein"
		var b := _menu_level_btns[i]
		b.disabled = not is_unlocked
		if is_unlocked:
			if mobile:
				var st_tag := "%d/3*" % stars if stars > 0 else "Offen"
				b.text = "L%d: %s  [%s]\n%dP | %d %s | %dW%s%s\nZiel: %s" % [
					lvl_id, ldef["name"], st_tag, portals, gates, gate_word, (ldef["waves"] as Array).size(), feat_hint, unlock_hint, ldef["mission_desc"]
				]
			else:
				var star_txt := "Sterne: %d/3" % stars if stars > 0 else "Offen"
				b.text = "Level %d: %s  (%dx%d | %dP | %d %s | %dW | %s)\n%s%s\nAufgabe: %s" % [
					lvl_id, ldef["name"], int(ldef["grid_w"]), int(ldef["grid_h"]), portals, gates, gate_word, (ldef["waves"] as Array).size(),
					star_txt, info_line, unlock_hint, ldef["mission_desc"]
				]
			var accent := Color(0.95, 0.78, 0.28) if stars > 0 else Color(0.45, 0.74, 0.96)
			_style_button(b, accent, i == _menu_level_idx)
		else:
			if mobile:
				b.text = "L%d: %s  [Gesperrt]\n%dP | %d %s | %dW%s — Erst L%d gewinnen" % [
					lvl_id, ldef["name"], portals, gates, gate_word, (ldef["waves"] as Array).size(), unlock_hint, i
				]
			else:
				b.text = "Level %d: %s  (%dx%d | %dP | %d %s | %dW | [GESPERRT])\nErst Level %d gewinnen oder 'Alle Level frei' aktivieren" % [
					lvl_id, ldef["name"], int(ldef["grid_w"]), int(ldef["grid_h"]), portals, gates, gate_word, (ldef["waves"] as Array).size(), i
				]
			_style_button(b, Color(0.35, 0.38, 0.44), false)

	var sel_l := CampaignData.get_level(_menu_level_idx)
	_menu_start_summary.text = "Profil: %s\nAusgewaehlt:\nLevel %d: %s\nSchwierigkeit: %s" % [
		pname, int(sel_l["id"]), sel_l["name"], cur_d["name"]
	]
	if _btn_menu_resume:
		_btn_menu_resume.visible = _menu_can_resume
	if _btn_menu_start:
		_btn_menu_start.text = "NEUE SCHLACHT ->" if _menu_can_resume else "SCHLACHT STARTEN ->"
	_refresh_settings_buttons()


func _build_rune_tooltip() -> void:
	_rune_tooltip_panel = PanelContainer.new()
	_rune_tooltip_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.11, 0.94), Color(1.0, 0.55, 0.25), 2))
	_rune_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rune_tooltip_panel.visible = false
	_battle_ui_root.add_child(_rune_tooltip_panel)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rune_tooltip_panel.add_child(tv)

	_rune_tip_title = Label.new()
	_rune_tip_title.add_theme_font_size_override("font_size", 13)
	_rune_tip_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(_rune_tip_title)

	_rune_tip_bonus = Label.new()
	_rune_tip_bonus.add_theme_font_size_override("font_size", 12)
	_rune_tip_bonus.add_theme_color_override("font_color", Color(0.96, 0.94, 0.86))
	_rune_tip_bonus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(_rune_tip_bonus)

	_rune_tip_status = Label.new()
	_rune_tip_status.add_theme_font_size_override("font_size", 11)
	_rune_tip_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(_rune_tip_status)


func _any_modal_open() -> bool:
	return (_help_panel and _help_panel.visible) \
		or (_bank_modal and _bank_modal.visible) \
		or (_tree_modal and _tree_modal.visible) \
		or (_end_modal and _end_modal.visible)


func _update_rune_hover_tooltip() -> void:
	if not _rune_tooltip_panel or not _battle_ui_root or not _battle_ui_root.visible:
		if _rune_tooltip_panel:
			_rune_tooltip_panel.visible = false
		return
	if _any_modal_open() or not is_instance_valid(_cam) or not is_instance_valid(_game):
		_rune_tooltip_panel.visible = false
		return
	var mb: MapBuilder = _game.get("map_builder") as MapBuilder
	if not is_instance_valid(mb):
		_rune_tooltip_panel.visible = false
		return
	var vp := get_viewport()
	if vp == null or vp.gui_get_hovered_control() != null:
		_rune_tooltip_panel.visible = false
		return
	var cam3d := _cam.get_camera()
	if not is_instance_valid(cam3d):
		_rune_tooltip_panel.visible = false
		return

	var mp := vp.get_mouse_position()
	var hit_pos: Vector3 = _game._raycast_ground(mp) if _game.has_method("_raycast_ground") else Vector3(-999, -999, -999)
	if hit_pos == Vector3(-999, -999, -999):
		_rune_tooltip_panel.visible = false
		return
	var grid_coord := mb.world_to_tile(hit_pos)
	if not mb.is_in_bounds(grid_coord):
		_rune_tooltip_panel.visible = false
		return

	var rtype := mb.get_rune_at(grid_coord)
	if rtype == "" or not RUNE_INFO.has(rtype):
		_rune_tooltip_panel.visible = false
		return

	var occ_name := ""
	var tbt: Variant = _game.get("towers_by_tile")
	if typeof(tbt) == TYPE_DICTIONARY and (tbt as Dictionary).has(grid_coord):
		var occ_tower := (tbt as Dictionary)[grid_coord] as Tower
		if is_instance_valid(occ_tower):
			occ_name = str(TowerData.get_def(occ_tower.tower_id)["name"])

	var tip_sig := "%s|%d,%d|%s|%s" % [rtype, grid_coord.x, grid_coord.y, occ_name, _active_build_id]
	if tip_sig != _last_rune_tip_sig:
		_last_rune_tip_sig = tip_sig
		var rinfo: Dictionary = RUNE_INFO[rtype]
		var acc: Color = rinfo["accent"]
		_rune_tooltip_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.11, 0.94), acc, 2))
		_rune_tip_title.text = "%s (%s)" % [str(rinfo["name"]).to_upper(), rinfo["color_label"]]
		_rune_tip_title.add_theme_color_override("font_color", acc.lightened(0.18))
		_rune_tip_bonus.text = "%s fuer den Turm auf diesem Feld" % rinfo["bonus"]
		if occ_name != "":
			_rune_tip_status.text = "Aktiv auf: %s" % occ_name
			_rune_tip_status.add_theme_color_override("font_color", Color(0.58, 0.96, 0.62))
		elif _active_build_id != "":
			var bname := str(TowerData.get_def(_active_build_id)["name"])
			_rune_tip_status.text = "Klick: %s mit Runen-Bonus bauen" % bname
			_rune_tip_status.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
		else:
			_rune_tip_status.text = "Tipp: Turm [1-5] hierauf bauen fuer Bonus"
			_rune_tip_status.add_theme_color_override("font_color", Color(0.74, 0.84, 0.94))
		_rune_tooltip_panel.reset_size()

	_rune_tooltip_panel.visible = true
	var vp_size := vp.get_visible_rect().size
	var tip_sz := _rune_tooltip_panel.size
	var pos_x := clampf(mp.x + 18.0, 10.0, maxf(10.0, vp_size.x - tip_sz.x - 10.0))
	var prefer_y := mp.y - tip_sz.y - 14.0
	if prefer_y < 104.0:
		prefer_y = mp.y + 22.0
	var pos_y := clampf(prefer_y, 104.0, maxf(104.0, vp_size.y - tip_sz.y - 230.0))
	_rune_tooltip_panel.position = Vector2(pos_x, pos_y)


func _build_help_modal() -> void:
	_help_panel = PanelContainer.new()
	_help_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.13, 0.96)))
	_help_panel.set_anchors_preset(Control.PRESET_CENTER)
	_help_panel.offset_left = -315
	_help_panel.offset_right = 315
	_help_panel.offset_top = -195
	_help_panel.offset_bottom = 165
	_help_panel.visible = false
	_battle_ui_root.add_child(_help_panel)

	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 8)
	_help_panel.add_child(hv)
	var ht := Label.new()
	ht.text = "STEUERUNG, KLASSEN & SYSTEME"
	ht.add_theme_font_size_override("font_size", 17)
	ht.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	hv.add_child(ht)
	var hb := Label.new()
	hb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hb.text = "- Kamera & Zoom: WASD/Pfeile, Mausrad, Slider oben rechts oder [F] fuer Ganze Karte\n- Turmbau [1-5] & Ausbau [Q/W]: 5 klare Pfade (2x linear, 3x 2 Alternativen) im [T] Stammbaum\n- Gegner-Klassen (Welle-Info [I]):\n  [FLUG]: Gargoyles, Zeppeline (werfen Goblins ab), Frostwyrm (Greifen-Flak / Flak-Bastion nutzen!)\n  [MECH]: Dampfpanzer, Schredder, Koloss (anfaellig fuer Sturm-EMP & Belagerung)\n  [UNSICHTBAR]: Phantom-Geister & Tarn-Boss (nur Arkan [4] & Schrein [5] enttarnen sie!)\n  [AETHER] & [HEIL]: Geister & Schamanen (kontern mit Runenturm / Drachenfeuer)\n- Bank [B]: Betrag & Laufzeit (1-6 Wellen) frei waehlen -> exponentielle Zinsen (+8% bis +277%)!\n- Spieltempo [Tab]: 1x / 2x / 3x Geschwindigkeit"
	hb.add_theme_font_size_override("font_size", 12)
	hv.add_child(hb)

	var rune_box := PanelContainer.new()
	rune_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.12, 0.18, 0.96), Color(0.75, 0.64, 0.30), 1))
	hv.add_child(rune_box)
	var rune_v := VBoxContainer.new()
	rune_v.add_theme_constant_override("separation", 5)
	rune_box.add_child(rune_v)
	var rune_hdr := Label.new()
	rune_hdr.text = "KRAFT-RUNEN (FARBIGE KREISE AUF DER KARTE - MAUSZEIGER ZEIGT INFO):"
	rune_hdr.add_theme_font_size_override("font_size", 11)
	rune_hdr.add_theme_color_override("font_color", Color(0.98, 0.86, 0.40))
	rune_v.add_child(rune_hdr)
	_help_rune_row = BoxContainer.new()
	_help_rune_row.vertical = false
	_help_rune_row.add_theme_constant_override("separation", 6)
	rune_v.add_child(_help_rune_row)
	for rkey in ["power", "haste", "range"]:
		var rinfo: Dictionary = RUNE_INFO[rkey]
		var rcard := PanelContainer.new()
		rcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rcard.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.12, 0.95), rinfo["accent"], 2))
		_help_rune_row.add_child(rcard)
		var rlbl := Label.new()
		rlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rlbl.add_theme_font_size_override("font_size", 11)
		rlbl.add_theme_color_override("font_color", (rinfo["accent"] as Color).lightened(0.20))
		rlbl.text = "%s: %s\n%s" % [rinfo["color_label"], rinfo["name"], rinfo["bonus"]]
		rcard.add_child(rlbl)

	var hclose := Button.new()
	hclose.text = "Schliessen"
	_style_button(hclose, Color(0.86, 0.66, 0.24))
	hclose.pressed.connect(func(): _help_panel.visible = false)
	hv.add_child(hclose)


func _build_bank_modal() -> void:
	_bank_modal = PanelContainer.new()
	_bank_modal.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.12, 0.97), Color(1.0, 0.82, 0.26), 3))
	_bank_modal.set_anchors_preset(Control.PRESET_CENTER)
	_bank_modal.offset_left = -350
	_bank_modal.offset_right = 350
	_bank_modal.offset_top = -290
	_bank_modal.offset_bottom = 195
	_bank_modal.visible = false
	_battle_ui_root.add_child(_bank_modal)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 8)
	_bank_modal.add_child(bv)

	var head := HBoxContainer.new()
	bv.add_child(head)
	var bt := Label.new()
	bt.text = "KOENIGLICHE BANK - EXPONENTIELLE ANLAGE"
	bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bt.add_theme_font_size_override("font_size", 17)
	bt.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
	head.add_child(bt)
	var bclose := Button.new()
	bclose.text = "X"
	bclose.custom_minimum_size = Vector2(32, 28)
	_style_button(bclose, Color(0.85, 0.36, 0.28))
	bclose.pressed.connect(func(): _bank_modal.visible = false)
	head.add_child(bclose)

	_bank_summary_lbl = Label.new()
	_bank_summary_lbl.add_theme_font_size_override("font_size", 13)
	_bank_summary_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.82))
	bv.add_child(_bank_summary_lbl)

	var note := Label.new()
	note.text = "Eingezahltes Gold ist waehrend der Laufzeit gesperrt. Laengere Laufzeit (1 bis 6 Wellen) steigert die Zinsen EXPONENTIELL!"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Color(1.0, 0.74, 0.36))
	bv.add_child(note)

	_bank_amt_row = BoxContainer.new()
	_bank_amt_row.vertical = false
	_bank_amt_row.add_theme_constant_override("separation", 6)
	bv.add_child(_bank_amt_row)
	_bank_amt_lbl = Label.new()
	_bank_amt_lbl.custom_minimum_size = Vector2(115, 0)
	_bank_amt_lbl.add_theme_font_size_override("font_size", 13)
	_bank_amt_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34))
	_bank_amt_row.add_child(_bank_amt_lbl)

	var quick_grid := HBoxContainer.new()
	quick_grid.add_theme_constant_override("separation", 4)
	quick_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bank_amt_row.add_child(quick_grid)

	var quick_defs := [
		{"lbl": "50g", "val": 50, "mode": "abs"},
		{"lbl": "100g", "val": 100, "mode": "abs"},
		{"lbl": "250g", "val": 250, "mode": "abs"},
		{"lbl": "50%", "val": 50, "mode": "pct"},
		{"lbl": "Max", "val": 100, "mode": "pct"},
		{"lbl": "-50g", "val": -50, "mode": "delta"},
		{"lbl": "+50g", "val": 50, "mode": "delta"},
	]
	for qd in quick_defs:
		var qb := Button.new()
		qb.text = qd["lbl"]
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.custom_minimum_size = Vector2(0, 28)
		_style_button(qb, Color(0.55, 0.78, 0.96))
		var mode: String = qd["mode"]
		var qv: int = int(qd["val"])
		qb.pressed.connect(func():
			if mode == "abs":
				_bank_sel_amount = qv
			elif mode == "pct":
				_bank_sel_amount = maxi(BankManager.MIN_DEPOSIT, int(floor(float(_gold_cache) * float(qv) / 100.0 / 10.0)) * 10)
			else:
				_bank_sel_amount += qv
			_bank_sel_amount = clampi(_bank_sel_amount, BankManager.MIN_DEPOSIT, maxi(BankManager.MIN_DEPOSIT, _gold_cache))
			_refresh_bank_modal()
		)
		quick_grid.add_child(qb)

	_bank_amount_slider = HSlider.new()
	_bank_amount_slider.min_value = float(BankManager.MIN_DEPOSIT)
	_bank_amount_slider.max_value = 500.0
	_bank_amount_slider.step = 10.0
	_bank_amount_slider.value = float(_bank_sel_amount)
	_bank_amount_slider.value_changed.connect(func(v: float):
		if not _updating_bank_slider:
			_bank_sel_amount = int(round(v))
			_refresh_bank_modal()
	)
	bv.add_child(_bank_amount_slider)

	var w_lbl := Label.new()
	w_lbl.text = "LAUFZEIT WAEHLEN (Zins steigt exponentiell mit jeder Welle):"
	w_lbl.add_theme_font_size_override("font_size", 12)
	w_lbl.add_theme_color_override("font_color", Color(0.76, 0.90, 1.0))
	bv.add_child(w_lbl)

	var w_row := HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 6)
	bv.add_child(w_row)
	_bank_wave_btns.clear()
	for w in range(BankManager.MIN_WAVES, BankManager.MAX_WAVES + 1):
		var wb := Button.new()
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wb.custom_minimum_size = Vector2(0, 44)
		wb.add_theme_font_size_override("font_size", 12)
		var wv := w
		wb.pressed.connect(func():
			_bank_sel_waves = wv
			_refresh_bank_modal()
		)
		w_row.add_child(wb)
		_bank_wave_btns.append(wb)

	_bank_warn_lbl = Label.new()
	_bank_warn_lbl.add_theme_font_size_override("font_size", 11)
	_bank_warn_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.30))
	_bank_warn_lbl.visible = false
	bv.add_child(_bank_warn_lbl)

	_bank_preview_lbl = Label.new()
	_bank_preview_lbl.add_theme_font_size_override("font_size", 13)
	_bank_preview_lbl.add_theme_color_override("font_color", Color(0.55, 1.0, 0.62))
	bv.add_child(_bank_preview_lbl)

	_bank_commit_btn = Button.new()
	_bank_commit_btn.custom_minimum_size = Vector2(0, 38)
	_bank_commit_btn.add_theme_font_size_override("font_size", 14)
	_style_button(_bank_commit_btn, Color(1.0, 0.82, 0.24), true)
	_bank_commit_btn.pressed.connect(func(): deposit_requested.emit(_bank_sel_amount, _bank_sel_waves))
	bv.add_child(_bank_commit_btn)

	var act_title := Label.new()
	act_title.text = "LAUFENDE GESPERRTE ANLAGEN:"
	act_title.add_theme_font_size_override("font_size", 12)
	act_title.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0))
	bv.add_child(act_title)

	_bank_active_lbl = Label.new()
	_bank_active_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bank_active_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bank_active_lbl.add_theme_font_size_override("font_size", 11)
	bv.add_child(_bank_active_lbl)


func _refresh_bank_modal() -> void:
	if not _bank:
		return
	var max_amt := maxi(BankManager.MIN_DEPOSIT, (_gold_cache / 10) * 10)
	_bank_sel_amount = clampi(_bank_sel_amount, BankManager.MIN_DEPOSIT, max_amt)
	_updating_bank_slider = true
	_bank_amount_slider.min_value = float(BankManager.MIN_DEPOSIT)
	_bank_amount_slider.max_value = float(max_amt)
	_bank_amount_slider.value = float(_bank_sel_amount)
	_updating_bank_slider = false

	_bank_summary_lbl.text = "Verfuegbares Gold: %dg   |   Gesperrt im Tresor: %dg   |   Erhaltene Zinsen: +%dg" % [
		_gold_cache, _bank.get_locked_principal(), _bank.total_interest_earned
	]
	_bank_amt_lbl.text = "Betrag: %dg" % _bank_sel_amount

	for i in range(_bank_wave_btns.size()):
		var w := BankManager.MIN_WAVES + i
		var pct := int(round(_bank.get_rate_for_waves(w) * 100.0))
		var wb := _bank_wave_btns[i]
		wb.text = "%d %s\n+%d%%" % [w, ("Welle" if w == 1 else "Wellen"), pct]
		_style_button(wb, Color(1.0, 0.84, 0.26) if w == _bank_sel_waves else Color(0.45, 0.72, 0.96), w == _bank_sel_waves)

	var payout := _bank.calculate_payout(_bank_sel_amount, _bank_sel_waves)
	var profit := payout - _bank_sel_amount
	var pct_sel := int(round(_bank.get_rate_for_waves(_bank_sel_waves) * 100.0))
	_bank_preview_lbl.text = "Vorschau: %s" % _bank.format_deposit_preview(_bank_sel_amount, _bank_sel_waves)

	if _bank_remaining_waves > 0 and _bank_sel_waves > _bank_remaining_waves:
		_bank_warn_lbl.visible = true
		_bank_warn_lbl.text = "Hinweis: Nur noch %d Wellen im Level uebrig - Anlage reift nicht rechtzeitig aus!" % _bank_remaining_waves
	else:
		_bank_warn_lbl.visible = false

	var can_dep := _bank.can_deposit_custom(_bank_sel_amount, _bank_sel_waves, _gold_cache)
	_bank_commit_btn.disabled = not can_dep
	_bank_commit_btn.text = "JETZT ANLEGEN: %dg fuer %d %s -> Auszahlung %dg (+%dg / +%d%%)" % [
		_bank_sel_amount, _bank_sel_waves, ("Welle" if _bank_sel_waves == 1 else "Wellen"), payout, profit, pct_sel
	]

	if _bank.active_deposits.is_empty():
		_bank_active_lbl.text = "Keine aktiven Anlagen. Waehle Betrag und Laufzeit oben!"
	else:
		var lines := PackedStringArray()
		for d in _bank.active_deposits:
			lines.append("- %s: %dg gesperrt -> Auszahlung %dg (noch %d von %d Wellen)" % [
				d["plan_name"], int(d["amount"]), int(d["payout"]), int(d["waves_left"]), int(d["waves_total"])
			])
		_bank_active_lbl.text = "\n".join(lines)


func _build_stammbaum_modal() -> void:
	_tree_modal = PanelContainer.new()
	_tree_modal.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.12, 0.97), Color(0.46, 0.78, 1.0), 3))
	_tree_modal.set_anchors_preset(Control.PRESET_CENTER)
	_tree_modal.offset_left = -520
	_tree_modal.offset_right = 520
	_tree_modal.offset_top = -315
	_tree_modal.offset_bottom = 205
	_tree_modal.visible = false
	_battle_ui_root.add_child(_tree_modal)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	_tree_modal.add_child(tv)

	var head := HBoxContainer.new()
	tv.add_child(head)
	var tt := Label.new()
	tt.text = "TURM-STAMMBAUM (14 TUERME IN 5 KLAREN PFADEN)"
	tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tt.add_theme_font_size_override("font_size", 18)
	tt.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	head.add_child(tt)
	var tclose := Button.new()
	tclose.text = "X"
	tclose.custom_minimum_size = Vector2(32, 28)
	_style_button(tclose, Color(0.85, 0.36, 0.28))
	tclose.pressed.connect(func(): _tree_modal.visible = false)
	head.add_child(tclose)

	var tree_scroll := ScrollContainer.new()
	tree_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tv.add_child(tree_scroll)
	var tree_inner_m := VBoxContainer.new()
	tree_inner_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree_inner_m.add_theme_constant_override("separation", 6)
	tree_scroll.add_child(tree_inner_m)
	_populate_stammbaum_contents(tree_inner_m)


func _populate_stammbaum_contents(container: VBoxContainer) -> void:
	var root_box := PanelContainer.new()
	root_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.15, 0.22), Color(0.32, 0.62, 0.98), 2))
	container.add_child(root_box)
	var root_lbl := Label.new()
	root_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_lbl.text = "KLARER TURMAUSBAU [1-6]: 6 Pfade (17 Tuerme) — linear oder max. 2 Spezial-Alternativen [Q/W]."
	root_lbl.add_theme_font_size_override("font_size", 12)
	root_box.add_child(root_lbl)

	var cols := BoxContainer.new()
	cols.vertical = false
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 6)
	container.add_child(cols)
	_tree_cols_boxes.append(cols)

	for br in TowerData.get_tree_branches():
		var col_panel := PanelContainer.new()
		col_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.11, 0.16), br["color"], 2))
		cols.add_child(col_panel)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 5)
		col_panel.add_child(cv)

		var btitle := Label.new()
		btitle.text = "%s\n(%s)" % [br["title"], br["fork_label"]]
		btitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btitle.add_theme_font_size_override("font_size", 12)
		btitle.add_theme_color_override("font_color", br["color"])
		cv.add_child(btitle)

		var base_id: String = br.get("base", "")
		if base_id != "":
			var bdef := TowerData.get_def(base_id)
			var blbl := Label.new()
			blbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			blbl.text = "Stufe 1: %s (%dg)\n%s" % [bdef["name"], int(bdef["direct_cost"]), bdef["ability_tag"]]
			blbl.add_theme_font_size_override("font_size", 11)
			blbl.add_theme_color_override("font_color", Color(0.84, 0.90, 1.0))
			cv.add_child(blbl)

		var t2def := TowerData.get_def(br["tier2"])
		var t2lbl := Label.new()
		t2lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var cost_str := "+%dg (Direkt %dg)" % [int(t2def["cost"]), int(t2def["direct_cost"])] if base_id != "" else ("Bau %dg" % int(t2def["direct_cost"]))
		t2lbl.text = "Stufe 2: %s (%s)\n%s\n%s" % [
			t2def["name"], cost_str, t2def["target_class_label"], t2def["ability_tag"]
		]
		t2lbl.add_theme_font_size_override("font_size", 11)
		t2lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.84))
		cv.add_child(t2lbl)

		cv.add_child(HSeparator.new())

		for t3id in br["tier3"]:
			var d3 := TowerData.get_def(t3id)
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.14, 0.20), d3["accent"], 1))
			cv.add_child(card)
			var l3 := Label.new()
			l3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l3.text = "Stufe 3 [%s]: %s (+%dg)\nDmg %.0f | Rw %.1fm\n%s" % [
				d3["hotkey"], d3["name"], int(d3["cost"]), float(d3["damage"]), float(d3["range"]), d3["ability_tag"]
			]
			l3.add_theme_font_size_override("font_size", 11)
			l3.add_theme_color_override("font_color", d3["accent"].lightened(0.25))
			card.add_child(l3)


func _build_end_modal() -> void:
	_end_modal = PanelContainer.new()
	_end_modal.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.12, 0.97), Color(0.92, 0.72, 0.28), 3))
	_end_modal.set_anchors_preset(Control.PRESET_CENTER)
	_end_modal.offset_left = -280
	_end_modal.offset_right = 280
	_end_modal.offset_top = -155
	_end_modal.offset_bottom = 155
	_end_modal.visible = false
	_battle_ui_root.add_child(_end_modal)

	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 10)
	_end_modal.add_child(ev)
	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 20)
	ev.add_child(_end_title)
	_end_body = Label.new()
	_end_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_body.add_theme_font_size_override("font_size", 13)
	ev.add_child(_end_body)

	_end_btn_row = BoxContainer.new()
	_end_btn_row.vertical = false
	_end_btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_end_btn_row.add_theme_constant_override("separation", 10)
	ev.add_child(_end_btn_row)

	var bmenu := Button.new()
	bmenu.text = "Hauptmenue"
	bmenu.custom_minimum_size = Vector2(120, 36)
	_style_button(bmenu, Color(0.56, 0.88, 0.52))
	bmenu.pressed.connect(func(): menu_open_requested.emit())
	_end_btn_row.add_child(bmenu)

	var brestart := Button.new()
	brestart.text = "Wiederholen"
	brestart.custom_minimum_size = Vector2(120, 36)
	_style_button(brestart, Color(0.65, 0.72, 0.85))
	brestart.pressed.connect(func(): restart_requested.emit())
	_end_btn_row.add_child(brestart)

	_btn_next_level = Button.new()
	_btn_next_level.text = "Naechstes Level ->"
	_btn_next_level.custom_minimum_size = Vector2(150, 36)
	_style_button(_btn_next_level, Color(0.92, 0.72, 0.24))
	_btn_next_level.pressed.connect(func(): next_level_requested.emit())
	_end_btn_row.add_child(_btn_next_level)


func _get_css_viewport_size() -> Vector2:
	if OS.has_feature("web"):
		var w := float(JavaScriptBridge.eval("window.innerWidth || 0"))
		var h := float(JavaScriptBridge.eval("window.innerHeight || 0"))
		if w > 60.0 and h > 60.0:
			return Vector2(w, h)
	var win_sz := Vector2(DisplayServer.window_get_size())
	var scr_scale := maxf(1.0, DisplayServer.screen_get_scale())
	if win_sz.x > 60.0 and win_sz.y > 60.0:
		return win_sz / scr_scale
	return get_viewport().get_visible_rect().size


func _get_ui_mode() -> String:
	var css := _get_css_viewport_size()
	var short_side := minf(css.x, css.y)
	if css.y > css.x and short_side <= 680.0:
		return "mobile_portrait"
	if css.x >= css.y and short_side <= 560.0:
		return "mobile_landscape"
	return "desktop"


func _is_mobile_mode() -> bool:
	return _get_ui_mode() != "desktop"


func _is_portrait_mode() -> bool:
	var mode := _get_ui_mode()
	if mode == "mobile_portrait":
		return true
	if mode == "mobile_landscape":
		return false
	var vp := get_viewport().get_visible_rect().size
	return vp.y > vp.x or vp.x < 820.0


func _sync_mobile_scale() -> void:
	var win := get_window()
	if not is_instance_valid(win):
		return
	var css := _get_css_viewport_size()
	var short_side := minf(css.x, css.y)
	var aspect := css.x / maxf(1.0, css.y)
	var desired_csf := 1.0
	if css.y > css.x and short_side <= 680.0:
		desired_csf = clampf(1440.0 / 440.0, 1.0, 3.3)
	elif css.x >= css.y and short_side <= 560.0:
		if aspect >= 1.6:
			desired_csf = clampf(900.0 / 470.0, 1.0, 2.0)
		else:
			desired_csf = clampf(1440.0 / 760.0, 1.0, 2.0)
	elif short_side <= 780.0:
		desired_csf = 2.0 if css.y > css.x else 1.28
	if absf(win.content_scale_factor - desired_csf) > 0.02:
		win.content_scale_factor = desired_csf


func _clamp_center_panel(p: PanelContainer, max_half_w: float, top_off: float, bot_off: float) -> void:
	if not is_instance_valid(p):
		return
	var vp := get_viewport().get_visible_rect().size
	var hw := minf(max_half_w, maxf(140.0, vp.x * 0.5 - 10.0))
	var max_hh := maxf(120.0, vp.y * 0.5 - 16.0)
	p.offset_left = -hw
	p.offset_right = hw
	p.offset_top = clampf(top_off, -max_hh, max_hh)
	p.offset_bottom = clampf(bot_off, -max_hh, max_hh)


func _apply_responsive_layout() -> void:
	_sync_mobile_scale()
	var vp := get_viewport().get_visible_rect().size
	var mode := _get_ui_mode()
	var portrait := (mode == "mobile_portrait") or (mode == "desktop" and _is_portrait_mode())
	var m_land := (mode == "mobile_landscape")
	var m_any := (mode != "desktop")

	# 1. Main Menu responsive adaptation
	if _menu_frame:
		var m := 6.0 if portrait else (8.0 if m_land else 26.0)
		var mv := 6.0 if m_any else 20.0
		_menu_frame.offset_left = m
		_menu_frame.offset_top = mv
		_menu_frame.offset_right = -m
		_menu_frame.offset_bottom = -mv
	if _menu_hdr_box:
		_menu_hdr_box.vertical = portrait
	if _menu_title_lbl:
		_menu_title_lbl.text = "BASTION VON LORDAERON" if m_any else "BASTION VON LORDAERON - HAUPTMENUE"
		_menu_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if portrait else HORIZONTAL_ALIGNMENT_LEFT
		_menu_title_lbl.add_theme_font_size_override("font_size", 17 if portrait else (17 if m_land else 24))
	if _menu_sub_lbl:
		_menu_sub_lbl.visible = not m_any and (not portrait or vp.x >= 600.0)
	if _btn_menu_resume:
		_btn_menu_resume.custom_minimum_size = Vector2(0, 38) if portrait else (Vector2(165, 36) if m_land else Vector2(220, 44))
		_btn_menu_resume.add_theme_font_size_override("font_size", 14 if portrait else (13 if m_land else 14))
	if _btn_menu_start:
		_btn_menu_start.custom_minimum_size = Vector2(0, 42) if portrait else (Vector2(185, 36) if m_land else Vector2(210, 44))
		_btn_menu_start.add_theme_font_size_override("font_size", 15 if portrait else (14 if m_land else 15))

	if _menu_prof_box:
		_menu_prof_box.vertical = portrait
	if _menu_prof_controls:
		_menu_prof_controls.vertical = portrait
	if _menu_prof_sel_lbl:
		_menu_prof_sel_lbl.visible = not m_any
	if _menu_profile_label:
		_menu_profile_label.add_theme_font_size_override("font_size", 12 if m_any else 13)
	if _menu_profile_opt:
		_menu_profile_opt.custom_minimum_size = Vector2(0, 32) if portrait else (Vector2(120, 30) if m_land else Vector2(165, 32))
	if _menu_profile_input:
		_menu_profile_input.custom_minimum_size = Vector2(0, 32) if portrait else (Vector2(120, 30) if m_land else Vector2(180, 32))
	if _menu_btn_prof_new:
		_menu_btn_prof_new.custom_minimum_size = Vector2(88, 32) if portrait else (Vector2(66, 30) if m_land else Vector2(160, 32))
		_menu_btn_prof_new.text = "Neu +" if m_any else "Profil anlegen / laden"

	if _menu_body_box:
		_menu_body_box.vertical = portrait
	if _menu_nav_panel:
		_menu_nav_panel.custom_minimum_size = Vector2(0, 42) if portrait else (Vector2(146, 0) if m_land else Vector2(205, 0))
	if _menu_nav_box:
		_menu_nav_box.vertical = not portrait
	if _menu_nav_spacer:
		_menu_nav_spacer.visible = not m_any
	if _menu_start_summary:
		_menu_start_summary.visible = not m_any
	var short_tabs := ["Kampagne", "Tuerme", "Gegner", "Optionen"]
	var long_tabs := ["Kampagne & Start", "Turm-Stammbaum", "Gegner-Lexikon", "Einstellungen & Hilfe"]
	for i in range(_menu_tab_btns.size()):
		var tb := _menu_tab_btns[i]
		tb.text = short_tabs[i] if m_any else long_tabs[i]
		tb.alignment = HORIZONTAL_ALIGNMENT_CENTER if portrait else HORIZONTAL_ALIGNMENT_LEFT
		tb.custom_minimum_size = Vector2(0, 36 if m_any else 40)
		tb.add_theme_font_size_override("font_size", 12 if portrait else (13 if m_land else 13))

	if _menu_diff_hdr_lbl:
		_menu_diff_hdr_lbl.text = "1. SCHWIERIGKEIT" if m_any else "1. SCHWIERIGKEITSGRAD WAEHLEN:"
		_menu_diff_hdr_lbl.add_theme_font_size_override("font_size", 13 if m_any else 14)
	if _menu_diff_grid:
		_menu_diff_grid.columns = 2 if portrait else DifficultyData.get_count()
	for db in _menu_diff_btns:
		db.custom_minimum_size = Vector2(0, 36 if portrait else (34 if m_land else 42))
		db.add_theme_font_size_override("font_size", 12)
	if _menu_diff_info:
		_menu_diff_info.add_theme_font_size_override("font_size", 11 if m_any else 12)
	if _menu_lvl_hdr_box:
		_menu_lvl_hdr_box.vertical = false
	if _menu_lvl_hdr_lbl:
		_menu_lvl_hdr_lbl.text = "2. KAMPAGNE" if m_any else "2. KAMPAGNEN-LEVEL WAEHLEN (Siege schalten naechstes Level frei):"
		_menu_lvl_hdr_lbl.add_theme_font_size_override("font_size", 13)
	if _menu_unlock_all_btn:
		_menu_unlock_all_btn.custom_minimum_size = Vector2(138, 30) if portrait else (Vector2(150, 30) if m_land else Vector2(185, 30))
	if _menu_lvl_grid:
		_menu_lvl_grid.columns = 1 if portrait else 2
	for lb in _menu_level_btns:
		lb.custom_minimum_size = Vector2(0, 68 if portrait else (64 if m_land else 68))
		lb.add_theme_font_size_override("font_size", 12)
	if _menu_lex_grid:
		_menu_lex_grid.columns = 1 if portrait else (2 if m_land else 3)
	if _menu_vol_box:
		_menu_vol_box.vertical = portrait
	if _menu_vol_lbl:
		_menu_vol_lbl.custom_minimum_size = Vector2(0 if m_any else 180, 0)
	if _menu_vol_slider:
		_menu_vol_slider.custom_minimum_size = Vector2(0 if portrait else 160, 24)
	if _menu_mute_btn:
		_menu_mute_btn.custom_minimum_size = Vector2(0 if portrait else 140, 32)
	if _menu_opt_box:
		_menu_opt_box.vertical = portrait
	if _menu_autowave_btn:
		_menu_autowave_btn.custom_minimum_size = Vector2(0 if m_any else 220, 36)
	if _menu_speed_btn:
		_menu_speed_btn.custom_minimum_size = Vector2(0 if m_any else 200, 36)
	if _menu_prog_box:
		_menu_prog_box.vertical = portrait
	if _menu_settings_unlock_btn:
		_menu_settings_unlock_btn.custom_minimum_size = Vector2(0 if m_any else 220, 34)
	if _menu_btn_reset:
		_menu_btn_reset.custom_minimum_size = Vector2(0 if m_any else 220, 34)
	if _menu_save_box:
		_menu_save_box.vertical = portrait
	if _menu_save_code_input:
		_menu_save_code_input.custom_minimum_size = Vector2(0, 34) if portrait else Vector2(160, 32)
	if _menu_btn_code_exp:
		_menu_btn_code_exp.custom_minimum_size = Vector2(0 if portrait else 180, 32)
	if _menu_btn_code_imp:
		_menu_btn_code_imp.custom_minimum_size = Vector2(0 if portrait else 110, 32)

	# 2. Battle HUD responsive adaptation
	var top_fsize := 14 if m_any else 13
	if _lbl_level:
		_lbl_level.add_theme_font_size_override("font_size", top_fsize)
	if _lbl_gold:
		_lbl_gold.add_theme_font_size_override("font_size", top_fsize)
	if _lbl_lives:
		_lbl_lives.add_theme_font_size_override("font_size", top_fsize)
	if _lbl_wave:
		_lbl_wave.add_theme_font_size_override("font_size", 13 if m_any else 12)
	if _lbl_diff_badge:
		_lbl_diff_badge.visible = not m_any

	if _top_bar:
		_top_bar.offset_left = 6 if (portrait or m_land) else 10
		_top_bar.offset_right = -6 if (portrait or m_land) else -10
		_top_bar.offset_top = 6 if portrait else (4 if m_land else 8)
		_top_bar.offset_bottom = 88 if portrait else (44 if m_land else 54)
	if _top_bar_box:
		_top_bar_box.vertical = portrait
	if _btn_tree:
		_btn_tree.visible = not (portrait or m_land)
	if _btn_help:
		_btn_help.visible = not m_any
		_btn_help.custom_minimum_size = Vector2(30, 32 if portrait else 30)

	var top_btns: Array[Button] = [_btn_bank, _btn_intel, _btn_wave, _btn_speed, _btn_menu_top]
	for tb_top in top_btns:
		if tb_top:
			tb_top.add_theme_font_size_override("font_size", 12 if portrait else 13)

	if portrait:
		if _btn_bank:
			_btn_bank.custom_minimum_size = Vector2(62, 36)
			_btn_bank.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if _btn_intel:
			_btn_intel.text = "Info"
			_btn_intel.custom_minimum_size = Vector2(52, 36)
			_btn_intel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if _btn_wave:
			_btn_wave.custom_minimum_size = Vector2(0, 36)
			_btn_wave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _btn_speed:
			_btn_speed.custom_minimum_size = Vector2(48, 36)
		if _btn_menu_top:
			_btn_menu_top.text = "Menue"
			_btn_menu_top.custom_minimum_size = Vector2(58, 36)
			_btn_menu_top.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	elif m_land:
		if _btn_bank:
			_btn_bank.custom_minimum_size = Vector2(66, 30)
			_btn_bank.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if _btn_intel:
			_btn_intel.text = "Info"
			_btn_intel.custom_minimum_size = Vector2(54, 30)
			_btn_intel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if _btn_wave:
			_btn_wave.custom_minimum_size = Vector2(116, 30)
			_btn_wave.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if _btn_speed:
			_btn_speed.custom_minimum_size = Vector2(44, 30)
		if _btn_menu_top:
			_btn_menu_top.text = "Menue"
			_btn_menu_top.custom_minimum_size = Vector2(62, 30)
			_btn_menu_top.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	else:
		if _btn_bank:
			_btn_bank.custom_minimum_size = Vector2(86, 30)
			_btn_bank.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if _btn_intel:
			_btn_intel.text = "Welle-Info [I]"
			_btn_intel.custom_minimum_size = Vector2(102, 30)
			_btn_intel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if _btn_wave:
			_btn_wave.custom_minimum_size = Vector2(138, 30)
			_btn_wave.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if _btn_speed:
			_btn_speed.custom_minimum_size = Vector2(46, 30)
		if _btn_menu_top:
			_btn_menu_top.text = "Menue [M]"
			_btn_menu_top.custom_minimum_size = Vector2(90, 30)
			_btn_menu_top.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	if _mission_row:
		_mission_row.offset_left = 6 if (portrait or m_land) else 10
		_mission_row.offset_top = 92 if portrait else (48 if m_land else 60)
		_mission_row.offset_bottom = 122 if portrait else (76 if m_land else 96)
		_mission_row.offset_right = -222 if portrait else (-210 if m_land else -345)
	if _zoom_panel:
		_zoom_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_zoom_panel.offset_top = 90 if portrait else (48 if m_land else 60)
		_zoom_panel.offset_bottom = 124 if portrait else (78 if m_land else 98)
		_zoom_panel.offset_left = -196 if portrait else (-202 if m_land else -335)
		_zoom_panel.offset_right = -6 if (portrait or m_land) else -10
	if _zoom_lbl:
		_zoom_lbl.visible = not (portrait or m_land)
	if _zoom_slider:
		_zoom_slider.visible = not (portrait or m_land)
	if _btn_fit:
		_btn_fit.text = "Ganz" if (portrait or m_land) else "Ganze Karte [F]"
		_btn_fit.custom_minimum_size = Vector2(46, 28) if portrait else (Vector2(50, 26) if m_land else Vector2(114, 24))
	if _btn_map_toggle:
		_btn_map_toggle.visible = portrait or m_land
		_btn_map_toggle.custom_minimum_size = Vector2(48, 28) if portrait else Vector2(52, 26)

	if _bottom_box:
		_bottom_box.vertical = portrait or m_land
		_bottom_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_bottom_box.offset_left = 6 if (portrait or m_land) else 10
		_bottom_box.offset_right = -6 if (portrait or m_land) else -10
		_bottom_box.offset_bottom = -8 if portrait else (-6 if m_land else -8)
		_bottom_box.offset_top = -196 if portrait else (-80 if m_land else -222)
		_bottom_box.add_theme_constant_override("separation", 6 if (portrait or m_land) else 10)
	if _map_panel:
		_map_panel.visible = (not (portrait or m_land)) or _portrait_map_visible
		_map_panel.custom_minimum_size = Vector2(0, 120) if portrait else (Vector2(160, 100) if m_land else Vector2(215, 208))
	if _btn_target_mode:
		_btn_target_mode.custom_minimum_size = Vector2(0, 36) if portrait else (Vector2(0, 34) if m_land else Vector2(138, 30))
		_btn_target_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL if m_any else Control.SIZE_SHRINK_BEGIN
	if _btn_sell:
		_btn_sell.custom_minimum_size = Vector2(0, 36) if portrait else (Vector2(0, 34) if m_land else Vector2(150, 30))
		_btn_sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL if m_any else Control.SIZE_SHRINK_BEGIN

	# 3. Modals & Banners responsive clamping
	if _help_rune_row:
		_help_rune_row.vertical = portrait
	for tc in _tree_cols_boxes:
		if is_instance_valid(tc):
			tc.vertical = portrait
	if _bank_amt_row:
		_bank_amt_row.vertical = portrait
	if _end_btn_row:
		_end_btn_row.vertical = portrait

	var hw_banner := minf(330.0 if not m_land else 520.0, vp.x * 0.5 - 8.0)
	if _banner_panel:
		_banner_panel.offset_left = -hw_banner
		_banner_panel.offset_right = hw_banner
		_banner_panel.offset_top = 132 if portrait else (80 if m_land else 102)
		_banner_panel.offset_bottom = 168 if portrait else (114 if m_land else 138)
	var hw_intel := minf(350.0 if not m_land else 520.0, vp.x * 0.5 - 8.0)
	if _wave_intel_panel:
		_wave_intel_panel.offset_left = -hw_intel
		_wave_intel_panel.offset_right = hw_intel
		_wave_intel_panel.offset_top = 132 if portrait else (80 if m_land else 102)
		_wave_intel_panel.offset_bottom = 176 if portrait else (120 if m_land else 148)

	_clamp_center_panel(_help_panel, 315.0, -230.0 if portrait else -195.0, 230.0 if portrait else 165.0)
	_clamp_center_panel(_bank_modal, 350.0, -290.0, 240.0 if portrait else 195.0)
	_clamp_center_panel(_tree_modal, 520.0, -315.0, 240.0 if portrait else 205.0)
	_clamp_center_panel(_end_modal, 280.0, -185.0 if portrait else -155.0, 185.0 if portrait else 155.0)

	_last_cmd_sig = ""
	_refresh_inspector_and_command_card()


func _on_cmd_button_pressed(slot: int) -> void:
	if slot >= 0 and slot < _cmd_actions.size() and _cmd_actions[slot].is_valid():
		if _audio:
			_audio.play("ui_click", -14.0)
		_cmd_actions[slot].call()


func _calc_effective_preview(t: Tower, target_def: Dictionary) -> Dictionary:
	var base_dmg := float(target_def["damage"])
	var pt := str(target_def.get("proj_type", ""))
	var is_magic := float(target_def.get("armor_pierce", 0.0)) >= 0.85 or pt in ["arcane_orb", "chain_lightning", "frost_nova", "banish_beam", "holy_bolt", "fire_bomb"]
	var mag_mult := Tower.mutator_magic_bonus if is_magic else 1.0
	var eff_dmg := base_dmg * (1.0 + 0.22 * float(t.overcharge_rank)) * t.buff_dmg_mult * t.rune_dmg_mult * t.elev_dmg_mult * Tower.mutator_dmg_mult * mag_mult
	var eff_range := (float(target_def["range"]) + 0.65 * float(t.overcharge_rank)) * t.rune_range_mult * t.elev_range_mult * Tower.mutator_range_mult
	return {"damage": eff_dmg, "range": eff_range}


func _refresh_inspector_and_command_card() -> void:
	var ui_mode := _get_ui_mode()
	var desktop_p := (ui_mode == "desktop") and _is_portrait_mode()
	var eff_mode := "mobile_portrait" if desktop_p else ui_mode
	var lvl_id := int(_game.level_def.get("id", 1)) if is_instance_valid(_game) and ("level_def" in _game) else 1
	var unl_all := bool(_profile_state_cache.get("unlock_all", false))
	var sig := ""
	if is_instance_valid(_selected_tower):
		sig = "%s|%d|%d|%d|%d|%s|%d|%d|%d|%d|%d|%d" % [
			eff_mode, lvl_id, int(unl_all), _gold_cache, _selected_tower.get_instance_id(), _selected_tower.tower_id,
			_selected_tower.overcharge_rank, _selected_tower.target_mode,
			_selected_tower.kills, int(round(_selected_tower.buff_dmg_mult * 100.0)),
			int(round(_selected_tower.buff_speed_mult * 100.0)), int(_selected_tower.total_damage)
		]
	else:
		sig = "%s|%d|%d|%d|none|%s|%d" % [eff_mode, lvl_id, int(unl_all), _gold_cache, _active_build_id, int(_wave_intel_cache.get("wave_num", 0))]
	if sig == _last_cmd_sig:
		return
	_last_cmd_sig = sig

	var is_mp := (eff_mode == "mobile_portrait")
	var is_ml := (eff_mode == "mobile_landscape")
	var used_slots := 0
	if is_instance_valid(_selected_tower):
		var t := _selected_tower
		var def := TowerData.get_def(t.tower_id)
		var rank_str := "" if t.overcharge_rank == 0 else ("  [Meister-Rang %d]" % t.overcharge_rank)
		_lbl_sel_title.text = "%s (Stufe %d)%s" % [def["name"], int(def["tier"]), rank_str]
		_lbl_sel_title.add_theme_color_override("font_color", def["accent"])
		_lbl_sel_title.add_theme_font_size_override("font_size", 15 if (is_mp or is_ml) else 17)

		var chain := TowerData.get_parent_chain(t.tower_id)
		var chain_names: PackedStringArray = []
		for cid in chain:
			chain_names.append(TowerData.get_def(cid)["name"])
		var buff_txt := "  |  [AURA-BUFF AKTIV!]" if t.is_buffed() else ""
		if t.elevation_tier > 0:
			buff_txt += "  |  [HOEHE E%d: +%d%% DMG, +%d%% RW]" % [t.elevation_tier, t.elevation_tier * 10, t.elevation_tier * 12]
		if t.rune_type == "power":
			buff_txt += "  |  [MACHT-RUNE +35% DMG]"
		elif t.rune_type == "haste":
			buff_txt += "  |  [EILE-RUNE +30% TEMPO]"
		elif t.rune_type == "range":
			buff_txt += "  |  [WEITSICHT-RUNE +25% RW]"
		_lbl_sel_breadcrumb.text = "Pfad: " + "  >  ".join(chain_names) + buff_txt

		_lbl_sel_stats.text = "Schaden: %.0f  |  Tempo: %.2f/s  |  Reichw.: %.1fm  |  Ziel: %s  |  Kills: %d" % [
			t.get_damage(), t.get_attack_rate(), t.get_range(), def["target_class_label"], t.kills
		]
		_lbl_sel_special.text = "SPEZIALFAEHIGKEIT: %s\nAUSBAU: %s" % [def["ability_tag"], def["upgrade_preview"]]

		_btn_target_mode.visible = true
		_btn_target_mode.text = "Ziel: %s" % TowerData.TARGET_MODE_LABELS[t.target_mode]
		_btn_sell.visible = true
		_btn_sell.text = "Verkaufen (+%dg)" % t.get_sell_value()

		var evolves: Array = def["evolves_to"]
		if evolves.size() == 1:
			_cmd_title.text = "KLARER AUSBAU (1 PFAD)"
			_cmd_hint.text = "[Q] ausbauen"
			var target_id: String = evolves[0]
			var tdef := TowerData.get_def(target_id)
			var eff := _calc_effective_preview(t, tdef)
			var cost := int(tdef["cost"])
			var b := _cmd_buttons[0]
			b.visible = true
			b.text = "[Q] Ausbau -> %s (%dg)\nDmg %.0f -> %.0f | Rw %.1f -> %.1f\nNEU: %s" % [
				tdef["name"], cost, t.get_damage(), float(eff["damage"]), t.get_range(), float(eff["range"]), tdef["ability_tag"]
			]
			b.disabled = _gold_cache < cost
			_style_button(b, tdef["accent"], not b.disabled)
			_cmd_actions[0] = func(): evolve_requested.emit(target_id)
			used_slots = 1
		elif evolves.size() > 1:
			_cmd_title.text = "SPEZIALISIERUNG (%d ALTERNATIVEN)" % evolves.size()
			_cmd_hint.text = "[Q] oder [W] waehlen"
			var keys := ["Q", "W", "E", "R"]
			var cnt := mini(evolves.size(), 2)
			for i in range(cnt):
				var target_id: String = evolves[i]
				var tdef := TowerData.get_def(target_id)
				var eff := _calc_effective_preview(t, tdef)
				var cost := int(tdef["cost"])
				var b := _cmd_buttons[i]
				b.visible = true
				b.text = "[%s] %s (%dg)\nDmg %.0f -> %.0f | Rw %.1f -> %.1f\n%s" % [
					keys[i], tdef["name"], cost, t.get_damage(), float(eff["damage"]), t.get_range(), float(eff["range"]), tdef["ability_tag"]
				]
				b.disabled = _gold_cache < cost
				_style_button(b, tdef["accent"])
				_cmd_actions[i] = func(): evolve_requested.emit(target_id)
			used_slots = cnt
		elif t.can_overcharge():
			_cmd_title.text = "MEISTER-UEBERLADUNG"
			_cmd_hint.text = "Stufe 3 Endausbau"
			var oc_cost := t.get_next_overcharge_cost()
			var b := _cmd_buttons[0]
			b.visible = true
			b.text = "[Q] Meister-Rang %d (%dg)\n+22%% Schaden | +10%% Tempo | +0.6m" % [t.overcharge_rank + 1, oc_cost]
			b.disabled = _gold_cache < oc_cost
			_style_button(b, Color(1.0, 0.82, 0.24))
			_cmd_actions[0] = func(): overcharge_requested.emit()
			used_slots = 1
		else:
			_cmd_title.text = "MEISTERWERK VOLLENDET"
			_cmd_hint.text = "Maximaler Rang"
			var b := _cmd_buttons[0]
			b.visible = true
			b.disabled = true
			b.text = "Meister-Rang III aktiv!\nGesamtschaden: %.0f" % t.total_damage
			_style_button(b, Color(0.95, 0.78, 0.30))
			_cmd_actions[0] = Callable()
			used_slots = 1
	else:
		_btn_target_mode.visible = false
		_btn_sell.visible = false
		if _active_build_id != "":
			var bdef := TowerData.get_def(_active_build_id)
			_lbl_sel_title.text = "BAUMODUS: %s (%dg)" % [bdef["name"], int(bdef["direct_cost"])]
			_lbl_sel_title.add_theme_color_override("font_color", bdef["accent"])
			_lbl_sel_title.add_theme_font_size_override("font_size", 14 if (is_mp or is_ml) else 17)
			if is_mp or is_ml:
				_lbl_sel_breadcrumb.text = "Tippe auf gruenes Feld zum Bauen (erneut tippen = Abbruch)"
			else:
				_lbl_sel_breadcrumb.text = "Linksklick auf gruenes Feld zum Bauen | Rechtsklick = Abbruch"
			_lbl_sel_stats.text = "Schaden: %.0f  |  Tempo: %.2f/s  |  Reichw.: %.1fm  |  %s" % [
				float(bdef["damage"]), float(bdef["attack_rate"]), float(bdef["range"]), bdef["target_class_label"]
			]
			_lbl_sel_special.text = "SPEZIALFAEHIGKEIT: %s\nAUSBAU: %s" % [bdef["ability_tag"], bdef["upgrade_preview"]]
		else:
			_lbl_sel_title.add_theme_font_size_override("font_size", 17)
			if not _wave_intel_cache.is_empty():
				_lbl_sel_title.text = "WELLE %d/%d: %s" % [
					int(_wave_intel_cache.get("wave_num", 1)), int(_wave_intel_cache.get("total_waves", 1)), _wave_intel_cache.get("title", "")
				]
				_lbl_sel_title.add_theme_color_override("font_color", Color(1.0, 0.45, 0.30) if bool(_wave_intel_cache.get("has_boss", false)) else Color(0.96, 0.84, 0.42))
				_lbl_sel_breadcrumb.text = "Gegner-Daten & Stats ([I] fuer grosses Wellen-Banner | [B] Exp. Bank | [Tab] 1x/2x/3x)"
				var u_lines := PackedStringArray()
				for u in _wave_intel_cache.get("units", []):
					u_lines.append("%dx %s [%s]: LP %d | Ruest %.1f | Tempo %.1f | %dg" % [
						int(u["count"]), u["name"], u["class_tag"], int(u["hp"]), float(u["armor"]), float(u["speed"]), int(u["bounty"])
					])
				var summary := "\n".join(u_lines)
				_lbl_sel_stats.text = "Typen: %d | Klick auf Turm zeigt Spezialfaehigkeit & Ausbau" % (_wave_intel_cache.get("units", []) as Array).size()
				_lbl_sel_special.text = summary
			else:
				_lbl_sel_title.text = "BAU- & KOMMANDOBEFEHLE"
				_lbl_sel_title.add_theme_color_override("font_color", Color(0.96, 0.84, 0.42))
				_lbl_sel_breadcrumb.text = "Waehle [1-5] zum Bauen oder klicke einen Turm zum Ausbau. [B] Bank | [T] Stammbaum | [F] Ganze Karte"
				_lbl_sel_stats.text = "Tipp: [2] Greifen-Flak kontert FLUG; [4] Arkan kontert MECH & AETHER!"
				_lbl_sel_special.text = "Bank-Tipp: Beliebiges Gold fuer 1-6 Wellen mit exponentiellem Zins anlegen!"

		_cmd_title.text = "TURMBAU" if is_ml else "TURMBAU (6 KLARE PFADE)"
		_cmd_hint.text = "[1-6] waehlen, Klick = Bauen"
		var mp_tags := {
			"scout": "Allrounder -> Wachturm",
			"cannon": "Splash (+35% Mech)",
			"skyguard": "Luftabwehr -> Flak",
			"arcane": "[DETEKTOR] Magie",
			"frost_obelisk": "Frost-AoE & Sproede",
			"sanctum": "[DETEKTOR] Aura & Gold",
		}
		for i in range(mini(TowerData.BASE_BUILD_ORDER.size(), _cmd_buttons.size())):
			var tid := TowerData.BASE_BUILD_ORDER[i]
			var tdef := TowerData.get_def(tid)
			var cost := int(_game.get_build_cost(tid)) if is_instance_valid(_game) and _game.has_method("get_build_cost") else int(tdef["direct_cost"])
			var t_unlocked: bool = _game.is_tower_unlocked_for_level(tid) if is_instance_valid(_game) and _game.has_method("is_tower_unlocked_for_level") else true
			var b := _cmd_buttons[i]
			b.visible = true
			if not t_unlocked:
				var req_lvl := TowerData.get_unlock_level(tid)
				if is_ml:
					b.text = "%s\nAb Level %d" % [tdef["name"], req_lvl]
				elif is_mp:
					b.text = "%s\nAb Level %d" % [tdef["name"], req_lvl]
				else:
					b.text = "[%s] %s\nGesperrt (ab Level %d)" % [tdef["hotkey"], tdef["name"], req_lvl]
				b.disabled = true
				_style_button(b, Color(0.36, 0.40, 0.46), false)
			else:
				if is_ml:
					b.text = "%s\n%dg" % [tdef["name"], cost]
				elif is_mp:
					b.text = "%s (%dg)\n%s" % [tdef["name"], cost, mp_tags.get(tid, tdef["short_tag"])]
				else:
					b.text = "[%s] %s (%dg)\n%s" % [tdef["hotkey"], tdef["name"], cost, tdef["short_tag"]]
				b.disabled = _gold_cache < cost
				_style_button(b, tdef["accent"], _active_build_id == tid)
			_cmd_actions[i] = func(): build_requested.emit(tid)
		used_slots = mini(TowerData.BASE_BUILD_ORDER.size(), _cmd_buttons.size())

	for j in range(used_slots, _cmd_buttons.size()):
		_cmd_buttons[j].visible = false
		_cmd_buttons[j].disabled = false
		_cmd_actions[j] = Callable()

	# Responsive Deck & Inspector Visibility per Screen Mode
	var has_sel := is_instance_valid(_selected_tower)
	var has_build := (not has_sel) and (_active_build_id != "")
	if is_mp:
		if _bottom_box:
			_bottom_box.vertical = true
		if _insp_panel:
			_insp_panel.visible = has_sel or has_build
			_insp_panel.custom_minimum_size = Vector2(0, 104) if has_sel else Vector2(0, 48)
		if _lbl_sel_breadcrumb:
			_lbl_sel_breadcrumb.visible = has_build
		if _lbl_sel_stats:
			_lbl_sel_stats.visible = has_sel
		if _lbl_sel_special:
			_lbl_sel_special.visible = has_sel
		if _cmd_grid:
			_cmd_grid.columns = 1 if (has_sel and used_slots <= 1) else 2
		if _cmd_panel:
			_cmd_panel.custom_minimum_size = Vector2(0, 102) if has_sel else Vector2(0, 184)
		if _cmd_hint:
			_cmd_hint.visible = false
		for b in _cmd_buttons:
			b.custom_minimum_size = Vector2(0, 50)
			b.add_theme_font_size_override("font_size", 12)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	elif is_ml:
		if _bottom_box:
			_bottom_box.vertical = not has_sel
		if _insp_panel:
			_insp_panel.visible = has_sel or has_build
			_insp_panel.custom_minimum_size = Vector2(400, 104) if has_sel else Vector2(0, 38)
		if _lbl_sel_breadcrumb:
			_lbl_sel_breadcrumb.visible = has_build
		if _lbl_sel_stats:
			_lbl_sel_stats.visible = has_sel
		if _lbl_sel_special:
			_lbl_sel_special.visible = has_sel
		if _cmd_grid:
			_cmd_grid.columns = (1 if used_slots <= 1 else 2) if has_sel else 6
		if _cmd_panel:
			_cmd_panel.custom_minimum_size = Vector2(430, 104) if has_sel else Vector2(0, 74)
		if _cmd_hint:
			_cmd_hint.visible = false
		for b in _cmd_buttons:
			b.custom_minimum_size = Vector2(0, 54 if has_sel else 50)
			b.add_theme_font_size_override("font_size", 13 if has_sel else 12)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT if has_sel else HORIZONTAL_ALIGNMENT_CENTER
	else:
		if _bottom_box:
			_bottom_box.vertical = false
		if _insp_panel:
			_insp_panel.visible = true
			_insp_panel.custom_minimum_size = Vector2.ZERO
		if _lbl_sel_breadcrumb:
			_lbl_sel_breadcrumb.visible = true
		if _lbl_sel_stats:
			_lbl_sel_stats.visible = true
		if _lbl_sel_special:
			_lbl_sel_special.visible = true
		if _cmd_grid:
			_cmd_grid.columns = 2
		if _cmd_panel:
			_cmd_panel.custom_minimum_size = Vector2(540, 208)
		if _cmd_hint:
			_cmd_hint.visible = true
		for b in _cmd_buttons:
			b.custom_minimum_size = Vector2.ZERO
			b.add_theme_font_size_override("font_size", 12)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT


func _draw_world_overlay() -> void:
	if not is_instance_valid(_cam):
		return
	var cam3d := _cam.get_camera()
	if not is_instance_valid(cam3d):
		return

	var font := ThemeDB.fallback_font
	var mobile := _is_mobile_mode()
	if is_instance_valid(_enemies_node):
		for c in _enemies_node.get_children():
			if c is Enemy:
				var e := c as Enemy
				if e.is_dead:
					continue
				var head := e.get_head_world()
				if cam3d.is_position_behind(head):
					continue
				var sp := cam3d.unproject_position(head)
				var w := (72.0 if e.is_boss else 48.0) if mobile else (64.0 if e.is_boss else 42.0)
				var h := (8.0 if e.is_boss else 6.0) if mobile else (7.0 if e.is_boss else 5.0)
				var bar_alpha := 0.42 if e.is_currently_stealthed() else 0.92
				var rect_bg := Rect2(sp.x - w * 0.5 - 1.0, sp.y - h - 1.0, w + 2.0, h + 2.0)
				var border_col := Color(0.95, 0.78, 0.26, bar_alpha) if e.is_boss else Color(0.14, 0.16, 0.20, bar_alpha)
				_overlay_canvas.draw_rect(Rect2(rect_bg.position - Vector2(1.0, 1.0), rect_bg.size + Vector2(2.0, 2.0)), border_col, false, 1.0)
				_overlay_canvas.draw_rect(rect_bg, Color(0.05, 0.06, 0.08, 0.88 * bar_alpha))
				var ratio := clampf(e.hp / maxf(1.0, e.max_hp), 0.0, 1.0)
				var fill_col := Color(0.22, 0.88, 0.30, bar_alpha) if ratio > 0.5 else (Color(0.95, 0.78, 0.16, bar_alpha) if ratio > 0.25 else Color(0.96, 0.24, 0.20, bar_alpha))
				if e.is_boss:
					fill_col = Color(0.32, 0.88, 1.0, bar_alpha) if e.is_flying else Color(0.96, 0.28, 0.18, bar_alpha)
				_overlay_canvas.draw_rect(Rect2(sp.x - w * 0.5, sp.y - h, w * ratio, h), fill_col)

				var bar_top := h
				if e.max_shield > 0.0 and e.shield_hp > 0.5:
					var sh_h := 4.0 if mobile else 3.0
					var sh_y := sp.y - h - sh_h - 2.0
					var sh_ratio := clampf(e.shield_hp / maxf(1.0, e.max_shield), 0.0, 1.0)
					_overlay_canvas.draw_rect(Rect2(sp.x - w * 0.5 - 1.0, sh_y - 1.0, w + 2.0, sh_h + 2.0), Color(0.05, 0.08, 0.14, 0.85))
					_overlay_canvas.draw_rect(Rect2(sp.x - w * 0.5, sh_y, w * sh_ratio, sh_h), Color(0.32, 0.88, 1.0, 0.95))
					bar_top = h + sh_h + 3.0

				if e.is_boss:
					var btag := " (TARN)" if e.is_currently_stealthed() else (" [ENTTARNT!]" if e.is_stealthed else "")
					var bpos := Vector2(sp.x - w * 0.5, sp.y - bar_top - 4.0)
					_overlay_canvas.draw_string(font, bpos + Vector2(1.0, 1.0), e.display_name + btag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12 if mobile else 11, Color(0.0, 0.0, 0.0, 0.85 * bar_alpha))
					_overlay_canvas.draw_string(font, bpos, e.display_name + btag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12 if mobile else 11, Color(1.0, 0.85, 0.35, bar_alpha))
				elif e.is_stealthed:
					var st_txt := "UNSICHTBAR" if e.is_currently_stealthed() else "ENTTARNT!"
					var st_col := Color(0.62, 0.78, 1.0, 0.72) if e.is_currently_stealthed() else Color(1.0, 0.88, 0.28)
					var st_pos := Vector2(sp.x - w * 0.5, sp.y - bar_top - 3.0)
					_overlay_canvas.draw_string(font, st_pos + Vector2(1.0, 1.0), st_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10 if mobile else 9, Color(0.0, 0.0, 0.0, 0.80))
					_overlay_canvas.draw_string(font, st_pos, st_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10 if mobile else 9, st_col)
				elif e.is_flying or e.is_mechanical or e.is_ethereal or e.heal_radius > 0.0 or e.max_shield > 0.0 or e.summon_count > 0 or e.drops_count > 0:
					var tag_col := Color(0.45, 0.92, 1.0) if (e.is_flying or e.max_shield > 0.0) else (Color(1.0, 0.65, 0.24) if (e.is_mechanical or e.drops_count > 0) else (Color(0.84, 0.56, 1.0) if (e.is_ethereal or e.summon_count > 0) else Color(0.35, 1.0, 0.50)))
					var tpos := Vector2(sp.x - w * 0.5, sp.y - bar_top - 3.0)
					_overlay_canvas.draw_string(font, tpos + Vector2(1.0, 1.0), e.class_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10 if mobile else 9, Color(0.0, 0.0, 0.0, 0.80))
					_overlay_canvas.draw_string(font, tpos, e.class_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10 if mobile else 9, tag_col)

	if is_instance_valid(_map) and _map.paths.size() >= 2:
		var p_positions := _map.get_portal_world_positions()
		for pi in range(p_positions.size()):
			var wp := p_positions[pi] + Vector3(0.0, 4.4, 0.0)
			if cam3d.is_position_behind(wp):
				continue
			var sp := cam3d.unproject_position(wp)
			var is_act := _map.active_portals.has(pi)
			var badge_txt := ("TOR %d [AKTIV]" % (pi + 1)) if is_act else ("Tor %d (ruhig)" % (pi + 1))
			var bcol := Color(1.0, 0.74, 0.28, 0.96) if is_act else Color(0.66, 0.72, 0.80, 0.72)
			var bfsize := 12 if mobile else 11
			_overlay_canvas.draw_string(font, sp + Vector2(-34, 1), badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, bfsize, Color(0, 0, 0, 0.85))
			_overlay_canvas.draw_string(font, sp + Vector2(-35, 0), badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, bfsize, bcol)

	for ft in _float_texts:
		if cam3d.is_position_behind(ft.world_pos):
			continue
		var sp := cam3d.unproject_position(ft.world_pos)
		var alpha := clampf(ft.timer / ft.max_timer, 0.0, 1.0)
		var col := Color(ft.color.r, ft.color.g, ft.color.b, alpha)
		var fsize := (16 if mobile else 15) if ft.big else (13 if mobile else 12)
		_overlay_canvas.draw_string(font, sp + Vector2(-24, 1), ft.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0, 0, 0, alpha * 0.85))
		_overlay_canvas.draw_string(font, sp + Vector2(-25, 0), ft.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)


func _draw_minimap() -> void:
	if not is_instance_valid(_map):
		return
	var sz := _minimap.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	var gw := maxi(1, _map.grid_w)
	var gh := maxi(1, _map.grid_h)
	var cw := sz.x / float(gw)
	var ch := sz.y / float(gh)

	var b_grass: Color = _map._biome.get("grass", Color(0.95, 1.0, 0.92))
	var b_water: Color = _map._biome.get("water_shallow", Color(0.12, 0.44, 0.68))
	var grass_col := Color(0.18 * b_grass.r, 0.38 * b_grass.g, 0.16 * b_grass.b)
	var river_col := Color(b_water.r, b_water.g, b_water.b)

	for z in range(gh):
		for x in range(gw):
			var gp := Vector2i(x, z)
			var t := _map.get_tile_type(gp)
			var elev := _map.get_tile_elevation(gp)
			var col := grass_col
			match t:
				MapBuilder.TileType.ROAD:
					col = Color(0.48, 0.41, 0.31)
				MapBuilder.TileType.RIVER:
					col = river_col
				MapBuilder.TileType.BRIDGE:
					col = Color(0.56, 0.38, 0.20)
				MapBuilder.TileType.SPAWN:
					col = Color(0.24, 0.92, 0.34)
				MapBuilder.TileType.CITADEL:
					col = Color(0.24, 0.56, 0.96)
				MapBuilder.TileType.SCENIC:
					col = grass_col.darkened(0.32)
			if elev > 0 and t != MapBuilder.TileType.SPAWN and t != MapBuilder.TileType.CITADEL:
				col = col.lightened(0.11 * float(elev))
			_minimap.draw_rect(Rect2(x * cw, z * ch, cw + 0.5, ch + 0.5), col)

	if not _map.announced_dynamic_tiles.is_empty():
		var pulse := 0.45 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.008)
		var warn_col := Color(1.0, 0.28, 0.16, pulse)
		for dt in _map.announced_dynamic_tiles.keys():
			_minimap.draw_rect(Rect2(float(dt.x) * cw, float(dt.y) * ch, cw + 0.5, ch + 0.5), warn_col)

	for rpos in _map.rune_tiles.keys():
		var rtype: String = _map.rune_tiles[rpos]
		var rcol := Color(1.0, 0.38, 0.20) if rtype == "power" else (Color(0.24, 0.90, 1.0) if rtype == "haste" else Color(0.35, 1.0, 0.50))
		var rx := (float(rpos.x) + 0.5) * cw
		var ry := (float(rpos.y) + 0.5) * ch
		_minimap.draw_circle(Vector2(rx, ry), maxf(2.4, minf(cw, ch) * 0.42), rcol)

	if is_instance_valid(_towers_node):
		for c in _towers_node.get_children():
			if c is Tower:
				var t := c as Tower
				var def := TowerData.get_def(t.tower_id)
				var px := (float(t.grid_pos.x) + 0.5) * cw
				var py := (float(t.grid_pos.y) + 0.5) * ch
				_minimap.draw_rect(Rect2(px - 3.0, py - 3.0, 6.0, 6.0), def["accent"])

	if is_instance_valid(_enemies_node):
		for c in _enemies_node.get_children():
			if c is Enemy:
				var e := c as Enemy
				if e.is_dead:
					continue
				var px := (e.global_position.x / (float(gw) * MapBuilder.TILE_SIZE)) * sz.x
				var py := (e.global_position.z / (float(gh) * MapBuilder.TILE_SIZE)) * sz.y
				var ecol := Color(0.35, 0.92, 1.0) if e.is_flying else (Color(1.0, 0.62, 0.22) if e.is_mechanical else Color(1.0, 0.22, 0.18))
				_minimap.draw_circle(Vector2(px, py), 3.2 if e.is_boss else 2.1, ecol)

	if is_instance_valid(_cam):
		var vr := _cam.get_view_rect_world()
		var map_w := float(gw) * MapBuilder.TILE_SIZE
		var map_h := float(gh) * MapBuilder.TILE_SIZE
		var rx := (vr.position.x / map_w) * sz.x
		var ry := (vr.position.y / map_h) * sz.y
		var rw := (vr.size.x / map_w) * sz.x
		var rh := (vr.size.y / map_h) * sz.y
		_minimap.draw_rect(Rect2(rx, ry, rw, rh), Color(1.0, 0.92, 0.45, 0.9), false, 1.5)


func _on_minimap_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var sz := _minimap.size
			var nx := clampf(mb.position.x / maxf(1.0, sz.x), 0.0, 1.0)
			var nz := clampf(mb.position.y / maxf(1.0, sz.y), 0.0, 1.0)
			var world := Vector3(nx * float(_map.grid_w) * MapBuilder.TILE_SIZE, 0.0, nz * float(_map.grid_h) * MapBuilder.TILE_SIZE)
			minimap_clicked.emit(world)
