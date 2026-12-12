
extends Control

@export_file("*.tscn") var main_game_path: String = "res://main.tscn"

@onready var play_btn: Button = get_node_or_null("VBoxContainer/PlayBtn")
@onready var settings_btn: Button = get_node_or_null("VBoxContainer/SettingsBtn")
@onready var settings_panel: Panel = get_node_or_null("SettingsPanel")
@onready var volume_slider: HSlider = get_node_or_null("SettingsPanel/VolumeSlider")
@onready var lang_btn: Button = get_node_or_null("SettingsPanel/LangBtn")
@onready var close_settings_btn: Button = get_node_or_null("SettingsPanel/CloseSettingsBtn")

@onready var menu_bgm: AudioStreamPlayer = get_node_or_null("MenuBGM")
@onready var sfx_click: AudioStreamPlayer = get_node_or_null("SfxClick")

var current_lang: String = "en"

func _ready() -> void:
	if Engine.has_meta("lang"):
		current_lang = Engine.get_meta("lang")
	else:
		Engine.set_meta("lang", "en")

	if settings_panel:
		settings_panel.visible = false

	if play_btn:
		play_btn.pressed.connect(_on_play_pressed)

	if settings_btn:
		settings_btn.pressed.connect(_on_settings_pressed)

	if close_settings_btn:
		close_settings_btn.pressed.connect(_on_close_settings_pressed)

	if lang_btn:
		lang_btn.pressed.connect(_on_lang_pressed)

	if volume_slider:
		volume_slider.min_value = 0.0
		volume_slider.max_value = 1.0
		volume_slider.step = 0.01

		if AudioServer.is_bus_mute(0):
			volume_slider.value = 0.0
		else:
			volume_slider.value = clampf(
				db_to_linear(AudioServer.get_bus_volume_db(0)),
				0.0,
				1.0
			)

		volume_slider.value_changed.connect(_on_volume_changed)

	update_menu_texts()

func _on_lang_pressed() -> void:
	if sfx_click:
		sfx_click.play()

	current_lang = "vi" if current_lang == "en" else "en"
	Engine.set_meta("lang", current_lang)

	update_menu_texts()

func update_menu_texts() -> void:
	if current_lang == "vi":
		if play_btn:
			play_btn.text = "CHƠI NGAY"

		if settings_btn:
			settings_btn.text = "CÀI ĐẶT"

		if lang_btn:
			lang_btn.text = "NGÔN NGỮ: TIẾNG VIỆT"

		if close_settings_btn:
			close_settings_btn.text = "ĐÓNG"
	else:
		if play_btn:
			play_btn.text = "PLAY"

		if settings_btn:
			settings_btn.text = "SETTINGS"

		if lang_btn:
			lang_btn.text = "LANGUAGE: ENGLISH"

		if close_settings_btn:
			close_settings_btn.text = "CLOSE"

	if lang_btn and settings_panel:
		lang_btn.reset_size()
		lang_btn.position.x = (settings_panel.size.x - lang_btn.size.x) / 2.0

func _on_play_pressed() -> void:
	if sfx_click:
		sfx_click.play()
		await get_tree().create_timer(0.12).timeout

	if ResourceLoader.exists(main_game_path):
		get_tree().change_scene_to_file(main_game_path)

func _on_settings_pressed() -> void:
	if sfx_click:
		sfx_click.play()

	if settings_panel:
		settings_panel.visible = true

func _on_close_settings_pressed() -> void:
	if sfx_click:
		sfx_click.play()

	if settings_panel:
		settings_panel.visible = false

func _on_volume_changed(value: float) -> void:
	if value <= 0.001:
		AudioServer.set_bus_mute(0, true)
	else:
		AudioServer.set_bus_mute(0, false)
		AudioServer.set_bus_volume_db(0, linear_to_db(value))
