extends Node2D

signal overloaded

@onready var pivot: Node2D = $Pivot
@onready var needle: Sprite2D = $GaugeBg/Needle

var accumulated_angle: float = 0.0
var last_pivot_rot: float = 0.0

var crank_power: float = 0.0
var is_dragging: bool = false
var last_mouse_angle: float = 0.0
var is_overloaded: bool = false

func _input(event: InputEvent) -> void:
	if not visible:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if get_global_mouse_position().x > 640.0 and not is_overloaded:
			is_dragging = true
			last_mouse_angle = (get_global_mouse_position() - pivot.global_position).angle()

func _process(delta: float) -> void:
	var sfx = get_tree().current_scene.get_node_or_null("Audio/SfxCrank")

	if not visible:
		is_dragging = false

		if sfx:
			sfx.stop()

		return

	if is_dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		is_dragging = false

	if is_dragging and not is_overloaded:
		var current_angle := (get_global_mouse_position() - pivot.global_position).angle()
		var angle_diff := angle_difference(last_mouse_angle, current_angle)

		if angle_diff > 0:
			crank_power = clamp(crank_power + (angle_diff / TAU) * 1.8, 0.0, 11.0)
		else:
			crank_power = max(0.0, crank_power - 0.8 * delta)

		last_mouse_angle = current_angle
	else:
		var drain_speed := 3.5 if is_overloaded else 1.8
		crank_power = max(0.0, crank_power - drain_speed * delta)

		if crank_power == 0.0:
			is_overloaded = false

	if crank_power >= 11.0 and not is_overloaded:
		is_overloaded = true
		is_dragging = false
		overloaded.emit()

	var new_rot := (crank_power / 1.8) * TAU
	pivot.rotation = new_rot
	needle.rotation_degrees = lerpf(-90.0, 90.0, crank_power / 11.0)

	var rot_delta := new_rot - last_pivot_rot
	last_pivot_rot = new_rot

	if absf(rot_delta) > 0.0001:
		accumulated_angle += absf(rot_delta)

		if accumulated_angle >= PI / 4.0:
			accumulated_angle = 0.0
			var is_rewinding := rot_delta < 0
			play_crank_sound(sfx, is_rewinding)
	else:
		accumulated_angle = 0.0

func play_crank_sound(sfx: AudioStreamPlayer, is_rewinding: bool) -> void:
	if sfx:
		if is_rewinding:
			sfx.pitch_scale = randf_range(0.75, 0.85)
		else:
			sfx.pitch_scale = randf_range(0.95, 1.15)

		sfx.play(0.05)
