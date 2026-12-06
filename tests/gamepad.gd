extends SceneTree

const LocalInput = preload("res://scripts/local_input.gd")
const Fighter = preload("res://scripts/fighter.gd")

var failures: Array[String] = []
var checks := 0
var integration_finished := false

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)

func axis(controls, device: int, which: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = which
	event.axis_value = value
	controls.receive(event)

func stick(controls, direction: Vector2i, device: int = 7) -> void:
	axis(controls, device, JOY_AXIS_LEFT_X, direction.x * 0.8)
	axis(controls, device, JOY_AXIS_LEFT_Y, direction.y * 0.8)

func button(controls, which: JoyButton, pressed: bool, device: int = 7) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = which
	event.pressed = pressed
	controls.receive(event)

func run() -> void:
	test_combinations()
	test_short_presses()
	test_triggers()
	test_aliases_and_devices()
	test_buffer_and_rolls()
	test_turning_threat_and_legacy_input()
	await test_remapping()
	await test_game_entry()
	check(integration_finished, "The complete game entry test reaches its final assertion")
	for failure in failures:
		printerr(failure)
	print("GAMEPAD checks=%d failures=%d" % [checks, failures.size()])
	quit(int(not failures.is_empty()))

func test_combinations() -> void:
	# Literal expectations from the approved table, viewed facing right.
	var directions := [Vector2i.ZERO, Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0),
		Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
	var expected := [
		["idle", "headbutt", "punch", "punch", "duck_punch", "duck_punch", "turn_duck_punch", "turn_punch", "turn_punch"],
		["idle", "high", "high", "body", "shin", "sweep", "turn_sweep", "turn_kick", "turn_kick"],
		["idle", "jump", "double", "flying", "roll_forward", "jump", "roll_back", "flip", "double"],
	]
	for facing in [1, -1]:
		for group in 3:
			for i in directions.size():
				for source in 2:
					var controls := LocalInput.new()
					var direction: Vector2i = directions[i]
					direction.x *= facing
					stick(controls, direction)
					if source == 0:
						button(controls, [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X][group], true)
					elif group == 0:
						button(controls, JOY_BUTTON_RIGHT_SHOULDER, true)
					else:
						axis(controls, 7, JOY_AXIS_TRIGGER_RIGHT if group == 1 else JOY_AXIS_TRIGGER_LEFT, 0.8)
					var fighter := Fighter.new()
					fighter.reset(320.0, facing)
					fighter.step(controls.combat_command(7), false)
					check(fighter.action == expected[group][i], "Mapping face=%d group=%d source=%d direction=%s expected %s, got %s" %
						[facing, group, source, direction, expected[group][i], fighter.action])

func test_short_presses() -> void:
	var controls := LocalInput.new()
	stick(controls, Vector2i(1, -1))
	button(controls, JOY_BUTTON_A, true)
	button(controls, JOY_BUTTON_A, false)
	stick(controls, Vector2i.ZERO)
	var fighter := Fighter.new()
	var impacts := 0
	for tick in 65:
		fighter.step(controls.combat_command(7), false)
		impacts += int(fighter.attack_live)
	check(impacts == 1, "A press and release between physics steps completes exactly one attack")

	controls = LocalInput.new()
	fighter = Fighter.new()
	stick(controls, Vector2i(1, 0))
	button(controls, JOY_BUTTON_B, true)
	impacts = 0
	for tick in 100:
		fighter.step(controls.combat_command(7), false)
		impacts += int(fighter.attack_live)
	check(impacts == 1, "Holding an attack button never repeats the attack")

	controls = LocalInput.new()
	fighter = Fighter.new()
	button(controls, JOY_BUTTON_A, true)
	fighter.step(controls.combat_command(7), false)
	stick(controls, Vector2i(1, -1))
	impacts = 0
	for tick in 40:
		fighter.step(controls.combat_command(7), false)
		impacts += int(fighter.attack_live)
	check(impacts == 0, "A button pressed in neutral stays inactive when the held stick later moves")
	controls = LocalInput.new()
	fighter = Fighter.new()
	stick(controls, Vector2i(0, -1))
	for tick in 4:
		fighter.step(controls.combat_command(7), false)
	stick(controls, Vector2i(1, -1))
	button(controls, JOY_BUTTON_A, true)
	fighter.step(controls.combat_command(7), false)
	check(fighter.action == "punch" and fighter.lift == 0, "Moving through up before a punch never starts an unwanted jump")

func test_triggers() -> void:
	for trigger in [JOY_AXIS_TRIGGER_RIGHT, JOY_AXIS_TRIGGER_LEFT]:
		var controls := LocalInput.new()
		stick(controls, Vector2i(1, 0))
		axis(controls, 7, trigger, 0.60)
		var fighter := Fighter.new()
		fighter.step(controls.combat_command(7), false)
		check(fighter.action == ("body" if trigger == JOY_AXIS_TRIGGER_RIGHT else "flying"),
			"RT and LT start the same moves as B and X")
		for value in [0.54, 0.41, 0.58, 0.85]:
			axis(controls, 7, trigger, value)
			check(controls.combat_command(7).z == 4, "Trigger noise does not generate another press")
		axis(controls, 7, trigger, 0.2)
		controls.combat_command(7)
		axis(controls, 7, trigger, 0.8)
		check(controls.combat_command(7).z == (6 if trigger == JOY_AXIS_TRIGGER_RIGHT else 7),
			"A released trigger can start a new move")

func test_aliases_and_devices() -> void:
	var controls := LocalInput.new()
	stick(controls, Vector2i(1, -1))
	button(controls, JOY_BUTTON_RIGHT_SHOULDER, true)
	check(controls.combat_command(7) == Vector3i(1, -1, 5), "RB is a punch alias")
	button(controls, JOY_BUTTON_A, true)
	check(controls.combat_command(7).z == 4, "Pressing A while RB is held does not duplicate the punch")
	button(controls, JOY_BUTTON_RIGHT_SHOULDER, false)
	button(controls, JOY_BUTTON_A, false)
	button(controls, JOY_BUTTON_A, true)
	check(controls.combat_command(7).z == 5, "Releasing both aliases rearms the punch")
	button(controls, JOY_BUTTON_LEFT_SHOULDER, true, 9)
	var other := Fighter.new()
	other.step(controls.combat_command(9), false)
	check(other.face == -1 and other.x == 320, "LB turns only its own player in place")
	check(controls.combat_command(7).z == 4, "Devices do not consume each other's action")
	button(controls, JOY_BUTTON_A, false)
	button(controls, JOY_BUTTON_A, true)
	controls.forget(7)
	check(controls.combat_command(7).z == 4, "Disconnect discards the pending attack")

func test_buffer_and_rolls() -> void:
	var fighter := Fighter.new()
	fighter.step(Vector3i(1, -1, 5), false)
	for tick in 23:
		fighter.step(Vector3i(0, 0, 4), false)
	fighter.step(Vector3i(1, 0, 6), false)
	for tick in 4:
		fighter.step(Vector3i(0, 0, 4), false)
	check(fighter.action == "body", "A short next attack near the end of recovery is buffered")
	for facing in [1, -1]:
		for forward in [true, false]:
			fighter = Fighter.new()
			fighter.reset(320.0, facing)
			fighter.step(Vector3i(facing if forward else -facing, 1, 7), false)
			var expected := "roll_forward" if forward else "roll_back"
			check(fighter.action == expected and fighter.lift == 0, "A ground roll starts without jumping")
			for tick in 12:
				fighter.step(Vector3i(0, 0, 4), false)
			check((fighter.x - 320) * facing * (1 if forward else -1) > 20 and fighter.face == facing and fighter.lift == 0,
				"Roll direction mirrors correctly and keeps facing and ground contact")
			var attacker := Fighter.new()
			attacker.reset(fighter.x - 25.0, 1)
			attacker.action = "punch"
			attacker.attack_live = true
			check(not attacker.can_hit(fighter), "A high punch passes over a ground roll")
			attacker.action = "sweep"
			check(attacker.can_hit(fighter), "A ground roll remains vulnerable to a sweep")
			for tick in 50:
				fighter.step(Vector3i(0, 0, 4), false)
			check(fighter.action == "idle", "Releasing the button finishes a single roll")
		fighter.reset(610.0, facing)
		fighter.step(Vector3i(1, 1, 7), false)
		for tick in 40:
			fighter.step(Vector3i(0, 0, 4), false)
		check(fighter.x <= 612 and fighter.x >= 28, "Rolls stay inside arena boundaries")

func game_button(game, device: int, code: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = code
	event.pressed = pressed
	game._input(event)

func game_trigger(game, device: int, code: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = code
	event.axis_value = value
	game._input(event)

func test_remapping() -> void:
	var path := OS.get_temp_dir().path_join("kumite-pad-remap-%d.cfg" % OS.get_process_id())
	var scene := load("res://main.tscn") as PackedScene
	var game = scene.instantiate()
	game.title_settings_path = path
	root.add_child(game)
	game.set_physics_process(false)
	game.overlay_buttons[game.TitleItem.SETTINGS].pressed.emit()
	game.overlay_buttons[game.SettingsItem.CONTROLS].pressed.emit()
	game.overlay_buttons[2].pressed.emit()
	game.pad_profile_button.pressed.emit()
	var mapping = game.controls.pad_bindings
	var slots: Array = mapping.DEFAULTS.keys()
	check(game.pad_profile == 1 and game.editing_keys and not game.help_keyboard, "Edit the second player's pad")
	game.overlay_buttons[slots.find("special")].grab_focus()
	game_button(game, 9, JOY_BUTTON_A, true)
	game_button(game, 9, JOY_BUTTON_A, false)
	game_button(game, 7, JOY_BUTTON_B, true)
	game_button(game, 7, JOY_BUTTON_B, false)
	check(game.binding_action == "special", "Another pad cannot interrupt an active capture")
	game_trigger(game, 9, JOY_AXIS_TRIGGER_RIGHT, 0.41)
	check(game.binding_action == "special", "Analog noise does not bind a trigger")
	game_trigger(game, 9, JOY_AXIS_TRIGGER_RIGHT, 0.75)
	game_trigger(game, 9, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	check(mapping.profiles[1].special == "RT" and mapping.profiles[1].kick_alt == "Y", "RT swaps with the special move on Y")
	check(mapping.profiles[0] == mapping.DEFAULTS and mapping.profiles[2] == mapping.DEFAULTS, "Editing one seat preserves both other profiles")
	game.overlay_buttons[slots.find("punch")].pressed.emit()
	game_button(game, 9, JOY_BUTTON_START, true)
	game_button(game, 9, JOY_BUTTON_START, false)
	check(game.editing_keys and game.binding_action.is_empty(), "Start cancels capture")
	game.overlay_buttons[slots.find("punch")].pressed.emit()
	game_button(game, 9, JOY_BUTTON_B, true)
	game_button(game, 9, JOY_BUTTON_B, false)
	check(game.editing_keys and mapping.profiles[1].punch == "B" and mapping.profiles[1].kick == "A", "B is bindable in capture")
	game_button(game, 9, JOY_BUTTON_B, true)
	game_button(game, 9, JOY_BUTTON_B, false)
	check(not game.editing_keys and game.phase == "help", "B still goes back in the menu")
	game.queue_free()
	await process_frame
	game = scene.instantiate()
	game.title_settings_path = path
	root.add_child(game)
	game.set_physics_process(false)
	mapping = game.controls.pad_bindings
	check(mapping.profiles[1].special == "RT" and mapping.profiles[1].punch == "B", "A new game loads both custom buttons")
	game.start_training_duel()
	game.banner = 0
	game.campaign.start()
	game.campaign.roster.assign([1, 0])
	game.tournament_seats.assign([7, 9, 15])
	game.pads.assign([9, 7])
	var specials: Array[Vector2i] = []
	game.tournament.fighters[0].special_requested.connect(func(direction: Vector2i): specials.append(direction))
	game_trigger(game, 9, JOY_AXIS_TRIGGER_RIGHT, 0.8)
	var command: Vector3i = game.fighter_input(0)
	check(command == Vector3i(0, 0, Fighter.PAD_SPECIAL), "Rematch fighter zero uses original player two's special")
	game.tournament.fighters[0].step(command, false)
	game_trigger(game, 9, JOY_AXIS_TRIGGER_RIGHT, 0.48)
	game_trigger(game, 9, JOY_AXIS_TRIGGER_RIGHT, 0.85)
	command = game.fighter_input(0)
	game.tournament.fighters[0].step(command, false)
	check(command.z == Fighter.PAD_MOVE and specials == [Vector2i.ZERO], "The fighter receives one special request per press")
	game_trigger(game, 9, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	game_button(game, 7, JOY_BUTTON_Y, true)
	check(game.fighter_input(1).z == Fighter.PAD_SPECIAL, "Player one retains Y even in another roster position")
	game_button(game, 7, JOY_BUTTON_Y, false)
	game_button(game, 9, JOY_BUTTON_DPAD_RIGHT, true)
	game_button(game, 9, JOY_BUTTON_Y, true)
	check(game.fighter_input(0).z == Fighter.PAD_KICK, "Y now sends the displaced kick for player two")
	game_button(game, 9, JOY_BUTTON_Y, false)
	game_button(game, 9, JOY_BUTTON_B, true)
	check(game.fighter_input(0).z == Fighter.PAD_PUNCH, "Player two's B sends a punch during gameplay")
	game_button(game, 9, JOY_BUTTON_B, false)
	game.show_help()
	game.switch_help_layout()
	game.overlay_buttons[2].pressed.emit()
	check(game.pad_profile == 1, "The controls page starts on the active gamepad seat")
	game.overlay_buttons[slots.size()].pressed.emit()
	var saved := ConfigFile.new()
	saved.load(path)
	check(saved.get_value("gamepads", "2", {}) == mapping.DEFAULTS and mapping.profiles[1] == mapping.DEFAULTS, "Restoring the selected profile is persistent")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(path)

func test_game_entry() -> void:
	var game = load("res://main.tscn").instantiate()
	game.title_settings_path = OS.get_temp_dir().path_join("kumite-gamepad-%d.cfg" % OS.get_process_id())
	root.add_child(game)
	game.set_physics_process(false)
	game.tick_sound.stream = null
	game.show_menu()
	var press := InputEventJoypadButton.new()
	press.device = 7
	press.pressed = true
	press.button_index = JOY_BUTTON_Y
	game._input(press)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_Y
	key.keycode = KEY_Y
	key.pressed = true
	game._input(key)
	check(game.phase == "menu", "Y on either device leaves the mode menu unchanged")
	key.physical_keycode = KEY_H
	key.keycode = KEY_H
	game._input(key)
	check(game.phase == "help", "H opens the controls reference")
	game.back_or_pause()
	game.menu_buttons[game.MenuItem.TRAINING].pressed.emit()
	game.overlay_buttons[4].pressed.emit()
	game.pads[0] = 7
	game.banner = 0
	stick(game.controls, Vector2i(1, 0))
	press.button_index = JOY_BUTTON_B
	game._input(press)
	game._physics_process(1.0 / 60.0)
	check(game.phase == "fight" and game.tournament.fighters[0].action == "body", "B delivers a kick in the training duel")
	press.button_index = JOY_BUTTON_Y
	game._input(press)
	check(game.phase == "fight", "Y leaves a live duel running")
	game.show_training_menu()
	game.overlay_buttons[4].pressed.emit()
	game.pads[0] = 7
	game.banner = 0
	stick(game.controls, Vector2i(0, -1))
	press.button_index = JOY_BUTTON_X
	game._input(press)
	game._physics_process(1.0 / 60.0)
	check(game.tournament.fighters[0].action == "jump", "X starts a jump through the normal input callback")
	press.button_index = JOY_BUTTON_START
	game._input(press)
	check(game.phase == "pause", "Start still pauses")
	press.button_index = JOY_BUTTON_A
	game._input(press)
	check(game.phase == "fight", "A resumes from pause")
	game._physics_process(1.0 / 60.0)
	check(game.tournament.fighters[0].action == "jump", "A used to resume does not queue a punch")
	game.show_tournament_setup()
	game.start_campaign()
	game.announcer.stop()
	game.pads[0] = 7
	game.tournament_seats[0] = 7
	game.banner = 1
	stick(game.controls, Vector2i(1, -1))
	press.button_index = JOY_BUTTON_A
	press.pressed = false
	game._input(press)
	press.pressed = true
	game._input(press)
	game._physics_process(1.0 / 60.0)
	check(not Fighter.ATTACKS.has(game.tournament.fighters[0].action)
		and game.tournament.frames_left == 1799, "The final countdown tick discards pre-fight attack presses")
	game.queue_free()
	# Let the audio mixer retire the stopped opening announcement before quitting.
	await create_timer(0.5).timeout
	integration_finished = true

func test_turning_threat_and_legacy_input() -> void:
	var match_state = load("res://scripts/tournament.gd").new()
	for facing in [1, -1]:
		var attacker := Fighter.new()
		attacker.reset(320, facing)
		attacker.step(Vector3i(-facing, 1, 5), false)
		check(match_state.is_attack_threat(attacker, 25.0 * facing),
			"CPU recognizes the side threatened by a turning crouched punch")
	var fighter := Fighter.new()
	fighter.step(Vector3i(0, 0, 8), false)
	fighter.step(Vector3i(-1, -1, 0), false)
	fighter.step(Vector3i.ZERO, false)
	check(fighter.action == "idle", "An instant gamepad turn preserves keyboard attack release behavior")
