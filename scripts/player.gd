
extends CharacterBody2D

@export var bullet_scene: PackedScene

@onready var gun_pivot: Node2D = get_node_or_null("GunPivot")
@onready var gun_sprite: Sprite2D = get_node_or_null("GunPivot/GunSprite")
@onready var muzzle: Marker2D = get_node_or_null("GunPivot/Muzzle")

var speed: float = 290.0
var bullet_damage: int = 15
var is_invincible: bool = false
var fire_cooldown: float = 0.0

func _ready() -> void:
	add_to_group("player")

func _physics_process(delta: float) -> void:
	if not visible:
		return

	var x := 0.0

	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		x -= 1.0

	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		x += 1.0

	var y := 0.0

	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		y -= 1.0

	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		y += 1.0

	velocity = Vector2(x, y).normalized() * speed
	move_and_slide()

	var screen_size := get_viewport_rect().size

	global_position.x = clampf(global_position.x, 30.0, screen_size.x - 30.0)
	global_position.y = clampf(global_position.y, 260.0, screen_size.y - 30.0)

	if gun_pivot:
		var mouse_pos := get_global_mouse_position()
		gun_pivot.look_at(mouse_pos)

		if gun_sprite:
			gun_sprite.flip_v = (mouse_pos.x < global_position.x)

	if fire_cooldown > 0.0:
		fire_cooldown -= delta

	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and fire_cooldown <= 0.0:
		shoot()
		fire_cooldown = 0.22

func shoot() -> void:
	if bullet_scene == null:
		print("LỖI: Chưa kéo thả file bullet.tscn vào ô Bullet Scene của Player!")
		return

	var sfx = get_tree().current_scene.get_node_or_null("Audio/SfxShoot")

	if sfx:
		sfx.pitch_scale = randf_range(0.95, 1.15)
		sfx.play()

	var spawn_pos := muzzle.global_position if muzzle else global_position
	var shoot_angle := (get_global_mouse_position() - spawn_pos).angle() + PI / 2.0

	var bullet = bullet_scene.instantiate()
	bullet.global_position = spawn_pos
	bullet.global_rotation = shoot_angle
	bullet.damage = bullet_damage

	get_tree().current_scene.add_child(bullet)

func take_damage(amount: int) -> void:
	if is_invincible:
		return

	var sfx = get_tree().current_scene.get_node_or_null("Audio/SfxHurt")

	if sfx:
		sfx.pitch_scale = randf_range(0.9, 1.1)
		sfx.play()

	var turret = get_tree().current_scene.get_node_or_null("Gameplay/Turret")

	if turret and turret.has_method("take_damage"):
		turret.take_damage(amount)

	is_invincible = true
	modulate = Color(1.0, 0.3, 0.3, 0.5)

	await get_tree().create_timer(0.7).timeout

	if is_instance_valid(self):
		is_invincible = false
		modulate = Color.WHITE
