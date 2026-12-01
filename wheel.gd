extends Control

# These names and weights must match main.gd.
const TROOP_NAMES: Array[String] = [
	"Scout",
	"Ninja",
	"Brute",
	"Sniper",
	"The Ruler"
]

# Total weight: 10,000. The Ruler is a 1-in-10,000 spin.
const TROOP_WEIGHTS: Array[int] = [
	5500,
	2500,
	1200,
	799,
	1
]

const TROOP_COLORS: Array[Color] = [
	Color(0.2, 0.55, 0.9),
	Color(0.2, 0.7, 0.35),
	Color(0.85, 0.25, 0.2),
	Color(0.55, 0.35, 0.85),
	Color(1.0, 0.85, 0.1)
]

const SPIN_SPEED: float = TAU * 2.0
const EXTRA_TURNS: int = 5

var is_spinning := false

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
	var total_weight := 0

	for weight in TROOP_WEIGHTS:
		total_weight += weight

	var font := ThemeDB.fallback_font
	var angle := -PI / 2.0

	for i in range(TROOP_NAMES.size()):
		var slice_angle := TAU * float(TROOP_WEIGHTS[i]) / float(total_weight)
		var points := PackedVector2Array([center])

		for step in range(25):
			var part := float(step) / 24.0
			var edge_angle := angle + slice_angle * part
			points.append(
				center + Vector2(cos(edge_angle), sin(edge_angle)) * radius
			)

		draw_colored_polygon(points, TROOP_COLORS[i])

		# Tiny-probability wedges are too narrow to fit a readable label.
		if slice_angle >= 0.35:
			var middle_angle := angle + slice_angle * 0.5
			var label_center := center + Vector2(
				cos(middle_angle),
				sin(middle_angle)
			) * radius * 0.56

			var font_size := 14 if slice_angle >= 0.7 else 10
			var text := TROOP_NAMES[i]
			var baseline := label_center.y + font.get_ascent(font_size) * 0.5

			draw_string(
				font,
				Vector2(label_center.x - 35.0, baseline),
				text,
				HORIZONTAL_ALIGNMENT_CENTER,
				70.0,
				font_size,
				Color.WHITE
			)

		draw_line(
			center,
			center + Vector2(cos(angle), sin(angle)) * radius,
			Color.WHITE,
			2.0
		)

		angle += slice_angle

	draw_circle(center, radius * 0.12, Color.WHITE)

func spin_to(winning_index: int) -> void:
	if is_spinning:
		return

	if winning_index < 0 or winning_index >= TROOP_NAMES.size():
		push_error("Wheel received an invalid winning index.")
		return

	await get_tree().process_frame
	_update_pivot()
	is_spinning = true

	var total_weight := 0
	for weight in TROOP_WEIGHTS:
		total_weight += weight

	var angle_before_winner := 0.0
	for i in range(winning_index):
		angle_before_winner += (
			TAU * float(TROOP_WEIGHTS[i]) / float(total_weight)
		)

	var winning_slice_angle := (
		TAU * float(TROOP_WEIGHTS[winning_index]) / float(total_weight)
	)
	var winning_center_angle := -PI / 2.0 + angle_before_winner + winning_slice_angle * 0.5

	# Rotate the winning slice center under the fixed pointer at the top.
	var desired_rotation := -PI / 2.0 - winning_center_angle
	var alignment := fposmod(desired_rotation - rotation, TAU)
	var remaining_rotation := TAU * EXTRA_TURNS + alignment

	while remaining_rotation > 0.0:
		await get_tree().process_frame
		var step := minf(SPIN_SPEED * get_process_delta_time(), remaining_rotation)
		rotation += step
		remaining_rotation -= step

	rotation = fposmod(rotation, TAU)
	is_spinning = false
