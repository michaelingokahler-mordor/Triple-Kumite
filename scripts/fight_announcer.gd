extends AudioStreamPlayer

const WINNERS := ["white-wins", "red-wins", "blue-wins"]
const QUALIFICATIONS := ["white-qualified", "red-qualified", "blue-qualified"]
const TECHNIQUES := {
	"punch": "punch", "duck_punch": "punch", "turn_punch": "punch", "turn_duck_punch": "punch",
	"shin": "low-kick", "body": "kick", "high": "high-kick", "turn_kick": "high-kick",
	"sweep": "sweep", "turn_sweep": "sweep", "headbutt": "headbutt", "double": "kick",
}

var next_hit_at := 0
var ending := ""
var ending_delay := 0.0

func clear_calls() -> void:
	stop()
	stream_paused = false
	ending = ""

func say(cue: String) -> void:
	stream = load("res://assets/announcer/calls/%s.wav" % cue)
	play()

func say_start(country_call: AudioStream) -> void:
	say("start-" + country_call.resource_path.get_file().get_basename())

static func winner_cue(slot: int) -> String:
	return "draw" if slot < 0 else WINNERS[slot]

func say_result(first_cue: String, final_cue: String = "") -> void:
	clear_calls()
	say(first_cue)
	ending = final_cue
	ending_delay = 0.5

func advance_result(delta: float) -> void:
	if ending.is_empty() or playing or stream_paused:
		return
	ending_delay -= delta
	if ending_delay <= 0.00001:
		say(ending)
		ending = ""

static func hit_cue(hits: Array, include_techniques: bool) -> String:
	var attackers := {}
	var flying := false
	for hit in hits:
		if attackers.has(hit.attacker):
			return "double-hit"
		attackers[hit.attacker] = true
		if hit.technique == "flying":
			flying = true
	if flying:
		return "flying-kick"
	if include_techniques and not hits.is_empty():
		return TECHNIQUES.get(hits[0].technique, "")
	return ""

func comment_hit(hits: Array, include_techniques: bool) -> void:
	var now := Time.get_ticks_msec()
	if playing or now < next_hit_at:
		return
	var cue := hit_cue(hits, include_techniques)
	if not cue.is_empty():
		say(cue)
		next_hit_at = now + 2000
