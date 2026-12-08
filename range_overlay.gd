extends Control

var circle_center := Vector2.ZERO
var circle_radius := 0.0
var range_visible := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func show_range(center: Vector2, radius: float) -> void:
	circle_center = center
	circle_radius = radius
	range_visible = true
	queue_redraw()

func hide_range() -> void:
	range_visible = false
	queue_redraw()

func _draw() -> void:
	if not range_visible:
		return

	draw_arc(
		circle_center,
		circle_radius,
		0.0,
		TAU,
		128,
		Color(0.25, 0.8, 1.0, 0.9),
		4.0,
		true
	)
