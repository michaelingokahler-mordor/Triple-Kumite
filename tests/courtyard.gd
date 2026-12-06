extends SceneTree

const Court = preload("res://scripts/courtyard.gd")
const F = preload("res://scripts/fighter.gd")
const WALK := Vector3i(1, 0, 0)
const ADVANCE_LOW := Vector3i(1, 1, 0)
var errors: Array[String] = []

func _initialize() -> void:
	var c := Court.new()
	for pad in [false, true]:
		c.start()
		ticks(c, 3600)
		check(not c.finished and c.mistakes == 0 and c.x == c.ENTRANCE, "No time limit")
		# Small steps and held movement stop before the starting bank's edge.
		ticks(c, 120, Vector3i(1, 0, F.PAD_MOVE) if pad else WALK)
		check(c.mistakes == 0 and c.x <= c.WATER_LEFT - c.STANCE_HALF_WIDTH,
			"Walking from the start keeps both feet on the bank")
		cross_posts(c, pad)
		ticks(c, 10, WALK)
		c.tick(Vector3i(1, 1, F.PAD_JUMP if pad else 1))
		ticks(c, F.ROLL_FRAMES + 2)
		check(c.mistakes == 0 and c.stage == c.Gate.DUMMY, "Forward roll clears the beam")
		ticks(c, 24, WALK)
		var crouch := Vector3i(1, 1, F.PAD_MOVE) if pad else ADVANCE_LOW
		ticks(c, 105, crouch)
		check(c.mistakes == 0 and c.stage == c.Gate.GONG, "Crouched movement clears the rotating arms")
		var kick := Vector3i(1, 0, F.PAD_KICK if pad else 1)
		c.tick(kick)
		ticks(c, 35)
		check(not c.finished and c.ring_age < 0, "A distant kick misses the gong")
		ticks(c, 25, WALK)
		c.tick(kick)
		ticks(c, 16)
		check(c.ring_age >= 0 and not c.finished, "The gong rings on the kick impact frame")
		ticks(c, 60)
		check(c.finished and c.won and c.mistakes == 0, "A complete clean run wins")

	c.start()
	cross_posts(c, false)
	ticks(c, 65, WALK)
	check(c.mistakes == 1, "Walking into the padded beam costs an attempt")
	ticks(c, c.IMPACT_FRAMES)
	check(c.stage == c.Gate.POSTS and c.pole == 0 and c.x == c.ENTRANCE and c.impact_key == "" and not c.finished, "The entire course resets on the first error")
	# Rolling into the water is still a mistake, while walking at the bank is safe.
	c.tick(Vector3i(1, 1, 1))
	ticks(c, F.ROLL_FRAMES + 2)
	ticks(c, c.IMPACT_FRAMES)
	check(c.finished and not c.won and c.mistakes == 2, "Falling in the water on the second attempt ends the course")
	c.start()
	cross_posts(c, true)
	ticks(c, 10, WALK)
	c.tick(Vector3i(1, 1, F.PAD_JUMP))
	ticks(c, 160, WALK)
	check(c.mistakes > 0, "Walking upright into the dummy costs an attempt")

	for frame in 208:
		c.clock = frame
		var beam: Vector2 = c.beam_position()
		check(is_equal_approx(beam.distance_to(Vector2(c.BEAM_X, c.BEAM_PIVOT_Y)), c.BEAM_ROPE_LENGTH),
			"Pendulum follows a fixed-length suspension")
		for edge in [-1, 1]:
			c.stage = c.Gate.BEAM
			c.action = "idle"
			c.impact_key = ""
			c.x = beam.x + edge * (c.BEAM_HALF_WIDTH + 0.1)
			c.check_obstacles()
			check(c.impact_key == "", "Outside the visible padded beam is safe")
			c.stage = c.Gate.BEAM
			c.x = beam.x + edge * (c.BEAM_HALF_WIDTH - 0.1)
			c.check_obstacles()
			check(c.impact_key == "COURT_BEAM_HIT", "The visible padded beam matches its collision")

	var dummy = load("res://scripts/courtyard_dummy.gd")
	var previous_tip := Vector3.ZERO
	for frame in 101:
		c.clock = frame
		var tip: Vector3 = dummy.arm_point(Vector3(c.ARM_LENGTH, 0, 0), c.arm_angle())
		if frame > 0:
			check(tip.distance_to(previous_tip) < 2.1, "The padded end rotates continuously across the loop")
		previous_tip = tip
		# The socket on the turning shaft and the radial arm have the same
		# projected position for the whole turn, including both end-on views.
		var socket: Vector3 = dummy.arm_point(Vector3(dummy.RADIUS, 0, 0), c.arm_angle())
		var rim: Vector2 = dummy.cylinder_point(PI / 2 + c.arm_angle(), 0, dummy.RADIUS)
		check(rim.is_equal_approx(Vector2(socket.x, socket.y)), "Shaft and arm stay locked together")
		if frame == 25 or frame == 75:
			var opposite: Vector3 = dummy.arm_point(Vector3(-c.ARM_LENGTH, 0, 0), c.arm_angle())
			check(is_equal_approx(tip.x, opposite.x) and tip.z * opposite.z < 0,
				"End-on arms align on screen on opposite sides of the trunk")
		c.stage = c.Gate.DUMMY
		c.action = "idle"
		c.impact_key = ""
		c.x = c.DUMMY_X + c.arm_extent() + 0.1
		c.check_obstacles()
		check(c.impact_key == "", "Outside the projected rotating arm is safe")
		c.x = c.DUMMY_X + c.arm_extent() - 0.1
		c.check_obstacles()
		check(c.impact_key == "COURT_DUMMY_HIT", "Projected arm width matches collision")

	for message in errors:
		printerr(message)
	print("COURTYARD ", "PASS" if errors.is_empty() else "FAIL")
	quit(0 if errors.is_empty() else 1)

func cross_posts(c, pad: bool) -> void:
	for step in range(1, 5):
		var jump := Vector3i(1, -1, F.PAD_JUMP if pad else 0)
		c.tick(jump)
		ticks(c, F.JUMP_FRAMES, jump if not pad else Vector3i.ZERO)
		check(c.action == "landing" and c.pole == step, "Land on support %d" % step)
		if step < 4:
			check(is_equal_approx(c.x, float(c.POST_X[step - 1])), "Land centered on the platform")
			check(c.POST_HALF_WIDTH >= c.STANCE_HALF_WIDTH, "The platform supports the complete stance")
		var landed_x: float = c.x
		ticks(c, c.SETTLE_FRAMES - 1, WALK)
		check(c.action == "landing" and c.x == landed_x, "The landing remains stable")
		ticks(c, 2)
	check(c.stage == c.Gate.BEAM, "Three posts lead to the far bank")

func ticks(c, count: int, command := Vector3i.ZERO) -> void:
	for i in count:
		c.tick(command)

func check(ok: bool, message: String) -> void:
	if not ok:
		errors.append(message)
