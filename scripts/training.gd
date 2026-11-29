extends RefCounted

const Fighter = preload("res://scripts/fighter.gd")
const BAG_X := 355.0
const BAG_DISTANCE := 23.0
const NEXT_DELAY := 42
# Move, display name, direction, keyboard combination, action modifier.
const LESSONS := [
	["walk", "MOVE_WALK", "→", "D", false],
	["back", "MOVE_BACK", "←", "A", false],
	["jump", "MOVE_JUMP", "↑ + X / LT", "W", false],
	["punch", "MOVE_PUNCH", "↗ + A / RB", "W + D", false],
	["shin", "MOVE_SHIN_KICK", "↘ + B / RT", "S + D", false],
	["sweep", "MOVE_SWEEP", "↓ + B / RT", "S", false],
	["body", "MOVE_BODY_KICK", "→ + B / RT", "D", true],
	["headbutt", "MOVE_HEADBUTT", "↑ + A / RB", "W + D", true],
	["high", "MOVE_HIGH_KICK", "↗ + B / RT", "S + D", true],
	["flying", "MOVE_FLYING_KICK", "→ + X / LT", "W", true],
	["flip", "MOVE_BACKFLIP", "← + X / LT", "A", true],
	["double", "MOVE_DOUBLE_KICK", "↖ + X / LT", "W + A", true],
	["turn_punch", "MOVE_SPIN_PUNCH_FULL", "↖ + A / RB", "W + A", false],
	["duck_punch", "MOVE_LOW_PUNCH", "↘ + A / RB", "S + A", false],
	["turn_sweep", "MOVE_BACK_SWEEP", "↙ + B / RT", "S", true],
	["turn_kick", "MOVE_SPIN_KICK_FULL", "← + B / RT", "S + A", true],
]
const TURN_ATTACKS := Fighter.TURN_ATTACKS

var fighter := Fighter.new()
var bag := Fighter.new()
var guided := false
var finished := false
var lesson_index := 0
var next_wait := 0
var hits := 0
var swing_frames := 0
var swing_direction := 1

func start(with_lessons: bool) -> void:
	guided = with_lessons
	finished = false
	lesson_index = 0
	next_wait = 0
	hits = 0
	bag.reset(BAG_X, -1)
	fighter.footwork_scale = 0.85
	reset_stance()

func reset_stance() -> void:
	var move: String = LESSONS[lesson_index][0] if guided else ""
	var side := 1.0 if move in TURN_ATTACKS else -1.0
	var distance := BAG_DISTANCE
	if Fighter.MIN_REACH.has(move):
		distance = maxf(distance, float(Fighter.MIN_REACH[move]) + 6.0)
		if move == "flying":
			distance += 18.0
	fighter.reset(BAG_X + side * distance, 1)
	swing_frames = 0

func tick(command: Vector3i) -> void:
	if finished:
		return
	swing_frames = maxi(0, swing_frames - 1)
	if next_wait > 0:
		fighter.step(Vector3i.ZERO, false)
		next_wait -= 1
		if next_wait == 0:
			lesson_index += 1
			finished = lesson_index == LESSONS.size()
			if not finished:
				reset_stance()
		return

	fighter.step(command, false)
	var contact := fighter.can_hit(bag)
	if contact:
		hits += 1
		swing_frames = 32
		swing_direction = 1 if bag.x > fighter.x else -1
	if not guided:
		return
	var goal: String = LESSONS[lesson_index][0]
	if fighter.action != goal:
		return
	if Fighter.ATTACKS.has(goal):
		if contact:
			next_wait = NEXT_DELAY
	elif fighter.age >= 8:
		next_wait = NEXT_DELAY
