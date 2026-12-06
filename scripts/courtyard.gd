extends RefCounted

const Fighter = preload("res://scripts/fighter.gd")
enum Gate { POSTS, BEAM, DUMMY, GONG }
const FLOOR := 283
const ENTRANCE := 66.0
const WATER_LEFT := 90.0
const WATER_RIGHT := 257.0
const POST_X := [119, 172, 225]
const POST_HALF_WIDTH := 22.0
const STANCE_HALF_WIDTH := 17.0
const STRIDE := 53.0
const SETTLE_FRAMES := 8
const BEAM_X := 330
const BEAM_PIVOT_Y := 184.0
const BEAM_ROPE_LENGTH := 53.0
const BEAM_HALF_WIDTH := 22.0
const DUMMY_X := 463
const ARM_LENGTH := 31.0
const ARM_HALF_THICKNESS := 3.0
const GONG_X := 577
const KICK_RANGE := 42
const IMPACT_FRAMES := 48
const RING_FRAMES := 38

var x := ENTRANCE
var lift := 0.0
var stage := Gate.POSTS
var pole := 0
var action := "idle"
var age := 0
var clock := 0
var mistakes := 0
var won := false
var finished := false
var impact_key := ""
var ring_age := -1
var jump_from := 0.0
var jump_dx := 0.0
var previous_move := "idle"

func start() -> void:
	mistakes = 0
	won = false
	finished = false
	reset_course()

func reset_course() -> void:
	x = ENTRANCE
	lift = 0.0
	stage = Gate.POSTS
	pole = 0
	action = "idle"
	age = 0
	clock = 0
	impact_key = ""
	ring_age = -1
	jump_from = x
	jump_dx = 0.0
	previous_move = "idle"

func tick(command: Vector3i) -> void:
	if finished:
		return
	clock += 1
	age += 1
	if ring_age >= 0:
		ring_age += 1
		if ring_age >= RING_FRAMES:
			won = true
			finished = true
		return
	if not impact_key.is_empty():
		if age >= IMPACT_FRAMES:
			if mistakes == 2:
				finished = true
			else:
				reset_course()
		return

	var move := read_move(command)
	# The pad reports a single button edge. Keyboard chords stay held.
	var pressed := move != previous_move or command.z > Fighter.PAD_MOVE
	previous_move = move
	if action == "jump":
		x = jump_from + jump_dx * minf(float(age) / Fighter.JUMP_FRAMES, 1.0)
		lift = Fighter.arc(age, Fighter.JUMP_FRAMES, 39.0)
		if age >= Fighter.JUMP_FRAMES:
			lift = 0.0
			land()
	elif action == "landing" and age < SETTLE_FRAMES:
		pass
	elif action == "roll_forward" and age <= Fighter.ROLL_FRAMES:
		x += Fighter.ROLL_SPEED
	elif action == "body" and age < int(Fighter.ATTACKS.body[4]):
		if stage == Gate.GONG and age == int(Fighter.ATTACKS.body[3]) and GONG_X - x <= KICK_RANGE:
			ring_age = 0
	elif pressed and move == "jump":
		jump_from = x
		jump_dx = STRIDE if command.x > 0 else 0.0
		if stage == Gate.POSTS and command.x > 0 and support_at(x) >= 0:
			var support := support_at(x)
			var destination: float = POST_X[support] if support < POST_X.size() else WATER_RIGHT + 21.0
			jump_dx = destination - x
		pose("jump")
	elif pressed and move in ["roll_forward", "body"]:
		pose(move)
	elif move == "walk" or move == "back":
		advance_on_foot(command.x * Fighter.WALK_SPEED)
		pose(move)
	elif move == "duck":
		advance_on_foot(command.x * 0.95)
		pose("duck")
	else:
		pose("idle")
	x = clampf(x, 28.0 if stage == Gate.POSTS else WATER_RIGHT + 1, GONG_X - 23.0)
	check_obstacles()

func advance_on_foot(distance: float) -> void:
	# The starting bank is a safe place to line up the first jump.
	if stage == Gate.POSTS and pole == 0 and x <= WATER_LEFT:
		x = minf(x + distance, WATER_LEFT - STANCE_HALF_WIDTH)
	else:
		x += distance

func read_move(command: Vector3i) -> String:
	var pad := command.z >= Fighter.PAD_MOVE
	if pad and command.z == Fighter.PAD_JUMP:
		return "roll_forward" if command.x > 0 and command.y > 0 else "jump"
	if not pad and command.y < 0:
		return "jump"
	if not pad and command.x > 0 and command.y > 0 and command.z == 1:
		return "roll_forward"
	if command.x > 0 and command.y == 0 and (command.z == Fighter.PAD_KICK or command.z == 1):
		return "body"
	if command.z == Fighter.PAD_MOVE or command.z == 0:
		if command.y > 0:
			return "duck"
		if command.x != 0:
			return "walk" if command.x > 0 else "back"
	return "idle"

func pose(next: String) -> void:
	if action != next:
		action = next
		age = 0

# Supports are numbered in route order, with the two stone banks at 0 and 4.
func support_at(position: float) -> int:
	if position <= WATER_LEFT:
		return 0
	if position >= WATER_RIGHT:
		return 4
	for i in POST_X.size():
		if absf(position - POST_X[i]) <= POST_HALF_WIDTH:
			return i + 1
	return -1

func land() -> void:
	if stage == Gate.POSTS:
		var support := support_at(x)
		if support < 0 or support > pole + 1:
			fail("COURT_WATER")
			return
		pole = support
		if pole == 4:
			stage = Gate.BEAM
	pose("landing")

func beam_position() -> Vector2:
	var angle := sin(clock * TAU / 104.0) * asin(13.0 / BEAM_ROPE_LENGTH)
	return Vector2(BEAM_X + sin(angle) * BEAM_ROPE_LENGTH,
		BEAM_PIVOT_Y + cos(angle) * BEAM_ROPE_LENGTH)

func beam_offset() -> float:
	return beam_position().x - BEAM_X

func arm_angle() -> float:
	return clock * TAU / 100.0

func arm_offset() -> float:
	return cos(arm_angle()) * ARM_LENGTH

func arm_extent() -> float:
	return absf(arm_offset()) + absf(sin(arm_angle())) * ARM_HALF_THICKNESS

func check_obstacles() -> void:
	match stage:
		Gate.POSTS:
			if action != "jump" and support_at(x) < 0:
				fail("COURT_WATER")
		Gate.BEAM:
			if absf(x - (BEAM_X + beam_offset())) <= BEAM_HALF_WIDTH and action != "roll_forward":
				fail("COURT_BEAM_HIT")
			elif x > BEAM_X + BEAM_HALF_WIDTH + 13.0:
				stage = Gate.DUMMY
		Gate.DUMMY:
			if absf(x - DUMMY_X) <= arm_extent() and action != "duck":
				fail("COURT_DUMMY_HIT")
			elif x > DUMMY_X + 40:
				stage = Gate.GONG

func fail(reason: String) -> void:
	if impact_key.is_empty():
		mistakes += 1
		impact_key = reason
		lift = 0.0
		pose("down")
