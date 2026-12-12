extends Area2D

var speed: float = 85.0
var hp: int = 30
var damage: int = 12
var reward: int = 15
var attack_cooldown: float = 1.0
var target_pos: Vector2 = Vector2(500, 620)

var is_attacking: bool = false
var is_dead: bool = false

var target_turret: Node2D = null
var attack_timer: float = 0.0

func _ready() -> void:
	add_to_group("enemies")

func _process(delta: float) -> void:
	if not is_attacking:
		var direction := (target_pos - global_position).normalized()
		global_position += direction * speed * delta
	else:
		attack_timer -= delta

		if attack_timer <= 0.0:
			attack_turret()
			attack_timer = attack_cooldown

func attack_turret() -> void:
	if is_instance_valid(target_turret) and target_turret.has_method("take_damage"):
		var original_pos := global_position
		global_position += Vector2(0, 15)

		target_turret.take_damage(damage)

		await get_tree().create_timer(0.1).timeout

		if is_instance_valid(self):
			global_position = original_pos

func take_damage(amount: int) -> void:
	if is_dead:
		return

	hp -= amount

	if hp <= 0:
		is_dead = true

		var main_node = get_tree().current_scene

		if main_node:
			if main_node.has_method("add_money"):
				main_node.add_money(reward)

			if main_node.has_method("add_score"):
				main_node.add_score(100)

		queue_free()
		return

	modulate = Color.RED
	await get_tree().create_timer(0.08).timeout

	if is_instance_valid(self):
		modulate = Color.WHITE

func _on_area_entered(area: Area2D) -> void:
	if "damage" in area and not area.is_in_group("enemies"):
		take_damage(area.damage)
		area.queue_free()

	elif area.name == "Hitbox":
		is_attacking = true
		target_turret = area.get_parent()
		attack_timer = 0.2
