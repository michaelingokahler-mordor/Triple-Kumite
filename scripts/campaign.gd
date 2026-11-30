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
var deciding := false
var contenders: Array[int] = []
var roster: Array[int] = []
var wins: Array[int] = []
var winner := -1
var finished := false
var qualified := false

func start() -> void:
	active = true
	location = 0
	start_location()

func start_location() -> void:
	round = 1
	deciding = false
	finished = false
	qualified = false
	winner = -1
	roster.assign([0, 1, 2])
	contenders.clear()
	wins.assign([0, 0, 0])

func record_round(round_winners: Array[int], human_slots: Array[bool]) -> void:
	if deciding:
		if round_winners.size() == 1:
			complete_location(roster[round_winners[0]], human_slots)
		return
	if round_winners.size() == 1:
		wins[roster[round_winners[0]]] += 1
	if round < ROUNDS_PER_LOCATION:
		return
	var best: int = wins.max()
	for slot in wins.size():
		if wins[slot] == best:
			contenders.append(slot)
	if contenders.size() == 1:
		complete_location(contenders[0], human_slots)

func complete_location(slot: int, human_slots: Array[bool]) -> void:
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
	if not deciding and round == ROUNDS_PER_LOCATION:
		deciding = true
		roster.assign(contenders)
	round += 1

func next_location() -> void:
	location += 1
	start_location()
