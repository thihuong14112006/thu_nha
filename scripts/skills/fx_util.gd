class_name FxUtil
extends RefCounted
## Pure geometry + CanvasItem helpers shared by the bespoke skill effects.
##
## RefCounted with only static methods: there is never anything to instantiate.

## A wobbly polyline from `from` to `to`: `segments` spans, up to `jitter` px of
## sideways offset (zero at both ends so the shape stays anchored).
static func jagged_line(
	from: Vector2, to: Vector2, segments: int, jitter: float, rng: RandomNumberGenerator
) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var span := to - from
	var n := maxi(segments, 1)
	var perp := Vector2(-span.y, span.x).normalized()
	for i in n + 1:
		var t := float(i) / float(n)
		pts.append(from + span * t + perp * rng.randf_range(-jitter, jitter) * sin(t * PI))
	return pts


## Unit circle polygon (radius 1) with `segments` sides, first point at angle 0.
## Scale the owning Polygon2D/Line2D by r to draw a circle of radius r.
static func unit_circle(segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(segments, 8)
	for i in n:
		var a := TAU * float(i) / float(n)
		pts.append(Vector2(cos(a), sin(a)))
	return pts


## A closed copy of a point list (repeat the first point at the end).
static func closed(points: PackedVector2Array) -> PackedVector2Array:
	var out := points.duplicate()
	if not out.is_empty():
		out.append(out[0])
	return out


## Build a rounded Line2D from a point list.
static func line(points: PackedVector2Array, width: float, color: Color) -> Line2D:
	var l := Line2D.new()
	l.points = points
	l.width = width
	l.default_color = color
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	l.antialiased = true
	return l


## Distance from `p` to the segment ab.
static func seg_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 <= 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Shortest distance from `p` to any segment of the polyline.
static func polyline_distance(p: Vector2, pts: PackedVector2Array) -> float:
	if pts.is_empty():
		return INF
	if pts.size() == 1:
		return p.distance_to(pts[0])
	var best := INF
	for i in pts.size() - 1:
		best = minf(best, seg_distance(p, pts[i], pts[i + 1]))
	return best


## A regular ring of `count` points at radius `r`, rotated by `phase`.
static func ring_points(count: int, r: float, phase := 0.0) -> PackedVector2Array:
	return ellipse_points(count, r, r, phase)


## A ring of `count` points on an ellipse (rx, ry), rotated by `phase`.
static func ellipse_points(count: int, rx: float, ry: float, phase := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(count, 3)
	for i in n:
		var a := phase + TAU * float(i) / float(n)
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## A flat triangular "shard" (ice spike / splinter), apex at the top.
static func shard_polygon(width: float, height: float) -> PackedVector2Array:
	var half := width * 0.5
	return PackedVector2Array([
		Vector2(0, -height), Vector2(half, 0), Vector2(half * 0.45, 0),
		Vector2(0, height * 0.12), Vector2(-half * 0.45, 0), Vector2(-half, 0),
	])
