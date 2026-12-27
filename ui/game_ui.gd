extends CanvasLayer
## Every screen in Lumen Roll is built right here in code: the title screen,
## HUD, minimap, dialogue box, pause menu, journal, how-to-play card, ending,
## toasts, banners, screen flashes and fade. No external UI art is required.

const Palette = preload("res://scripts/palette.gd")
const Emblem = preload("res://ui/emblem.gd")
const MiniMap = preload("res://ui/minimap.gd")

signal start_new_game
signal continue_game
signal quit_game
signal resume_game
signal save_game
signal return_to_title
signal dialogue_advance
signal keep_exploring
signal journal_closed
signal ui_sound(sound_name: String)

var game
var _root: Control
var _heading_font: Font
var _body_font: Font
var _theme: Theme
var _has_save := false
var _howto_from := "title"
var _layout_queued := false
var _spark_color := Color.WHITE
var _bottom_hud_suppressed := false

# HUD.
var _hud: Control
var _vitals_panel: PanelContainer
var _level_label: Label
var _hp_text: Label
var _hp_bar: ProgressBar
var _spark_text: Label
var _spark_bar: ProgressBar
var _spark_fill: StyleBoxFlat
var _xp_text: Label
var _xp_bar: ProgressBar
var _ability_label: Label
var _quest_panel: PanelContainer
var _quest_title: Label
var _quest_objective: Label
var _quest_hint: Label
var _resource_panel: PanelContainer
var _stardust_label: Label
var _notifications: VBoxContainer
var _banner: VBoxContainer
var _banner_title: Label
var _banner_subtitle: Label
var _banner_tween: Tween
var _controls_panel: PanelContainer
var _minimap_panel: PanelContainer
var _minimap: Control
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _boss_panel: PanelContainer
var _boss_name: Label
var _boss_phase: Label
var _boss_bar: ProgressBar
var _boss_hp_text: Label

# Title.
var _title_root: Control
var _title_content: VBoxContainer
var _title_footer: Label
var _continue_button: Button
var _start_button: Button
var _howto_title_button: Button
var _quit_title_button: Button

# Dialogue.
var _dialogue_root: Control
var _dialogue_panel: PanelContainer
var _dialogue_speaker: Label
var _dialogue_text: Label
var _dialogue_hint: Label
var _dialogue_line_info: Label

# Modals.
var _pause_root: Control
var _resume_button: Button
var _save_button: Button
var _howto_pause_button: Button
var _pause_title_button: Button
var _pause_quit_button: Button

var _howto_root: Control
var _howto_vbox: VBoxContainer
var _howto_close_button: Button

var _journal_root: Control
var _journal_vbox: VBoxContainer
var _journal_close_button: Button

var _confirm_root: Control
var _confirm_fresh_button: Button
var _confirm_back_button: Button

var _ending_root: Control
var _ending_title: Label
var _ending_body: Label
var _ending_stats: Label
var _ending_keep_button: Button
var _ending_title_button: Button

# Feedback / overlays.
var _damage_flash: ColorRect
var _damage_tween: Tween
var _fade_rect: ColorRect
var _fade_tween: Tween


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_fonts()
	_theme = Theme.new()
	_theme.default_font = _body_font
	_theme.default_font_size = 20
	_root = Control.new()
	_root.name = "LumenUI"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _theme
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.resized.connect(_queue_layout)
	_build_hud()
	_build_title()
	_build_dialogue()
	_build_feedback()
	_build_pause()
	_build_howto()
	_build_journal()
	_build_confirm()
	_build_ending()
	_build_top_overlays()
	_queue_layout()


func _make_fonts() -> void:
	var heading := SystemFont.new()
	heading.font_names = PackedStringArray(["Arial Rounded MT Bold", "Trebuchet MS", "Segoe UI", "Arial"])
	heading.font_weight = 800
	heading.allow_system_fallback = true
	_heading_font = heading
	var body := SystemFont.new()
	body.font_names = PackedStringArray(["Segoe UI", "Trebuchet MS", "Arial"])
	body.font_weight = 500
	body.allow_system_fallback = true
	_body_font = body


# ---------------------------------------------------------------------------
# Reusable style helpers
# ---------------------------------------------------------------------------

func _style(bg: Color, border: Color = Palette.LAVENDER, border_alpha: float = 0.35, radius: int = 22, border_width: int = 2, shadow: bool = true, pad_h: int = 18, pad_v: int = 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = Palette.alpha(border, border_alpha)
	style.border_width_left = border_width
	style.border_width_right = border_width
	style.border_width_top = border_width
	style.border_width_bottom = border_width
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	style.content_margin_left = pad_h
	style.content_margin_right = pad_h
	style.content_margin_top = pad_v
	style.content_margin_bottom = pad_v
	if shadow:
		style.shadow_color = Color(0.02, 0.01, 0.06, 0.34)
		style.shadow_size = 10
		style.shadow_offset = Vector2(0, 5)
	return style


func _bar_style(color: Color, radius: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	return style


func _label(text: String, size: int = 20, color: Color = Palette.CREAM, heading: bool = false, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _heading_font if heading else _body_font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = align as HorizontalAlignment
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(text: String, primary: bool = false, width: float = 360.0, height: float = 56.0) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, height)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _heading_font)
	button.add_theme_font_size_override("font_size", 21)
	_style_button(button, primary)
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			ui_sound.emit("ui_hover")
	)
	button.focus_entered.connect(func() -> void:
		ui_sound.emit("ui_hover")
	)
	button.pressed.connect(func() -> void:
		ui_sound.emit("ui_click")
	)
	return button


func _style_button(button: Button, primary: bool) -> void:
	var normal_color: Color
	var hover_color: Color
	var pressed_color: Color
	var text_color: Color
	var border_color: Color
	if primary:
		normal_color = Palette.GOLD
		hover_color = Color("#ffe48c")
		pressed_color = Color("#e6b34f")
		text_color = Palette.DEEP
		border_color = Color("#fff3c7")
	else:
		normal_color = Color(0.13, 0.09, 0.24, 0.88)
		hover_color = Color(0.24, 0.17, 0.39, 0.97)
		pressed_color = Color(0.11, 0.075, 0.21, 0.98)
		text_color = Palette.CREAM
		border_color = Palette.LAVENDER
	button.add_theme_stylebox_override("normal", _style(normal_color, border_color, 0.36 if not primary else 0.85, 18, 2, true, 18, 10))
	button.add_theme_stylebox_override("hover", _style(hover_color, Palette.CREAM, 0.8, 18, 2, true, 18, 10))
	button.add_theme_stylebox_override("pressed", _style(pressed_color, Palette.CREAM, 0.8, 18, 2, false, 18, 10))
	button.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), Palette.CYAN, 0.95, 18, 3, false, 18, 10))
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)
	button.add_theme_color_override("font_focus_color", text_color)
	button.add_theme_color_override("font_disabled_color", Palette.DIM)


func _modal(modal_name: String, dim_alpha: float = 0.7, panel_width: float = 560.0) -> Dictionary:
	var overlay := Control.new()
	overlay.name = modal_name
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Palette.alpha(Palette.INK, dim_alpha)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = panel_width
	panel.add_theme_stylebox_override("panel", _style(Palette.alpha(Palette.INK, 0.97), Palette.LAVENDER, 0.38, 28, 2, true, 30, 26))
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)
	return {"root": overlay, "panel": panel, "vbox": vbox}


func _clear_container(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _add_spacer(parent: Node, height: float = 8.0) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, height)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(spacer)


func _eyebrow(text: String) -> Label:
	return _label(text, 14, Palette.CYAN, true)


# ---------------------------------------------------------------------------
# HUD
# ---------------------------------------------------------------------------

func _build_hud() -> void:
	_hud = Control.new()
	_hud.name = "HUD"
	_hud.visible = false
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# --- Top-left: Pip's vitals ---
	_vitals_panel = PanelContainer.new()
	_vitals_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vitals_panel.add_theme_stylebox_override("panel", _style(Palette.alpha(Palette.INK, 0.88), Palette.LAVENDER, 0.4, 24, 2, true, 18, 14))
	_vitals_panel.custom_minimum_size = Vector2(344, 0)
	_hud.add_child(_vitals_panel)
	var vitals_vbox := VBoxContainer.new()
	vitals_vbox.add_theme_constant_override("separation", 6)
	vitals_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vitals_panel.add_child(vitals_vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_vbox.add_child(top_row)
	top_row.add_child(_label("Pip", 29, Palette.GOLD_SOFT, true))
	top_row.add_child(_label("·", 22, Palette.DIM, true))
	top_row.add_child(_label("Little Lantern Orb", 16, Palette.LILAC))
	var hspacer := Control.new()
	hspacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hspacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(hspacer)
	var level_badge := PanelContainer.new()
	level_badge.add_theme_stylebox_override("panel", _style(Palette.GOLD, Palette.GOLD_SOFT, 0.9, 13, 1, false, 11, 3))
	level_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(level_badge)
	_level_label = _label("LV 1", 15, Palette.DEEP, true)
	level_badge.add_child(_level_label)

	var hp_row := HBoxContainer.new()
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_vbox.add_child(hp_row)
	hp_row.add_child(_label("HEARTLIGHT", 12, Palette.ROSE, true))
	var hp_spacer := Control.new()
	hp_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_child(hp_spacer)
	_hp_text = _label("100 / 100", 15, Palette.CREAM, true)
	hp_row.add_child(_hp_text)
	_hp_bar = ProgressBar.new()
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(0, 18)
	_hp_bar.max_value = 100.0
	_hp_bar.value = 100.0
	_hp_bar.add_theme_stylebox_override("background", _bar_style(Color(0.10, 0.07, 0.19, 0.94), 9))
	_hp_bar.add_theme_stylebox_override("fill", _bar_style(Palette.CORAL, 9))
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_vbox.add_child(_hp_bar)

	var spark_row := HBoxContainer.new()
	spark_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_vbox.add_child(spark_row)
	spark_row.add_child(_label("SPARK", 12, Palette.CYAN, true))
	var spark_spacer := Control.new()
	spark_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spark_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spark_row.add_child(spark_spacer)
	_spark_text = _label("0%", 15, Palette.CREAM, true)
	spark_row.add_child(_spark_text)
	_spark_bar = ProgressBar.new()
	_spark_bar.show_percentage = false
	_spark_bar.custom_minimum_size = Vector2(0, 12)
	_spark_bar.max_value = 100.0
	_spark_bar.value = 0.0
	_spark_bar.add_theme_stylebox_override("background", _bar_style(Color(0.10, 0.07, 0.19, 0.94), 6))
	_spark_fill = _bar_style(Palette.CYAN, 6)
	_spark_bar.add_theme_stylebox_override("fill", _spark_fill)
	_spark_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_vbox.add_child(_spark_bar)

	var xp_row := HBoxContainer.new()
	xp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_vbox.add_child(xp_row)
	_xp_text = _label("XP  0 / 30", 12, Palette.LILAC)
	xp_row.add_child(_xp_text)
	var xp_spacer := Control.new()
	xp_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_row.add_child(xp_spacer)
	_ability_label = _label("STAR BURST · LOCKED", 11, Palette.DIM, true)
	xp_row.add_child(_ability_label)
	_xp_bar = ProgressBar.new()
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size = Vector2(0, 6)
	_xp_bar.max_value = 30.0
	_xp_bar.value = 0.0
	_xp_bar.add_theme_stylebox_override("background", _bar_style(Color(0.10, 0.07, 0.19, 0.94), 3))
	_xp_bar.add_theme_stylebox_override("fill", _bar_style(Palette.LAVENDER, 3))
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_vbox.add_child(_xp_bar)
	_vitals_panel.reset_size()

	# --- Top-centre: current adventure thread ---
	_quest_panel = PanelContainer.new()
	_quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_panel.add_theme_stylebox_override("panel", _style(Palette.alpha(Palette.INK, 0.86), Palette.GOLD, 0.34, 24, 2, true, 22, 13))
	_quest_panel.custom_minimum_size = Vector2(590, 0)
	_hud.add_child(_quest_panel)
	var quest_vbox := VBoxContainer.new()
	quest_vbox.add_theme_constant_override("separation", 4)
	quest_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_panel.add_child(quest_vbox)
	quest_vbox.add_child(_eyebrow("✦  ADVENTURE THREAD"))
	_quest_title = _label("A Fading Light", 25, Palette.GOLD_SOFT, true)
	quest_vbox.add_child(_quest_title)
	_quest_objective = _label("Find Luma beside the old Sunstone in the plaza.", 18, Palette.CREAM)
	_quest_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_objective.custom_minimum_size.x = 540
	quest_vbox.add_child(_quest_objective)
	_quest_hint = _label("Luma wears a warm gold ring. Press E beside her.", 14, Palette.LILAC)
	_quest_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_hint.custom_minimum_size.x = 540
	quest_vbox.add_child(_quest_hint)
	_quest_panel.reset_size()

	# --- Top-right: stardust and journal reminder ---
	_resource_panel = PanelContainer.new()
	_resource_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resource_panel.add_theme_stylebox_override("panel", _style(Palette.alpha(Palette.INK, 0.87), Palette.CYAN, 0.27, 22, 2, true, 18, 11))
	_hud.add_child(_resource_panel)
	var resource_vbox := VBoxContainer.new()
	resource_vbox.add_theme_constant_override("separation", -1)
	resource_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resource_panel.add_child(resource_vbox)
	_stardust_label = _label("✦  0", 29, Palette.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	resource_vbox.add_child(_stardust_label)
	resource_vbox.add_child(_label("STARDUST", 11, Palette.DIM, true, HORIZONTAL_ALIGNMENT_CENTER))
	resource_vbox.add_child(_label("TAB  ·  JOURNAL", 11, Palette.LAVENDER, true, HORIZONTAL_ALIGNMENT_CENTER))
	_resource_panel.reset_size()

	# --- Toast notifications ---
	_notifications = VBoxContainer.new()
	_notifications.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notifications.add_theme_constant_override("separation", 8)
	_notifications.custom_minimum_size = Vector2(336, 0)
	_hud.add_child(_notifications)
	_notifications.reset_size()

	# --- Bottom-left: gentle controls reminder ---
	_controls_panel = PanelContainer.new()
	_controls_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_panel.add_theme_stylebox_override("panel", _style(Palette.alpha(Palette.INK, 0.64), Palette.LAVENDER, 0.2, 18, 1, false, 16, 9))
	_hud.add_child(_controls_panel)
	var controls_vbox := VBoxContainer.new()
	controls_vbox.add_theme_constant_override("separation", 2)
	controls_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_panel.add_child(controls_vbox)
	controls_vbox.add_child(_label("WASD  Move     SPACE  Jump     SHIFT  Roll Tackle     E  Interact", 14, Palette.CREAM))
	controls_vbox.add_child(_label("F  Star Burst     Q / R or Mouse  Look     TAB  Journal     ESC  Pause", 13, Palette.LILAC))
	_controls_panel.reset_size()

	# --- Bottom-right: minimap ---
	_minimap_panel = PanelContainer.new()
	_minimap_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_panel.add_theme_stylebox_override("panel", _style(Palette.alpha(Palette.INK, 0.9), Palette.LAVENDER, 0.36, 24, 2, true, 10, 10))
	_hud.add_child(_minimap_panel)
	_minimap = MiniMap.new()
	_minimap.custom_minimum_size = Vector2(184, 184)
	_minimap_panel.add_child(_minimap)
	_minimap_panel.reset_size()

	# --- Bottom-centre: interaction prompt ---
	_prompt_panel = PanelContainer.new()
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_theme_stylebox_override("panel", _style(Palette.alpha(Palette.INK, 0.93), Palette.GOLD, 0.8, 22, 2, true, 14, 9))
	_hud.add_child(_prompt_panel)
	var prompt_row := HBoxContainer.new()
	prompt_row.add_theme_constant_override("separation", 11)
	prompt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_child(prompt_row)
	var keycap := PanelContainer.new()
	keycap.add_theme_stylebox_override("panel", _style(Palette.GOLD, Palette.CREAM, 0.9, 11, 1, false, 12, 3))
	keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_row.add_child(keycap)
	var key_label := _label("E", 17, Palette.DEEP, true, HORIZONTAL_ALIGNMENT_CENTER)
	keycap.add_child(key_label)
	_prompt_label = _label("Talk to Luma", 20, Palette.CREAM, true)
	prompt_row.add_child(_prompt_label)
	_prompt_panel.visible = false
	_prompt_panel.reset_size()

	# --- Boss bar ---
	_boss_panel = PanelContainer.new()
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.add_theme_stylebox_override("panel", _style(Palette.alpha(Palette.INK, 0.9), Palette.CORAL, 0.58, 24, 2, true, 22, 13))
	_boss_panel.custom_minimum_size = Vector2(600, 0)
	_hud.add_child(_boss_panel)
	var boss_vbox := VBoxContainer.new()
	boss_vbox.add_theme_constant_override("separation", 5)
	boss_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.add_child(boss_vbox)
	var boss_header := HBoxContainer.new()
	boss_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_vbox.add_child(boss_header)
	_boss_name = _label("THE WILTED KING", 19, Palette.GOLD_SOFT, true)
	boss_header.add_child(_boss_name)
	var boss_spacer := Control.new()
	boss_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_header.add_child(boss_spacer)
	_boss_hp_text = _label("170 / 170", 15, Palette.CORAL, true)
	boss_header.add_child(_boss_hp_text)
	_boss_bar = ProgressBar.new()
	_boss_bar.show_percentage = false
	_boss_bar.custom_minimum_size = Vector2(0, 22)
	_boss_bar.max_value = 170.0
	_boss_bar.value = 170.0
	_boss_bar.add_theme_stylebox_override("background", _bar_style(Color(0.10, 0.07, 0.19, 0.96), 11))
	var boss_fill := _bar_style(Color("#ff6388"), 11)
	_boss_bar.add_theme_stylebox_override("fill", boss_fill)
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_vbox.add_child(_boss_bar)
	_boss_phase = _label("Watch the glowing halo — jump over the slam, then Roll Tackle while he recovers!", 14, Palette.LILAC)
	_boss_phase.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_boss_phase.custom_minimum_size.x = 554
	boss_vbox.add_child(_boss_phase)
	_boss_panel.visible = false
	_boss_panel.reset_size()

	# --- Big celebratory banner ---
	_banner = VBoxContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.add_theme_constant_override("separation", 0)
	_banner.visible = false
	_banner.modulate.a = 0.0
	_hud.add_child(_banner)
	_banner.custom_minimum_size = Vector2(900, 0)
	_banner_title = _label("", 58, Palette.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_title.add_theme_color_override("font_outline_color", Palette.alpha(Palette.INK, 0.9))
	_banner_title.add_theme_constant_override("outline_size", 12)
	_banner.add_child(_banner_title)
	_banner_subtitle = _label("", 22, Palette.CREAM, false, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_subtitle.add_theme_color_override("font_outline_color", Palette.alpha(Palette.INK, 0.95))
	_banner_subtitle.add_theme_constant_override("outline_size", 8)
	_banner.add_child(_banner_subtitle)
	_banner.reset_size()


# ---------------------------------------------------------------------------
# Title screen
# ---------------------------------------------------------------------------

func _build_title() -> void:
	_title_root = Control.new()
	_title_root.name = "TitleScreen"
	_title_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_title_root)
	_title_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var gradient := TextureRect.new()
	gradient.name = "StorybookShade"
	gradient.texture = _make_title_gradient()
	gradient.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gradient.stretch_mode = TextureRect.STRETCH_SCALE
	gradient.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(gradient)
	gradient.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var subtle_tint := ColorRect.new()
	subtle_tint.color = Color(0.04, 0.025, 0.11, 0.15)
	subtle_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(subtle_tint)
	subtle_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_title_content = VBoxContainer.new()
	_title_content.name = "TitleContent"
	_title_content.add_theme_constant_override("separation", 9)
	_title_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(_title_content)
	_title_content.custom_minimum_size = Vector2(558, 0)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_content.add_child(header)
	var emblem := Emblem.new()
	emblem.custom_minimum_size = Vector2(132, 132)
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(emblem)
	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", -7)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(title_box)
	title_box.add_child(_eyebrow("A  T I N Y   B A L L   R P G"))
	var logo := _label("LUMEN\nROLL", 82, Palette.GOLD_SOFT, true)
	logo.add_theme_constant_override("line_spacing", -25)
	logo.add_theme_color_override("font_shadow_color", Palette.alpha(Palette.INK, 0.65))
	logo.add_theme_constant_override("shadow_offset_x", 0)
	logo.add_theme_constant_override("shadow_offset_y", 5)
	logo.add_theme_constant_override("shadow_outline_size", 10)
	title_box.add_child(logo)

	var tagline := _label("A fading island. Three lost sigils.\nOne very round hero.", 23, Palette.CREAM)
	tagline.add_theme_constant_override("line_spacing", 2)
	tagline.add_theme_color_override("font_shadow_color", Palette.alpha(Palette.INK, 0.7))
	tagline.add_theme_constant_override("shadow_offset_y", 2)
	tagline.add_theme_constant_override("shadow_outline_size", 6)
	_title_content.add_child(tagline)
	_add_spacer(_title_content, 7.0)

	_continue_button = _button("Continue Adventure", true, 390, 58)
	_continue_button.pressed.connect(func() -> void: continue_game.emit())
	_title_content.add_child(_continue_button)
	_start_button = _button("Begin the Adventure", true, 390, 58)
	_start_button.pressed.connect(_on_title_start_pressed)
	_title_content.add_child(_start_button)
	_howto_title_button = _button("How to Play", false, 390, 50)
	_howto_title_button.pressed.connect(func() -> void: show_howto(true, "title"))
	_title_content.add_child(_howto_title_button)
	_quit_title_button = _button("Quit", false, 390, 48)
	_quit_title_button.pressed.connect(func() -> void: quit_game.emit())
	_title_content.add_child(_quit_title_button)
	_title_content.reset_size()

	_title_footer = _label("A handmade little world  ·  Autosaves as you roll  ·  Made with Godot", 14, Palette.LILAC)
	_title_footer.add_theme_color_override("font_shadow_color", Palette.alpha(Palette.INK, 0.8))
	_title_footer.add_theme_constant_override("shadow_offset_y", 2)
	_title_footer.add_theme_constant_override("shadow_outline_size", 5)
	_title_root.add_child(_title_footer)
	_title_footer.reset_size()


func _make_title_gradient() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.30, 0.50, 0.76])
	gradient.colors = PackedColorArray([
		Color(0.045, 0.03, 0.11, 0.975),
		Color(0.065, 0.042, 0.15, 0.95),
		Color(0.075, 0.043, 0.17, 0.45),
		Color(0.04, 0.025, 0.1, 0.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 1280
	texture.height = 720
	texture.fill = GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(1.0, 0.0)
	return texture


func _on_title_start_pressed() -> void:
	if _has_save:
		_confirm_root.visible = true
		_confirm_fresh_button.call_deferred("grab_focus")
	else:
		start_new_game.emit()


# ---------------------------------------------------------------------------
# Dialogue
# ---------------------------------------------------------------------------

func _build_dialogue() -> void:
	_dialogue_root = Control.new()
	_dialogue_root.name = "DialogueLayer"
	_dialogue_root.visible = false
	_dialogue_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dialogue_root)
	_dialogue_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialogue_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_dialogue_panel.custom_minimum_size = Vector2(920, 0)
	_dialogue_panel.add_theme_stylebox_override("panel", _style(Palette.alpha(Palette.INK, 0.96), Palette.GOLD, 0.85, 26, 2, true, 26, 19))
	_dialogue_root.add_child(_dialogue_panel)
	_dialogue_panel.gui_input.connect(_on_dialogue_gui_input)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_panel.add_child(vbox)
	_dialogue_speaker = _label("✦  LUMA", 17, Palette.GOLD, true)
	vbox.add_child(_dialogue_speaker)
	_dialogue_text = _label("", 24, Palette.CREAM)
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.custom_minimum_size.x = 864
	_dialogue_text.add_theme_constant_override("line_spacing", 4)
	vbox.add_child(_dialogue_text)
	var hint_row := HBoxContainer.new()
	hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hint_row)
	_dialogue_line_info = _label("1 / 1", 13, Palette.DIM)
	hint_row.add_child(_dialogue_line_info)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_row.add_child(spacer)
	_dialogue_hint = _label("E / SPACE  Continue", 14, Palette.LAVENDER, true)
	hint_row.add_child(_dialogue_hint)
	_dialogue_panel.reset_size()


func _on_dialogue_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			dialogue_advance.emit()
			_dialogue_panel.accept_event()


func show_dialogue(speaker: String, text: String, accent: Color, line_number: int, total_lines: int, is_last: bool) -> void:
	_dialogue_root.visible = true
	_bottom_hud_suppressed = true
	_controls_panel.visible = false
	_minimap_panel.visible = false
	_prompt_panel.visible = false
	_dialogue_panel.add_theme_stylebox_override("panel", _style(Palette.alpha(Palette.INK, 0.96), accent, 0.85, 26, 2, true, 26, 19))
	_dialogue_speaker.text = "✦  " + speaker.to_upper()
	_dialogue_speaker.add_theme_color_override("font_color", accent)
	_dialogue_text.text = text
	_dialogue_line_info.text = "%d / %d" % [line_number, total_lines]
	_dialogue_hint.text = "E / SPACE  Finish" if is_last else "E / SPACE  Continue"
	_dialogue_panel.reset_size()
	_queue_layout()


func hide_dialogue() -> void:
	_dialogue_root.visible = false
	_bottom_hud_suppressed = false
	_minimap_panel.visible = true
	_queue_layout()


# ---------------------------------------------------------------------------
# Feedback layer (damage flash is added after the HUD, before modals)
# ---------------------------------------------------------------------------

func _build_feedback() -> void:
	_damage_flash = ColorRect.new()
	_damage_flash.name = "DamageFlash"
	_damage_flash.color = Color(1.0, 0.28, 0.38, 0.0)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_damage_flash)
	_damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# ---------------------------------------------------------------------------
# Pause menu
# ---------------------------------------------------------------------------

func _build_pause() -> void:
	var modal := _modal("PauseMenu", 0.72, 500.0)
	_pause_root = modal["root"]
	var vbox: VBoxContainer = modal["vbox"]
	vbox.add_child(_eyebrow("A  L I T T L E  B R E A T H E R"))
	vbox.add_child(_label("Taking a pause?", 40, Palette.GOLD_SOFT, true))
	var blurb := _label("The island will wait. Your spark is safe.\nEvery big milestone saves on its own, too.", 18, Palette.LILAC)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size.x = 430
	vbox.add_child(blurb)
	_add_spacer(vbox, 5.0)
	_resume_button = _button("Back to Rolling", true, 380, 56)
	_resume_button.pressed.connect(func() -> void: resume_game.emit())
	vbox.add_child(_resume_button)
	_save_button = _button("Save Game", false, 380, 50)
	_save_button.pressed.connect(func() -> void: save_game.emit())
	vbox.add_child(_save_button)
	_howto_pause_button = _button("How to Play", false, 380, 50)
	_howto_pause_button.pressed.connect(func() -> void: show_howto(true, "pause"))
	vbox.add_child(_howto_pause_button)
	_pause_title_button = _button("Return to Title", false, 380, 50)
	_pause_title_button.pressed.connect(func() -> void: return_to_title.emit())
	vbox.add_child(_pause_title_button)
	_pause_quit_button = _button("Quit to Desktop", false, 380, 48)
	_pause_quit_button.pressed.connect(func() -> void: quit_game.emit())
	vbox.add_child(_pause_quit_button)
	var hint := _label("TAB  Journal    ·    ESC  Resume", 13, Palette.DIM, false, HORIZONTAL_ALIGNMENT_CENTER)
	vbox.add_child(hint)


func show_pause(open: bool) -> void:
	_pause_root.visible = open
	if open:
		_howto_root.visible = false
		_journal_root.visible = false
		_confirm_root.visible = false
		_resume_button.call_deferred("grab_focus")


# ---------------------------------------------------------------------------
# How-to-play card
# ---------------------------------------------------------------------------

func _build_howto() -> void:
	var modal := _modal("HowToPlay", 0.76, 960.0)
	_howto_root = modal["root"]
	var vbox: VBoxContainer = modal["vbox"]
	vbox.add_child(_eyebrow("A  T I N Y  F I E L D  G U I D E"))
	vbox.add_child(_label("How to Play", 42, Palette.GOLD_SOFT, true))
	var intro := _label("You are Pip, a little lantern orb. Roll around Auralune, help three keepers, gather the Clover and Prism Sigils, then wake the Sunstone and face the Wilted King.", 19, Palette.CREAM)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size.x = 890
	vbox.add_child(intro)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 26)
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(columns)
	var controls_vbox := VBoxContainer.new()
	controls_vbox.add_theme_constant_override("separation", 6)
	controls_vbox.custom_minimum_size.x = 480
	columns.add_child(controls_vbox)
	controls_vbox.add_child(_eyebrow("YOUR MOVES"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 7)
	controls_vbox.add_child(grid)
	for row in [
		["WASD", "Roll (or left stick)"],
		["SPACE", "Jump (A)"],
		["SHIFT", "Roll Tackle — your attack! (X)"],
		["E", "Talk & interact (Y)"],
		["F", "Star Burst when Spark is full (B)"],
		["MOUSE / Q R", "Orbit camera (right stick)"],
		["TAB", "Open your Adventure Journal"],
		["ESC", "Pause, save, or change settings (Start)"],
	]:
		var key_badge := PanelContainer.new()
		key_badge.add_theme_stylebox_override("panel", _style(Palette.alpha(Palette.DEEP, 0.9), Palette.GOLD, 0.55, 10, 1, false, 10, 4))
		key_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		key_badge.custom_minimum_size.x = 122
		grid.add_child(key_badge)
		var key_text := _label(row[0], 13, Palette.GOLD_SOFT, true, HORIZONTAL_ALIGNMENT_CENTER)
		key_badge.add_child(key_text)
		var desc := _label(row[1], 17, Palette.CREAM)
		desc.custom_minimum_size.x = 326
		grid.add_child(desc)

	var tips_vbox := VBoxContainer.new()
	tips_vbox.add_theme_constant_override("separation", 8)
	tips_vbox.custom_minimum_size.x = 382
	columns.add_child(tips_vbox)
	tips_vbox.add_child(_eyebrow("GOOD TO KNOW"))
	for tip in [
		"Gold ground rings mark friendly keepers. Stand close and press E.",
		"Shift launches a Roll Tackle. Each hit fills your Spark meter a little.",
		"Collect golden stardust for experience, spark, and a bigger glow.",
		"Followers of the compass: gold diamonds on the minimap show where the story points next.",
		"This is a gentle RPG: getting bonked sends you back to Luma with full health and NO lost progress.",
	]:
		var row_label := _label("✦  " + tip, 16, Palette.LILAC)
		row_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row_label.custom_minimum_size.x = 380
		tips_vbox.add_child(row_label)

	var close_row := CenterContainer.new()
	close_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(close_row)
	_howto_close_button = _button("Got it!", true, 280, 50)
	_howto_close_button.pressed.connect(_on_howto_close)
	close_row.add_child(_howto_close_button)


func show_howto(open: bool, from: String = "title") -> void:
	if open:
		_howto_from = from
		_howto_root.visible = true
		if from == "pause":
			_pause_root.visible = false
		_howto_close_button.call_deferred("grab_focus")
	else:
		_on_howto_close()


func _on_howto_close() -> void:
	_howto_root.visible = false
	if _howto_from == "pause":
		_pause_root.visible = true
		_resume_button.call_deferred("grab_focus")
	elif _howto_from == "title":
		if _has_save:
			_continue_button.call_deferred("grab_focus")
		else:
			_start_button.call_deferred("grab_focus")


# ---------------------------------------------------------------------------
# Adventure journal
# ---------------------------------------------------------------------------

func _build_journal() -> void:
	var modal := _modal("AdventureJournal", 0.76, 940.0)
	_journal_root = modal["root"]
	_journal_vbox = modal["vbox"]


func show_journal(info: Dictionary) -> void:
	_clear_container(_journal_vbox)
	_journal_vbox.add_child(_eyebrow("P I P ' S   J O U R N A L"))
	_journal_vbox.add_child(_label("Adventure Journal", 40, Palette.GOLD_SOFT, true))

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 26)
	_journal_vbox.add_child(columns)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.custom_minimum_size.x = 548
	columns.add_child(left)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.custom_minimum_size.x = 306
	columns.add_child(right)

	left.add_child(_eyebrow("WHO YOU ARE RIGHT NOW"))
	var stats_card := PanelContainer.new()
	stats_card.add_theme_stylebox_override("panel", _style(Palette.alpha(Palette.DEEP, 0.68), Palette.LAVENDER, 0.25, 16, 1, false, 16, 11))
	left.add_child(stats_card)
	var stats_vbox := VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 4)
	stats_card.add_child(stats_vbox)
	stats_vbox.add_child(_label("Level %d  ·  HP %d / %d  ·  Roll Tackle %d" % [int(info.get("level", 1)), int(info.get("hp", 100)), int(info.get("max_hp", 100)), int(info.get("attack_damage", 14))], 19, Palette.CREAM, true))
	stats_vbox.add_child(_label("Stardust collected: %d  ·  Spark: %d%%  ·  XP: %d / %d" % [int(info.get("stardust", 0)), int(info.get("resonance", 0)), int(info.get("xp", 0)), int(info.get("xp_max", 30))], 16, Palette.LILAC))
	var gifts := "None yet — the keepers can help with that."
	var gifts_parts: Array[String] = []
	if info.get("clover_charm", false):
		gifts_parts.append("Clover Charm (+20 heartlight)")
	if info.get("star_burst_unlocked", false):
		gifts_parts.append("Star Burst (press F at full Spark)")
	if not gifts_parts.is_empty():
		gifts = "  ·  ".join(gifts_parts)
	var gift_label := _label("Keeper gifts: " + gifts, 15, Palette.MINT)
	gift_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gift_label.custom_minimum_size.x = 514
	stats_vbox.add_child(gift_label)
	_add_spacer(left, 4.0)
	left.add_child(_eyebrow("YOUR THREADS"))
	for quest in info.get("quests", []):
		var quest_row := HBoxContainer.new()
		quest_row.add_theme_constant_override("separation", 10)
		left.add_child(quest_row)
		var done: bool = quest.get("done", false)
		var active: bool = quest.get("active", false)
		var mark := "✓" if done else ("◇" if active else "·")
		var mark_color := Palette.MINT if done else (Palette.GOLD if active else Palette.DIM)
		var mark_label := _label(mark, 21, mark_color, true)
		mark_label.custom_minimum_size.x = 24
		quest_row.add_child(mark_label)
		var qv := VBoxContainer.new()
		qv.add_theme_constant_override("separation", -1)
		quest_row.add_child(qv)
		qv.add_child(_label(quest.get("title", "A thread"), 18, Palette.MINT if done else (Palette.CREAM if active else Palette.DIM), true))
		var detail := _label(quest.get("detail", ""), 14, Palette.LILAC if active or done else Palette.DIM)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.custom_minimum_size.x = 490
		qv.add_child(detail)

	right.add_child(_eyebrow("HOW TO ROLL"))
	var howto_lines := [
		["WASD", "Roll"],
		["SPACE", "Jump"],
		["SHIFT", "Roll Tackle — your attack"],
		["E", "Talk / interact"],
		["F", "Star Burst at 100% Spark"],
		["MOUSE / Q R", "Orbit camera"],
		["TAB / ESC", "Close journal"],
	]
	for item in howto_lines:
		var line := _label("%s   %s" % [item[0], item[1]], 15, Palette.CREAM)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = 294
		right.add_child(line)
	_add_spacer(right, 5.0)
	var comfort := _label("Getting bonked is gentle. You wake beside Luma with full heartlight and keep every treasure and thread. Autosave happens at big moments, and Pause → Save Game is always there.", 15, Palette.LILAC)
	comfort.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	comfort.custom_minimum_size.x = 294
	right.add_child(comfort)

	_add_spacer(_journal_vbox, 3.0)
	var bottom := HBoxContainer.new()
	_journal_vbox.add_child(bottom)
	_journal_close_button = _button("Back to the Island", true, 300, 50)
	_journal_close_button.pressed.connect(_on_journal_close)
	bottom.add_child(_journal_close_button)
	var hint := _label("TAB or ESC to close", 14, Palette.DIM, false, HORIZONTAL_ALIGNMENT_RIGHT)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(hint)
	_journal_root.visible = true
	_journal_close_button.call_deferred("grab_focus")


func _on_journal_close() -> void:
	_journal_root.visible = false
	journal_closed.emit()


# ---------------------------------------------------------------------------
# Confirm-a-new-game
# ---------------------------------------------------------------------------

func _build_confirm() -> void:
	var modal := _modal("ConfirmFreshStart", 0.82, 600.0)
	_confirm_root = modal["root"]
	var vbox: VBoxContainer = modal["vbox"]
	vbox.add_child(_eyebrow("A  F I R S T  Q U E S T I O N"))
	vbox.add_child(_label("Begin a fresh adventure?", 36, Palette.GOLD_SOFT, true))
	var blurb := _label("A saved journey already exists. Starting fresh will replace it, returning Auralune to its sleepy beginning. Your island friends will be glad to see you again.", 19, Palette.CREAM)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size.x = 536
	vbox.add_child(blurb)
	_add_spacer(vbox, 4.0)
	_confirm_fresh_button = _button("Start Fresh", true, 400, 54)
	_confirm_fresh_button.pressed.connect(func() -> void:
		_confirm_root.visible = false
		start_new_game.emit()
	)
	vbox.add_child(_confirm_fresh_button)
	_confirm_back_button = _button("Keep My Journey", false, 400, 50)
	_confirm_back_button.pressed.connect(func() -> void:
		_confirm_root.visible = false
		if _has_save:
			_continue_button.call_deferred("grab_focus")
		else:
			_start_button.call_deferred("grab_focus")
	)
	vbox.add_child(_confirm_back_button)


# ---------------------------------------------------------------------------
# Ending
# ---------------------------------------------------------------------------

func _build_ending() -> void:
	var modal := _modal("EndingCelebration", 0.78, 860.0)
	_ending_root = modal["root"]
	var vbox: VBoxContainer = modal["vbox"]
	vbox.add_theme_constant_override("separation", 10)
	var emblem := Emblem.new()
	emblem.custom_minimum_size = Vector2(124, 124)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(emblem)
	var eyebrow := _eyebrow("✦  T H E  S U N S T O N E  S I N G S  ✦")
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(eyebrow)
	_ending_title = _label("The Light Returns", 56, Palette.GOLD_SOFT, true, HORIZONTAL_ALIGNMENT_CENTER)
	vbox.add_child(_ending_title)
	_ending_body = _label("The Wilted King's crown crumbles into wildflowers, and Auralune glows brighter than it has in a hundred years. Luma, Moss, and Tinker cheer your name across the plaza.", 21, Palette.CREAM, false, HORIZONTAL_ALIGNMENT_CENTER)
	_ending_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending_body.custom_minimum_size.x = 780
	_ending_body.add_theme_constant_override("line_spacing", 4)
	vbox.add_child(_ending_body)
	_ending_stats = _label("", 19, Palette.CREAM, false, HORIZONTAL_ALIGNMENT_CENTER)
	_ending_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending_stats.custom_minimum_size.x = 780
	vbox.add_child(_ending_stats)
	_add_spacer(vbox, 6.0)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	vbox.add_child(buttons)
	_ending_keep_button = _button("Keep Exploring", true, 300, 56)
	_ending_keep_button.pressed.connect(func() -> void: keep_exploring.emit())
	buttons.add_child(_ending_keep_button)
	_ending_title_button = _button("Return to Title", false, 300, 54)
	_ending_title_button.pressed.connect(func() -> void: return_to_title.emit())
	buttons.add_child(_ending_title_button)


func show_ending(stats: Dictionary) -> void:
	_ending_stats.text = "Level %d   ·   %d stardust gathered   ·   %d grumbles bravely bonked   ·   %d keepers helped" % [
		int(stats.get("level", 1)), int(stats.get("stardust", 0)), int(stats.get("defeated", 0)), int(stats.get("keepers", 3))
	]
	_ending_root.visible = true
	_ending_keep_button.call_deferred("grab_focus")


func hide_ending() -> void:
	_ending_root.visible = false


func _build_top_overlays() -> void:
	_fade_rect = ColorRect.new()
	_fade_rect.name = "Curtain"
	_fade_rect.color = Color(0.025, 0.018, 0.06, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade_rect)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# ---------------------------------------------------------------------------
# Public screen methods
# ---------------------------------------------------------------------------

func bind_game(game_ref: Node) -> void:
	game = game_ref
	_minimap.game = game_ref


func show_title(has_save: bool) -> void:
	_has_save = has_save
	_hide_all_modals()
	_hud.visible = false
	_dialogue_root.visible = false
	_title_root.visible = true
	_continue_button.visible = has_save
	if has_save:
		_continue_button.text = "Continue Adventure"
		_style_button(_continue_button, true)
		_start_button.text = "Begin a New Adventure"
		_style_button(_start_button, false)
		_continue_button.call_deferred("grab_focus")
	else:
		_start_button.text = "Begin the Adventure"
		_style_button(_start_button, true)
		_start_button.call_deferred("grab_focus")
	_title_content.reset_size()
	_clear_container(_notifications)
	_queue_layout()


func begin_play() -> void:
	_title_root.visible = false
	_hide_all_modals()
	_dialogue_root.visible = false
	_hud.visible = true
	_clear_container(_notifications)
	_queue_layout()


func _hide_all_modals() -> void:
	_pause_root.visible = false
	_howto_root.visible = false
	_journal_root.visible = false
	_confirm_root.visible = false
	_ending_root.visible = false


func show_journal_open() -> void:
	_journal_root.visible = true


func hide_journal() -> void:
	_journal_root.visible = false


func close_journal() -> void:
	if _journal_root.visible:
		_on_journal_close()


func close_top_overlay() -> bool:
	if _confirm_root.visible:
		_confirm_root.visible = false
		_start_button.call_deferred("grab_focus")
		return true
	if _howto_root.visible:
		_on_howto_close()
		return true
	if _journal_root.visible:
		_on_journal_close()
		return true
	return false


func update_vitals(player) -> void:
	if not is_instance_valid(player):
		return
	_level_label.text = "LV %d" % int(player.level)
	_hp_bar.max_value = player.max_hp
	_hp_bar.value = player.hp
	_hp_text.text = "%d / %d" % [int(ceil(player.hp)), int(round(player.max_hp))]
	_spark_bar.value = player.resonance
	_spark_text.text = "%d%%" % int(round(player.resonance))
	_xp_bar.max_value = player.xp_needed()
	_xp_bar.value = player.xp
	_xp_text.text = "XP  %d / %d" % [player.xp, player.xp_needed()]
	_stardust_label.text = "✦  %d" % player.stardust
	var spark_target: Color
	if not player.star_burst_unlocked:
		spark_target = Color(0.43, 0.37, 0.6, 0.95)
		_ability_label.text = "STAR BURST  ·  LOCKED"
		_ability_label.add_theme_color_override("font_color", Palette.DIM)
	elif player.resonance >= player.PULSE_COST:
		spark_target = Palette.GOLD
		_ability_label.text = "STAR BURST READY  ·  PRESS F"
		_ability_label.add_theme_color_override("font_color", Palette.GOLD_SOFT)
	else:
		spark_target = Palette.CYAN
		_ability_label.text = "STAR BURST  ·  PRESS F AT 100%"
		_ability_label.add_theme_color_override("font_color", Palette.CYAN)
	if spark_target != _spark_color:
		_spark_color = spark_target
		_spark_fill.bg_color = spark_target


func set_quest(title: String, objective: String, hint: String = "") -> void:
	_quest_title.text = title
	_quest_objective.text = objective
	_quest_hint.text = hint
	_quest_hint.visible = not hint.is_empty()
	_quest_panel.reset_size()
	_queue_layout()


func set_prompt(text: String) -> void:
	if text.is_empty():
		if _prompt_panel.visible:
			_prompt_panel.visible = false
		return
	if _prompt_label.text != text or not _prompt_panel.visible:
		_prompt_label.text = text
		_prompt_panel.visible = true
		_prompt_panel.reset_size()
		_queue_layout()


func update_boss(visible_now: bool, boss_title: String = "", hp_value: float = 0.0, max_value: float = 1.0, enraged: bool = false) -> void:
	_boss_panel.visible = visible_now
	if visible_now:
		_boss_name.text = boss_title.to_upper()
		_boss_bar.max_value = max_value
		_boss_bar.value = hp_value
		_boss_hp_text.text = "%d / %d" % [int(ceil(hp_value)), int(round(max_value))]
		if enraged:
			_boss_phase.text = "ENRAGED! His halo flashes faster — leap over it, then Roll Tackle him during recovery."
			_boss_phase.add_theme_color_override("font_color", Palette.CORAL)
		else:
			_boss_phase.text = "Watch the glowing halo — jump over the slam, then Roll Tackle while he recovers!"
			_boss_phase.add_theme_color_override("font_color", Palette.LILAC)
		_boss_panel.reset_size()
		_queue_layout()


func notify(text: String, color: Color = Palette.CREAM, duration: float = 3.4) -> void:
	if not is_instance_valid(_notifications):
		return
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(Palette.alpha(Palette.INK, 0.94), color, 0.58, 18, 2, true, 15, 9))
	panel.custom_minimum_size.x = 336
	_notifications.add_child(panel)
	var label := _label(text, 16, Palette.CREAM)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 304
	panel.add_child(label)
	panel.modulate.a = 0.0
	while _notifications.get_child_count() > 4:
		var oldest := _notifications.get_child(0)
		_notifications.remove_child(oldest)
		oldest.queue_free()
	var tween := create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.18)
	tween.tween_interval(duration)
	tween.tween_property(panel, "modulate:a", 0.0, 0.32)
	tween.tween_callback(panel.queue_free)


func show_banner(title: String, subtitle: String = "", color: Color = Palette.GOLD_SOFT, duration: float = 2.7) -> void:
	if is_instance_valid(_banner_tween):
		_banner_tween.kill()
	_banner_title.text = title
	_banner_title.add_theme_color_override("font_color", color)
	_banner_subtitle.text = subtitle
	_banner_subtitle.visible = not subtitle.is_empty()
	_banner.visible = true
	_banner.modulate.a = 0.0
	_banner.reset_size()
	_queue_layout()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.25)
	_banner_tween.tween_interval(duration)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.45)
	_banner_tween.tween_callback(func() -> void: _banner.visible = false)


func flash_damage() -> void:
	if is_instance_valid(_damage_tween):
		_damage_tween.kill()
	_damage_flash.color = Color(1.0, 0.25, 0.38, 0.25)
	_damage_tween = create_tween()
	_damage_tween.tween_property(_damage_flash, "color:a", 0.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func fade_to_black(duration: float = 0.35) -> void:
	if is_instance_valid(_fade_tween):
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_rect, "color:a", 1.0, duration)


func fade_from_black(duration: float = 0.55) -> void:
	if is_instance_valid(_fade_tween):
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_rect, "color:a", 0.0, duration)


func set_dialogue_accent(accent: Color) -> void:
	_dialogue_panel.add_theme_stylebox_override("panel", _style(Palette.alpha(Palette.INK, 0.96), accent, 0.85, 26, 2, true, 26, 19))


# ---------------------------------------------------------------------------
# Layout
# ---------------------------------------------------------------------------

func _queue_layout() -> void:
	if _layout_queued:
		return
	_layout_queued = true
	_run_layout.call_deferred()


func _run_layout() -> void:
	_layout_queued = false
	_layout_all()


func _layout_all() -> void:
	if not is_instance_valid(_root) or _root.size.x < 10.0:
		return
	var w := _root.size.x
	var h := _root.size.y
	if is_instance_valid(_title_content):
		_title_content.position = Vector2(58.0, 38.0)
	if is_instance_valid(_title_footer):
		_title_footer.position = Vector2(64.0, h - 36.0)
	if not is_instance_valid(_hud):
		return
	_vitals_panel.position = Vector2(22.0, 18.0)
	_resource_panel.position = Vector2(w - 22.0 - _resource_panel.size.x, 18.0)
	_notifications.position = Vector2(w - 22.0 - _notifications.size.x, 118.0)
	_quest_panel.position = Vector2((w - _quest_panel.size.x) * 0.5, 18.0)
	_boss_panel.position = Vector2((w - _boss_panel.size.x) * 0.5, _quest_panel.position.y + _quest_panel.size.y + 10.0)
	_prompt_panel.position = Vector2((w - _prompt_panel.size.x) * 0.5, h - 166.0)
	_minimap_panel.position = Vector2(w - 22.0 - _minimap_panel.size.x, h - 22.0 - _minimap_panel.size.y)
	_controls_panel.position = Vector2(22.0, h - 22.0 - _controls_panel.size.y)
	_controls_panel.visible = not _bottom_hud_suppressed and _controls_panel.position.x + _controls_panel.size.x + 14.0 < _minimap_panel.position.x
	_banner.position = Vector2((w - _banner.size.x) * 0.5, 212.0)
	if _dialogue_root.visible:
		_dialogue_panel.reset_size()
		_dialogue_panel.position = Vector2((w - _dialogue_panel.size.x) * 0.5, h - 24.0 - _dialogue_panel.size.y)
