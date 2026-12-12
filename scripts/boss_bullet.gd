extends Area2D

var direction: Vector2 = Vector2.DOWN
var speed: float = 240.0
var damage: int = 12

func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	position += direction * speed * delta

	if position.y > 1000 or position.y < -300 or position.x < -300 or position.x > 1600:
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.take_damage(damage)

		queue_free()
