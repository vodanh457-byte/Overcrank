
extends Node2D

@export var enemy_scene: PackedScene
@export var boss_scene: PackedScene

@export_group("Ảnh 3 Thẻ Bài Tự Vẽ")
@export var tex_damage: Texture2D
@export var tex_cooling: Texture2D
@export var tex_repair: Texture2D

@export_file("*.tscn") var main_menu_path: String = "res://main_menu.tscn"

@onready var score_label: Label = $UI/ScoreLabel
@onready var combo_label: Label = $UI/ComboLabel
@onready var combo_bar: ColorRect = $UI/ComboLabel/ComboBar
@onready var money_label: Label = $UI/MoneyLabel
@onready var wave_label: Label = $UI/WaveLabel
@onready var boss_hp_bar: ProgressBar = get_node_or_null("UI/BossHPBar")
@onready var victory_label: Label = get_node_or_null("WarningLayer/VictoryLabel")
@onready var return_label: Label = get_node_or_null("WarningLayer/ReturnLabel")

@onready var fake_win_label: Label = $WarningLayer/FakeWinLabel
@onready var red_flash: ColorRect = $WarningLayer/RedFlash
@onready var black_flash: ColorRect = $WarningLayer/BlackFlash

@onready var card_panel: Control = $UI/CardPanel
@onready var card_buttons: Array[TextureButton] = [
	$UI/CardPanel/Card1,
	$UI/CardPanel/Card2,
	$UI/CardPanel/Card3
]

var cost_damage: int = 50
var cost_cooling: int = 45
var cost_repair: int = 40

var cards_data: Array[Dictionary] = []
var card_target_y: Array[float] = []

@onready var end_panel: Panel = $UI/EndPanel
@onready var end_label: Label = $UI/EndPanel/EndLabel
@onready var npc_sprite: TextureRect = $UI/EndPanel/NPCSprite
@onready var npc_dialog_label: Label = $UI/EndPanel/DialogBox/NPCDialogLabel

@onready var player = $Gameplay/Player
@onready var crank = $Gameplay/Crank
@onready var turret = $Gameplay/Turret
@onready var spawn_timer: Timer = $Gameplay/SpawnTimer
@onready var wave_timer: Timer = $Gameplay/WaveTimer

@onready var sfx_alarm: AudioStreamPlayer = $Audio/SfxAlarm
@onready var sfx_boss_land: AudioStreamPlayer = $Audio/SfxBossLand
@onready var sfx_boss_roar: AudioStreamPlayer = $Audio/SfxBossRoar
@onready var sfx_click: AudioStreamPlayer = $Audio/SfxClick
@onready var sfx_buy: AudioStreamPlayer = $Audio/SfxBuy
@onready var sfx_victory: AudioStreamPlayer = get_node_or_null("Audio/SfxVictory")
@onready var sfx_gameover: AudioStreamPlayer = get_node_or_null("Audio/SfxGameOver")
@onready var bgm: AudioStreamPlayer = $Audio/BGM
@onready var boss_bgm: AudioStreamPlayer = $Audio/BossBGM

var score: int = 0
var money: int = 50

var combo_count: int = 0
var combo_timer: float = 0.0

var current_wave: int = 1
var max_waves: int = 10
var is_waiting_clear: bool = false
var is_boss_fight: bool = false
var can_return_to_menu: bool = false

var wave_label_original_pos: Vector2

func _ready() -> void:
	if return_label:
		return_label.visible = false
	
	if wave_label:
		wave_label_original_pos = wave_label.position
	
	if victory_label:
		victory_label.visible = false
	
	if boss_hp_bar: boss_hp_bar.visible = false

	card_panel.visible = false
	end_panel.visible = false
	combo_label.visible = false

	combo_bar.pivot_offset = combo_bar.size / 2.0
	spawn_timer.wait_time = 1.6

	card_panel.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	end_panel.process_mode = Node.PROCESS_MODE_WHEN_PAUSED

	cards_data = [
		{"id": "damage", "price": 50, "tex": tex_damage},
		{"id": "cooling", "price": 45, "tex": tex_cooling},
		{"id": "repair", "price": 40, "tex": tex_repair}
	]
	
	player.visible = false

	for i in range(3):
		var btn := card_buttons[i]

		card_target_y.append(btn.position.y)
		btn.pivot_offset = btn.size / 2.0

		if btn.has_node("PriceLabel"):
			btn.get_node("PriceLabel").mouse_filter = Control.MOUSE_FILTER_IGNORE

		btn.pressed.connect(try_buy_card.bind(i))
		btn.mouse_entered.connect(_on_card_hover.bind(i, true))
		btn.mouse_exited.connect(_on_card_hover.bind(i, false))

	if has_node("CardPanel/BtnSkip"):
		var btn_skip = $CardPanel/BtnSkip
		if not btn_skip.pressed.is_connected(start_next_wave):
			btn_skip.pressed.connect(start_next_wave)

	update_score_ui()
	update_money_ui()
	update_wave_ui()

	crank.overloaded.connect(_on_machine_penalty)
	turret.overheated.connect(_on_machine_penalty)

func _process(delta: float) -> void:
	if not is_instance_valid(turret) or turret.current_hp <= 0:
		if end_panel and not end_panel.visible:
			if card_panel: card_panel.visible = false
			show_end_screen("", Color.RED)
		return

	if not is_boss_fight and crank and turret:
		var active_power: float = crank.crank_power if crank.is_dragging else 0.0
		turret.update_crank_power(active_power)

	if combo_count > 0:
		combo_timer -= delta
		if combo_bar:
			combo_bar.scale.x = clampf(combo_timer / 3.0, 0.0, 1.0)

		if combo_timer <= 0.0:
			combo_count = 0
			if combo_label: combo_label.visible = false

	if not is_boss_fight and is_waiting_clear and get_tree().get_nodes_in_group("enemies").size() == 0:
		finish_wave_and_open_cards()

func update_score_ui() -> void:
	score_label.text = ("ĐIỂM: %d" if is_vi() else "SCORE: %d") % score
	
func update_money_ui() -> void:
	money_label.text = ("TIỀN: %d$" if is_vi() else "MONEY: %d$") % money

func update_wave_ui() -> void:
	if current_wave == max_waves:
		wave_label.text = ("ĐỢT %d / %d" if is_vi() else "WAVE %d / %d") % [current_wave, max_waves]
		wave_label.modulate = Color.RED
	else:
		wave_label.text = "WAVE %d / %d" % [current_wave, max_waves]
		wave_label.modulate = Color.WHITE

func add_money(amount: int) -> void:
	if current_wave >= max_waves:
		return
		
	money += amount
	update_money_ui()

func add_score(points: int) -> void:
	if is_boss_fight and points < 1000:
		return

	var bonus_points: int = combo_count * 10
	score += points + bonus_points
	update_score_ui()

	combo_count += 1
	combo_timer = 3.0

	if combo_count >= 2 and combo_label:
		combo_label.visible = true
		if combo_bar: combo_bar.scale.x = 1.0
		combo_label.text = "%dx COMBO!" % combo_count
		combo_label.modulate = Color.ORANGE_RED if combo_count >= 10 else Color.YELLOW

func _on_machine_penalty() -> void:
	turret.take_damage(5)

func _on_wave_timer_timeout() -> void:
	spawn_timer.stop()
	wave_timer.stop()
	is_waiting_clear = true

func finish_wave_and_open_cards() -> void:
	is_waiting_clear = false

	if current_wave >= 10:
		play_fake_win_and_boss_intro()
		return

	combo_count = 0
	if combo_label: combo_label.visible = false

	if card_panel:
		card_panel.visible = true
		get_tree().paused = true

	refresh_cards_ui()

	for i in range(3):
		var btn := card_buttons[i]
		btn.scale = Vector2.ONE
		btn.position.y = -450.0

		var tween := create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_interval(i * 0.12)
		tween.tween_property(btn, "position:y", card_target_y[i], 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func start_next_wave() -> void:
	if sfx_click: sfx_click.play()
	if card_panel: card_panel.visible = false
	get_tree().paused = false

	current_wave += 1
	update_wave_ui()

	if spawn_timer:
		spawn_timer.wait_time = max(0.3, 1.6 - (current_wave - 1) * 0.13)
		spawn_timer.start()
	if wave_timer:
		wave_timer.start()

func refresh_cards_ui() -> void:
	for i in range(3):
		var btn := card_buttons[i]
		var price: int = cards_data[i]["price"]

		if cards_data[i]["tex"] != null:
			btn.texture_normal = cards_data[i]["tex"]

		var price_label: Label = btn.get_node("PriceLabel")
		price_label.text = "%d$" % price

		if money < price:
			price_label.modulate = Color.RED
			btn.modulate = Color(0.5, 0.5, 0.5)
		else:
			price_label.modulate = Color.YELLOW
			btn.modulate = Color.WHITE

func _on_card_hover(index: int, is_hovering: bool) -> void:
	var btn := card_buttons[index]
	var target_scale := Vector2(1.1, 1.1) if is_hovering else Vector2.ONE

	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(btn, "scale", target_scale, 0.12).set_trans(Tween.TRANS_SINE)

func try_buy_card(index: int) -> void:
	var current_price: int = cards_data[index]["price"]

	if money < current_price:
		return

	money -= current_price
	update_money_ui()
	
	sfx_buy.play()

	cards_data[index]["price"] = current_price + 15

	match cards_data[index]["id"]:
		"damage":
			turret.bullet_damage += 12
			cost_damage += 20
		"repair":
			turret.max_hp += 20
			turret.current_hp = min(turret.max_hp, turret.current_hp + 35)
			turret.hp_bar.max_value = turret.max_hp
			turret.hp_bar.value = turret.current_hp
			cost_cooling += 20

		"cooling":
			turret.cool_down_rate += 10.0
			turret.heat_per_shot = max(4.0, turret.heat_per_shot - 1.2)
			cost_repair += 10

	refresh_cards_ui()

func _on_spawn_timer_timeout() -> void:
	if is_boss_fight or enemy_scene == null:
		return

	var spawn_count: int = 1 + int((current_wave - 1) / 3.0)
	var screen_width := get_viewport_rect().size.x

	for i in range(spawn_count):
		var enemy = enemy_scene.instantiate()
		var spawn_x := randf_range(50.0, screen_width - 50.0)
		var spawn_y := -30.0 - (i * 25.0)

		enemy.global_position = Vector2(spawn_x, spawn_y)
		enemy.target_pos = turret.global_position

		enemy.speed += (current_wave - 1) * 4.5
		enemy.hp += (current_wave - 1) * 8
		enemy.reward += (current_wave - 1) * 3

		add_child(enemy)

func show_end_screen(message: String, color: Color) -> void:
	if black_flash:
		black_flash.visible = false
		
	card_panel.visible = false
	end_panel.move_to_front()
	end_label.visible = true

	if message == "":
		end_label.text = ("THẤT BẠI!\nĐIỂM: %d" if is_vi() else "GAME OVER\nSCORE: %d") % score

	end_label.modulate = color
	end_panel.visible = true

	get_tree().paused = true

	if color == Color.RED:
		if bgm: bgm.stop()
		if boss_bgm: boss_bgm.stop()
		if sfx_gameover:
			sfx_gameover.play()
			
		npc_sprite.visible = true
		npc_dialog_label.visible = true

		var dialog_text := ""
		if is_boss_fight:
			var boss_quips_en := [
				"You survived 10 waves just to fold right at the finish line? Pathetic!",
				"Thought it was over at Wave 10? You weren't ready for the real deal!",
				"All that cranking, and you still couldn't handle a single boss?"
			]
			var boss_quips_vi := [
				"Sống sót qua 10 đợt chỉ để gục ngã ngay trước vạch đích thôi à? Thật thảm hại!",
				"Tưởng Wave 10 là hết rồi sao? Bạn chưa đủ trình cho màn thật sự đâu!",
				"Quay tay hăng hái thế mà vẫn không chịu nổi một con trùm à?"
			]
			dialog_text = boss_quips_vi.pick_random() if is_vi() else boss_quips_en.pick_random()
			
		elif current_wave == 10:
			var wave10_quips_en := [
				"Right at Wave 10?! You were literally one step away from winning!",
				"So close to the end, and your turret gives up now? How tragic!",
				"Choking at Wave 10... You didn't even get to see what comes next!"
			]
			var wave10_quips_vi := [
				"Gục ngã ngay tại Wave 10 luôn à?! Chỉ còn đúng một bước nữa là thắng rồi!",
				"Sắp tới đích rồi mà pháo lại nổ tung ngay lúc này sao? Đau thật đấy!",
				"Sảy chân ở Wave 10... Bạn còn chưa kịp thấy thứ gì đang chờ phía sau đâu!"
			]
			dialog_text = wave10_quips_vi.pick_random() if is_vi() else wave10_quips_en.pick_random()
			
		else:
			var early_quips_en := [
				"I just polished that barrel ten minutes ago! Look at it now...",
				"You didn't even make it to Wave 10? How pathetic!",
				"No refunds on the upgrade cards, by the way. Spin faster next time!"
			]
			var early_quips_vi := [
				"Tôi vừa mới đánh bóng cái nòng súng đó 10 phút trước đấy! Nhìn nó giờ xem...",
				"Chưa lết nổi tới Wave 10 mà đã gục rồi sao? Thật thảm hại!",
				"À nhân tiện, thẻ nâng cấp mua rồi miễn trả lại nhé. Lần tới quay tay nhanh hơn đi!"
			]
			dialog_text = early_quips_vi.pick_random() if is_vi() else early_quips_en.pick_random()
			
		npc_dialog_label.text = dialog_text
		fit_dialog_text(npc_dialog_label, 30, 20)
		npc_dialog_label.visible_ratio = 0.0

		var tween := create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(npc_dialog_label, "visible_ratio", 1.0, 0.8)
	else:
		npc_sprite.visible = false
		npc_dialog_label.visible = false
		
	if has_node("WarningLayer"):
		$WarningLayer.visible = false

func fit_dialog_text(label: Label, max_font_size: int = 24, min_font_size: int = 14) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	
	var current_size := max_font_size
	label.add_theme_font_size_override("font_size", current_size)
	
	while current_size > min_font_size and label.get_line_count() * label.get_line_height() > label.size.y:
		current_size -= 1
		label.add_theme_font_size_override("font_size", current_size)

func play_fake_win_and_boss_intro() -> void:
	is_boss_fight = true
	get_tree().paused = false

	if bgm and bgm.playing:
		var bgm_tween := create_tween()
		bgm_tween.tween_property(bgm, "volume_db", -40.0, 2.5)
		bgm_tween.finished.connect(func(): bgm.stop())

	if fake_win_label:
		fake_win_label.text = "CHIẾN THẮNG!" if is_vi() else "WINNER!"
		fake_win_label.modulate = Color.YELLOW
		fake_win_label.scale = Vector2.ONE
		fake_win_label.visible = true
		
		var screen_size := get_viewport_rect().size
		fake_win_label.position.x = (screen_size.x / 2.0) - (fake_win_label.size.x / 2.0)
		var target_y := (screen_size.y / 2.0) - (fake_win_label.size.y / 2.0) - 50.0
		fake_win_label.position.y = -150.0
		
		var win_tween := create_tween()
		win_tween.tween_property(fake_win_label, "position:y", target_y, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await win_tween.finished

	await get_tree().create_timer(1.8).timeout

	if sfx_alarm: sfx_alarm.play()
	if red_flash:
		red_flash.visible = true
		red_flash.size = get_viewport_rect().size
		red_flash.position = Vector2.ZERO
		red_flash.color = Color(1.0, 0.0, 0.0, 0.0)

	for i in range(4):
		if fake_win_label:
			var normal_win := "CHIẾN THẮNG?" if is_vi() else "WINNER?"
			fake_win_label.text = "ERR#R_404!" if i % 2 == 0 else normal_win
			fake_win_label.modulate = Color.RED
		if red_flash:
			var flash_tween := create_tween()
			flash_tween.tween_property(red_flash, "color:a", 0.4, 0.22)
			flash_tween.tween_property(red_flash, "color:a", 0.0, 0.22)
			await flash_tween.finished
		else:
			await get_tree().create_timer(0.44).timeout

	if sfx_alarm: sfx_alarm.stop()
	if red_flash: red_flash.visible = false

	var screen_bottom := get_viewport_rect().size.y + 400.0
	var falling_items: Array[Node] = [wave_label, crank, combo_label, fake_win_label]
	
	if turret and turret.heat_bar:
		falling_items.append(turret.heat_bar)

	for item in falling_items:
		if is_instance_valid(item) and item.visible:
			var fall_tween := create_tween().set_parallel(true)
			fall_tween.tween_property(item, "position:x", item.position.x + randf_range(-120.0, 120.0), 2.0)
			fall_tween.tween_property(item, "rotation", randf_range(-1.2, 1.2), 2.0)
			fall_tween.tween_property(item, "position:y", screen_bottom, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	await get_tree().create_timer(2.0).timeout

	for item in falling_items:
		if is_instance_valid(item):
			item.visible = false

	if black_flash:
		black_flash.visible = true
		black_flash.size = get_viewport_rect().size
		black_flash.position = Vector2.ZERO
		
		for i in range(3):
			black_flash.color = Color(0.0, 0.0, 0.0, 1.0)
			if sfx_click:
				sfx_click.pitch_scale = 0.7
				sfx_click.play()
			await get_tree().create_timer(0.09).timeout
			
			black_flash.color = Color(0.0, 0.0, 0.0, 0.0)
			await get_tree().create_timer(0.09).timeout
			
		black_flash.color = Color(0.0, 0.0, 0.0, 1.0)
		await get_tree().create_timer(0.35).timeout
		black_flash.color = Color(0.0, 0.0, 0.0, 0.0)
		black_flash.visible = false

	if turret:
		turret.set_process(false)
		turret.shoot_timer.stop()
	
	if player:
		player.visible = true
		player.set_physics_process(false)
		if turret: player.bullet_damage = turret.bullet_damage

	if boss_scene != null:
		var boss = boss_scene.instantiate()
		var target_pos := Vector2(get_viewport_rect().size.x / 2.0, 130.0)
		boss.global_position = Vector2(target_pos.x, -250.0)
		boss.boss_defeated.connect(on_boss_defeated)
		add_child(boss)

		var drop_tween := create_tween()
		drop_tween.tween_property(boss, "global_position", target_pos, 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		await drop_tween.finished

		if sfx_boss_land: sfx_boss_land.play()
		await shake_screen(18.0, 0.45)

		await get_tree().create_timer(0.3).timeout
		if sfx_boss_roar: sfx_boss_roar.play()
		await shake_screen(7.0, 0.8)

		if boss_bgm: boss_bgm.play()
		if boss.has_method("start_battle"):
			boss.start_battle()
		if player:
			player.bullet_damage = 15
			player.set_physics_process(true)

		if boss_hp_bar:
			boss_hp_bar.max_value = boss.max_hp
			boss_hp_bar.value = boss.current_hp
			boss_hp_bar.visible = true

		else:
			boss.set_process(true)
		if player: player.set_physics_process(true)
		
		if spawn_timer:
			spawn_timer.stop()
		if wave_timer:
			wave_timer.stop()
			
		black_flash.color = Color(0.0, 0.0, 0.0, 1.0)
		
		if wave_label:
			wave_label.position = wave_label_original_pos
			wave_label.rotation = 0.0
			wave_label.text = "WAVE 11 / 10"
			wave_label.modulate = Color.RED
			wave_label.visible = true

		await get_tree().create_timer(0.35).timeout
		black_flash.color = Color(0.0, 0.0, 0.0, 0.0)
		black_flash.visible = false

func shake_screen(intensity: float, duration: float) -> void:
	var original_pos := position
	var elapsed := 0.0
	while elapsed < duration:
		position = original_pos + Vector2(randf_range(-intensity, intensity), randf_range(-intensity, intensity))
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	position = original_pos

func _on_btn_restart_pressed() -> void:
	if sfx_click:
		sfx_click.play()
	get_tree().paused = false
	get_tree().reload_current_scene()

func spawn_boss_wave(count: int) -> void:
	if enemy_scene == null:
		return
	var screen_width := get_viewport_rect().size.x
	for i in range(count):
		var enemy = enemy_scene.instantiate()
		enemy.global_position = Vector2(randf_range(80.0, screen_width - 80.0), -30.0 - (i * 40.0))
		enemy.target_pos = turret.global_position
		enemy.speed = 95.0
		enemy.hp = 65
		add_child(enemy)

func on_boss_defeated() -> void:
	if player:
		player.visible = false
		player.set_physics_process(false)
		player.set_process(false)

	if boss_hp_bar:
		boss_hp_bar.visible = false
	if boss_bgm:
		boss_bgm.stop()
	if bgm:
		bgm.stop()

	if sfx_click:
		sfx_click.pitch_scale = 0.55
		sfx_click.play()

	if black_flash:
		black_flash.visible = true
		black_flash.size = get_viewport_rect().size
		black_flash.position = Vector2.ZERO
		black_flash.color = Color(0.0, 0.0, 0.0, 1.0)

	await get_tree().create_timer(1.5).timeout

	if victory_label:
		victory_label.move_to_front()
		victory_label.rotation = 0.0
		victory_label.position = Vector2.ZERO
		victory_label.size = get_viewport_rect().size
		victory_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		victory_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		victory_label.visible = true

		if sfx_victory:
			sfx_victory.play()

		victory_label.text = "CHIẾN THẮNG!" if is_vi() else "VICTORY!"
		victory_label.modulate = Color(1.0, 0.9, 0.2, 0.0)
		
		var fade_in := create_tween()
		fade_in.tween_property(victory_label, "modulate:a", 1.0, 0.5)
		await fade_in.finished

		await get_tree().create_timer(2.0).timeout

		var fade_out := create_tween()
		fade_out.tween_property(victory_label, "modulate:a", 0.0, 0.5)
		await fade_out.finished

		var score_title := "TỔNG ĐIỂM" if is_vi() else "FINAL SCORE"
		victory_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
		victory_label.text = "%s\n0" % score_title
		
		var count_duration := 2.2
		var elapsed := 0.0
		var tick_timer := 0.0
		
		while elapsed < count_duration:
			elapsed += get_process_delta_time()
			var progress := clampf(elapsed / count_duration, 0.0, 1.0)
			var eased_progress := 1.0 - pow(1.0 - progress, 3.0)
			var current_display_score := int(round(score * eased_progress))
			
			victory_label.text = "%s\n%d" % [score_title, current_display_score]
			
			tick_timer += get_process_delta_time()
			if tick_timer >= 0.07 and sfx_click:
				tick_timer = 0.0
				sfx_click.pitch_scale = randf_range(1.2, 1.5)
				sfx_click.play()
				
			await get_tree().process_frame

		victory_label.text = "%s\n%d" % [score_title, score]
		if sfx_click:
			sfx_click.pitch_scale = 1.8
			sfx_click.play()

		await get_tree().create_timer(0.6).timeout
		if return_label:
			return_label.move_to_front()
			var screen_size := get_viewport_rect().size
			return_label.size = Vector2(screen_size.x, 60.0)
			return_label.position = Vector2(0.0, screen_size.y - 120.0)
			return_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			return_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			
			return_label.text = "Nhấp chuột bất kỳ đâu để về Menu" if is_vi() else "Click anywhere to return to Menu"
			return_label.visible = true
			return_label.modulate = Color(1.0, 1.0, 1.0, 0.0)
			
			var prompt_tween := create_tween()
			prompt_tween.tween_property(return_label, "modulate:a", 1.0, 0.5)
		
		can_return_to_menu = true

func save_progress_to_slot() -> void:
	if not Engine.has_meta("active_save_slot"):
		return
	var slot_idx: int = Engine.get_meta("active_save_slot")
	var save_path := "user://save_slots.json"
	if not FileAccess.file_exists(save_path):
		return
		
	var file := FileAccess.open(save_path, FileAccess.READ)
	var slots = JSON.parse_string(file.get_as_text())
	if slots is Array and slot_idx < slots.size():
		if score > int(slots[slot_idx]["high_score"]):
			slots[slot_idx]["high_score"] = score
		var reached_wave := 11 if is_boss_fight else current_wave
		if reached_wave > int(slots[slot_idx]["max_wave"]):
			slots[slot_idx]["max_wave"] = reached_wave
			
		var out_file := FileAccess.open(save_path, FileAccess.WRITE)
		out_file.store_string(JSON.stringify(slots))

func is_vi() -> bool:
	return Engine.has_meta("lang") and Engine.get_meta("lang") == "vi"
	
func _input(event: InputEvent) -> void:
	if can_return_to_menu:
		if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or event.is_action_pressed("ui_accept"):
			can_return_to_menu = false
			if sfx_click:
				sfx_click.pitch_scale = 1.0
				sfx_click.play()
			get_tree().paused = false
			
			var menu_scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
			if menu_scene != "" and ResourceLoader.exists(menu_scene):
				get_tree().change_scene_to_file(menu_scene)
			else:
				get_tree().reload_current_scene()

func _on_btn_next_wave_pressed() -> void:
	if sfx_click:
		sfx_click.play()
	if card_panel:
		card_panel.visible = false
	get_tree().paused = false
	current_wave += 1
	update_wave_ui()
	if spawn_timer: spawn_timer.start()
	if wave_timer: wave_timer.start()
