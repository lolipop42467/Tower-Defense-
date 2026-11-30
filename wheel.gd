extends Control

const TROOP_NAMES: Array[String] = [
	"Scout",
	"Ranger",
	"Heavy"
]

const TROOP_COLORS: Array[Color] = [
	Color(0.2, 0.55, 0.9),
	Color(0.2, 0.7, 0.35),
	Color(0.85, 0.25, 0.2)
]

const SPIN_SPEED: float = TAU * 2.0
const EXTRA_TURNS: int = 5

var is_spinning: bool = false

func _ready() -> void:
	resized.connect(_update_pivot)
	call_deferred("_update_pivot")
	queue_redraw()

func _update_pivot() -> void:
	pivot_offset = size / 2.0
	queue_redraw()

func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return

	var center := size / 2.0
	var radius := minf(size.x, size.y) * 0.46
	var slice_angle := TAU / float(TROOP_NAMES.size())
	var font := ThemeDB.fallback_font
	var font_size := 14

	for i in range(TROOP_NAMES.size()):
		var start_angle := -PI / 2.0 + float(i) * slice_angle
		var points := PackedVector2Array([center])

		for step in range(33):
			var part := float(step) / 32.0
			var angle := start_angle + slice_angle * part
			points.append(
				center + Vector2(cos(angle), sin(angle)) * radius
			)

		draw_colored_polygon(points, TROOP_COLORS[i])

		var middle_angle := start_angle + slice_angle * (float(i) + 0.5)
		var label_center := center + Vector2(
			cos(middle_angle),
			sin(middle_angle)
		) * radius * 0.58

		var troop_name := TROOP_NAMES[i]
		var text_width := font.get_string_size(
			troop_name,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size
		).x
		var baseline := label_center.y + font.get_ascent(font_size) * 0.5

		draw_string(
			font,
			Vector2(label_center.x - text_width / 2.0, baseline),
			troop_name,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			Color.WHITE
		)

	draw_circle(center, radius * 0.13, Color.WHITE)

func spin_to(winning_index: int) -> void:
	if is_spinning:
		return

	if winning_index < 0 or winning_index >= TROOP_NAMES.size():
		push_error("Wheel received an invalid winning index.")
		return

	# Wait for the Control to receive its final layout size.
	await get_tree().process_frame
	_update_pivot()

	is_spinning = true

	var slice_angle := TAU / float(TROOP_NAMES.size())
	var winner_center_angle := -PI / 2.0 + (
		float(winning_index) + 0.5
	) * slice_angle

	# Align the winning slice center with the pointer at the top.
	var desired_rotation := -PI / 2.0 - winner_center_angle
	var alignment_rotation := fposmod(
		desired_rotation - rotation,
		TAU
	)

	var remaining_rotation := TAU * EXTRA_TURNS + alignment_rotation

	while remaining_rotation > 0.0:
		await get_tree().process_frame

		var frame_delta := get_process_delta_time()
		var step := minf(SPIN_SPEED * frame_delta, remaining_rotation)

		rotation += step
		remaining_rotation -= step

	rotation = fposmod(rotation, TAU)
	is_spinning = false
