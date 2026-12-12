
extends Node2D

signal overheated

@export var bullet_scene: PackedScene

@onready var gun_pivot: Node2D = $GunPivot
@onready var muzzle: Marker2D = $GunPivot/Muzzle
@onready var shoot_timer: Timer = $ShootTimer
@onready var hp_bar: TextureProgressBar = $HPBar
@onready var heat_bar: TextureProgressBar = $HeatBar

var bullet_damage: int = 15
var max_hp: int = 100
var current_hp: int = 100

var heat_per_shot: float = 10.0
var cool_down_rate: float = 18.0

var heat: float = 0.0
var is_overheated: bool = false
var is_super_mode: bool = false
var is_auto_mode: bool = false
var hurt_sfx_cooldown: float = 0.0

func _ready() -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = current_hp

	heat_bar.min_value = 0.0
	heat_bar.max_value = 100.0
	heat_bar.step = 0.1
	heat_bar.value = 0.0
	
func _process(delta: float) -> void:
	if hurt_sfx_cooldown > 0.0:
		hurt_sfx_cooldown -= delta

	var target := get_nearest_enemy()

	if target != null:
		var target_angle := (target.global_position - gun_pivot.global_position).angle() + PI / 2.0
		gun_pivot.rotation = lerp_angle(gun_pivot.rotation, target_angle, 10.0 * delta)
	else:
		gun_pivot.rotation = lerp_angle(gun_pivot.rotation, 0.0, 5.0 * delta)

	if is_overheated:
		modulate = Color(1.0, 0.25, 0.25)
		heat = max(0.0, heat - (100.0 / 3.0) * delta)
	elif shoot_timer.paused:
		heat = max(0.0, heat - cool_down_rate * delta)

	heat = clamp(heat, 0.0, 100.0)
	heat_bar.value = heat

	if heat >= 100.0 and not is_overheated:
		start_burn_effect()

func take_damage(amount: int) -> void:
	if hurt_sfx_cooldown <= 0.0:
		var sfx = get_tree().current_scene.get_node_or_null("Audio/SfxHurt")

		if sfx:
			sfx.pitch_scale = randf_range(0.9, 1.1)
			sfx.play()

		hurt_sfx_cooldown = 0.15

	current_hp = max(0, current_hp - amount)
	hp_bar.value = current_hp

	modulate = Color.RED

	await get_tree().create_timer(0.1).timeout

	if is_instance_valid(self):
		modulate = Color(1.0, 0.25, 0.25) if is_overheated else Color.WHITE

func update_crank_power(power: float) -> void:
	if is_auto_mode:
		is_overheated = false
		heat = 0.0
		shoot_timer.paused = false
		shoot_timer.wait_time = 0.25
		return

	is_super_mode = (power >= 9.0 and not is_overheated)

	if is_overheated or power < 0.5:
		shoot_timer.paused = true
	else:
		shoot_timer.paused = false
		shoot_timer.wait_time = clamp(0.65 - (power * 0.055), 0.08, 0.65)

func start_burn_effect() -> void:
	is_overheated = true
	shoot_timer.paused = true
	modulate = Color(1.0, 0.25, 0.25)
	overheated.emit()

	var sfx = get_tree().current_scene.get_node_or_null("Audio/SfxOverheat")

	if sfx:
		sfx.play()

	await get_tree().create_timer(3.0).timeout

	if is_instance_valid(sfx):
		sfx.stop()

	if is_instance_valid(self):
		is_overheated = false
		heat = 0.0
		modulate = Color.WHITE

func get_nearest_enemy() -> Node2D:
	var enemies := get_tree().get_nodes_in_group("enemies")
	var nearest: Node2D = null
	var min_dist: float = INF

	for enemy in enemies:
		if enemy.global_position.y <= 20.0:
			continue

		var dist := global_position.distance_to(enemy.global_position)

		if dist < min_dist:
			min_dist = dist
			nearest = enemy

	return nearest

func _on_shoot_timer_timeout() -> void:
	if bullet_scene == null or is_overheated:
		return

	var sfx = get_tree().current_scene.get_node_or_null("Audio/SfxShoot")

	if sfx:
		sfx.pitch_scale = randf_range(0.92, 1.12)
		sfx.play()

	spawn_bullet(gun_pivot.global_rotation)
	heat += heat_per_shot

func spawn_bullet(rot: float) -> void:
	var bullet = bullet_scene.instantiate()
	bullet.global_position = muzzle.global_position
	bullet.global_rotation = rot
	bullet.damage = bullet_damage

	get_tree().current_scene.add_child(bullet)
