
extends Area2D

signal boss_defeated

@export var boss_bullet_scene: PackedScene

@onready var body_sprite: Sprite2D = get_node_or_null("BodySprite")
@onready var cannons_pivot: Node2D = get_node_or_null("CannonsPivot")
@onready var boss_hp_bar: ProgressBar = get_node_or_null("UI/BossHPBar")

var max_hp: int = 1000
var current_hp: int = 1000

var state: String = "intro"
var current_skill: int = 1
var skill_timer: float = 0.0
var shoot_cooldown: float = 0.0
var gatling_index: int = 0
var summon_delay: float = 0.0

var cannon_muzzles: Array[Marker2D] = []
var cannon_orbit_radius: float = 80.0
var cannon_rotate_speed: float = 1.8

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	setup_8_muzzles()
	set_process(false)

func start_battle() -> void:
	set_process(true)
	start_skill(1)

func setup_8_muzzles() -> void:
	if cannons_pivot == null:
		return

	for i in range(8):
		var angle := i * (TAU / 8.0)
		var muzzle := Marker2D.new()
		muzzle.position = Vector2.RIGHT.rotated(angle) * cannon_orbit_radius
		cannons_pivot.add_child(muzzle)
		cannon_muzzles.append(muzzle)

func start_skill(skill_num: int) -> void:
	state = "attack"
	modulate = Color.WHITE
	current_skill = skill_num
	shoot_cooldown = 0.4

	match current_skill:
		1:
			skill_timer = 3.0
			cannon_rotate_speed = 1.6
		2:
			skill_timer = 2.8
			cannon_rotate_speed = 4.0
		3:
			skill_timer = 2.5
			cannon_rotate_speed = 0.0

func start_summon_phase() -> void:
	state = "summon"
	modulate = Color(0.4, 0.8, 1.0)
	summon_delay = 0.8

	var main_scene = get_tree().current_scene
	if main_scene and main_scene.has_method("spawn_boss_wave"):
		main_scene.spawn_boss_wave(4)

func start_stun_phase() -> void:
	state = "stun"
	modulate = Color(0.5, 0.5, 0.5)

	await get_tree().create_timer(4.0).timeout

	if is_instance_valid(self) and state == "stun":
		start_skill(1)

func _process(delta: float) -> void:
	if state == "intro" or state == "stun":
		return

	if state == "summon":
		if cannons_pivot:
			cannons_pivot.rotation += 1.2 * delta

		if body_sprite:
			body_sprite.rotation = sin(Time.get_ticks_msec() * 0.005) * 0.15

		position.x += sin(Time.get_ticks_msec() * 0.0025) * 100.0 * delta

		if summon_delay > 0.0:
			summon_delay -= delta
			return

		var minions_alive := 0

		for node in get_tree().get_nodes_in_group("enemies"):
			if node != self:
				minions_alive += 1

		if minions_alive == 0:
			start_stun_phase()

		return

	if body_sprite:
		body_sprite.rotation = sin(Time.get_ticks_msec() * 0.005) * 0.15

	var move_speed := 180.0 if current_skill == 2 else 100.0
	position.x += sin(Time.get_ticks_msec() * 0.0025) * move_speed * delta

	skill_timer -= delta

	if skill_timer <= 0.0:
		if current_skill < 3:
			start_skill(current_skill + 1)
		else:
			start_summon_phase()

		return

	shoot_cooldown -= delta

	match current_skill:
		1:
			if cannons_pivot:
				cannons_pivot.rotation += cannon_rotate_speed * delta

			if shoot_cooldown <= 0.0:
				shoot_cooldown = 0.95
				cast_skill_1_spiral()

		2:
			if cannons_pivot:
				cannons_pivot.rotation += cannon_rotate_speed * delta

			if shoot_cooldown <= 0.0:
				shoot_cooldown = 0.14
				cast_skill_2_gatling()

		3:
			var player: Node2D = get_tree().current_scene.get_node_or_null("Gameplay/Player")

			if player and cannons_pivot:
				var target_angle: float = (player.global_position - global_position).angle()
				cannons_pivot.rotation = lerp_angle(
					cannons_pivot.rotation,
					target_angle,
					8.0 * delta
				)

			if shoot_cooldown <= 0.0:
				shoot_cooldown = 0.9
				cast_skill_3_shotgun(player)

func cast_skill_1_spiral() -> void:
	if boss_bullet_scene == null:
		return

	for muzzle in cannon_muzzles:
		spawn_boss_bullet(
			muzzle.global_position,
			(muzzle.global_position - global_position).normalized(),
			220.0
		)

func cast_skill_2_gatling() -> void:
	if boss_bullet_scene == null or cannon_muzzles.is_empty():
		return

	var m1 := cannon_muzzles[gatling_index % 8]
	var m2 := cannon_muzzles[(gatling_index + 4) % 8]

	spawn_boss_bullet(
		m1.global_position,
		(m1.global_position - global_position).normalized(),
		260.0
	)

	spawn_boss_bullet(
		m2.global_position,
		(m2.global_position - global_position).normalized(),
		260.0
	)

	gatling_index += 1

func cast_skill_3_shotgun(player: Node2D) -> void:
	if boss_bullet_scene == null or cannon_muzzles.is_empty():
		return

	var front_muzzle := cannon_muzzles[0]
	var base_dir := Vector2.DOWN

	if player:
		base_dir = (player.global_position - front_muzzle.global_position).normalized()

	for deg in [-24.0, -12.0, 0.0, 12.0, 24.0]:
		spawn_boss_bullet(
			front_muzzle.global_position,
			base_dir.rotated(deg_to_rad(deg)),
			290.0
		)

func spawn_boss_bullet(pos: Vector2, dir: Vector2, spd: float) -> void:
	var bullet = boss_bullet_scene.instantiate()
	bullet.global_position = pos
	bullet.direction = dir
	bullet.speed = spd
	get_parent().add_child(bullet)

func take_damage(amount: int) -> void:
	if state != "stun":
		modulate = Color(0.8, 0.9, 1.0)

		await get_tree().create_timer(0.05).timeout

		if is_instance_valid(self) and state != "stun":
			modulate = Color(0.4, 0.8, 1.0) if state == "summon" else Color.WHITE

		return

	current_hp = max(0, current_hp - amount)

	var hp_bar = get_tree().current_scene.get_node_or_null("UI/BossHPBar")

	if hp_bar:
		hp_bar.value = current_hp

	modulate = Color.RED

	await get_tree().create_timer(0.1).timeout

	if is_instance_valid(self):
		modulate = Color(0.5, 0.5, 0.5) if state == "stun" else Color.WHITE

	if current_hp <= 0:
		if hp_bar:
			hp_bar.visible = false

		boss_defeated.emit()
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and state == "stun":
		take_damage(100)
		body.global_position.y += 150.0
		start_skill(1)
