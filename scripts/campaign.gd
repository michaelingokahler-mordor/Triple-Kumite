extends RefCounted

const CHINA_MUSIC = preload("res://assets/music/china.mp3")
const LOCATIONS := [
	{"country": "Japan", "venue": "VENUE_COASTAL_DOJO", "background": preload("res://assets/arena.png"),
		"music": preload("res://assets/music/japan.mp3")},
	{"country": "Marokko", "venue": "VENUE_KASBAH", "background": preload("res://assets/arena-morocco.png"),
		"music": preload("res://assets/music/morocco.mp3")},
	{"country": "Brasilien", "venue": "VENUE_RIO", "background": preload("res://assets/arena-rio.png"),
		"music": preload("res://assets/music/brazil.mp3"),
		"shader": preload("res://assets/rio_surf.gdshader")},
	{"country": "Thailand", "venue": "VENUE_BANGKOK", "background": preload("res://assets/arena-bangkok.png"),
		"music": preload("res://assets/music/thailand.mp3"),
		"shader": preload("res://assets/bangkok_reflection.gdshader")},
	{"country": "Südkorea", "venue": "VENUE_SEOUL", "background": preload("res://assets/arena-seoul.png"),
		"music": preload("res://assets/music/south-korea.mp3"),
		"scenery": preload("res://assets/seoul_banners.tscn")},
	{"country": "Frankreich", "venue": "VENUE_PARIS", "background": preload("res://assets/arena-paris.png"),
		"music": preload("res://assets/music/france.mp3"),
		"material": preload("res://assets/paris_reflections.tres")},
	{"country": "Indonesien", "venue": "VENUE_BOROBUDUR", "background": preload("res://assets/arena-borobudur.png"),
		"music": preload("res://assets/music/indonesia.mp3"),
		"material": preload("res://assets/borobudur_mist.tres")},
	{"country": "China", "venue": "VENUE_GREAT_WALL", "background": preload("res://assets/arena-jinshanling.png"),
		"music": CHINA_MUSIC},
]
const ROUNDS_PER_LOCATION := 3
const COUNTRY_NAMES := {
	"Japan": "COUNTRY_JAPAN",
	"Marokko": "COUNTRY_MOROCCO",
	"Brasilien": "COUNTRY_BRAZIL",
	"Thailand": "COUNTRY_THAILAND",
	"Südkorea": "COUNTRY_SOUTH_KOREA",
	"Frankreich": "COUNTRY_FRANCE",
	"Indonesien": "COUNTRY_INDONESIA",
	"China": "COUNTRY_CHINA",
}
const COUNTRY_CALLS := {
	"Japan": preload("res://assets/announcer/japan.wav"),
	"Marokko": preload("res://assets/announcer/morocco.wav"),
	"Brasilien": preload("res://assets/announcer/brazil.wav"),
	"Thailand": preload("res://assets/announcer/thailand.wav"),
	"Südkorea": preload("res://assets/announcer/south-korea.wav"),
	"Frankreich": preload("res://assets/announcer/france.wav"),
	"Indonesien": preload("res://assets/announcer/indonesia.wav"),
	"China": preload("res://assets/announcer/china.wav"),
}

var active := false
var location := 0
var round := 1
# The stage to continue with after the current fight's result screen.
var stage := "rounds"
var deciding := false
var contenders: Array[int] = []
var roster: Array[int] = []
var wins: Array[int] = []
var points: Array[int] = []
var ranking: Array[int] = []
var winner := -1
var finished := false
var qualified := false
var round_recorded := false

func start() -> void:
	active = true
	location = 0
	start_location()

func start_location() -> void:
	round = 1
	stage = "rounds"
	deciding = false
	finished = false
	qualified = false
	round_recorded = false
	winner = -1
	roster.assign([0, 1, 2])
	contenders.clear()
	ranking.clear()
	wins.assign([0, 0, 0])
	points.assign([0, 0, 0])

func record_round(round_winners: Array[int], human_slots: Array[bool], combat_points: Array[int]) -> void:
	if round_recorded or finished or stage == "courtyard":
		return
	if stage == "rematch" or deciding:
		if round_winners.size() != 1:
			return
		round_recorded = true
		var slot := roster[round_winners[0]]
		if stage == "rematch":
			complete_location(slot, human_slots)
		else:
			resolve_tiebreak(slot, human_slots)
		return

	round_recorded = true
	for i in roster.size():
		points[roster[i]] += combat_points[i]
	if round_winners.size() == 1:
		wins[roster[round_winners[0]]] += 1
	if round < ROUNDS_PER_LOCATION:
		return

	ranking.assign(roster)
	ranking.sort_custom(func(a: int, b: int) -> bool:
		if wins[a] == wins[b]:
			if points[a] == points[b]:
				return a < b # Tied CPUs keep their original seat order.
			return points[a] > points[b]
		return wins[a] > wins[b])
	for i in range(1, ranking.size()):
		var previous := ranking[i - 1]
		var current := ranking[i]
		if wins[previous] == wins[current] and points[previous] == points[current]:
			if contenders.is_empty():
				contenders.append(previous)
			contenders.append(current)
	check_tiebreak(human_slots)

func resolve_tiebreak(slot: int, human_slots: Array[bool]) -> void:
	# The winner takes the highest place still shared by the tied group.
	var place := ranking.find(contenders[0])
	ranking.erase(slot)
	ranking.insert(place, slot)
	contenders.erase(slot)
	check_tiebreak(human_slots)

func check_tiebreak(human_slots: Array[bool]) -> void:
	if contenders.size() > 1 and contenders.any(func(slot: int) -> bool: return human_slots[slot]):
		stage = "tiebreak"
		return
	contenders.clear()
	finish_ranking(human_slots)

func finish_ranking(human_slots: Array[bool]) -> void:
	if human_slots[ranking[1]]:
		stage = "courtyard"
	else:
		complete_location(ranking[0], human_slots)

func resolve_courtyard(success: bool, human_slots: Array[bool]) -> void:
	if stage != "courtyard":
		return
	if not success:
		complete_location(ranking[0], human_slots)
		return
	stage = "rematch"
	deciding = false
	round_recorded = false
	round += 1
	roster.assign([ranking[0], ranking[1]])

func complete_location(slot: int, human_slots: Array[bool]) -> void:
	stage = "complete"
	winner = slot
	finished = true
	qualified = has_next_location() and human_slots[winner]

func has_next_location() -> bool:
	return location + 1 < LOCATIONS.size()

static func country_name(country: String) -> String:
	return TranslationServer.translate(COUNTRY_NAMES[country])

func route_text() -> String:
	var countries := PackedStringArray()
	for stop in LOCATIONS:
		countries.append(country_name(stop.country).replace(" ", "\u00a0"))
	# Keep each arrow with its destination when the menu wraps the route.
	return " →\u00a0".join(countries)

func next_round() -> void:
	if not round_recorded or stage not in ["rounds", "tiebreak"]:
		return
	deciding = stage == "tiebreak"
	if deciding:
		roster.assign(contenders)
	round_recorded = false
	round += 1

func next_location() -> void:
	if not qualified:
		return
	location += 1
	start_location()
