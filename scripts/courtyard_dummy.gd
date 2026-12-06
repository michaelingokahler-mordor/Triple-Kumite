extends RefCounted

const Court = preload("res://scripts/courtyard.gd")
const ATLAS = preload("res://assets/courtyard-obstacles-b.png")
const BASE := Rect2(121, 465, 381, 143)
const WOOD := Rect2(325, 254, 52, 167)
const BAND := Rect2(313, 113, 66, 23)
const BOSS := Rect2(270, 155, 88, 88)
const CAP := Rect2(246, 30, 138, 13)
const RADIUS := 9.0
const TOP := -23.0
const BOTTOM := 41.0
const DEPTH_SLOPE := 0.28
const PIVOT := Vector2(Court.DUMMY_X, Court.FLOOR - 49)

# Local X points along the padded arm, local Z toward the viewer at angle zero.
# Keep the depth for face ordering. Only the stationary plinth is a flat sprite.
static func arm_point(point: Vector3, angle: float) -> Vector3:
	var across := point.x * cos(angle) + point.z * sin(angle)
	var depth := -point.x * sin(angle) + point.z * cos(angle)
	return Vector3(PIVOT.x + across, PIVOT.y + point.y + depth * DEPTH_SLOPE, depth)

static func screen(p: Vector3) -> Vector2:
	return Vector2(p.x, p.y)

static func cylinder_point(azimuth: float, y: float, radius: float) -> Vector2:
	return PIVOT + Vector2(radius * sin(azimuth), y + radius * cos(azimuth) * DEPTH_SLOPE)

# Clip each piece of the cylindrical texture to the visible half of the bole.
# The UVs stay on the timber while the light stays on the courtyard's sunward side.
static func surface(v: Node2D, angle: float, first: float, last: float,
		top: float, bottom: float, radius: float, source: Rect2) -> void:
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var triangles := PackedInt32Array()
	var atlas_size := ATLAS.get_size()
	for turn in [-1, 0, 1]:
		var origin: float = first + angle + turn * TAU
		var arc_start := maxf(-PI / 2, origin)
		var arc_end := minf(PI / 2, last + angle + turn * TAU)
		if arc_end - arc_start < 0.0001:
			continue
		var steps := ceili((arc_end - arc_start) / (PI / 20))
		for i in range(steps + 1):
			var a := lerpf(arc_start, arc_end, float(i) / steps)
			var u := source.position.x + source.size.x * (a - origin) / (last - first)
			var light := 0.61 + 0.51 * maxf(0.0, cos(a - 0.55))
			var tint := Color(light, light, light, 1)
			var n := vertices.size()
			vertices.append(cylinder_point(a, top, radius))
			vertices.append(cylinder_point(a, bottom, radius))
			uvs.append(Vector2(u, source.position.y) / atlas_size)
			uvs.append(Vector2(u, source.end.y) / atlas_size)
			colors.append(tint)
			colors.append(tint)
			if i > 0:
				triangles.append_array(PackedInt32Array([n - 2, n - 1, n, n, n - 1, n + 1]))
	if not triangles.is_empty():
		RenderingServer.canvas_item_add_triangle_array(v.get_canvas_item(), triangles, vertices,
			colors, uvs, PackedInt32Array(), PackedFloat32Array(), ATLAS.get_rid())

static func draw_sleeve(v: Node2D, angle: float, top: float, bottom: float, radius: float, source: Rect2) -> void:
	surface(v, angle, -PI / 2, PI / 2, top, bottom, radius, source)
	var reverse := Rect2(source.end.x, source.position.y, -source.size.x, source.size.y)
	surface(v, angle, PI / 2, 1.5 * PI, top, bottom, radius, reverse)

static func draw_cap(v: Node2D, angle: float) -> void:
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		vertices.append(cylinder_point(a + angle, TOP, RADIUS))
		uvs.append((CAP.get_center() + 0.5 * CAP.size * Vector2(sin(a), cos(a))) / ATLAS.get_size())
	v.draw_polygon(vertices, PackedColorArray([Color.WHITE]), uvs, ATLAS)

# A square-section wooden arm has different grain on the top, side and cut end.
# UV order always runs from socket to tip, including when that arm points left.
static func arm_face(v: Node2D, points: PackedVector2Array, texture: Rect2, tint: Color) -> void:
	var area := (points[1] - points[0]).cross(points[3] - points[0])
	if absf(area) < 0.001:
		return
	var size := ATLAS.get_size()
	var uv := PackedVector2Array([texture.position / size,
		Vector2(texture.end.x, texture.position.y) / size, texture.end / size,
		Vector2(texture.position.x, texture.end.y) / size])
	v.draw_polygon(points, PackedColorArray([tint]), uv, ATLAS)

static func draw_arm(v: Node2D, side: int, angle: float) -> void:
	var half := Court.ARM_HALF_THICKNESS
	var tip := Court.ARM_LENGTH
	var root_x := sqrt(RADIUS * RADIUS - half * half)
	var near_edge := 1.0 if cos(angle) >= 0.0 else -1.0
	var far_z := -near_edge * half
	var near_z := near_edge * half
	var points := PackedVector2Array()
	for x in [root_x * side, tip * side]:
		for yz in [Vector2(-half, far_z), Vector2(-half, near_z), Vector2(half, near_z),
				Vector2(half, far_z)]:
			points.append(screen(arm_point(Vector3(x, yz.x, yz.y), angle)))
	var width := 563.0 if side > 0 else 456.0
	arm_face(v, PackedVector2Array([points[1], points[5], points[6], points[2]]),
		Rect2(659, 282, width, 65), Color.WHITE)
	arm_face(v, PackedVector2Array([points[0], points[4], points[5], points[1]]),
		Rect2(659, 267, width, 20), Color.WHITE)
	if -side * sin(angle) > 0.0001:
		var end := Rect2(1164, 277, 46, 60) if side > 0 else Rect2(284, 288, 53, 56)
		arm_face(v, PackedVector2Array([points[4], points[5], points[6], points[7]]),
			end, Color("#dfc3af"))

static func draw(v: Node2D, phase: float) -> void:
	var angle := wrapf(phase, -PI, PI)
	var rear := 1 if sin(angle) >= 0.0 else -1
	v.draw_texture_rect_region(ATLAS, Rect2(PIVOT.x - 19, 271, 38, 14), BASE)
	draw_arm(v, rear, angle)
	draw_sleeve(v, angle, TOP, BOTTOM, RADIUS, WOOD)
	draw_sleeve(v, angle, 28.5, 31.7, RADIUS + 0.45, BAND)
	draw_sleeve(v, angle, -17.5, -14.5, RADIUS + 0.45, BAND)
	surface(v, angle, -0.57, 0.57, -10.6, -1.5, RADIUS + 0.1, BOSS)
	draw_cap(v, angle)
	draw_arm(v, -rear, angle)
