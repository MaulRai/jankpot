class_name ArcadeShopOverlay
extends Control

signal shop_closed

const WeaponCatalogData = preload("res://scripts/data/WeaponCatalog.gd")
const PlayerStorageData = preload("res://scripts/data/PlayerStorage.gd")
const CARD_SCENE := preload("res://scenes/ui/CardView.tscn")
const PIXEL_FRAME_SCRIPT := preload("res://scripts/ui/PixelFramePanel.gd")
const STAR_CRUSH_FONT := preload("res://fonts/Star Crush.otf")
const WINDOW_TEXTURE := preload("res://assets/ui/panel-window.png")
const WINDOW_ALT_TEXTURE := preload("res://assets/ui/panel-window-alt.png")
const SELECTED_CARD_BASE_TEXTURE := preload("res://assets/ui/card-base.png")
const SHOP_DISPLAY_TEXTURE := preload("res://assets/ui/shop-display.png")

const CONSUMABLES_DB := {
	"magic_ball": { "name": "Magic Ball", "price": 2, "desc": "Peeks enemy strategy.", "texture": preload("res://assets/item/magic-ball.png") },
	"shield": { "name": "Shield", "price": 3, "desc": "Prevents 1 damage.", "texture": preload("res://assets/item/shield.png") },
	"remedy_kit": { "name": "Remedy Kit", "price": 2, "desc": "Heals 1 heart.", "texture": preload("res://assets/item/remedy-kit.png") },
	"cup_a_joe": { "name": "Cup a Joe", "price": 4, "desc": "Double damage next turn.", "texture": preload("res://assets/item/cup-a-joe.png") },
	"moonlight": { "name": "Moonlight", "price": 3, "desc": "Cures all ailments.", "texture": preload("res://assets/item/moonlight.png") },
	"pocketwatch": { "name": "Pocketwatch", "price": 4, "desc": "Extra action.", "texture": preload("res://assets/item/pocketwatch.png") },
	"velvet_gloves": { "name": "Velvet Gloves", "price": 3, "desc": "Pick card from draw pile.", "texture": preload("res://assets/item/velvet-gloves.png") }
}

var controller: Node # GameController
var weapons_offered: Array[CardDef] = []
var consumables_offered: Array[String] = []
var consumable_prices: Array[int] = []

var _shop_frame: PixelFramePanel
var _pause_frame: PanelContainer
var _letsg_frame: PanelContainer
var _letsg_button: Button

var _weapon_cards_container: HBoxContainer
var _consumables_container: HBoxContainer

var _weapon_sold := false
var _consumable_sold_states := [false, false, false]
var _letsg_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(1280, 720)
	size = Vector2(1280, 720)
	position = Vector2.ZERO

	# Root full-screen frame
	_shop_frame = PixelFramePanel.new()
	_shop_frame.name = "ShopFrame"
	_shop_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shop_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_shop_frame.base_tint = Color(0.01, 0.045, 0.04, 1.0)
	_shop_frame.frame_outline_tint = Color(1.0, 0.86, 0.42, 1.0)
	_shop_frame.base_outline_tint = Color(0.12, 0.07, 0.12, 1.0)
	_shop_frame.base_fill_tint = Color(0.01, 0.045, 0.04, 1.0)
	_shop_frame.component_scale = 2.0
	_shop_frame.top_right_corner_variant = PixelFramePanel.TopRightCornerVariant.SHINING
	add_child(_shop_frame)

	_build_top_bar()
	_build_main_sections()


func populate_shop() -> void:
	_weapon_sold = false
	_consumable_sold_states = [false, false, false]
	
	# Generate 3 free weapons
	weapons_offered = WeaponCatalogData.generate_reward_choices(3)
	
	# Select 3 random consumables
	var keys := CONSUMABLES_DB.keys()
	keys.shuffle()
	consumables_offered = [keys[0], keys[1], keys[2]]
	consumable_prices = [
		int(CONSUMABLES_DB[keys[0]]["price"]),
		int(CONSUMABLES_DB[keys[1]]["price"]),
		int(CONSUMABLES_DB[keys[2]]["price"])
	]
	
	_render_weapons()
	_render_consumables()


func open_shop() -> void:
	populate_shop()
	visible = true
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.3)
	_start_letsg_pulsing()


func close_shop() -> void:
	if _letsg_tween and _letsg_tween.is_valid():
		_letsg_tween.kill()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	await tween.finished
	visible = false
	shop_closed.emit()


func _build_top_bar() -> void:
	# Pause button (top left)
	_pause_frame = PanelContainer.new()
	_pause_frame.custom_minimum_size = Vector2(140, 48)
	_pause_frame.position = Vector2(40, 40)
	_pause_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_pause_frame.set_script(PIXEL_FRAME_SCRIPT)
	_pause_frame.set("base_tint", Color(0.12, 0.07, 0.12, 1))
	_pause_frame.set("frame_outline_tint", Color(1, 0.86, 0.42, 1))
	_pause_frame.set("base_outline_tint", Color(0.26, 0.12, 0.2, 1))
	_pause_frame.set("base_fill_tint", Color(0.12, 0.07, 0.12, 1))
	_pause_frame.set("component_scale", 1.2)
	_pause_frame.set("top_right_corner_variant", 1)
	_shop_frame.add_child(_pause_frame)

	var pause_btn := Button.new()
	pause_btn.text = "PAUSE"
	pause_btn.flat = true
	pause_btn.add_theme_font_override("font", STAR_CRUSH_FONT)
	pause_btn.add_theme_font_size_override("font_size", 16)
	pause_btn.add_theme_color_override("font_color", Color(1.0, 0.93, 0.62, 1.0))
	for style in ["normal", "hover", "pressed", "focus"]:
		pause_btn.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	_pause_frame.add_child(pause_btn)
	_setup_button_hover(pause_btn, _pause_frame)
	pause_btn.pressed.connect(func() -> void:
		_play_sfx("click")
		var main := get_parent()
		if main and main.has_method("_pause_game"):
			main.call("_pause_game")
	)

	# Let's go button (top right)
	_letsg_frame = PanelContainer.new()
	_letsg_frame.custom_minimum_size = Vector2(160, 48)
	_letsg_frame.position = Vector2(1280 - 160 - 40, 40)
	_letsg_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_letsg_frame.set_script(PIXEL_FRAME_SCRIPT)
	_letsg_frame.set("base_tint", Color(0.12, 0.07, 0.12, 1))
	_letsg_frame.set("frame_outline_tint", Color(1, 0.86, 0.42, 1))
	_letsg_frame.set("base_outline_tint", Color(0.26, 0.12, 0.2, 1))
	_letsg_frame.set("base_fill_tint", Color(0.12, 0.07, 0.12, 1))
	_letsg_frame.set("component_scale", 1.2)
	_letsg_frame.set("top_right_corner_variant", 1)
	_letsg_frame.pivot_offset = Vector2(80, 24)
	_shop_frame.add_child(_letsg_frame)

	_letsg_button = Button.new()
	_letsg_button.text = "LET'S GO"
	_letsg_button.flat = true
	_letsg_button.add_theme_font_override("font", STAR_CRUSH_FONT)
	_letsg_button.add_theme_font_size_override("font_size", 18)
	_letsg_button.add_theme_color_override("font_color", Color(1.0, 0.93, 0.62, 1.0))
	for style in ["normal", "hover", "pressed", "focus"]:
		_letsg_button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	_letsg_frame.add_child(_letsg_button)
	_setup_button_hover(_letsg_button, _letsg_frame)
	_letsg_button.pressed.connect(func() -> void:
		_play_sfx("click")
		close_shop()
	)


func _start_letsg_pulsing() -> void:
	if _letsg_tween and _letsg_tween.is_valid():
		_letsg_tween.kill()
	_letsg_tween = create_tween()
	_letsg_tween.set_loops()
	_letsg_tween.tween_property(_letsg_frame, "scale", Vector2(1.06, 1.06), 0.5)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_letsg_tween.tween_property(_letsg_frame, "scale", Vector2(1.0, 1.0), 0.5)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func _build_main_sections() -> void:
	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vbox.offset_left = 60
	root_vbox.offset_top = 110
	root_vbox.offset_right = -60
	root_vbox.offset_bottom = -40
	root_vbox.add_theme_constant_override("separation", 34)
	root_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_shop_frame.add_child(root_vbox)

	# 1. Weapons Row Section
	var w_vbox := VBoxContainer.new()
	w_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	w_vbox.add_theme_constant_override("separation", 14)
	root_vbox.add_child(w_vbox)

	var w_title := Label.new()
	w_title.text = "CHOOSE 1 FREE WEAPON"
	w_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	w_title.add_theme_font_override("font", STAR_CRUSH_FONT)
	w_title.add_theme_font_size_override("font_size", 22)
	w_title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55, 1.0))
	w_vbox.add_child(w_title)

	_weapon_cards_container = HBoxContainer.new()
	_weapon_cards_container.alignment = BoxContainer.ALIGNMENT_CENTER
	_weapon_cards_container.add_theme_constant_override("separation", 32)
	w_vbox.add_child(_weapon_cards_container)

	# 2. Consumables Row Section
	var c_vbox := VBoxContainer.new()
	c_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	c_vbox.add_theme_constant_override("separation", 14)
	root_vbox.add_child(c_vbox)

	var c_title := Label.new()
	c_title.text = "SHOP CONSUMABLES"
	c_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c_title.add_theme_font_override("font", STAR_CRUSH_FONT)
	c_title.add_theme_font_size_override("font_size", 22)
	c_title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55, 1.0))
	c_vbox.add_child(c_title)

	_consumables_container = HBoxContainer.new()
	_consumables_container.alignment = BoxContainer.ALIGNMENT_CENTER
	_consumables_container.add_theme_constant_override("separation", 32)
	c_vbox.add_child(_consumables_container)


func _render_weapons() -> void:
	for child in _weapon_cards_container.get_children():
		child.queue_free()

	for i in range(weapons_offered.size()):
		var card_data := weapons_offered[i]
		
		# A card item container similar to the main menu shop
		var card_item := VBoxContainer.new()
		card_item.custom_minimum_size = Vector2(172.0, 240.0)
		card_item.add_theme_constant_override("separation", 8)
		card_item.alignment = BoxContainer.ALIGNMENT_CENTER
		_weapon_cards_container.add_child(card_item)

		# Display area (pedestal + icon)
		var display_area := Control.new()
		display_area.custom_minimum_size = Vector2(172.0, 90.0)
		display_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_item.add_child(display_area)

		var display_pedestal := TextureRect.new()
		display_pedestal.texture = SHOP_DISPLAY_TEXTURE
		display_pedestal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		display_pedestal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		display_pedestal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		display_pedestal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		display_pedestal.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		display_pedestal.offset_left = -60.0
		display_pedestal.offset_top = -46.0
		display_pedestal.offset_right = 60.0
		display_pedestal.offset_bottom = 0.0
		display_area.add_child(display_pedestal)

		var icon_size := Vector2(74.0, 96.0)
		var icon := TextureRect.new()
		icon.texture = load(card_data.art_path) as Texture2D
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.set_anchors_preset(Control.PRESET_CENTER)
		icon.offset_left = -icon_size.x * 0.5
		icon.offset_top = 18.0 - icon_size.y
		icon.offset_right = icon_size.x * 0.5
		icon.offset_bottom = 18.0
		display_area.add_child(icon)

		var name_lbl := Label.new()
		name_lbl.text = card_data.card_name
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_override("font", STAR_CRUSH_FONT)
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55, 1.0))
		card_item.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = card_data.brief_description
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.add_theme_font_size_override("font_size", 10)
		desc_lbl.add_theme_color_override("font_color", Color(0.85, 0.82, 0.8, 0.9))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.custom_minimum_size = Vector2(172, 36)
		card_item.add_child(desc_lbl)

		# Choose button frame
		var btn_frame := PixelFramePanel.new()
		btn_frame.custom_minimum_size = Vector2(110, 36)
		btn_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		btn_frame.base_tint = Color(0.12, 0.07, 0.12, 1.0)
		btn_frame.frame_outline_tint = Color(1.0, 0.86, 0.42, 1.0)
		btn_frame.base_outline_tint = Color(0.26, 0.12, 0.2, 1.0)
		btn_frame.base_fill_tint = Color(0.12, 0.07, 0.12, 1.0)
		btn_frame.component_scale = 1.0
		card_item.add_child(btn_frame)

		var choose_btn := Button.new()
		choose_btn.text = "FREE"
		choose_btn.flat = true
		choose_btn.add_theme_font_override("font", STAR_CRUSH_FONT)
		choose_btn.add_theme_font_size_override("font_size", 14)
		choose_btn.add_theme_color_override("font_color", Color(1.0, 0.93, 0.62, 1.0))
		for style in ["normal", "hover", "pressed", "focus"]:
			choose_btn.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		btn_frame.add_child(choose_btn)

		_setup_button_hover(choose_btn, btn_frame)
		choose_btn.pressed.connect(func() -> void:
			if _weapon_sold:
				return
			_on_weapon_chosen(card_data)
		)


func _render_consumables() -> void:
	for child in _consumables_container.get_children():
		child.queue_free()

	for i in range(consumables_offered.size()):
		var item_id := consumables_offered[i]
		var price := consumable_prices[i]
		var item_data: Dictionary = CONSUMABLES_DB[item_id]

		# A card item container similar to the main menu shop
		var item_item := VBoxContainer.new()
		item_item.custom_minimum_size = Vector2(172.0, 240.0)
		item_item.add_theme_constant_override("separation", 8)
		item_item.alignment = BoxContainer.ALIGNMENT_CENTER
		_consumables_container.add_child(item_item)

		# Display area (pedestal + icon)
		var display_area := Control.new()
		display_area.custom_minimum_size = Vector2(172.0, 90.0)
		display_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item_item.add_child(display_area)

		var display_pedestal := TextureRect.new()
		display_pedestal.texture = SHOP_DISPLAY_TEXTURE
		display_pedestal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		display_pedestal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		display_pedestal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		display_pedestal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		display_pedestal.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		display_pedestal.offset_left = -60.0
		display_pedestal.offset_top = -46.0
		display_pedestal.offset_right = 60.0
		display_pedestal.offset_bottom = 0.0
		display_area.add_child(display_pedestal)

		var icon_size := Vector2(68.0, 68.0)
		var icon := TextureRect.new()
		icon.texture = item_data["texture"]
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.set_anchors_preset(Control.PRESET_CENTER)
		icon.offset_left = -icon_size.x * 0.5
		icon.offset_top = 18.0 - icon_size.y
		icon.offset_right = icon_size.x * 0.5
		icon.offset_bottom = 18.0
		display_area.add_child(icon)

		var name_lbl := Label.new()
		name_lbl.text = item_data["name"]
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_override("font", STAR_CRUSH_FONT)
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55, 1.0))
		item_item.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = item_data["desc"]
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.add_theme_font_size_override("font_size", 10)
		desc_lbl.add_theme_color_override("font_color", Color(0.85, 0.82, 0.8, 0.9))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.custom_minimum_size = Vector2(172, 36)
		item_item.add_child(desc_lbl)

		# Buy button frame
		var buy_frame := PixelFramePanel.new()
		buy_frame.custom_minimum_size = Vector2(110, 36)
		buy_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		buy_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		buy_frame.base_tint = Color(0.12, 0.07, 0.12, 1.0)
		buy_frame.frame_outline_tint = Color(1.0, 0.86, 0.42, 1.0)
		buy_frame.base_outline_tint = Color(0.26, 0.12, 0.2, 1.0)
		buy_frame.base_fill_tint = Color(0.12, 0.07, 0.12, 1.0)
		buy_frame.component_scale = 1.0
		item_item.add_child(buy_frame)

		var buy_btn := Button.new()
		buy_btn.text = "$%d" % price
		buy_btn.flat = true
		buy_btn.add_theme_font_override("font", STAR_CRUSH_FONT)
		buy_btn.add_theme_font_size_override("font_size", 14)
		buy_btn.add_theme_color_override("font_color", Color(1.0, 0.93, 0.62, 1.0))
		for style in ["normal", "hover", "pressed", "focus"]:
			buy_btn.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		buy_frame.add_child(buy_btn)

		if _consumable_sold_states[i]:
			buy_btn.text = "SOLD"
			buy_btn.disabled = true
			buy_frame.modulate = Color(0.5, 0.5, 0.5, 0.6)
		else:
			_setup_button_hover(buy_btn, buy_frame)
			buy_btn.pressed.connect(func() -> void:
				_on_buy_consumable(i, item_id, price, buy_btn, buy_frame)
			)


func _on_weapon_chosen(chosen_card: CardDef) -> void:
	var deck: Array[CardDef] = controller.deck_manager.assigned_deck
	
	# Check if player has basic of same type
	var same_type_basic_idx := -1
	for idx in range(deck.size()):
		if deck[idx].is_basic and deck[idx].card_type == chosen_card.card_type:
			same_type_basic_idx = idx
			break
			
	if same_type_basic_idx != -1:
		# Default replacement
		_play_sfx("card_pickup")
		deck[same_type_basic_idx] = chosen_card.copy()
		_mark_weapons_sold()
	else:
		# Ask player which card to replace using a selection popup (reusing Velvet Gloves visual style)
		_open_card_replacement_dialog(chosen_card)


func _open_card_replacement_dialog(chosen_card: CardDef) -> void:
	var main_root = get_parent()
	var viewport_size = get_viewport().get_visible_rect().size

	var dim := ColorRect.new()
	dim.name = "ReplaceDim"
	dim.color = Color(0.004, 0.007, 0.008, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.z_index = 1100
	main_root.add_child(dim)

	var window := TextureRect.new()
	window.name = "ReplaceWindow"
	window.texture = WINDOW_ALT_TEXTURE
	window.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	window.stretch_mode = TextureRect.STRETCH_SCALE
	window.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	window.custom_minimum_size = Vector2(800, 540)
	window.size = Vector2(800, 540)
	window.pivot_offset = window.size * 0.5
	window.position = Vector2((viewport_size.x - 800) * 0.5, (viewport_size.y - 540) * 0.5)
	window.z_index = 1101
	main_root.add_child(window)

	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 16)
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 40
	content.offset_top = 52
	content.offset_right = -40
	content.offset_bottom = -40
	window.add_child(content)

	var heading := Label.new()
	heading.text = "SELECT CARD TO REPLACE"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_override("font", STAR_CRUSH_FONT)
	heading.add_theme_font_size_override("font_size", 24)
	heading.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55, 1.0))
	heading.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.72))
	content.add_child(heading)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(720, 240)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)

	var card_row := HBoxContainer.new()
	card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	card_row.add_theme_constant_override("separation", 14)
	scroll.add_child(card_row)

	# Confirm frame
	var select_frame := PixelFramePanel.new()
	select_frame.custom_minimum_size = Vector2(180, 52)
	select_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	select_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	select_frame.base_tint = Color(0.16, 0.14, 0.12, 1.0)
	select_frame.frame_outline_tint = Color(0.3, 0.28, 0.24, 1.0)
	select_frame.base_outline_tint = Color(0.18, 0.16, 0.14, 1.0)
	select_frame.base_fill_tint = Color(0.08, 0.07, 0.06, 1.0)
	select_frame.component_scale = 1.2
	select_frame.top_right_corner_variant = PixelFramePanel.TopRightCornerVariant.SHINING
	
	var select_btn := Button.new()
	select_btn.text = "REPLACE"
	select_btn.flat = true
	select_btn.disabled = true
	select_btn.add_theme_font_override("font", STAR_CRUSH_FONT)
	select_btn.add_theme_font_size_override("font_size", 18)
	select_btn.add_theme_color_override("font_color", Color(1.0, 0.93, 0.62, 1.0))
	for style in ["normal", "hover", "pressed", "focus"]:
		select_btn.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	select_frame.add_child(select_btn)

	# Cancel frame
	var cancel_frame := PixelFramePanel.new()
	cancel_frame.custom_minimum_size = Vector2(180, 52)
	cancel_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	cancel_frame.base_tint = Color(0.12, 0.07, 0.12, 1.0)
	cancel_frame.frame_outline_tint = Color(1.0, 0.86, 0.42, 1.0)
	cancel_frame.base_outline_tint = Color(0.26, 0.12, 0.2, 1.0)
	cancel_frame.base_fill_tint = Color(0.12, 0.07, 0.12, 1.0)
	cancel_frame.component_scale = 1.2
	cancel_frame.top_right_corner_variant = PixelFramePanel.TopRightCornerVariant.SHINING

	var cancel_btn := Button.new()
	cancel_btn.text = "CANCEL"
	cancel_btn.flat = true
	cancel_btn.add_theme_font_override("font", STAR_CRUSH_FONT)
	cancel_btn.add_theme_font_size_override("font_size", 18)
	cancel_btn.add_theme_color_override("font_color", Color(1.0, 0.93, 0.62, 1.0))
	for style in ["normal", "hover", "pressed", "focus"]:
		cancel_btn.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	cancel_frame.add_child(cancel_btn)

	_setup_button_hover(cancel_btn, cancel_frame)
	cancel_btn.pressed.connect(func() -> void:
		_play_sfx("click")
		dim.queue_free()
		window.queue_free()
	)

	var state := {
		"selected_idx": -1,
		"selected_highlight": null
	}

	var deck: Array[CardDef] = controller.deck_manager.assigned_deck
	for idx in range(deck.size()):
		var card_data := deck[idx]
		
		var wrapper := Control.new()
		wrapper.custom_minimum_size = Vector2(145, 220)
		wrapper.mouse_filter = Control.MOUSE_FILTER_STOP
		card_row.add_child(wrapper)

		var highlight := TextureRect.new()
		highlight.texture = SELECTED_CARD_BASE_TEXTURE
		highlight.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		highlight.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		highlight.stretch_mode = TextureRect.STRETCH_SCALE
		highlight.size = Vector2(145, 220)
		highlight.position = Vector2.ZERO
		highlight.modulate = Color(0.35, 0.72, 1.0, 0.56)
		highlight.visible = false
		wrapper.add_child(highlight)

		var card_view := CARD_SCENE.instantiate() as Control
		card_view.set("card_data", card_data)
		card_view.set("interaction_enabled", false)
		card_view.scale = Vector2(0.9, 0.9)
		card_view.position = wrapper.custom_minimum_size * 0.5 - card_view.pivot_offset
		wrapper.add_child(card_view)

		var card_btn := Button.new()
		card_btn.flat = true
		card_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		wrapper.add_child(card_btn)

		card_btn.pressed.connect(func() -> void:
			_play_sfx("click")
			if state.selected_highlight:
				state.selected_highlight.visible = false
			state.selected_idx = idx
			state.selected_highlight = highlight
			highlight.visible = true
			
			select_btn.disabled = false
			select_frame.base_tint = Color(0.12, 0.07, 0.12, 1.0)
			select_frame.frame_outline_tint = Color(1.0, 0.86, 0.42, 1.0)
			select_frame.base_outline_tint = Color(0.26, 0.12, 0.2, 1.0)
			select_frame.base_fill_tint = Color(0.12, 0.07, 0.12, 1.0)
			select_frame.queue_redraw()
		)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 24)
	content.add_child(btn_row)
	btn_row.add_child(select_frame)
	btn_row.add_child(cancel_frame)

	_setup_button_hover(select_btn, select_frame)
	select_btn.pressed.connect(func() -> void:
		if state.selected_idx == -1:
			return
		_play_sfx("card_pickup")
		deck[state.selected_idx] = chosen_card.copy()
		dim.queue_free()
		window.queue_free()
		_mark_weapons_sold()
	)


func _mark_weapons_sold() -> void:
	_weapon_sold = true
	for item_box in _weapon_cards_container.get_children():
		# Disable the button and apply visual fade
		var buy_frame = item_box.get_node_or_null("PixelFramePanel")
		if buy_frame:
			buy_frame.modulate = Color(0.5, 0.5, 0.5, 0.6)
			var btn = buy_frame.get_child(0) as Button
			if btn:
				btn.text = "SOLD"
				btn.disabled = true


func _on_buy_consumable(idx: int, item_id: String, price: int, button: Button, frame: PixelFramePanel) -> void:
	if _consumable_sold_states[idx]:
		return
		
	if PlayerStorageData.money() < price:
		_play_sfx("buzzer")
		return
		
	# Spend money and mark as sold
	_play_sfx("buy")
	PlayerStorageData.spend_money(price)
	
	# Update money display in sidebar
	if controller and controller.has_method("update_money_display"):
		controller.call("update_money_display")
		
	_consumable_sold_states[idx] = true
	button.text = "SOLD"
	button.disabled = true
	frame.modulate = Color(0.5, 0.5, 0.5, 0.6)

	# Give consumable
	PlayerStorageData.add_consumable(item_id, 1)
	if controller and "consumable_shelf" in controller:
		var shelf = controller.consumable_shelf
		match item_id:
			"magic_ball": shelf.add_magic_ball()
			"shield": shelf.add_shield()
			"remedy_kit": shelf.add_remedy_kit()
			"cup_a_joe": shelf.add_cup_a_joe()
			"moonlight": shelf.add_moonlight()
			"pocketwatch": shelf.add_pocketwatch()
			"velvet_gloves": shelf.add_velvet_gloves()


func _setup_button_hover(button: Button, frame: PixelFramePanel) -> void:
	frame.pivot_offset = frame.custom_minimum_size * 0.5
	button.mouse_entered.connect(func() -> void:
		var t := create_tween()
		t.tween_property(frame, "scale", Vector2(1.06, 1.06), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)
	button.mouse_exited.connect(func() -> void:
		var t := create_tween()
		t.tween_property(frame, "scale", Vector2(1.0, 1.0), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)
	button.button_down.connect(func() -> void:
		var t := create_tween()
		t.tween_property(frame, "scale", Vector2(0.95, 0.95), 0.06)
	)
	button.button_up.connect(func() -> void:
		var t := create_tween()
		t.tween_property(frame, "scale", Vector2(1.0, 1.0), 0.1)
	)


func _play_sfx(sfx_name: String, volume_offset_db: float = 0.0) -> void:
	var manager: Node = get_tree().get_first_node_in_group("sfx_manager")
	if manager:
		manager.play_sfx(sfx_name, volume_offset_db)
