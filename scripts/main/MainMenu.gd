extends Control

const PlayerStorageData = preload("res://scripts/data/PlayerStorage.gd")
const MAIN_SCENE_PATH := "res://scenes/main/Main.tscn"
const PREPARATION_SCENE_PATH := "res://scenes/main/Preparation.tscn"
const SHOP_SCENE_PATH := "res://scenes/main/Shop.tscn"
const HOVER_SCALE := Vector2(1.08, 1.08)
const PRESSED_SCALE := Vector2(0.94, 0.94)
const NORMAL_SCALE := Vector2.ONE
const LOADING_FADE_DURATION := 0.28
const LOADING_HOLD_DURATION := 0.18
const SPINNER_SIZE := Vector2(190, 190)
const SILHOUETTE_SIZE := Vector2(56, 56)
const SILHOUETTE_TEXTURES := [
	"res://assets/ui/silhouette-rock.png",
	"res://assets/ui/silhouette-paper.png",
	"res://assets/ui/silhouette-scissor.png",
]

@onready var _play_button: Button = %PlayButton
@onready var _play_frame: PixelFramePanel = %PlayFrame
@onready var _shop_button: Button = %ShopButton
@onready var _shop_frame: PixelFramePanel = %ShopFrame

var _button_tweens: Dictionary = {}
var _spinner_tween: Tween
var _loading_layer: CanvasLayer
var _loading_overlay: ColorRect
var _loading_label: Label
var _loading_spinner: Control


func _ready() -> void:
	_create_loading_overlay()
	if PlayerStorageData.has_saved_run():
		_play_button.text = "CONTINUE"
	_play_button.grab_focus()
	_setup_menu_button(_play_button, _play_frame)
	_setup_menu_button(_shop_button, _shop_frame)
	_play_button.pressed.connect(_on_play_button_pressed)
	_shop_button.pressed.connect(_on_shop_button_pressed)


func _on_play_button_pressed() -> void:
	_play_sfx("click")
	_open_mode_selection()


func _on_shop_button_pressed() -> void:
	_play_sfx("click")
	_play_button.disabled = true
	_shop_button.disabled = true
	_tween_button_frame(_shop_frame, Vector2(1.12, 1.12), 0.09)
	get_tree().change_scene_to_file(SHOP_SCENE_PATH)


func _setup_menu_button(button: Button, frame: PixelFramePanel) -> void:
	frame.pivot_offset = frame.size * 0.5
	frame.resized.connect(func() -> void: frame.pivot_offset = frame.size * 0.5)
	button.mouse_entered.connect(_tween_button_frame.bind(frame, HOVER_SCALE, 0.12))
	button.mouse_exited.connect(_on_menu_button_mouse_exited.bind(button, frame))
	button.button_down.connect(_tween_button_frame.bind(frame, PRESSED_SCALE, 0.06))
	button.button_up.connect(_on_menu_button_up.bind(button, frame))


func _on_menu_button_mouse_exited(button: Button, frame: PixelFramePanel) -> void:
	if button.button_pressed:
		return
	_tween_button_frame(frame, NORMAL_SCALE, 0.12)


func _on_menu_button_up(button: Button, frame: PixelFramePanel) -> void:
	var target_scale := HOVER_SCALE if button.is_hovered() else NORMAL_SCALE
	_tween_button_frame(frame, target_scale, 0.1)


func _create_loading_overlay() -> void:
	_loading_layer = CanvasLayer.new()
	_loading_layer.name = "LoadingLayer"
	_loading_layer.layer = 128
	add_child(_loading_layer)

	_loading_overlay = ColorRect.new()
	_loading_overlay.name = "LoadingOverlay"
	_loading_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_loading_overlay.color = Color(0.008, 0.015, 0.014, 1.0)
	_loading_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_overlay.modulate.a = 0.0
	_loading_overlay.visible = false
	_loading_layer.add_child(_loading_overlay)

	_create_loading_spinner()

	_loading_label = Label.new()
	_loading_label.name = "LoadingLabel"
	_loading_label.text = "LOADING"
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loading_label.add_theme_font_size_override("font_size", 34)
	_loading_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55, 1.0))
	_loading_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
	_loading_label.add_theme_constant_override("shadow_offset_x", 0)
	_loading_label.add_theme_constant_override("shadow_offset_y", 4)
	_loading_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_label.position.y = 48.0
	_loading_overlay.add_child(_loading_label)


func _create_loading_spinner() -> void:
	_loading_spinner = Control.new()
	_loading_spinner.name = "SilhouetteSpinner"
	_loading_spinner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_spinner.set_anchors_preset(Control.PRESET_CENTER)
	_loading_spinner.offset_left = -SPINNER_SIZE.x * 0.5
	_loading_spinner.offset_top = -SPINNER_SIZE.y * 0.5 - 82.0
	_loading_spinner.offset_right = SPINNER_SIZE.x * 0.5
	_loading_spinner.offset_bottom = SPINNER_SIZE.y * 0.5 - 82.0
	_loading_spinner.pivot_offset = SPINNER_SIZE * 0.5
	_loading_overlay.add_child(_loading_spinner)

	var center := SPINNER_SIZE * 0.5
	var radius := 58.0
	var silhouette_tint := Color(1.0, 0.9, 0.55, 0.78)
	for index in SILHOUETTE_TEXTURES.size():
		var icon := TextureRect.new()
		icon.name = "Silhouette%d" % index
		icon.texture = load(SILHOUETTE_TEXTURES[index])
		icon.custom_minimum_size = SILHOUETTE_SIZE
		icon.size = SILHOUETTE_SIZE
		icon.pivot_offset = SILHOUETTE_SIZE * 0.5
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.modulate = silhouette_tint
		var angle := -PI * 0.5 + TAU * float(index) / float(SILHOUETTE_TEXTURES.size())
		icon.position = center + Vector2(cos(angle), sin(angle)) * radius - SILHOUETTE_SIZE * 0.5
		_loading_spinner.add_child(icon)

		var icon_tween := create_tween()
		icon_tween.set_loops()
		icon_tween.tween_property(icon, "rotation", -TAU, 1.65) \
			.set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)

	_spinner_tween = create_tween()
	_spinner_tween.set_loops()
	_spinner_tween.tween_property(_loading_spinner, "rotation", TAU, 1.9) \
		.set_trans(Tween.TRANS_LINEAR) \
		.set_ease(Tween.EASE_IN_OUT)


func _show_loading_screen() -> void:
	_loading_overlay.visible = true
	_loading_overlay.modulate.a = 0.0
	_loading_label.modulate = Color(1, 1, 1, 0)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_loading_overlay, "modulate:a", 1.0, LOADING_FADE_DURATION) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	tween.tween_property(_loading_label, "modulate:a", 1.0, LOADING_FADE_DURATION * 0.9) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	await tween.finished
	await get_tree().create_timer(LOADING_HOLD_DURATION).timeout


func _switch_to_preparation() -> void:
	var packed_scene := load(PREPARATION_SCENE_PATH) as PackedScene
	if not packed_scene:
		get_tree().change_scene_to_file(PREPARATION_SCENE_PATH)
		return

	var preparation_scene := packed_scene.instantiate()

	var prep_bgm := preparation_scene.get_node_or_null("BGM")
	if prep_bgm:
		preparation_scene.remove_child(prep_bgm)
		prep_bgm.queue_free()

	var bgm := get_node_or_null("BGM") as AudioStreamPlayer
	var bgm_position := 0.0
	var bgm_volume_db := 0.0
	if bgm:
		bgm_position = bgm.get_playback_position()
		bgm_volume_db = bgm.volume_db
		remove_child(bgm)
		preparation_scene.add_child(bgm)

	var tree := get_tree()
	tree.root.add_child(preparation_scene)
	tree.current_scene = preparation_scene
	if bgm:
		bgm.volume_db = bgm_volume_db
		bgm.play(bgm_position)
	await tree.process_frame
	await tree.process_frame
	_loading_layer.queue_free()
	queue_free()


func _tween_button_frame(frame: PixelFramePanel, target_scale: Vector2, duration: float) -> void:
	if _button_tweens.has(frame):
		var old_tween := _button_tweens[frame] as Tween
		if old_tween and old_tween.is_valid():
			old_tween.kill()
	var tween := create_tween()
	tween.tween_property(frame, "scale", target_scale, duration) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	_button_tweens[frame] = tween


func _play_sfx(sfx_name: String, volume_offset_db: float = 0.0) -> void:
	var manager: Node = get_tree().get_first_node_in_group("sfx_manager")
	if manager:
		manager.play_sfx(sfx_name, volume_offset_db)


var _mode_select_layer: CanvasLayer
var _mode_select_open := false

func _open_mode_selection() -> void:
	if _mode_select_open:
		return
	_mode_select_open = true
	_play_button.disabled = true
	_shop_button.disabled = true

	_mode_select_layer = CanvasLayer.new()
	_mode_select_layer.layer = 100
	add_child(_mode_select_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.005, 0.009, 0.011, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_close_mode_selection()
	)
	_mode_select_layer.add_child(dim)

	var window := Control.new()
	window.custom_minimum_size = Vector2(560, 420)
	window.size = Vector2(560, 420)
	window.set_anchors_preset(Control.PRESET_CENTER)
	window.offset_left = -280.0
	window.offset_top = -210.0
	window.offset_right = 280.0
	window.offset_bottom = 210.0
	window.pivot_offset = window.size * 0.5
	_mode_select_layer.add_child(window)

	var panel_tex := TextureRect.new()
	panel_tex.texture = preload("res://assets/ui/panel-window.png")
	panel_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	panel_tex.stretch_mode = TextureRect.STRETCH_SCALE
	panel_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	window.add_child(panel_tex)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 40
	vbox.offset_top = 48
	vbox.offset_right = -40
	vbox.offset_bottom = -48
	vbox.add_theme_constant_override("separation", 20)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	window.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = "SELECT GAME MODE"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_override("font", preload("res://fonts/Star Crush.otf"))
	title_lbl.add_theme_font_size_override("font_size", 30)
	title_lbl.add_theme_color_override("font_color", Color(1, 0.9, 0.55, 1.0))
	title_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	title_lbl.add_theme_constant_override("shadow_offset_y", 3)
	vbox.add_child(title_lbl)

	# --- Campaign Button Frame ---
	PlayerStorageData.set_active_mode("campaign")
	var has_campaign_save := PlayerStorageData.has_saved_run()
	var campaign_text := "CONTINUE CAMPAIGN" if has_campaign_save else "CAMPAIGN MODE"
	
	var campaign_frame := PixelFramePanel.new()
	campaign_frame.custom_minimum_size = Vector2(300, 62)
	campaign_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	campaign_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	campaign_frame.base_tint = Color(0.12, 0.07, 0.12, 1)
	campaign_frame.frame_outline_tint = Color(1, 0.86, 0.42, 1)
	campaign_frame.base_outline_tint = Color(0.26, 0.12, 0.2, 1)
	campaign_frame.base_fill_tint = Color(0.12, 0.07, 0.12, 1)
	campaign_frame.component_scale = 1.5
	campaign_frame.top_right_corner_variant = PixelFramePanel.TopRightCornerVariant.SHINING
	vbox.add_child(campaign_frame)

	var campaign_btn := Button.new()
	campaign_btn.text = campaign_text
	campaign_btn.flat = true
	campaign_btn.add_theme_font_override("font", preload("res://fonts/Star Crush.otf"))
	campaign_btn.add_theme_font_size_override("font_size", 20)
	campaign_btn.add_theme_color_override("font_color", Color(1.0, 0.93, 0.62, 1.0))
	campaign_btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.82, 1.0))
	campaign_btn.add_theme_color_override("font_pressed_color", Color(0.86, 0.68, 0.3, 1.0))
	for style in ["normal", "hover", "pressed", "focus"]:
		campaign_btn.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	campaign_frame.add_child(campaign_btn)
	_setup_menu_button(campaign_btn, campaign_frame)
	campaign_btn.pressed.connect(func() -> void: _start_game_mode("campaign"))

	# --- Arcade Button Frame ---
	PlayerStorageData.set_active_mode("arcade")
	var has_arcade_save := PlayerStorageData.has_saved_run()
	var arcade_text := "CONTINUE ARCADE" if has_arcade_save else "ARCADE MODE"

	var arcade_frame := PixelFramePanel.new()
	arcade_frame.custom_minimum_size = Vector2(300, 62)
	arcade_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	arcade_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	arcade_frame.base_tint = Color(0.12, 0.07, 0.12, 1)
	arcade_frame.frame_outline_tint = Color(1, 0.86, 0.42, 1)
	arcade_frame.base_outline_tint = Color(0.26, 0.12, 0.2, 1)
	arcade_frame.base_fill_tint = Color(0.12, 0.07, 0.12, 1)
	arcade_frame.component_scale = 1.5
	arcade_frame.top_right_corner_variant = PixelFramePanel.TopRightCornerVariant.SHINING
	vbox.add_child(arcade_frame)

	var arcade_btn := Button.new()
	arcade_btn.text = arcade_text
	arcade_btn.flat = true
	arcade_btn.add_theme_font_override("font", preload("res://fonts/Star Crush.otf"))
	arcade_btn.add_theme_font_size_override("font_size", 20)
	arcade_btn.add_theme_color_override("font_color", Color(1.0, 0.93, 0.62, 1.0))
	arcade_btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.82, 1.0))
	arcade_btn.add_theme_color_override("font_pressed_color", Color(0.86, 0.68, 0.3, 1.0))
	for style in ["normal", "hover", "pressed", "focus"]:
		arcade_btn.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	arcade_frame.add_child(arcade_btn)
	_setup_menu_button(arcade_btn, arcade_frame)
	arcade_btn.pressed.connect(func() -> void: _start_game_mode("arcade"))

	# --- Cancel Button Frame ---
	var cancel_frame := PixelFramePanel.new()
	cancel_frame.custom_minimum_size = Vector2(160, 48)
	cancel_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	cancel_frame.base_tint = Color(0.12, 0.07, 0.12, 1)
	cancel_frame.frame_outline_tint = Color(0.86, 0.5, 0.5, 1)
	cancel_frame.base_outline_tint = Color(0.26, 0.12, 0.2, 1)
	cancel_frame.base_fill_tint = Color(0.12, 0.07, 0.12, 1)
	cancel_frame.component_scale = 1.2
	cancel_frame.top_right_corner_variant = PixelFramePanel.TopRightCornerVariant.SHINING
	vbox.add_child(cancel_frame)

	var cancel_btn := Button.new()
	cancel_btn.text = "CANCEL"
	cancel_btn.flat = true
	cancel_btn.add_theme_font_override("font", preload("res://fonts/Star Crush.otf"))
	cancel_btn.add_theme_font_size_override("font_size", 16)
	cancel_btn.add_theme_color_override("font_color", Color(0.95, 0.7, 0.7, 1.0))
	for style in ["normal", "hover", "pressed", "focus"]:
		cancel_btn.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	cancel_frame.add_child(cancel_btn)
	_setup_menu_button(cancel_btn, cancel_frame)
	cancel_btn.pressed.connect(_close_mode_selection)


func _close_mode_selection() -> void:
	_play_sfx("click")
	if _mode_select_layer:
		_mode_select_layer.queue_free()
		_mode_select_layer = null
	_mode_select_open = false
	_play_button.disabled = false
	_shop_button.disabled = false
	_tween_button_frame(_play_frame, NORMAL_SCALE, 0.1)


func _start_game_mode(mode: String) -> void:
	_play_sfx("click")
	PlayerStorageData.set_active_mode(mode)
	if _mode_select_layer:
		_mode_select_layer.queue_free()
		_mode_select_layer = null
	_mode_select_open = false
	_play_button.disabled = true
	_shop_button.disabled = true
	await _show_loading_screen()
	if PlayerStorageData.has_saved_run():
		get_tree().change_scene_to_file(MAIN_SCENE_PATH)
		return
		
	if mode == "arcade":
		PlayerStorageData.reset_arcade_run_money()
		get_tree().change_scene_to_file(MAIN_SCENE_PATH)
	else:
		await _switch_to_preparation()
