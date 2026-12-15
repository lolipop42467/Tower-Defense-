extends Control

var range_center: Vector2 = Vector2.ZERO
var range_radius: float = 0.0
var range_visible: bool = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_range(screen_position: Vector2, radius: float) -> void:
	range_center = screen_position
	range_radius = radius
	range_visible = true
	queue_redraw()

func hide_range() -> void:
	range_visible = false
	queue_redraw()

func _draw() -> void:
	if not range_visible:
		return

	draw_circle(range_center, range_radius, Color(0.2, 0.8, 1.0, 0.10))
	draw_arc(
		range_center,
		range_radius,
		0.0,
		TAU,
		96,
		Color(0.2, 0.8, 1.0, 0.8),
		2.0
	)
