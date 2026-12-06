extends RefCounted

const Court = preload("res://scripts/courtyard.gd")
const WoodenDummy = preload("res://scripts/courtyard_dummy.gd")
const BACKDROP = preload("res://assets/courtyard-sunset.png")
const TIMBER = preload("res://assets/courtyard-obstacles-a.png")
const METAL = preload("res://assets/courtyard-obstacles-b.png")
# The water surface must contain the full footprints, including the near feet.
# Split at the inner back and front coping so enlarging the surface does not
# make the stone wall taller. All three strips share the original side edges.
const POOL_BACK := Rect2(7, 223, 613, 38)
const POOL_WATER := Rect2(7, 261, 613, 59)
const POOL_FRONT := Rect2(7, 320, 613, 94)
# Inner stone edges in the atlas on the fighter's walking line.
const POOL_LANE_U := Vector2(79.0 / 613.0, 533.0 / 613.0)
const POOL_WIDTH := (Court.WATER_RIGHT - Court.WATER_LEFT) / (POOL_LANE_U.y - POOL_LANE_U.x)
const POOL_LEFT := Court.WATER_LEFT - POOL_LANE_U.x * POOL_WIDTH
const POST := Rect2(637, 205, 606, 244)
const FRAME := Rect2(28, 647, 570, 584)
const WEIGHT := Rect2(634, 851, 607, 184)
# Two timber portals stand on opposite sides of the running lane. Their
# crosspieces are joined in depth by the two beams carrying the rope pivots.
const REAR_PORTAL := Rect2(Court.BEAM_X - 50, 173, 82, 102)
const FRONT_PORTAL := Rect2(Court.BEAM_X - 36, 185, 90, 109)
const GONG_FRAME := Rect2(31, 653, 569, 585)
const GONG := Rect2(659, 659, 548, 563)
const HINTS := ["COURT_POLES", "COURT_BEAM", "COURT_DUMMY", "COURT_GONG"]
const DIRECTIONS := [Vector2i(1, -1), Vector2i(1, 1), Vector2i(1, 1), Vector2i.RIGHT]
const BRASS := Color("#d39d4e")
const LIGHT := Color("#ffe4a0")
const PANEL := Color("#20202bed")

static func draw(view, state, slot: int, style: String) -> void:
	view.draw_texture_rect(BACKDROP, Rect2(0, 0, 640, 360), false)
	draw_pool(view, state)
	draw_beam(view, state)
	shadow(view, Vector2(Court.DUMMY_X + 2, Court.FLOOR + 1), Vector2(24, 3))
	WoodenDummy.draw(view, state.arm_angle())
	draw_gong(view, state)
	var y: float = Court.FLOOR - state.lift
	if state.impact_key == "COURT_WATER":
		y += minf(state.age * 0.9, 22.0)
	var pose: String = "duck" if state.action == "landing" else state.action
	view.art.draw_fighter(view, Vector2(state.x, y), 1, slot, pose, state.age, Court.FLOOR, style)
	# The runner and the suspended log both pass behind the near pillars.
	view.draw_texture_rect_region(TIMBER, FRONT_PORTAL, FRAME)
	if state.impact_key == "COURT_WATER":
		draw_splash(view, state.x, state.age)
	draw_hud(view, state, slot)

static func block(v: Node2D, x: float, y: float, w: float, h: float, color: Color) -> void:
	v.draw_rect(Rect2(x, y, w, h), color)

static func stroke(v: Node2D, a: Vector2, b: Vector2, color: Color, width := 1.0) -> void:
	v.draw_line(a, b, color, width, true)

static func shadow(v, at: Vector2, size: Vector2) -> void:
	v.draw_set_transform(at, 0, size)
	v.draw_circle(Vector2.ZERO, 1.0, Color(0.08, 0.06, 0.1, 0.28), true, -1, true)
	v.draw_set_transform(Vector2.ZERO)

static func draw_pool(v, state) -> void:
	v.draw_texture_rect_region(TIMBER, Rect2(POOL_LEFT, 264, POOL_WIDTH, 6), POOL_BACK)
	v.draw_texture_rect_region(TIMBER, Rect2(POOL_LEFT, 270, POOL_WIDTH, 31), POOL_WATER)
	for i in Court.POST_X.size():
		var x: float = Court.POST_X[i]
		# Caps are 44 units wide, supporting the fighter's entire stance.
		shadow(v, Vector2(x + 1, 295), Vector2(22, 2))
		v.draw_texture_rect_region(TIMBER,
			Rect2(x - Court.POST_HALF_WIDTH, 277, Court.POST_HALF_WIDTH * 2, 18), POST)
		var ripple := fmod(state.clock * 0.025 + i, 3.0)
		var wave := PackedVector2Array()
		for j in 17:
			var a := lerpf(0.12, PI - 0.12, j / 16.0)
			wave.append(Vector2(x + (19 + ripple) * cos(a), 294 + (1.3 + ripple * 0.48) * sin(a)))
		v.draw_polyline(wave, Color(0.62, 0.74, 0.65, (3 - ripple) * 0.13), 0.55, true)
	v.draw_texture_rect_region(TIMBER, Rect2(POOL_LEFT, 301, POOL_WIDTH, 9), POOL_FRONT)

static func rope(v, from: Vector2, to: Vector2) -> void:
	stroke(v, from, to, Color("#43352b"), 1.9)
	stroke(v, from + Vector2(0.35, 0), to + Vector2(0.35, 0), Color("#b99863"), 0.7)

static func draw_beam(v, state) -> void:
	var cx := float(Court.BEAM_X)
	shadow(v, Vector2(cx + 2, Court.FLOOR + 5), Vector2(47, 5))
	v.draw_texture_rect_region(TIMBER, REAR_PORTAL, FRAME, Color("#b2a49d"))
	var beam: Vector2 = state.beam_position()
	for side in [-1, 1]:
		var anchor := Vector2(cx + side * 16, Court.BEAM_PIVOT_Y)
		# Each bearer recedes from the near lintel to the far one. The
		# suspension hangs at its midpoint, in the runner's plane.
		var back := anchor + Vector2(-9, -8)
		var front := anchor + Vector2(9, 5)
		var delta := front - back
		v.draw_set_transform(back, delta.angle())
		v.draw_texture_rect_region(TIMBER, Rect2(0, -2.4, delta.length(), 4.8),
			Rect2(174, 681, 272, 42))
		v.draw_rect(Rect2(delta.length() / 2 - 1.5, -2.6, 3, 5.2), Color("#50392e"))
		v.draw_rect(Rect2(delta.length() / 2 - 1.4, -2.6, 0.65, 5.2), Color("#b38962"))
		v.draw_set_transform(Vector2.ZERO)
		rope(v, anchor, beam + Vector2(side * 16, 0))
		v.draw_arc(anchor, 1.15, 0, TAU, 12, Color("#352a27"), 1.0, true)
		v.draw_arc(anchor, 1.15, -1.5, 0.35, 6, Color("#ceab77"), 0.65, true)
	v.draw_texture_rect_region(TIMBER, Rect2(beam - Vector2(Court.BEAM_HALF_WIDTH, 2),
		Vector2(Court.BEAM_HALF_WIDTH * 2, 14)), WEIGHT)

static func draw_gong(v, state) -> void:
	var cx := float(Court.GONG_X)
	var cy := Court.FLOOR - 40.0
	var swing := 0.0
	if state.ring_age >= 0:
		swing = sin(state.ring_age * 0.45) * maxf(0, 1 - state.ring_age / 38.0) * 3
	shadow(v, Vector2(cx, 286), Vector2(39, 3))
	v.draw_texture_rect_region(METAL, Rect2(cx - 38, 195, 76, 91), GONG_FRAME)
	for side in [-1, 1]:
		rope(v, Vector2(cx + side * 13, 205), Vector2(cx + swing + side * 12, cy - 14))
	v.draw_texture_rect_region(METAL, Rect2(cx + swing - 22, cy - 22, 44, 44), GONG)
	if state.ring_age >= 0:
		for i in 2:
			var progress: float = fmod(state.ring_age + i * 12, 24) / 24
			for angle in [0.0, PI]:
				v.draw_arc(Vector2(cx + swing, cy), 25 + progress * 12, angle - 0.55,
					angle + 0.55, 24, Color(LIGHT, (1 - progress) * 0.6), 0.7, true)

static func draw_splash(v, x: float, age: int) -> void:
	var spread := minf(1, age / 22.0)
	for i in 9:
		var direction := (i - 4) / 4.0
		var dx := direction * (5 + spread * 19)
		var dy := sin(spread * PI) * (8 + 4 * (i % 3))
		if age < 22:
			block(v, x + dx, 294 - dy, 3, 3, Color("#c1ddcc"))
	for i in 2:
		var radius := 3 + spread * (10 + i * 6)
		stroke(v, Vector2(x - radius, 298 + i * 2), Vector2(x - radius + 8, 298 + i * 2), Color("#adc8bb"))
		stroke(v, Vector2(x + radius - 8, 298 + i * 2), Vector2(x + radius, 298 + i * 2), Color("#adc8bb"))

static func draw_hud(v, state, slot: int) -> void:
	block(v, 12, 12, 222, 34, PANEL)
	block(v, 12, 12, 3, 34, BRASS)
	v.text(v.tr("COURT_TITLE"), 24, 36, 22, v.PAPER, v.DISPLAY_FONT)
	block(v, 498, 12, 130, 34, PANEL)
	var attempt := mini(2, state.mistakes + (1 if state.impact_key.is_empty() else 0))
	v.text(v.tr("FIGHT_HUMAN") % (slot + 1), 509, 25, 9, v.ACCENTS[slot])
	v.text(v.tr("COURT_ATTEMPT") % attempt, 509, 39, 10, v.PAPER)
	block(v, 0, 311, 640, 49, PANEL)
	block(v, 0, 311, 640, 1, BRASS)
	var hint: String = state.impact_key if not state.impact_key.is_empty() else HINTS[state.stage]
	v.text(v.tr(hint), 15, 332, 14, v.GOLD if not state.impact_key.is_empty() else v.PAPER, v.DISPLAY_FONT)
	var keys: String = v.game.controls.keys.chord(DIRECTIONS[state.stage], state.stage in [Court.Gate.BEAM, Court.Gate.GONG])
	var bindings = v.game.controls.pad_bindings
	var jump: String = bindings.label(slot, "jump")
	var pad: String = ["↗ + " + jump, "↘ + " + jump, "↘", "→ + " + bindings.label(slot, "kick")][state.stage]
	v.text(v.tr("COURT_INPUT") % [keys, pad], 15, 350, 9, v.MUTED)
	# Three gate indicators: posts, beam and the dummy with its finishing gong.
	for i in 3:
		var completed: bool = state.stage > i if i < 2 else state.ring_age >= 0
		var color: Color = Color("#99c9aa") if completed else (v.GOLD if mini(state.stage, 2) == i else Color("#766b65"))
		var px := 568 + 21 * i
		block(v, px - 2, 332, 16, 2, color)
		block(v, px, 334, 2, 11, color)
		block(v, px + 9, 334, 2, 11, color)
		block(v, px + 2, 335, 7, 1, color)
