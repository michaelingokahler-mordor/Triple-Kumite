extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)

func run() -> void:
	for suite in ["tournament", "fighter", "bonus_round", "local_input"]:
		check(ResourceLoader.exists("res://scripts/%s.gd" % suite), "Missing implementation: " + suite)
	if failures.is_empty():
		test_fight()
		test_fight_pacing()
		test_duel_reactions()
		test_duel_defense_and_reach()
		test_duel_reset()
		test_triad_pacing()
		test_ball_practice()
		test_practice_lanes()
		test_ball_shuffle()
		test_input()
		test_survival()
		test_survival_save_failure()
		await test_title_screen()
		await test_menu_sparring()
		await test_language()
		await test_keyboard_bindings()
		await test_game()
		await test_second_chance()
		await test_fight_announcements()
		await test_training_entries()
		# Let the audio mixer release playbacks started during the accelerated round changes.
		await create_timer(0.35).timeout
	for failure in failures:
		printerr(failure)
	print("%s smoke tests: %d failures" % [ProjectSettings.get_setting("application/config/name"), failures.size()])
	quit(int(not failures.is_empty()))

func test_menu_sparring() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.overlay_buttons[game.TitleItem.PLAY].pressed.emit()
	var demo = game.menu_sparring
	demo.match_state.random.seed = 187
	var attacks := [0, 0, 0]
	var hits := 0
	var rounds := 0
	var inside_stage := true
	for tick in 7200:
		game._physics_process(1.0 / 60.0)
		if demo.break_left == demo.BREAK_FRAMES:
			rounds += 1
		if not demo.match_state.finished:
			hits += demo.match_state.hits
		for slot in 3:
			var fighter = demo.match_state.fighters[slot]
			if fighter.attack_live:
				attacks[slot] += 1
			inside_stage = inside_stage and fighter.x >= 365.0 and fighter.x <= 585.0
	check(attacks.all(func(count): return count > 0) and hits > 0 and rounds >= 2,
		"All three menu fighters attack, score hits and repeat exhibition rounds")
	check(inside_stage, "Exhibition fighters stay inside the right-hand stage")
	check(game.phase == "menu" and game.tournament.fighters.is_empty() and not game.campaign.active,
		"Exhibition leaves the actual tournament and menu state untouched")
	game.menu_buttons[game.MenuItem.BACK].pressed.emit()
	var elapsed: int = demo.match_state.elapsed_frames
	game._physics_process(1.0 / 60.0)
	check(game.phase == "title" and demo.match_state.elapsed_frames == elapsed,
		"Back remains usable and stops the exhibition simulation")
	game.overlay_buttons[game.TitleItem.PLAY].pressed.emit()
	check(demo.opening_left == demo.OPENING_FRAMES, "Returning to Play starts a fresh exhibition")
	game.queue_free()
	await process_frame

func test_fight() -> void:
	var tournament = load("res://scripts/tournament.gd").new()
	var fighter = load("res://scripts/fighter.gd")
	tournament.start(3, 2)
	var a = tournament.fighters[0]
	var b = tournament.fighters[1]
	var c = tournament.fighters[2]
	check(fighter.select_move(Vector2i(1, -1), false, 1) == "punch", "Punch to the right")
	check(fighter.select_move(Vector2i(-1, -1), false, -1) == "punch", "Mirrored punch")
	a.x = 320.0
	b.x = 345.0
	c.x = 295.0
	a.face = 1
	b.face = -1
	c.face = -1
	var action := Vector3i(-1, -1, 1)
	for i in 18:
		tournament.tick([action, Vector3i.ZERO, Vector3i.ZERO])
	check(a.points == 2 and a.total == 2000, "A double kick earns one combat point for each of its two targets")
	check(b.down > 0 and c.down > 0, "Both targets are knocked down")
	for i in 70:
		tournament.tick([action, Vector3i.ZERO, Vector3i.ZERO])
	check(a.points == 2, "Holding the pose must not hit again after the targets recover")
	var chain = fighter.new()
	chain.step(Vector3i(1, -1, 0), false)
	for i in 15:
		chain.step(Vector3i(1, -1, 0), false)
	for i in 13:
		chain.step(Vector3i(1, 1, 0), false)
	check(chain.action == "shin", "A second attack held during recovery starts at the first opportunity")
	var cancel = fighter.new()
	cancel.step(Vector3i(-1, -1, 0), false)
	cancel.step(Vector3i.ZERO, false)
	check(cancel.action == "idle" and cancel.face == 1, "Releasing a turn attack before its active frame cancels the attack and turn")
	tournament.start(2, 1)
	tournament.frames_left = 1
	tournament.tick([Vector3i.ZERO, Vector3i.ZERO])
	check(tournament.finished and tournament.winners.size() == 2, "A scoreless timed duel is a draw")
	tournament.start(3, 3)
	tournament.fighters[0].points = 2
	tournament.fighters[1].points = 2
	tournament.fighters[1].round_score = 800
	tournament.fighters[2].round_score = 1000
	tournament.frames_left = 1
	tournament.tick([Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO])
	check(tournament.winners == [1], "Combat points rank first, then round score")
	check(tournament.humans == [true, true, false], "Third-place human is eliminated from the tournament")
	tournament.start(2, 1)
	tournament.fighters[0].points = 6
	tournament.frames_left = 600
	tournament.tick([Vector3i.ZERO, Vector3i.ZERO])
	check(tournament.finished and tournament.time_bonus == 1000, "Six combat points end the fight with a time bonus")

func test_fight_pacing() -> void:
	var tournament = load("res://scripts/tournament.gd").new()
	var fighter = load("res://scripts/fighter.gd").new()
	fighter.x = 320.0
	fighter.lift = 25.0
	fighter.knock_down(350.0)
	check(fighter.x == 320.0 and fighter.lift == 25.0, "A hit does not instantly move or ground the fighter")
	for i in 12:
		fighter.step(Vector3i.ZERO, false)
	check(fighter.x < 315.0 and fighter.lift == 0.0, "Knockback and fall play out over several frames")
	tournament.start(3, 3)
	for participant in tournament.fighters:
		participant.x = 320.0
	tournament.tick([Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO])
	for participant in tournament.fighters:
		check(absf(participant.x - 320.0) <= 2.0, "Overlap correction is bounded per tick")
	var first_hit := -1
	var round_end := -1
	tournament.random.seed = 3
	tournament.start(2, 1)
	for frame in 1800:
		tournament.tick([Vector3i.ZERO, tournament.computer_command(1)])
		if first_hit == -1 and tournament.fighters[0].down > 0:
			first_hit = frame
		if tournament.finished:
			round_end = frame
			break
	check(first_hit >= 115, "Opening CPU attack leaves about two seconds to react")
	check(round_end >= 450 and round_end < 1799, "A passive player loses after several exchanges, even at the slower pace")

func test_duel_reactions() -> void:
	var match_state = load("res://scripts/tournament.gd").new()
	match_state.random.seed = 4
	match_state.start(2, 1)
	var player = match_state.fighters[0]
	var cpu = match_state.fighters[1]
	var first_walk := -1
	var close_tick := -1
	var first_attack := -1
	var first_strike := -1
	for tick in 360:
		if close_tick < 0 and cpu.x - player.x <= 32.0:
			close_tick = tick
		match_state.tick([Vector3i.ZERO, match_state.computer_command(1)])
		if cpu.action == "walk" and first_walk < 0:
			first_walk = tick
		if cpu.action in ["punch", "shin", "sweep", "high", "body"] and first_attack < 0:
			first_attack = tick
		if cpu.attack_live:
			first_strike = tick
			break
	check(first_walk in range(23, 30), "CPU takes roughly 0.4 seconds to begin closing the distance")
	check(close_tick > 0 and first_attack - close_tick in range(23, 30),
		"CPU takes roughly 0.4 seconds to act on the opponent entering range")
	check(first_strike - first_attack in range(19, 24), "CPU visibly winds up before a strike")

	match_state.start(2, 1)
	player = match_state.fighters[0]
	cpu = match_state.fighters[1]
	player.x = cpu.x - 30.0
	for tick in 20:
		match_state.tick([Vector3i.ZERO, match_state.computer_command(1)])
	player.x = cpu.x + 30.0
	var still_waiting := true
	for tick in 23:
		still_waiting = still_waiting and match_state.computer_command(1) == Vector3i.ZERO
		match_state.tick([Vector3i.ZERO, Vector3i.ZERO])
	check(still_waiting, "Crossing behind the CPU restarts its reaction time")

func test_duel_defense_and_reach() -> void:
	var match_state = load("res://scripts/tournament.gd").new()
	var high_defenses := 0
	var low_evasions := 0
	for seed in 24:
		for low in [false, true]:
			match_state.random.seed = seed
			match_state.start(2, 1)
			var player = match_state.fighters[0]
			var cpu = match_state.fighters[1]
			player.x = cpu.x - 25.0
			var attack := Vector3i(0, 1, 0) if low else Vector3i(1, -1, 0)
			for tick in 20:
				var command: Vector3i = match_state.computer_command(1)
				if tick < 10:
					check(command == Vector3i.ZERO, "CPU cannot defend instantly on seeing an attack")
				match_state.tick([attack, command])
				if low and cpu.action == "flip" and cpu.lift > 12.0 and player.attack_live:
					low_evasions += 1
				elif not low and (cpu.action == "duck" or cpu.blocking) and player.attack_live:
					high_defenses += 1
	check(high_defenses > 0 and high_defenses < 24 and low_evasions > 0, "CPU sometimes avoids high and low attacks")
	print("Duel defense: ", high_defenses, "/24 high, ", low_evasions, "/24 low")
	var fighter = load("res://scripts/fighter.gd").new()
	var target = load("res://scripts/fighter.gd").new()
	fighter.reset(300.0, 1)
	target.reset(319.0, -1)
	fighter.attack_live = true
	fighter.action = "punch"
	check(fighter.can_hit(target), "Punch can hit in close quarters")
	fighter.action = "high"
	check(not fighter.can_hit(target), "High kick needs room to extend")
	target.x = 334.0
	check(fighter.can_hit(target), "High kick hits at longer range")
	fighter.action = "punch"
	check(not fighter.can_hit(target), "Punch cannot reach as far as a high kick")
	fighter.action = "idle"
	fighter.step(fighter.TURN_COMMAND, false)
	check(fighter.face == -1 and fighter.x == 300.0, "Dedicated turn changes facing in place")

func test_duel_reset() -> void:
	var match_state = load("res://scripts/tournament.gd").new()
	for attacker_at in [28.0, 320.0, 586.0]:
		match_state.start(2, 2)
		var attacker = match_state.fighters[0]
		var defender = match_state.fighters[1]
		attacker.x = attacker_at
		defender.x = attacker_at + 24.0
		var punch := Vector3i(1, -1, 0)
		for frame in 20:
			match_state.tick([punch, Vector3i.ZERO])
			if match_state.hits > 0:
				break
		check(match_state.reset_left > 0, "A non-final duel hit starts a break")
		var timer: int = match_state.frames_left
		var largest_step := 0.0
		for frame in 80:
			if match_state.reset_left == 0:
				break
			var last := Vector2(attacker.x, defender.x)
			match_state.tick([punch, Vector3i(-1, -1, 0)])
			largest_step = maxf(largest_step, maxf(absf(attacker.x - last.x), absf(defender.x - last.y)))
		check(defender.x - attacker.x >= 107.0 and attacker.x >= 28.0 and defender.x <= 612.0,
			"Duel reset leaves space between both fighters even at the arena edge")
		check(largest_step <= 3.0 and defender.down == 0 and attacker.points == 1 and defender.points == 0
			and match_state.frames_left == timer, "Duel reset moves smoothly and prevents follow-up hits")

func test_triad_pacing() -> void:
	var match_state = load("res://scripts/tournament.gd").new()
	match_state.start(3, 1)
	var player = match_state.fighters[0]
	var red = match_state.fighters[1]
	var blue = match_state.fighters[2]
	check(red.extra_windup > 0 and blue.extra_windup == red.extra_windup and player.footwork_scale < 1.0,
		"Triad shares duel footwork and CPU windup")
	for frame in 40:
		match_state.tick([Vector3i.ZERO, match_state.computer_command(1), match_state.computer_command(2)])
		if frame < 28:
			check(red.action == "idle" and blue.action == "idle", "Both triad CPUs observe before acting")
	check(red.x < 320.0 and blue.x < 439.0 and match_state.computers[1].target == 0
		and match_state.computers[2].target == 1, "Both triad CPUs pursue their own opponents")
	var defensive_runs := 0
	for seed in 24:
		match_state.random.seed = seed
		match_state.start(3, 1)
		player = match_state.fighters[0]
		red = match_state.fighters[1]
		blue = match_state.fighters[2]
		player.x = 295.0
		red.face = -1
		blue.x = 415.0
		for frame in 20:
			var red_command: Vector3i = match_state.computer_command(1)
			var blue_command: Vector3i = match_state.computer_command(2)
			check(blue_command == Vector3i.ZERO, "The distant third CPU does not copy the nearby CPU's defense")
			match_state.tick([Vector3i(1, -1, 0), red_command, blue_command])
			if player.attack_live and (red.action == "duck" or red.blocking):
				defensive_runs += 1
	check(defensive_runs > 0, "Triad CPU defends against a nearby attack")

	match_state.start(3, 3)
	player = match_state.fighters[0]
	red = match_state.fighters[1]
	blue = match_state.fighters[2]
	player.x = 290.0
	red.x = 315.0
	blue.x = 365.0
	var punch := Vector3i(1, -1, 0)
	for frame in 20:
		match_state.tick([punch, Vector3i.ZERO, Vector3i.ZERO])
		if match_state.hits > 0:
			break
	check(match_state.is_repositioning(0) and match_state.is_repositioning(1)
		and not match_state.is_repositioning(2), "Triad resets only the fighters involved in the hit")
	var timer: int = match_state.frames_left
	var third_x: float = blue.x
	for frame in 72:
		match_state.tick([punch, Vector3i.ZERO, Vector3i(-1, 0, 0)])
	check(blue.x < third_x and match_state.frames_left == timer - 72,
		"The third fighter and triad clock continue during repositioning")
	check(player.points == 1 and red.down == 0 and absf(red.x - player.x) >= 105.0,
		"The triad pair gets space to restart without a follow-up hit")

	match_state.start(3, 3)
	player = match_state.fighters[0]
	red = match_state.fighters[1]
	blue = match_state.fighters[2]
	player.x = 320.0
	red.x = 295.0
	blue.x = 345.0
	for frame in 20:
		match_state.tick([Vector3i(-1, -1, 1), Vector3i.ZERO, Vector3i.ZERO])
		if match_state.hits > 0:
			break
	check(match_state.hits == 2 and match_state.reset_slots.size() == 3,
		"A double kick can reposition all three involved fighters")
	check(match_state.scored_hits.size() == 2
		and match_state.scored_hits.all(func(hit): return hit.attacker == 0 and hit.technique == "double")
		and match_state.scored_hits[0].target != match_state.scored_hits[1].target,
		"Scoring reports the technique and distinct targets before knockdown changes their poses")
	match_state.start(2, 2, false)
	match_state.sudden_death = true
	match_state.fighters[0].x = 300.0
	match_state.fighters[1].x = 325.0
	for frame in 25:
		match_state.tick([punch, Vector3i.ZERO])
	check(match_state.finished and match_state.winners == [0] and match_state.fighters[0].points == 1,
		"The first hit wins a deciding round before the usual six points")

func test_ball_practice() -> void:
	var practice = load("res://scripts/bonus_round.gd").new()
	practice.start_ball_practice()
	check(not practice.ball.is_empty() and practice.ball.x in [24.0, 616.0], "First ball is fully inside the arena before flight")
	var defense := Vector3i(practice.ball.side, roundi((practice.ball.target_y - 273.0) / 16.0), 0)
	var start_x: float = practice.ball.x
	for i in 59:
		practice.tick(defense)
	check(practice.face == defense.x and practice.ball.x == start_x, "Shield responds while first ball waits")
	for i in 145:
		practice.tick(defense)
	check(practice.score == 0, "First ball gives at least 2.4 seconds of visible flight")
	for i in 28:
		practice.tick(defense)
	check(practice.score == 100 and practice.resolved == 1, "First ball is deflected at the slower speed")
	for i in 300:
		if practice.resolved >= 2:
			break
		var wrong := Vector3i.ZERO
		if not practice.ball.is_empty():
			wrong.x = -int(practice.ball.side)
		practice.tick(wrong)
	check(not practice.finished and practice.resolved == 2 and practice.score == 100, "Missing ball two allows another attempt")
	for i in 1500:
		var wrong := Vector3i.ZERO
		if not practice.ball.is_empty():
			wrong.x = -int(practice.ball.side)
		practice.tick(wrong)
		if practice.finished:
			break
	check(practice.finished and practice.resolved == 6 and practice.score == 100, "Practice finishes after six balls and preserves successful catches")

func test_input() -> void:
	var controls = load("res://scripts/local_input.gd").new()
	var dpad := InputEventJoypadButton.new()
	dpad.device = 7
	dpad.button_index = JOY_BUTTON_DPAD_RIGHT
	dpad.pressed = true
	controls.receive(dpad)
	dpad = InputEventJoypadButton.new()
	dpad.device = 2
	dpad.button_index = JOY_BUTTON_DPAD_LEFT
	dpad.pressed = true
	controls.receive(dpad)
	var axis := InputEventJoypadMotion.new()
	axis.device = 3
	axis.axis = JOY_AXIS_LEFT_Y
	axis.axis_value = -0.63
	controls.receive(axis)
	check(controls.combat_command(3) == Vector3i(0, -1, 4), "Up alone is movement input without an automatic jump")
	axis.axis = JOY_AXIS_LEFT_X
	axis.axis_value = 0.28
	controls.receive(axis)
	check(controls.combat_command(3) == Vector3i(1, -1, 4), "An uneven stick diagonal is recognized as movement input")
	dpad.device = 3
	controls.receive(dpad)
	check(controls.combat_command(3) == Vector3i(-1, 0, 4), "D-pad movement overrides the stick on that device")
	check(controls.pad_command(2) == Vector3i(-1, 0, 0), "Gamepad inputs stay separate")
	controls.forget(7)
	check(controls.pad_command(7) == Vector3i.ZERO, "Disconnected pad cannot leave a stuck direction")

func test_practice_lanes() -> void:
	var practice = load("res://scripts/bonus_round.gd").new()
	var targets: Array[float] = []
	var previous_speed := 0.0
	var impact_distances := [{}, {}]
	for index in 6:
		practice.random.seed = 29
		practice.start_ball_practice()
		practice.count = index
		practice.spawn_practice_ball()
		var direction: int = practice.ball.side
		targets.append(float(practice.ball.target_y))
		var correct_height := int((targets[index] - 273.0) / 16.0)
		var speed := absf(float(practice.ball.vx))
		check(speed > previous_speed, "Practice ball %d is faster than the previous ball" % (index + 1))
		previous_speed = speed
		var last_y: float = practice.ball.y
		var last_distance := absf(float(practice.ball.x) - 320.0)
		var was_falling := false
		var bounces := 0
		var falls_toward_shield := true
		for frame in 260:
			practice.tick(Vector3i(direction, correct_height, 0))
			if practice.resolved > 0:
				break
			var next_y: float = practice.ball.y
			var next_distance := absf(float(practice.ball.x) - 320.0)
			if was_falling and next_y < last_y and last_y >= 298.0:
				bounces += 1
				impact_distances[(direction + 1) >> 1][correct_height] = last_distance
			if last_distance < 38.0:
				falls_toward_shield = falls_toward_shield and next_y > last_y
			was_falling = next_y > last_y
			last_y = next_y
			last_distance = next_distance
		check(bounces == 1, "Practice ball %d visibly bounces once" % (index + 1))
		check(falls_toward_shield, "Practice ball %d continues its arc all the way to the shield" % (index + 1))
		check(practice.score == 100 and practice.outgoing.size() == 1
			and is_equal_approx(float(practice.outgoing[0].y), targets[index]),
			"Practice ball %d is caught exactly at its matching shield height" % (index + 1))
		for wrong_height in [-1, 0, 1]:
			if wrong_height == correct_height:
				continue
			practice.random.seed = 29
			practice.start_ball_practice()
			practice.count = index
			practice.spawn_practice_ball()
			for frame in 260:
				if practice.resolved > 0:
					break
				practice.tick(Vector3i(direction, wrong_height, 0))
			check(practice.score == 0, "Practice ball %d cannot be caught in adjacent shield lane %d" % [index, wrong_height])
	for side in impact_distances:
		check(side.size() == 3 and side[-1] < side[0] and side[0] < side[1],
			"Each side has three distinct impact locations, earlier for lower arrivals")

func test_ball_shuffle() -> void:
	var bonus = load("res://scripts/bonus_round.gd").new()
	bonus.random.seed = 26
	var previous: Array = []
	for round_index in 3:
		bonus.start_ball_practice()
		var seen := {}
		for path in bonus.ball_order:
			seen[path] = true
		check(bonus.ball_order.size() == 6 and seen.size() == 6, "Each round offers all six distinct ball paths")
		check(previous != bonus.ball_order, "The seeded rounds have different orders")
		previous = bonus.ball_order.duplicate()

func test_survival() -> void:
	var state = load("res://scripts/survival.gd").new()
	state.record_path = "user://test-survival-%d.cfg" % OS.get_process_id()
	for mode in 4:
		state.start(mode)
		for frame in 450:
			state.tick(Vector3i.ZERO)
			if state.finished:
				break
		check(state.finished and state.best_time(mode) > 0, "Idle run ends and saves a record in discipline %d" % mode)
	var replay = load("res://scripts/survival.gd").new()
	replay.record_path = state.record_path
	replay.load_records()
	for mode in 4:
		var best: int = replay.best_time(mode)
		check(best == state.best_time(mode), "Best times are stored separately across sessions")
		replay.start(mode)
		replay.ticks = best - 1
		replay.end_run()
		check(replay.best_time(mode) == best and not replay.record, "A shorter run preserves the record")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(state.record_path))
	state.record_path = "user://invalid-smoke-directory/times.cfg"
	state.start(0)
	state.spawn()
	var early_speed: float = state.hazards[-1].speed
	var early_interval: int = state.spawn_wait
	state.ticks = 2400
	state.spawn()
	check(state.hazards.size() == 2 and state.hazards[-1].speed > early_speed and state.spawn_wait < early_interval,
		"Later barrels are faster, more frequent and can overlap")
	state.start(0)
	state.spawn_wait = 10000
	state.hazards.append({"x": 385.0, "y": 298.0, "speed": 2.0, "age": 0, "fuse": 0, "deflected": false})
	state.fighter.action = "jump"
	state.fighter.age = 9
	for frame in 17:
		state.tick(Vector3i.ZERO)
	check(not state.finished and state.hazards[0].x > state.fighter.x + 12.0, "A barrel can pass under a jumping fighter")
	state.start(1)
	state.spawn_wait = 10000
	state.hazards.append({"x": 385.0, "y": 257.0, "speed": 3.5, "age": 0, "fuse": 0, "deflected": false})
	for frame in 14:
		state.tick(Vector3i(0, 1, 0))
	check(not state.finished, "A high arrow passes a crouching fighter")
	for mode in [0, 2, 3]:
		var moves := [Vector3i(0, 1, 0)]
		var heights := [298.0]
		if mode == 2:
			moves = [Vector3i(-1, -1, 0), Vector3i(-1, 0, 1), Vector3i(0, 1, 0)]
			heights = [260.0, 276.0, 294.0]
		for i in moves.size():
			state.start(mode)
			state.spawn_wait = 10000
			state.hazards.append({"x": 366.0, "y": heights[i], "speed": 0.5, "age": 0, "fuse": 44, "deflected": false})
			for frame in 26:
				state.tick(moves[i])
			check(not state.finished and state.cleared == 1, "Intended attack clears obstacle %d at height %d" % [mode, i])

func test_survival_save_failure() -> void:
	var state = load("res://scripts/survival.gd").new()
	var path := "user://test-survival-recovery-%d.cfg" % OS.get_process_id()
	state.record_path = path
	state.start(0)
	state.ticks = 480
	state.end_run()
	check(state.record, "Initial survival record can be saved")

	# The saved file cannot serve as a parent directory.
	state.record_path = path.path_join("times.cfg")
	state.start(0)
	state.ticks = 600
	state.end_run()
	check(not state.record and state.best_time(0) == 480, "Save failure preserves the previous best time")

	state.record_path = path
	state.start(0)
	state.ticks = 540
	state.end_run()
	var reloaded = load("res://scripts/survival.gd").new()
	reloaded.record_path = path
	reloaded.load_records()
	check(state.record and state.best_time(0) == 540 and reloaded.best_time(0) == 540,
		"A shorter run can set a new record once saving is possible again")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func test_title_screen() -> void:
	var game = load("res://main.tscn").instantiate()
	var profile := OS.get_temp_dir().path_join("kumite-title-%d.cfg" % OS.get_process_id())
	game.language_settings_path = profile + ".language"
	game.title_settings_path = profile
	root.add_child(game)
	check(game.phase == "title", "The title screen opens when the game starts")
	var music_bus := AudioServer.get_bus_index(&"Music")
	var music := game.get_node_or_null("Music") as AudioStreamPlayer
	check(music != null and music.playing and music.bus == &"Music"
		and music.stream is AudioStreamMP3 and music.stream.loop
		and music.stream.resource_path.ends_with("/china.mp3"),
		"The title plays the looping China track on the Music bus")
	check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS,
		"The title artwork renders at the display resolution")
	if game.phase != "title":
		game.queue_free()
		await process_frame
		return
	var title_labels: Array[String] = []
	for button in game.overlay_buttons:
		title_labels.append(button.text)
	check(get_focus_owner_text() == "Play" and title_labels == ["Play", "Language", "Settings", "Credits", "Quit"],
		"The title opens with Play focused and Language directly underneath")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_DOWN
	pad.pressed = true
	game._input(pad)
	game._input(pad)
	pad.button_index = JOY_BUTTON_A
	game._input(pad)
	check(game.phase == "settings", "Gamepad opens Settings from the title")
	check(get_focus_owner_text() == "Audio/SFX" and game.overlay_buttons.size() == 4
		and game.volume_slider == null, "Settings begins with Audio/SFX and has four entries")
	game._input(pad)
	check(game.phase == "audio_settings" and get_focus_owner_text() == "Sound - On",
		"Gamepad opens Audio/SFX with Sound focused")
	if game.phase != "audio_settings":
		game.queue_free()
		await process_frame
		return
	var sliders: Array[Node] = game.interface.find_children("*", "HSlider", true, false)
	check(sliders.size() == 1, "Audio/SFX exposes a music volume slider")
	if sliders.size() == 1:
		var slider := sliders[0] as HSlider
		check(slider.value == 50 and slider.accessibility_name == "Music",
			"Music defaults to 50% and has an English label")
		pad.button_index = JOY_BUTTON_DPAD_DOWN
		game._input(pad)
		check(slider.has_focus(), "D-pad navigation reaches the volume slider")
		pad.button_index = JOY_BUTTON_DPAD_LEFT
		game._input(pad)
		check(slider.value == 45 and music_bus >= 0
			and is_equal_approx(AudioServer.get_bus_volume_linear(music_bus), 0.45),
			"The D-pad adjusts music volume")
		var key := InputEventKey.new()
		key.keycode = KEY_RIGHT
		key.pressed = true
		game._input(key)
		check(slider.value == 50, "Keyboard arrows also adjust the music volume")
		slider.value = 0
		check(music_bus >= 0 and AudioServer.get_bus_volume_linear(music_bus) == 0.0
			and is_equal_approx(AudioServer.get_bus_volume_linear(0), 1.0),
			"Zero music volume leaves sound effects and voices at their normal level")
		slider.value = 65
	var announcements: Button = game.overlay_buttons[game.AudioItem.ANNOUNCEMENTS]
	check(game.announcement_level == game.AnnouncementLevel.ALL and announcements.text == "Fight announcements - All",
		"Announcements default to All on a fresh profile")
	pad.button_index = JOY_BUTTON_DPAD_DOWN
	game._input(pad)
	check(announcements.has_focus(), "The D-pad reaches announcements from the music slider")
	pad.button_index = JOY_BUTTON_A
	game._input(pad)
	check(announcements.text == "Fight announcements - Off", "Activating All cycles announcements to Off")
	var right := InputEventKey.new()
	right.keycode = KEY_RIGHT
	right.pressed = true
	game._input(right)
	check(announcements.text == "Fight announcements - Referee", "The right arrow selects referee calls")
	pad.button_index = JOY_BUTTON_DPAD_RIGHT
	game._input(pad)
	check(announcements.text == "Fight announcements - Highlights", "D-pad right selects highlights")
	pad.button_index = JOY_BUTTON_DPAD_LEFT
	game._input(pad)
	check(game.announcement_level == game.AnnouncementLevel.REFEREE and announcements.has_focus(),
		"D-pad left returns to referee calls and keeps focus")
	pad.button_index = JOY_BUTTON_DPAD_UP
	game._input(pad)
	game._input(pad)
	pad.button_index = JOY_BUTTON_A
	game._input(pad)
	check(AudioServer.is_bus_mute(0) and get_focus_owner_text() == "Sound - Off",
		"Toggling Sound mutes the Master bus and keeps focus in Audio/SFX")
	pad.button_index = JOY_BUTTON_B
	game._input(pad)
	check(game.phase == "settings" and get_focus_owner_text() == "Audio/SFX",
		"Gamepad Back returns to Settings with Audio/SFX focused")
	var controls_button: Button
	for button in game.overlay_buttons:
		if button.text == "Controls":
			controls_button = button
			break
	check(controls_button != null, "The title settings offer the controls reference")
	if controls_button:
		controls_button.pressed.emit()
		check(game.phase == "help", "Controls opens the existing reference screen")
		pad.button_index = JOY_BUTTON_B
		game._input(pad)
		check(game.phase == "settings" and get_focus_owner_text() == "Controls",
			"Closing Controls returns to Settings with the same item focused")
	check(game.overlay_buttons[game.SettingsItem.DISPLAY].text.begins_with("Display - "),
		"The display setting uses the same separator as the audio settings")
	game.overlay_buttons[game.SettingsItem.DISPLAY].pressed.emit()
	var settings := ConfigFile.new()
	check(settings.load(profile) == OK and settings.get_value("audio", "muted", false),
		"Sound settings persist after changing the display mode")
	var saved_display: Variant = settings.get_value("display", "fullscreen", "")
	check(saved_display is bool, "The display mode is saved")
	game.back_or_pause()
	if title_labels != ["Play", "Language", "Settings", "Credits", "Quit"]:
		game.queue_free()
		await process_frame
		return
	game.overlay_buttons[game.TitleItem.LANGUAGE].pressed.emit()
	for button in game.overlay_buttons:
		if button.text == "Deutsch":
			button.pressed.emit()
			break
	check(game.phase == "title" and get_focus_owner_text() == "Sprache" and TranslationServer.get_locale() == "de",
		"Selecting German returns to the localized title with Language focused")
	game.overlay_buttons[game.TitleItem.SETTINGS].pressed.emit()
	game.overlay_buttons[game.SettingsItem.AUDIO].pressed.emit()
	check(game.phase == "audio_settings" and get_focus_owner_text() == "Sound - Aus",
		"The German Audio/SFX menu shows the localized Sound setting")
	check(game.volume_slider.accessibility_name == "Musik", "The music slider has a German label")
	check(game.overlay_buttons[game.AudioItem.ANNOUNCEMENTS].text == "Kampfansagen - Schiedsrichter",
		"The announcement level is translated after switching languages")
	check(game.overlay_buttons.back().text == "Zurück", "The German Audio/SFX menu offers a localized Back button")
	game.overlay_buttons.back().pressed.emit()
	check(game.phase == "settings" and get_focus_owner_text() == "Audio/SFX",
		"The Back button returns to Settings with Audio/SFX focused")
	pad.button_index = JOY_BUTTON_B
	game._input(pad)
	check(game.phase == "title" and get_focus_owner_text() == "Einstellungen",
		"Back returns to the localized title with Settings focused")
	game.overlay_buttons[game.TitleItem.CREDITS].pressed.emit()
	check(game.phase == "credits" and get_focus_owner_text() == "Zurück", "Credits are reachable from the title")
	game.overlay_buttons[0].pressed.emit()
	game.overlay_buttons[0].pressed.emit()
	check(game.phase == "menu", "Play opens the existing game menu")
	var labels: Array[String] = []
	for button in game.menu_buttons:
		labels.append(button.text)
	check(labels == ["Turnier", "Training", "Spielerprofile", "Zurück"],
		"The German mode menu offers Tournament, Training, Profiles and Back")
	check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS,
		"The mode menu renders its logo and controls at display resolution")
	game.queue_free()
	await process_frame
	AudioServer.set_bus_mute(0, false)
	game = load("res://main.tscn").instantiate()
	game.language_settings_path = profile + ".language"
	game.title_settings_path = profile
	root.add_child(game)
	check(AudioServer.is_bus_mute(0) and TranslationServer.get_locale() == "de",
		"Restart restores both mute and language preferences")
	check(music_bus >= 0 and is_equal_approx(AudioServer.get_bus_volume_linear(music_bus), 0.65),
		"Restart restores the saved music volume independently of mute")
	check(game.announcement_level == game.AnnouncementLevel.REFEREE, "Restart restores the announcement level")
	game.queue_free()
	await process_frame
	AudioServer.set_bus_mute(0, false)
	if music_bus >= 0:
		AudioServer.set_bus_volume_linear(music_bus, 0.5)
	DirAccess.remove_absolute(profile)
	DirAccess.remove_absolute(profile + ".language")


func test_language() -> void:
	var scene := load("res://main.tscn") as PackedScene
	var game = scene.instantiate()
	var path := OS.get_temp_dir().path_join("kumite-language-test-%d.cfg" % OS.get_process_id())
	game.language_settings_path = path
	game.title_settings_path = path + ".settings"
	root.add_child(game)
	check(game.phase == "title" and TranslationServer.get_locale() == "en",
		"A fresh profile opens the English title without a language prompt")
	var language: Button
	for button in game.overlay_buttons:
		if button.text == "Language":
			language = button
			break
	check(language != null, "Language is available directly from the title")
	if language == null:
		game.queue_free()
		await process_frame
		return
	language.pressed.emit()
	check(game.phase == "language_menu" and get_focus_owner_text() == "English",
		"The language menu focuses the active language")
	check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS,
		"The language menu renders its panorama at display resolution")
	for button in game.overlay_buttons:
		check(button.theme == language.theme, "The language choices and Back use the title's brush style")
	game.back_or_pause()
	check(game.phase == "title" and get_focus_owner_text() == "Language" and not FileAccess.file_exists(path),
		"Back returns to Language on the title without writing a preference")
	game.overlay_buttons[game.TitleItem.LANGUAGE].pressed.emit()
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_UP
	pad.pressed = true
	game._input(pad)
	check(get_focus_owner_text() == "Deutsch", "The language menu offers German by its own name")
	pad.button_index = JOY_BUTTON_A
	game._input(pad)
	check(game.phase == "title" and get_focus_owner_text() == "Sprache" and TranslationServer.get_locale() == "de",
		"The controller applies German and returns to Language on the German title")
	game.queue_free()
	await process_frame
	var preference := ConfigFile.new()
	check(preference.load(path) == OK and preference.get_value("language", "locale", "") == "de",
		"The Windows language menu saves the selected language")
	preference.set_value("language", "skip_startup", false)
	preference.save(path)
	game = scene.instantiate()
	game.language_settings_path = path
	game.title_settings_path = path + ".settings"
	root.add_child(game)
	check(game.phase == "title" and TranslationServer.get_locale() == "de" and get_focus_owner_text() == "Spielen",
		"Launching with a saved German preference opens the German title directly")
	game.overlay_buttons[game.TitleItem.LANGUAGE].pressed.emit()
	check(get_focus_owner_text() == "Deutsch", "The German choice is focused when reopening Language")
	var english: Button
	for button in game.overlay_buttons:
		if button.text == "English":
			english = button
			break
	check(english != null, "The menu offers English by its own name")
	if english:
		english.pressed.emit()
		check(game.phase == "title" and TranslationServer.get_locale() == "en" and get_focus_owner_text() == "Language",
			"Selecting English returns to Language on the English title")
		game.overlay_buttons[game.TitleItem.PLAY].pressed.emit()
		check(get_focus_owner_text() == "Tournament",
			"Tournament is the first focused entry in the English mode menu")
		game.show_training_menu()
		check(game.overlay_buttons[0].text == "Barrels" and game.overlay_buttons[5].text == "Deflect Balls" and game.overlay_buttons[6].text == "Gong Course", "English applies to training disciplines")
		game.show_menu()
		game.menu_buttons[game.MenuItem.TOURNAMENT].pressed.emit()
		game.overlay_buttons[1].pressed.emit()
		game.change_style(0, 1)
		check(game.player_styles[0] == "Marokko" and "Morocco / Kickboxing" in game.style_buttons[0].text,
			"Fighter selection translates the display without changing the style ID")
		check("South\u00a0Korea" in game.campaign.route_text(), "The English tournament route translates country names")
		game.start_ball_training()
		game.bonus.ball.x = 320.0
		game.bonus.launch_wait = 0
		game.bonus.tick(Vector3i.ZERO)
		check(game.bonus.resolved == 1 and game.view.tr(game.bonus.signal_text) == "MISSED",
			"A missed ball gives English feedback after a language switch")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(path)

func get_focus_owner_text() -> String:
	var focused := root.gui_get_focus_owner() as Button
	return focused.text if focused else ""

func keyboard_event(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap_key(code: Key) -> void:
	keyboard_event(code, true)
	keyboard_event(code, false)

func test_keyboard_bindings() -> void:
	var path := OS.get_temp_dir().path_join("kumite-rebind-%d.cfg" % OS.get_process_id())
	var existing := ConfigFile.new()
	existing.set_value("audio", "volume", 35)
	existing.save(path)
	var scene := load("res://main.tscn") as PackedScene
	var game = scene.instantiate()
	game.title_settings_path = path
	root.add_child(game)
	game.set_physics_process(false)
	game.show_menu()
	tap_key(KEY_H)
	tap_key(KEY_ENTER)
	check(game.editing_keys, "Key bindings opens its editor using only the keyboard")
	var keys = game.controls.keys
	var actions: Array = keys.DEFAULTS.keys()
	game.overlay_buttons[actions.find("up")].pressed.emit()
	tap_key(KEY_Y)
	check(game.binding_action == "up" and keys.bindings == keys.DEFAULTS, "Y stays reserved while editing")
	tap_key(KEY_F11)
	tap_key(KEY_ESCAPE)
	check(game.editing_keys and game.binding_action == "" and keys.bindings == keys.DEFAULTS, "Esc cancels key capture")
	var custom := {"up": KEY_LEFT, "right": KEY_L, "modifier": KEY_SPACE, "turn": KEY_Q, "help": KEY_K}
	for action in custom:
		game.overlay_buttons[actions.find(action)].pressed.emit()
		var code: Key = custom[action]
		tap_key(code)
		check(keys.bindings[action] == code and game.editing_keys and game.binding_action == "", "Capture " + action)
	game.overlay_buttons[actions.find("left")].pressed.emit()
	tap_key(KEY_S)
	check(keys.bindings.left == KEY_S and keys.bindings.down == KEY_A, "Assigning a used key swaps both actions")
	tap_key(KEY_ESCAPE)
	check(not game.editing_keys and game.help_keyboard and game.phase == "help", "Back returns to the updated move table")
	check(keys.chord(Vector2i(1, -1), true) == "%s + %s + %s" % [keys.label("up"), keys.label("right"), keys.label("modifier")], "Input hints use the remapped chord")
	tap_key(KEY_ESCAPE)
	tap_key(KEY_H)
	check(game.phase == "menu", "Old help key is inactive")
	tap_key(KEY_K)
	check(game.phase == "help", "Rebound help shortcut opens the reference")
	game.queue_free()
	await process_frame
	game = scene.instantiate()
	game.title_settings_path = path
	root.add_child(game)
	game.set_physics_process(false)
	keys = game.controls.keys
	check(keys.bindings.right == KEY_L and keys.bindings.turn == KEY_Q and keys.bindings.left == KEY_S
		and keys.bindings.down == KEY_A and game.music_volume == 35, "Restart preserves bindings and existing audio settings")
	game.start_training_duel()
	game.banner = 0
	keyboard_event(KEY_L, true)
	keyboard_event(KEY_SPACE, true)
	check(game.fighter_input(0) == Vector3i(1, 0, 1), "New movement and modifier reach the fighter")
	keyboard_event(KEY_L, false)
	keyboard_event(KEY_SPACE, false)
	tap_key(KEY_Q)
	check(game.fighter_input(0) == game.Fighter.TURN_COMMAND, "The rebound turn is buffered once")
	game.start_ball_training()
	keyboard_event(KEY_LEFT, true)
	check(game.controls.ball_practice_command(-1) == Vector3i(0, -1, 0), "A reassigned arrow overrides its old shield direction")
	keyboard_event(KEY_LEFT, false)
	game.start_courtyard()
	keyboard_event(KEY_LEFT, true)
	keyboard_event(KEY_L, true)
	game._physics_process(1.0 / 60.0)
	check(game.courtyard.action == "jump" and game.courtyard.jump_dx > 0, "Rebound directions start a forward courtyard jump")
	keyboard_event(KEY_LEFT, false)
	keyboard_event(KEY_L, false)
	tap_key(KEY_K)
	tap_key(KEY_ENTER)
	game.overlay_buttons[actions.size()].pressed.emit()
	check(keys.bindings == keys.DEFAULTS, "Restore defaults updates every action")
	existing.load(path)
	check(existing.get_value("keyboard", "bindings", {}) == keys.DEFAULTS, "Restore defaults also persists")
	tap_key(KEY_ESCAPE)
	tap_key(KEY_ESCAPE)
	check(game.phase == "courtyard", "Leaving the editor opened during practice resumes the same exercise")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(path)

func test_game() -> void:
	var game = load("res://main.tscn").instantiate()
	game.language_settings_path = OS.get_temp_dir().path_join("kumite-fresh-profile-%d.cfg" % OS.get_process_id())
	game.title_settings_path = OS.get_temp_dir().path_join("kumite-route-audio-%d.cfg" % OS.get_process_id())
	root.add_child(game)
	TranslationServer.set_locale("de")
	game.show_menu()
	game.set_physics_process(false)
	check(game.menu_buttons.size() == 4, "The mode menu offers Tournament, Training, Profiles and Back")
	if game.menu_buttons.size() != 4:
		game.queue_free()
		await process_frame
		return
	var buttons := [game.MenuItem.TOURNAMENT, game.MenuItem.TRAINING]
	var phases := ["tournament_menu", "training_menu"]
	for i in buttons.size():
		game.show_menu()
		game.menu_buttons[buttons[i]].pressed.emit()
		check(game.phase == phases[i], "Mode menu opens " + phases[i])
	game.show_menu(game.MenuItem.TRAINING)
	tap_key(KEY_H)
	check(game.phase == "help" and game.help_keyboard, "The help shortcut shows the keyboard reference")
	game.overlay_buttons[1].pressed.emit()
	check(game.phase == "help" and not game.help_keyboard, "The reference can switch to gamepad controls")
	game.overlay_buttons[0].pressed.emit()
	check(game.phase == "menu" and game.menu_buttons[game.MenuItem.TRAINING].has_focus(), "Closing Help restores the mode menu focus")
	var devices: Array[int] = [7, 9, 12]
	check(game.seat_devices(devices, Vector2i(1, 2)) == [-1, 7, 9], "One keyboard and two pads occupy distinct slots")
	check(game.seat_devices(devices, Vector2i(0, 3)) == [7, 9, 12], "Three pads can play without a keyboard")
	check(game.seat_devices(devices, Vector2i(1, 0)) == [-1, -2, -2], "Unassigned seats become CPU fighters")
	game.show_tournament_setup()
	game.setup_index = 0
	game.overlay_buttons[1].pressed.emit()
	check(game.phase == "fighter_menu" and game.style_buttons.size() == 1, "One human chooses a tournament style")
	for venue in game.Campaign.LOCATIONS:
		check(game.player_styles[0] == venue.country, "Fighter selection offers " + venue.country)
		game.move_horizontal(1)
	check(game.player_styles[0] == "Japan", "The selector wraps to Japan")
	game.move_horizontal(-1)
	check(game.player_styles[0] == "China", "Left wraps to the Chinese Wushu fighter")
	game.overlay_buttons[2].pressed.emit()
	check(game.phase == "fight" and game.campaign.active and game.pads == [-1, -2, -2], "Tournament starts as 1:1:1")
	check(game.fight_style(0) == "China" and game.fight_style(1) == "Japan" and game.fight_style(2) == "Japan",
		"Player choice and local opponents in Japan")
	check(game.announcer.playing and game.announcer.stream.resource_path.ends_with("/japan.wav"),
		"The opening venue plays the Japan announcement")
	var music := game.get_node_or_null("Music") as AudioStreamPlayer
	check(music != null and music.playing and music.stream.resource_path.ends_with("/japan.mp3")
		and game.announcer.bus == &"Voice" and AudioServer.get_bus_index(&"Voice") >= 0,
		"Japan plays its arena music alongside the country announcement")
	game.show_pause()
	check(game.announcer.stream_paused, "Pausing also pauses the country call")
	game.resume_play()
	game.show_help()
	check(game.announcer.stream_paused, "Help holds the country call")
	game.close_help()
	check(game.announcer.playing and not game.announcer.stream_paused, "Returning resumes the country call")
	for tick in 120:
		game._physics_process(1.0 / 60.0)
	check(game.banner == game.FIGHT_CUE_FRAMES + 1 and game.tournament.frames_left == game.Tournament.ROUND_FRAMES,
		"The venue remains on screen and the clock stays frozen while the announcer speaks")
	if game.announcer.stream:
		await create_timer(game.announcer.stream.get_length() + 0.4).timeout
	check(not game.announcer.playing, "The country call ends on its own")
	for tick in game.FIGHT_CUE_FRAMES + 1:
		game._physics_process(1.0 / 60.0)
	check(game.banner == 0 and game.tournament.frames_left < game.Tournament.ROUND_FRAMES,
		"The fight starts after the country call and the fight cue")
	for i in 3:
		close_campaign_round(game, i)
		if i < 2:
			game.advance()
			check(game.phase == "fight" and game.campaign.round == i + 2, "Normal tournament rounds advance directly to combat")
			check(not game.announcer.playing, "Later rounds skip the country call")
	check(game.campaign.wins == [1, 1, 1] and not game.campaign.finished, "A three-way tie calls for a deciding round")
	game.advance()
	check(game.campaign.deciding and game.tournament.sudden_death and game.tournament.fighters.size() == 3,
		"Three tied fighters enter sudden death")
	check(not game.announcer.playing, "Sudden death skips the country call")
	score_deciding_hit(game, 0)
	check(game.campaign.qualified and game.overlay_buttons[0].text == "Nach Marokko",
		"White qualifies directly after the three-way tiebreak, without watching the two CPUs fight")
	if not game.campaign.qualified:
		game.queue_free()
		return
	game.advance()
	check(game.campaign.location == 1 and game.campaign.round == 1 and game.campaign.wins == [0, 0, 0],
		"Morocco starts a fresh set of three rounds")
	check(game.announcer.playing and game.announcer.stream.resource_path.ends_with("/morocco.wav"),
		"The new venue plays the Morocco announcement")
	check(music != null and music.playing and music.stream.resource_path.ends_with("/morocco.mp3"),
		"The soundtrack changes with the venue")
	check(game.fight_style(0) == "China" and game.fight_style(1) == "Marokko" and game.fight_style(2) == "Marokko",
		"Two local kickboxers challenge the returning Wushu player")
	for i in 3:
		close_campaign_round(game, 0 if i < 2 else 1)
		if i < 2:
			game.advance()
	check(game.campaign.finished and game.campaign.qualified and game.overlay_buttons[0].text == "Nach Brasilien",
		"A local winner in Morocco can continue to Brazil")
	for stop in [[2, "Rio", "Thailand"], [3, "Bangkok", "Südkorea"], [4, "Seoul", "Frankreich"],
			[5, "Paris", "Indonesien"], [6, "Borobudur", "China"], [7, "Jinshanling", ""]]:
		if not game.campaign.qualified:
			break
		game.advance()
		check(game.phase == "fight" and game.campaign.location == stop[0] and game.campaign.round == 1
			and game.campaign.wins == [0, 0, 0] and game.pads == [-1, -2, -2],
			"%s starts a fresh set with the returning player and two CPU fighters" % stop[1])
		check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS,
			"%s renders its high-resolution background at window resolution" % stop[1])
		var country: String = game.Campaign.LOCATIONS[game.campaign.location].country
		check(game.fight_style(0) == "China" and game.fight_style(1) == country and game.fight_style(2) == country,
			"Returning player retains Wushu and both opponents use the venue style in " + country)
		check(game.announcer.playing and game.announcer.stream == game.Campaign.COUNTRY_CALLS.get(country),
			"%s plays its country call on arrival" % stop[1])
		var arena_file: String = ["brazil", "thailand", "south-korea", "france", "indonesia", "china"][stop[0] - 2]
		check(music != null and music.playing and music.stream is AudioStreamMP3 and music.stream.loop
			and music.stream.resource_path.ends_with("/%s.mp3" % arena_file),
			"%s plays its own looping soundtrack" % stop[1])
		for i in 3:
			close_campaign_round(game, 0 if i < 2 else 2)
			if i < 2:
				game.advance()
		if stop[2] != "":
			check(game.campaign.finished and game.campaign.qualified and game.overlay_buttons[0].text == "Nach " + stop[2],
				"A local winner in %s can continue to %s" % [stop[1], stop[2]])
		else:
			check(game.campaign.finished and game.campaign.winner == 0 and not game.campaign.qualified
				and game.overlay_buttons[0].text == "Hauptmenü", "%s concludes the current tournament" % stop[1])
	game.advance()
	check(game.phase == "menu" and root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS,
		"Tournament final returns to the HD mode menu")
	game.show_tournament_setup()
	game.start_campaign()
	for winner in [0, 0, 1, 1, 1, 2]:
		close_campaign_round(game, winner)
		if not game.campaign.finished or game.campaign.qualified:
			game.advance()
	check(game.campaign.location == 1 and game.campaign.finished and game.campaign.winner == 1
		and not game.campaign.qualified and game.overlay_buttons[0].text == "Hauptmenü",
		"A CPU win in Morocco ends the tournament")
	game.advance()
	check(game.phase == "menu", "Losing in Morocco leads back to the main menu")
	game.show_tournament_setup()
	game.start_campaign()
	for winner in [0, 1, -1]:
		close_campaign_round(game, winner)
		game.advance()
	check(game.campaign.deciding and game.campaign.roster == [0, 1] and game.tournament.fighters.size() == 2,
		"Only the two leaders contest a two-way tie")
	game.show_training_menu()
	check(game.overlay_buttons.size() == 8, "Training offers seven disciplines and Back")
	game.overlay_buttons[4].pressed.emit()
	check(game.phase == "fight" and game.solo_duel and game.tournament.fighters.size() == 2, "Fifth discipline is a classic duel")
	game.banner = 0
	var key := InputEventKey.new()
	key.keycode = KEY_D
	key.physical_keycode = KEY_D
	key.pressed = true
	game.pads[0] = 7
	Input.parse_input_event(key)
	var previous_x: float = game.tournament.fighters[0].x
	game._physics_process(1.0 / 60.0)
	check(game.tournament.fighters[0].x > previous_x, "Training duel permits the keyboard alongside a connected pad")
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	game.queue_free()
	# The route test fast-forwards rounds, so several stopped calls can still await an audio mix.
	await create_timer(0.5).timeout

func test_fight_announcements() -> void:
	var game = load("res://main.tscn").instantiate()
	var profile := OS.get_temp_dir().path_join("kumite-calls-%d.cfg" % OS.get_process_id())
	game.title_settings_path = profile
	game.language_settings_path = profile + ".language"
	root.add_child(game)
	game.set_physics_process(false)
	game.show_tournament_setup()
	game.start_campaign()
	var voice = game.announcer
	var prefixes := ["japan", "morocco", "brazil", "thailand", "south-korea", "france", "indonesia", "china"]
	for i in prefixes.size():
		game.campaign.location = i
		game.start_campaign_round()
		check(voice.playing and voice.stream.resource_path.ends_with("/%s.wav" % prefixes[i]),
			"Country on arrival: " + prefixes[i])
		voice.stop()
		game.banner = game.FIGHT_CUE_FRAMES + 1
		game._physics_process(1.0 / 60.0)
		check(voice.playing and voice.stream.resource_path.ends_with("/start-%s.wav" % prefixes[i])
			and game.banner == game.FIGHT_CUE_FRAMES, "Start matches the visible cue in " + prefixes[i])

	var hit = game.Tournament.ScoredHit
	var punch = hit.new(0, 1, "turn_punch")
	var flying = hit.new(1, 0, "flying")
	var second = hit.new(1, 2, "flying")
	check(voice.hit_cue([punch], false) == "" and voice.hit_cue([punch], true) == "punch",
		"Only full commentary names an ordinary hit")
	check(voice.hit_cue([punch, flying], true) == "flying-kick"
		and voice.hit_cue([punch, flying, second], false) == "double-hit",
		"Flying kicks outrank ordinary hits and a real double hit outranks both")
	for move in game.Fighter.ATTACKS:
		var cue: String = voice.hit_cue([hit.new(0, 1, move)], true)
		check(not cue.is_empty() and ResourceLoader.exists("res://assets/announcer/calls/%s.wav" % cue),
			"Full commentary covers " + move)
	voice.stop()
	voice.comment_hit([punch], true)
	check(voice.playing and voice.stream.resource_path.ends_with("/punch.wav"), "A scored punch is spoken")
	voice.stop()
	voice.comment_hit([flying], true)
	check(not voice.playing, "A second hit inside two seconds is dropped")

	game.campaign.roster.assign([2, 0, 1])
	for i in 3:
		game.tournament.winners.assign([i])
		game.show_result("round_end")
		var color: String = ["blue", "white", "red"][i]
		check(voice.stream.resource_path.ends_with("/%s-wins.wav" % color),
			"Result uses the original roster color: " + color)
	game.tournament.winners.assign([0, 1])
	game.show_result("round_end")
	check(voice.stream.resource_path.ends_with("/draw.wav"), "Tied fighters receive Draw")

	game.campaign.finished = true
	game.campaign.qualified = true
	game.campaign.location = 0
	for slot in 3:
		game.campaign.winner = slot
		var color: String = ["white", "red", "blue"][slot]
		var qualification := "/%s-qualified.wav" % color
		game.tournament.winners.assign([game.campaign.roster.find(slot)])
		game.show_result("round_end")
		check(voice.stream.resource_path.ends_with(qualification) and voice.ending == "",
			"A round winner who also qualifies hears just the qualification for " + color)
	game.campaign.winner = 0
	for slot in [1, 2]:
		game.tournament.winners.assign([game.campaign.roster.find(slot)])
		game.show_result("round_end")
		var cue := "/red-wins.wav" if slot == 1 else "/blue-wins.wav"
		check(voice.stream.resource_path.ends_with(cue) and voice.ending == "white-qualified",
			"The round winner is announced before White's qualification: " + cue)
		voice.stop()
		voice.advance_result(0.5)
		check(voice.playing and voice.stream.resource_path.ends_with("/white-qualified.wav") and voice.ending == "",
			"The queued qualification plays exactly once")
	game.tournament.winners.assign([0, 1])
	game.show_result("round_end")
	check(voice.stream.resource_path.ends_with("/draw.wav") and voice.ending == "white-qualified",
		"A drawn final round is announced before qualification")
	game.phase = "courtyard"
	game.show_result("round_end")
	check(voice.stream.resource_path.ends_with("/white-qualified.wav") and voice.ending == "",
		"A failed courtyard challenge qualifies the leader without repeating the previous round")
	game.campaign.qualified = false
	game.campaign.location = 7
	game.show_result("round_end")
	check(voice.ending == "tournament-won", "Winning China schedules Tournament won")
	game.campaign.winner = 1
	game.show_result("round_end")
	check(voice.stream.resource_path.ends_with("/red-wins.wav") and voice.ending == "game-over",
		"A CPU tournament winner gets its own color followed by Game over")
	voice.advance_result(2.0)
	check(voice.ending == "game-over", "Winner audio finishes before the pause begins")
	voice.stop()
	voice.advance_result(0.49)
	check(not voice.playing, "Terminal cue waits half a second")
	voice.advance_result(0.01)
	check(voice.playing and voice.stream.resource_path.ends_with("/game-over.wav"), "Game over follows once")
	game.show_result("round_end")
	game.show_menu()
	check(not voice.playing and voice.ending == "", "Leaving the result cancels pending speech")
	game.announcement_level = game.AnnouncementLevel.OFF
	game.start_campaign()
	game.banner = game.FIGHT_CUE_FRAMES + 1
	game._physics_process(1.0 / 60.0)
	check(not voice.playing and game.music.playing, "Off silences the country and start, while the music plays")
	game.tournament.winners.assign([0])
	game.show_result("round_end")
	check(not voice.playing, "Off also silences results")
	game.queue_free()
	await process_frame

func close_campaign_round(game, winner: int) -> void:
	if winner >= 0:
		game.tournament.fighters[winner].points = 6
	game.tournament.frames_left = 1
	game._physics_process(1.0 / 60.0)
	check(game.phase == "round_end", "Campaign round resolves")

func score_deciding_hit(game, local_slot: int) -> void:
	game.banner = 0
	var fighter = game.tournament.fighters[local_slot]
	var opponent = game.tournament.fighters[(local_slot + 1) % game.tournament.fighters.size()]
	fighter.x = 280
	opponent.x = 312
	fighter.face = 1
	fighter.action = "sweep"
	fighter.committed = true
	fighter.age = fighter.impact_frame() - 1
	game._physics_process(1.0 / 60.0)
	check(game.phase == "round_end", "A clear hit decides the tiebreak")

func test_second_chance() -> void:
	var game = load("res://main.tscn").instantiate()
	var profile := OS.get_temp_dir().path_join("kumite-rematch-%d" % OS.get_process_id())
	game.language_settings_path = profile + ".language"
	game.title_settings_path = profile + ".settings"
	root.add_child(game)
	game.set_physics_process(false)
	for location in [0, 7]:
		game.show_tournament_setup()
		game.start_campaign()
		game.campaign.location = location
		game.start_campaign_round()
		# Red wins all three; White earns the courtyard by eight points to seven.
		for scores in [[4, 6, 2], [2, 6, 3], [2, 6, 2]]:
			for i in 3:
				game.tournament.fighters[i].points = scores[i]
			game.banner = 0
			game._physics_process(1.0 / 60.0)
			if game.campaign.round < 3:
				game.advance()
		check(game.campaign.stage == "courtyard" and game.campaign.points == [8, 18, 7]
			and game.announcer.ending.is_empty(), "A human runner-up has a chance before a terminal result")
		game.advance()
		check(game.phase == "courtyard" and game.pads == [game.LocalInput.KEYBOARD],
			"Only the runner-up's device is active in the courtyard")
		game.show_pause()
		game.resume_play()
		check(game.phase == "courtyard" and game.courtyard.mistakes == 0, "Resume the same courtyard attempt")
		# Station mechanics are exercised in courtyard.gd. Here verify both tournament exits.
		if location == 0:
			game.courtyard.mistakes = 1
			game.courtyard.fail("COURT_WATER")
			for i in game.courtyard.IMPACT_FRAMES:
				game._physics_process(1.0 / 60.0)
			check(game.phase == "round_end" and game.campaign.winner == 1 and not game.campaign.qualified
				and game.announcer.ending == "game-over", "A second courtyard error ends the solo tournament")
		else:
			game.courtyard.ring_age = game.courtyard.RING_FRAMES - 1
			game._physics_process(1.0 / 60.0)
			check(game.phase == "fight" and game.campaign.roster == [1, 0] and game.pads == [-2, -1]
				and game.tournament.rematch and game.tournament.fighters[0].points == 0
				and game.tournament.fighters[1].points == 0, "The gong starts a fresh duel with Red and White")
			check(game.announcer.playing and game.announcer.stream.resource_path.ends_with("/rematch.wav"),
				"The gong earns the Rematch call")
			game.tournament.frames_left = 1
			game.banner = 0
			game._physics_process(1.0 / 60.0)
			check(game.tournament.overtime and game.phase == "fight", "A tied rematch continues on the mat")
			score_deciding_hit(game, 1)
			check(game.won_tournament() and game.campaign.winner == 0 and game.announcer.ending == "tournament-won",
				"The challenger can win the China title in overtime")
	game.queue_free()
	await process_frame


func test_training_entries() -> void:
	var game = load("res://main.tscn").instantiate()
	var profile := OS.get_temp_dir().path_join("kumite-training-%d" % OS.get_process_id())
	game.language_settings_path = profile + ".language"
	game.title_settings_path = profile + ".settings"
	root.add_child(game)
	game.set_physics_process(false)
	game.tick_sound.stream = null
	game.show_menu()
	game.menu_buttons[game.MenuItem.TRAINING].pressed.emit()
	check(game.phase == "training_menu" and root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS,
		"Training uses the high-resolution menu renderer")
	for i in 4:
		game.overlay_buttons[i].pressed.emit()
		check(game.phase == "survival" and game.survival.mode == i, "Training starts timed discipline %d" % i)
		game.show_pause()
		game.overlay_buttons[1].pressed.emit()
		check(game.phase == "training_menu", "Leaving the discipline returns to Training")
	game.overlay_buttons[5].pressed.emit()
	check(game.phase == "bonus" and game.bonus.count == 1, "Training starts the six-ball shield exercise")
	game.pads[0] = 7
	for tick in 2200:
		if game.phase != "bonus":
			break
		var ball: Dictionary = game.bonus.ball
		if not ball.is_empty() and game.bonus.launch_wait == 1:
			var height := roundi((float(ball.target_y) - game.bonus.SHIELD_CENTER) / game.bonus.SHIELD_STEP)
			for axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
				var motion := InputEventJoypadMotion.new()
				motion.device = 7
				motion.axis = axis
				motion.axis_value = (int(ball.side) if axis == JOY_AXIS_LEFT_X else height) * 0.9
				game._input(motion)
		game._physics_process(1.0 / 60.0)
	check(game.phase == "bonus_end" and game.bonus.score == 600, "Player input deflects all six balls through the game")
	game.advance()
	check(game.phase == "bonus" and game.bonus.resolved == 0, "Replay starts a fresh ball exercise")
	game.show_pause()
	game.overlay_buttons[1].pressed.emit()
	check(game.phase == "training_menu", "Leaving ball practice returns to Training")
	game.overlay_buttons[6].pressed.emit()
	check(game.phase == "courtyard" and not game.campaign.active and game.pads.size() == 1, "Free courtyard starts outside the tournament")
	for success in [false, true]:
		if success:
			game.courtyard.ring_age = game.courtyard.RING_FRAMES - 1
		else:
			game.courtyard.mistakes = 1
			game.courtyard.fail("COURT_WATER")
		for i in game.courtyard.IMPACT_FRAMES:
			game._physics_process(1.0 / 60.0)
		check(game.phase == "courtyard_end" and game.courtyard.won == success, "Free courtyard result reflects success or failure")
		if success:
			game.overlay_buttons[1].pressed.emit()
			check(game.phase == "training_menu", "The courtyard result returns to Training")
		else:
			game.advance()
			check(game.phase == "courtyard" and game.courtyard.mistakes == 0, "Replay resets the free courtyard")
	game.overlay_buttons[7].pressed.emit()
	check(game.phase == "menu", "Back exits Training to the mode menu")
	game.queue_free()
	await process_frame
