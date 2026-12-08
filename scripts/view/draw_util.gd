extends RefCounted
## Pomocnicze funkcje rysowania (grafika tymczasowa, rysowana kodem).


static func ellipse(ci: CanvasItem, center: Vector2, radius: Vector2, color: Color, segments: int = 20) -> void:
	var pts := PackedVector2Array()
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	ci.draw_colored_polygon(pts, color)


static func star_points(center: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var r := outer if i % 2 == 0 else inner
		var a := -PI / 2.0 + PI * float(i) / 5.0
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts


static func color_of(v: Variant, fallback: Color) -> Color:
	if typeof(v) == TYPE_STRING and Color.html_is_valid(v):
		return Color.html(v)
	return fallback
