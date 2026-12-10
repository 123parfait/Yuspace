extends Control

const GRID_SPACING := 32.0
const GRID_ORIGIN := Vector2.ZERO
const MAGNET_RADIUS := 8.0
const WIDGET_GAP := 12.0
var widget_snapping := true
var guides: Array[Line2D] = []


func _ready() -> void:
	ThemeManager.theme_changed.connect(queue_redraw)
	for axis in 2:
		var line := Line2D.new()
		line.width = 1
		line.default_color = Color("#b7b4fc")
		line.z_index = 10
		line.hide()
		add_child(line)
		guides.append(line)


func clear_guides() -> void:
	for line in guides:
		line.hide()


# During a move, value is the leading edge. During a resize it is the
# moving edge. Every candidate is expressed in workspace coordinates.
func resolve_axis(frame: Control, axis: int, value: float, lower: float, upper: float, moving: bool, raw: Rect2, use_grid: bool) -> float:
	var line := guides[axis]
	line.hide()
	var best_distance := INF
	var best := value
	var guide := 0.0
	if widget_snapping:
		for peer in get_parent().get_children():
			if peer == frame or not peer.is_in_group("widgets"):
				continue
			var rect: Rect2 = peer.get_rect()
			var start := rect.position[axis]
			var end := rect.end[axis]
			var span := raw.size[axis]
			# Each pair stores a legal frame coordinate and its visible guide.
			var candidates := [Vector2(start, start), Vector2(end, end)]
			if moving:
				candidates.append(Vector2(end - span, end))
				candidates.append(Vector2(start - span, start))
				var center := rect.get_center()[axis]
				candidates.append(Vector2(center - span * 0.5, center))
				var cross := 1 - axis
				if raw.position[cross] < rect.end[cross] and raw.end[cross] > rect.position[cross]:
					candidates.append(Vector2(end + WIDGET_GAP, end + WIDGET_GAP))
					candidates.append(Vector2(start - WIDGET_GAP - span, start - WIDGET_GAP))
			for candidate: Vector2 in candidates:
				var distance := absf(candidate.x - value)
				if candidate.x >= lower and candidate.x <= upper and distance <= MAGNET_RADIUS and distance < best_distance:
					best_distance = distance
					best = candidate.x
					guide = candidate.y
	if best_distance != INF:
		if axis == 0:
			line.points = PackedVector2Array([Vector2(guide, 0), Vector2(guide, size.y)])
		else:
			line.points = PackedVector2Array([Vector2(0, guide), Vector2(size.x, guide)])
		line.show()
		return best
	if use_grid:
		return snap_axis(value, lower, upper, GRID_ORIGIN[axis])
	return clampf(value, lower, upper)


func _draw() -> void:
	var grid_color := ThemeManager.readable_color(Color(ThemeManager.values.colors.text), Color(ThemeManager.values.colors.app_background))
	grid_color.a = 0.12
	var x := GRID_ORIGIN.x
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), grid_color)
		x += GRID_SPACING
	var y := GRID_ORIGIN.y
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), grid_color)
		y += GRID_SPACING


func snap_axis(value: float, lower: float, upper: float, origin: float) -> float:
	if upper < lower:
		return lower
	var first := ceilf((lower - origin) / GRID_SPACING)
	var last := floorf((upper - origin) / GRID_SPACING)
	if first > last:
		return clampf(value, lower, upper)
	var index := clampf(roundf((value - origin) / GRID_SPACING), first, last)
	return origin + index * GRID_SPACING


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
