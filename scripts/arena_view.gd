extends Node2D

const Art = preload("res://scripts/fighter_art.gd")
const Campaign = preload("res://scripts/campaign.gd")
const CourtyardView = preload("res://scripts/courtyard_view.gd")
const WATER = preload("res://assets/arena-ripples.png")
const TITLE_ART = preload("res://assets/title-screen.png")
const MENU_TITLE = preload("res://assets/menu-title.png")
const ARCHER_SHEET = preload("res://assets/dojo-archer.png")
const ARCHER_FRAME := Vector2(66, 88)
const CHEF_SHEET = preload("res://assets/dojo-chef.png")
const CHEF_FRAME := Vector2(60, 72)
const PLATE_RELEASE := Vector2(80, 258)
const MENU_INK_WASH = preload("res://assets/menu-ink-wash.tres")
const TITLE_ART_PHASES := ["title", "language_menu", "settings", "audio_settings", "credits", "player_profiles"]
const DISPLAY_FONT = preload("res://assets/BarlowCondensed-ExtraBold.ttf")
const BRUSH_FONT = preload("res://assets/InternationalKumiteBrush.ttf")
const SETTINGS_FONT = preload("res://assets/settings_menu_font.tres")
const MONO_FONT = preload("res://assets/IBMPlexMono-Medium.ttf")
const VENUE_FONT = preload("res://assets/venue_font.tres")
const GROUND := 310
const INK := Color("111725")
const PAPER := Color("f5eddf")
const MUTED := Color("b6bdcf")
const GOLD := Color("f3bb76")
const ACCENTS := [Color("f7e9d5"), Color("ff8a7c"), Color("82c8fb")]
const BALL_COLORS := [Color("8ce0ab"), Color("fbd079"), Color("94cbff")]
const HELP_DIRECTIONS := [
	[Vector2i.ZERO, "INPUT_NEUTRAL"], [Vector2i.UP, "HELP_UP"],
	[Vector2i(1, -1), "HELP_UP_FORWARD"], [Vector2i.RIGHT, "HELP_FORWARD"],
	[Vector2i(1, 1), "HELP_DOWN_FORWARD"], [Vector2i.DOWN, "HELP_DOWN"],
	[Vector2i(-1, 1), "HELP_DOWN_BACK"], [Vector2i.LEFT, "HELP_BACK"],
	[Vector2i(-1, -1), "HELP_UP_BACK"],
]
const MOVE_NAMES := {
	"walk": "MOVE_WALK", "back": "MOVE_BACK", "jump": "MOVE_JUMP", "flip": "MOVE_BACKFLIP",
	"punch": "MOVE_PUNCH", "turn_punch": "MOVE_SPIN_PUNCH_FULL", "duck_punch": "MOVE_LOW_PUNCH",
	"turn_duck_punch": "MOVE_SPIN_CROUCH_PUNCH", "headbutt": "MOVE_HEADBUTT", "body": "MOVE_BODY_KICK",
	"high": "MOVE_HIGH_KICK", "shin": "MOVE_SHIN_KICK", "sweep": "MOVE_SWEEP", "turn_sweep": "MOVE_BACK_SWEEP",
	"flying": "MOVE_FLYING_KICK", "double": "MOVE_DOUBLE_KICK", "turn_kick": "MOVE_SPIN_KICK_FULL",
	"roll_forward": "MOVE_ROLL_FORWARD", "roll_back": "MOVE_ROLL_BACK",
}

var game
var art := Art.new()
var background := Sprite2D.new()
var background_material := ShaderMaterial.new()
var scenery: Node2D
var credits_art: Texture2D
var language_art: Texture2D
var profiles_art: Texture2D
var profile_fighter := Node2D.new()
var settings_art: Texture2D
var elapsed := 0.0
var version: String = ProjectSettings.get_setting("application/config/version")

func _ready() -> void:
	background.centered = false
	background.show_behind_parent = true
	add_child(background)
	profile_fighter.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	profile_fighter.draw.connect(draw_profile_fighter)
	profile_fighter.hide()
	add_child(profile_fighter)

func _process(delta: float) -> void:
	elapsed += delta
	profile_fighter.visible = game != null and game.phase == "player_profiles"
	if profile_fighter.visible:
		profile_fighter.queue_redraw()
	queue_redraw()

func _draw() -> void:
	if game == null:
		return
	if game.phase in TITLE_ART_PHASES:
		draw_title_screen()
		return
	if game.phase == "help" and game.help_from == "settings":
		draw_texture_rect(TITLE_ART, Rect2(0, 0, 640, 360), false)
		draw_help()
		return
	var location: int = game.campaign.location if game.campaign.active else 0
	var venue: Dictionary = Campaign.LOCATIONS[location]
	if background.texture != venue.background:
		background.texture = venue.background
		background.scale = Vector2(640, 360) / background.texture.get_size()
		background_material.shader = venue.get("shader")
		background.material = venue.get("material", background_material if background_material.shader else null)
		if scenery:
			background.remove_child(scenery)
			scenery.queue_free()
			scenery = null
		if venue.has("scenery"):
			scenery = venue.scenery.instantiate()
			background.add_child(scenery)
	if location == 0:
		draw_water()
	if game.phase in ["menu", "training_menu", "tournament_menu", "fighter_menu"]:
		draw_menu()
		return
	var mode: String = game.phase
	if mode == "pause":
		mode = game.paused_from
	if mode == "help":
		mode = game.help_from
	if mode in ["courtyard", "courtyard_end"]:
		var challenger: int = game.campaign.ranking[1] if game.campaign.active else 0
		CourtyardView.draw(self, game.courtyard, challenger, game.fight_style(challenger))
	elif mode in ["bonus", "bonus_end"]:
		draw_bonus()
	elif mode in ["fight", "round_end"]:
		draw_fight()
	elif mode in ["survival", "survival_end"]:
		draw_survival()
	if game.phase in ["pause", "round_end", "bonus_end", "courtyard_end", "survival_end"]:
		draw_overlay()
	elif game.phase == "help":
		draw_help()

func draw_water() -> void:
	var frame := int(elapsed / 0.09) % 24
	var source := Rect2((frame % 6) * 192, (frame / 6) * 64, 192, 64)
	draw_texture_rect_region(WATER, Rect2(270, 211, 192, 64), source)

func draw_title_screen() -> void:
	match game.phase:
		"title":
			draw_texture_rect(TITLE_ART, Rect2(0, 0, 640, 360), false)
			var version_label := tr("TITLE_VERSION") % version
			right_text(version_label, 629, 351, 8, INK)
			right_text(version_label, 628, 350, 8, PAPER)
		"settings", "audio_settings":
			draw_settings_screen()
		"credits":
			draw_credits_screen()
		"language_menu":
			draw_language_screen()
		"player_profiles":
			draw_profiles_screen()

func draw_language_screen() -> void:
	if language_art == null:
		language_art = load("res://assets/language-panorama.png")
	draw_texture_rect(language_art, Rect2(0, 0, 640, 360), false)
	text(tr("TITLE_LANGUAGE"), 42, 124, 26, PAPER, BRUSH_FONT)

func draw_settings_screen() -> void:
	if settings_art == null:
		settings_art = load("res://assets/settings-background.png")
	draw_texture_rect(settings_art, Rect2(0, 0, 640, 360), false)
	var heading := "SETTINGS_AUDIO" if game.phase == "audio_settings" else "TITLE_SETTINGS"
	text(tr(heading), 36, 124, 29, PAPER, SETTINGS_FONT)
	if game.phase == "audio_settings":
		var slider := game.volume_slider as HSlider
		if slider.has_focus():
			var sound_button := game.overlay_buttons[game.AudioItem.SOUND] as Button
			var selection := sound_button.get_rect()
			selection.position.y = slider.get_rect().get_center().y - selection.size.y * 0.5
			draw_style_box(sound_button.get_theme_stylebox("focus"), selection)
		text(tr("SETTINGS_VOLUME"), 36, 193, 16, PAPER, SETTINGS_FONT)
		right_text(tr("SETTINGS_VOLUME_VALUE") % game.music_volume, 267, 193, 16, PAPER, SETTINGS_FONT)

func draw_credits_screen() -> void:
	if credits_art == null:
		credits_art = load("res://assets/credits-background.png")
	draw_texture_rect(credits_art, Rect2(0, 0, 640, 360), false)
	text(tr("TITLE_CREDITS"), 36, 124, 29, PAPER, SETTINGS_FONT)
	var credit_keys := ["CREDITS_STUDIO", "CREDITS_TITLE_ART", "CREDITS_KARATE_SPRITES", "CREDITS_ENGINE_AND_FONTS"]
	for row in credit_keys.size():
		text(tr(credit_keys[row]), 36, 157 + row * 22, 11, PAPER, SETTINGS_FONT)

func draw_profiles_screen() -> void:
	if profiles_art == null:
		profiles_art = load("res://assets/profiles-background.png")
	draw_texture_rect(profiles_art, Rect2(0, 0, 640, 360), false)
	text(tr("MENU_PROFILES"), 36, 82, 29, PAPER, SETTINGS_FONT)

	draw_rect(Rect2(336, 96, 185, 120), Color(0.026, 0.045, 0.067, 0.86))
	text(tr("TRAINING_RECORD_COLUMN"), 349, 119, 18, PAPER, SETTINGS_FONT)
	draw_line(Vector2(349, 129), Vector2(508, 129), Color("a26746"))
	var slot: int = game.profile_menu.slot
	var player: Dictionary = game.profiles.players.get(game.profile_ids[slot], {})
	var times: Dictionary = player.get("records", {})
	for i in game.Survival.KEYS.size():
		var y: int = 148 + i * 18
		var ticks: int = times.get(game.Survival.KEYS[i], 0)
		text(tr(game.Survival.TITLES[i]), 349, y, 13, PAPER, SETTINGS_FONT)
		right_text(game.Survival.time_text(ticks) if ticks else "—", 508, y, 12, PAPER)

	var style: String = game.player_styles[slot]
	center_text(tr(Art.STYLES[style].name), 429, 327, 15, PAPER, SETTINGS_FONT)

func draw_profile_fighter() -> void:
	var slot: int = game.profile_menu.slot
	art.draw_fighter(profile_fighter, Vector2(429, 302), 1, slot, "idle", int(elapsed * 25), 302, game.player_styles[slot])

func draw_menu() -> void:
	draw_texture_rect(MENU_INK_WASH, Rect2(0, 0, 640, 360), false)
	match game.phase:
		"fighter_menu":
			text(tr("TITLE_FIGHTERS"), 34, 86, 42, GOLD, DISPLAY_FONT)
		"training_menu":
			text(tr("TITLE_TRAINING"), 34, 53, 25, GOLD, BRUSH_FONT)
			right_text(tr("TRAINING_RECORD_COLUMN"), 282, 54, 9, GOLD)
			draw_texture_rect(MENU_TITLE, Rect2(330, 33, 278, 139), false, Color(0.08, 0.06, 0.12, 0.65))
			draw_texture_rect(MENU_TITLE, Rect2(330, 31, 278, 139), false)
			var profile_label := tr("TRAINING_PROFILE") % game.profile_name(0)
			var font_size := 15
			var label_width := SETTINGS_FONT.get_string_size(profile_label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			while label_width > 264.0 and font_size > 9:
				font_size -= 1
				label_width = SETTINGS_FONT.get_string_size(profile_label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var label_x := roundf(470.0 - label_width * 0.5)
			text(profile_label, label_x + 1, 189, font_size, INK, SETTINGS_FONT)
			text(profile_label, label_x, 187, font_size, PAPER, SETTINGS_FONT)
		"tournament_menu":
			text(tr("TITLE_TOURNAMENT"), 34, 91, 48, GOLD, DISPLAY_FONT)
			draw_multiline_string(MONO_FONT, Vector2(36, 114), game.campaign.route_text(),
				HORIZONTAL_ALIGNMENT_LEFT, 244, 9, -1, MUTED)
			text(tr("MENU_CPU_SEATS"), 36, 151, 9, MUTED)
		"menu":
			draw_texture_rect(MENU_TITLE, Rect2(32, 27, 252, 126), false)
	if game.phase == "fighter_menu":
		var count: int = game.style_buttons.size()
		for slot in count:
			var x := 462 + (slot - (count - 1) * 0.5) * 91
			var style: String = game.player_styles[slot]
			art.draw_fighter(self, Vector2(x, 306), 1, slot, "idle", int(elapsed * 25.0), 306, style)
			panel(Rect2(x - 43, 314, 86, 28))
			center_text("P%d · %s" % [slot + 1, fighter_name(slot)], x, 326, 9, ACCENTS[slot])
			center_text(tr(Art.STYLES[style].name), x, 337, 9, PAPER)
		return
	if game.phase == "menu":
		draw_menu_sparring()
		return
	var display_x := 441.0
	art.draw_fighter(self, Vector2(display_x, 315), 1, 0, "idle", int(elapsed * 25.0), 315, game.player_styles[0])
	art.draw_fighter(self, Vector2(display_x + 72.0, 315), -1, 1, "idle", int(elapsed * 25.0) + 10, 315)
	art.draw_fighter(self, Vector2(display_x + 132.0, 315), -1, 2, "idle", int(elapsed * 25.0) + 20, 315)

func draw_menu_sparring() -> void:
	var demo = game.menu_sparring
	var interpolation := Engine.get_physics_interpolation_fraction()
	for slot in demo.match_state.fighters.size():
		var fighter = demo.match_state.fighters[slot]
		var x := lerpf(fighter.previous_x, fighter.x, interpolation)
		var lift := lerpf(fighter.previous_lift, fighter.lift, interpolation)
		var pose: String = "block" if fighter.blocking else fighter.action
		var age: int = fighter.age
		if Art.Fighter.ATTACKS.has(pose):
			age = maxi(0, age - fighter.extra_windup)
		art.draw_fighter(self, Vector2(x, 315 - lift).round(), fighter.face, slot, pose, age, 315,
			game.player_styles[0] if slot == 0 else "Japan", demo.opacity())

func draw_fight() -> void:
	var match_state = game.tournament
	var count: int = match_state.fighters.size()
	var card_width := 135 if count == 3 else 161
	var interpolation := Engine.get_physics_interpolation_fraction() if game.phase == "fight" and game.banner == 0 else 1.0
	for i in count:
		var fighter = match_state.fighters[i]
		var x: int = [19, 166, 486][i] if count == 3 else [19, 460][i]
		var slot: int = game.campaign.roster[i] if game.campaign.active else i
		panel(Rect2(x, 13, card_width, 43))
		draw_rect(Rect2(x, 13, 2, 43), ACCENTS[slot])
		text(tr("FIGHT_HUMAN") % (slot + 1) if match_state.humans[i] else tr("FIGHT_CPU") % (slot + 1), x + 9, 27, 9, ACCENTS[slot])
		var total := tr("FIGHT_WIN_COUNT") % game.campaign.wins[slot] if game.campaign.active else "%06d" % fighter.total
		right_text(total, x + card_width - 7, 27, 10, PAPER)
		for p in 6:
			var fill: Color = ACCENTS[slot] if p < fighter.points else Color("3a4358")
			draw_rect(Rect2(x + 9 + p * 12, 36, 9, 8), fill)
		var pose: String = fighter.action
		if fighter.blocking:
			pose = "block"
		var position_x := lerpf(fighter.previous_x, fighter.x, interpolation)
		var lift := lerpf(fighter.previous_lift, fighter.lift, interpolation)
		var pose_age: int = fighter.age
		if Art.Fighter.ATTACKS.has(pose):
			pose_age = maxi(0, pose_age - fighter.extra_windup)
		art.draw_fighter(self, Vector2(position_x, GROUND - lift).round(), fighter.face, slot, pose, pose_age, GROUND, game.fight_style(slot))
		if fighter.down > 9:
			draw_stars(Vector2(roundf(position_x + fighter.face * 17), GROUND - 21 - roundf(lift)), fighter.down)
		if fighter.hit_frames > 0:
			var rise := (42 - int(fighter.hit_frames)) >> 1
			center_text(fighter.hit_label, roundf(position_x), GROUND - 63 - rise, 11, GOLD)
	var timer_panel := Rect2(308, 13, 160, 43) if count == 3 else Rect2(266, 13, 108, 43)
	panel(timer_panel)
	var timer_x := 388 if count == 3 else 320
	var round_label := tr("FIGHT_ROUND") % match_state.round_number
	if game.campaign.active:
		if match_state.rematch:
			round_label = tr("FIGHT_OVERTIME") if match_state.overtime else tr("FIGHT_REMATCH")
		elif match_state.sudden_death:
			round_label = tr("FIGHT_TIEBREAK")
		else:
			round_label = tr("FIGHT_CAMPAIGN_ROUND") % match_state.round_number
	if match_state.sudden_death or match_state.overtime:
		center_text(tr("FIGHT_NEXT_HIT"), timer_x, 43, 15, GOLD, DISPLAY_FONT)
	else:
		center_text("%02d" % int(ceil(match_state.frames_left / 60.0)), timer_x, 43, 30, GOLD, DISPLAY_FONT)
	if count == 3:
		text(round_label, 318, 28, 8, MUTED)
	else:
		center_text(round_label, timer_x, 51, 7, MUTED)
	if game.banner > 0 and game.phase == "fight":
		var title := round_label
		var venue := tr("FIGHT_GET_READY")
		if game.campaign.active:
			var stop: Dictionary = Campaign.LOCATIONS[game.campaign.location]
			venue = "%s · %s" % [Campaign.country_name(stop.country), tr(stop.venue)]
			if game.campaign.round == 1 and not game.campaign.has_next_location():
				title = tr("FIGHT_FINALE")
		banner(title, venue if game.banner > game.FIGHT_CUE_FRAMES else tr("FIGHT_GO"))
	elif match_state.reset_left > 0 and game.phase == "fight":
		if count == 2:
			center_text(tr("FIGHT_RESET"), 320, 73, 16, GOLD, DISPLAY_FONT)
		else:
			for slot in match_state.reset_slots:
				var participant = match_state.fighters[slot]
				draw_rect(Rect2(roundf(participant.x) - 5, GROUND + 8, 10, 2), ACCENTS[slot])
	var player: int = game.active_pad_player()
	var bindings = game.controls.pad_bindings
	footer(tr("FIGHT_CONTROLS") % [player + 1, bindings.label(player, "punch"), bindings.label(player, "kick"),
		bindings.label(player, "jump"), bindings.label(player, "turn"), bindings.label(player, "special")])

func draw_survival() -> void:
	var state = game.survival
	var fighter = state.fighter
	var blend := Engine.get_physics_interpolation_fraction() if game.phase == "survival" else 1.0
	var position := Vector2(lerpf(fighter.previous_x, fighter.x, blend),
		GROUND - lerpf(fighter.previous_lift, fighter.lift, blend))
	if state.mode == 1:
		draw_archer(state)
	elif state.mode == 2:
		draw_plate_thrower(state)
	for hazard in state.hazards:
		var x := roundf(float(hazard.x) - float(hazard.speed) * (1.0 - blend)) if hazard.age > 1 else roundf(float(hazard.x))
		var at := Vector2(x, hazard.y)
		match state.mode:
			0:
				draw_barrel(at, hazard.age)
			1:
				# The kneeling archer releases just above the low lane. The arrow
				# settles into its gameplay height well before the playable area.
				if at.y == state.LOW_ARROW_Y:
					at.y -= roundf(12.0 * (1.0 - smoothstep(state.HAZARD_START_X, state.HAZARD_START_X + 85.0, x)))
				draw_arrow(at)
			2:
				# Start at the fingertips and settle into the target lane before reaching the player.
				var travel := smoothstep(state.HAZARD_START_X, state.HAZARD_START_X + 110.0, x)
				at.x += (PLATE_RELEASE.x - state.HAZARD_START_X) * (1.0 - travel)
				at.y = lerpf(PLATE_RELEASE.y, at.y, travel)
				draw_plate(at.round())
			3:
				draw_grenade(at, hazard.fuse, hazard.deflected)
	for effect in state.effects:
		draw_survival_effect(Vector2(effect.x, effect.y), effect.life, state.mode)
	art.draw_fighter(self, position.round(), fighter.face, 0, fighter.action, fighter.age, GROUND, game.player_styles[0])
	panel(Rect2(19, 13, 602, 65))
	text("%d  /  %s" % [state.mode + 1, tr(state.TITLES[state.mode]).to_upper()], 30, 35, 20, GOLD, DISPLAY_FONT)
	text(tr(state.HINTS[state.mode]), 30, 59, 9, PAPER)
	right_text(tr("SURVIVAL_TIME") % state.time_text(state.ticks), 606, 34, 12, PAPER)
	right_text(tr("SURVIVAL_BEST") % state.time_text(state.best_time(state.mode)), 606, 54, 10, MUTED)
	var bindings = game.controls.pad_bindings
	var punch: String = bindings.label(0, "punch")
	var kick: String = bindings.label(0, "kick")
	var jump: String = bindings.label(0, "jump")
	footer([
		tr("SURVIVAL_BARRELS_CONTROLS") % [jump, kick], tr("SURVIVAL_ARROWS_CONTROLS") % jump,
		tr("SURVIVAL_PLATES_CONTROLS") % [punch, kick, kick], tr("SURVIVAL_GRENADES_CONTROLS") % [kick, kick],
	][state.mode])

func draw_barrel(at: Vector2, age: int) -> void:
	draw_circle(at, 12, INK)
	draw_circle(at, 10, Color("9b5835"))
	draw_circle(at - Vector2(2, 2), 7, Color("be7c49"))
	var axis := Vector2.from_angle(age * 0.19)
	draw_line((at - axis * 9).round(), (at + axis * 9).round(), Color("5e3d36"), 2)
	draw_circle(at, 4, Color("6d4939"), false, 1.0)
	draw_rect(Rect2(at - Vector2(1, 1), Vector2(2, 2)), GOLD)

func draw_archer(state) -> void:
	var released: bool = not state.hazards.is_empty() and state.hazards.back().age <= 16
	var shot: int = state.spawn_count - int(released)
	var frame := Vector2(shot % 2, int(released)) * ARCHER_FRAME
	draw_rect(Rect2(21, GROUND - 1, 43, 4), Color(0.05, 0.07, 0.13, 0.45))
	draw_texture_rect_region(ARCHER_SHEET, Rect2(Vector2(17, GROUND - 84), ARCHER_FRAME), Rect2(frame, ARCHER_FRAME))

func draw_arrow(at: Vector2) -> void:
	draw_rect(Rect2(at.x - 15, at.y - 1, 29, 3), INK)
	draw_rect(Rect2(at.x - 13, at.y, 26, 1), GOLD)
	draw_rect(Rect2(at.x - 15, at.y - 3, 5, 6), Color("e07d66"))
	draw_colored_polygon(PackedVector2Array([at + Vector2(15, 0), at + Vector2(9, -4), at + Vector2(9, 4)]), PAPER)

func draw_plate(at: Vector2) -> void:
	draw_rect(Rect2(at.x - 9, at.y - 3, 18, 6), INK)
	draw_rect(Rect2(at.x - 7, at.y - 5, 14, 10), INK)
	draw_rect(Rect2(at.x - 7, at.y - 2, 14, 4), Color("94cbff"))
	draw_rect(Rect2(at.x - 5, at.y - 3, 10, 3), PAPER)

func draw_grenade(at: Vector2, fuse: int, deflected: bool) -> void:
	draw_rect(Rect2(at.x - 6, at.y - 4, 12, 10), INK)
	draw_rect(Rect2(at.x - 4, at.y - 6, 8, 14), INK)
	draw_rect(Rect2(at.x - 4, at.y - 3, 8, 8), Color("6b784c"))
	draw_rect(Rect2(at.x - 3, at.y, 6, 1), Color("ad9c63"))
	draw_rect(Rect2(at.x + 2, at.y - 8, 5, 2), PAPER)
	if not deflected and (fuse / 4) % 2 == 0:
		draw_rect(Rect2(at.x + 5, at.y - 11, 3, 3), GOLD)

func draw_survival_effect(at: Vector2, life: int, mode: int) -> void:
	var travel := 20 - life
	var tint := PAPER if mode == 2 else GOLD
	for i in 5:
		var direction := Vector2.from_angle(i * TAU / 5.0 + 0.6)
		var chip := (at + direction * travel).round()
		draw_rect(Rect2(chip, Vector2(3, 2)), tint)

func draw_plate_thrower(state) -> void:
	var released: bool = not state.hazards.is_empty() and state.hazards.back().age <= 16
	var frame := Rect2(Vector2(CHEF_FRAME.x * int(released), 0), CHEF_FRAME)
	draw_rect(Rect2(20, GROUND - 1, 44, 4), Color(0.05, 0.07, 0.13, 0.45))
	draw_texture_rect_region(CHEF_SHEET, Rect2(Vector2(16, GROUND - CHEF_FRAME.y), CHEF_FRAME), frame)

func draw_bonus() -> void:
	var state = game.bonus
	panel(Rect2(19, 13, 212, 43))
	draw_rect(Rect2(19, 13, 2, 43), GOLD)
	text(tr("BONUS_BALLS"), 28, 40, 20, PAPER, DISPLAY_FONT)
	panel(Rect2(451, 13, 170, 43))
	text(tr("BONUS_SCORE"), 462, 28, 9, MUTED)
	right_text("%05d" % state.score, 610, 28, 11, PAPER)
	text(tr("BONUS_ATTEMPTS"), 462, 45, 9, MUTED)
	right_text("%02d / %02d" % [state.resolved, state.ball_limit()], 610, 45, 10, GOLD)
	var pose: String = ["shield_high", "shield_middle", "shield_low"][state.guard + 1]
	art.draw_fighter(self, Vector2(state.CENTER, GROUND), state.face, 0, pose, state.clock, GROUND, game.player_styles[0])
	if pose != "shield_low":
		draw_shield(Vector2(state.CENTER + 15 * state.face, state.shield_y()))
	for ball in state.outgoing:
		draw_ball(ball)
	if not state.ball.is_empty():
		draw_ball(state.ball)
	draw_ball_practice_hint(state)
	footer(tr("BONUS_PRACTICE_CONTROLS"))
	if state.signal_time > 0 and not state.finished:
		center_text(tr(state.signal_text), state.CENTER, 225 - ((34 - state.signal_time) >> 1), 12, GOLD)

func draw_ball_practice_hint(state) -> void:
	if state.finished:
		return
	panel(Rect2(242, 13, 198, 43))
	if state.ball.is_empty():
		center_text(tr("BONUS_NEXT_BALL"), 341, 38, 10, MUTED)
		return
	var ball: Dictionary = state.ball
	var from_side := tr("BONUS_LEFT") if ball.side == -1 else tr("BONUS_RIGHT")
	var height_index := int(ball.color)
	var height: String = [tr("BONUS_LOW"), tr("BONUS_MID"), tr("BONUS_HIGH")][height_index]
	var aligned: bool = state.face == ball.side and is_equal_approx(state.shield_y(), float(ball.target_y))
	center_text("%s  /  %s" % [from_side, height], 341, 29, 12, BALL_COLORS[height_index])
	center_text(tr("BONUS_SHIELD_ALIGNED") if aligned else tr("BONUS_SHIELD_HINT"), 341, 45, 9, PAPER)

func draw_shield(at: Vector2) -> void:
	var x := roundf(at.x)
	var y := roundf(at.y)
	draw_rect(Rect2(x - 7, y - 10, 14, 20), INK)
	draw_rect(Rect2(x - 5, y - 12, 10, 24), INK)
	draw_rect(Rect2(x - 5, y - 9, 10, 18), Color("c68a55"))
	draw_rect(Rect2(x - 3, y - 10, 6, 20), Color("dea96c"))
	draw_rect(Rect2(x - 2, y - 3, 4, 6), Color("573947"))
	draw_rect(Rect2(x - 2, y - 7, 2, 2), PAPER)

func draw_ball(ball: Dictionary) -> void:
	var x := roundf(ball.x)
	var y := roundf(ball.y)
	var color: Color = BALL_COLORS[int(ball.color)]
	draw_rect(Rect2(x - 8, y - 5, 17, 11), INK)
	draw_rect(Rect2(x - 5, y - 8, 11, 17), INK)
	draw_rect(Rect2(x - 6, y - 4, 13, 9), PAPER)
	draw_rect(Rect2(x - 4, y - 6, 9, 13), PAPER)
	draw_rect(Rect2(x - 4, y - 4, 9, 9), color)
	draw_rect(Rect2(x - 3, y - 3, 4, 3), Color.WHITE)

func draw_stars(at: Vector2, remaining: int) -> void:
	for i in 3:
		var offset := Vector2(roundf(cos(remaining * 0.17 + i * TAU / 3.0) * 12), roundf(sin(remaining * 0.17 + i * TAU / 3.0) * 3))
		var pos := at + offset
		draw_rect(Rect2(pos - Vector2(2, 0), Vector2(5, 1)), GOLD)
		draw_rect(Rect2(pos - Vector2(0, 2), Vector2(1, 5)), GOLD)

func draw_overlay() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.04, 0.06, 0.12, 0.49))
	if game.phase == "round_end" and game.campaign.active and game.campaign.stage in ["courtyard", "complete"]:
		draw_country_result()
		return
	panel(Rect2(172, 119, 296, 134))
	draw_rect(Rect2(172, 119, 296, 2), GOLD)
	var title := tr("TITLE_PAUSE")
	var detail: String = game.message
	var score_line := ""
	if game.phase == "round_end":
		var state = game.tournament
		title = round_result_title()
		if game.campaign.active:
			score_line = tr("RESULT_WIN_COUNTS") % [game.campaign.wins[0], game.campaign.wins[1], game.campaign.wins[2]]
			if game.campaign.stage == "tiebreak":
				detail = tr("RESULT_TIEBREAK_PLACE") % (game.campaign.ranking.find(game.campaign.contenders[0]) + 1)
		elif state.match_over:
			detail = tr("RESULT_TOURNAMENT_SCORE") % [state.eliminated + 1, state.fighters[state.eliminated].total]
		elif state.eliminated >= 0:
			detail = tr("RESULT_ELIMINATED") % (state.eliminated + 1)
		elif state.time_bonus > 0:
			detail = tr("RESULT_TIME_BONUS") % state.time_bonus
		else:
			detail = tr("RESULT_ROUND_OVER") % state.round_number
		if not game.campaign.active:
			var points := PackedStringArray()
			for fighter in state.fighters:
				points.append(str(fighter.points))
			score_line = "  :  ".join(points)
	elif game.phase == "bonus_end":
		title = tr("RESULT_PRACTICE_OVER")
		detail = tr("RESULT_BALLS_DEFLECTED") % [game.bonus.score / 100, game.bonus.ball_limit()]
	elif game.phase == "courtyard_end":
		title = tr("COURT_TITLE")
		detail = tr("TRAINING_COURT_WON") if game.courtyard.won else tr("TRAINING_COURT_LOST")
	elif game.phase == "survival_end":
		var state = game.survival
		title = tr("RESULT_NEW_RECORD") if state.record else tr("RESULT_TRAINING_OVER")
		score_line = state.time_text(state.ticks)
		detail = tr("RESULT_BEST_TIME") % [tr(state.TITLES[state.mode]), state.time_text(state.best_time(state.mode))]
	center_text(title, 320, 158, 29 if game.phase == "courtyard_end" else 34, PAPER, DISPLAY_FONT)
	if not score_line.is_empty():
		center_text(score_line, 320, 177, 12, GOLD)
	center_text(detail, 320, 194, 9, MUTED)

func draw_country_result() -> void:
	var campaign = game.campaign
	panel(Rect2(111, 63, 418, 185))
	draw_rect(Rect2(111, 63, 418, 2), GOLD)
	var title := tr("COURT_TITLE")
	var detail := tr("RESULT_COURT_ENTRY") % fighter_name(campaign.ranking[1])
	if campaign.qualified:
		var qualification := tr("RESULT_FIGHTER_QUALIFIED") % fighter_name(campaign.winner)
		if game.show_round_before_qualification:
			title = round_result_title()
			detail = qualification
		else:
			title = qualification
			detail = ""
	elif campaign.finished:
		title = tr("RESULT_TOURNAMENT_WON") if game.won_tournament() else tr("RESULT_TOURNAMENT_OVER")
		detail = tr("RESULT_LOCATION_WINNER") % [fighter_name(campaign.winner), Campaign.country_name(Campaign.LOCATIONS[campaign.location].country)]
	center_text(title, 320, 93, 26, PAPER, DISPLAY_FONT)
	text(tr("RESULT_COUNTRY_STANDINGS"), 142, 113, 9, MUTED)
	right_text(tr("RESULT_STANDINGS_WINS"), 382, 113, 9, MUTED)
	right_text(tr("RESULT_STANDINGS_POINTS"), 498, 113, 9, MUTED)
	for i in campaign.ranking.size():
		var slot: int = campaign.ranking[i]
		var y: int = 130 + 18 * i
		draw_rect(Rect2(141, y + 4, 357, 1), Color("343d50"))
		text("%d." % (i + 1), 143, y, 11, MUTED)
		text(fighter_name(slot), 169, y, 11, ACCENTS[slot])
		right_text(str(campaign.wins[slot]), 382, y, 11, PAPER)
		right_text(str(campaign.points[slot]), 498, y, 11, PAPER)
	center_text(detail, 320, 191, 15 if game.show_round_before_qualification else 10, GOLD)

func round_result_title() -> String:
	var slot: int = game.round_winner_slot()
	return tr("RESULT_DRAW") if slot < 0 else tr("RESULT_FIGHTER_WINS") % fighter_name(slot)

func fighter_name(slot: int) -> String:
	return [tr("FIGHTER_WHITE"), tr("FIGHTER_RED"), tr("FIGHTER_BLUE")][slot]

func draw_help() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.04, 0.06, 0.12, 0.74))
	panel(Rect2(12, 14, 616, 328))
	draw_rect(Rect2(12, 14, 616, 2), GOLD)
	var keys = game.controls.keys
	if game.editing_keys:
		text(tr("BIND_EDIT") if game.help_keyboard else tr("PAD_EDIT_TITLE"), 26, 48, 27, PAPER, DISPLAY_FONT)
		text(tr("BIND_INSTRUCTION") if game.help_keyboard else tr("PAD_BIND_INSTRUCTION"), 26, 69, 10, MUTED)
		text(game.binding_feedback, 46, 279, 10, GOLD)
		return
	if game.help_keyboard:
		text(tr("MENU_KEY_BINDINGS"), 26, 48, 27, PAPER, DISPLAY_FONT)
		text(tr("HELP_KEYBOARD_FACING"), 26, 70, 10, MUTED)
		text(tr("HELP_KEYS_ONLY"), 26, 95, 10, GOLD)
		text(tr("HELP_NO_MODIFIER") % keys.label("modifier"), 145, 95, 10, GOLD)
		text(tr("HELP_WITH_MODIFIER") % keys.label("modifier"), 375, 95, 10, GOLD)
		text(tr("HELP_KEYBOARD_SHORTCUTS") % [keys.label("turn"), keys.label("help")], 26, 287, 10, MUTED)
	else:
		var player: int = game.pad_profile
		var bindings = game.controls.pad_bindings
		text(tr("HELP_PAD_BUTTON"), 26, 48, 27, PAPER, DISPLAY_FONT)
		text(tr("HELP_GAMEPAD") % [bindings.label(player, "turn"), bindings.label(player, "special")], 26, 70, 10, MUTED)
		text(tr("HELP_STICK"), 26, 95, 10, GOLD)
		text("%s · %s" % [bindings.label(player, "punch"), tr("INPUT_PUNCH")], 145, 95, 10, GOLD)
		text("%s · %s" % [bindings.label(player, "kick"), tr("INPUT_KICK")], 316, 95, 10, GOLD)
		text("%s · %s" % [bindings.label(player, "jump"), tr("PAD_JUMP_ROLL")], 468, 95, 10, GOLD)
		text(tr("HELP_FACING"), 26, 278, 9, MUTED)
		text(tr("HELP_TAP_ACTION"), 26, 294, 9, MUTED)
	for i in HELP_DIRECTIONS.size():
		var row: Array = HELP_DIRECTIONS[i]
		var direction: Vector2i = row[0]
		var y := 114 + 18 * i
		draw_rect(Rect2(26, y + 5, 587, 1), Color("333e54"))
		if game.help_keyboard:
			var chord: String = keys.chord(direction)
			var font_size := mini(10, floori(1120.0 / maxf(1, MONO_FONT.get_string_size(chord, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x)))
			text(chord, 26, y, font_size, MUTED)
			text(move_label(Art.Fighter.select_move(direction, false, 1)), 145, y, 10, PAPER)
			text(move_label(Art.Fighter.select_move(direction, true, 1)), 375, y, 10, PAPER)
		else:
			text(tr(row[1]), 26, y, 10, MUTED)
			text(move_label(Art.Fighter.player_move(direction, Art.Fighter.PAD_PUNCH, 1)), 145, y, 9, PAPER)
			text(move_label(Art.Fighter.player_move(direction, Art.Fighter.PAD_KICK, 1)), 316, y, 9, PAPER)
			text(move_label(Art.Fighter.player_move(direction, Art.Fighter.PAD_JUMP, 1)), 468, y, 9, PAPER)

func move_label(move: String) -> String:
	return "—" if move == "idle" else tr(MOVE_NAMES[move])

func banner(title: String, detail: String) -> void:
	panel(Rect2(165, 123, 310, 61))
	center_text(title, 320, 151, 25, PAPER, DISPLAY_FONT)
	center_text(detail, 320, 170, 9, GOLD, VENUE_FONT)

func footer(label: String) -> void:
	draw_rect(Rect2(0, 339, 640, 21), Color(0.06, 0.085, 0.15, 0.87))
	center_text(label, 320, 352, 9, MUTED)

func panel(rect: Rect2) -> void:
	draw_rect(rect, Color(0.06, 0.085, 0.15, 0.96))
	draw_rect(rect, Color("4e556c"), false)

func text(label: String, x: float, y: float, size: int, color: Color, font: Font = MONO_FONT) -> void:
	draw_string(font, Vector2(x, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func center_text(label: String, x: float, y: float, size: int, color: Color, font: Font = MONO_FONT) -> void:
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	text(label, roundf(x - width / 2.0), y, size, color, font)

func right_text(label: String, x: float, y: float, size: int, color: Color, font: Font = MONO_FONT) -> void:
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	text(label, x - width, y, size, color, font)
