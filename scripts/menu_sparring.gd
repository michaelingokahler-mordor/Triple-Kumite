extends RefCounted

const Tournament = preload("res://scripts/tournament.gd")
const OPENING_FRAMES := 45
const BREAK_FRAMES := 120
const FADE_FRAMES := 24

var match_state := Tournament.new()
var opening_left := 0
var break_left := 0

func start() -> void:
	match_state.arena_bounds = Vector2(365, 585)
	match_state.start(3, 0, false)
	opening_left = OPENING_FRAMES
	break_left = 0

func tick() -> void:
	if opening_left > 0:
		opening_left -= 1
		return
	if match_state.finished:
		for fighter in match_state.fighters:
			fighter.step(Vector3i.ZERO, false)
		break_left -= 1
		if break_left == 0:
			start()
		return
	var commands: Array[Vector3i] = []
	for slot in match_state.fighters.size():
		commands.append(match_state.computer_command(slot))
	match_state.tick(commands)
	if match_state.finished:
		break_left = BREAK_FRAMES

func opacity() -> float:
	if opening_left > 0:
		return clampf(float(OPENING_FRAMES - opening_left) / FADE_FRAMES, 0.0, 1.0)
	if match_state.finished:
		return clampf(float(break_left) / FADE_FRAMES, 0.0, 1.0)
	return 1.0
