extends SceneTree

const Campaign = preload("res://scripts/campaign.gd")
const Tournament = preload("res://scripts/tournament.gd")
const TWO_HUMANS: Array[bool] = [false, true, true]
const IDLE := Vector3i.ZERO
const PUNCH_RIGHT := Vector3i(1, -1, 0)
const PUNCH_LEFT := Vector3i(-1, -1, 0)

var failures: Array[String] = []

func _initialize() -> void:
	test_standings()
	test_tied_places()
	test_cpu_only_ties()
	test_three_way_tie()
	test_tiebreak_combat()
	test_rematch_combat()
	for failure in failures:
		printerr(failure)
	print("Campaign ranking: %d failures" % failures.size())
	quit(int(not failures.is_empty()))

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)

func test_standings() -> void:
	var campaign := Campaign.new()
	campaign.start()
	campaign.record_round([0], TWO_HUMANS, [6, 4, 0])
	campaign.record_round([0], TWO_HUMANS, [6, 4, 0])
	campaign.next_round()
	campaign.record_round([0], TWO_HUMANS, [6, 5, 4])
	campaign.next_round()
	campaign.record_round([1], TWO_HUMANS, [0, 6, 2])
	check(campaign.wins == [2, 1, 0] and campaign.points == [12, 15, 6],
		"Each regular result contributes its wins and combat points exactly once")
	check(campaign.ranking == [0, 1, 2] and campaign.stage == "courtyard",
		"Wins outrank combat points and a human in second place enters the courtyard")
	campaign.resolve_courtyard(false, TWO_HUMANS)
	check(campaign.finished and campaign.winner == 0 and not campaign.qualified,
		"Failed courtyard awards the location to the CPU in first place")

	campaign.start()
	campaign.record_round([0], TWO_HUMANS, [6, 5, 0])
	campaign.next_round()
	campaign.record_round([1], TWO_HUMANS, [1, 6, 4])
	campaign.next_round()
	campaign.record_round([2], TWO_HUMANS, [1, 3, 6])
	check(campaign.wins == [1, 1, 1] and campaign.ranking == [1, 2, 0]
		and campaign.stage == "courtyard", "Accumulated combat points separate tied win counts")

func test_tied_places() -> void:
	var campaign := Campaign.new()
	campaign.start()
	campaign.record_round([0], TWO_HUMANS, [6, 0, 0])
	campaign.next_round()
	campaign.record_round([1], TWO_HUMANS, [0, 6, 0])
	campaign.next_round()
	campaign.record_round([0, 1], TWO_HUMANS, [2, 2, 0])
	campaign.next_round()
	check(campaign.deciding and campaign.roster == [0, 1], "Only the tied leaders fight for first")
	campaign.record_round([1], TWO_HUMANS, [0, 2])
	check(campaign.ranking == [1, 0, 2] and campaign.finished and campaign.winner == 1
		and campaign.qualified, "A CPU runner-up makes the human leader the immediate winner")
	campaign.next_location()
	check(campaign.location == 1 and campaign.stage == "rounds" and campaign.roster == [0, 1, 2]
		and campaign.points == [0, 0, 0], "New location resets the combatants and standings")

	for i in 3:
		campaign.record_round([1], TWO_HUMANS, [0, 6, 0])
		campaign.next_round()
	check(campaign.roster == [0, 2], "Only the tied runners-up fight for second")
	campaign.record_round([1], TWO_HUMANS, [0, 2])
	check(campaign.roster == [0, 2] and campaign.ranking == [1, 2, 0],
		"Tiebreak winner maps through the active roster to the original seat")
	campaign.resolve_courtyard(true, TWO_HUMANS)
	check(campaign.stage == "rematch" and campaign.roster == [1, 2] and not campaign.deciding,
		"Successful courtyard starts a full rematch for the two highest places")
	campaign.record_round([1], TWO_HUMANS, [2, 6])
	check(campaign.finished and campaign.winner == 2 and campaign.qualified
		and campaign.points == [0, 18, 0], "The rematch winner qualifies with the original seat")

func test_three_way_tie() -> void:
	var campaign := Campaign.new()
	campaign.start()
	campaign.location = Campaign.LOCATIONS.size() - 1
	for i in 3:
		var combat_points: Array[int] = [0, 0, 0]
		combat_points[i] = 6
		campaign.record_round([i], TWO_HUMANS, combat_points)
		campaign.next_round()
	check(campaign.deciding and campaign.contenders == [0, 1, 2], "All three enter a full tie")
	campaign.record_round([1], TWO_HUMANS, [0, 2, 0])
	check(campaign.ranking[0] == 1 and not campaign.finished and campaign.stage == "tiebreak",
		"The first clear scorer secures first place and leaves the tiebreak")
	campaign.next_round()
	check(campaign.roster == [0, 2], "The remaining two fight for second")
	campaign.record_round([1], TWO_HUMANS, [1, 3])
	check(campaign.ranking == [1, 2, 0] and campaign.points == [6, 6, 6],
		"Both tiebreaks preserve the original three rounds' combat points")
	campaign.resolve_courtyard(true, TWO_HUMANS)
	campaign.record_round([0], TWO_HUMANS, [6, 1])
	check(campaign.winner == 1 and campaign.finished and not campaign.qualified,
		"A successful defense in China ends the tournament")
	campaign.next_location()
	check(campaign.location == Campaign.LOCATIONS.size() - 1 and campaign.finished,
		"The final location cannot advance")

func test_cpu_only_ties() -> void:
	var human_slots: Array[bool] = [true, false, false]
	var campaign := Campaign.new()
	for white_leads in [true, false]:
		campaign.start()
		for i in 3:
			if white_leads:
				campaign.record_round([0], human_slots, [6, 0, 0])
			else:
				campaign.record_round([1, 2], human_slots, [0, 3, 3])
			campaign.next_round()
		var winner := 0 if white_leads else 1
		check(campaign.finished and campaign.winner == winner and campaign.contenders.is_empty()
			and campaign.qualified == white_leads and campaign.round == 3,
			"Tied CPUs are ranked in seat order without a fight, including a tie for first")

func test_tiebreak_combat() -> void:
	var fight := Tournament.new()
	fight.start(3, 3, false)
	fight.sudden_death = true
	fight.frames_left = 1
	fight.tick([IDLE, IDLE, IDLE])
	check(not fight.finished, "Time alone cannot decide a tiebreak")
	fight.fighters[0].x = 295.0
	fight.fighters[1].x = 320.0
	fight.fighters[2].x = 345.0
	for i in 20:
		fight.tick([PUNCH_RIGHT, IDLE, PUNCH_LEFT])
		if fight.hits > 0:
			break
	check(fight.hits > 0 and not fight.finished, "Two attackers on the same target leave the tie open")
	for i in 120:
		fight.tick([IDLE, IDLE, IDLE])
	fight.fighters[0].x = 295.0
	fight.fighters[1].x = 320.0
	fight.fighters[1].face = 1
	fight.fighters[2].x = 345.0
	for i in 20:
		fight.tick([IDLE, Vector3i(-1, -1, 1), IDLE])
		if fight.finished:
			break
	check(fight.hits == 2 and fight.winners == [1], "One double kick is an unambiguous single scorer")

func test_rematch_combat() -> void:
	var fight := Tournament.new()
	fight.start(2, 2, false)
	fight.rematch = true
	check(fight.fighters[0].points == 0 and fight.fighters[1].points == 0, "Both finalists start at zero")
	fight.fighters[1].points = 6
	fight.tick([IDLE, IDLE])
	check(fight.finished and fight.winners == [1], "Six points end a regulation rematch")

	fight.reset_round()
	fight.frames_left = 1
	fight.fighters[1].round_score = 400
	fight.tick([IDLE, IDLE])
	check(fight.finished and fight.winners == [1], "At timeout the normal secondary score separates equal points")

	fight.reset_round()
	fight.frames_left = 1
	fight.tick([IDLE, IDLE])
	check(fight.overtime and not fight.finished and fight.winners.is_empty(),
		"A complete draw at timeout continues the same fight in overtime")
	fight.fighters[0].x = 300.0
	fight.fighters[1].x = 325.0
	for i in 20:
		fight.tick([PUNCH_RIGHT, PUNCH_LEFT])
		if fight.hits > 0:
			break
	check(fight.hits == 2 and not fight.finished and fight.frames_left == 0,
		"Simultaneous hits in overtime keep both in play")
	for i in 120:
		fight.tick([IDLE, IDLE])
	fight.fighters[0].x = 300.0
	fight.fighters[1].x = 325.0
	for i in 20:
		fight.tick([IDLE, PUNCH_LEFT])
		if fight.finished:
			break
	check(fight.winners == [1] and fight.finished, "The next sole scorer wins overtime")

	fight.reset_round()
	for i in 2:
		fight.fighters[i].points = 5
	fight.fighters[0].x = 300.0
	fight.fighters[1].x = 325.0
	for i in 20:
		fight.tick([PUNCH_RIGHT, PUNCH_LEFT])
		if fight.hits > 0:
			break
	check(fight.overtime and not fight.finished and fight.fighters[0].points == 6
		and fight.fighters[1].points == 6, "Simultaneous tied scores of six keep the rematch live")

	fight.start(2, 0, false)
	fight.rematch = true
	fight.frames_left = 1
	fight.random.seed = 13
	fight.tick([IDLE, IDLE])
	for i in 1800:
		fight.tick([fight.computer_command(0), fight.computer_command(1)])
		if fight.finished:
			break
	check(fight.finished and fight.winners.size() == 1, "Computer reactions still run with an expired clock")
