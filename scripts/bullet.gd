extends Area2D

var speed: float = 800.0
var damage: int = 10

func _process(delta: float) -> void:
	position += -transform.y * speed * delta

	if position.x < -100 or position.x > 1400 or position.y < -100 or position.y > 800:
		queue_free()

func _on_area_entered(area: Area2D) -> void:
	if area.has_method("take_damage"):
		area.take_damage(damage)
		queue_free()
