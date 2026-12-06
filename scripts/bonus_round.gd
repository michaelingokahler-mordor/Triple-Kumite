extends RefCounted

const CENTER := 320.0
const FLOOR := 310.0
const SHIELD_CENTER := 273.0
const SHIELD_STEP := 16.0
const PRACTICE_BALLS := [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1)]
const PRACTICE_READY_TICKS := 60
const PRACTICE_SPEED := 1.80
const PRACTICE_SPEED_STEP := 0.32
const PRACTICE_START_DISTANCE := 296.0
const PRACTICE_START_Y := 246.0
const PRACTICE_BOUNCE_Y := FLOOR - 8.0
const PRACTICE_CONTACT_DISTANCE := 22.0
# Distance from the fighter at floor contact, ordered high, middle, low.
const PRACTICE_BOUNCE_DISTANCES := [147.0, 169.0, 191.0]
const PRACTICE_ARC_CURVATURE := 0.004

var score := 0
var count := 0
var resolved := 0
var finished := false
var face := 1
var guard := 0
var clock := 0
var spawn_wait := 0
var ball: Dictionary = {}
var outgoing: Array[Dictionary] = []
var signal_text := ""
var signal_time := 0
var random := RandomNumberGenerator.new()
var launch_wait := 0
var ball_order: Array[Vector2i] = []

func start_ball_practice() -> void:
	score = 0
	count = 0
	resolved = 0
	finished = false
	face = 1
	guard = 0
	clock = 0
	spawn_wait = 0
	outgoing.clear()
	signal_text = ""
	signal_time = 0
	shuffle_ball_group()
	spawn_practice_ball()

func spawn_practice_ball() -> void:
	var target := ball_order[count]
	var target_y := SHIELD_CENTER + target.y * SHIELD_STEP
	var speed := PRACTICE_SPEED + count * PRACTICE_SPEED_STEP
	ball = {"x": CENTER + target.x * PRACTICE_START_DISTANCE, "side": target.x,
		"y": PRACTICE_START_Y, "vx": -speed * target.x, "vy": 0.0,
		"target_y": target_y, "color": 1 - target.y,
		"bounce_distance": PRACTICE_BOUNCE_DISTANCES[target.y + 1]}
	launch_wait = PRACTICE_READY_TICKS
	count += 1

func shuffle_ball_group() -> void:
	ball_order.assign(PRACTICE_BALLS)
	for i in range(ball_order.size() - 1, 0, -1):
		var j := random.randi_range(0, i)
		var choice := ball_order[i]
		ball_order[i] = ball_order[j]
		ball_order[j] = choice

func ball_limit() -> int:
	return PRACTICE_BALLS.size()

func tick(command: Vector3i) -> void:
	if finished:
		return
	clock += 1
	spawn_wait -= 1
	signal_time = maxi(0, signal_time - 1)
	aim_shield(command)
	update_balls()

func shield_y() -> float:
	return SHIELD_CENTER + guard * SHIELD_STEP

func aim_shield(command: Vector3i) -> void:
	if command.x != 0:
		face = signi(command.x)
	guard = clampi(command.y, -1, 1)

func practice_ball_y(distance: float, target_y: float, bounce_distance: float) -> float:
	# A parabola through two fixed points, expressed in horizontal distance.
	if distance > bounce_distance:
		var travel := PRACTICE_START_DISTANCE - distance
		var span := PRACTICE_START_DISTANCE - bounce_distance
		return lerpf(PRACTICE_START_Y, PRACTICE_BOUNCE_Y, travel / span) - PRACTICE_ARC_CURVATURE * travel * (span - travel)
	var travel := bounce_distance - distance
	var span := bounce_distance - PRACTICE_CONTACT_DISTANCE
	return lerpf(PRACTICE_BOUNCE_Y, target_y, travel / span) - PRACTICE_ARC_CURVATURE * travel * (span - travel)

func advance_practice_ball() -> void:
	var side: int = ball.side
	var previous_distance := (float(ball.x) - CENTER) * side
	ball.x += ball.vx
	var distance := (float(ball.x) - CENTER) * side
	var target_y: float = ball.target_y
	# A step can cross the shield plane without landing exactly on it.
	var crossed_shield := previous_distance > PRACTICE_CONTACT_DISTANCE and distance <= PRACTICE_CONTACT_DISTANCE
	if crossed_shield and face == side and shield_y() == target_y:
		ball.x = CENTER + side * PRACTICE_CONTACT_DISTANCE
		ball.y = target_y
		deflect_ball()
		return
	ball.y = practice_ball_y(distance, target_y, float(ball.bounce_distance))
	if distance < 7.0:
		var ducked := guard == 1 and target_y < SHIELD_CENTER - 4.0
		ball.vy = -1.5
		outgoing.append(ball)
		resolve_ball("BONUS_DODGED" if ducked else "BONUS_MISSED")

func update_balls() -> void:
	for old in outgoing.duplicate():
		old.x += old.vx
		old.y += old.vy
		old.vy += 0.25
		if old.x < -16 or old.x > 656 or old.y > FLOOR + 15:
			outgoing.erase(old)
	if ball.is_empty():
		if spawn_wait <= 0 and count < ball_limit():
			spawn_practice_ball()
		return
	if launch_wait > 0:
		launch_wait -= 1
		return
	advance_practice_ball()

func deflect_ball() -> void:
	score += 100
	ball.vx = face * 9.0
	ball.vy = -3.0
	outgoing.append(ball)
	resolve_ball("+100")

func resolve_ball(message: String) -> void:
	ball = {}
	resolved += 1
	spawn_wait = 60
	signal_text = message
	signal_time = 34
	finished = resolved >= ball_limit()
