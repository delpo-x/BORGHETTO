extends Node2D
## World scene controller (Phase 1, single player, local).
## Loads validated data, shows one zone at a time, moves the player through
## doors after the access check, and resolves contextual interactions.
## Door use and interactions go through use_door()/try_interact(): in Phase 7
## these become requests to the authoritative host.

signal zone_changed(zone_id: String)
signal interacted(interactable_id: String)

const WorldData := preload("res://scripts/world/world_data.gd")
const ZoneData := preload("res://scripts/world/zone_data.gd")
const BuildingRegistry := preload("res://scripts/world/building_registry.gd")
const TilesetBuilder := preload("res://scripts/world/tileset_builder.gd")
const InputSetup := preload("res://scripts/core/input_setup.gd")
const WorldAutotest := preload("res://scripts/world/world_autotest.gd")
const Weather := preload("res://scripts/simulation/weather.gd")
const EffectsView := preload("res://scripts/world/effects_view.gd")
const PopulationGenerator := preload("res://scripts/simulation/population_generator.gd")
const NpcPlacement := preload("res://scripts/npc/npc_placement.gd")
const NpcView := preload("res://scripts/npc/npc_view.gd")
const Crowd := preload("res://scripts/npc/crowd.gd")
const NpcCard := preload("res://scripts/ui/npc_card.gd")
const Diary := preload("res://scripts/social/diary.gd")
const Routine := preload("res://scripts/npc/routine.gd")
const Pathing := preload("res://scripts/npc/pathing.gd")
const Dialogue := preload("res://scripts/social/dialogue.gd")
const PlayerRelations := preload("res://scripts/social/player_relations.gd")
const SocialOps := preload("res://scripts/social/social_ops.gd")
const Courtship := preload("res://scripts/social/courtship.gd")
const DayQuirks := preload("res://scripts/npc/day_quirks.gd")
const Feelings := preload("res://scripts/social/feelings.gd")
const NpcInteractions := preload("res://scripts/social/npc_interactions.gd")
const Needs := preload("res://scripts/npc/needs.gd")
const Custody := preload("res://scripts/social/custody.gd")
const Crimes := preload("res://scripts/social/crimes.gd")
const Gossip := preload("res://scripts/social/gossip.gd")
const Bonds := preload("res://scripts/social/bonds.gd")
const Phone := preload("res://scripts/social/phone.gd")
const Shop := preload("res://scripts/economy/shop.gd")
const Market := preload("res://scripts/economy/market.gd")
const Labour := preload("res://scripts/economy/labour.gd")
const Hiring := preload("res://scripts/economy/hiring.gd")
const Business := preload("res://scripts/economy/business.gd")
const Housing := preload("res://scripts/economy/housing.gd")
const Trade := preload("res://scripts/economy/trade.gd")
const Blackmail := preload("res://scripts/social/blackmail.gd")
const Visits := preload("res://scripts/social/visits.gd")
const Dreams := preload("res://scripts/social/dreams.gd")
const Goals := preload("res://scripts/social/goals.gd")
const Smuggling := preload("res://scripts/social/smuggling.gd")
const Combat := preload("res://scripts/social/combat.gd")
const CombatView := preload("res://scripts/world/combat_view.gd")
const TaxiView := preload("res://scripts/world/taxi_view.gd")
const StreetView := preload("res://scripts/world/street_view.gd")
const Groups := preload("res://scripts/social/groups.gd")
const Politics := preload("res://scripts/social/politics.gd")
const Projects := preload("res://scripts/social/projects.gd")
const Artists := preload("res://scripts/world/artists.gd")
const Brawls := preload("res://scripts/social/brawls.gd")
const Registry := preload("res://scripts/enterprise/registry.gd")
const EnterpriseDesk := preload("res://scripts/world/enterprise_desk.gd")
const ArtDesk := preload("res://scripts/world/art_desk.gd")
const TownEvents := preload("res://scripts/simulation/town_events.gd")
const Legal := preload("res://scripts/economy/legal.gd")
const Credit := preload("res://scripts/economy/credit.gd")
const Calendar := preload("res://scripts/simulation/calendar.gd")
const Lifecycle := preload("res://scripts/simulation/lifecycle.gd")
const Kinship := preload("res://scripts/simulation/kinship.gd")
const Migration := preload("res://scripts/simulation/migration.gd")
const Couples := preload("res://scripts/social/couples.gd")
const HomeDesk := preload("res://scripts/world/home_desk.gd")
const Substances := preload("res://scripts/social/substances.gd")
const Purse := preload("res://scripts/economy/purse.gd")
const PlayerWork := preload("res://scripts/economy/player_work.gd")
const VillagerMoney := preload("res://scripts/economy/villager_money.gd")
const A11y := preload("res://scripts/ui/a11y.gd")
const Skills := preload("res://scripts/simulation/skills.gd")
const WorkTasks := preload("res://scripts/economy/work_tasks.gd")
const Reputation := preload("res://scripts/social/reputation.gd")
const GoodDeeds := preload("res://scripts/social/good_deeds.gd")
const Funerals := preload("res://scripts/simulation/funerals.gd")
const PlayerProfile := preload("res://scripts/simulation/player_profile.gd")
const NpcMemory := preload("res://scripts/social/npc_memory.gd")
const LineVoice := preload("res://scripts/ai/line_voice.gd")
const OllamaProvider := preload("res://scripts/ai/ollama_provider.gd")
const Hearing := preload("res://scripts/social/hearing.gd")
const GameClock := preload("res://scripts/simulation/game_clock.gd")
const WorldSave := preload("res://scripts/persistence/world_save.gd")
const PLAYER_ID := "player"
const FADE_SECONDS := 0.15
## WCAG 2.2.1: messages have no timer; they close when the player walks away.
const MESSAGE_WALK_AWAY := 3
## Encounters closer than this to a bubble already shown stay silent (D-039).
const BUBBLE_GAP_TILES := 4.0

var data: WorldData
var current_zone: ZoneData

var _tile_set: TileSet
var _tile_size := 16
var _crowd: RefCounted = null
var _closing_told := true  # no message for whoever starts inside after hours
var _transitioning := false
var _door_armed := true
var _focus: Dictionary = {}
## Where the last message was shown; walking MESSAGE_WALK_AWAY tiles away closes it.
var _message_cell := Vector2i.ZERO
## Population (generator v1) and clock, saved in user://saves/world.json.
var clock := GameClock.new()
var _workplaces: Dictionary = {}
var _last_quarter := -1
var _last_saved_hour := -1
## What the player learned about each villager by talking: npc id ->
## ["name", "job", "family", "home"]. Saved with the world.
var knowledge: Dictionary = {}
## How each villager sees the player (scripts/social/player_relations.gd).
var relations: Dictionary = {}
var _dialogue := Dialogue.new()
var _ops := SocialOps.new()
var _courtship := Courtship.new()
var _quirks := DayQuirks.new()
var _meetings := NpcInteractions.new()
## Relations between villagers (D-038), "a|b" -> link; saved with the world.
var links: Dictionary = {}
var _last_meet_quarter := -1
var _saved_spot: Variant = {}
var _needs := Needs.new()
## Needs of every villager (D-041), id -> state; saved with the world.
var needs: Dictionary = {}
var _last_needs_quarter := -1
var _custody := Custody.new()
## Who is held in the police cells (D-043), id -> record; saved with the world.
var custody: Dictionary = {}
var _crimes := Crimes.new()
var crimes: Array = []  # town crime log (D-048)
var _gossip := Gossip.new()
var _phone := Phone.new()
var _shop := Shop.new()
var _market := Market.new()
var market: Dictionary = {}  # prices by supply and demand (D-075)
var _labour := Labour.new()
var _hiring := Hiring.new()
var _biz := Business.new()
var _housing := Housing.new()
var _trade := Trade.new()
var tourists_week := 0  # visitors last week (D-089)
var _credit := Credit.new()
var _legal := Legal.new()
var _visits := Visits.new()
var _dreams := Dreams.new()
var _combat := Combat.new()
var fight: Dictionary = Combat.empty()  # weapons, health, who is at the clinic (D-133)
var _combat_view: Node2D
var _aim := ""              # the villager the next attack goes to
var _attack_wait := 0.0
var _foes := {}              # villager id -> seconds to their next move
var _npc_hp := {}            # villagers hurt in this fight
var _offended := {}          # villager id -> hours already reported for them
var _service_npc := ""       # whose service the player is buying (D-136)
## D-155..157: {index: price of care, births: [payers], stock: what the bank
## resells, wear: {owner: {thing: 0..1}}, cars: {owner: wear}, lot, sold}.
var estate: Dictionary = {}
var _care := preload("res://scripts/economy/care.gd").new()
var _wear := preload("res://scripts/economy/wear.gd").new()
var _study := {}  # study.json (D-161)
var _skills := Skills.new()
var _workload := preload("res://scripts/economy/workload.gd").new()
var _school := preload("res://scripts/simulation/school.gd").new()  # D-164
var lesson_day := -1         # the day of the last speaking lesson
var _groups := Groups.new()
var groups: Dictionary = Groups.empty()  # clubs and clans (D-135)
var _politics := Politics.new()
var politics: Dictionary = Politics.empty()  # the mayor (D-131)
var _politics_news := PackedStringArray()
var _projects := Projects.new()
var _town := TownEvents.new()
var _smuggling := Smuggling.new()
var smuggle: Dictionary = Smuggling.empty()  # protected animals (D-126)
var _goals := Goals.new()
var _goal_npc := ""
var _was: Dictionary = {}  # npc id -> place at the previous _spawn_npcs
var visit := {}  # {home, household, title} while inside a villager's home (D-118)
var _bell_home := ""
var home_rent := 0.0  # weekly rent of a home now, cents (D-082)
var arrears: Dictionary = {}  # household -> weeks of rent unpaid
var loan: Dictionary = {}  # the player's bank loan (D-082)
var _stalls_up := false
var _taxi: Dictionary = {}    # the ride on screen (D-140): {who, view, pickup, drop, stage}
var _taxi_until := 0.0        # game minutes: the taxi is busy until then
var _props_key := ""  # what _update_props() last showed
var town_event: Dictionary = {}  # what happens in the piazza today (D-120)
var town_last: Dictionary = {}  # event id -> town date of its last time
var dream_state: Dictionary = {"id": "", "done": []}  # the player's dream (D-119)
var npc_loans: Dictionary = {}  # household -> bank loan (D-083)
var mortgages: Dictionary = {}  # household, or "home#unit" for the player's flats -> mortgage (D-114)
var diary: Dictionary = Diary.empty()  # the player's diary (D-122)
var fines_due: Array = []  # the player's unpaid fines (D-114)
var _bank_profit := 0  # what the bank earned since the last week's close
var bad_credit: Dictionary = {}  # households the bank no longer lends to
var owned_units: Dictionary = {}  # "home#unit" the player owns (D-084)
var successions: Dictionary = {}  # "home#unit" -> open succession of the player's spouse's empty home (marriage ch. 2)
var player_shares: Dictionary = {}  # household -> {n, d, of}: the player's share of a home where heirs live (marriage ch. 2)
var _succ_data: Dictionary = {}
var residence: Dictionary = Housing.saved_residence(null, {})  # where the player lives (D-182): {home, next, here}
const HOME_ZONE := "int_casa_giocatore"  # the player's room, in any of their homes
const BANK := "banca"  # the bank's account (D-084)
var enterprise: Dictionary = Registry.empty()  # firms, services, professions (D-179)
var businesses: Array:  # the firms opened in the game (D-078); those working by orders apart (phase 2)
	get:
		return enterprise["firms"] if not enterprise.has("work") else enterprise["firms"].filter(func(f: Dictionary) -> bool: return not Registry.by_orders(f))
var _firms := EnterpriseDesk.new(self)
var _biz_type := ""
var _biz_sel := ""
var vacancies: Dictionary = {}  # open job slots after the last week (D-077)
var wages: Dictionary = {}  # weekly wages by segment, from the labour market (D-076)
var shop_stock: Dictionary = {}  # {shop: {item: qty}} (D-074)
var goods: Dictionary = {}  # the player's goods {item: qty} (D-074)
var _gifted: Dictionary = {}  # "npc|day" -> true: one gift per villager and day
var phone_log: Array = []  # calls made (D-073)
var _on_call := ""
var worn: Dictionary = {}  # D-148: clothes the player has on, {slot: item}
var _shop_open := ""  # villager on the phone with the player, "" if none
var gossip: Dictionary = {}  # who knows what about crimes (D-049)
var _calendar := Calendar.new()
var _lifecycle := Lifecycle.new()
var _migration := Migration.new()
var _couples := Couples.new()
var _homes := HomeDesk.new(self)  # who leaves the family home
var couple_since: Dictionary = {}  # "a|b" -> day the couple formed (D-092)
var _blackmail := Blackmail.new()
var appeals: Array = []  # [{cents, day}] fines of the Comune the player appealed (D-112)
var blackmails: Array = []  # [{npc, cents, day}] paid to the player (D-101); with asks, demand, answer when they strike back (D-142)
var _blackmail_news := PackedStringArray()   # told at the wake-up
var _bond_news := PackedStringArray()   # the player's bonds ended by a death or a move, told at the wake-up
var pregnancy: Dictionary = {}  # the player expecting: {father, due} (D-102)
var jail_until := 0  # D-143: game minute when the player leaves the cell, 0 = free
var _bonds := Bonds.new()
var bonds := Bonds.empty()  # D-152: the player's idea for the town and pacts
var rel_morning := {}  # D-154: {id: {w: warmth, f: familiarity}} at the last wake-up
var escaped := 0  # D-150: real hours still to serve after an escape, 0 = not wanted
var jail_case := {"lawyer": false, "serious": false}  # D-144: this arrest: lawyer already seen, no bail
var bail_paid := 0  # D-144: cents given back at the next wake-up
var arrest_hours := 0  # D-108: the player is to be held this many real hours
var sick_slow := 1.0  # D-107
var sick_until := 0  # game minute the player gets well (D-105)
var lovers: Dictionary = {}  # "a|b" -> day a secret affair began (D-097)
var hard_weeks: Dictionary = {}  # household -> hard weeks in a row (D-090)
var _subst := Substances.new()
var _purse := Purse.new()
var _work := PlayerWork.new()
var _vmoney := VillagerMoney.new()
var _tasks := WorkTasks.new()
var _rep := Reputation.new()
var _deeds := GoodDeeds.new()
var _funerals := Funerals.new()
## Funerals of this played day and later (D-061).
var funerals: Array = []
var _funeral_seen := {}
## Town days that passed in the last played day (D-062).
var _span_passed := 7
## What each villager thinks of the player from what they heard (D-059).
var reputation: Dictionary = {}
var _task_now: Dictionary = {}
## The player's job (D-056), saved with the player.
var work_state: Dictionary = PlayerWork.empty()
var _last_work_minutes := -1.0
var _work_told_day := -1
## Accounts and ledger (D-055), saved with the world.
var economy: Dictionary = {}
## The player's alcohol, tobacco and drugs (D-054), saved with the player.
var use_state: Dictionary = Substances.empty()
var _choice_mode := ""
var _morning_late := {}  # morning message waiting behind an epilogue: {title, text}, not saved
var _last_use_minutes := -1.0
var _use_told: Dictionary = {}
var asleep: Dictionary = {}  # player id -> in bed (D-050); one player for now
var _bed_told_day := -1
## The player character (D-035): sex, age, looks; {} until created.
var player: Dictionary = {}
var _memory := NpcMemory.new()
## AI voice for villagers' lines (GDD §8.3); off unless ai.dialogue_voice is set.
var _voice := LineVoice.new()
var _voice_task := -1
var _voice_busy := false
var _hearing := Hearing.new()
## What each villager remembers of the player (scripts/social/npc_memory.gd).
var memories: Dictionary = {}
## Money the player promised villagers (D-072): [{npc, cents, due}].
var promises: Array = []
## Social operations already tried today: "op|npc|target|day".
var _tried: Dictionary = {}
var _turns: Dictionary = {}
var _views: Dictionary = {}               # npc id -> view, current zone only
var _pathing: RefCounted
const UMBRELLAS: Array[Color] = [Color.WHITE, Color(0.45, 0.45, 0.5), Color(1.0, 0.75, 0.6), Color(0.7, 0.55, 0.9)]
var _weather := Weather.new()             # D-137
var _effects: Node2D
var _forced_weather := ""                 # dev: --show-weather=rain
var _anchors: Dictionary = {}
var population: Dictionary = {}
var people_by_id: Dictionary = {}
var _gen: RefCounted

@onready var _zone_view: Node2D = $ZoneView
@onready var _player: CharacterBody2D = $Player
@onready var _camera: Camera2D = $Camera
@onready var _hud: CanvasLayer = $HUD


func _ready() -> void:
	InputSetup.ensure_actions()
	_hud.interact_pressed.connect(try_interact)
	_hud.attack_pressed.connect(attack)
	_combat_view = CombatView.new()
	_combat_view.z_index = 5
	_player.add_child(_combat_view)
	_effects = EffectsView.new()
	add_child(_effects)
	if not _weather.load_default():
		for e in _weather.errors:
			Log.error("World", e)
	_hud.map_pressed.connect(toggle_map.bind(true))
	_hud.map_panel.closed.connect(func() -> void: _player.input_enabled = not _transitioning)
	_hud.settings_pressed.connect(open_settings)
	_hud.settings_panel.new_game_pressed.connect(new_game)
	_hud.settings_panel.closed.connect(func() -> void: _player.input_enabled = not _transitioning)
	_hud.npc_card.closed.connect(func() -> void:
		_restore_input()
		if _hud.diary_panel.visible:
			_hud.diary_panel.focus_back())
	_hud.diary_pressed.connect(open_diary)
	_hud.diary_panel.closed.connect(_restore_input)
	_hud.diary_panel.person_pressed.connect(open_npc_card)
	_hud.diary_panel.plans_changed.connect(save_world)
	_hud.diary_panel.dream_pressed.connect(func() -> void:
		_hud.diary_panel.hide_diary()
		_message_cell = player_cell()
		_choose_dream())
	_hud.message_shown.connect(func(title: String, text: String) -> void:
		if Diary.keeps(title, text):
			_diary_note(text))
	_hud.dialogue_panel.closed.connect(func() -> void:
		_on_call = ""
		_restore_input()
		save_world())
	_hud.dialogue_panel.line_sent.connect(_on_line_sent)
	_hud.dialogue_panel.action_requested.connect(_on_action_requested)
	if not _memory.load_default():
		for e in _memory.errors:
			Log.error("World", e)
	if not _ops.load_default():
		for e in _ops.errors:
			Log.error("World", e)
	if not _calendar.load_default():
		for e in _calendar.errors:
			Log.error("World", e)
	if not _funerals.load_default():
		for e in _funerals.errors:
			Log.error("World", e)
	if not _deeds.load_default():
		for e in _deeds.errors:
			Log.error("World", e)
	if not _rep.load_default():
		for e in _rep.errors:
			Log.error("World", e)
	if not _tasks.load_default():
		for e in _tasks.errors:
			Log.error("World", e)
	if not _vmoney.load_default():
		for e in _vmoney.errors:
			Log.error("World", e)
	if not _work.load_default():
		for e in _work.errors:
			Log.error("World", e)
	if not _purse.load_default():
		for e in _purse.errors:
			Log.error("World", e)
	if not _subst.load_default():
		for e in _subst.errors:
			Log.error("World", e)
	_hud.pocket_pressed.connect(open_pocket)
	_hud.moves_pressed.connect(open_moves)
	_hud.phone_pressed.connect(open_phone)
	if not _trade.load_default():
		for e in _trade.errors:
			Log.error("World", e)
	if not _housing.load_default():
		for e in _housing.errors:
			Log.error("World", e)
	if not _visits.load_default():
		for e in _visits.errors:
			Log.error("World", e)
	if not _combat.load_default():
		Log.error("World", "combattimento: JSON non valido")
	if not _bonds.load_default():
		Log.error("World", "idee e patti: JSON non valido")
	if not _groups.load_default():
		Log.error("World", "gruppi: JSON non valido")
	if not _politics.load_default():
		Log.error("World", "politica: JSON non valido")
	if not _projects.load_default():
		Log.error("World", "progetti: JSON non valido")
	if not _goals.load_default():
		for e in _goals.errors:
			Log.error("World", e)
	_smuggling.load_default()
	if not _town.load_default():
		for e in _town.errors:
			Log.error("World", e)
	if not _dreams.load_default():
		for e in _dreams.errors:
			Log.error("World", e)
	if not _legal.load_default():
		for e in _legal.errors:
			Log.error("World", e)
	if not _credit.load_default():
		for e in _credit.errors:
			Log.error("World", e)
	if not _biz.load_default():
		for e in _biz.errors:
			Log.error("World", e)
	if not _hiring.load_default():
		for e in _hiring.errors:
			Log.error("World", e)
	if not _labour.load_default():
		for e in _labour.errors:
			Log.error("World", e)
	if not _market.load_default():
		for e in _market.errors:
			Log.error("World", e)
	if not _shop.load_default():
		for e in _shop.errors:
			Log.error("World", e)
	if not _phone.load_default():
		for e in _phone.errors:
			Log.error("World", e)
	_hud.choice_panel.chosen.connect(_on_choice)
	_hud.challenge_panel.done.connect(func(kind: String) -> void:
		_choice_mode = ""
		_restore_input()
		_task_done(kind))
	_care.load_default()
	_wear.load_default()
	_workload.load_default()
	_school.load_default()
	_skills.load_default()
	_study = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/economy/study.json"))
	if not _couples.load_default():
		for e in _couples.errors:
			Log.error("World", e)
	if not _homes.rules.load_default():
		for e in _homes.rules.errors:
			Log.error("World", e)
	if not _migration.load_default():
		for e in _migration.errors:
			Log.error("World", e)
	if not _lifecycle.load_default():
		for e in _lifecycle.errors:
			Log.error("World", e)
	if not _gossip.load_default():
		for e in _gossip.errors:
			Log.error("World", e)
	if not _crimes.load_default():
		for e in _crimes.errors:
			Log.error("World", e)
	if not _custody.load_default():
		for e in _custody.errors:
			Log.error("World", e)
	if not _needs.load_default():
		for e in _needs.errors:
			Log.error("World", e)
	if not _quirks.load_default():
		for e in _quirks.errors:
			Log.error("World", e)
	_blackmail.load_default()
	if not _courtship.load_default():
		for e in _courtship.errors:
			Log.error("World", e)
	_hud.dialogue_panel.courtship_requested.connect(_on_courtship_requested)
	_hud.player_creation.created.connect(_on_player_created)
	_hud.dialogue_panel.card_requested.connect(func() -> void: open_npc_card(_hud.dialogue_panel.npc_id))
	if not _dialogue.load_default():
		for e in _dialogue.errors:
			Log.error("World", e)
	if not _hearing.load_default():
		for e in _hearing.errors:
			Log.error("World", e)
	var voice_service := Config.get_string("ai.dialogue_voice", "none")
	var why := _voice.setup(voice_service, Config.get_string("ai.dialogue_model", ""),
		Config.get_float("ai.shadow_timeout_seconds" if voice_service == "ollama" else "ai.dialogue_timeout_seconds", 8.0),
		Config.get_value("ai.compat_services", []),
		Config.get_string("ai.ollama_url", ""), Config.get_string("ai.careful_model", ""))
	Log.info("World", "voce dei dialoghi: %s" % ("attiva" if why.is_empty() else why))
	if why.is_empty() and voice_service != "ollama":
		# D-100: malevolent lines are rewritten on this computer, never remotely
		var why_local := _voice.setup_local(Config.get_string("ai.ollama_url", ""),
			Config.get_string("ai.careful_model", ""), Config.get_float("ai.careful_timeout_seconds", 90.0))
		Log.info("World", "voce locale per le battute sensibili: %s" % ("attiva" if why_local.is_empty() else why_local))
	if why.is_empty() and _voice.provider.has_method("warm_up"):
		# local model (D-070): load it now, without a thread, so the first line is quick
		var warm := HTTPRequest.new()
		warm.timeout = 300.0
		add_child(warm)
		warm.request_completed.connect(func(_r: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
			Log.info("World", "modello locale %s" % ("pronto" if code == 200 else "non caricato (%d)" % code))
			warm.queue_free())
		warm.request(_voice.provider.base_url + "/api/generate", PackedStringArray(["Content-Type: application/json"]),
			HTTPClient.METHOD_POST, JSON.stringify(_voice.provider.warm_body()))
	data = WorldData.new()
	if not data.load_all():
		for e in data.errors:
			Log.error("World", e)
		_hud.show_errors(data.errors)
		_player.input_enabled = false
		return
	_tile_size = data.catalog.tile_size
	_tile_set = TilesetBuilder.build(data.catalog)
	_camera.zoom = Vector2.ONE * Config.get_float("ui.camera_zoom", 3.0)
	_hud.set_touch_enabled(_touch_enabled())
	_generate_population()
	if _gen != null and not _meetings.load_default(_gen.attraction):
		for e in _meetings.errors:
			Log.error("World", e)
	enter_zone(WorldData.START_ZONE, WorldData.START_SPAWN)
	_restore_spot()
	var args := OS.get_cmdline_user_args()
	if _gen != null and _gen.appearance != null:
		var dev := false
		for a in args:
			if a.begins_with("--show-") or a in ["--autotest", "--smoke"]:
				dev = true
		if "--show-creation" in args or (player.is_empty() and not dev):
			_player.input_enabled = false
			_hud.player_creation.open(_gen.appearance)
		elif player.is_empty():
			player = PlayerProfile.build(PlayerProfile.default_choice())
	_dress_player()
	if "--show-sleep" in args:
		# Dev: night falls at home and the player goes to bed (D-050).
		clock.total_minutes = floorf(clock.total_minutes / 1440.0) * 1440.0 + 23 * 60 + 30
		_bed_told_day = clock.day()
		enter_zone("int_casa_giocatore", "bed")
		go_to_bed()
	for a in args:
		if a.begins_with("--show-weather="):
			_forced_weather = a.trim_prefix("--show-weather=")
		if a.begins_with("--show-zone="):
			# Dev: start inside a building (D-045).
			enter_zone(a.trim_prefix("--show-zone="), "entrance")
	if "--show-bar" in args and not _subst.data.is_empty():
		# Dev: tipsy at the bar counter with the order menu open (D-054).
		enter_zone("int_bar_campanile", "entrance")
		use_state = _subst.use(Substances.empty(), "wine", clock.total_minutes, 70.0, "M")["state"]
		use_state = _subst.use(use_state, "spritz", clock.total_minutes, 70.0, "M")["state"]
		_ask("bar", _texts()["order_title"], _texts()["order_text"], _priced(_subst.menu("bld_bar_campanile")))
	if "--show-jobs" in args and not _work.data.is_empty():
		# Dev: the job board in the Municipio (D-056).
		enter_zone("int_municipio", "entrance")
		open_job_board()
	if "--show-funeral" in args and not _funerals.data.is_empty():
		# Dev: a funeral going on in church (D-061); nobody really dies.
		var dead: Dictionary = living().filter(func(q: Dictionary) -> bool: return int(q["age"]) >= 60)[0]
		var rite := _funerals.plan(dead["id"], people_by_id, clock.day(), _workplaces)
		rite["start"] = 0
		rite["end"] = 1440
		funerals.append(rite)
		enter_zone("int_chiesa", "entrance")
	if "--show-task" in args and not _tasks.data.is_empty():
		# Dev: a task during the shift (D-058).
		work_state = _work.hire(PlayerWork.empty(), "shop_clerk", 30, clock.day())["state"]
		work_state["worked"] = 90.0
		_task_now = _tasks.pick(work_state, clock.day())
		_ask("task", "Al lavoro", _task_now["text"], _tasks.options(_task_now, clock.day()), "Lascia perdere")
	if "--autotest" in args:
		add_child(WorldAutotest.new())
	elif "--show-map" in args:
		toggle_map()
	elif "--show-settings" in args:
		open_settings()
	elif "--show-meeting" in args and _views.size() >= 2:
		# Dev: the two villagers nearest the player meet; the nearest is in earshot.
		var ids: Array = _views.keys()
		ids.sort_custom(func(x: String, y: String) -> bool:
			return _views[x].position.distance_to(_player.position) < _views[y].position.distance_to(_player.position))
		_show_meeting({"a": ids[0], "b": ids[1], "kind": "chat"})
	elif "--show-npc" in args and not _views.is_empty():
		open_npc_card(_views.keys()[0])
	elif ("--show-dialogue" in args or "--show-courtship" in args) and not _views.is_empty():
		var ids: Array = _views.keys()
		ids.sort()
		if "--show-courtship" in args:
			ids = ids.filter(func(id: String) -> bool: return int(people_by_id[id]["age"]) >= 18)
		open_dialogue(ids[0])
		for line in ["Buongiorno!", "Come ti chiami?", "Che lavoro fai?", "Mi parli della tua famiglia?"]:
			_on_line_sent("", line)
		if "--show-courtship" in args:
			_on_courtship_requested("compliment")
			_hud.dialogue_panel.open_composer()
		elif "--show-actions" in args:
			_hud.dialogue_panel.open_composer()
		elif "--show-recall" in args:
			# Next day the villager greets the player and recalls yesterday.
			clock.total_minutes += 24 * 60
			_on_line_sent("", "Buongiorno!")
			_on_line_sent("", "Che lavoro fai?")
			_on_line_sent("", "Che lavoro fai?")
		elif "--show-action-result" in args:
			for id: String in knowledge:
				if id != ids[0] and knows(id, "name"):
					_on_action_requested("ask_about", id, ["name", "job"])
					break
	elif "--smoke" in args:
		await get_tree().process_frame
		Log.info("World", "SMOKE OK")
		get_tree().quit(0)


func _touch_enabled() -> bool:
	match Config.get_string("ui.touch_controls", "auto"):
		"on":
			return true
		"off":
			return false
		_:
			return DisplayServer.is_touchscreen_available()


func get_player() -> CharacterBody2D:
	return _player


func get_hud() -> CanvasLayer:
	return _hud


func is_transitioning() -> bool:
	return _transitioning


func enter_zone(zone_id: String, spawn_name: String) -> bool:
	var zone: ZoneData = data.zones.get(zone_id)
	if zone == null or not zone.spawns.has(spawn_name):
		Log.error("World", "destinazione non valida %s/%s" % [zone_id, spawn_name])
		return false
	if zone_id != str(_visits.data.get("zone", "")):
		visit = {}
	current_zone = zone
	StreetView.day = clock.day()
	_zone_view.build(zone, _tile_set, _tile_size)
	var none: Array[Vector2] = []
	_effects.set_chimneys(StreetView.chimneys(zone, _tile_size) if zone.kind == "exterior" else none)
	_pathing = Pathing.new(zone)
	_stalls_up = false
	_props_key = ""
	_taxi = {}
	_update_stalls()
	_update_cells()
	_show_crate()
	_art.walls()
	_update_props()
	_anchors = NpcPlacement.home_anchors(zone)
	_views.clear()
	_spawn_npcs(zone, false)
	place_player(zone.spawns[spawn_name])
	_door_armed = zone.door_at(player_cell()).is_empty()
	_focus = {}
	_hud.set_prompt(_focus)
	_hud.set_place(str(visit.get("title", "La tua prima casa" if zone_id == HOME_ZONE and residence["here"] != residence["home"] else zone.display_name)))
	_update_camera(true)
	Log.info("World", "zona %s, ingresso %s" % [zone_id, spawn_name])
	zone_changed.emit(zone_id)
	var ps: Dictionary = _quirks.data.get("player_sick", {})
	var m := clock.minute_of_day()
	if player_sick() and zone_id == str(ps.get("clinic_zone", "")) and m >= int(_quirks.data["visit_start"]) and m < int(_quirks.data["visit_end"]):
		_ask("care", "Poliambulatorio", "Il medico può visitarti subito. Se i soldi non bastano, la banca ti presta il resto.",
			[{"id": "clinic", "label": "Fatti visitare: %s" % Purse.money(_care_price("visit"))}], "Non ora")
	return true


func place_player(cell: Vector2i) -> void:
	_player.position = cell_center(cell)
	_player.velocity = Vector2.ZERO


func cell_center(cell: Vector2i) -> Vector2:
	return Vector2(cell * _tile_size) + Vector2.ONE * (_tile_size / 2.0)


func player_cell() -> Vector2i:
	return Vector2i((_player.position / _tile_size).floor())


func _process(_delta: float) -> void:
	_player.touch_input = _hud.joystick_vector()
	if not _hud.diary_panel.visible:  # D-122: time waits while the player reads or writes
		clock.advance(_delta, Config.get_float("time.game_minutes_per_real_second", 0.4))
	# Two lines: the week and the time, so the top message never touches it.
	if not economy.is_empty():
		_hud.set_money(Purse.money(Purse.balance(economy, Purse.PLAYER)))
	_hud.set_clock(Calendar.label(clock.day(), clock.minute_of_day()).replace(" — ", "
") if not _calendar.data.is_empty() else clock.label())
	_jail_tick()
	_needs_tick()
	_use_tick()
	_work_tick()
	_funeral_tick()
	_taxi_tick()
	_update_props()
	_event_tick()
	if clock.quarter() != _last_quarter and current_zone != null:
		_last_quarter = clock.quarter()
		_spawn_npcs(current_zone, true)
	_meet_tick()
	_crowd_tick()
	_closing_tick()
	_visit_tick()
	_night_tick()
	_fight_starts()
	_fight_tick(_delta)
	var hour := int(clock.total_minutes / 60.0)
	if hour != _last_saved_hour and not people_by_id.is_empty():
		_last_saved_hour = hour
		save_world()
	if current_zone != null:
		_update_camera(false)
		_effects_tick()


## Weather, chimneys and steps as particles (D-137).
func _effects_tick() -> void:
	var seed := int(population.get("seed", 0))
	var date := Calendar.date_of(clock.day())
	var minute := clock.minute_of_day()
	var lit: Array = []
	for i in _effects.chimneys.size():
		lit.append(_weather.smokes(seed, date, minute, i))
	var size := get_viewport_rect().size / _camera.zoom
	_update_umbrellas(current_zone.kind == "exterior" and sky(minute) != Weather.CLEAR)
	_effects.refresh(current_zone.kind == "exterior", sky(minute),
		Rect2(_camera.get_screen_center_position() - size / 2.0, size), lit, _player.position + Vector2(0, 7), _player.velocity.length() > 20.0)


func _physics_process(_delta: float) -> void:
	if current_zone == null or _transitioning:
		return
	var cell := player_cell()
	var door := current_zone.door_at(cell)
	if door.is_empty():
		_door_armed = true
	elif _door_armed:
		_door_armed = false
		use_door(door)
		return
	if _hud.is_message_visible() and (cell - _message_cell).length() >= MESSAGE_WALK_AWAY:
		_hud.hide_message()
	var target := _smuggle_focus(cell)
	if target.is_empty():
		target = _event_focus(cell)
	if target.is_empty():
		target = _npc_focus(cell)
	if target.is_empty():
		target = _door_named(current_zone.find_interactable(cell, _player.facing))
	if target != _focus:
		_focus = target
		_hud.set_prompt(_focus)


func _unhandled_input(event: InputEvent) -> void:
	if _hud.challenge_panel.visible:
		return
	if _hud.npc_card.visible:
		if event.is_action_pressed("ui_cancel"):
			_hud.npc_card.hide_card()
			get_viewport().set_input_as_handled()
		return
	if _hud.diary_panel.visible:
		if event.is_action_pressed("ui_cancel") or (event.is_action_pressed("diary") and not get_viewport().gui_get_focus_owner() is LineEdit):
			_hud.diary_panel.hide_diary()
			get_viewport().set_input_as_handled()
		return
	if _hud.dialogue_panel.visible:
		if event.is_action_pressed("ui_cancel"):
			if _hud.dialogue_panel.composer_open():
				_hud.dialogue_panel.close_composer()
			else:
				_hud.dialogue_panel.hide_dialogue()
			get_viewport().set_input_as_handled()
		return
	if _hud.settings_panel.visible:
		if event.is_action_pressed("ui_cancel"):
			_hud.settings_panel.hide_settings()
			get_viewport().set_input_as_handled()
		return
	if _hud.map_panel.visible and event.is_action_pressed("ui_cancel"):
		_hud.map_panel.hide_map()
		get_viewport().set_input_as_handled()
		return
	if not _hud.map_panel.visible and _zoom_input(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("map"):
		toggle_map()
		get_viewport().set_input_as_handled()
		return
	if _hud.map_panel.visible:
		return
	if event.is_action_pressed("diary"):
		open_diary()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("crouch") and _player.input_enabled:
		_player.do("" if _player.action == "crouch" else "crouch")
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("attack"):
		attack()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact"):
		try_interact()
		get_viewport().set_input_as_handled()


## Settings panel; the player stands still while it is open.
func open_settings() -> void:
	if _transitioning:
		return
	if _hud.map_panel.visible:
		_hud.map_panel.hide_map()
	_player.input_enabled = false
	_player.velocity = Vector2.ZERO
	_hud.settings_panel.show_settings()


## Full-screen map of the current zone; the player stands still while it is open.
## Keyboard (M) opens and closes it instantly; pointer or touch animates it.
func toggle_map(from_pointer := false) -> void:
	if current_zone == null or _transitioning:
		return
	if _hud.map_panel.visible:
		_hud.map_panel.hide_map(from_pointer)
		return
	_player.input_enabled = false
	_player.velocity = Vector2.ZERO
	var town := current_zone.id == WorldData.START_ZONE
	_hud.map_panel.show_map(current_zone, data.catalog, data.buildings, player_cell(), from_pointer, _own_places() if town else [], _renamed() if town else {})


## Whether the player may go through a building's door now. Who works there
## also enters during their own shift (D4).
func door_verdict(building: Dictionary) -> Dictionary:
	var verdict := BuildingRegistry.can_enter(building, PLAYER_ID, clock.minute_of_day(), holiday())
	if not verdict["allowed"] and _work.on_shift_at(work_state, str(building.get("id", "")), clock.minute_of_day(), holiday()):
		return {"allowed": true, "reason": ""}
	return verdict


func use_door(door: Dictionary) -> void:
	if not visit.is_empty():
		_end_visit()
		return
	var building_id: String = door["building"]
	if not building_id.is_empty():
		var building := data.buildings.get_building(building_id)
		var verdict := door_verdict(building)
		if not verdict["allowed"]:
			_message_cell = player_cell()
			_hud.show_message(str(building.get("name", "")), verdict["reason"])
			Log.info("World", "accesso negato: %s" % building_id)
			return
	if door["to_zone"] == HOME_ZONE:
		residence["here"] = ""
	elif current_zone.id == HOME_ZONE and residence["here"] != "":
		_transition(door["to_zone"], door["to_spawn"], _door_cell(_flat_building(residence["here"])))
		return
	_transition(door["to_zone"], door["to_spawn"])


func try_interact() -> void:
	if _transitioning or _focus.is_empty():
		return
	if _focus.get("kind", "") == "npc":
		open_dialogue(_focus["id"])
		interacted.emit(_focus["id"])
		return
	if _focus.get("kind", "") == "smuggling":
		_smuggle_menu(_focus["id"])
		interacted.emit(_focus["id"])
		return
	if _focus.get("town_event", false):
		_event_menu()
		interacted.emit(_focus["id"])
		return
	if jail_until > 0:
		_cell_menu()
		interacted.emit(_focus["id"])
		return
	if _thing_broken(str(_focus.get("id", ""))):
		interacted.emit(_focus["id"])
		return
	if _focus.get("id", "") == "autosalone_scrivania" and not economy.is_empty():
		_car_shop()
		interacted.emit(_focus["id"])
		return
	if _focus.get("id", "") == "municipio_lavoro" and not _work.data.is_empty():
		open_job_board()
		interacted.emit(_focus["id"])
		return
	if _focus.get("id", "") == "casa_table" and residence["here"] == residence["home"] and not _home_shop().is_empty():
		_work_at_home(str(_home_shop()["id"]))
		interacted.emit(_focus["id"])
		return
	if _focus.get("id", "") == "casa_fridge":
		var knife: bool = not "knife" in fight["owned"]
		var options: Array = [{"id": "cook", "label": "Cucina qualcosa (1 ora)\n%s di ingredienti" % Purse.money(_dish_cost()), "icon": "frying_pan"}]
		if knife:
			options.append({"id": "knife", "label": "Prendi il coltello", "icon": "kitchen_knife"})
		_ask("kitchen", _focus["title"], str(_focus["text"]) + (" Nel cassetto accanto c'è un coltello da cucina." if knife else ""), options)
		interacted.emit(_focus["id"])
		return
	if _focus.get("id", "") == "scuola_cattedra" and not (_estate()["school"] as Dictionary).is_empty():
		_message_cell = player_cell()
		_hud.show_message(_focus["title"], _school.text(estate["school"]))
		interacted.emit(_focus["id"])
		return
	if _focus.get("id", "") == "municipio_sportello" and politics["next"] >= 0:
		open_town_hall()
		interacted.emit(_focus["id"])
		return
	if _focus.get("id", "") == "bar_counter" and not _subst.data.is_empty():
		open_bar()
		interacted.emit(_focus["id"])
		return
	if _focus.get("id", "") == "uffici_banca" and not _credit.data.is_empty():
		open_bank()
		interacted.emit(_focus["id"])
		return
	if _focus.get("id", "") == "alim_counter" and not _shop.data.is_empty():
		open_shop("bld_alimentari")
		interacted.emit(_focus["id"])
		return
	if _focus.get("id", "") == "sud_sartoria" and not _shop.data.is_empty():
		open_shop("bld_portici_sud")
		interacted.emit(_focus["id"])
		return
	if _focus.get("id", "") == "casa_bed" and not _calendar.data.is_empty():
		go_to_bed()
		interacted.emit(_focus["id"])
		return
	if str(_focus.get("id", "")).begins_with("bells_") and not _visits.data.is_empty():
		_knock("bld_" + str(_focus["id"]).trim_prefix("bells_"))
		interacted.emit(_focus["id"])
		return
	if str(_focus.get("id", "")).begins_with("house_") and not _visits.data.is_empty():
		_knock(_focus["id"])
		interacted.emit(_focus["id"])
		return
	_message_cell = player_cell()
	var board := _board_text() if _focus["id"] == "notice_board" else ""
	_hud.show_message(_focus["title"], board if board != "" else _focus["text"])
	Log.info("World", "interazione %s (%s)" % [_focus["id"], _focus["verb"]])
	interacted.emit(_focus["id"])


## Knocking at a house (D-118): one household answers at once, several have
## a doorbell each.
func _knock(home: String) -> void:
	var bells := Visits.bells(living(), home)
	for b: Dictionary in bells:
		var shop := _home_business(b["id"])
		if not shop.is_empty():
			b["label"] += "\n" + str(_biz.type_of(shop["type"]).get("label", ""))
	_bell_home = home
	var mine := _my_shop_at(home)
	if not mine.is_empty():
		bells.push_front({"id": "work:" + mine["id"], "label": "Lavora: " + str(_biz.type_of(mine["type"])["label"])})
	var flats := _flat_options(home)
	if bells.size() > 1 or not mine.is_empty() or not flats.is_empty():
		_ask("bell", _visits.text("bells_title"), _visits.text("bells"), flats + bells)
	elif bells.size() == 1:
		_ring(bells[0]["id"])
	else:
		_message_cell = player_cell()
		_hud.show_message("Porta di casa", _visits.text("nobody"))


## People of `household` who are in `home` now.
func _at_home(home: String, household: String) -> Array:
	var minute := clock.minute_of_day()
	return living().filter(func(p: Dictionary) -> bool:
		return str(p["household"]) == household and str(p["home"]) == home and npc_where(p, minute) == home)


## Who receives customers in that home now (D-132), "" if nobody.
func _shopkeeper(household: String) -> String:
	var m := clock.minute_of_day()
	var shop := _home_business(household)
	return str(shop["owner"]) if not shop.is_empty() and not holiday() and m >= int(_biz.data["home_from"]) and m < int(_biz.data["home_to"]) else ""


func _ring(household: String) -> void:
	var r := _visits.answer(_at_home(_bell_home, household), relations, clock.minute_of_day(), _shopkeeper(household))
	var line := _visits.text(r["why"])
	if r["host"] != "":
		var host: Dictionary = people_by_id[r["host"]]
		line = line.format({"name": NpcCard.title_of(host, knows(r["host"], "name"))})
		visit = {"home": _bell_home, "household": household, "title": "Casa " + str(host["surname"])}
		await _transition(_visits.data["zone"], "entrance")
	_message_cell = player_cell()
	_hud.show_message("Porta di casa", line)


## Back in the street, in front of the door the player came in by.
func _end_visit() -> void:
	var cell := _visit_exit()
	await _transition(WorldData.START_ZONE, "casa_out", cell)


func _visit_exit() -> Vector2i:
	return _door_cell(str(visit["home"]))


## In the street, in front of the door of `home`; the first home's door if it has none.
func _door_cell(home: String) -> Vector2i:
	var town: ZoneData = data.zones[WorldData.START_ZONE]
	for it: Dictionary in town.interactables:
		if it["id"] == home or it["id"] == "bells_" + home.trim_prefix("bld_"):
			for d: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]:
				if town.is_walkable(it["cell"] + d) and town.door_at(it["cell"] + d).is_empty():
					return it["cell"] + d
	return town.spawns["casa_out"]


## The visit ends when nobody who would open is at home any more.
func _visit_tick() -> void:
	if visit.is_empty() or _transitioning or _choice_mode != "" or not _player.input_enabled:
		return
	if _visits.answer(_at_home(visit["home"], visit["household"]), relations, clock.minute_of_day(), _shopkeeper(visit["household"]))["host"] != "":
		return
	await _end_visit()
	_message_cell = player_cell()
	_hud.show_message("Porta di casa", _visits.text("leave"))


func _transition(zone_id: String, spawn_name: String, cell: Variant = null) -> void:
	_transitioning = true
	_player.input_enabled = false
	await _hud.fade(1.0, FADE_SECONDS)
	enter_zone(zone_id, spawn_name)
	if cell != null:
		place_player(cell)
		_door_armed = true
		_update_camera(true)
	await _hud.fade(0.0, FADE_SECONDS)
	_player.input_enabled = true
	_transitioning = false


## Adjustable zoom (D-069): mouse wheel, + and - keys, trackpad pinch and
## two-finger pinch on touch screens, within ui.camera_zoom_min/max.
const ZOOM_STEP := 1.15
var _touches := {}
var _pinch := 0.0


static func clamp_zoom(z: float, lo: float, hi: float) -> float:
	return clampf(snappedf(z, 0.01), lo, hi)


func set_zoom(z: float) -> void:
	z = clamp_zoom(z, Config.get_float("ui.camera_zoom_min", 2.0), Config.get_float("ui.camera_zoom_max", 8.0))
	_camera.zoom = Vector2.ONE * z
	_update_camera(true)


func _zoom_input(event: InputEvent) -> bool:
	var z := _camera.zoom.x
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		set_zoom(z * (ZOOM_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP))
		return true
	if event is InputEventMagnifyGesture:
		set_zoom(z * event.factor)
		return true
	if event is InputEventKey and event.pressed and event.keycode in [KEY_PLUS, KEY_EQUAL, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
		set_zoom(z * (1.0 / ZOOM_STEP if event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT] else ZOOM_STEP))
		return true
	# two fingers: the change in their distance scales the zoom
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		_pinch = 0.0
	elif event is InputEventScreenDrag and _touches.has(event.index):
		_touches[event.index] = event.position
		if _touches.size() == 2:
			var p: Array = _touches.values()
			var d := (p[0] as Vector2).distance_to(p[1])
			if _pinch > 0.0 and d > 0.0:
				set_zoom(z * d / _pinch)
			_pinch = d
			return true
	return false


## Camera follows the player but never shows outside the zone; zones
## smaller than the screen are centred.
func _update_camera(snap: bool) -> void:
	var view := get_viewport_rect().size / _camera.zoom
	var size := Vector2(current_zone.width, current_zone.height) * _tile_size
	var target := _player.position
	for axis in 2:
		if size[axis] <= view[axis]:
			target[axis] = size[axis] / 2.0
		else:
			target[axis] = clampf(target[axis], view[axis] / 2.0, size[axis] - view[axis] / 2.0)
	_camera.position = target
	if snap:
		_camera.reset_smoothing()


## Builds the starting villagers from the configured seed (GDD §17.2).
func _generate_population() -> void:
	_gen = PopulationGenerator.new()
	if not _gen.load_default():
		for e in _gen.errors:
			Log.error("World", e)
		_hud.show_errors(_gen.errors)
		return
	var seed := Config.get_int("simulation.rng_seed", 1)
	_workplaces = Routine.workplaces_from(_gen.jobs_cat)
	for j: Dictionary in _gen.jobs_cat["jobs"]:
		_quirks.classes[j["id"]] = j["physical_class"]
	var saver := WorldSave.new()
	# The autotest needs a known world: fresh start, never the player's save.
	var saved := {}
	if not _autotest():
		var file := WorldSave.usable(_save_path())
		if Config.store.source_of("simulation.rng_seed") == "default":
			# Each new game is another town; a saved one keeps its own seed (D-145).
			seed = WorldSave.seed_of(file) if file != "" else randi_range(1, 999999999)
		if file != "":
			saved = saver.load_for(file, seed, PopulationGenerator.VERSION)
			if not saved.is_empty() and not saved.has("enterprise") and not WorldSave.keep_copy(file, "%s.pre-imprese-%d" % [_save_path(), seed]):
				Log.warn("World", "copia del salvataggio precedente non riuscita")
			if not saved.is_empty() and _firms.services_on() and not saved.get("enterprise", {}).has("work") and not WorldSave.keep_copy(file, "%s.pre-servizi-%d" % [_save_path(), seed]):
				Log.warn("World", "copia prima dei servizi non riuscita")
			if not saved.is_empty() and _firms.services_on() and _firms.caps.products != null and saved.get("enterprise", {}).has("work") and int(saved["enterprise"].get("v", 1)) < 3 and not WorldSave.keep_copy(file, "%s.pre-prodotti-%d" % [_save_path(), seed]):
				Log.warn("World", "copia prima dei prodotti non riuscita")
			if not saved.is_empty() and _firms.services_on() and WorldSave.before_evenings(saved) and not WorldSave.keep_copy(file, "%s.pre-serate-%d" % [_save_path(), seed]):
				Log.warn("World", "copia prima delle serate non riuscita")
		if saved.is_empty():
			# A save this version cannot read is put aside, never overwritten.
			for e in saver.errors:
				Log.warn("World", e)
			if not WorldSave.set_aside(_save_path(), _save_tag()):
				Log.error("World", "salvataggio precedente non spostato")
	if not saved.is_empty():
		population = {"ok": true, "seed": seed, "attempt": int(saved.get("attempt", 0)),
			"people": saved["people"], "households": saved["households"]}
		clock.total_minutes = float(saved.get("clock_minutes", GameClock.START_MINUTE))
		var k: Variant = saved.get("knowledge", {})
		if typeof(k) == TYPE_DICTIONARY:
			knowledge = k
		relations = PlayerRelations.from_saved(saved.get("relations", {}))
		memories = NpcMemory.from_saved(saved.get("memories", {}))
		links = NpcInteractions.from_saved(saved.get("links", {}))
		needs = _needs.from_saved(saved.get("needs", {}))
		custody = Custody.from_saved(saved.get("custody", {}))
		funerals = Funerals.from_saved(saved.get("funerals", []), 0)
		Calendar.from_saved(saved.get("calendar", {}), clock.day())
		crimes = Crimes.from_saved(saved.get("crimes", []))
		gossip = Gossip.from_saved(saved.get("gossip", {}))
		phone_log = Phone.from_saved(saved.get("phone_log", []))
		shop_stock = Shop.from_saved(saved.get("shop_stock", {}))
		market = Market.from_saved(saved.get("market", {}))
		wages = Labour.from_saved(saved.get("wages", {}))
		_firms.loaded(saved)
		vacancies = Registry.tidy(saved["vacancies"]) if typeof(saved.get("vacancies")) == TYPE_DICTIONARY else {}
		home_rent = float(saved.get("home_rent", 0.0))
		arrears = saved.get("arrears", {}) if typeof(saved.get("arrears")) == TYPE_DICTIONARY else {}
		npc_loans = {}
		var nl: Variant = saved.get("npc_loans", {})
		if typeof(nl) == TYPE_DICTIONARY:
			for hk: String in nl:
				var l := Credit.from_saved(nl[hk])
				if not l.is_empty():
					npc_loans[hk] = l
		mortgages = {}
		var mg: Variant = saved.get("mortgages", {})
		if typeof(mg) == TYPE_DICTIONARY:
			for mk: String in mg:
				var ml := Credit.from_saved(mg[mk])
				if not ml.is_empty():
					mortgages[mk] = ml
		fines_due = Credit.fines_from_saved(saved.get("fines_due", []))
		bad_credit = saved.get("bad_credit", {}) if typeof(saved.get("bad_credit")) == TYPE_DICTIONARY else {}
		owned_units = saved.get("owned_units", {}) if typeof(saved.get("owned_units")) == TYPE_DICTIONARY else {}
		successions = saved.get("successions", {}) if typeof(saved.get("successions")) == TYPE_DICTIONARY else {}
		player_shares = saved.get("player_shares", {}) if typeof(saved.get("player_shares")) == TYPE_DICTIONARY else {}
		residence = Housing.saved_residence(saved.get("player", {}).get("residence") if typeof(saved.get("player")) == TYPE_DICTIONARY else null, owned_units)
		hard_weeks = saved.get("hard_weeks", {}) if typeof(saved.get("hard_weeks")) == TYPE_DICTIONARY else {}
		couple_since = saved.get("couple_since", {}) if typeof(saved.get("couple_since")) == TYPE_DICTIONARY else {}
		lovers = saved.get("lovers", {}) if typeof(saved.get("lovers")) == TYPE_DICTIONARY else {}
		appeals = []
		var ap: Variant = saved.get("appeals", [])
		if typeof(ap) == TYPE_ARRAY:
			for a: Variant in ap:
				if typeof(a) == TYPE_DICTIONARY:
					appeals.append({"cents": int(a.get("cents", 0)), "day": int(a.get("day", 0))})
		blackmails = saved.get("blackmails", []) if typeof(saved.get("blackmails")) == TYPE_ARRAY else []
		pregnancy = saved.get("pregnancy", {}) if typeof(saved.get("pregnancy")) == TYPE_DICTIONARY else {}
		sick_until = int(saved.get("sick_until", 0))
		arrest_hours = int(saved.get("arrest_hours", 0))
		jail_until = int(saved.get("jail_until", 0))
		escaped = int(saved.get("escaped", 0))
		bonds = _bonds.from_saved(saved.get("bonds"))
		rel_morning = Shop.from_saved(saved["rel_morning"]) if saved.has("rel_morning") else {"old": 1}
		bail_paid = int(saved.get("bail_paid", 0))
		var jc: Variant = saved.get("jail_case")
		if typeof(jc) == TYPE_DICTIONARY:
			jail_case = {"lawyer": bool(jc.get("lawyer", false)), "serious": bool(jc.get("serious", false)), "visited": bool(jc.get("visited", false)), "tried": bool(jc.get("tried", false))}
		sick_slow = float(saved.get("sick_slow", 0.6))
		loan = Credit.from_saved(saved.get("player", {}).get("loan", {}) if typeof(saved.get("player")) == TYPE_DICTIONARY else {})
		diary = Diary.from_saved(saved.get("player", {}).get("diary") if typeof(saved.get("player")) == TYPE_DICTIONARY else null)
		smuggle = _smuggling.from_saved(saved.get("player", {}).get("smuggling") if typeof(saved.get("player")) == TYPE_DICTIONARY else null)
		town_event = _town.from_saved(saved.get("town_event"))
		politics = Politics.from_saved(saved.get("politics"))
		fight = _combat.from_saved(saved.get("fight"))
		groups = Groups.from_saved(saved.get("groups"))
		lesson_day = int(saved.get("lesson_day", -1))
		estate = saved.get("estate", {}) if typeof(saved.get("estate")) == TYPE_DICTIONARY else {}
		_art.loaded()
		town_last = saved.get("town_last", {}) if typeof(saved.get("town_last")) == TYPE_DICTIONARY else {}
		dream_state = _dreams.from_saved(saved.get("player", {}).get("dream") if typeof(saved.get("player")) == TYPE_DICTIONARY else null)
		_gifted = saved.get("gifted", {}) if typeof(saved.get("gifted")) == TYPE_DICTIONARY else {}
		goods = Shop.from_saved(saved.get("player", {}).get("goods", {}) if typeof(saved.get("player")) == TYPE_DICTIONARY else {})
		worn = _shop.worn_from(saved.get("player", {}).get("worn") if typeof(saved.get("player")) == TYPE_DICTIONARY else {}, goods)
		promises = saved.get("promises", []) if typeof(saved.get("promises")) == TYPE_ARRAY else []
		economy = Purse.from_saved(saved.get("economy", {}))
		player = PlayerProfile.from_saved(saved.get("player", {}), _gen.appearance)
		work_state = PlayerWork.from_saved(saved.get("player", {}).get("work", {}) if typeof(saved.get("player")) == TYPE_DICTIONARY else {})
		use_state = Substances.from_saved(saved.get("player", {}).get("use", {}) if typeof(saved.get("player")) == TYPE_DICTIONARY else {})
		reputation = Reputation.from_saved(saved.get("player", {}).get("reputation", {}) if typeof(saved.get("player")) == TYPE_DICTIONARY else {})
		_saved_spot = saved.get("player", {}).get("spot", {}) if typeof(saved.get("player")) == TYPE_DICTIONARY else {}
		Log.info("World", "mondo caricato dal salvataggio")
	else:
		if not saver.errors.is_empty():
			Log.warn("World", "salvataggio ignorato: " + "; ".join(saver.errors))
		population = _gen.generate(seed)
		Calendar.from_saved({}, 1)
		Calendar.span = Calendar.clean_span(Config.get_int("time.days_per_played_day", 7))
	if economy.is_empty() and not _purse.data.is_empty():
		economy = _purse.start(clock.day())
	_firms.apply()
	_firms.no_ghost_jobs()
	_firms.player_posts()
	_quote()
	_vmoney.wages = wages
	if not economy.is_empty() and not _work.data.is_empty():
		for o: Dictionary in _work.data["offers"]:
			economy = Purse.endow(economy, o["workplace"], int(_work.data["employer_capital"]), clock.day())
	if not economy.is_empty() and not _vmoney.data.is_empty() and population.get("ok", false):
		if _credit.data.has("bank"):
			economy = Purse.endow(economy, BANK, int(_credit.data["bank"]["capital"]), clock.day())
		economy = _vmoney.setup(economy, population["households"], _gen.jobs_cat, clock.day())
	if not population["ok"]:
		Log.error("World", "popolazione non valida: " + "; ".join(population["errors"]))
		_hud.show_errors(population["errors"])
		return
	for p: Dictionary in population["people"]:
		people_by_id[p["id"]] = p
	Kinship.recall(population["people"], people_by_id)
	_upgrade_successions()  # coheirs: shares by person
	if not living().any(func(p: Dictionary) -> bool: return p.has("goal")):
		_goals_week()  # a new world, or a save from before D-121
	if politics["next"] < 0 and not _politics.data.is_empty():
		politics = _politics.start(living(), seed, Calendar.date_of(clock.day()))
	Log.info("World", "popolazione: %d abitanti, seed %d, tentativo %d" % [
		people_by_id.size(), seed, int(population["attempt"])])


func _autotest() -> bool:
	return "--autotest" in OS.get_cmdline_user_args()


func _save_tag() -> String:
	return Time.get_datetime_string_from_system().replace(":", "").replace("-", "")


## A new town and a new character. The old save stays on disk (D-145).
func new_game() -> void:
	save_world()
	if not WorldSave.set_aside(_save_path(), _save_tag()):
		_message_cell = player_cell()
		_hud.show_message("Nuova partita", "Non riesco a mettere da parte la partita attuale: non cambia nulla.")
		return
	people_by_id = {}  # nothing more to save from this world
	Calendar.from_saved({}, 1)
	get_tree().reload_current_scene.call_deferred()


func _save_path() -> String:
	return Config.get_string("save.path", WorldSave.DEFAULT_PATH)


## Writes population and clock to user:// (every game hour and on quit).
func save_world() -> void:
	if people_by_id.is_empty() or _autotest():
		return
	var saver := WorldSave.new()
	var ok := saver.save(_save_path(), {"world_seed": int(population["seed"]),
		"generator_version": PopulationGenerator.VERSION, "attempt": int(population["attempt"]),
		"clock_minutes": clock.total_minutes, "knowledge": knowledge, "politics": politics, "fight": fight, "groups": groups, "estate": estate, "lesson_day": lesson_day, "relations": relations, "memories": memories, "links": links, "needs": needs, "custody": Custody.released(custody, clock.day()), "funerals": funerals, "calendar": Calendar.to_saved(), "crimes": crimes, "gossip": gossip, "promises": promises, "phone_log": phone_log, "shop_stock": shop_stock, "market": market, "wages": wages, "enterprise": enterprise, "vacancies": vacancies, "home_rent": home_rent, "arrears": arrears, "npc_loans": npc_loans, "mortgages": mortgages, "fines_due": fines_due, "bad_credit": bad_credit, "owned_units": owned_units, "successions": successions, "player_shares": player_shares, "hard_weeks": hard_weeks, "couple_since": couple_since, "lovers": lovers, "blackmails": blackmails, "appeals": appeals, "pregnancy": pregnancy, "sick_until": sick_until, "arrest_hours": arrest_hours, "jail_until": jail_until, "escaped": escaped, "bonds": bonds, "rel_morning": rel_morning, "jail_case": jail_case, "bail_paid": bail_paid, "sick_slow": sick_slow, "gifted": _gifted, "town_event": town_event, "town_last": town_last, "economy": economy, "people": population["people"],
		"player": {"choice": player.get("choice", {}), "spot": _spot_now(), "use": use_state, "work": work_state, "reputation": reputation, "goods": goods, "worn": worn, "loan": loan, "dream": dream_state, "diary": diary, "smuggling": smuggle, "residence": residence},
		"households": population["households"]})
	if not ok:
		Log.error("World", "; ".join(saver.errors))


func _notification(what: int) -> void:
	# On a phone the game may be closed while it is in the background.
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST, NOTIFICATION_APPLICATION_PAUSED]:
		save_world()


## Villagers go where their routine says for the current time. On zone
## entry they are placed at once; when the time changes they walk: out of
## the door of the place they leave, along the streets, into the door of
## the place they reach. Who goes out of sight walks to the door first.
func _spawn_npcs(zone: ZoneData, walk: bool) -> void:
	if not walk:
		for v in _views.values():
			if is_instance_valid(v):
				v.queue_free()
		_views.clear()
	if people_by_id.is_empty():
		return
	var minute := clock.minute_of_day()
	var where: Dictionary = {}
	var alive := living()
	for p: Dictionary in alive:
		where[p["id"]] = npc_where(p, minute)
	if walk and visit.is_empty():
		_taxi_for_town(alive, where)
	if zone.kind == "interior":
		for p: Dictionary in alive:
			# In their flat upstairs, not in the shop (D-129).
			if visit.is_empty() and where[p["id"]] == zone.building_id and p["home"] == zone.building_id and (str(_workplaces.get(p.get("job", ""), "")) != zone.building_id or Business.is_home(str(p["job"]))):
				where[p["id"]] = ""
		where = NpcPlacement.at_workstations(zone, alive, where)
	if not visit.is_empty():
		for p: Dictionary in alive:
			var here: bool = where[p["id"]] == visit["home"] and p["home"] == visit["home"] and p["household"] == visit["household"]
			where[p["id"]] = str(_visits.data["place"]) if here else ""
	var shown := where.duplicate()
	var indoors := {}
	if zone.kind == "exterior":
		for p: Dictionary in alive:
			if NpcPlacement.is_indoors(where[p["id"]]):
				indoors[p["id"]] = true
				shown[p["id"]] = ""
	var kept := {}
	for id: String in _views if walk else {}:
		var v: Node2D = _views[id]
		if is_instance_valid(v) and not v.is_walking() and shown.get(id, "") != "" and v.place_id == shown[id]:
			kept[id] = _cell_of(v)
	var cells := NpcPlacement.place(zone, alive, shown, kept, [player_cell()] if walk else [])
	for p: Dictionary in alive:
		var npc_id: String = p["id"]
		if _taxi.get("who", "") == npc_id and _taxi["riding"]:
			continue
		var got_out: bool = _taxi.get("who", "") == npc_id and _taxi.has("drop")
		var view: Node2D = _views.get(npc_id)
		if view != null and not is_instance_valid(view):
			_views.erase(npc_id)
			view = null
		var target: Variant = cells.get(npc_id)
		if view == null:
			var from: String = _was.get(npc_id, "")
			# From one door to another, home to work: seen only on the way.
			var passing: bool = walk and target == null and indoors.has(npc_id) and (got_out or from != where[npc_id] and _anchors.has(from)) and _anchors.has(where[npc_id])
			if target == null and not passing:
				continue
			view = _new_view(p)
			# Who was inside comes out of that door.
			var door: Variant = _way_in_out(from if zone.kind == "exterior" and _anchors.has(from) else where[npc_id])
			if got_out:  # of the taxi (D-140)
				door = _taxi["drop"]
				_taxi.erase("drop")
			if passing:
				view.position = cell_center(door)
				view.walk(_points(door, _anchors[where[npc_id]]), true)
			elif walk and door != null:
				view.position = cell_center(door)
				view.walk(_points(door, target), false)
			else:
				view.position = cell_center(target)
		elif view.place_id == where[npc_id] and not view.is_walking():
			continue
		elif target != null:
			view.walk(_points(_cell_of(view), target), false)
		else:
			# Going inside: walk to that door. Otherwise out of sight by the
			# door of the place left behind.
			var exit: Variant = _way_in_out(where[npc_id] if indoors.has(npc_id) else view.place_id)
			var route: Array[Vector2] = []
			if exit != null:
				route = _points(_cell_of(view), exit)
			view.walk(route, true)
		view.seated = ZoneData.SEAT_WAYS.find(zone.seats[target]) if target != null and zone.seats.has(target) else -1
		view.queue_redraw()
		view.place_id = where[npc_id]
	_was = where
	for p: Dictionary in alive:
		var v: Node2D = _views.get(p["id"])
		if v != null and is_instance_valid(v):
			v.drunk = _villager_drunk(p, str(where.get(p["id"], "")), minute)
			var party: bool = p["id"] in town_event.get("crowd", []) and TownEvents.is_on(town_event, clock.day(), clock.minute_of_day()) and "party" in _town.event(town_event["id"])["actions"]
			var does: String = ["dance", "dance", "clap", "cheer", "", ""][absi(hash([p["id"], clock.quarter()])) % 6] if party and v.seated < 0 and not v.drunk else ""
			if v.act != does:
				v.do(does)


func holiday() -> bool:
	return Calendar.is_holiday(clock.day())


## The routine for `day`: holidays change who works (D-050).
func routine_where(p: Dictionary, minute: int, day: int) -> String:
	var hj: Array = _calendar.data.get("holiday_jobs", [])
	return Routine.where(p, minute, _workplaces, Calendar.is_holiday(day), hj)


## The player lies down (D-050). Too early: a message. Otherwise the night
## is skipped as soon as every player is in bed.
## In the first home, when the player lives elsewhere, the bed also takes them
## back to live there (D-182); `asked`: they have already chosen to sleep.
func go_to_bed(asked: bool = false) -> void:
	var m := clock.minute_of_day()
	_message_cell = player_cell()
	if not asked and residence["here"] != residence["home"]:
		_ask("bed", "La tua prima casa", "Ora abiti in %s." % _unit_name(residence["home"]), [{"id": "sleep", "label": "Dormi qui"},
			{"id": "cancel", "label": "Annulla il ritorno in questa casa"} if residence["next"] == Housing.FIRST else {"id": "back", "label": "Torna ad abitare qui\nDal prossimo risveglio"}])
		return
	if not _calendar.can_sleep(m):
		_hud.show_message("Il tuo letto", "È presto per dormire: a letto si va dalle %d:00." % (int(_calendar.data["sleep_from"]) / 60))
		return
	asleep[PLAYER_ID] = true
	if Calendar.all_asleep(asleep):
		_sleep_until_morning(false)


## Bedtime reminder at 23 and collapse at 3 (D-050).
func _night_tick() -> void:
	if _calendar.data.is_empty() or _transitioning or people_by_id.is_empty():
		return
	var m := clock.minute_of_day()
	if jail_until == 0 and m >= int(_calendar.data["bedtime"]) and _bed_told_day != clock.day():
		_bed_told_day = clock.day()
		_message_cell = player_cell()
		_hud.show_message("Sono le 23", "È ora di andare a letto: il tuo letto è a casa. Puoi anche restare sveglio, ma alle 3 crolli dal sonno.")
	elif _calendar.collapses(m):
		_sleep_until_morning(true)


## Fast-forwards to 7:00: villagers live the night quarter by quarter
## (needs, encounters), the player wakes at home, the game saves.
func _sleep_until_morning(collapsed: bool, why_text: String = "") -> void:
	var ended_holiday := holiday()
	var lived: String = residence["home"]
	var first_bed: bool = not collapsed and jail_until == 0 and current_zone.id == HOME_ZONE and residence["here"] == ""
	_transitioning = true
	_player.input_enabled = false
	_player.velocity = Vector2.ZERO
	_hud.hide_message()
	await _hud.fade(1.0, FADE_SECONDS)
	fast_forward(_calendar.next_wake(clock.total_minutes))
	asleep.clear()
	_span_passed = Calendar.advance(clock.day(), Config.get_int("time.days_per_played_day", 7))
	_relations_grow()
	# Before the week: the new home is nobody else's from this moment.
	var moved := _move_home()
	var moved_in := _cohabit_wake()
	moved = (moved + " " + moved_in + " " + _wedding_wake()).strip_edges()
	var home_now: String = residence["home"]
	var life := live_week()
	moved = _morning_moves(moved, moved_in, residence["home"] != home_now)
	moved = (moved + " " + _divorce_wake()).strip_edges()
	var dream_news := _goals_week()
	_plan_event()
	_end_fight()
	_offended.clear()
	fight["hp"] = int(_combat.data["health"])
	fight["out"] = {}
	var crate_news := _smuggle_morning()
	dream_news.append_array(_groups_week())
	dream_news.append_array(_bonds_week())
	var vintage := _weather.harvest_news(int(population.get("seed", 0)), Calendar.date_of(clock.day()), _span_passed)
	if vintage != "":
		dream_news.append(vintage)
	dream_news.append_array(_politics_week())
	var hung := false
	if not _subst.data.is_empty():
		var m: Dictionary = _subst.morning(use_state, clock.total_minutes)
		use_state = m["state"]
		hung = m["hangover"]
	_last_use_minutes = clock.total_minutes
	_use_told.clear()
	var payslip := _payday(ended_holiday)
	var was_held := jail_until > 0
	if was_held and jail_until <= clock.total_minutes:
		jail_until = 0
	if escaped > 0 and absi(hash([int(population.get("seed", 0)), clock.day(), "latitante"])) % 100 < int(_legal.data["escape"]["dawn_pct"]):
		arrest_hours = maxi(arrest_hours, escaped)
	_relations_mark()
	var taken := arrest_hours > 0
	var bail_news := _bail_back(not taken)
	if taken:
		_serve()
	if jail_until > 0:
		_to_cell()
	else:
		residence["here"] = "" if first_bed and residence["home"] == lived else residence["home"]
		enter_zone(HOME_ZONE, "bed")
	save_world()
	Log.info("World", "risveglio: %s" % Calendar.label(clock.day(), clock.minute_of_day()))
	await _hud.fade(0.0, FADE_SECONDS)
	_message_cell = player_cell()
	var title := "Ti svegli in cella" if jail_until > 0 else ("Buongiorno" if not collapsed else "Ti svegli a casa")
	var why := "" if not collapsed else "Alle 3 sei crollato dal sonno e qualcuno ti ha riaccompagnato a casa. "
	if why_text != "":
		why = why_text + " "
	elif was_held:
		why = "Hai dormito in cella. " if jail_until > 0 else "Nella notte la polizia locale ti ha rilasciato e ti ha riportato a casa. "
	if taken and not was_held:
		why += "All'alba i carabinieri ti hanno portato via per la denuncia. "
	if jail_until > 0:
		why += "Esci %s. " % _jail_end()
	elif residence["here"] != residence["home"]:
		why += "Hai dormito nella tua prima casa. "
	if moved != "":
		why += moved + " "
	why += bail_news
	if hung:
		why += str(_subst.data["texts"]["hangover"]) + " "
	if crate_news != "":
		why += crate_news + " "
	if payslip != "":
		why += payslip + " "
	var ps: Dictionary = _quirks.data.get("player_sick", {})
	var chill := _weather.chill(int(population.get("seed", 0)), Calendar.date_of(clock.day()) - 1, _shop.item(worn.get("top", "")).get("warm", false))
	if not ps.is_empty() and absi(hash([int(population.get("seed", 0)), clock.day(), "giocatore malato"])) % 1000 < int(10.0 * float(ps["pct"]) * _my_strain()) + 10 * chill:
		var ill := _illness(absi(hash([int(population.get("seed", 0)), clock.day(), "quale malattia"])), _my_strain() > 1.0)
		sick_until = clock.total_minutes + 1440 * int(ill["days"])
		sick_slow = float(ill["slow"])
		why += "%s Puoi chiamare il medico dal telefono o andare al poliambulatorio. " % ill["label"]
	var told: PackedStringArray = life["news"]
	told.append_array(dream_news)
	var news := "" if told.is_empty() else "
" + "
".join(life["news"])
	# No wait from here to the epilogue: a dream is saved as come true only
	# when the player is about to see it.
	var come_true := _dream_come_true()
	if come_true != "":
		_diary_note(come_true)
	var dream_line := "" if dream_state["id"] == "" else _dreams.morning(dream_state["id"], _dream_facts())
	_diary_note(why)
	for line in told:
		_diary_note(line)
	_diary_week()
	save_world()
	var morning := "%sÈ passata una settimana: oggi è un giorno %s. Partita salvata.%s%s" % [why, Calendar.day_kind(clock.day()), ("" if town_event.is_empty() else "\n" + _town.notice(town_event)) + ("" if dream_line == "" else "\n" + dream_line), news]
	_player.input_enabled = true
	_transitioning = false
	_morning_late = {}
	if come_true == "":
		_hud.show_message(title, morning)
		return
	# The panel would cover the pay and the news: they come after it.
	_morning_late = {"title": title, "text": morning}
	_show_epilogue()


# --- alcohol, tobacco and drugs (D-054) ------------------------------------------------

func _texts() -> Dictionary:
	return _subst.data["texts"]


func _kg(p: Dictionary) -> float:
	if p.has("appearance") and _gen != null and _gen.appearance != null:
		return _gen.appearance.weight_kg(p["appearance"], float(p.get("age", 30)))
	return 70.0


## Is someone with `job` standing in the zone the player is in?
func _someone_here(job: String) -> bool:
	for id: String in _views:
		var v: Node2D = _views[id]
		if is_instance_valid(v) and not v.is_walking() and str(people_by_id.get(id, {}).get("job", "")) == job:
			return true
	return false


func _villager_drunk(p: Dictionary, place: String, minute: int) -> bool:
	if _subst.data.is_empty() or place != "bld_bar_campanile":
		return false
	var h := _subst.habits_of(p, int(population.get("seed", 0)))
	return _subst.villager_bac(p, h, minute, true, _kg(p)) >= 0.8


func _ask(mode: String, title: String, text: String, options: Array, close_label: String = "Chiudi") -> void:
	_choice_mode = mode
	_hud.hide_message()
	_player.input_enabled = false
	_player.velocity = Vector2.ZERO
	_hud.choice_panel.show_choices(title, text, options, close_label)


## The bar counter: drinks by the glass, tobacco by the pack. Someone must
## be serving; no alcohol or tobacco to minors (the player is always adult).
func open_bar() -> void:
	_message_cell = player_cell()
	if not _someone_here("barista"):
		_hud.show_message(_texts()["order_title"], _texts()["no_staff"])
		return
	if not _subst.allowed(player if not player.is_empty() else {"age": 18}):
		_hud.show_message(_texts()["order_title"], _texts()["minor"])
		return
	_ask("bar", _texts()["order_title"], _texts()["order_text"], _priced(_subst.menu("bld_bar_campanile")))


func _priced(options: Array) -> Array:
	if _purse.data.is_empty():
		return options
	var out: Array = []
	for o: Dictionary in options:
		out.append({"id": o["id"], "label": "%s — %s" % [o["label"], Purse.money(_purse.price(o["id"]))]})
	return out


## The player pays `to`; false (and a message) when the money is not there.
func _charge(to: String, cents: int, reason: String, debt: bool = false) -> bool:
	if economy.is_empty() or cents <= 0:
		return true
	var res := _purse.pay(economy, Purse.PLAYER, to, cents, reason, clock.day(), clock.minute_of_day(), debt)
	if not res["ok"]:
		_message_cell = player_cell()
		_hud.show_message("Portafoglio", "Non hai abbastanza soldi: servono %s, hai %s." % [Purse.money(cents),
			Purse.money(Purse.balance(economy, Purse.PLAYER))])
		return false
	economy = res["state"]
	_vat(to, cents)
	Log.info("World", "pagamento: %s a %s per %s" % [Purse.money(cents), to, reason])
	return true


## The phone (D-073): contacts whose number the player knows, and the log.
func open_phone() -> void:
	if _transitioning or _hud.dialogue_panel.visible or _phone.data.is_empty():
		return
	if jail_until > 0:
		_message_cell = player_cell()
		_hud.show_message("Telefono", "Il telefono è in custodia alla polizia locale. Lo riavrai all'uscita.")
		return
	var contacts: Array = []
	var doc := _town_doctor()
	if _my_van() != "":
		contacts.append({"id": "van", "label": "Furgone della ditta"})
	if _estate()["cars"].has(PLAYER_ID):
		contacts.append({"id": "car", "label": "La tua auto"})
	if not _taxi_driver().is_empty():
		contacts.append({"id": "taxi", "label": "Chiama un taxi"})
	if player_sick() and not doc.is_empty():
		contacts.append({"id": "doctor:" + str(doc["id"]), "label": "Chiama il medico: %s %s" % [doc["first_name"], doc["surname"]]})
	for id: String in knowledge:
		if knows(id, "phone") and people_by_id.has(id) and (Lifecycle.is_alive(people_by_id[id]) or people_by_id[id].get("moved_away", false)):
			contacts.append({"id": id, "label": "Chiama " + NpcCard.title_of(people_by_id[id], true)})
	contacts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["label"] < b["label"])
	var lines := PackedStringArray()
	for i in range(phone_log.size() - 1, maxi(phone_log.size() - 6, 0) - 1, -1):
		var e: Dictionary = phone_log[i]
		var who: Dictionary = people_by_id.get(e["npc"], {})
		lines.append("Giorno %d, %02d:%02d — %s%s" % [int(e["day"]), int(e["minute"]) / 60, int(e["minute"]) % 60,
			NpcCard.title_of(who, true) if not who.is_empty() else "?", "" if e["answered"] else " (non ha risposto)"])
	var text := _phone.text("no_contacts") if contacts.is_empty() else ("
".join(lines) if not lines.is_empty() else _phone.text("log_empty"))
	var kids := PackedStringArray()
	for p: Dictionary in population["people"]:
		if (p.get("parents", []) as Array).has(PLAYER_ID) and Lifecycle.is_alive(p):
			kids.append("%s %s, %d anni, a %s%s" % [p["first_name"], p["surname"], int(p["age"]), home_title(p), " (non sa che sei suo padre)" if p.get("secret_father", "") == PLAYER_ID else ""])
	if not kids.is_empty():
		text += "

I tuoi figli:
" + "
".join(kids)  # D-103
	if smuggle["stage"] == "offer":
		contacts.push_front({"id": "smuggling", "label": "Leggi il messaggio del numero sconosciuto"})
	if not _blackmail.data.is_empty() and not _counter_demand().is_empty():
		contacts.push_front({"id": "counter", "label": "Leggi il messaggio di %s" % people_by_id.get(str(_counter_demand()["npc"]), {}).get("first_name", "?"), "icon": "letter"})
	contacts.append({"id": "orders", "label": "Compra: ordina qualcosa", "icon": "parcel"})  # D-171
	contacts.append({"id": "study", "label": "Università telematica"})  # D-162
	contacts.append({"id": "skills", "label": "Competenze: impara qualcosa", "icon": "open_book"})  # D-169
	_ask("phone", _phone.text("title"), text, contacts)


## D-106: a taxi driver who can come now.
func _taxi_driver() -> Dictionary:
	var t: Dictionary = _trade.data.get("taxi", {})
	if t.is_empty():
		return {}
	for p: Dictionary in living():
		if p.get("job", "") == str(t["job"]) and clock.minute_of_day() >= int(t["from"]) and clock.minute_of_day() < int(t["to"]) and quirk_today(p) != "sick" 				and not Custody.is_held(custody, p["id"], clock.day(), clock.minute_of_day()):
			return p
	return {}


## Fare to `stop` from where the player is.
func taxi_fare(stop: String) -> int:
	var town: ZoneData = data.zones.get("ext_borghetto")
	var from := _ride_from(town)
	var to := _stop_cell(stop, from)
	var tiles := Vector2(to - from).length()
	return _trade.taxi_fare(tiles, _market.cpi(market))


## D-140: one of the people now on the move takes the taxi. The fare is paid
## wherever the player is; the ride is seen only outdoors.
func _taxi_for_town(people: Array, where: Dictionary) -> void:
	if _was.is_empty() or economy.is_empty() or not _taxi.is_empty() or clock.total_minutes < _taxi_until:
		return
	var drv := _taxi_driver()
	if drv.is_empty():
		return
	var town: ZoneData = data.zones["ext_borghetto"]
	var doors := NpcPlacement.home_anchors(town)
	var wet := sky(clock.minute_of_day()) != Weather.CLEAR
	var cpi := _market.cpi(market)
	for p: Dictionary in people:
		var id: String = p["id"]
		var from := str(_was.get(id, ""))
		var to := str(where[id])
		if from == to or not doors.has(from) or not doors.has(to) or _foes.has(id):
			continue
		var tiles := Vector2(doors[to] - doors[from]).length()
		if not _trade.takes_taxi(p, tiles, wet, cpi, absi(hash([int(population.get("seed", 0)), id, clock.quarter(), "taxi"])) % 100):
			continue
		var fare := _trade.taxi_fare(tiles, cpi)
		var payer: String = Business.OUTSIDE if p.get("tourist", false) else str(p["household"])
		if payer != Business.OUTSIDE and Purse.balance(economy, payer) < fare * int(_trade.data["taxi"]["riders"]["keep"]):
			continue
		if payer != str(drv["household"]):
			var r := _purse.pay(economy, payer, str(drv["household"]), fare, "corsa in taxi", clock.day(), clock.minute_of_day())
			if not r["ok"]:
				continue
			economy = r["state"]
		_taxi_until = clock.total_minutes + float(_trade.data["taxi"]["riders"]["busy"])
		Log.info("World", "taxi: %s da %s a %s, %s" % [id, from, to, Purse.money(fare)])
		if current_zone == town:
			_show_taxi(p, doors[from], doors[to])
		return


## The passenger walks to the car, rides, gets out and walks on.
func _show_taxi(p: Dictionary, from: Vector2i, to: Vector2i) -> void:
	var parked: Node2D = _zone_view.get_node_or_null("ParkedTaxi")
	if parked == null:
		return
	var id: String = p["id"]
	var v: Node2D = _views.get(id)
	var start := _cell_of(v) if v != null and is_instance_valid(v) else from
	var pickup := TaxiView.stop_near(current_zone, start)
	var drop := TaxiView.stop_near(current_zone, to)
	var car := TaxiView.new()
	if not car.setup(current_zone, _tile_size, TaxiView.stop_near(current_zone, Vector2i((parked.position / _tile_size).floor())), pickup, drop):
		car.free()
		return
	parked.visible = false
	_zone_view.add_child(car)
	_taxi = {"who": id, "drop": drop, "riding": true}
	if v == null or not is_instance_valid(v):
		v = _new_view(p)
		v.position = cell_center(from)
	v.seated = -1
	v.place_id = ""
	v.walk(_points(start, pickup), true)
	car.at_drop.connect(func() -> void:
		_taxi["riding"] = false
		_spawn_npcs(current_zone, true))
	car.back.connect(func() -> void:
		parked.visible = true
		_taxi = {}
		car.queue_free())
	var ride := _taxi
	car.at_pickup.connect(func() -> void: ride["waiting"] = true)
	ride["car"] = car


## The car leaves when the passenger is on board.
func _taxi_tick() -> void:
	if _taxi.get("waiting", false) and not _views.has(_taxi["who"]):
		_taxi["waiting"] = false
		_taxi["car"].ready_to_go = true


func _new_view(p: Dictionary) -> Node2D:
	var view := NpcView.new()
	view.setup(p, _gen.appearance)
	view.vanished.connect(func(id: String) -> void: _views.erase(id))
	_zone_view.add_child(view)
	_views[p["id"]] = view
	return view


func _taxi_menu() -> void:
	var opts: Array = []
	for stop: String in _trade.data["taxi"]["stops"]:
		opts.append({"id": stop, "label": "%s — %s" % [_trade.data["taxi"]["stops"][stop], Purse.money(taxi_fare(stop))]})
	var wait := _taxi_wait()
	_ask("taxi", "Taxi", "Dove ti porto?" if wait == 0 else "Sto finendo una corsa: tra %d minuti sono da te. Dove ti porto?" % wait, opts)


## Minutes before the taxi is free again (D-147).
func _taxi_wait() -> int:
	return maxi(0, ceili(_taxi_until - clock.total_minutes))


func _taxi_ride(stop: String) -> void:
	var drv := _taxi_driver()
	if drv.is_empty():
		return
	if not _charge(str(drv.get("household", Business.OUTSIDE)), taxi_fare(stop), "corsa in taxi"):
		return
	var wait := _taxi_wait()
	_ride_to(stop)
	clock.total_minutes += wait + 10
	_taxi_until = clock.total_minutes
	_message_cell = player_cell()
	_hud.show_message("Taxi", "%s ti lascia davanti a: %s." % [NpcCard.title_of(drv, true), _trade.data["taxi"]["stops"][stop]])


## How hard the player's job is on the body (D-167).
func _my_strain() -> float:
	var job := str(work_state.get("job", ""))
	return _quirks.strain(job.trim_prefix("vac:"), int(player.get("age", 30)), str(_work.offers.get(job, {}).get("class", "")))


## D-107: an illness drawn by weight; a hard job breaks the back more often.
func _illness(roll: int, hard := false) -> Dictionary:
	var list: Array = _quirks.data["player_sick"]["illnesses"].duplicate(true)
	for i: Dictionary in list:
		if hard and i["id"] == "back":
			i["weight"] = int(i["weight"]) * int(_quirks.data["strain"]["back"])
	var total := 0
	for i: Dictionary in list:
		total += int(i["weight"])
	var r := roll % maxi(total, 1)
	for i: Dictionary in list:
		r -= int(i["weight"])
		if r < 0:
			return i
	return list[0]


## D-105.
func player_sick() -> bool:
	return clock.total_minutes < sick_until


## The town doctor who can come: alive, not sick today, not in the cells.
func _town_doctor() -> Dictionary:
	var job := str(_quirks.data.get("house_calls", {}).get("doctor_job", "doctor"))
	for p: Dictionary in living():
		if p.get("job", "") == job and quirk_today(p) != "sick" 				and not Custody.is_held(custody, p["id"], clock.day(), clock.minute_of_day()):
			return p
	return {}


## The doctor comes home and cures the player.
func _doctor_home(id: String) -> void:
	var doc: Dictionary = people_by_id.get(id, {})
	if doc.is_empty():
		return
	var lent := _care_pay(Purse.PLAYER, "doctor", _care_price("visit", true), "visita a domicilio")
	sick_until = 0
	var rel: Dictionary = relations.get(id, PlayerRelations.empty())
	rel["familiarity"] = clampi(int(rel["familiarity"]) + int(_quirks.data["player_sick"]["familiarity"]), 0, 100)
	relations[id] = rel
	_message_cell = player_cell()
	_hud.show_message("Il medico", "%s passa da casa, ti visita e ti lascia le medicine. Ti senti già meglio. Costo: %s.%s" % [NpcCard.title_of(doc, true), Purse.money(_care_price("visit", true)), _lent_text(lent)])
	Log.info("World", "visita a domicilio al giocatore da %s" % id)


## The player calls `id`: they may answer, then the dialogue opens at a distance.
func _call(id: String) -> void:
	var p: Dictionary = people_by_id.get(id, {})
	if p.is_empty():
		return
	var minute := clock.minute_of_day()
	var place := npc_where(p, minute)
	var where := "cells" if place == Custody.CELLS else ("work" if place != "" and place == str(_workplaces.get(p["job"], "")) else "")
	var rel: Dictionary = relations.get(id, {})
	var answered := Phone.roll(int(population.get("seed", 0)), id, clock.day(), minute) <= _phone.answer_chance(rel, minute, where)
	phone_log = _phone.logged(phone_log, id, clock.day(), minute, answered)
	var name := NpcCard.title_of(p, true)
	Log.info("World", "telefonata a %s: %s" % [id, "risponde" if answered else "nessuna risposta"])
	if not answered:
		_message_cell = player_cell()
		_hud.show_message(_phone.text("title"), _phone.text("no_answer").format({"name": name}))
		return
	open_dialogue(id)
	_on_call = id
	_hud.dialogue_panel.set_title(_phone.text("call_title").format({"name": name}))


func _asks_number(text: String) -> bool:
	var low := text.to_lower()
	for k: String in _phone.data["topic"]["keywords"]:
		if low.contains(k):
			return true
	return false


## The player asks `p` for their number (D-073).
func _number_asked(npc_id: String, p: Dictionary) -> void:
	var seed := int(population.get("seed", 0))
	var key := "give_already"
	if not knows(npc_id, "phone"):
		key = "give_ok" if _phone.gives_number(relations.get(npc_id, {})) else "give_no"
	if key == "give_ok":
		var facts: Array = knowledge.get(npc_id, [])
		facts.append("phone")
		knowledge[npc_id] = facts
	_hud.dialogue_panel.add_line(NpcCard.title_of(p, knows(npc_id, "name")), _phone.text(key, seed + clock.day(), npc_id), false)


## The labour market's weekly step (D-076): wages move with jobs, workers
## and the cost of living, before the town is paid.
func _labour_week() -> void:
	if _labour.data.is_empty() or _vmoney.data.is_empty():
		return
	var by_class: Dictionary = _vmoney.data["wage_by_class"]
	var by_job: Dictionary = _vmoney.data["wage_by_job"]
	var offers := {}
	var mine := {}
	if not _work.data.is_empty():
		for o: Dictionary in _work.data["offers"]:
			offers[str(o.get("class", ""))] = int(offers.get(str(o.get("class", "")), 0)) + 1
		if work_state.get("job", "") != "":
			mine[str(_work.offers[work_state["job"]].get("class", ""))] = 1
	var jobs := {}
	for j: Dictionary in _gen.jobs_cat["jobs"]:
		jobs[j["id"]] = j
	var c := _labour.curves(living(), jobs, by_job, _market.cpi(market) if not _market.data.is_empty() else 1.0, offers, mine)
	wages = _labour.week(wages, Labour.anchors(by_class, by_job), c, int(population.get("seed", 0)), clock.day())
	_vmoney.wages = wages
	Log.info("World", "lavoro: impiegati %s, operai %s" % [Purse.money(int(wages.get("office", 0))), Purse.money(int(wages.get("heavy", 0)))])


## Vacant jobs of the town that the player can take (D-079): open jobs
## only (not closed professions), right age and gender.
func _vacancy_offers() -> Array:
	var out: Array = []
	if _vmoney.data.is_empty():
		return out
	for j: Dictionary in _gen.jobs_cat["jobs"]:
		if int(vacancies.get(j["id"], 0)) <= 0 or j.get("home", false) or (_vmoney.data["wage_by_job"].has(j["id"]) and not j.get("degree", j["id"]) in _estate()["study"].get("done", [])):
			continue
		var age := int(player.get("age", 18))
		if age < int(j.get("age_min", 18)) or age > int(j.get("age_max", 99)):
			continue
		if j.has("gender") and str(player.get("gender", "")) != str(j["gender"]):
			continue
		var o := _vacancy_offer(j["id"])
		if not o.is_empty():
			out.append(o)
	return out


## The offer for a town job, registered with PlayerWork: hours of its
## building, the class wage at the market, paid by its payer.
func _vacancy_offer(job_id: String) -> Dictionary:
	var j: Dictionary = {}
	for x: Dictionary in _gen.jobs_cat["jobs"]:
		if x["id"] == job_id:
			j = x
	if j.is_empty():
		return {}
	var depot := str(_wear.data["van"]["depot"].get(job_id, ""))
	var place := depot if depot != "" else str(j.get("workplace", ""))
	var b := data.buildings.get_building(place)
	if b.is_empty() or not b.has("hours"):
		return {}
	var c := str(j.get("physical_class", ""))
	var o := {"id": "vac:" + job_id, "label": str(j.get("name", job_id)), "workplace": place, "hours": b["hours"],
		"holiday": b.has("holiday_hours"), "class": c, "weekly_net": int(_vmoney.data["wage_by_job"].get(job_id, _vmoney.data["wage_by_class"].get(c, 30000))),
		"payer": _firm(job_id) if depot != "" else _vmoney.payer_for(j), "town_job": job_id}
	_work.offers[o["id"]] = o
	return o


# --- businesses at home (D-132) ---------------------------------------------------------

## The business a villager of `household` runs at home, {} if none.
func _home_business(household: String) -> Dictionary:
	for r: Dictionary in businesses:
		if Business.is_home(Registry.place(r)) and str(people_by_id.get(r["owner"], {}).get("household", "")) == household:
			return r
	return {}


## Dwellings nobody lives in and no business uses; never the player's home,
## nor the one they are about to move to (D-182), nor one a villager still owns
## after moving in with someone (D-185).
func _free_homes(live: Dictionary) -> Array:
	var lodged: Array = (population["households"] as Array).filter(func(h: Dictionary) -> bool:  # a guest's home is not free until it moves
		return live.has(h["id"]) and str(h.get("guest_of", "")) != "")
	return Housing.free_units(_gen.pop_cat["homes"], _housed(live) + _kept_homes() + lodged).filter(func(k: String) -> bool:
		return k != residence["home"] and k != residence["next"] and not successions.has(k) and Registry.at(enterprise, Business.HOME + k).is_empty())


## Where the player can open one: their house and the empty flats they own.
func _home_places() -> Array:
	var out: Array = []
	if Registry.at(enterprise, Business.HOME + PLAYER_ID).is_empty():
		out.append(Business.HOME + PLAYER_ID)
	for k: String in _free_homes(_live_households()):
		if owned_units.has(k) and not k in lodgings:
			out.append(Business.HOME + k)
	return out


func _premises_label(id: String) -> String:
	if not Business.is_home(id):
		return str(_biz.premises_of(id).get("label", ""))
	var k := id.trim_prefix(Business.HOME)
	if k == PLAYER_ID:
		return "Casa tua"
	return "Il tuo appartamento: %s" % _unit_name(k)


func _home_building(id: String, owner: String) -> String:
	if owner != PLAYER_ID:
		return str(people_by_id[owner]["home"])
	if id == Business.HOME + PLAYER_ID:
		return "bld_casa_giocatore" if residence["home"] == "" else _flat_building(residence["home"])
	return _flat_building(id.trim_prefix(Business.HOME))


# --- the home the player lives in (D-182) ---

func _flat_building(key: String) -> String:
	return key.get_slice("#", 0)


func _building_name(home: String) -> String:
	if home.begins_with("house_"):
		return "Casa n. %d" % (int(home.trim_prefix("house_")) + 1)
	return str(data.buildings.get_building(home).get("name", home))


func _unit_name(key: String) -> String:
	return "%s, interno %d" % [_building_name(_flat_building(key)), int(key.get_slice("#", 1)) + 1]


## Where a flat is, so that the player can find it.
func _address(key: String) -> String:
	var town: ZoneData = data.zones[WorldData.START_ZONE]
	return "%s, %s" % [_unit_name(key), Housing.area(_door_cell(_flat_building(key)), Vector2i(town.width, town.height))]


## The name on a house's door, and whether the player owns a flat behind it.
func _door_named(it: Dictionary) -> Dictionary:
	var id := str(it.get("id", ""))
	var house := id.begins_with("house_")
	if not house and not id.begins_with("bells_"):
		return it
	var home := id if house else "bld_" + id.trim_prefix("bells_")
	var out := it.duplicate()
	if house:
		out["title"] = _building_name(home)
	for k: String in owned_units:
		if _flat_building(k) == home:
			out["title"] += " (tua)" if house else " (c'è il tuo)"
			break
	return out


## The player's flats for the town map, one place per building, their home first.
func _own_places() -> Array:
	var town: ZoneData = data.zones[WorldData.START_ZONE]
	var units := {}
	for k: String in ([residence["home"]] if residence["home"] != "" else []) + owned_units.keys():
		var b := _flat_building(k)
		var n := str(int(k.get_slice("#", 1)) + 1)
		if not units.has(b):
			units[b] = PackedStringArray()
		if not units[b].has(n):
			units[b].append(n)
	var out: Array = []
	for it: Dictionary in town.interactables:
		for b: String in units:
			if it["id"] == b or it["id"] == "bells_" + b.trim_prefix("bld_"):
				var lives: bool = residence["home"] != "" and b == _flat_building(residence["home"])
				var place := {"cell": it["cell"], "name": "%s: %s, %s %s" % ["Casa tua" if lives else "Tuo", _building_name(b), "interno" if units[b].size() == 1 else "interni", ", ".join(units[b])]}
				if lives:
					out.push_front(place)
				else:
					out.append(place)
	return out


func _renamed() -> Dictionary:
	return {} if residence["home"] == "" else {"bld_casa_giocatore": "La tua prima casa"}


## The town map from anywhere: indoors the player is marked at the door outside.
func _show_town_map() -> void:
	var town: ZoneData = data.zones[WorldData.START_ZONE]
	var cell := player_cell()
	if not visit.is_empty():
		cell = _visit_exit()
	elif current_zone.id == HOME_ZONE:
		cell = _door_cell(_flat_building(residence["here"]))
	elif current_zone != town:
		for d: Dictionary in current_zone.doors:
			if d["to_zone"] == WorldData.START_ZONE:
				cell = town.spawns[d["to_spawn"]]
	_player.input_enabled = false
	_player.velocity = Vector2.ZERO
	_hud.map_panel.show_map(town, data.catalog, data.buildings, cell, true, _own_places(), _renamed())


## Where a ride leaves from: indoors, the first home's door as ever, or the
## door of the flat the player is in.
func _ride_from(town: ZoneData) -> Vector2i:
	if current_zone == town:
		return player_cell()
	return _door_cell(_flat_building(residence["here"]) if current_zone.id == HOME_ZONE else "")


## Where a stop is; the stop "casa_out" is the home the player lives in.
func _stop_cell(stop: String, otherwise: Vector2i = Vector2i.ZERO) -> Vector2i:
	if stop == "casa_out":
		return _door_cell(_flat_building(residence["home"]))
	return (data.zones[WorldData.START_ZONE] as ZoneData).spawns.get(stop, otherwise)


func _ride_to(stop: String) -> void:
	enter_zone(WorldData.START_ZONE, stop)
	if stop == "casa_out" and residence["home"] != "":
		place_player(_stop_cell(stop))
		_update_camera(true)


## Does a family live in the player's flat `key`? Tourists leave by themselves.
func _has_tenants(key: String) -> bool:
	return living().any(func(p: Dictionary) -> bool:
		return not p.get("tourist", false) and "%s#%d" % [p.get("home", ""), int(p.get("unit", -1))] == key)


func _cannot_live(key: String) -> String:
	return Housing.cannot_live(key, owned_units, _has_tenants(key), not Registry.at(enterprise, Business.HOME + key).is_empty())


## What the player can do at the door of `home` with their own flats there.
func _flat_options(home: String) -> Array:
	var out: Array = []
	for k: String in owned_units:
		if _flat_building(k) != home:
			continue
		var what := "enter" if k == residence["home"] else ("cancel" if k == residence["next"] else _cannot_live(k))
		var label: String = {"enter": "Entra in casa (interno %d)", "cancel": "Annulla il trasferimento (interno %d)",
			"shop": "Interno %d: c'è la tua attività\nPer abitarci devi prima chiuderla",
			"wait": "Vieni ad abitare qui appena si libera (interno %d)\nOra ci abita una famiglia in affitto",
			"": "Vieni ad abitare qui (interno %d)\nDal prossimo risveglio"}[what]
		out.append({"id": "flat:%s:%s" % ["move" if what == "" else what, k], "label": label % (int(k.get_slice("#", 1)) + 1)})
	return out


func _flat_choice(what: String, key: String) -> void:
	if what == "enter":
		residence["here"] = key
		_transition(HOME_ZONE, "entrance")
		return
	var text := ""
	match what:
		"move":
			text = "Dal prossimo risveglio abiti qui. Fino ad allora la tua casa resta quella di adesso, e puoi cambiare idea."
		"wait":
			text = "Nessuno viene mandato via: ti trasferisci al primo risveglio dopo che la famiglia se ne sarà andata. Può volerci molto tempo. Puoi cambiare idea quando vuoi."
		"cancel":
			text = "Trasferimento annullato: continui ad abitare dove abiti adesso."
		"shop":
			text = "Qui lavori: per abitarci chiudi prima l'attività, in Municipio."
	if what != "shop":
		_ask_move("" if what == "cancel" else key)
	_hud.show_message(_unit_name(key), text)


## The player asks to move to `next` (Housing.FIRST: back to the first home),
## or changes their mind (""). It happens at a wake-up, never now.
func _ask_move(next: String) -> void:
	residence["next"] = next
	save_world()


## At the wake-up: the move the player asked for, if the flat is free by now.
## Returns what to tell them. Nobody is ever sent away.
func _move_home() -> String:
	var next: String = residence["next"]
	if next == "":
		return ""
	if next == Housing.FIRST:
		if not _with_player().is_empty():
			residence["next"] = ""
			return _courtship.cohabit_text("blocked_first")
		residence = {"home": "", "next": "", "here": ""}
		_firms.check_homes()
		return "Da oggi abiti di nuovo nella tua prima casa."
	match _cannot_live(next):
		"":
			residence = {"home": next, "next": "", "here": ""}
			_firms.check_homes()
			var fam := _with_player()
			if not fam.is_empty():
				_rehouse(fam, next)
			return "Da oggi abiti in un appartamento tuo: %s.%s" % [_address(next), "" if fam.is_empty() else " " + _courtship.cohabit_text("follows")]
		"lost":
			residence["next"] = ""
			return "L'appartamento in cui volevi andare ad abitare non è più tuo: il trasferimento è annullato."
	return ""


## The flat `key` is no longer the player's. Returns what changes for them.
func _lose_flat(key: String) -> String:
	owned_units.erase(key)
	if residence["next"] == key:
		residence["next"] = ""
		return " Il trasferimento che avevi chiesto è annullato."
	if residence["home"] != key:
		return ""
	residence["home"] = ""
	residence["here"] = ""
	if residence["next"] == Housing.FIRST:
		residence["next"] = ""
	_firms.check_homes()
	var fam := _with_player()
	var mates: Array = [] if fam.is_empty() else (fam["members"] as Array).filter(func(m: String) -> bool:
		return people_by_id.has(m) and Lifecycle.is_alive(people_by_id[m]) and ["living", "married"].has(Courtship.stage(relations.get(m, {}))))
	var gone := "" if fam.is_empty() else _family_out(fam, true)
	for m: String in mates:  # PA: losing the flat ends living together, not the bond
		if Courtship.stage(relations[m]) == "living":
			relations[m]["romance"] = "couple"
		_diary_note(_courtship.cohabit_text("lost_home").format({"name": people_by_id[m]["first_name"]}))
	return " Torni ad abitare nella tua prima casa." + ("" if gone == "" else " " + gone)


## The player's flats in the order they go: the one they live in is the last.
func _flats_to_lose() -> Array:
	var out := owned_units.keys()
	for k: String in [residence["next"], residence["home"]]:
		if k in out:
			out.erase(k)
			out.append(k)
	return out


## The flat the bank would buy: one without a mortgage, if there is.
func _flat_to_sell() -> String:
	var all := _flats_to_lose()
	for k: String in all:
		if not mortgages.has(k):
			return k
	return all[0]


## A flat has just become the player's: where it is, and what happens now.
func _bought(key: String, more: String = "") -> void:
	_diary_note("Hai comprato un appartamento: %s." % _address(key))
	var now := "Ora ci abita una famiglia in affitto: l'affitto è tuo." if _has_tenants(key) else "Finché non chiedi di andarci ad abitare può essere affittato, e l'affitto è tuo."
	_ask("home_map", "L'appartamento è tuo", "%s.\n%s Per andarci ad abitare, scegli alla sua porta.%s" % [_address(key), now, "" if more == "" else "\n" + more],
		[{"id": "map", "label": "Mostra sulla mappa"}])


func _owns_home(p: Dictionary) -> bool:
	for h: Dictionary in population["households"]:
		if h["id"] == p.get("household", ""):
			return str(h.get("guest_of", "")) == "" and not _pays_rent(h) and str(h["home"]) != "bld_chiesa"
	return false


## The player's business in the home they live in, {} if none.
func _home_shop() -> Dictionary:
	for r: Dictionary in businesses:
		if Registry.place(r) == Business.HOME + PLAYER_ID and r["owner"] == PLAYER_ID:
			return r
	return {}


## The player's own business in a flat of `building`, {} if none.
func _my_shop_at(building: String) -> Dictionary:
	for r: Dictionary in businesses:
		if Business.is_home(Registry.place(r)) and Registry.place(r) != Business.HOME + PLAYER_ID and r["owner"] == PLAYER_ID and Registry.building(r) == building:
			return r
	return {}


## The player works some hours in their home business: customers come.
func _work_at_home(id: String) -> void:
	var r := _business(id)
	var m := clock.minute_of_day()
	var mins := int(_biz.data["home_minutes"])
	_message_cell = player_cell()
	if r.is_empty():
		return
	var label: String = _firms.kind(r)["label"]
	if r.get("worked", false):
		_hud.show_message(label, "Per oggi hai già lavorato. L'incasso arriva in cassa al risveglio.")
	elif holiday() or m < int(_biz.data["home_from"]) or m + mins > int(_biz.data["home_to"]):
		_hud.show_message(label, "I clienti vengono nei giorni feriali, dalle 9 alle 19. Servono %d ore." % (mins / 60))
	else:
		fast_forward(clock.total_minutes + mins)
		r["worked"] = true
		_firms.apply()
		save_world()
		_hud.show_message(label, "Hai lavorato %d ore. L'incasso arriva in cassa al risveglio; l'utile si preleva in Municipio." % (mins / 60))


## What `p` sells at home right now (D-136): the business type, {} if none.
func _service_of(p: Dictionary) -> Dictionary:
	var r := Registry.at(enterprise, Business.HOME + str(p["id"]))
	var m := clock.minute_of_day()
	if r.is_empty() or _on_call != "" or economy.is_empty() or holiday() or m < int(_biz.data["home_from"]) or m >= int(_biz.data["home_to"]) or str(visit.get("home", "")) != Registry.building(r) or r["state"] != "open":
		return {}
	return _firms.kind(r)


func _service_cents(t: Dictionary) -> int:
	return int(float(t["service"]["cents"]) * _market.cpi(market))


func _service_asked(npc_id: String, t: Dictionary) -> void:
	var s: Dictionary = t["service"]
	if t["id"] == "home_cards" and _card_about().is_empty():
		_hud.dialogue_panel.add_line(NpcCard.title_of(people_by_id[npc_id], knows(npc_id, "name")), "Oggi le carte tacciono. Non ti faccio pagare.", false)
		return
	_service_npc = npc_id
	var options: Array = []
	for k: String in s.get("options", {"ok": "Paga"}):
		options.append({"id": k, "label": s.get("options", {"ok": "Paga"})[k]})
	_ask("service", t["label"], "%s: %s." % [s["label"], Purse.money(_service_cents(t))], options)


## Someone whose dream the player does not know yet: adults only.
func _card_about() -> Dictionary:
	var pool := living().filter(func(p: Dictionary) -> bool: return int(p["age"]) >= 18 and not Goals.of(p).is_empty() and not Goals.of(p).get("known", false) and p["id"] != _service_npc)
	return {} if _goals.data.is_empty() or pool.is_empty() else pool[absi(hash([int(population.get("seed", 0)), clock.day(), "carte"])) % pool.size()]


func _service_bought(id: String) -> void:
	var t := _service_of(people_by_id[_service_npc])
	if t.is_empty():
		return
	_hud.dialogue_panel.hide_dialogue()
	if not _charge(str(Registry.at(enterprise, Business.HOME + _service_npc)["account"]), _service_cents(t), "servizio: " + str(t["id"])):
		return
	var s: Dictionary = t["service"]
	var told := str(s["done"])
	match str(t["id"]):
		"home_tailor", "home_hair":
			var choice: Dictionary = player["choice"]
			choice["clothes" if t["id"] == "home_tailor" else "hair"] = id
			player = PlayerProfile.build(choice)
			_dress_player()
		"home_lessons":
			lesson_day = clock.day()
		"home_sweets":
			goods = Shop.add(goods, str(s["good"]), 1)
		"home_cards":
			var who := _card_about()
			Goals.of(who)["known"] = true
			told = told.format({"name": _mayor_name(who["id"]), "dream": _goals.say(who, "label", _foe_name(who))})
	fast_forward(clock.total_minutes + int(s["minutes"]))
	_message_cell = player_cell()
	_hud.show_message(t["label"], told)
	save_world()


func _type_wage(t: Dictionary) -> int:
	return Labour.wage_of(wages, {"id": "", "physical_class": t["class"]}, _vmoney.data["wage_by_class"], _vmoney.data["wage_by_job"])


func open_business_menu() -> void:
	var options: Array = []
	var lines := PackedStringArray()
	for r: Dictionary in businesses:
		if r["owner"] != "player":
			continue
		var t := _firms.kind(r)
		options.append({"id": "m:" + r["id"], "label": "Gestisci: %s (%s)" % [t.get("label", r["type"]), _premises_label(Registry.place(r))]})
		lines.append("%s: in cassa %s" % [t.get("label", ""), Purse.money(Purse.balance(economy, r["account"]))])
	if not _biz.free_premises(businesses).is_empty() or not _home_places().is_empty():
		options.append({"id": "new", "label": "Apri una nuova attività"})
	var text := "Affitto di un locale oggi: %s a settimana." % Purse.money(_biz.rent(businesses))
	if not lines.is_empty():
		text = "\n".join(lines) + "\n" + text
	_ask("biz", "Attività in proprio", text, options)


func _business_choice(mode: String, id: String) -> void:
	_message_cell = player_cell()
	match mode:
		"biz":
			if id == "new":
				var options: Array = []
				for t: Dictionary in _biz.data["types"]:
					if (_home_places() if t.get("home", false) else _biz.free_premises(businesses)).is_empty():
						continue
					var total := _opening_cost(t)
					if t.get("home", false):
						options.append({"id": t["id"], "label": "%s: servono %s\n(in una casa tua, senza affitto: ci lavori tu)" % [t["label"], Purse.money(total)]})
						continue
					options.append({"id": t["id"], "label": "%s — servono %s\n(attrezzatura, primo affitto%s e capitale per %d dipendenti)" % [t["label"], Purse.money(total), ", avvocato" if _legal.at_work(living()) else "", int(t["slots"])]})
				_ask("biz_type", "Che attività?", "Prezzi di oggi: attrezzatura e affitto seguono il mercato.", options)
			elif id.begins_with("m:"):
				_biz_sel = id.substr(2)
				_ask("biz_manage", _firms.kind(_business(_biz_sel)).get("label", ""), "In cassa: %s." % Purse.money(Purse.balance(economy, _business(_biz_sel)["account"])),
					[{"id": "take", "label": "Preleva l'utile"}, {"id": "put", "label": "Versa %s" % Purse.money(int(_biz.data["deposit"]))}, {"id": "close", "label": "Chiudi l'attività"}])
		"biz_type":
			_biz_type = id
			var options: Array = []
			if _biz.type_of(id).get("home", false):
				for h: String in _home_places():
					options.append({"id": h, "label": _premises_label(h)})
			else:
				for p: Dictionary in _biz.free_premises(businesses):
					options.append({"id": p["id"], "label": p["label"]})
			_ask("biz_place", "Dove?", "", options)
		"biz_place":
			_open_business(_biz_type, id)
		"biz_manage":
			_manage_business(_biz_sel, id)


func _business(id: String) -> Dictionary:
	return Registry.firm(enterprise, id)


func _open_business(type_id: String, premises: String) -> void:
	var t := _biz.type_of(type_id)
	if t.is_empty() or (not premises in _home_places() if t.get("home", false) else not _biz.free_premises(businesses).any(func(p: Dictionary) -> bool: return p["id"] == premises)):
		return
	var cost := _opening_cost(t)
	if not economy.is_empty() and Purse.balance(economy, Purse.PLAYER) < cost:
		_hud.show_message("Attività", "Servono %s, hai %s." % [Purse.money(cost), Purse.money(Purse.balance(economy, Purse.PLAYER))])
		return
	if _firms.start(type_id, premises, Purse.PLAYER, PLAYER_ID).is_empty():
		return
	_player_deed("apre_attivita")
	Log.info("World", "attività aperta: %s in %s" % [type_id, premises])
	if t.get("home", false):
		_hud.show_message("Attività", "Hai aperto: %s, %s. I clienti vengono se ci lavori: %s, feriali dalle 9 alle 19." % [t["label"], _premises_label(premises), "usa il tavolo" if premises == Business.HOME + PLAYER_ID else "vai alla porta"])
		return
	_hud.show_message("Attività", "Hai aperto: %s, %s. I dipendenti arrivano con le assunzioni della settimana, se la cassa basta." % [t["label"], _premises_label(premises)])


func _opening_cost(t: Dictionary) -> int:
	var cost := _biz.equipment(t, businesses, clock.day()) + (0 if t.get("home", false) else _biz.rent(businesses)) + _biz.capital(t, _type_wage(t))
	return cost + (_legal.opening_fee(cost) if _legal.at_work(living()) else 0)


# --- the lawyer (D-112) -----------------------------------------------------------------

## Account that gets the lawyer's fees: the one that pays their wage.
func _lawyer_account() -> String:
	return _vmoney.payer_for(_job_def(str(_legal.data["job"])))


func _pay_lawyer(from: String, cents: int, reason: String) -> bool:
	var r := _purse.pay(economy, from, _lawyer_account(), cents, reason, clock.day(), clock.minute_of_day())
	economy = r["state"]
	return r["ok"]


## The lawyer's share of a `fine` just paid by `from`. Returns the fee paid.
func _fine_lawyer(from: String, fine: int) -> int:
	if economy.is_empty() or _vmoney.data.is_empty() or not _legal.at_work(living()):
		return 0
	var fee := _legal.fine_fee(fine, Purse.balance(economy, from))
	return fee if _pay_lawyer(from, fee, "avvocato: multa") else 0


func _fee_text(fee: int) -> String:
	return " L'avvocato che ti segue prende %s." % Purse.money(fee) if fee > 0 else ""


## A villager caught for a crime is fined too, and the lawyer takes a share.
func _fine_villager(p: Dictionary, kind: String) -> void:
	if economy.is_empty() or _legal.data.is_empty():
		return
	var hh := str(p.get("household", ""))
	var fine := mini(int(_legal.data["villager_fines"].get(kind, 0)), Purse.balance(economy, hh))
	if fine <= 0:
		return
	economy = _purse.pay(economy, hh, Business.OUTSIDE, fine, "multa: " + kind, clock.day(), clock.minute_of_day())["state"]
	_bank_fee(hh, _credit.cut("fine", fine), "commissione sulla multa")
	var fee := _fine_lawyer(hh, fine)
	Log.info("World", "multa a %s per %s: %s, avvocato %s" % [p["id"], kind, Purse.money(fine), Purse.money(fee)])


## D-150: an arrested villager who can afford it calls the lawyer.
func _villager_lawyer(p: Dictionary) -> void:
	if economy.is_empty() or _legal.data.is_empty() or not Custody.is_held(custody, p["id"], clock.day(), clock.minute_of_day()):
		return
	var l := _cell_lawyer()
	var hh := str(p.get("household", ""))
	if l.is_empty() or l["id"] == p["id"] or Purse.balance(economy, hh) - _cell_fee() < int(_legal.data["villager_lawyer"]["keep"]) or not _group_pay(hh, _lawyer_account(), _cell_fee(), "avvocato: arresto"):
		return
	var won := _legal.cell_won(absi(hash([int(population.get("seed", 0)), clock.day(), p["id"], "avvocato in cella"])) % 100)
	if won:
		var now := (clock.day() - 1) * 1440 + clock.minute_of_day()
		var c: Dictionary = custody[p["id"]]
		var end := (int(c["until_day"]) - 1) * 1440 + int(c["until_minute"])
		end = ceili(now + (end - now) * float(_legal.data["cell"]["cut"]))
		c["until_day"] = end / 1440 + 1
		c["until_minute"] = end % 1440
	Log.info("World", "avvocato per %s: %s" % [p["id"], "pena dimezzata" if won else "niente da fare"])


## Someone let go for lack of money disputes it: the employer settles if it
## can, the lawyer keeps a share. Returns what the worker is left with.
func _dispute(id: String, account: String, job: Dictionary) -> int:
	if economy.is_empty() or job.is_empty() or job["id"] == _legal.data.get("job", "") or not _legal.at_work(living()):
		return 0
	var employer := _vmoney.payer_for(job)
	if employer == _lawyer_account():
		return 0
	if id != PLAYER_ID and not _legal.disputes(absi(hash([int(population.get("seed", 0)), id, clock.day(), "causa"])) % 100):
		return 0
	var s := _legal.settlement(_vmoney.wage(job))
	var r := _purse.pay(economy, employer, account, int(s["settlement"]), "accordo per licenziamento", clock.day(), 0)
	if not r["ok"]:
		Log.info("World", "causa di lavoro di %s: il datore non ha i soldi per un accordo" % id)
		return 0
	economy = r["state"]
	_pay_lawyer(account, int(s["fee"]), "avvocato: licenziamento")
	Log.info("World", "causa di lavoro di %s: accordo %s, avvocato %s" % [id, Purse.money(int(s["settlement"])), Purse.money(int(s["fee"]))])
	return int(s["settlement"]) - int(s["fee"])


## Lawsuits with the Comune: the player's appeals, then maybe a villager's.
## Returns lines for the morning news.
func _comune_suits(cpi: float) -> PackedStringArray:
	var out := PackedStringArray()
	if economy.is_empty() or _legal.data.is_empty() or _span_passed <= 0 or not _legal.at_work(living()):
		return out  # without a lawyer, appeals wait
	var c: Dictionary = _legal.data["comune"]
	var seed := int(population.get("seed", 0))
	for a: Dictionary in appeals:
		var cents := int(a["cents"])
		if _legal.appeal_won(absi(hash([seed, a["day"], cents, "ricorso"])) % 100):
			var r := _purse.pay(economy, "comune", Purse.PLAYER, cents, "ricorso vinto", clock.day(), 0)
			if r["ok"]:
				economy = r["state"]
				_pay_lawyer(Purse.PLAYER, mini(_legal.won_fee(cents), maxi(Purse.balance(economy, Purse.PLAYER), 0)), "avvocato: ricorso")
				out.append("Hai vinto il ricorso: il Comune ti rende %s, l'avvocato trattiene la sua parte." % Purse.money(cents))
				continue
		var fee := mini(int(c["lost_appeal_fee"]), maxi(Purse.balance(economy, Purse.PLAYER), 0))
		_pay_lawyer(Purse.PLAYER, fee, "avvocato: ricorso")
		out.append("Hai perso il ricorso contro la multa: all'avvocato vanno %s." % Purse.money(fee))
	appeals = []
	var unpaid := []
	for fd: Dictionary in fines_due:  # D-114: a fine under appeal is not paid yet
		if fd["appealed"]:
			if _legal.appeal_won(absi(hash([seed, fd["day"], int(fd["cents"]), "ricorso"])) % 100):
				var part := mini(_legal.won_fee(int(fd["cents"])), maxi(Purse.balance(economy, Purse.PLAYER), 0))
				_pay_lawyer(Purse.PLAYER, part, "avvocato: ricorso")
				out.append("Hai vinto il ricorso: la multa di %s è annullata. All'avvocato vanno %s." % [Purse.money(int(fd["cents"])), Purse.money(part)])
				continue
			var lost := mini(int(c["lost_appeal_fee"]), maxi(Purse.balance(economy, Purse.PLAYER), 0))
			_pay_lawyer(Purse.PLAYER, lost, "avvocato: ricorso")
			fd["appealed"] = false
			fd["due"] = clock.day() + int(_credit.data["fines"]["weeks"])
			out.append("Hai perso il ricorso: all'avvocato vanno %s e la multa di %s va pagata in banca." % [Purse.money(lost), Purse.money(int(fd["cents"]))])
		unpaid.append(fd)
	fines_due = unpaid
	var s := _legal.comune_suit(living(), seed, clock.day())
	if s.is_empty():
		return out
	var p: Dictionary = s["who"]
	var hh := str(p.get("household", ""))
	var won: bool = s["won"]
	if won:
		var due := int(float(s["kind"]["cents"]) * cpi)
		var r := _purse.pay(economy, "comune", hh, due, "causa persa dal Comune", clock.day(), 0)
		won = r["ok"]
		economy = r["state"]
		if won:
			_pay_lawyer(hh, _legal.won_fee(due), "avvocato: causa al Comune")
	if not won:
		_pay_lawyer(hh, mini(int(float(c["lost_fee"]) * cpi), maxi(Purse.balance(economy, hh), 0)), "avvocato: causa al Comune")
	out.append("%s %s ha fatto causa al Comune per %s e ha %s." % [p["first_name"], p["surname"], s["kind"]["label"], "vinto" if won else "perso"])
	Log.info("World", "causa al Comune: " + out[-1])
	return out


## Weekly fees the town pays to its bank and its lawyer.
func _town_fees(cpi: float, f: float) -> void:
	var firms: Array = (economy["accounts"] as Dictionary).keys().filter(func(a: String) -> bool:
		return a.begins_with("bld_") or a in ["cantina", "servizi", "comune"] or _vmoney.firms.has(a))
	var bank: Dictionary = _credit.data.get("bank", {})
	var parts := {}
	for a: String in firms:
		parts[a] = int(float(bank.get("business_fee", 0)) * cpi * f)
	for h: String in _live_households():
		parts[h] = int(float(bank.get("household_fee", 0)) * cpi * f)
	parts[Purse.PLAYER] = int(float(bank.get("household_fee", 0)) * cpi * f)
	var b := Purse.collect(economy, BANK, parts, "canoni dei conti", clock.day())
	economy = b["state"]
	_bank_profit += int(b["total"])
	var l := {"total": 0}
	if _legal.at_work(living()):
		parts = {}
		for a: String in firms:
			parts[a] = int(float(_legal.data["retainer"]) * cpi * f)
		l = Purse.collect(economy, _lawyer_account(), parts, "consulenze dell'avvocato", clock.day())
		economy = l["state"]
	Log.info("World", "canoni alla banca %s, consulenze dell'avvocato %s" % [Purse.money(int(b["total"])), Purse.money(int(l["total"]))])


# --- the bank as a company (D-114) -------------------------------------------------------

## A fee to the bank, up to what `from` has. Returns what was paid.
func _bank_fee(from: String, cents: int, reason: String) -> int:
	var fee := mini(cents, Purse.balance(economy, from))
	if fee <= 0:
		return 0
	economy = _purse.pay(economy, from, BANK, fee, reason, clock.day(), clock.minute_of_day())["state"]
	_bank_profit += fee
	return fee


## Cuts on households' withdrawals and bills. rep: VillagerMoney.week's report.
func _bank_cuts(rep: Dictionary) -> void:
	if not _credit.data.has("bank"):
		return
	var totals := []
	for kind: Array in [["withdrawal", "spent_by", "commissioni sui prelievi"], ["bill", "billed_by", "commissioni sulle bollette"]]:
		var parts := {}
		for hh: String in rep[kind[1]]:
			parts[hh] = _credit.cut(kind[0], int(rep[kind[1]][hh]))
		var r := Purse.collect(economy, BANK, parts, kind[2], clock.day())
		economy = r["state"]
		_bank_profit += int(r["total"])
		totals.append(Purse.money(int(r["total"])))
	Log.info("World", "banca: prelievi %s, bollette %s" % totals)


## Closes the bank's week: the manager gets a share of the profit.
func _bank_close_week() -> void:
	var boss := living().filter(func(p: Dictionary) -> bool: return p.get("job", "") == "bank_manager")
	if not boss.is_empty() and _credit.data.has("bank"):
		var profit := _bank_profit - int(float(_vmoney.wage(_job_def("bank_manager"))) * _span_passed / 7.0)
		var bonus := int(float(maxi(profit, 0)) * float(_credit.data["bank"]["manager_share"]))
		if bonus > 0:
			economy = _purse.pay(economy, BANK, str(boss[0]["household"]), bonus, "premio al direttore", clock.day(), 0)["state"]
		Log.info("World", "banca: utile della settimana %s, premio al direttore %s, %d mutui" % [Purse.money(profit), Purse.money(bonus), mortgages.size()])
	_bank_profit = 0


## A fine for the player: a bill to pay at the bank.
func _player_fine(to: String, cents: int, reason: String) -> void:
	if economy.is_empty() or cents <= 0:
		return
	fines_due.append({"to": to, "cents": cents, "reason": reason, "day": clock.day(), "due": clock.day() + int(_credit.data["fines"]["weeks"]), "appealed": false})
	Log.info("World", "%s: %s da pagare in banca" % [reason, Purse.money(cents)])


## Fines to pay now: {cents, fee, count}. Those under appeal wait.
func _fines_total() -> Dictionary:
	var out := {"cents": 0, "fee": 0, "count": 0}
	for f: Dictionary in fines_due:
		if not f["appealed"]:
			out["cents"] += int(f["cents"])
			out["fee"] += _credit.cut("fine", int(f["cents"]))
			out["count"] += 1
	return out


func _pay_fines() -> void:
	var t := _fines_total()
	var need := int(t["cents"]) + int(t["fee"])
	if Purse.balance(economy, Purse.PLAYER) < need:
		_hud.show_message("Banca", "Non hai abbastanza soldi: servono %s." % Purse.money(need))
		return
	for f: Dictionary in fines_due:
		if not f["appealed"]:
			_charge(str(f["to"]), int(f["cents"]), str(f["reason"]))
	_bank_fee(Purse.PLAYER, int(t["fee"]), "commissione sulle multe")
	fines_due = fines_due.filter(func(f: Dictionary) -> bool: return f["appealed"])
	_hud.show_message("Banca", "Multe pagate: %s, più %s di commissione." % [Purse.money(int(t["cents"])), Purse.money(int(t["fee"]))])


## Overdue fines are taken with a surcharge. Returns lines for the news.
func _fines_week() -> PackedStringArray:
	var out := PackedStringArray()
	var open_bank_in_town := living().any(func(p: Dictionary) -> bool: return p.get("job", "") == "bank_manager")
	var keep := []
	for f: Dictionary in fines_due:
		if f["appealed"] or int(f["due"]) >= clock.day():
			keep.append(f)
			continue
		var late := int(float(f["cents"]) * float(_credit.data["fines"]["late_share"])) if open_bank_in_town else 0
		economy = _purse.pay(economy, Purse.PLAYER, str(f["to"]), int(f["cents"]) + late, str(f["reason"]), clock.day(), 0, true)["state"]
		out.append("Non hai pagato in tempo una multa: ti prendono %s, di cui %s di mora." % [Purse.money(int(f["cents"]) + late), Purse.money(late)])
	fines_due = keep
	return out


func _mortgage_rate() -> float:
	return _credit.mortgage_rate(_loan_rate())


## One mortgage instalment: the branch keeps its margin, the head office
## ('fuori') gets the rest. Returns whether it was paid.
func _mortgage_pay(from: String, key: String) -> bool:
	var m: Dictionary = mortgages[key]
	var r := _purse.pay(economy, from, BANK, int(m["instalment"]), "rata del mutuo", clock.day(), 0)
	economy = r["state"]
	if r["ok"]:
		var kept := _credit.margin(m)
		_bank_profit += kept
		if int(m["instalment"]) > kept:
			economy = _purse.pay(economy, BANK, Business.OUTSIDE, int(m["instalment"]) - kept, "mutuo alla sede centrale", clock.day(), 0)["state"]
	mortgages[key] = Credit.after(m, r["ok"])
	if mortgages[key].is_empty():
		mortgages.erase(key)
	return r["ok"]


## The bank sells a home whose mortgage is not paid: the owner keeps what is
## left after the debt. Returns that.
func _repossess(owner: String, key: String) -> int:
	var value := int(_housing.price(home_rent, _loan_rate()) * float(_housing.data["market"]["sell_share"]))
	var left := maxi(0, value - Credit.payoff(mortgages[key]))
	var fee := mini(_seize_fee(Credit.payoff(mortgages[key])), left)
	if fee > 0:  # the lawyer follows every seizure (D-156)
		economy = _purse.pay(economy, Business.OUTSIDE, _lawyer_account(), fee, "avvocato: pignoramento", clock.day(), 0)["state"]
		left -= fee
	if left > 0:
		economy = _purse.pay(economy, Business.OUTSIDE, owner, left, "resto della casa pignorata", clock.day(), 0)["state"]
	mortgages.erase(key)
	return left


## D-185: the instalment of a kept home comes from the household its owner
## lives in now; the debt stays on the home and its owner. Losing the home is
## the whole penalty: the household that paid did not sign, so no bad credit.
func _kept_mortgage(h: Dictionary) -> void:
	var id: String = h["id"]
	var payer := str(people_by_id[h["owner"]]["household"])
	if not mortgages.has(id) or _mortgage_pay(payer, id) or not _credit.blocked(mortgages[id]):
		return
	_repossess(payer, id)
	Log.info("World", "mutuo: %s perde la casa lasciata vuota, pagava la famiglia %s" % [h["owner"], payer])
	h.erase("owner")


## Mortgages of households and of the player. Returns lines for the news.
func _mortgage_week() -> PackedStringArray:
	var out := PackedStringArray()
	if not _credit.data.has("mortgage") or not _housing.data.has("market") or home_rent <= 0.0:
		return out
	for key: String in mortgages.keys():
		if not key.contains("#"):
			continue
		if not _mortgage_pay(Purse.PLAYER, key):
			_player_deed("rata_non_pagata", "bld_palazzo_uffici")
			if _credit.blocked(mortgages[key]):
				var left := _repossess(Purse.PLAYER, key)
				out.append("Non paghi il mutuo da settimane: la banca si riprende l'appartamento. Tolto il debito ti restano %s.%s" % [Purse.money(left), _lose_flat(key)])
			else:
				out.append("Non avevi i soldi per la rata del mutuo.")
	out.append_array(_successions_week())
	var live := _live_households()
	var y := _mortgage_rate()
	var t := _credit.mortgage_terms(_housing.price(home_rent, _loan_rate()), y)
	var md: Dictionary = _credit.data["mortgage"]
	var keen := {}
	for d: String in _dreamers("casa", 1):
		keen[people_by_id[d]["household"]] = int(_goals.data["boost"])  # D-121
	for h: Dictionary in population["households"]:
		var id: String = h["id"]
		if not live.has(id):
			if _is_kept(h):
				_kept_mortgage(h)
			else:
				out.append_array(_share_home_empties(h))
				mortgages.erase(id)
				h.erase("owner")
			continue
		if mortgages.has(id):
			if not _mortgage_pay(id, id) and _credit.blocked(mortgages[id]):
				var got := _repossess(id, id)
				out.append_array(_share_seized(id, got))
				h["renter"] = true
				bad_credit[id] = true
				Log.info("World", "mutuo: la famiglia %s perde la casa e resta in affitto" % id)
			continue
		if not _pays_rent(h) or bad_credit.has(id) or npc_loans.has(id) or owned_units.has("%s#%d" % [h.get("home", ""), int(h.get("unit", -1))]):
			continue
		if absi(hash([int(population.get("seed", 0)), id, clock.day(), "mutuo"])) % 100 >= int(md["npc_pct"]) * int(keen.get(id, 1)):
			continue
		if Purse.balance(economy, id) < int(t["down"]) + int(md["npc_buffer"]) or not _credit.mortgage_fits(int(t["instalment"]), _instalments(id), _household_income(h)):
			continue
		economy = _purse.pay(economy, id, Business.OUTSIDE, int(t["down"]), "acconto della casa", clock.day(), 0)["state"]
		mortgages[id] = _credit.open(int(t["amount"]), y, clock.day(), int(md["weeks"]))
		h["renter"] = false
		var price := int(t["down"]) + int(t["amount"])
		_notary_fee(id, int(price * float(_chains().data["purchase"]["notary"])), "notaio: atto di acquisto")
		var agent := int(price * float(_chains().data["purchase"]["agent"]))
		if not _worker("estate_agent").is_empty():
			var ar := _purse.pay(economy, id, "bld_palazzo_uffici", agent, "agenzia immobiliare", clock.day(), 0)
			economy = ar["state"]
			if ar["ok"]:
				_book("estate_agent", agent, 0)
		_estate().get_or_add("works", []).append({"who": id})
		arrears.erase(id)
		Log.info("World", "mutuo: la famiglia %s compra casa, acconto %s, rata %s" % [id, Purse.money(int(t["down"])), Purse.money(int(t["instalment"]))])
	return out


func _manage_business(id: String, action: String) -> void:
	var r := _business(id)
	if r.is_empty():
		return
	var t := _firms.kind(r)
	var till: String = r["account"]
	var have := Purse.balance(economy, till)
	match action:
		"take":
			var keep := 0 if Business.is_home(Registry.place(r)) else _type_wage(t) * int(t["slots"]) + _biz.rent(businesses)
			var cents := have - keep
			if cents <= 0:
				_hud.show_message("Attività", "Non c'è utile da prelevare: in cassa %s, servono %s per paghe e affitto." % [Purse.money(have), Purse.money(keep)])
				return
			economy = _purse.pay(economy, till, Purse.PLAYER, cents, "prelievo", clock.day(), clock.minute_of_day())["state"]
			var cut := _bank_fee(Purse.PLAYER, _credit.cut("withdrawal", cents), "commissione sul prelievo")
			_hud.show_message("Attività", "Hai prelevato %s. La banca ne trattiene %s." % [Purse.money(cents), Purse.money(cut)])
		"put":
			if _charge(till, int(_biz.data["deposit"]), "versamento"):
				_hud.show_message("Attività", "Hai versato %s." % Purse.money(int(_biz.data["deposit"])))
		"close":
			_firms.close(id)
			_hud.show_message("Attività", "Hai chiuso l'attività. Quello che restava in cassa è tornato a te.")


## D-091: last week's tourists leave, close ones may come back, new ones
## arrive and walk in town.
func _tourists_week() -> void:
	if _trade.data.is_empty() or not _trade.data.has("visible"):
		return
	var v: Dictionary = _trade.data["visible"]
	var seed := int(population.get("seed", 0))
	var month := Trade.month_of(Calendar.date_of(clock.day()))
	var drop: Array = []
	var back := 0
	for p: Dictionary in population["people"]:
		if not p.get("tourist", false):
			continue
		var close := int(relations.get(p["id"], {}).get("familiarity", 0)) >= int(v["keep_familiarity"]) or knows(p["id"], "phone")
		if Lifecycle.is_alive(p):
			if int(p.get("arrived", 0)) >= clock.day():
				continue
			if close:
				p["deceased"] = true
				p["moved_away"] = true
				p["moved_day"] = clock.day()
			elif not _mentioned(p["id"]):
				drop.append(p["id"])
			else:
				p["deceased"] = true
				p["moved_away"] = true
				p["moved_day"] = clock.day()
		elif p.get("moved_away", false) and close and _trade.comes_back(p["id"], month, seed, clock.day()):
			p.erase("deceased")
			p.erase("moved_away")
			p["arrived"] = clock.day()
			back += 1
			Log.info("World", "turisti: torna %s %s" % [p["first_name"], p["surname"]])
	if not drop.is_empty():
		population["people"] = (population["people"] as Array).filter(func(p: Dictionary) -> bool: return not drop.has(p["id"]))
		for id: String in drop:
			people_by_id.erase(id)
			needs.erase(id)
	var n := _trade.visible_count(tourists_week)
	for i in n:
		var r := absi(hash([seed, clock.day(), i, "turista"]))
		var age := int(v["age_min"]) + r % (int(v["age_max"]) - int(v["age_min"]) + 1)
		var p: Dictionary = _gen.newcomer(population["people"], age, "", "", "", seed, 0, "tur_")
		p["tourist"] = true
		p["status"] = "tourist"
		p["role"] = "visitor"
		p["home"] = str(lodgings[i % lodgings.size()]).get_slice("#", 0) if not lodgings.is_empty() else "piazza"
		p["arrived"] = clock.day()
		(population["people"] as Array).append(p)
		people_by_id[p["id"]] = p
	if n > 0 or back > 0 or not drop.is_empty():
		Log.info("World", "turisti in paese: %d nuovi, %d tornati, %d ripartiti e dimenticati" % [n, back, drop.size()])


## Does any saved story, memory or link name `id`?
func _mentioned(id: String) -> bool:
	for part: Variant in [knowledge, relations, memories, links, gossip, phone_log, promises]:
		if JSON.stringify(part).contains("\"%s\"" % id):
			return true
	return false


## D-092: couples form, move in together and break up.
var _couple_round := 0  # seeds the rolls of one week of couples and affairs


func _couples_week() -> void:
	if _couples.data.is_empty() or _gen.attraction == null:
		return
	var events: Array = []
	for pair: Array in _couples.broken(links, people_by_id):
		_separate(people_by_id[pair[0]], people_by_id[pair[1]], events)
	_leave_homes()
	_families_out()
	var with_player := _bound_to_player()
	for pair: Array in _couples.formed(links, people_by_id, _gen.attraction, int(population.get("seed", 0)), _couple_round, _dreamers("amore", int(_goals.data.get("boost", 1))), with_player):
		var a: Dictionary = people_by_id[pair[0]]
		var b: Dictionary = people_by_id[pair[1]]
		a["partner"] = b["id"]
		b["partner"] = a["id"]
		couple_since[NpcInteractions.key(a["id"], b["id"])] = clock.day()
		events.append({"kind": "fidanzamento", "who": [a["id"], b["id"]], "extra": []})
	var sizes := _home_sizes()
	for k: String in couple_since.keys():
		var ids := k.split("|")
		if not people_by_id.has(ids[0]) or not people_by_id.has(ids[1]) or not Lifecycle.is_alive(people_by_id[ids[0]]) or not Lifecycle.is_alive(people_by_id[ids[1]]):
			couple_since.erase(k)
			continue
		if not _couple_moves(k, sizes).is_empty() and not _homes.decides(people_by_id[ids[0]], people_by_id[ids[1]]):
			_live_together(ids, sizes, events)
	_affairs_week(events)
	_villager_blackmail(events)
	if not events.is_empty():
		_family_news(events)
		Log.info("World", "coppie: %s" % ", ".join(events.map(func(e: Dictionary) -> String: return "%s %s" % [e["kind"], "+".join(e["who"])])))


## {household: people who live there}
func _home_sizes() -> Dictionary:
	var sizes := {}
	for p: Dictionary in living():
		sizes[str(p.get("household", ""))] = int(sizes.get(str(p.get("household", "")), 0)) + 1
	return sizes


## Who of the couple `k` moves in with whom, [] if it is not time (D-092).
func _couple_moves(k: String, sizes: Dictionary) -> Array:
	var ids := k.split("|")
	return _couples.move_in(people_by_id[ids[0]], people_by_id[ids[1]], 0, int((clock.day() - int(couple_since[k])) * Calendar.weeks()), sizes, int(population.get("seed", 0)))


## The couple `ids`, ready to live together, does: one joins the other.
func _live_together(ids: Array, sizes: Dictionary, events: Array) -> void:
	var mv := _couple_moves(NpcInteractions.key(ids[0], ids[1]), sizes)
	if mv.is_empty():
		return
	if people_by_id[mv[1]].has("leaving"):  # nobody is taken in at an ex's home
		if people_by_id[mv[0]].has("leaving"):
			return
		mv.reverse()
	if _household(str(people_by_id[mv[1]].get("household", ""))).get("with_player", false):  # nor at the player's (Complete SP 4)
		if _household(str(people_by_id[mv[0]].get("household", ""))).get("with_player", false):
			return
		mv.reverse()
	_join_home(people_by_id[mv[0]], people_by_id[mv[1]])
	events.append({"kind": "convivenza", "who": [mv[0], mv[1]], "extra": []})


## Two villagers break up, told in `events`: if they lived together, one of
## them has to leave (_leave_homes).
func _separate(a: Dictionary, b: Dictionary, events: Array) -> void:
	_end_couple(a, b)
	events.append({"kind": "separazione", "who": [a["id"], b["id"]], "extra": []})
	if a.get("household", "") != "" and a["household"] == b.get("household", ""):
		var out := _couples.leaver(a, b, int(population.get("seed", 0)))
		people_by_id[out]["leaving"] = b["id"] if out == a["id"] else a["id"]
	a.erase("moved_in")
	b.erase("moved_in")


## Two villagers are no longer a couple.
func _end_couple(a: Dictionary, b: Dictionary) -> void:
	for p: Dictionary in [a, b]:
		p["partner"] = ""
		p.erase("wed")
	couple_since.erase(NpcInteractions.key(a["id"], b["id"]))


## Who broke up and still has to leave the ex's home ("leaving": the ex) tries
## every week, until a dwelling is free or they no longer live together.
func _leave_homes() -> void:
	for p: Dictionary in living():
		if not p.has("leaving"):
			continue
		var ex: Dictionary = people_by_id.get(str(p["leaving"]), {})
		if ex.is_empty() or not Lifecycle.is_alive(ex) or ex.get("household", "") != p.get("household", "") or p["partner"] == ex["id"] or _leave_home(p):
			p.erase("leaving")


## D-097: secret affairs between consenting adults: they start, end, get
## found out (the betrayed partner's warmth falls, usually ending the couple)
## and sometimes bring a baby whose father stays a secret.
func _affairs_week(events: Array) -> void:
	var seed := int(population.get("seed", 0))
	var week := _couple_round
	for k: String in lovers.keys():
		var ids := k.split("|")
		var gone := false
		for id: String in ids:
			if id != PLAYER_ID and (not people_by_id.has(id) or not Lifecycle.is_alive(people_by_id[id])):
				gone = true
		if gone or Couples.together(k, people_by_id):
			lovers.erase(k)
	for pair: Array in _couples.affairs_started(links, people_by_id, _gen.attraction, seed, week, lovers):
		lovers[NpcInteractions.key(pair[0], pair[1])] = clock.day()
		_confide(pair)
	var f: Dictionary = _couples.data.get("affairs", {})
	for k: String in lovers.keys():
		for id: String in k.split("|"):
			var c: Dictionary = people_by_id.get(id, {})
			var mate := str(c.get("partner", ""))
			if mate != "" and people_by_id.has(mate):
				_think_less(mate, id, int(f.get("suspicion", 0)))  # D-099: it shows
	for d: Dictionary in _couples.discovered(lovers, people_by_id, seed, week):
		_affair_found(d, events)
	for k: String in _couples.affairs_ended(lovers, seed, week):
		lovers.erase(k)
	for k: String in lovers.keys():
		var mid := _couples.affair_mother(k, people_by_id, seed, week)
		if mid.is_empty():
			continue
		var m: Dictionary = people_by_id[mid]
		var ids := k.split("|")
		var dad: Dictionary = people_by_id[ids[1] if ids[0] == mid else ids[0]]
		var baby: Dictionary = _gen.newborn(population["people"], m, dad, seed)
		var mate: Dictionary = people_by_id.get(str(m.get("partner", "")), {})
		if not mate.is_empty() and mate["id"] != dad["id"]:
			baby["surname"] = mate["surname"]
			baby["secret_father"] = dad["id"]
			baby["recognized_by"] = mate["id"]  # D-184
		population["people"].append(baby)
		people_by_id[baby["id"]] = baby
		var h := _household(str(baby["household"]))
		if not h.is_empty():
			(h["members"] as Array).append(baby["id"])
		events.append({"kind": "nascita", "who": [mid, mate["id"] if not mate.is_empty() else dad["id"]], "extra": [baby["id"]]})


## D-097, D-099: the betrayed partner finds out.
func _affair_found(d: Dictionary, events: Array) -> void:
	var f: Dictionary = _couples.data.get("affairs", {})
	for pair: Array in [[d["partner"], d["cheater"], int(f["betrayal_warmth"])], [d["partner"], d["lover"], int(f["lover_warmth"])]]:
		if pair[1] == PLAYER_ID:
			var pr: Dictionary = relations.get(pair[0], PlayerRelations.empty())
			pr["trust"] = maxi(0, Feelings.of_player(pr) - Feelings.BETRAYAL)
			pr["warmth"] = clampi(int(pr["warmth"]) + int(pair[2]), -100, 100)
			relations[pair[0]] = pr
			continue
		var lk := NpcInteractions.key(pair[0], pair[1])
		var l: Dictionary = links.get(lk, {"familiarity": 10, "warmth": {}})
		Feelings.hit_link(l, pair[0], -Feelings.BETRAYAL)
		Brawls.wrong(l, pair[0], "tradimento", Calendar.date_of(clock.day()))
		var wm: Dictionary = l.get("warmth", {})
		wm[pair[0]] = clampi(int(wm.get(pair[0], 0)) + int(pair[2]), -100, 100)
		l["warmth"] = wm
		links[lk] = l
	for p: Dictionary in population["people"]:
		if p.get("secret_father", "") == d["lover"] and (p.get("parents", []) as Array).has(d["cheater"]):
			p.erase("secret_father")
	lovers.erase(d["key"])
	if d["cheater"] != PLAYER_ID:
		_family_wrong(d["partner"], d["cheater"])
	events.append({"kind": "tradimento scoperto", "who": [d["partner"], d["cheater"]], "extra": [d["lover"]]})


## D-099: who starts an affair tells their closest friend, and the secret
## travels like any story from there.
func _confide(pair: Array) -> void:
	if _gossip.data.is_empty():
		return
	for i in 2:
		var c: Dictionary = people_by_id.get(pair[i], {})
		var mate := str(c.get("partner", ""))
		if mate == "":
			continue
		var best := ""
		var top := 0
		for k: String in links:
			var ids := k.split("|")
			if not pair[i] in ids:
				continue
			var o: String = ids[1] if ids[0] == pair[i] else ids[0]
			var wm := int((links[k].get("warmth", {}) as Dictionary).get(pair[i], 0))
			if o != mate and o != pair[1 - i] and wm > top and people_by_id.has(o) and Lifecycle.is_alive(people_by_id[o]):
				best = o
				top = wm
		if best != "":
			gossip = Gossip.learn(gossip, best, {"day": clock.day(), "minute": 0, "kind": "tradimento", "who": [pair[i], pair[1 - i]], "extra": [], "place": "", "outcome": ""}, clock.day(), false)


func _household(id: String) -> Dictionary:
	for h: Dictionary in population["households"]:
		if h["id"] == id:
			return h
	return {}


## `p` moves into `host`'s household with the minors who follow them; an
## emptied household hands its money over.
func _join_home(p: Dictionary, host: Dictionary) -> void:
	var old := _household(str(p.get("household", "")))
	var new := _household(str(host.get("household", "")))
	if new.is_empty():
		return
	var movers := [p]
	if not old.is_empty():
		for m: String in _couples.followers(p, old["members"], people_by_id):
			movers.append(people_by_id[m])
	_move_in(movers, old, new)
	p["moved_in"] = true
	host.erase("moved_in")
	_vacate(old, new, p)


## After `p` moved into `new`: an emptied `old` household hands its money
## over and, if it was `p`'s own home, stays theirs (D-185).
func _vacate(old: Dictionary, new: Dictionary, p: Dictionary) -> void:
	if not old.is_empty() and not (old["members"] as Array).any(func(m: String) -> bool: return people_by_id.has(m) and Lifecycle.is_alive(people_by_id[m])):
		var money := Purse.balance(economy, old["id"])
		if money > 0 and not economy.is_empty():
			economy = _purse.pay(economy, old["id"], new["id"], money, "si va a vivere insieme", clock.day(), 0)["state"]
		old["moved_away"] = true
		if not _housing.data.is_empty() and str(old.get("guest_of", "")) == "" and int(old.get("unit", -1)) >= 0 and not _pays_rent(old) and not owned_units.has("%s#%d" % [old["home"], int(old["unit"])]):
			old["owner"] = p["id"]


## Complete SP 4 (real cohabitation): the household that lives in the
## player's flat, marked with_player, while somebody of it is alive. The
## player is never one of its members.
func _with_player() -> Dictionary:
	for h: Dictionary in population["households"]:
		if h.get("with_player", false) and (h["members"] as Array).any(func(m: String) -> bool: return people_by_id.has(m) and Lifecycle.is_alive(people_by_id[m])):
			return h
	return {}


## Does the player look after household `h`: it lives with them, in the flat
## they live in? Then its minors have an adult (D-183 does not apply).
func _cares(h: Dictionary) -> bool:
	return h.get("with_player", false) and residence["home"] != "" and "%s#%d" % [h.get("home", ""), int(h.get("unit", -1))] == residence["home"]


## Household `h` and its people now live in flat `key` ("home#unit").
func _rehouse(h: Dictionary, key: String) -> void:
	h["home"] = key.get_slice("#", 0)
	h["unit"] = int(key.get_slice("#", 1))
	for m: String in h["members"]:
		if people_by_id.has(m):
			people_by_id[m]["home"] = h["home"]
			people_by_id[m]["unit"] = h["unit"]


## `p` comes to live in the player's flat with the minors who follow them
## (the rule of D-092), in the household marked with_player. Returns the text.
func _cohabit(p: Dictionary) -> String:
	var old := _household(str(p.get("household", "")))
	if residence["home"] == "" or old.is_empty() or old.get("with_player", false):
		return ""
	var h := _with_player()
	if h.is_empty():
		var hid := "hh_%03d" % ((population["households"] as Array).size() + 1)
		while _hh_exists(hid):
			hid += "b"
		h = {"id": hid, "kind": "single", "members": [], "with_player": true}
		_rehouse(h, residence["home"])
		(population["households"] as Array).append(h)
		if not economy.is_empty():
			economy = Purse.endow(economy, hid, 0, clock.day())
	var movers := [p]
	for m: String in _couples.followers(p, old["members"], people_by_id):
		movers.append(people_by_id[m])
	_move_in(movers, old, h)
	h["kind"] = "family" if (h["members"] as Array).size() > 1 else "single"
	p.erase("leaving")
	_vacate(old, h, p)
	var kids := PackedStringArray()
	for k: Dictionary in movers.slice(1):
		kids.append(str(k["first_name"]))
	var line := _courtship.cohabit_text("moved_kids" if not kids.is_empty() else "moved")
	return line.format({"name": p["first_name"], "kids": " e ".join(kids) if kids.size() < 3 else ", ".join(kids.slice(0, -1)) + " e " + kids[-1]})


## At the wake-up: who said yes to living together moves in now. The lines
## returned are morning news: the wake-up writes them in the diary (once).
func _cohabit_wake() -> String:
	var out := PackedStringArray()
	for id: String in relations.keys():
		var rel: Dictionary = relations[id]
		if not rel.get("moving_in", false):
			continue
		rel.erase("moving_in")
		var p: Dictionary = people_by_id.get(id, {})
		if p.is_empty() or not Lifecycle.is_alive(p) or not ["living", "married"].has(Courtship.stage(rel)):
			continue
		var line := _cohabit(p)
		if line != "":
			out.append(line)
	return " ".join(out)


## The night's moves for the morning news, which the wake-up writes in the
## diary. If the flat was lost this very night the week's news tell it and the
## moves are dropped; the partner's moving in is still written, once.
func _morning_moves(moved: String, moved_in: String, lost: bool) -> String:
	if not lost:
		return moved
	_diary_note(moved_in)
	return ""


## The household that lived with the player leaves their flat (a break-up,
## or the flat is lost): back to the partner's own kept home (D-185), else
## to a free one. With nowhere to go it waits (leaving), unless `must`: then
## relatives or the parish take it in. With no adult left, after a break-up
## the minors stay with the player; when the flat is lost, D-183.
func _family_out(h: Dictionary, must := false) -> String:
	var alive: Array = (h["members"] as Array).filter(func(m: String) -> bool: return people_by_id.has(m) and Lifecycle.is_alive(people_by_id[m]))
	var adults: Array = alive.filter(func(m: String) -> bool: return int(people_by_id[m]["age"]) >= 18)
	if adults.is_empty():
		if not must:
			h.erase("leaving")
			return ""
		h.erase("with_player")
		h.erase("leaving")
		for o: Dictionary in people_by_id.values():
			if str(o.get("household", "")) == h["id"] and not Lifecycle.is_alive(o) and not o.get("moved_away", false):
				return " ".join(_place_orphans([o["id"]]))
		_lodge(h)
		return ""
	var line := _courtship.cohabit_text("left").format({"name": people_by_id[adults[0]]["first_name"]})
	for k: Dictionary in population["households"]:
		if _is_kept(k) and adults.has(str(k["owner"])) and k.get("moved_away", false):
			_move_in(alive.map(func(m: String) -> Dictionary: return people_by_id[m]), h, k)
			k.erase("moved_away")
			k.erase("owner")
			k["kind"] = "family" if alive.size() > 1 else "single"
			var money := Purse.balance(economy, h["id"]) if not economy.is_empty() else 0
			if money > 0:
				economy = _purse.pay(economy, h["id"], k["id"], money, "si torna a casa", clock.day(), 0)["state"]
			h.erase("with_player")
			h.erase("leaving")
			h["moved_away"] = true
			return line
	var free := _free_homes(_live_households())
	if not free.is_empty():
		_rehouse(h, str(free[0]))
		h["renter"] = true
	elif must:
		_lodge(h)
	else:
		h["leaving"] = true
		return ""
	h.erase("with_player")
	h.erase("leaving")
	return line


## Every week: the household told to leave the player's flat tries again.
func _families_out() -> void:
	for h: Dictionary in (population["households"] as Array).duplicate():
		if h.get("with_player", false) and h.get("leaving", false):
			var line := _family_out(h)
			if line != "":
				_diary_note(line)


## D-185: does the empty household `h` stand for a home whose owner went to
## live with someone and is still in town? Its mortgage stays under its id.
func _is_kept(h: Dictionary) -> bool:
	var o: Dictionary = people_by_id.get(str(h.get("owner", "")), {})
	return not o.is_empty() and Lifecycle.is_alive(o)


func _kept_homes() -> Array:
	return (population["households"] as Array).filter(_is_kept)


## Instalments a week of household `id`: its own mortgage and those of the
## kept homes whose owner lives there.
func _instalments(id: String) -> int:
	var out := int(mortgages.get(id, {}).get("instalment", 0))
	for h: Dictionary in _kept_homes():
		if str(people_by_id[h["owner"]]["household"]) == id:
			out += int(mortgages.get(h["id"], {}).get("instalment", 0))
	return out


func _move_in(movers: Array, old: Dictionary, new: Dictionary) -> void:
	for m: Dictionary in movers:
		if not old.is_empty():
			(old["members"] as Array).erase(m["id"])
		(new["members"] as Array).append(m["id"])
		m["household"] = new["id"]
		m["home"] = new["home"]
		m["unit"] = new.get("unit", -1)


## D-183: the minors left without an adult by these `deaths` go at once, with
## their brothers, sisters and share of the money, to the closest relative who
## has a home in town; with none, to relatives out of town. The player's
## children too, secret ones included: the player is never a guardian (not one
## of the town's people) and reads where they went in the returned news.
func _place_orphans(deaths: Array) -> PackedStringArray:
	var news := PackedStringArray()
	var homes := {}
	for id: String in deaths:
		homes[str(people_by_id[id].get("household", ""))] = true
	for hid: String in homes:
		var old := _household(hid)
		var left: Array = (old.get("members", []) as Array).filter(func(m: String) -> bool: return people_by_id.has(m) and Lifecycle.is_alive(people_by_id[m]))
		if left.is_empty() or left.any(func(m: String) -> bool: return int(people_by_id[m]["age"]) >= 18) or _cares(old):
			continue  # Complete SP 4: in the player's flat the player is the adult
		var away: Array = []
		var count := left.size()
		var dead: Array = deaths.filter(func(id: String) -> bool: return str(people_by_id[id].get("household", "")) == hid)
		for kids: Array in Lifecycle.sibling_groups(left, people_by_id):
			var host: Dictionary = people_by_id.get(Lifecycle.guardian(kids, people_by_id, _can_host), {})
			var told := _orphans_news(kids, dead, host)
			if told != "":
				news.append(told)
			if host.is_empty():
				away.append_array(kids)
				continue
			var share := Purse.balance(economy, hid) * kids.size() / count if not economy.is_empty() else 0
			count -= kids.size()
			_move_in(kids.map(func(k: String) -> Dictionary: return people_by_id[k]), old, _household(host["household"]))
			if share > 0:
				economy = _purse.pay(economy, hid, host["household"], share, "affidamento dei minori", clock.day(), 0)["state"]
			Log.info("World", "affidamento: %s da %s, famiglia %s" % [", ".join(kids), host["id"], host["household"]])
		if count == 0:
			old["moved_away"] = true
			arrears.erase(hid)
		elif not away.is_empty():
			Log.info("World", "affidamento: %s da parenti fuori paese" % ", ".join(away))
			var from := old
			if away.size() < count:  # some went to a relative in town
				from = {"id": "%s, in parte" % hid}
				old["members"] = (old["members"] as Array).filter(func(m: String) -> bool: return not away.has(m))
				var share := Purse.balance(economy, hid) * away.size() / count if not economy.is_empty() else 0
				if share > 0:
					economy = _purse.pay(economy, hid, Business.OUTSIDE, share, "trasloco", clock.day(), 0)["state"]
			_move_away(from, away.map(func(k: String) -> Dictionary: return people_by_id[k]))
	return news


## The player's news on their children among `kids` after `dead` died: taken
## in by `host`, or gone to relatives out of town if `host` is empty. "" when
## none of `kids` is the player's.
func _orphans_news(kids: Array, dead: Array, host: Dictionary) -> String:
	var d: Dictionary = _lifecycle.data.get("player_children", {})
	var mine: Array = kids.filter(func(k: String) -> bool: return (people_by_id[k].get("parents", []) as Array).has(PLAYER_ID))
	if mine.is_empty() or d.is_empty():
		return ""
	var girls := mine.all(func(k: String) -> bool: return people_by_id[k]["gender"] == "F")
	var names: Array = mine.map(func(k: String) -> String: return str(people_by_id[k]["first_name"]))
	var who := " e ".join(PackedStringArray([", ".join(PackedStringArray(names.slice(0, -1))), names[-1]])) if names.size() > 1 else str(names[0])
	var many := mine.size() > 1
	var kids_text := ("le tue figlie " if girls else "i tuoi figli ") + who if many else ("tua figlia " if girls else "tuo figlio ") + who
	var dead_text := " e ".join(PackedStringArray(dead.map(func(id: String) -> String: return "%s %s" % [people_by_id[id]["first_name"], people_by_id[id]["surname"]])))
	if host.is_empty():
		var left := ("sono partite" if girls else "sono partiti") if many else ("è partita" if girls else "è partito")
		return str(d["away"]).format({"dead": dead_text, "kids": kids_text, "left": left})
	var roles: Array = ["parent", "natural", "sibling", "grand", "uncle"]
	var role: Array = d["roles"][roles[Lifecycle.kin_degree(host, kids, people_by_id)]]
	return str(d["taken"]).format({"dead": dead_text, "kids": kids_text, "lives": "vivono" if many else "vive",
		"host": "%s %s" % [host["first_name"], host["surname"]], "role": role[1 if host["gender"] == "F" else 0]})


func _can_host(p: Dictionary) -> bool:
	var h := _household(str(p.get("household", "")))
	return Lifecycle.is_alive(p) and int(p["age"]) >= 18 and not p.get("tourist", false) and not h.is_empty() and not h.get("moved_away", false) and str(h.get("guest_of", "")) == "" and not h.get("with_player", false)


## After a break-up `p` goes back to the empty home they still own (D-185) or,
## with none, takes a free dwelling as a tenant, with the minors who follow
## them and a third of the household's money. False: nowhere to go yet.
func _leave_home(p: Dictionary) -> bool:
	var old := _household(str(p.get("household", "")))
	if old.is_empty():
		return false
	var movers: Array = [p["id"]] + _couples.followers(p, old["members"], people_by_id)
	var h := _own_empty_home(p["id"]) if _homes.on() else {}
	if h.is_empty():
		var free := _free_homes(_live_households())
		if free.is_empty():
			return false
		var hid := "hh_%03d" % ((population["households"] as Array).size() + 1)
		while _hh_exists(hid):
			hid += "b"
		h = {"id": hid, "kind": "", "members": [], "home": str(free[0]).get_slice("#", 0), "unit": int(str(free[0]).get_slice("#", 1)), "renter": true}
		(population["households"] as Array).append(h)
		if not economy.is_empty():
			economy = Purse.endow(economy, hid, 0, clock.day())
	else:
		h.erase("moved_away")
		h.erase("owner")
		h["renter"] = false  # said once for all: by the kind of household it could turn into a tenant's
		Log.info("World", "separazione: %s torna nella sua casa vuota, famiglia %s" % [p["id"], h["id"]])
	h["kind"] = "family" if movers.size() > 1 else "single"
	_move_in(movers.map(func(m: String) -> Dictionary: return people_by_id[m]), old, h)
	if not economy.is_empty():
		var share := maxi(0, Purse.balance(economy, old["id"])) / 3
		if share > 0:
			economy = _purse.pay(economy, old["id"], h["id"], share, "separazione", clock.day(), 0)["state"]
	return true


## The home `id` left empty and still owns (D-185), {} if none.
func _own_empty_home(id: String) -> Dictionary:
	for h: Dictionary in _kept_homes():
		if h["owner"] == id and h.get("moved_away", false) and not _alive_in(h):
			return h
	return {}


## People leave and come (D-090).
func _migration_week() -> void:
	if _migration.data.is_empty() or economy.is_empty():
		return
	var seed := int(population.get("seed", 0))
	var left := 0
	for h: Dictionary in population["households"]:
		var members: Array = (h.get("members", []) as Array).filter(func(m: String) -> bool:
			return people_by_id.has(m) and Lifecycle.is_alive(people_by_id[m]))
		if members.is_empty() or h.get("with_player", false):  # Complete SP 4: who lives with the player stays
			hard_weeks.erase(h["id"])
			continue
		var ppl: Array = members.map(func(m: String) -> Dictionary: return people_by_id[m])
		var guest := str(h.get("guest_of", "")) != ""
		if _migration.hard_week(ppl, Purse.balance(economy, h["id"]), guest):
			hard_weeks[h["id"]] = int(hard_weeks.get(h["id"], 0)) + 1
		else:
			hard_weeks.erase(h["id"])
		if _migration.leaves(int(hard_weeks.get(h["id"], 0))) or _migration.actor_leaves(ppl, seed, h["id"], clock.day()):
			_move_away(h, ppl)
			left += 1
	var came := 0
	var live := _live_households()
	for job: String in vacancies.keys():
		for slot in int(vacancies[job]):
			var free := _free_homes(live)
			if free.is_empty():
				break
			var jd := _job_def(job)
			if jd.is_empty() or not _payer_can(jd) or not _migration.arrives(_vmoney.wage(jd), home_rent, seed, job, clock.day(), slot):
				continue
			var hid := _arrive(job, free[0], seed)
			live[hid] = true
			came += 1
			vacancies[job] = int(vacancies[job]) - 1
	if left > 0 or came > 0:
		Log.info("World", "migrazioni: %d famiglie partite, %d arrivate" % [left, came])


## Can the job's payer afford one more wage for the hiring reserve (D-077)?
func _payer_can(job: Dictionary) -> bool:
	var payer := _vmoney.payer_for(job)
	if payer in _hiring.data.get("never_cut", []):
		return true
	var payroll := _vmoney.wage(job)
	for p: Dictionary in living():
		var jd := _job_def(str(p.get("job", "")))
		if not jd.is_empty() and _vmoney.payer_for(jd) == payer:
			payroll += _vmoney.wage(jd)
	var reserve := int(_hiring.data.get("reserve_weeks", 8))  # half when the job brings its own clients (D-111, D-159)
	return Purse.balance(economy, payer) >= payroll * (reserve / 2 if _trade.data.get("clients", {}).get("weekly", {}).has(job["id"]) else reserve)


func _job_def(id: String) -> Dictionary:
	for j: Dictionary in _gen.jobs_cat["jobs"]:
		if j["id"] == id:
			return j
	return {}


## A household leaves town with its money; its people stay in the save.
func _move_away(h: Dictionary, ppl: Array) -> void:
	_end_bonds(ppl.map(func(p: Dictionary) -> String: return p["id"]), true)
	for p: Dictionary in ppl:
		var mate: Dictionary = people_by_id.get(str(p.get("partner", "")), {})
		if mate.get("partner", "") == p["id"] and mate.get("household", "") != h["id"]:
			_end_couple(p, mate)  # the partner lives elsewhere and stays in town
	for p: Dictionary in ppl:
		p["deceased"] = true
		p["moved_away"] = true
		p["moved_day"] = clock.day()
		p["job"] = ""
		p["status"] = "away"
	var money := Purse.balance(economy, h["id"])
	if money > 0:
		economy = _purse.pay(economy, h["id"], Business.OUTSIDE, money, "trasloco", clock.day(), 0)["state"]
	npc_loans.erase(h["id"])
	mortgages.erase(h["id"])
	arrears.erase(h["id"])
	hard_weeks.erase(h["id"])
	h["moved_away"] = true
	Log.info("World", "migrazioni: la famiglia %s lascia il paese" % h["id"])


## A newcomer household for `job` in the free dwelling `unit` ("home#u").
func _arrive(job: String, unit: String, seed: int) -> String:
	var hid := "hh_%03d" % ((population["households"] as Array).size() + 1)
	while _hh_exists(hid):
		hid += "b"
	var fam := _migration.family(seed, job, clock.day())
	var h := {"id": hid, "kind": "family" if fam.size() > 1 else "single", "members": [], "home": unit.get_slice("#", 0), "unit": int(unit.get_slice("#", 1)), "renter": true, "arrived": clock.day()}
	var surname := ""
	var made: Array = []
	for f: Dictionary in fam:
		var p: Dictionary = _gen.newcomer(population["people"], int(f["age"]), str(f["gender"]), surname if f["role"] == "child" else "", str(f["job"]), seed, made.size())
		if f["role"] == "head":
			surname = p["surname"]
		p["household"] = hid
		p["home"] = h["home"]
		p["unit"] = h["unit"]
		if f["role"] == "head":
			p["hired_day"] = clock.day()
		made.append(p)
	if made.size() > 1:
		made[0]["partner"] = made[1]["id"]
		made[1]["partner"] = made[0]["id"]
		for i in range(2, made.size()):
			made[i]["parents"] = [made[0]["id"], made[1]["id"]]
			made[i]["surname"] = surname
	for p: Dictionary in made:
		(population["people"] as Array).append(p)
		people_by_id[p["id"]] = p
		(h["members"] as Array).append(p["id"])
	(population["households"] as Array).append(h)
	var bring := _vmoney.wage(_job_def(job)) * int(_migration.data["savings_weeks"])
	economy = Purse.endow(economy, hid, 0, clock.day())
	var r := _purse.pay(economy, Business.OUTSIDE, hid, bring, "risparmi portati da fuori", clock.day(), 0)
	if r["ok"]:
		economy = r["state"]
	Log.info("World", "migrazioni: arriva la famiglia %s (%d persone) per il posto di %s" % [hid, made.size(), job])
	return hid


func _hh_exists(id: String) -> bool:
	for h: Dictionary in population["households"]:
		if h["id"] == id:
			return true
	return false


## Export and tourists bring money from outside (D-089).
func _trade_week() -> void:
	if _trade.data.is_empty() or economy.is_empty():
		return
	var cpi := _market.cpi(market) if not _market.data.is_empty() else 1.0
	var seed := int(population.get("seed", 0))
	var f := _span_passed / 7.0
	var ex := _trade.export_week(_trade.carriers(living()), cpi, seed, clock.day(), f)
	tourists_week = _trade.tourists(Trade.month_of(Calendar.date_of(clock.day())), cpi, seed, clock.day(), f * _weather.tourist_factor(seed, Calendar.date_of(clock.day()), _span_passed) * (1.0 + _bonds.effect(bonds, "tourists")))
	if ex.has("cantina"):  # a good or a bad vintage (D-148)
		ex["cantina"] = int(int(ex["cantina"]) * _weather.harvest(seed, Calendar.date_of(clock.day())))
	var tour := _trade.tourist_spend(tourists_week, cpi)
	var total := 0
	for part: Dictionary in [ex, tour]:
		for acc: String in part:
			var r := _purse.pay(economy, Business.OUTSIDE, acc, int(part[acc]), "export" if part == ex else "turisti", clock.day(), 0)
			if r["ok"]:
				economy = r["state"]
				total += int(part[acc])
				var bought := int(int(part[acc]) * _vmoney.supply(acc))
				_book_till(acc, int(part[acc]), bought)
				_vat(acc, int(part[acc]) - bought)
				economy = _purse.pay(economy, acc, Business.OUTSIDE, bought, "materie prime", clock.day(), 0)["state"]
	total += _client_fees(seed, f)
	_town_fees(cpi, f)
	Log.info("World", "da fuori: %s (export, clienti e %d turisti)" % [Purse.money(total), tourists_week])
	_short_lets()


## D-111: outside clients pay the employers of professionals and local media.
## The player counts when they hold one of those jobs. Returns the total.
func _client_fees(seed: int, f: float) -> int:
	var staff := living()
	var mine := str(work_state.get("job", ""))
	if mine.begins_with("vac:"):
		staff = staff + [{"id": PLAYER_ID, "job": mine.substr(4), "status": "worker"}]
	var fees := _trade.client_fees(staff, seed, clock.day(), f)
	var total := 0
	for j: Dictionary in _gen.jobs_cat["jobs"]:
		if not fees.has(j["id"]):
			continue
		var r := _purse.pay(economy, Business.OUTSIDE, _vmoney.payer_for(j), int(fees[j["id"]]), "clienti di fuori", clock.day(), 0)
		if r["ok"]:
			economy = r["state"]
			total += int(fees[j["id"]])
			_book(j["id"], int(fees[j["id"]]), 0)
	return total


var lodgings: Array = []  # dwellings let to tourists this week (D-096)


## D-096: tourists rent free dwellings; owners get paid.
func _short_lets() -> void:
	lodgings = []
	if not _trade.data.has("lodging") or home_rent <= 0.0:
		return
	var live := _live_households()
	var free: Array = _free_homes(live)
	free.sort()
	var res := _trade.lodging(tourists_week, free, home_rent)
	var owners: Array = []
	for h: Dictionary in _housed(live):
		if not _pays_rent(h):
			owners.append(str(h["id"]))
	owners.sort()
	var seed := int(population.get("seed", 0))
	var to_player := 0
	for k: String in res["booked"]:
		var who := Purse.PLAYER if owned_units.has(k) else Trade.owner_of(k, owners, seed)
		var r := _purse.pay(economy, Business.OUTSIDE, who, int(res["price"]), "affitto breve ai turisti", clock.day(), 0)
		if r["ok"]:
			economy = r["state"]
			_notary_fee(who, int(int(res["price"]) * float(_housing.data["lease"]["short_share"])), "notaio: affitto breve")
			if who == Purse.PLAYER:
				to_player += int(res["price"])
	lodgings = res["booked"]
	Log.info("World", "affitti brevi: %d case ai turisti a %s la settimana" % [lodgings.size(), Purse.money(int(res["price"]))])
	if to_player > 0:
		_message_cell = player_cell()
		_hud.show_message("Affitti brevi", "I turisti hanno dormito nei tuoi appartamenti: incassi %s." % Purse.money(to_player))


## Tenants pay the week's rent, set by the housing market (D-082).
func _housing_week() -> void:
	if _housing.data.is_empty() or economy.is_empty():
		return
	var live := _live_households()
	home_rent = _rent_now(live)
	var cents := int(round(home_rent * _span_passed / 7.0))
	var late := 0
	for h: Dictionary in population["households"]:
		if not live.has(h["id"]) or not _pays_rent(h):
			continue
		var key := "%s#%d" % [h.get("home", ""), int(h.get("unit", -1))]
		var r := _purse.pay(economy, h["id"], Purse.PLAYER if owned_units.has(key) else Business.OUTSIDE, cents, "affitto di casa", clock.day(), 0)
		economy = r["state"]
		_lease_fee(h, key)
		if r["ok"]:
			arrears.erase(h["id"])
		else:
			arrears[h["id"]] = int(arrears.get(h["id"], 0)) + 1
			late += 1
			if _housing.evicts(int(arrears[h["id"]])):
				_evict(h)
	Log.info("World", "case: affitto %s a settimana, %d famiglie in ritardo" % [Purse.money(int(home_rent)), late])
	_guests_follow(live)
	_guests_return(live)


## This week's rent, from the last one.
func _rent_now(live: Dictionary) -> float:
	return _housing.week(home_rent, live.size(), _dwellings(), int(population.get("seed", 0)), clock.day())


func _dwellings() -> int:
	var dwellings := 0
	for h: Dictionary in _gen.pop_cat["homes"]:
		dwellings += int(h["units"])
	return dwellings


## D-187: {household: cents} to keep for the home before spending on anything
## but food and bills. Tenants keep this week's rent and the next, as care and
## repairs are paid in between; guests whose wages allow a home keep the deposit
## and the first rent. Who has debts also keeps this week's instalments and the
## next. Who cannot pay is evicted, or loses the home, as before.
func _home_first() -> Dictionary:
	var out := {}
	if _housing.data.is_empty() or economy.is_empty():
		return out
	var live := _live_households()
	var rent := _rent_now(live)
	var cents := int(round(rent * _span_passed / 7.0))
	var m: Dictionary = _housing.data["market"]
	var owed := _owed_soon()
	for h: Dictionary in population["households"]:
		var id: String = h["id"]
		if not live.has(id):
			continue
		var keep := int(owed.get(id, 0))
		if _pays_rent(h):
			keep += cents * 2
		elif str(h.get("guest_of", "")) != "" and _household_income(h) >= rent * float(m["return_income"]):
			keep += ceili(rent * float(m["deposit_weeks"])) + cents
		if keep > 0:
			out[id] = keep
	return out


## {household: cents} of the instalments asked this week and the next: loans,
## mortgages, and the mortgages of kept homes, paid where their owner lives.
func _owed_soon() -> Dictionary:
	var out := {}
	var add := func(id: String, debt: Dictionary) -> void:
		out[id] = int(out.get(id, 0)) + int(debt["instalment"]) * mini(2, int(debt["left"]))
	for id: String in npc_loans:
		add.call(id, npc_loans[id])
	var kept := {}
	for h: Dictionary in _kept_homes():
		kept[h["id"]] = str(people_by_id[h["owner"]]["household"])
	for id: String in mortgages:
		add.call(str(kept.get(id, id)), mortgages[id])
	return out


## Households with a home of their own (not guests), living in town.
func _housed(live: Dictionary) -> Array:
	return (population["households"] as Array).filter(func(h: Dictionary) -> bool:
		return live.has(h["id"]) and str(h.get("guest_of", "")) == "")


## D-084: an evicted household that can afford it rents a free dwelling again,
## the player's first.
func _guests_return(live: Dictionary) -> void:
	for h: Dictionary in population["households"]:
		if not live.has(h["id"]) or str(h.get("guest_of", "")) == "":
			continue
		if not _housing.can_return(_household_income(h), Purse.balance(economy, h["id"]), home_rent):
			continue
		var free := _free_homes(live)
		if free.is_empty():
			return
		var pick: String = free[0]
		for k: String in free:
			if owned_units.has(k):
				pick = k
				break
		h.erase("guest_of")
		h["home"] = pick.get_slice("#", 0)
		h["unit"] = int(pick.get_slice("#", 1))
		for m: String in h.get("members", []):
			if people_by_id.has(m):
				people_by_id[m]["home"] = h["home"]
				people_by_id[m]["unit"] = h["unit"]
		Log.info("World", "case: la famiglia %s torna in affitto in %s" % [h["id"], pick])


func _live_households() -> Dictionary:
	var live := {}
	for p: Dictionary in living():
		live[str(p.get("household", ""))] = true
	return live


## A free dwelling the player does not own yet, "" if none.
func _for_sale() -> String:
	for k: String in _free_homes(_live_households()):
		if not owned_units.has(k):
			return k
	return ""


func _pays_rent(h: Dictionary) -> bool:
	return str(h.get("guest_of", "")) == "" and not h.get("with_player", false) and _housing.renter(h, int(population.get("seed", 0)))


## D-083: a tenant too far behind loses the home: a relative's household takes
## it in, else the parish. Arrears are written off.
func _evict(h: Dictionary) -> void:
	_lodge(h)
	arrears.erase(h["id"])
	Log.info("World", "sfratto: la famiglia %s va da %s" % [h["id"], h["guest_of"]])


## Guests of households that left, died, became guests or moved: they follow
## the host to its home, else go to another relative with a home, else to the
## parish. Guests never host, so there are no chains.
func _guests_follow(live: Dictionary) -> void:
	for h: Dictionary in population["households"]:
		var host_id := str(h.get("guest_of", ""))
		if not live.has(h["id"]) or host_id == "" or host_id == "parrocchia":
			continue
		var host := _household(host_id)
		if live.has(host_id) and not host.get("moved_away", false) and str(host.get("guest_of", "")) == "":
			if str(h["home"]) != str(host["home"]) or int(h.get("unit", -1)) != int(host.get("unit", -1)):
				_lodge(h, host_id)
				Log.info("World", "case: la famiglia %s segue %s" % [h["id"], host_id])
			continue
		h.erase("guest_of")
		_lodge(h)
		Log.info("World", "case: la famiglia %s non sta piu' da %s, va da %s" % [h["id"], host_id, h["guest_of"]])


## Makes `h` a guest of `host`; without one, of a relative with a home of its
## own, else of the parish.
func _lodge(h: Dictionary, host: String = "") -> void:
	if host == "":
		host = Housing.shelter(h, (population["households"] as Array).filter(func(o: Dictionary) -> bool: return not o.get("with_player", false)), people_by_id, Lifecycle.close_family)  # never at the player's
	var home := "bld_chiesa"
	var unit := -1
	if host != "":
		for o: Dictionary in population["households"]:
			if o["id"] == host:
				home = str(o["home"])
				unit = int(o.get("unit", -1))
	h["guest_of"] = host if host != "" else "parrocchia"
	h["home"] = home
	h["unit"] = unit
	for m: String in h.get("members", []):
		if people_by_id.has(m):
			people_by_id[m]["home"] = home
			people_by_id[m]["unit"] = unit


## Members' wages this week, cents.
func _household_income(h: Dictionary) -> int:
	var jobs := {}
	for j: Dictionary in _gen.jobs_cat["jobs"]:
		jobs[j["id"]] = j
	var out := 0
	for m: String in h.get("members", []):
		var p: Dictionary = people_by_id.get(m, {})
		if not p.is_empty() and Lifecycle.is_alive(p) and p.get("status", "") == "worker" and jobs.has(p.get("job", "")):
			out += _vmoney.wage(jobs[p["job"]])
	return out


## D-083: households pay their instalments, default, or borrow when short.
func _npc_credit_week() -> void:
	if _credit.data.is_empty() or economy.is_empty() or not _credit.data.has("npc"):
		return
	var live := {}
	for p: Dictionary in living():
		live[str(p.get("household", ""))] = true
	var y := _credit.personal_rate(_loan_rate())
	var opened := 0
	for h: Dictionary in population["households"]:
		var id: String = h["id"]
		if not live.has(id):
			npc_loans.erase(id)
			continue
		if npc_loans.has(id):
			var r := _purse.pay(economy, id, BANK, int(npc_loans[id]["instalment"]), "rata del prestito", clock.day(), 0)
			economy = r["state"]
			if r["ok"]:
				_bank_profit += Credit.interest(npc_loans[id])
			var l := Credit.after(npc_loans[id], r["ok"])
			if _credit.blocked(l):
				_seize_household(h, l)
				bad_credit[id] = true
				l = {}
			if l.is_empty():
				npc_loans.erase(id)
			else:
				npc_loans[id] = l
			continue
		if bad_credit.has(id):
			continue
		var costs := int(_credit.data["npc"]["bills_ref"]) + (int(home_rent) if _pays_rent(h) else 0) + _instalments(id)
		if not _credit.npc_needs(Purse.balance(economy, id), costs):
			continue
		var amount := _credit.npc_amount(_household_income(h), y)
		if amount <= 0:
			continue
		if not _credit.bank_can(Purse.balance(economy, BANK), amount):
			continue
		var r2 := _purse.pay(economy, BANK, id, amount, "prestito", clock.day(), 0)
		if r2["ok"]:
			economy = r2["state"]
			npc_loans[id] = _credit.open(amount, y, clock.day())
			opened += 1
	if opened > 0:
		Log.info("World", "banca: %d nuovi prestiti alle famiglie, %d aperti" % [opened, npc_loans.size()])


## Money lent in town and households' deposits, for the interest rate.
func _loan_rate() -> float:
	var m := _credit_market()
	return _credit.rate(int(m["lent"]), int(m["deposits"]))


## What makes the market rate now: {lent, deposits} (D-082, D-084).
func _credit_market() -> Dictionary:
	var deposits := 0
	for h: Dictionary in population["households"]:
		deposits += maxi(0, Purse.balance(economy, h["id"]))
	deposits += maxi(0, Purse.balance(economy, BANK))
	var lent := Credit.owed(loan)
	for k: String in npc_loans:
		lent += Credit.owed(npc_loans[k])
	return {"lent": lent, "deposits": deposits}


## P6: the bank manager on the rate shown (the mortgage rate if `homes`, else
## the personal rate), and on rents if `homes`.
func _bank_explain(homes: bool) -> String:
	var m := _credit_market()
	var lines: Array = [_credit.explain(int(m["lent"]), int(m["deposits"]), "mortgage" if homes else "loans")]
	if homes:
		lines.append(_housing.explain(home_rent, _live_households().size(), _dwellings(), int(population.get("seed", 0)), clock.day()))
	var out := ""
	for l: String in lines:
		if l != "":
			out += "\n" + l
	return out


## The player's weekly wage now, 0 without a job.
func _weekly_income() -> int:
	if work_state.get("job", "") == "" or not _work.offers.has(work_state["job"]):
		return 0
	return _offer_pay(_work.offers[work_state["job"]])


func open_bank() -> void:
	_message_cell = player_cell()
	if not _someone_here("bank_manager"):
		_hud.show_message("Banca", "Lo sportello è chiuso: il direttore non c'è.")
		return
	var options: Array = [{"id": "loans", "label": "Prestiti"}]
	if _housing.data.has("market") and home_rent > 0.0:
		options.append({"id": "homes", "label": "Case e mutui"})
	if _estate()["stock"].any(func(s: Dictionary) -> bool: return s["kind"] == "home"):
		options.append({"id": "stock", "label": "Case pignorate in vendita"})
	var due := _fines_total()
	if int(due["count"]) > 0:
		options.push_front({"id": "fines", "label": "Paga le multe: %s
Più %s di commissione" % [Purse.money(int(due["cents"])), Purse.money(int(due["fee"]))]})
	_ask("bank", "Banca", "Il direttore ti ascolta." if int(due["count"]) == 0 else "Multe da pagare: %d." % int(due["count"]), options)


func _bank_loans() -> void:
	var y := _credit.personal_rate(_loan_rate())
	var text := "Tasso %.1f%% l'anno, %d rate settimanali." % [y * 100.0, int(_credit.data["weeks"])]
	var why := _bank_explain(false)
	var options: Array = []
	if not loan.is_empty():
		text = "Rata %s, mancano %d settimane." % [Purse.money(int(loan["instalment"])), int(loan["left"])]
		options.append({"id": "payoff", "label": "Estingui ora: %s" % Purse.money(_payoff())})
	else:
		for a in _credit.data["amounts"]:
			options.append({"id": str(a), "label": "Chiedi %s
Rata %s a settimana" % [Purse.money(int(a)), Purse.money(Credit.instalment(int(a), y, int(_credit.data["weeks"])))]})
	text += why
	_ask("bank", "Prestiti", text, options)


func _bank_homes() -> void:
	var hp := _housing.price(home_rent, _loan_rate())
	var text := "Affitto: %s a settimana. Case tue: %d." % [Purse.money(int(home_rent)), owned_units.size()]
	for k: String in owned_units:
		text += "\n%s%s" % [_address(k), " (ci abiti)" if k == residence["home"] else ""]
	var options: Array = []
	for mine: String in _player_mortgages():
		text += "\nMutuo su %s: rata %s, mancano %d settimane." % [_address(mine), Purse.money(int(mortgages[mine]["instalment"])), int(mortgages[mine]["left"])]
		options.append({"id": "mpay:" + mine, "label": "Estingui il mutuo di %s: %s" % [_unit_name(mine), Purse.money(Credit.payoff(mortgages[mine]))]})
	var heirs := _heritage_counter()
	text += heirs["text"]
	options.append_array(heirs["options"])
	if _for_sale() != "":
		text += "\nIn vendita: %s." % _address(_for_sale())
		if true:
			var mt := _credit.mortgage_terms(hp, _mortgage_rate())
			text += "
Mutuo al %.1f%% l'anno, %d anni." % [_mortgage_rate() * 100.0, int(_credit.data["mortgage"]["weeks"]) / 52]
			options.append({"id": "mortgage", "label": "Compra con il mutuo
Acconto %s, rata %s" % [Purse.money(int(mt["down"])), Purse.money(int(mt["instalment"]))]})
		options.append({"id": "buy", "label": "Compra in contanti: %s" % Purse.money(hp)})
	if not owned_units.is_empty():
		options.append({"id": "sell", "label": "Vendi %s: %s" % [_unit_name(_flat_to_sell()), Purse.money(int(hp * float(_housing.data["market"]["sell_share"])))]})
	var why := _bank_explain(true)
	if options.is_empty():
		_hud.show_message("Case e mutui", "Oggi non ci sono appartamenti liberi." + why)
		return
	_ask("bank", "Case e mutui", text + why, options)


func _payoff() -> int:
	return Credit.payoff(loan)


## The flat the player is paying a mortgage on, "" if none.
func _player_mortgage() -> String:
	for k: String in mortgages:
		if k.contains("#"):
			return k
	return ""


## Every flat the player pays a mortgage on (marriage ch. 2, C3: more than one).
func _player_mortgages() -> Array:
	return mortgages.keys().filter(func(k: String) -> bool: return k.contains("#"))


## The instalments the bank counts for the player (C3): the loan, every
## mortgage, their part of the open successions and of the homes where heirs
## live (paid by that family, but the player answers for their share).
func _player_commitments() -> int:
	var out := int(loan.get("instalment", 0))
	for k: String in _player_mortgages():
		out += int(mortgages[k]["instalment"])
	for key: String in successions:
		var m: Dictionary = successions[key].get("mortgage", {})
		if not m.is_empty():
			out += int(_split_cents(int(m["instalment"]), successions[key]).get(Purse.PLAYER, 0))
	for hid: String in player_shares:
		var m: Dictionary = mortgages.get(hid, {})
		if not m.is_empty():
			out += int(m["instalment"]) * int(player_shares[hid]["n"]) / int(player_shares[hid]["d"])
	return out


## The data of succession.json (marriage chapter 2), read once.
func _succ() -> Dictionary:
	if _succ_data.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/definitions/economy/succession.json"))
		_succ_data = d if typeof(d) == TYPE_DICTIONARY else {"spouse_share": {}, "texts": {}}
	return _succ_data


func _succ_text(key: String, args := {}) -> String:
	return str(_succ()["texts"].get(key, "")).format(args)


## Coheirs (D4): an heir alive, in town or moved away. Leaving town is not a death.
func _heir_alive(o: Dictionary) -> bool:
	return Lifecycle.is_alive(o) or (o.get("moved_away", false) and not o.get("tourist", false))


## The heirs of `id` by law, one by one (D1): children, else parents (the
## player too), else brothers and sisters (art. 581-583), wherever they live.
## The player is never an heir unless a parent. With `state`, "fuori" when none.
func _law_heirs(id: String, state := false) -> Array:
	var p: Dictionary = people_by_id[id]
	var mine := Kinship.official_parents(p)
	var children: Array = []
	var siblings: Array = []
	var parents: Array = []
	for o: Dictionary in people_by_id.values():
		if not _heir_alive(o) or o["id"] == id:
			continue
		var of := Kinship.official_parents(o)
		if of.has(id):
			children.append(o["id"])
		elif of.any(func(x: String) -> bool: return mine.has(x)):
			siblings.append(o["id"])
	for par: String in mine:
		if people_by_id.has(par) and _heir_alive(people_by_id[par]):
			parents.append(par)
		elif par == Purse.PLAYER and state:
			parents.append(Purse.PLAYER)
	for group: Array in [children, parents, siblings]:
		if not group.is_empty():
			group.sort()
			return group
	return [Business.OUTSIDE] if state else []


## The co-heirs of `id` beside the spouse, person by person (D1, D4).
func _coheirs(id: String) -> Array:
	return _law_heirs(id)


## The spouse's share of `id`'s estate, [numerator, denominator].
func _spouse_share(id: String) -> Array:
	var sh: Dictionary = _succ()["spouse_share"]
	var kids := 0
	for o: Dictionary in people_by_id.values():
		if _heir_alive(o) and o["id"] != id and Kinship.official_parents(o).has(id):
			kids += 1
	var key := "one_child" if kids == 1 else "children" if kids > 1 else "relatives" if not _coheirs(id).is_empty() else "alone"
	var q: Array = sh.get(key, [1, 1])
	return [int(q[0]), int(q[1])]


## E1: the estate of `id` is the household balance after the funeral divided
## by its adults, the deceased included; the player gets their share of it
## now, so the funeral is still paid in full, and each heir who left town
## gets their own (D4). Returns the line for the news.
func _spouse_estate(id: String) -> String:
	var p: Dictionary = people_by_id[id]
	var hh := str(p.get("household", ""))
	if economy.is_empty() or not (economy["accounts"] as Dictionary).has(hh) or _funerals.data.is_empty():
		return ""
	var left := Purse.balance(economy, hh)
	left -= mini(int(_funerals.data["cost"]), maxi(0, left))
	left -= mini(int(_funerals.data["offering"]), maxi(0, left))
	var adults := 1
	for m: String in _household(hh).get("members", []):
		if m != id and people_by_id.has(m) and Lifecycle.is_alive(people_by_id[m]) and int(people_by_id[m]["age"]) >= 18:
			adults += 1
	var q := _spouse_share(id)
	var part := maxi(0, left) / adults
	var cut := part * int(q[0]) / int(q[1])
	# D4: the rest of her part is shared per head by her heirs by law; those
	# who left town take theirs now, out of town. Those still here keep theirs
	# in the household, as the funeral settles it.
	var heirs := _law_heirs(id)
	if not heirs.is_empty() and part > cut:
		var each := (part - cut) / heirs.size()
		for k: String in heirs:
			if each > 0 and not Lifecycle.is_alive(people_by_id[k]):
				economy = _purse.pay(economy, hh, Business.OUTSIDE, each, "eredità", clock.day(), 0)["state"]
	if cut <= 0:
		return ""
	economy = _purse.pay(economy, hh, Purse.PLAYER, cut, "eredità", clock.day(), 0)["state"]
	return _succ_text("inherited", {"name": p["first_name"], "money": Purse.money(cut)})


## Does the household `h` own the dwelling it stands for?
func _owns_dwelling(h: Dictionary) -> bool:
	return not h.is_empty() and _housing.data.has("market") and str(h.get("guest_of", "")) == "" and not h.get("with_player", false) \
		and int(h.get("unit", -1)) >= 0 and not owned_units.has("%s#%d" % [h.get("home", ""), int(h.get("unit", -1))]) \
		and not _housing.renter(h, int(population.get("seed", 0))) and not successions.has("%s#%d" % [h.get("home", ""), int(h.get("unit", -1))])


func _alive_in(h: Dictionary) -> bool:
	return (h.get("members", []) as Array).any(func(m: String) -> bool: return people_by_id.has(m) and Lifecycle.is_alive(people_by_id[m]))


## M3, C2: the home of the player's spouse `id` who has just died. With heirs
## living there it stays theirs and only the player's share is recorded; an
## empty one (theirs, or kept by D-185) is inherited. Returns the news line.
func _spouse_home(id: String) -> String:
	var out := PackedStringArray()
	var q := _spouse_share(id)
	var name: String = people_by_id[id]["first_name"]
	var own := _household(str(people_by_id[id].get("household", "")))
	if _owns_dwelling(own) and _alive_in(own):
		player_shares[own["id"]] = {"n": int(q[0]), "d": int(q[1]), "of": id}
		out.append(_succ_text("home_share", {"name": name}))
	elif _owns_dwelling(own):
		out.append(_inherit_empty(own, id, q))
	for h: Dictionary in population["households"]:
		if str(h.get("owner", "")) == id and h != own and not _alive_in(h) and not owned_units.has("%s#%d" % [h.get("home", ""), int(h.get("unit", -1))]):
			out.append(_inherit_empty(h, id, q))
	return " ".join(out).strip_edges()


## An empty home of `id` passes to the player alone, with its mortgage, or
## opens a succession with the other heirs (E2). `q` is the player's share.
func _inherit_empty(h: Dictionary, id: String, q: Array) -> String:
	var key := "%s#%d" % [h["home"], int(h["unit"])]
	var others := _coheirs(id)
	var m: Dictionary = mortgages.get(h["id"], {})
	mortgages.erase(h["id"])
	h.erase("owner")
	var name: String = people_by_id[id]["first_name"]
	if others.is_empty() or int(q[0]) >= int(q[1]):
		owned_units[key] = true
		if not m.is_empty():
			mortgages[key] = m
		return _succ_text("home_all", {"name": name, "debt": _succ_text("home_debt") if not m.is_empty() else ""})
	var parts := {Purse.PLAYER: int(q[0]) * others.size()}
	for o: String in others:
		parts[o] = int(parts.get(o, 0)) + int(q[1]) - int(q[0])
	successions[key] = {"of": id, "hh": h["id"], "parts": parts, "total": int(q[1]) * others.size(), "mortgage": m, "day": clock.day()}
	return _succ_text("home_open", {"name": name})


## `cents` split by the shares of succession `s`; the rest of the division
## goes to the player, so nothing is lost.
func _split_cents(cents: int, s: Dictionary) -> Dictionary:
	var out := {}
	var given := 0
	for acc: String in s["parts"]:
		var c := cents * int(s["parts"][acc]) / int(s["total"])
		out[acc] = c
		given += c
	out[Purse.PLAYER] = int(out.get(Purse.PLAYER, 0)) + cents - given
	return out


## Coheirs: the account that pays for heir `k` this week: the player, the
## State, the household the person lives in now (D2: a fostered minor's host),
## "" for who has no account in town (moved away), or an old save's household.
func _heir_account(k: String) -> String:
	if k == Purse.PLAYER or k == Business.OUTSIDE:
		return k
	if people_by_id.has(k):
		var p: Dictionary = people_by_id[k]
		return str(p.get("household", "")) if Lifecycle.is_alive(p) else ""
	return k


## Where heir `k`'s part of a sale goes: who has no account in town gets it out of town.
func _payout_account(k: String) -> String:
	var acc := _heir_account(k)
	return Business.OUTSIDE if acc == "" else acc


func _heir_name(k: String) -> String:
	if k == Purse.PLAYER:
		return "tu"
	return str(people_by_id[k]["first_name"]) if people_by_id.has(k) else "un erede"


func _succ_sum(d: Dictionary) -> int:
	var t := 0
	for k: String in d:
		t += int(d[k])
	return t


## `cents` split by `weights` {key: n}; the rest of the division goes to the
## player when among them, else to the first key, so nothing is lost.
func _split_by(cents: int, weights: Dictionary) -> Dictionary:
	var out := {}
	var keys: Array = weights.keys()
	keys.sort()
	var total := 0
	for k: String in keys:
		total += int(weights[k])
	if keys.is_empty() or total <= 0:
		return out
	var given := 0
	for k: String in keys:
		out[k] = cents * int(weights[k]) / total
		given += int(out[k])
	var rest: String = Purse.PLAYER if out.has(Purse.PLAYER) else str(keys[0])
	out[rest] = int(out[rest]) + cents - given
	return out


## The arrears of an open succession reach max_missed whole instalments (the
## last one known when the mortgage is over): the bank may take the home.
func _succ_limit(s: Dictionary) -> int:
	var m: Dictionary = s.get("mortgage", {})
	var inst := int(m["instalment"]) if not m.is_empty() else int(s.get("last", 0))
	return int(_credit.data["max_missed"]) * inst


## The weekly instalment of every open succession: each heir pays their own
## share from the account they live on now; who cannot, owes it as arrears in
## their name, and does not hold back who pays (coheirs, E1: no interest). The
## mortgage moves on each week, its missing part is in the arrears, never in
## both. The branch keeps its margin out of what came in and sends the rest to
## the head office. The bank takes the whole home when the uncovered arrears
## reach max_missed whole instalments (art. 754). Returns news lines.
func _successions_week() -> PackedStringArray:
	var out := PackedStringArray()
	for key: String in successions.keys():
		var s: Dictionary = successions[key]
		var m: Dictionary = s.get("mortgage", {})
		var due: Dictionary = s.get("arrears", {})
		var dead := _heir_name(str(s.get("of", "")))
		if not m.is_empty():
			var parts := _split_cents(int(m["instalment"]), s)
			var got := 0
			for k: String in parts:
				var c := int(parts[k])
				if c <= 0:
					continue
				var acc := _heir_account(k)
				if acc != "" and Purse.balance(economy, acc) >= c:
					economy = _purse.pay(economy, acc, BANK, c, "rata del mutuo della casa ereditata", clock.day(), 0)["state"]
					got += c
				else:
					if int(due.get(k, 0)) == 0 and k != Purse.PLAYER:
						out.append(_succ_text("late", {"name": _heir_name(k), "dead": dead}))
					due[k] = int(due.get(k, 0)) + c
			var kept := mini(_credit.margin(m), got)
			_bank_profit += kept
			if got > kept:
				economy = _purse.pay(economy, BANK, Business.OUTSIDE, got - kept, "mutuo alla sede centrale", clock.day(), 0)["state"]
			s["last"] = int(m["instalment"])
			s["mortgage"] = Credit.after(m, true)
		s["arrears"] = due
		var open := _succ_sum(due)
		var limit := _succ_limit(s)
		if limit > 0 and open >= limit:
			out.append(_succ_text("seized", {"money": Purse.money(_close_succession(key, true))}))
		elif limit > 0 and open >= limit - limit / int(_credit.data["max_missed"]):
			if not s.get("warned", false):
				out.append(_succ_text("warning", {"money": Purse.money(limit - open), "dead": dead}))
			s["warned"] = true
		else:
			s.erase("warned")
	return out


## Coheirs (E2): the parts of `gross` (price less the mortgage still owed and
## the lawyer) for each heir of succession `s`. The bank has already been paid
## in full out of the price, the uncovered arrears too, once: here they are
## only charged to their debtor, then the player gets back what they covered,
## within what is left of the debtor's part, the rest of it lost. What a
## debtor's part cannot bear was paid by the others through the bank and is
## split among them by shares. With less than the arrears: a sale makes each
## heir pay their own arrears and their share of the loss, credits lost; a
## seizure never leaves debt. The parts add up to gross less the arrears.
func _divide(gross: int, s: Dictionary, seized: bool) -> Dictionary:
	var due: Dictionary = s.get("arrears", {})
	var cov: Dictionary = s.get("covered", {})
	var sh := _split_cents(absi(gross), s)
	var out := {}
	for k: String in sh:
		out[k] = int(sh[k]) * (1 if gross >= 0 else -1) - int(due.get(k, 0))
	if gross - _succ_sum(due) < 0:
		if seized:
			for k: String in out:
				out[k] = 0
		return out
	var short := 0
	var others := {}
	for k: String in out:
		if int(out[k]) < 0:
			short -= int(out[k])
			out[k] = 0
		elif int(due.get(k, 0)) == 0 or int(out[k]) > 0:
			others[k] = int(s["parts"][k])
	for k: String in out:
		if int(out[k]) == 0 and int(due.get(k, 0)) > 0:
			others.erase(k)
	var cut := _split_by(short, others)
	for k: String in cut:
		out[k] = int(out[k]) - int(cut[k])
	for k: String in cov:
		if not out.has(k) or k == Purse.PLAYER:
			continue
		var back := mini(int(cov[k]), maxi(0, int(out[k])))
		out[k] = int(out[k]) - back
		out[Purse.PLAYER] = int(out.get(Purse.PLAYER, 0)) + back
	return out


## The home of succession `key` is sold (by the heirs, or seized by the bank):
## the mortgage, the arrears and the lawyer are paid out of the price, then
## each heir gets their part (_divide). Returns the player's part.
func _close_succession(key: String, seized: bool) -> int:
	var s: Dictionary = successions[key]
	var m: Dictionary = s.get("mortgage", {})
	var debt := Credit.payoff(m) if not m.is_empty() else 0
	var price := int(_housing.price(home_rent, _loan_rate()) * float(_housing.data["market"]["sell_share"]))
	var fee := 0
	if seized:
		fee = mini(_seize_fee(debt), maxi(0, price - debt - _succ_sum(s.get("arrears", {}))))
		if fee > 0:
			economy = _purse.pay(economy, Business.OUTSIDE, _lawyer_account(), fee, "avvocato: pignoramento", clock.day(), 0)["state"]
	var parts := _divide(price - debt - fee, s, seized)
	for k: String in parts:
		var c := int(parts[k])
		var acc := _payout_account(k)
		if c > 0:
			economy = _purse.pay(economy, Business.OUTSIDE, acc, c, "casa ereditata venduta", clock.day(), 0)["state"]
		elif c < 0:
			economy = _purse.pay(economy, acc, Business.OUTSIDE, -c, "debito della casa ereditata", clock.day(), 0, true)["state"]
	successions.erase(key)
	return int(parts.get(Purse.PLAYER, 0))


## The bank counter: open successions and the shares of homes where heirs live.
## For each succession: the heirs, their shares, who pays and who does not,
## the arrears, what the player covered, how far the bank's limit is.
func _heritage_counter() -> Dictionary:
	var text := ""
	var options: Array = []
	var hp := _housing.price(home_rent, _loan_rate())
	for key: String in successions:
		var s: Dictionary = successions[key]
		var m: Dictionary = s.get("mortgage", {})
		var due: Dictionary = s.get("arrears", {})
		var debt := Credit.payoff(m) if not m.is_empty() else 0
		var net := hp - debt - _succ_sum(due)
		var shares := _divide(hp - debt, s, false)
		var cost := _succ_sum(due)
		for k: String in shares:
			if k != Purse.PLAYER:
				cost += maxi(0, int(shares[k]))
		text += "\nEredità in comune: %s. Valore %s, debito %s, netto %s. Tua quota %d/%d: %s; agli altri eredi %s." % [_address(key), Purse.money(hp), Purse.money(debt),
			Purse.money(net), int(s["parts"].get(Purse.PLAYER, 0)), int(s["total"]), Purse.money(int(shares.get(Purse.PLAYER, 0))), Purse.money(cost)]
		if not m.is_empty():
			text += " Tua parte della rata: %s." % Purse.money(int(_split_cents(int(m["instalment"]), s).get(Purse.PLAYER, 0)))
		var who := _heirs_lines(key)
		text += who["text"]
		options.append_array(who["options"])
		if _succ_sum(due) > 0:
			text += " " + _succ_text("limit", {"money": Purse.money(maxi(0, _succ_limit(s) - _succ_sum(due)))})
		if net <= 0:
			text += " " + _succ_text("underwater", {"debt": Purse.money(debt + _succ_sum(due)), "value": Purse.money(hp)})
		else:
			options.append({"id": "sbuy:" + key, "label": "Compra le quote degli altri: %s" % Purse.money(cost)})
		options.append({"id": "ssell:" + key, "label": "Vendi la casa ereditata e dividi"})
	for hid: String in player_shares:
		var h := _household(hid)
		var m: Dictionary = mortgages.get(hid, {})
		var n := int(player_shares[hid]["n"])
		var d := int(player_shares[hid]["d"])
		text += "\nQuota ereditata %d/%d di %s%s: la rata la paga la famiglia che ci vive." % [n, d, _address("%s#%d" % [h.get("home", ""), int(h.get("unit", -1))]),
			"" if m.is_empty() else ", tua parte del debito %s" % Purse.money(Credit.payoff(m) * n / d)]
	return {"text": text, "options": options}


## The counter's lines on each heir of succession `key`: share, who pays and
## who does not, arrears, what the player covered; an option to cover each.
func _heirs_lines(key: String) -> Dictionary:
	var s: Dictionary = successions[key]
	var m: Dictionary = s.get("mortgage", {})
	var due: Dictionary = s.get("arrears", {})
	var cov: Dictionary = s.get("covered", {})
	var text := ""
	var options: Array = []
	var rate := _split_cents(int(m["instalment"]), s) if not m.is_empty() else {}
	var heirs: Array = s["parts"].keys()
	heirs.sort()
	for k: String in heirs:
		if k == Purse.PLAYER:
			continue
		var line := _succ_text("heir", {"name": _heir_name(k), "n": int(s["parts"][k]), "d": int(s["total"])})
		if int(due.get(k, 0)) > 0:
			line += " " + _succ_text("heir_late", {"money": Purse.money(int(due[k]))})
		elif not m.is_empty():
			line += " " + _succ_text("heir_pays", {"money": Purse.money(int(rate.get(k, 0)))})
		if int(cov.get(k, 0)) > 0:
			line += " " + _succ_text("heir_covered", {"money": Purse.money(int(cov[k]))})
		text += "\n" + line
		if int(due.get(k, 0)) > 0:
			options.append({"id": "scov:%s:%s" % [key, k], "label": _succ_text("cover", {"name": _heir_name(k), "money": Purse.money(int(due[k]))})})
	if int(due.get(Purse.PLAYER, 0)) > 0:
		text += "\n" + _succ_text("own_late", {"money": Purse.money(int(due[Purse.PLAYER]))})
		options.append({"id": "scov:%s:%s" % [key, Purse.PLAYER], "label": _succ_text("cover_own", {"money": Purse.money(int(due[Purse.PLAYER]))})})
	return {"text": text, "options": options}


## The player covers the arrears of heir `k` (their own too): the bank sends it
## all to the head office; for another heir it becomes the player's credit.
func _cover_arrears(key: String, k: String) -> void:
	var s: Dictionary = successions[key]
	var due: Dictionary = s.get("arrears", {})
	var c := int(due.get(k, 0))
	if c <= 0:
		return
	if Purse.balance(economy, Purse.PLAYER) < c:
		_hud.show_message("Banca", _succ_text("poor", {"need": Purse.money(c), "have": Purse.money(Purse.balance(economy, Purse.PLAYER))}))
		return
	economy = _purse.pay(economy, Purse.PLAYER, BANK, c, "arretrati della casa ereditata", clock.day(), 0)["state"]
	economy = _purse.pay(economy, BANK, Business.OUTSIDE, c, "mutuo alla sede centrale", clock.day(), 0)["state"]
	due.erase(k)
	s["arrears"] = due
	if k != Purse.PLAYER:
		var cov: Dictionary = s.get("covered", {})
		cov[k] = int(cov.get(k, 0)) + c
		s["covered"] = cov
	if _succ_sum(due) < _succ_limit(s) - _succ_limit(s) / int(_credit.data["max_missed"]):
		s.erase("warned")
	_hud.show_message("Banca", _succ_text("covered", {"name": _heir_name(k), "money": Purse.money(c)}))


## The player's choice on an open succession at the bank counter.
func _heritage_choice(id: String) -> void:
	var key := id.get_slice(":", 1)
	if not successions.has(key):
		return
	var s: Dictionary = successions[key]
	if id.begins_with("ssell:"):
		_hud.show_message("Banca", _succ_text("sold", {"money": Purse.money(_close_succession(key, false))}))
		return
	if id.begins_with("scov:"):
		_cover_arrears(key, id.get_slice(":", 2))
		return
	var m: Dictionary = s.get("mortgage", {})
	var hp := _housing.price(home_rent, _loan_rate())
	var debt := Credit.payoff(m) if not m.is_empty() else 0
	var owed := _succ_sum(s.get("arrears", {}))
	if hp - debt - owed <= 0:
		_hud.show_message("Banca", _succ_text("underwater", {"debt": Purse.money(debt + owed), "value": Purse.money(hp)}))
		return
	if not m.is_empty():
		var mine := int(_split_cents(int(m["instalment"]), s).get(Purse.PLAYER, 0))
		if not _credit.mortgage_fits(int(m["instalment"]), _player_commitments() - mine, _weekly_income()):
			_hud.show_message("Banca", _succ_text("refused", {"rate": Purse.money(int(m["instalment"]))}))
			return
	var shares := _divide(hp - debt, s, false)
	var cost := owed
	for k: String in shares:
		if k != Purse.PLAYER:
			cost += maxi(0, int(shares[k]))
	if Purse.balance(economy, Purse.PLAYER) < cost:
		_hud.show_message("Banca", _succ_text("poor", {"need": Purse.money(cost), "have": Purse.money(Purse.balance(economy, Purse.PLAYER))}))
		return
	if owed > 0:
		economy = _purse.pay(economy, Purse.PLAYER, Business.OUTSIDE, owed, "arretrati della casa ereditata", clock.day(), 0)["state"]
	for k: String in shares:
		var acc := _payout_account(k)
		if k != Purse.PLAYER and int(shares[k]) > 0 and acc != Purse.PLAYER:
			economy = _purse.pay(economy, Purse.PLAYER, acc, int(shares[k]), "quota della casa ereditata", clock.day(), 0)["state"]
	owned_units[key] = true
	if not m.is_empty():
		mortgages[key] = m
	successions.erase(key)
	_hud.show_message("Banca", _succ_text("bought"))


## A family paying for a home the player has a share of lost it to the bank:
## the player gets their share of what was left.
func _share_seized(hid: String, got: int) -> PackedStringArray:
	var out := PackedStringArray()
	if not player_shares.has(hid):
		return out
	var c := got * int(player_shares[hid]["n"]) / int(player_shares[hid]["d"])
	player_shares.erase(hid)
	if c > 0:
		economy = _purse.pay(economy, hid, Purse.PLAYER, c, "quota della casa pignorata", clock.day(), 0)["state"]
		out.append(_succ_text("seized", {"money": Purse.money(c)}))
	return out


## A home the player has a share of is left empty: theirs alone if no other
## heir of the spouse is left, else an open succession. Its mortgage follows.
func _share_home_empties(h: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if not player_shares.has(h["id"]):
		return out
	var sh: Dictionary = player_shares[h["id"]]
	player_shares.erase(h["id"])
	if not people_by_id.has(str(sh["of"])):
		return out
	out.append(_inherit_empty(h, str(sh["of"]), [int(sh["n"]), int(sh["d"])]))
	return out


## A co-heir of an open succession died: their share passes to their own heirs
## by law, wherever they live and whoever is left in their household (D3), to
## the State only with no heir; it never passes to the player unless a parent.
## Their arrears and the player's credit on them follow the share (art. 752);
## a credit on the player themself is cancelled. Moving away is not dying:
## this runs only for a death.
func _shares_follow(id: String) -> void:
	for key: String in successions:
		var s: Dictionary = successions[key]
		var parts: Dictionary = s["parts"]
		if not parts.has(id):
			continue
		var to := _law_heirs(id, true)
		var whole := int(parts[id])
		parts.erase(id)
		for k: String in parts:
			parts[k] = int(parts[k]) * to.size()
		for k: String in to:
			parts[k] = int(parts.get(k, 0)) + whole
		s["total"] = int(s["total"]) * to.size()
		var each := {}
		for k: String in to:
			each[k] = 1
		for book: String in ["arrears", "covered"]:
			var d: Dictionary = s.get(book, {})
			if d.has(id):
				var split := _split_by(int(d[id]), each)
				d.erase(id)
				for k: String in split:
					if int(split[k]) > 0 and not (book == "covered" and k == Purse.PLAYER):
						d[k] = int(d.get(k, 0)) + int(split[k])
				s[book] = d


## Saves from before the coheirs change hold shares by household: each is
## split evenly among the heirs of the deceased who live in it; one with none
## of them stays with the household, as it was.
func _upgrade_successions() -> void:
	for key: String in successions:
		var s: Dictionary = successions[key]
		var parts: Dictionary = s.get("parts", {})
		var of := str(s.get("of", ""))
		var heirs: Array = _law_heirs(of) if people_by_id.has(of) else []
		var fixed := {}
		var total := int(s.get("total", 1))
		for k: String in parts:
			fixed[k] = int(parts[k])
		for k: String in parts.keys():
			if k == Purse.PLAYER or k == Business.OUTSIDE or people_by_id.has(k):
				continue
			var inside: Array = heirs.filter(func(h: String) -> bool: return str(people_by_id[h].get("household", "")) == k)
			if inside.is_empty():
				continue
			var whole := int(fixed[k])
			fixed.erase(k)
			for o: String in fixed:
				fixed[o] = int(fixed[o]) * inside.size()
			total *= inside.size()
			for h: String in inside:
				fixed[h] = int(fixed.get(h, 0)) + whole
		s["parts"] = fixed
		s["total"] = total
		for book: String in ["arrears", "covered"]:
			if typeof(s.get(book)) != TYPE_DICTIONARY:
				s[book] = {}


## The player buys a free flat with a mortgage (D-114).
func _take_mortgage() -> void:
	var k := _for_sale()
	var y := _mortgage_rate()
	var t := _credit.mortgage_terms(_housing.price(home_rent, _loan_rate()), y)
	if k == "":
		return
	if not _rep.data.is_empty() and _rep.refuses_hire(_rep.town(reputation, _alive_ids())):
		_hud.show_message("Banca", "Il direttore scuote la testa: in paese si parla male di te.")
		return
	if not _credit.mortgage_fits(int(t["instalment"]), _player_commitments(), _weekly_income()):
		_hud.show_message("Banca", "Il direttore scuote la testa: %s." % ("senza stipendio niente mutuo" if _weekly_income() <= 0 else "la rata sarebbe troppo alta per il tuo stipendio"))
		return
	if not _charge(Business.OUTSIDE, int(t["down"]), "acconto dell'appartamento"):
		return
	owned_units[k] = true
	mortgages[k] = _credit.open(int(t["amount"]), y, clock.day(), int(_credit.data["mortgage"]["weeks"]))
	_bought(k, "Rata %s a settimana, presa al risveglio: dopo %d rate saltate la banca se lo riprende." % [
		Purse.money(int(t["instalment"])), int(_credit.data["max_missed"])])


func _bank_choice(id: String) -> void:
	_message_cell = player_cell()
	if id == "buy":
		var k := _for_sale()
		var hp := _housing.price(home_rent, _loan_rate())
		if k != "" and _charge(Business.OUTSIDE, hp, "acquisto appartamento"):
			owned_units[k] = true
			_bought(k)
		return
	if id == "loans":
		_bank_loans()
		return
	if id == "homes":
		_bank_homes()
		return
	if id == "stock":
		_bank_stock()
		return
	if id == "fines":
		_pay_fines()
		return
	if id == "mortgage":
		_take_mortgage()
		return
	if id.begins_with("sbuy:") or id.begins_with("ssell:"):
		_heritage_choice(id)
		return
	if id == "mpay" or id.begins_with("mpay:"):
		var mk := id.trim_prefix("mpay:") if id.begins_with("mpay:") else _player_mortgage()
		if mortgages.has(mk) and _charge(Business.OUTSIDE, Credit.payoff(mortgages[mk]), "estinzione mutuo"):
			mortgages.erase(mk)
			_hud.show_message("Banca", "Mutuo estinto: l'appartamento è tutto tuo.")
		return
	if id in ["sell", "sell_home"]:
		var k2 := _flat_to_sell()
		if mortgages.has(k2):
			_hud.show_message("Banca", "Su quell'appartamento c'è un mutuo: prima va estinto.")
			return
		if k2 == residence["home"] and not _with_player().is_empty():
			_hud.show_message("Banca", _courtship.cohabit_text("blocked_sell"))
			return
		if k2 == residence["home"] and id == "sell":
			_ask("bank", "Vendi la casa in cui abiti?", "È l'unico appartamento che puoi vendere: %s. Se lo vendi, torni ad abitare nella tua prima casa." % _unit_name(k2), [{"id": "sell_home", "label": "Vendi la casa"}], "No")
			return
		var got := int(_housing.price(home_rent, _loan_rate()) * float(_housing.data["market"]["sell_share"]))
		var rs := _purse.pay(economy, Business.OUTSIDE, Purse.PLAYER, got, "vendita appartamento", clock.day(), clock.minute_of_day())
		if rs["ok"]:
			economy = rs["state"]
			var after := _lose_flat(k2)
			_firms.check_homes()
			_hud.show_message("Banca", "Appartamento venduto: ti accreditano %s.%s" % [Purse.money(got), after])
		return
	if id == "payoff":
		var cents := _payoff()
		if _charge(BANK, cents, "estinzione prestito"):
			loan = {}
			_hud.show_message("Banca", "Prestito estinto.")
		return
	var amount := int(id)
	var y := _credit.personal_rate(_loan_rate())
	var bad := not _rep.data.is_empty() and _rep.refuses_hire(_rep.town(reputation, _alive_ids()))
	var why := _credit.allowed(amount, y, _weekly_income(), bad, loan)
	if why != "":
		_hud.show_message("Banca", "Il direttore scuote la testa: %s." % why)
		return
	if not _credit.bank_can(Purse.balance(economy, BANK), amount):
		_hud.show_message("Banca", "Il direttore allarga le braccia: in cassa non ci sono abbastanza soldi da prestare.")
		return
	var r := _purse.pay(economy, BANK, Purse.PLAYER, amount, "prestito", clock.day(), clock.minute_of_day())
	if not r["ok"]:
		return
	economy = r["state"]
	loan = _credit.open(amount, y, clock.day())
	Log.info("World", "prestito: %s al %.1f%%" % [Purse.money(amount), y * 100.0])
	_hud.show_message("Banca", "Ti accreditano %s. Rata %s a settimana per %d settimane, presa al risveglio." % [
		Purse.money(amount), Purse.money(int(loan["instalment"])), int(loan["left"])])


## The week's instalment, taken at waking (D-082).
func _loan_week() -> PackedStringArray:
	if loan.is_empty() or economy.is_empty():
		return PackedStringArray()
	var r := _purse.pay(economy, Purse.PLAYER, BANK, int(loan["instalment"]), "rata del prestito", clock.day(), 0)
	economy = r["state"]
	if r["ok"]:
		_bank_profit += Credit.interest(loan)
	else:
		_player_deed("rata_non_pagata", "bld_palazzo_uffici")
	loan = Credit.after(loan, r["ok"])
	return PackedStringArray([_seize_player()]) if _credit.blocked(loan) else PackedStringArray()


## Employers fill vacancies with the unemployed and let people go when they
## cannot pay (D-077).
func _hiring_week() -> void:
	if _hiring.data.is_empty() or _vmoney.data.is_empty():
		return
	var jobs := {}
	for j: Dictionary in _gen.jobs_cat["jobs"]:
		jobs[j["id"]] = j
	_school_moves()
	var posts := _school.posts(_school.pupils(living()))
	for l: String in posts:
		var j: Dictionary = (jobs[_school.data["levels"][l]["job"]] as Dictionary).duplicate()
		j["slots"] = posts[l]
		jobs[j["id"]] = j
	var staff := living()
	var mine := str(work_state.get("job", ""))
	if mine.begins_with("vac:"):
		staff = staff + [{"id": PLAYER_ID, "job": mine.substr(4), "status": "worker", "age": int(player.get("age", 30)), "hired_day": int(work_state.get("since_day", 0))}]
	var next := str(work_state.get("next", ""))
	if next.begins_with("vac:"):  # the place waits for the end of the notice
		staff = staff + [{"id": "player_next", "job": next.substr(4), "status": "worker", "age": int(player.get("age", 30)), "hired_day": clock.day()}]
	var r := _hiring.week(staff, jobs, economy, _vmoney, int(_gen.pop_cat["adult_age"]), int(population.get("seed", 0)), clock.day(),
		_dreamers("lavoro", int(_goals.data.get("word_score", 0)), true), func(p: Dictionary, job: String) -> float: return _skills.able(_skilled(p), job), _firms.owners(), _firms.young())
	for pair: Array in r["hired"]:
		var p: Dictionary = people_by_id[pair[0]]
		p["job"] = pair[1]
		p["status"] = "worker"
		p["hired_day"] = clock.day()
	for id: String in r["let_go"]:
		if id == "player_next":
			work_state["next"] = ""
			continue
		if id == PLAYER_ID:
			var got := _dispute(id, Purse.PLAYER, jobs.get(mine.substr(4), {}))
			var then := _firms.begin_next()
			_message_cell = player_cell()
			_hud.show_message("Lavoro", "Il datore di lavoro non riesce più a pagarti: sei rimast%s a casa.%s" % ["a" if player.get("gender", "M") == "F" else "o",
				" Con l'avvocato ottieni un accordo: %s, tolta la sua parte." % Purse.money(got) if got > 0 else ""] + then)
			continue
		var p: Dictionary = people_by_id[id]
		_dispute(id, str(p.get("household", "")), jobs.get(str(p.get("job", "")), {}))
		p["job"] = ""
		p["status"] = "unemployed"
		p.erase("hired_day")
	vacancies = r["vacant"]
	Log.info("World", "lavoro: %d assunti, %d lasciati a casa, %d posti vacanti" % [(r["hired"] as Array).size(), (r["let_go"] as Array).size(),
		vacancies.values().reduce(func(a: int, b: int) -> int: return a + b, 0)])


## What the player's offer pays a week now (D-076).
func _offer_pay(o: Dictionary) -> int:
	if _vmoney.data.is_empty():
		return int(o["weekly_net"])
	return Labour.offer_pay(wages, o, _vmoney.data["wage_by_class"])


## Market prices, every good present (D-075).
func _prices() -> Dictionary:
	if _market.data.is_empty():
		return market
	if market.size() < (_market.data["goods"] as Dictionary).size():
		market = _market.complete(market)
	return market


## The prices the purse quotes (bar, drugs, coffee) follow the market.
func _quote() -> void:
	if _market.data.is_empty():
		return
	var q := {}
	for g: String in _market.data["goods"]:
		q[g] = _market.price(_prices(), g)
	_purse.quotes = q


## The shop counter (D-074): someone must be serving.
func open_shop(shop: String) -> void:
	_message_cell = player_cell()
	if not _someone_here(str(_shop.data["shops"][shop]["clerk"])):
		_hud.show_message(_shop.shop_text(shop, "shop_title"), _shop.shop_text(shop, "no_clerk"))
		return
	shop_stock = _shop.setup(shop_stock)
	_shop_open = shop
	_ask("shop", _shop.shop_text(shop, "shop_title"), _shop.shop_text(shop, "shop_text"), _shop.menu(shop_stock, shop, int(player.get("age", 18)) >= 18, _market, _prices()))


func _goods_menu() -> Array:
	var out: Array = []
	var ids: Array = goods.keys()
	ids.sort()
	for id: String in ids:
		var it := _shop.item(id)
		if not it.is_empty():
			out.append({"id": "g:" + id, "label": "%s (%d)%s" % [it["label"], int(goods[id]), _shop.text("worn") if id in worn.values() else ""], "icon": it.get("icon", id.trim_prefix("obj_"))})
	return out


func _buy(id: String) -> void:
	var it := _shop.item(id)
	var r := _shop.buy(_purse, shop_stock, goods, economy, _shop_open, id, clock.day(), clock.minute_of_day(), _market, _prices())
	market = r["prices"]
	if r["why"] == "money":
		_message_cell = player_cell()
		_hud.show_message("Portafoglio", "Non hai abbastanza soldi: servono %s, hai %s." % [Purse.money(_market.price(market, id, int(shop_stock[_shop_open][id]))),
			Purse.money(Purse.balance(economy, Purse.PLAYER))])
		return
	if not r["ok"]:
		_hud.show_message(_shop.shop_text(_shop_open, "shop_title"), _shop.text("sold_out").format({"item": it.get("label", id)}))
		return
	shop_stock = r["stock"]
	goods = r["goods"]
	economy = r["economy"]
	Log.info("World", "spesa: %s" % id)
	_hud.show_message(_shop.shop_text(_shop_open, "shop_title"), _shop.text("bought").format({"item": "%s, %s" % [it["label"], Purse.money(int(r["cents"]))]}))


## The player gives `id` to the villager in the dialogue (D-074).
func _give(id: String) -> void:
	var npc_id: String = _hud.dialogue_panel.npc_id
	var p: Dictionary = people_by_id.get(npc_id, {})
	var painting: Dictionary = _art.work(id.substr(4)) if id.begins_with("art:") else {}
	if p.is_empty() or (int(goods.get(id, 0)) <= 0 and painting.is_empty()):
		return
	var seed := absi(hash([int(population.get("seed", 0)), npc_id, clock.day()]))
	var title := NpcCard.title_of(p, knows(npc_id, "name"))
	var key := "%s|%d" % [npc_id, clock.day()]
	if _shop.item(id).get("adults_only", false) and int(p.get("age", 0)) < 18:
		_hud.dialogue_panel.add_line(title, _shop.text("gift_minor", seed), false)
		return
	if _gifted.has(key):
		_hud.dialogue_panel.add_line(title, _shop.text("gift_again", seed), false)
		return
	_gifted[key] = true
	var warm: int = _art.give(painting["id"], p) if not painting.is_empty() else _shop.gift_warmth(id, p)
	if painting.is_empty():
		goods = Shop.take(goods, id)
	worn = _shop.worn_from(worn, goods)
	_dress_player()
	var rel: Dictionary = relations.get(npc_id, PlayerRelations.empty())
	rel["warmth"] = clampi(int(rel["warmth"]) + warm, -100, 100)
	relations[npc_id] = rel
	_remember(npc_id, "gift", 2)
	_hud.dialogue_panel.add_line("Tu", "(regali: %s)" % (painting["title"] if not painting.is_empty() else _shop.item(id)["label"]), true)
	_hud.dialogue_panel.add_line(title, _shop.text("gift_ok", seed), false)


## D-170: what the player can do with their body.
const MOVES := [["run", "Corri"], ["crouch", "Accucciati\nTi notano meno"], ["crawl", "Striscia\nTi notano meno"], ["climb", "Scavalca l'ostacolo davanti"],
	["lie", "Sdraiati"], ["sit", "Siediti per terra"], ["jump", "Salta"], ["dance", "Balla"], ["wave", "Saluta con la mano"], ["cheer", "Esulta"], ["clap", "Applaudi"],
	["surrender", "Mani in alto"], ["kneel", "Inginocchiati"], ["exercise", "Fai ginnastica"]]


func open_moves() -> void:
	if _transitioning or _hud.dialogue_panel.visible or _hud.choice_panel.visible or not _player.input_enabled:
		return
	var options: Array = []
	if _player.action != "":
		options.append({"id": "stop", "label": "Alzati" if _player.action in ["crouch", "crawl", "lie", "sit", "kneel"] else "Smetti"})
	for m: Array in MOVES:
		if m[0] != _player.action:
			options.append({"id": m[0], "label": "Cammina" if m[0] == "run" and _player.running else m[1]})
	_ask("moves", "Movimenti", "", options)


func _move_choice(id: String) -> void:
	if id == "run":
		_player.running = not _player.running
		_player.do("")
	elif id == "climb":
		_climb()
	else:
		_player.do("" if id == "stop" else id, 1.0 if id == "jump" else INF)


## Over one blocked cell, outdoors, when the next one is free.
func _climb() -> void:
	var from := player_cell()
	var over: Vector2i = from + _player.facing
	var to: Vector2i = over + _player.facing
	_message_cell = from
	if current_zone.kind != "exterior" or current_zone.is_walkable(over) or not current_zone.is_walkable(to) or not current_zone.door_at(over).is_empty() or not current_zone.door_at(to).is_empty():
		_hud.show_message("Scavalcare", "Qui davanti non c'è niente da scavalcare.")
		return
	_player.input_enabled = false
	_player.do("climb")
	var t := create_tween()
	t.tween_property(_player, "position", cell_center(to), 0.1 if A11y.reduce_motion() else 1.2)
	t.tween_callback(func() -> void:
		_player.do("")
		_restore_input())


func open_pocket() -> void:
	if _transitioning or _hud.dialogue_panel.visible or _subst.data.is_empty():
		return
	var items := _subst.pocket(use_state)
	items.append_array(_goods_menu())
	items.append_array(_art.pocket())
	for w: String in fight["owned"]:
		items.append({"id": "w:" + w, "label": ("Riponi: " if fight["held"] == w else "Impugna: ") + str(_combat.weapon(w)["label"]), "icon": _combat.weapon(w).get("icon", "")})
	var empty := items.is_empty()
	if not _groups.data.is_empty() and not economy.is_empty():
		items.append({"id": "group", "label": _groups.text("title")})
		items.append({"id": "idea", "label": _bonds.text("title")})
	if not _dreams.data.is_empty():
		var now := str(dream_state["id"])
		items.append({"id": "dream", "label": _dreams.text("pick") if now == "" else _dreams.text("see").format({"dream": _dreams.dream(now)["label"]})})
	if items.is_empty():
		_message_cell = player_cell()
		_hud.show_message(_texts()["pocket_title"], _texts()["pocket_empty"])
		return
	_ask("pocket", _texts()["pocket_title"], _texts()["pocket_empty"] if empty else "", items)


# --- villagers' dreams (D-121) ---------------------------------------------------------

## Villagers who dream of `goal`: {id: value}. `helped`: only those the
## player has helped.
func _dreamers(goal: String, value: int, helped := false) -> Dictionary:
	var out := {}
	for p: Dictionary in living():
		if Goals.has(p, goal) and (not helped or int(p["goal"]["helped"]) >= 0):
			out[p["id"]] = value
	return out


func _foe_name(p: Dictionary) -> String:
	var o: Dictionary = people_by_id.get(str(Goals.of(p).get("other", "")), {})
	return "" if o.is_empty() else "%s %s" % [o["first_name"], o["surname"]]


func _warm_link(a: Dictionary, b: Dictionary, warm_a: int, warm_b: int, familiarity := 0) -> void:
	var l := _meetings.link(links, a, b, people_by_id, _workplaces)
	l["familiarity"] = clampi(int(l["familiarity"]) + familiarity, 0, 100)
	l["warmth"][a["id"]] = clampi(int(l["warmth"][a["id"]]) + warm_a, -100, 100)
	l["warmth"][b["id"]] = clampi(int(l["warmth"][b["id"]]) + warm_b, -100, 100)
	links[NpcInteractions.key(a["id"], b["id"])] = l


func _goal_ctx() -> Dictionary:
	var c := {"people": people_by_id, "renters": {}, "buyers": {}, "owners": {}, "with_player": {}, "foes": {}, "founders": _biz.data.get("founders", {})}
	for h: Dictionary in population["households"]:
		if _pays_rent(h):
			c["renters"][h["id"]] = true
		elif str(h.get("guest_of", "")) == "":
			c["buyers"][h["id"]] = true
	for id: String in _firms.owners():
		c["owners"][id] = true
	for id: String in relations:
		if Dreams.ROMANCE.has(Courtship.stage(relations[id])):
			c["with_player"][id] = true
	var worst := {}
	for k: String in links:
		var ids := k.split("|")
		if ids.size() != 2 or not people_by_id.has(ids[0]) or not people_by_id.has(ids[1]):
			continue
		for i in 2:
			var o: Dictionary = people_by_id[ids[1 - i]]
			var w := int(links[k]["warmth"].get(ids[i], 0))
			if w < int(_goals.data["foe_warmth"]) and w < int(worst.get(ids[i], 0)) and Lifecycle.is_alive(o) and not o.get("tourist", false) and int(o["age"]) >= 18:
				worst[ids[i]] = w
				c["foes"][ids[i]] = o["id"]
	return c


## Once per played day: dreams come true, fade or are born. Returns the news
## the player hears: only of dreams they were told.
func _goals_week() -> PackedStringArray:
	var out := PackedStringArray()
	if _goals.data.is_empty():
		return out
	var ctx := _goal_ctx()
	var seed := int(population.get("seed", 0))
	var count := {}
	for p: Dictionary in living():
		var g := Goals.of(p)
		if not g.is_empty():
			var peace := false
			var o: Dictionary = people_by_id.get(str(g["other"]), {})
			if g["id"] == "pace" and not o.is_empty() and Lifecycle.is_alive(o):
				_warm_link(p, o, ceili(int(_goals.data["peace_week"]) * _span_passed / 7.0), 0)
				peace = int(links[NpcInteractions.key(p["id"], o["id"])]["warmth"][p["id"]]) >= 0
			if _goals.come_true(p, ctx, peace):
				var helped := int(g["helped"]) >= 0
				if helped:
					var rel: Dictionary = relations.get(p["id"], PlayerRelations.empty())
					rel["warmth"] = clampi(int(rel["warmth"]) + int(_goals.data["done_warmth"]), -100, 100)
					relations[p["id"]] = rel
				if g["known"]:
					out.append(_goals.text("news_thanks" if helped else "news").format({"name": NpcCard.title_of(p, knows(p["id"], "name")), "true": _goals.say(p, "true", _foe_name(p))}))
				Log.info("World", "sogno di %s realizzato: %s" % [p["id"], g["id"]])
				p.erase("goal")
			elif g["id"] == "pace" and (o.is_empty() or not Lifecycle.is_alive(o)):
				p.erase("goal")
			elif g["id"] != "pace" and not g["id"] in _goals.possible(p, ctx):
				p.erase("goal")
		else:
			var made := _goals.draw(p, ctx, seed, clock.day())
			if not made.is_empty():
				p["goal"] = made
		if p.has("goal"):
			count[p["goal"]["id"]] = int(count.get(p["goal"]["id"], 0)) + 1
	Log.info("World", "sogni degli abitanti: %s" % str(count))
	return out


func _dream_asked(npc_id: String, p: Dictionary) -> void:
	var title := NpcCard.title_of(p, knows(npc_id, "name"))
	var g := Goals.of(p)
	var rel: Dictionary = relations.get(npc_id, PlayerRelations.empty())
	var why := ""
	if int(p["age"]) < 18:
		why = "minor"
	elif int(rel["familiarity"]) < int(_goals.data["tell_familiarity"]) or int(rel["warmth"]) < 0 or Feelings.of_player(rel) < Feelings.SECRET:
		why = "stranger"
	elif g.is_empty():
		why = "none"
	if why != "":
		_hud.dialogue_panel.add_line(title, _goals.text(why), false)
		return
	g["known"] = true
	_hud.dialogue_panel.add_line(title, _goals.say(p, "say", _foe_name(p)), false)
	if int(g["helped"]) == clock.day():
		_hud.dialogue_panel.add_line(title, _goals.text("again"), false)
		return
	_goal_npc = npc_id
	_ask("goal", _goals.text("title"), "Vorrebbe %s." % _goals.say(p, "label", _foe_name(p)),
		[{"id": "help", "label": _goals.say(p, "help_label", _foe_name(p), Purse.money(int(_goals.data["goals"][g["id"]].get("cents", 0))))}])


## Someone the player knows who could like `p`, and `p` them; {} if none.
func _match_for(p: Dictionary) -> Dictionary:
	var best := {}
	var top := -1
	if _gen.attraction == null or _couples.data.is_empty():
		return best
	for o: Dictionary in living():
		if o["id"] == p["id"] or not knows(o["id"], "name") or Dreams.ROMANCE.has(Courtship.stage(relations.get(o["id"], {}))) \
				or not _couples.single(o, people_by_id) or not _couples.single(p, people_by_id) or NpcInteractions.close_family(p, o, people_by_id):
			continue
		var liking := mini(_gen.attraction.attraction(p, o), _gen.attraction.attraction(o, p))
		if liking >= int(_couples.data["min_attraction"]) and liking > top:
			top = liking
			best = o
	return best


func _help_dream(npc_id: String) -> void:
	var p: Dictionary = people_by_id.get(npc_id, {})
	var g := Goals.of(p)
	if g.is_empty() or int(p["age"]) < 18 or int(g["helped"]) == clock.day():
		return
	var d: Dictionary = _goals.data["goals"][g["id"]]
	var other := _foe_name(p)
	match str(d["help"]):
		"money":
			if not _charge(str(p["household"]), int(d["cents"]), "aiuto: " + g["id"]):
				return
		"match":
			var o := _match_for(p)
			if o.is_empty():
				_hud.dialogue_panel.add_line("Gioco", _goals.text("no_match"), true)
				return
			other = "%s %s" % [o["first_name"], o["surname"]]
			_warm_link(p, o, int(_goals.data["link_warmth"]), int(_goals.data["link_warmth"]), int(_goals.data["link_familiarity"]))
		"peace":
			var o: Dictionary = people_by_id.get(str(g["other"]), {})
			if o.is_empty() or not Lifecycle.is_alive(o):
				return
			_warm_link(p, o, int(_goals.data["peace_help"]), int(_goals.data["peace_help"]))
	g["helped"] = clock.day()
	var rel: Dictionary = relations.get(npc_id, PlayerRelations.empty())
	rel["warmth"] = clampi(int(rel["warmth"]) + int(_goals.data["help_warmth"]), -100, 100)
	relations[npc_id] = rel
	_remember(npc_id, "", 0)
	_hud.dialogue_panel.add_line(NpcCard.title_of(p, knows(npc_id, "name")), _goals.say(p, "thanks", other), false)
	_player_deed("aiuta")
	_diary_note("Hai aiutato %s, che vorrebbe %s." % [NpcCard.title_of(p, knows(npc_id, "name")), _goals.say(p, "label", _foe_name(p))])
	Log.info("World", "aiuto al sogno di %s: %s" % [npc_id, g["id"]])


# --- town events (D-120) ---------------------------------------------------------------

## A family in trouble for the collection: the one worst off, {} if none.
func _poor_family() -> Dictionary:
	var best := {}
	var worst := 0
	for h: Dictionary in population["households"]:
		var bad := int(hard_weeks.get(h["id"], 0)) + int(arrears.get(h["id"], 0))
		if bad > worst and (h["members"] as Array).any(func(id: String) -> bool: return people_by_id.has(id) and Lifecycle.is_alive(people_by_id[id])):
			worst = bad
			best = h
	return best


## Decides at wake-up what happens in the piazza today.
func _plan_event() -> void:
	_project_over()
	town_event = {}
	if _town.data.is_empty():
		return
	var seed := int(population.get("seed", 0))
	var day := clock.day()
	var date := Calendar.date_of(day)
	var since := day - Calendar.played_days(int(_town.data["crime_days"]))
	var poor := _poor_family()
	var id := _town.pick(date, Calendar.span, {"poor": not poor.is_empty(), "holiday": holiday(),
		"crimes": crimes.filter(func(c: Dictionary) -> bool: return int(c["day"]) >= since).size() >= int(_town.data["min_crimes"])}, town_last, seed)
	var mine := _project_today(poor)
	if not mine.is_empty() and not _town.event(id).has("doy"):
		mine["stage"] = "today"
		_start_event(_projects.kind(mine["id"])["event"], poor, mine["helpers"])
		town_event["own"] = true
		if mine["id"] == "nozze":
			var dear := _player_spouse()
			_estate()["feasted"] = dear["id"]
			_wedding_crowd([dear["id"]], Purse.PLAYER, "%s %s" % [dear["first_name"], dear["surname"]])
		mine["crowd"] = town_event["crowd"].size()
		return
	if politics["order"] != "" and not _town.event(id).has("doy"):
		_start_event(politics["order"], poor)
		town_event["own"] = true
		politics["order"] = ""
		return
	if not _town.event(id).has("doy") and _villager_wedding(poor):
		return
	if id == "" and _villager_event(poor):
		return
	if id != "":
		_start_event(id, poor)


func _start_event(id: String, poor: Dictionary, first: Array = []) -> void:
	var day := clock.day()
	var e := _town.event(id)
	var family := str(poor.get("id", "")) if e.get("spend_to", "") == "family" else ""
	var free := living().filter(func(p: Dictionary) -> bool:
		return not p.get("tourist", false) and quirk_today(p) != "sick" and (family == "" or p["household"] != family) and routine_where(p, int(e["start"]), day) == p["home"])
	town_event = {"id": id, "day": day, "start": int(e["start"]), "end": int(e["end"]), "crowd": _town.crowd(id, free, int(population.get("seed", 0)), day, first),
		"family": family, "family_name": "", "begun": false, "joined": false, "own": false, "host": "", "host_name": "",
		"fresh": (Calendar.date_of(day) - int(town_last[id])) / 365.0 if town_last.has(id) else 1.0}
	if family != "":
		for m: String in poor["members"]:
			if people_by_id.has(m) and Lifecycle.is_alive(people_by_id[m]):
				town_event["family_name"] = people_by_id[m]["surname"]
				break
	town_last[id] = Calendar.date_of(day)
	Log.info("World", "evento: %s, %d persone" % [id, (town_event["crowd"] as Array).size()])


## Pictures that depend on what is going on (D-138): the coffin at a funeral,
## the ballot box before a vote, the crib of a family with a small child.
func _update_props() -> void:
	if current_zone == null:
		return
	var props: Array = []
	if jail_until > 0 and current_zone.id == JAIL_ZONE:
		for c in JAIL_GAPS:
			props.append({"sprite": "bars", "cell": c, "width": float(_tile_size), "solid": true})
	if current_zone.building_id == "bld_chiesa" and not Funerals.ongoing(funerals, "bld_chiesa", clock.day(), clock.minute_of_day()).is_empty():
		props.append({"sprite": "coffin", "cell": Vector2i(7, 3), "width": 26.0})
	if current_zone.id == "int_municipio" and not _politics.data.is_empty() and _politics.campaign(politics, Calendar.date_of(clock.day())):
		props.append({"sprite": "ballot_box", "cell": Vector2i(3, 6), "width": 10.0, "lift": 13.0})
	if not visit.is_empty() and current_zone.id == str(_visits.data.get("zone", "")):
		for id: String in _household(str(visit["household"])).get("members", []):
			var p: Dictionary = people_by_id.get(id, {})
			if not p.is_empty() and Lifecycle.is_alive(p) and int(p["age"]) <= 2:
				props.append({"sprite": "crib", "cell": Vector2i(8, 1), "width": 15.0})
				break
	if str(props) == _props_key:
		return
	_props_key = str(props)
	_zone_view.set_props(props, _tile_size)


## The notice board in the piazza (D-138): today's event, the vote.
func _board_text() -> String:
	var lines := PackedStringArray()
	if not town_event.is_empty():
		lines.append("%s. %s" % [_town.event(town_event["id"])["title"], _town.describe(town_event)])
	if not _politics.data.is_empty() and politics["next"] >= 0:
		lines.append("Prossime elezioni comunali: %s." % _vote_date())
	return "\n".join(lines)


## Two stalls, a stage and a laid table stand in the piazza while a feast is on (D-124). They wait for
## the player to step away before closing their cells.
func _update_stalls() -> void:
	if current_zone == null or current_zone.kind != "exterior" or not _town.data.has("stalls"):
		return
	var cells: Array[Vector2i] = []
	for c: Array in _town.data["stalls"]:
		cells.append(Vector2i(int(c[0]), int(c[1])))
	var on: bool = TownEvents.is_on(town_event, clock.day(), clock.minute_of_day()) and "party" in _town.event(town_event["id"])["actions"]
	if on == _stalls_up and (on or current_zone.is_walkable(cells[0])):
		return
	if on and cells.any(func(c: Vector2i) -> bool: return (player_cell() - c).length() < 2.0):
		return
	_stalls_up = on
	current_zone.set_blocked(cells, on)
	_pathing = Pathing.new(current_zone)
	if not on:
		cells.clear()
	_zone_view.set_stalls(cells, _tile_size)


## When the event begins: the town's money moves, once, and a player outside
## is told.
func _event_tick() -> void:
	_artists.tick()
	_update_stalls()
	if town_event.is_empty() or town_event["begun"] or not TownEvents.is_on(town_event, clock.day(), clock.minute_of_day()):
		return
	town_event["begun"] = true
	var e := _town.event(town_event["id"])
	var more := ""
	if not economy.is_empty():
		var taken := 0
		if e.has("spend"):
			var to: String = town_event["family"] if e["spend_to"] == "family" else e["spend_to"]
			var parts := {}
			for id: String in town_event["crowd"]:
				var p: Dictionary = people_by_id.get(id, {})
				if not p.is_empty() and int(p["age"]) >= 18 and Purse.balance(economy, p["household"]) > int(_town.data["keep_money"]):
					parts[p["household"]] = int(parts.get(p["household"], 0)) + int(e["spend"])
			var res := Purse.collect(economy, to, parts, "evento: " + e["id"], clock.day())
			economy = res["state"]
			taken = int(res["total"])
			if not e["spend_to"] in ["family", Purse.PLAYER]:
				_event_supplies(to, taken)
			Log.info("World", "evento %s: %s a %s" % [e["id"], Purse.money(int(res["total"])), to])
		if e.has("visitors"):
			more = _event_visitors(e, taken)
		if e.has("town_cost"):
			var r := _purse.pay(economy, "comune", Business.OUTSIDE, int(e["town_cost"]), "riparazione: " + e["id"], clock.day(), clock.minute_of_day())
			economy = r["state"]
	if current_zone != null and current_zone.kind != "interior" and not _transitioning and _player.input_enabled and not _hud.is_message_visible():
		_message_cell = player_cell()
		_hud.show_message(e["title"], "In piazza si comincia. " + _town.describe(town_event) + more)


## During an event, near the fountain, the player can join in. It comes
## before talking: in a crowd there is always someone close. {} otherwise.
func _event_focus(cell: Vector2i) -> Dictionary:
	if town_event.is_empty() or town_event["joined"] or current_zone.kind == "interior" or not TownEvents.is_on(town_event, clock.day(), clock.minute_of_day()):
		return {}
	for it: Dictionary in current_zone.interactables:
		var d: Vector2i = (it["cell"] - cell).abs()
		if it["id"] == _town.data["anchor"] and maxi(d.x, d.y) <= int(_town.data["reach"]):
			return {"id": it["id"], "kind": "event", "verb": "Partecipa", "title": _town.event(town_event["id"])["title"], "text": "", "town_event": true}
	return {}


func _event_menu() -> void:
	var options: Array = []
	for id: String in _town.event(town_event["id"])["actions"]:
		var a: Dictionary = _town.data["actions"][id]
		options.append({"id": id, "label": str(a["label"]) + (": %s" % Purse.money(int(a["cost"])) if a.has("cost") else "")})
	_ask("event", _town.event(town_event["id"])["title"], _town.describe(town_event), options)


## The player takes part, once per event: time passes and they get to know
## some of the adults there.
func _join_event(id: String) -> void:
	if town_event.is_empty() or town_event["joined"] or not TownEvents.is_on(town_event, clock.day(), clock.minute_of_day()):
		return
	var a: Dictionary = _town.data["actions"][id]
	if a.has("cost") and not _charge(town_event["family"] if a["to"] == "family" else a["to"], int(a["cost"]), "evento: " + town_event["id"]):
		return
	town_event["joined"] = true
	_diary_note("%s: %s" % [_town.event(town_event["id"])["title"], a["text"]])
	var there: Array = (town_event["crowd"] as Array).filter(func(i: String) -> bool:
		var p: Dictionary = people_by_id.get(i, {})
		return not p.is_empty() and int(p["age"]) >= 18 and npc_where(p, clock.minute_of_day()) == str(_town.data["place"]))
	there.sort_custom(func(x: String, y: String) -> bool: return hash([x, clock.day()]) < hash([y, clock.day()]))
	there = there.slice(0, int(a["people"]))
	for i: String in there:
		var rel: Dictionary = relations.get(i, PlayerRelations.empty())
		rel["familiarity"] = clampi(int(rel["familiarity"]) + int(a["familiarity"]), 0, 100)
		rel["warmth"] = clampi(int(rel["warmth"]) + int(a["warmth"]), -100, 100)
		relations[i] = rel
		_remember(i, "", 0)
	if a.has("deed"):
		_player_deed(a["deed"], str(_town.data["place"]), there)
	if id == "speak" and town_event["id"] == "sfiducia":
		politics["spoke"] = true
	if people_by_id.has(town_event["host"]):
		var hr: Dictionary = relations.get(town_event["host"], PlayerRelations.empty())
		hr["warmth"] = clampi(int(hr["warmth"]) + int(_projects.data["host_warmth"]), -100, 100)
		relations[town_event["host"]] = hr
	if town_event["own"] and town_event["id"] != "sfiducia":
		_player_deed("organizza", str(_town.data["place"]), there)
	var day_start := floorf(clock.total_minutes / 1440.0) * 1440.0
	fast_forward(minf(clock.total_minutes + float(a["minutes"]), day_start + float(town_event["end"]) - 1.0))
	save_world()
	_hud.show_message(_town.event(town_event["id"])["title"], "%s Hai scambiato due parole con %d persone." % [a["text"], there.size()] if not there.is_empty() else str(a["text"]))


# --- projects: plans that happen (D-127) -----------------------------------------------

## The project ready to happen today, {} if none.
func _project_today(poor: Dictionary) -> Dictionary:
	var pr: Dictionary = Projects.current(diary["plans"]).get("project", {})
	if pr.is_empty() or pr["stage"] != "set" or _projects.kind(pr["id"]).is_empty():
		return {}
	match str(_projects.kind(pr["id"]).get("needs", "")):
		"holiday":
			return pr if holiday() else {}
		"poor":
			return pr if not poor.is_empty() else {}
		"mayor":
			return pr if _npc_mayor() else {}
		"spouse":
			return pr if _wedding_due() else {}
	return pr


## The played day is over: how the player's event went. Who came talks about
## a host who stayed away.
func _project_over() -> void:
	var pr: Dictionary = Projects.current(diary["plans"]).get("project", {})
	if pr.is_empty() or pr["stage"] != "today":
		return
	var came: bool = town_event.get("joined", false)
	pr["stage"] = "done" if came else "missed"
	_diary_note("%s: %s" % [_projects.kind(pr["id"]).get("label", ""), _project_text(pr)])
	if pr["id"] == "sfiducia":
		_motion_vote(pr["helpers"].size())
	if not came:
		_player_deed("organizza_assente", str(_town.data["place"]), (town_event.get("crowd", []) as Array).filter(func(i: String) -> bool:
			return people_by_id.has(i) and int(people_by_id[i]["age"]) >= 18))


func _project_text(pr: Dictionary) -> String:
	var k := _projects.kind(pr["id"])
	if k.is_empty():
		return ""
	pr["helpers"] = (pr["helpers"] as Array).filter(func(i: String) -> bool: return people_by_id.has(i) and Lifecycle.is_alive(people_by_id[i]))
	var have: int = pr["helpers"].size()
	var key: String = pr["stage"]
	if key == "gather" and have >= int(k["helpers"]):
		key = "ready"
	elif key == "set" and k.get("needs", "") == "holiday":
		key = "set_holiday"
	var names := ", ".join(PackedStringArray(pr["helpers"].filter(func(i: String) -> bool: return knows(i, "name")).map(func(i: String) -> String: return NpcCard.title_of(people_by_id[i], true))))
	return _projects.text(key, {"have": have, "need": int(k["helpers"]), "names": "" if names == "" else " (%s)" % names, "crowd": pr["crowd"]})


## What the diary shows under a plan (D-173): {state, text, action and fix:
## button labels or "", loses: what the player would throw away}.
func _project_view(plan: Dictionary) -> Dictionary:
	if _projects.data.is_empty() or _town.data.is_empty():
		return {"state": "", "text": "", "action": "", "fix": "", "loses": ""}
	var out := _project_offer(plan)
	var state: String = _projects.state_of(plan)
	var k: Dictionary = _projects.kind(plan["project"]["id"]) if plan.has("project") else _projects.kind_of(plan)
	out["state"] = _projects.text("state_" + state, {"label": k.get("label", "")})
	out["fix"] = "" if not _projects.can_fix(plan) else _projects.text("fix_note" if state == "note" else "fix_wrong")
	out["loses"] = _projects.loses(plan)
	return out


func _project_offer(plan: Dictionary) -> Dictionary:
	if plan.has("project"):
		var pr: Dictionary = plan["project"]
		var kp := _projects.kind(pr["id"])
		var out := {"text": _project_text(pr), "action": ""}
		if pr["stage"] == "gather" and not kp.is_empty() and pr["helpers"].size() >= int(kp["helpers"]):
			var cents := Purse.money(int(kp["cost"]))
			if int(kp["cost"]) == 0:
				out["action"] = _projects.text("fix")
			elif not economy.is_empty() and Purse.balance(economy, Purse.PLAYER) < int(kp["cost"]):
				out["text"] += " " + _projects.text("no_money", {"cents": cents})
			else:
				out["action"] = _projects.text("fix_cost", {"cents": cents, "for": kp["cost_for"]})
		return out
	var k: Dictionary = _projects.kind_of(plan)
	if k.is_empty():
		return {"text": "", "action": ""}
	if not Projects.current(diary["plans"]).is_empty():
		return {"text": _projects.text("busy"), "action": ""}
	if town_last.has(k["event"]) and Calendar.date_of(clock.day()) - int(town_last[k["event"]]) < int(_projects.data["cooldown"]):
		return {"text": _projects.text("recent"), "action": ""}
	if k.get("needs", "") == "poor" and _poor_family().is_empty():
		return {"text": _projects.text("no_poor"), "action": ""}
	if k.get("needs", "") == "mayor" and not _npc_mayor():
		return {"text": _projects.text("no_mayor"), "action": ""}
	if k.get("needs", "") == "spouse" and not _wedding_due():
		return {"text": _projects.text("no_spouse"), "action": ""}
	var cost := "" if int(k["cost"]) == 0 else _projects.text("offer_cost", {"cents": Purse.money(int(k["cost"])), "for": k["cost_for"]})
	return {"text": _projects.text("offer", {"need": int(k["helpers"]), "cost": cost}), "action": _projects.text("start", {"label": k["label"]})}


## The button under a plan: starts the project, or pays and fixes the day.
func _project_go(plan: Dictionary) -> void:
	if _project_view(plan)["action"] == "":
		return
	if not plan.has("project"):
		Projects.start(plan, _projects.kind_of(plan)["id"])
		return
	var k := _projects.kind(plan["project"]["id"])
	var paid := true
	if k.has("buys"):
		_order_all(Purse.PLAYER, int(k["cost"]), _chains().data["wedding"]["buys"] if typeof(k["buys"]) == TYPE_STRING else k["buys"], "progetto: " + k["id"])
	else:
		paid = _charge(str(k.get("to", Business.OUTSIDE)), int(k["cost"]), "progetto: " + k["id"])
	if paid:
		plan["project"]["stage"] = "set"
		if k["id"] == "sfiducia" and _npc_mayor():  # the mayor hears of it
			var mr: Dictionary = relations.get(politics["mayor"], PlayerRelations.empty())
			mr["warmth"] = clampi(int(mr["warmth"]) - 30, -100, 100)
			relations[politics["mayor"]] = mr
		Log.info("World", "progetto fissato: %s" % k["id"])


## The player asks `p` to help with the project they are organising.
func _project_asked(npc_id: String, p: Dictionary, pr: Dictionary) -> void:
	var rel: Dictionary = _with_fame(npc_id, relations.get(npc_id, PlayerRelations.empty()))
	if pr["id"] == "sfiducia":  # who dislikes the mayor signs more easily
		rel = rel.duplicate()
		rel["warmth"] = clampi(int(rel.get("warmth", 0)) - _likes(npc_id, politics["mayor"]), -100, 100)
	var roll := absi(hash([int(population.get("seed", 0)), clock.day(), npc_id, "progetto"])) % 100
	if groups["mine"].get("kind", "") == "club" and npc_id in groups["mine"]["members"]:
		roll = 0  # the player's club always helps (D-135)
	if bonds["pacts"].has(npc_id):
		roll = 0  # so does an ally (D-152)
	var key := _projects.ask(pr, p, rel, clock.day(), roll)
	_hud.dialogue_panel.add_line(NpcCard.title_of(p, knows(npc_id, "name")), _projects.text("say_" + key), false)
	if key == "yes":
		var need := int(_projects.kind(pr["id"])["helpers"])
		_hud.dialogue_panel.add_line("Gioco", _projects.text("count_ready" if pr["helpers"].size() >= need else "count", {"have": pr["helpers"].size(), "need": need}), true)
	save_world()
	Log.info("World", "progetto %s: %s risponde %s" % [pr["id"], npc_id, key])


## The project that still needs people, {} if none.
func _project_gathering() -> Dictionary:
	var pr: Dictionary = Projects.current(diary["plans"]).get("project", {})
	return pr if not pr.is_empty() and pr["stage"] == "gather" and not _projects.kind(pr["id"]).is_empty() else {}


## On a quiet day a villager may organise something (D-130).
func _villager_event(poor: Dictionary) -> bool:
	var seed := int(population.get("seed", 0))
	var day := clock.day()
	if _projects.data.is_empty() or economy.is_empty() or absi(hash([seed, day, "organizza"])) % 100 >= int(_projects.data["host_pct"]):
		return false
	var pool: Array = []
	for k: Dictionary in _projects.data["projects"]:
		var need := str(k.get("needs", ""))
		if k.get("player_only", false) or (need == "poor" and poor.is_empty()) or (need == "holiday" and not holiday()) \
				or (town_last.has(k["event"]) and Calendar.date_of(day) - int(town_last[k["event"]]) < int(_projects.data["cooldown"])):
			continue
		for p: Dictionary in Politics.voters(living()):
			if int(p["traits"].get(k["trait"], 50)) >= int(_projects.data["host_trait"]) and quirk_today(p) != "sick" and not p.has("mourning_until") \
					and (need != "poor" or p["household"] != poor["id"]) and Purse.balance(economy, p["household"]) - int(k["cost"]) >= int(_projects.data["host_keep"]):
				pool.append([k, p])
	if pool.is_empty():
		return false
	var pick: Array = pool[absi(hash([seed, day, "chi organizza"])) % pool.size()]
	if int(pick[0]["cost"]) > 0:
		var r := _purse.pay(economy, pick[1]["household"], str(pick[0]["to"]), int(pick[0]["cost"]), "organizza: " + pick[0]["id"], day, clock.minute_of_day())
		if not r["ok"]:
			return false
		economy = r["state"]
	_start_event(pick[0]["event"], poor, [pick[1]["id"]])
	town_event["host"] = pick[1]["id"]
	town_event["host_name"] = _mayor_name(pick[1]["id"])
	return true


# --- the mayor (D-131) -----------------------------------------------------------------

func _npc_mayor() -> bool:
	return people_by_id.has(politics["mayor"]) and Lifecycle.is_alive(people_by_id[politics["mayor"]])


## What voter `v` feels about `c`, a villager or the player.
func _likes(v: String, c: String) -> int:
	if v == c:
		return 100
	if c == PLAYER_ID:
		var r := _with_fame(v, relations.get(v, {}))
		return clampi(int(r.get("warmth", 0)) + int(r.get("familiarity", 0)) / 3 - 10, -100, 100)
	var l: Dictionary = links.get(NpcInteractions.key(v, c), {})
	return clampi(int(l.get("warmth", {}).get(v, 0)) + (int(people_by_id.get(c, {}).get("traits", {}).get("extraversion", 50)) - 50) / 4, -100, 100)


## Public figures are known by name to everyone.
func _mayor_name(id: String) -> String:
	return NpcCard.title_of(people_by_id[id], true) if people_by_id.has(id) else ""


func _vote_date() -> String:
	return Calendar.date_text(politics["next"])


func _motion_vote(signatures: int) -> void:
	if not _npc_mayor():
		return
	var date := Calendar.date_of(clock.day())
	var since := clock.day() - Calendar.played_days(int(_town.data["crime_days"]))
	var r := _politics.motion(politics, living(), _likes, int(population.get("seed", 0)), date, signatures,
		crimes.filter(func(c: Dictionary) -> bool: return int(c["day"]) >= since).size())
	var who := _mayor_name(politics["mayor"])
	if r["falls"]:
		_politics.fall(politics, date)
	politics["spoke"] = false
	_politics_news.append(_politics.text("news_fell" if r["falls"] else "news_held", {"no": r["no"], "all": r["all"], "name": who, "date": _vote_date()}))
	Log.info("World", "sfiducia: %s" % str(r))


## At wake-up: pay, a mayor who falls, elections. Returns the news.
func _politics_week() -> PackedStringArray:
	var out := _politics_news.duplicate()
	_politics_news.clear()
	if _politics.data.is_empty() or politics["next"] < 0:
		return out
	var date := Calendar.date_of(clock.day())
	var why := ""
	if politics["mayor"] == PLAYER_ID:
		var t := _rep.town(reputation, _alive_ids())
		why = "news_you_arrest" if arrest_hours > 0 else ("news_you_fell" if int(t["score"]) < int(_politics.data["player_floor"]) else "")
	elif politics["mayor"] != "" and not _npc_mayor():
		why = "news_gone"
	if why != "":
		_politics.fall(politics, date)
		out.append(_politics.text(why, {"date": _vote_date()}))
	if politics["mayor"] != "" and not economy.is_empty():
		var to: String = Purse.PLAYER if politics["mayor"] == PLAYER_ID else str(people_by_id[politics["mayor"]]["household"])
		economy = _purse.pay(economy, Business.OUTSIDE, to, int(float(_politics.data["pay"]) * _span_passed / 7.0), "indennità del sindaco", clock.day(), 0, true)["state"]
	if date >= politics["next"]:
		var r := _politics.election(politics, living(), _likes, int(population.get("seed", 0)))
		var w: String = r["winner"]
		if w == "":
			politics["next"] = date + int(_politics.data["early"])
			return out
		var key := "news_you" if w == PLAYER_ID else ("news_kept" if w == politics["mayor"] else "news_won")
		out.append(_politics.text(key, {"name": _mayor_name(w), "votes": r["votes"][w], "all": r["all"]})
			+ (_politics.text("news_lost", {"mine": r["votes"][PLAYER_ID]}) if politics["running"] and w != PLAYER_ID else ""))
		_politics.elected(politics, w, date)
		if w == PLAYER_ID:
			_player_deed("sindaco", "bld_municipio", _staff_of("bld_municipio"))
		Log.info("World", "elezioni: %s" % str(r))
	return out


## The town hall counter.
func open_town_hall() -> void:
	var mine: bool = politics["mayor"] == PLAYER_ID
	var told := _politics.text("mayor_you" if mine else ("mayor_none" if politics["mayor"] == "" else "mayor"), {"name": _mayor_name(politics["mayor"]), "date": _vote_date()})
	var options: Array = []
	if mine and politics["decided"] == clock.day():
		told += "\n" + _politics.text("decided")
	elif mine:
		for w: Dictionary in _politics.data["powers"]:
			options.append({"id": w["id"], "label": "%s: %s" % [w["label"], Purse.money(int(w["cents"]))]})
	if politics["running"]:
		told += "\n" + _politics.text("running", {"n": politics["promised"].size()})
		options.append({"id": "unrun", "label": _politics.text("unrun")})
	elif _politics.campaign(politics, Calendar.date_of(clock.day())):
		options.append({"id": "run", "label": _politics.text("run")})
	options.append_array(_wedding_options())
	if mine:
		options.append({"id": "resign", "label": _politics.text("resign")})
	if "rifle" in fight["owned"]:
		options.append({"id": "ammo", "label": "%d cartucce: %s\nNe hai %d" % [int(_combat.data["ammo"]["box"]), Purse.money(_ammo_price()), int(fight["ammo"])]})
	else:
		options.append({"id": "rifle", "label": "Porto d'armi e fucile: %s" % Purse.money(int(float(_combat.data["licence_cents"]) * _market.cpi(market)))})
	_ask("town_hall", _politics.text("title"), told, options)


func _town_hall_choice(id: String) -> void:
	var told := ""
	match id:
		"banns", "wed":
			told = _wedding_step(id)
			if told == "":
				return
		"rifle":
			told = _buy_rifle()
		"ammo":
			told = _buy_ammo()
			if told == "":
				return
		"run", "unrun":
			politics["running"] = id == "run"
			told = _politics.text(id + "_done")
		"resign":
			_politics.fall(politics, Calendar.date_of(clock.day()))
			told = _politics.text("news_gone", {"date": _vote_date()})
		_:
			told = _mayor_decides(id)
	if told == "":
		return
	_diary_note(told)
	save_world()
	_hud.show_message(_politics.text("title"), told)


func _mayor_decides(id: String) -> String:
	for w: Dictionary in _politics.data["powers"]:
		if w["id"] != id or politics["mayor"] != PLAYER_ID or politics["decided"] == clock.day():
			continue
		var to: String = w["to"]
		if to == "family":
			to = str(_poor_family().get("id", ""))
			if to == "":
				return _politics.text("no_family")
		var r := _purse.pay(economy, "comune", to, int(w["cents"]), "delibera: " + id, clock.day(), clock.minute_of_day())
		if not r["ok"]:
			return _politics.text("no_money")
		economy = r["state"]
		politics["decided"] = clock.day()
		politics["order"] = str(w.get("event", politics["order"]))
		_player_deed("sindaco_bene", "bld_municipio", _staff_of("bld_municipio"))
		return str(w["text"])
	return ""


func _vote_asked(npc_id: String, p: Dictionary) -> void:
	var seed := int(population.get("seed", 0))
	var key := _politics.ask(politics, p, _likes(npc_id, PLAYER_ID), clock.day(), 0 if bonds["pacts"].has(npc_id) else absi(hash([seed, clock.day(), npc_id, "voto"])) % 100,
		npc_id in _politics.candidates(politics, living(), seed))
	_hud.dialogue_panel.add_line(NpcCard.title_of(p, knows(npc_id, "name")), _politics.text("say_" + key), false)
	save_world()


func _mayor_asked(npc_id: String, p: Dictionary) -> void:
	var m: String = politics["mayor"]
	var told := _politics.text("who_none" if m == "" else ("who_you" if m == PLAYER_ID else ("who_self" if m == npc_id else "who")), {"name": _mayor_name(m)})
	if not m in ["", npc_id, PLAYER_ID] and int(p["age"]) >= 18:
		var l := _likes(npc_id, m)
		told += " " + _politics.text("good" if l >= 8 else ("bad" if l <= -8 else "soso"))
	_hud.dialogue_panel.add_line(NpcCard.title_of(p, knows(npc_id, "name")), told, false)


# --- fights (D-133) ---------------------------------------------------------------------

const GIVE_UP := 12.0  # cells: whoever is further than this stops chasing


func _can_fight() -> bool:
	return jail_until == 0 and not _combat.data.is_empty() and current_zone != null and not _transitioning and _player.input_enabled and _choice_mode == "" and not _hud.map_panel.visible


## Adults the player can hit with what they hold: {id: position}.
func _targets() -> Dictionary:
	var out := {}
	var w := _combat.weapon(fight["held"])
	for id: String in _views:
		var v: Node2D = _views[id]
		if is_instance_valid(v) and int(people_by_id[id]["age"]) >= int(_combat.data["min_age"]) \
				and v.position.distance_to(_player.position) <= float(w["range"]) * _tile_size and (not w["gun"] or _clear_line(_player.position, v.position)):
			out[id] = v.position
	return out


## No wall, tree or car between two points.
func _clear_line(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / 6.0)
	for i in range(1, n):
		var c := Vector2i((a.lerp(b, float(i) / n) / _tile_size).floor())
		if not current_zone.is_walkable(c) and c != Vector2i((b / _tile_size).floor()):
			return false
	return true


func _fight_tick(delta: float) -> void:
	if _combat_view == null:
		return
	_attack_wait = maxf(0.0, _attack_wait - delta)
	var can := _can_fight()
	var targets := _targets() if can else {}
	var push := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if _player.touch_input.length() > push.length():
		push = _player.touch_input
	_aim = Combat.pick(_player.position, push, _aim, targets)
	_combat_view.health = float(fight["hp"]) / float(_combat.data["health"])
	_combat_view.target_health = float(_npc_hp.get(_aim, _combat.data["health"])) / float(_combat.data["health"])
	_combat_view.weapon = fight["held"]
	_combat_view.facing = Vector2(_player.facing)
	_combat_view.target = targets[_aim] - _player.position if _aim != "" and (fight["held"] != "" or not _foes.is_empty()) else null
	_hud.set_attack(can, "" if _aim == "" else NpcCard.title_of(people_by_id[_aim], knows(_aim, "name")))
	if not can:
		return
	for id: String in _foes.keys():
		var v: Node2D = _views.get(id)
		if v == null or not is_instance_valid(v):
			_foes.erase(id)
			continue
		if v.position.distance_to(_player.position) > GIVE_UP * (0.5 if _player.is_low() else 1.0) * _tile_size:
			_foes.erase(id)
			continue
		_foes[id] -= delta
		if _foes[id] > 0.0:
			continue
		if _foe_acts(id, v):
			return


var _attackers := {}         # D-151: who started a fight with the player today, {id: day}
var _starts_quarter := -1


## Somebody who cannot stand the player loses their temper (D-151).
func _fight_starts() -> void:
	if clock.quarter() == _starts_quarter or not _can_fight() or not _foes.is_empty() or not visit.is_empty() or _autotest():
		return
	_starts_quarter = clock.quarter()
	for id: String in _attackers.keys():
		if _attackers[id] != clock.day():
			_attackers.erase(id)
	if not _attackers.is_empty():
		return
	var s: Dictionary = _combat.data["starts"]
	for id: String in _views:
		var v: Node2D = _views[id]
		if is_instance_valid(v) and v.visible and v.place_id != Custody.CELLS and v.position.distance_to(_player.position) <= float(s["cells"]) * (0.3 if _player.is_low() else 1.0) * _tile_size \
				and Feelings.style(people_by_id[id]) == "open" and _combat.starts(people_by_id[id], int(relations.get(id, {}).get("warmth", 0)), absi(hash([int(population.get("seed", 0)), id, clock.quarter(), "attacca"])) % 100):
			_attackers[id] = clock.day()
			_foes[id] = 1.5
			v.say(str(s["lines"][absi(hash([id, clock.day()])) % (s["lines"] as Array).size()]), 2.5, _camera.zoom.x)
			Log.info("World", "%s attacca il giocatore" % id)
			return


var _art := ArtDesk.new(self)  # D-175: music and painting
var _artists := Artists.new(self, _art)  # D-176: villagers who do it too
var _brawls := Brawls.new()
var _brawl_now := {}  # D-153: the brawl waiting for the player's choice


## Two villagers come to blows; a player close enough can step in (D-153).
func _brawl(who: Array, place: String, quarter: int, where: Dictionary, now: bool, why: Dictionary) -> void:
	var b := {"who": who, "place": place, "quarter": quarter, "where": where, "why": why}
	var near := now and _brawl_now.is_empty() and _can_fight() and _foes.is_empty() and not _autotest() and who.all(func(i: String) -> bool:
		var v: Variant = _views.get(i)
		return is_instance_valid(v) and v.visible and v.position.distance_to(_player.position) <= float(_combat.data["brawl"]["cells"]) * _tile_size)
	if not near:
		_brawl_goes_on(b)
		return
	_brawl_now = b
	_ask("brawl", "Rissa", "%s mette le mani addosso a %s, per %s!" % [NpcCard.title_of(people_by_id[who[0]], knows(who[0], "name")), NpcCard.title_of(people_by_id[who[1]], true) if knows(who[1], "name") else "un'altra persona", _brawls.text(why["kind"])],
		[{"id": "split", "label": "Separali
Puoi prendere un pugno"}], "Non immischiarti")


func _brawl_goes_on(b: Dictionary) -> void:
	var seed := int(population.get("seed", 0))
	_crime("rissa", b["who"], b["place"], b["quarter"], b["where"], _brawls.text(b["why"]["kind"]))
	_after_brawl(b)
	for id: String in b["who"]:
		var v: Variant = _views.get(id)
		if is_instance_valid(v) and v.visible:
			_flash(v)
			v.say("Ahi!", 1.5, _camera.zoom.x)
	var r := absi(hash([seed, b["quarter"], b["who"], "ferito"])) % 100
	if not _combat.data.is_empty() and r < int(_combat.data["brawl"]["hurt_pct"]):
		fight["out"][b["who"][r % 2]] = int(_calendar.next_wake(clock.total_minutes))


func _after_brawl(b: Dictionary) -> void:
	var l: Dictionary = links.get(NpcInteractions.key(b["who"][0], b["who"][1]), {})
	if not l.is_empty():
		_brawls.aftermath(l, b["why"], Calendar.date_of(int(b["quarter"] * 15 / 1440) + 1))
	if b["why"]["out"] == "brawl":
		_family_wrong(b["who"][1], b["who"][0])


func _brawl_choice(id: String) -> void:
	var b := _brawl_now
	_brawl_now = {}
	if b.is_empty():
		return
	if id != "split":
		_brawl_goes_on(b)
		return
	var hot := 0
	for i: String in b["who"]:
		hot = maxi(hot, int(people_by_id[i]["traits"].get("impulsiveness", 50)))
	var told := "Li separi. Tornano a casa borbottando, ma nessuno si è fatto male."
	if absi(hash([int(population.get("seed", 0)), b["quarter"], b["who"], "separa"])) % 100 < int(_combat.data["brawl"]["split_base"]) + (50 - hot) / 2 + int((_skills.level(_me(), "empathy") - 25.0) / 3.0):
		_group_warm(b["who"], int(_combat.data["brawl"]["warmth"]))
		b["why"]["out"] = "leaves"  # stopped in time: they part like after a near miss
		_after_brawl(b)
		_player_deed("aiuta")
	else:
		told = "Ti metti in mezzo e prendi un pugno. Continuano a picchiarsi."
		fight["hp"] = maxi(1, int(fight["hp"]) - int(_combat.weapon("fists")["damage"]))
		_flash(_player)
		_brawl_goes_on(b)
	_message_cell = player_cell()
	_hud.show_message("Rissa", told)
	save_world()


## One move of a villager who fights the player. True when the fight is over.
func _foe_acts(id: String, v: Node2D) -> bool:
	var p: Dictionary = people_by_id[id]
	var police: bool = p.get("job", "") == "police_officer"
	var arm := _combat.arms(p, int(population.get("seed", 0)))
	var near := v.position.distance_to(_player.position) <= float(_combat.weapon("fists")["range"]) * _tile_size
	if police and near:
		_arrest_now()
		return true
	if police and fight["held"] == "":
		arm = "fists"
	var w := _combat.weapon(arm)
	if v.position.distance_to(_player.position) > float(w["range"]) * _tile_size or (w["gun"] and not _clear_line(v.position, _player.position)):
		v.walk(_points(_cell_of(v), player_cell()), false)
		_foes[id] = 0.4
		return false
	v.walk([] as Array[Vector2], false)
	_foes[id] = float(w["seconds"]) + 0.4
	v.do("hit", 0.35)
	if w["gun"]:
		_combat_view.shot(v.position, _player.position)
	if not _combat.hits(arm, police, randf() * 100.0):
		return false
	fight["hp"] = int(fight["hp"]) - int(w["damage"])
	_flash(_player)
	if fight["hp"] > 0:
		return false
	_player_down()
	return true


func _flash(n: CanvasItem) -> void:
	n.self_modulate = Color(1.0, 0.45, 0.45)
	n.create_tween().tween_property(n, "self_modulate", Color.WHITE, 0.2)
	_effects.sparks((n as Node2D).position)


## The Attack button.
func attack() -> void:
	if not _can_fight() or _attack_wait > 0.0:
		return
	var w := _combat.weapon(fight["held"])
	_attack_wait = float(w["seconds"])
	_aim = Combat.pick(_player.position, Vector2.ZERO, _aim, _targets())
	if _aim == "":
		return
	var id := _aim
	var v: Node2D = _views[id]
	_hud.hide_message()
	_player.do("hit", 0.3)
	if w["gun"]:
		if int(fight["ammo"]) <= 0:
			_message_cell = player_cell()
			_hud.show_message(_texts()["pocket_title"], "Niente cartucce. Si comprano in Municipio.")
			return
		fight["ammo"] = int(fight["ammo"]) - 1
		_combat_view.shot(_player.position, v.position)
	_offence(id)
	if not _combat.hits(fight["held"], false, randf() * 100.0):
		v.say("Mancato!", 1.2, _camera.zoom.x)
	else:
		_npc_hp[id] = int(_npc_hp.get(id, _combat.data["health"])) - int(w["damage"])
		_flash(v)
		if _npc_hp[id] <= 0:
			_npc_down(id)
			return
		v.say("Ahi!", 1.2, _camera.zoom.x)
	_react(id, v)


## The first blow on someone today is a crime: fine, cells, talk.
func _offence(id: String) -> void:
	var o: Dictionary = _combat.data["offence"]["fists" if fight["held"] == "" else "weapon"]
	if fight["held"] == "" and _attackers.has(id):
		return  # self-defence (D-151)
	if int(_offended.get(id, 0)) >= int(o["hours"]):
		return
	var first := not _offended.has(id)
	_offended[id] = int(o["hours"])
	arrest_hours = maxi(arrest_hours, int(o["hours"]))
	_player_fine(Business.OUTSIDE, int(float(o["fine_cents"]) * _market.cpi(market)), "multa per aggressione")
	_player_deed(str(o["deed"]), "", [id])
	if first:
		var r: Dictionary = relations.get(id, PlayerRelations.empty())
		r["warmth"] = clampi(int(r["warmth"]) + int(_combat.data["warmth"]), -100, 100)
		relations[id] = r
	for q: String in _views:
		if people_by_id[q].get("job", "") == "police_officer" and is_instance_valid(_views[q]) and not _foes.has(q) \
				and _views[q].position.distance_to(_player.position) <= float(_combat.data["police_sight"]) * _tile_size:
			_foes[q] = 0.8
			_views[q].say("Fermo, polizia!", 2.0, _camera.zoom.x)


func _react(id: String, v: Node2D) -> void:
	var p: Dictionary = people_by_id[id]
	if _foes.has(id):
		return
	if p.get("job", "") == "police_officer" or _combat.fights_back(p):
		_foes[id] = 0.6
		return
	var out: Variant = _way_in_out(v.place_id)
	if out != null:
		v.hurry = true
		v.walk(_points(_cell_of(v), out), true)


func _npc_down(id: String) -> void:
	_foes.erase(id)
	_npc_hp.erase(id)
	_aim = ""
	fight["out"][id] = int(_calendar.next_wake(clock.total_minutes))
	var body: Node2D = _views[id]
	body.do("lie")
	get_tree().create_timer(2.5).timeout.connect(func() -> void:
		if is_instance_valid(body):
			body.queue_free())
	_views.erase(id)
	_message_cell = player_cell()
	_hud.show_message("A terra", "%s perde i sensi. L'ambulanza porta via la persona ferita, al poliambulatorio." % NpcCard.title_of(people_by_id[id], knows(id, "name")))
	save_world()


func _end_fight() -> void:
	_foes.clear()
	_npc_hp.clear()
	_aim = ""


func _player_down() -> void:
	var police: bool = _foes.keys().any(func(q: String) -> bool: return people_by_id[q].get("job", "") == "police_officer")
	_end_fight()
	fight["hp"] = int(_combat.data["ko_health"])
	if police:
		_arrest_now()
		return
	for q: String in _attackers:  # whoever started it answers for it (D-151)
		_crime_solved({"kind": "rissa", "who": [q], "crime_day": clock.day()})
	visit = {}
	fast_forward(clock.total_minutes + int(_combat.data["ko_minutes"]))
	enter_zone(str(_quirks.data["player_sick"]["clinic_zone"]), "entrance")
	_message_cell = player_cell()
	_hud.show_message("Poliambulatorio", "Hai perso i sensi. Ti risvegli qui dopo due ore. " + _care_hurt())
	save_world()


## Straight to the cells; weapons are taken away.
func _arrest_now(why: String = "La polizia locale ti ha arrestato per aggressione.") -> void:
	_end_fight()
	_offended.clear()
	fight["owned"] = []
	fight["held"] = ""
	visit = {}
	if politics["mayor"] == PLAYER_ID:
		_politics.fall(politics, Calendar.date_of(clock.day()))
	var lost := _bail_back(false)
	_serve()
	_to_cell()
	_message_cell = player_cell()
	var told := "%s Esci dalla cella %s. Le armi sono sequestrate e le multe si pagano in banca. %s" % [why, _jail_end(), lost]
	_diary_note(told)
	_hud.show_message("Arresto", told)
	save_world()


# --- the player's cell (D-143) -----------------------------------------------------------

const JAIL_ZONE := "int_municipio"
const JAIL_CELL := Rect2i(5, 1, 3, 2)
const JAIL_SPOT := Vector2i(6, 2)
const JAIL_GAPS: Array[Vector2i] = [Vector2i(3, 3), Vector2i(7, 3)]  # shut while the player is inside


## The hours to serve become game time, after any stay already running.
func _serve() -> void:
	var mins := maxi(15, roundi(float(arrest_hours) * 60.0 / float(maxi(1, Config.get_int("time.days_per_played_day", 7)))))
	var serious := not _legal.data.is_empty() and arrest_hours >= int(_legal.data["cell"]["serious_hours"])
	jail_case = {"lawyer": false, "serious": serious or (jail_until > 0 and jail_case["serious"])}
	arrest_hours = 0
	escaped = 0
	jail_until = maxi(jail_until, ceili(clock.total_minutes)) + mins


func _jail_end() -> String:
	var days := floori(jail_until / 1440.0) - floori(clock.total_minutes / 1440.0)
	var at := "alle %02d:%02d" % [jail_until % 1440 / 60, jail_until % 60]
	return at if days == 0 else ("domani " + at if days == 1 else "tra %d giorni %s" % [days, at])


func _to_cell() -> void:
	enter_zone(JAIL_ZONE, "entrance")
	place_player(JAIL_SPOT)
	_update_camera(true)


## Both cells are shut for walkers too, as long as the player is held.
func _update_cells() -> void:
	if current_zone.id == JAIL_ZONE:
		current_zone.set_blocked(JAIL_GAPS, jail_until > 0)
		_pathing = Pathing.new(current_zone)


func _jail_tick() -> void:
	if escaped > 0 and jail_until == 0 and not _transitioning and _player.input_enabled and current_zone != null:
		for id: String in _views:
			var v: Node2D = _views[id]
			if is_instance_valid(v) and people_by_id[id].get("job", "") == "police_officer" and v.position.distance_to(_player.position) <= float(_legal.data["escape"]["sight"]) * _tile_size:
				arrest_hours = maxi(arrest_hours, escaped)
				_arrest_now("La polizia locale ti ha riconosciuto e ti ha ripreso.")
				return
	if jail_until == 0 or _transitioning or current_zone == null:
		return
	if clock.total_minutes >= jail_until:
		if _player.input_enabled:  # not in the middle of a talk
			_release()
	elif current_zone.id != JAIL_ZONE or not JAIL_CELL.has_point(player_cell()):
		_to_cell()


func _release(told: String = "La polizia locale ti ha rilasciato e ti ha restituito il telefono.") -> void:
	jail_until = 0
	enter_zone(WorldData.START_ZONE, "municipio_out")
	_message_cell = player_cell()
	_diary_note(told)
	_hud.show_message("Sei fuori", told)
	save_world()


## The bunk: wait, or talk through the bars with whoever is there.
func _cell_menu() -> void:
	var options: Array = [{"id": "wait", "label": "Aspetta"}]
	var guard := false
	for id: String in _views:
		var v: Node2D = _views[id]
		if not is_instance_valid(v) or v.is_walking() or not people_by_id.has(id):
			continue
		var who := ": " + NpcCard.title_of(people_by_id[id], true) if knows(id, "name") else ""
		if v.place_id == Custody.CELLS:
			options.append({"id": id, "label": "Parla con chi è nell'altra cella" + who})
		elif not guard and people_by_id[id].get("job", "") == "police_officer":
			guard = true
			options.append({"id": id, "label": "Chiama la guardia" + who})
	var text := "Esci %s." % _jail_end()
	if not economy.is_empty() and not _legal.data.is_empty():
		var c: Dictionary = _legal.data["cell"]
		var m := clock.minute_of_day()
		if jail_case["lawyer"]:
			text += " L'avvocato ha già fatto quello che poteva."
		elif _cell_lawyer().is_empty():
			text += " Nessun avvocato disponibile."
		elif m < int(c["from"]) or m >= int(c["to"]):
			text += " L'avvocato viene dalle %d alle %d." % [int(c["from"]) / 60, int(c["to"]) / 60]
		else:
			options.append({"id": "lawyer", "label": "Chiama l'avvocato — %s\n%d%%: pena rimasta dimezzata" % [Purse.money(_cell_fee()), int(c["win"])]})
		if jail_case["serious"]:
			text += " Reato grave: niente cauzione, se l'avvocato non la ottiene."
		else:
			options.append({"id": "bail", "label": "Paga la cauzione — %s\nTorna al risveglio, se non ti arrestano di nuovo" % Purse.money(_bail_now())})
	if not _legal.data.is_empty():
		var friend := _cell_visitor()
		if friend != "":
			options.append({"id": "visit", "label": "Ricevi la visita di %s" % NpcCard.title_of(people_by_id[friend], knows(friend, "name"))})
		if not jail_case.get("tried", false):
			options.append({"id": "escape", "label": "Prova a scappare — %d%%\nSe ti prendono, resti dentro di più" % _escape_pct()})
	_ask("cell", "In cella", text, options)


## Who comes to see the player now (D-150), "" if nobody.
func _cell_visitor() -> String:
	var v: Dictionary = _legal.data["visit"]
	var m := clock.minute_of_day()
	var best := ""
	if jail_case.get("visited", false) or m < int(v["from"]) or m >= int(v["to"]):
		return best
	for p: Dictionary in living():
		var w := int(relations.get(p["id"], {}).get("warmth", 0))
		if int(p["age"]) >= 18 and not p.get("tourist", false) and w >= int(v["warmth"]) and quirk_today(p) != "sick" and not Custody.is_held(custody, p["id"], clock.day(), m) \
				and (best == "" or w > int(relations[best]["warmth"])):
			best = p["id"]
	return best


func _cell_visit() -> void:
	var id := _cell_visitor()
	if id == "":
		return
	jail_case["visited"] = true
	_group_warm([id], int(_legal.data["visit"]["gain"]))
	var told := "%s ti porta qualcosa da mangiare e resta un po' a parlare." % NpcCard.title_of(people_by_id[id], knows(id, "name"))
	var story := Gossip.freshest(gossip, id)
	if not story.is_empty() and not PLAYER_ID in story["who"]:
		told += " Ti racconta: %s" % story_text(story)
	fast_forward(mini(jail_until, ceili(clock.total_minutes) + int(_legal.data["visit"]["minutes"])))
	_message_cell = player_cell()
	_diary_note(told)
	_hud.show_message("Una visita", told)
	save_world()


func _escape_pct() -> int:
	var e: Dictionary = _legal.data["escape"]
	return int(e["pct"]) + (0 if _someone_here("police_officer") else int(e["alone"]))


func _try_escape() -> void:
	if jail_case.get("tried", false):
		return
	jail_case["tried"] = true
	var span := maxi(1, Config.get_int("time.days_per_played_day", 7))
	var more := int(_legal.data["escape"]["hours"])
	_message_cell = player_cell()
	if absi(hash([int(population.get("seed", 0)), jail_until, "evasione"])) % 100 >= _escape_pct():
		jail_until += roundi(more * 60.0 / span)
		_hud.show_message("In cella", "La serratura fa rumore e ti scoprono. Esci %s." % _jail_end())
		save_world()
		return
	var left := ceili((jail_until - clock.total_minutes) * span / 60.0) + more
	_release("Sei fuori dalla cella, di nascosto. Stai lontano dalla polizia: ti cercano.")
	escaped = left
	_player_deed("evasione", "bld_municipio", _staff_of("bld_municipio"))
	save_world()


## The town's lawyer, {} when there is none or they are in a cell too.
func _cell_lawyer() -> Dictionary:
	for p: Dictionary in living():
		if _legal.at_work([p]) and not Custody.is_held(custody, p["id"], clock.day(), clock.minute_of_day()):
			return p
	return {}


func _cell_fee() -> int:
	return _legal.cell_fee(_vmoney.wage(_job_def(str(_legal.data["job"]))))


func _bail_now() -> int:
	var hours := (jail_until - clock.total_minutes) / 60.0 * maxi(1, Config.get_int("time.days_per_played_day", 7))
	return _legal.bail(hours, _market.cpi(market) if not _market.data.is_empty() else 1.0)


func _call_lawyer() -> void:
	var p := _cell_lawyer()
	if p.is_empty() or jail_case["lawyer"] or not _charge(_lawyer_account(), _cell_fee(), "avvocato: arresto"):
		return
	jail_case["lawyer"] = true
	var told := "%s parla con il giudice, ma la pena resta quella. Esci %s."
	if _legal.cell_won(absi(hash([int(population.get("seed", 0)), jail_until, "avvocato in cella"])) % 100):
		var left := jail_until - clock.total_minutes
		jail_until = ceili(clock.total_minutes + left * float(_legal.data["cell"]["cut"]))
		told = "%s ottiene metà della pena rimasta" + (" e la possibilità di pagare la cauzione" if jail_case["serious"] else "") + ". Esci %s."
		jail_case["serious"] = false
	told = told % [NpcCard.title_of(p, true), _jail_end()]
	_message_cell = player_cell()
	_diary_note(told)
	_hud.show_message("Avvocato", told)
	save_world()


func _pay_bail() -> void:
	var cents := _bail_now()
	if jail_case["serious"] or not _charge(Business.OUTSIDE, cents, "cauzione"):
		return
	bail_paid = cents
	_release("Hai pagato %s di cauzione. Li riavrai al risveglio, se non ti arrestano di nuovo." % Purse.money(cents))


## The bail comes back, or is lost with a new arrest. Returns the news.
func _bail_back(back: bool) -> String:
	var cents := bail_paid
	bail_paid = 0
	if cents <= 0 or economy.is_empty():
		return ""
	if not back:
		return "Hai perso la cauzione di %s. " % Purse.money(cents)
	var r := _purse.pay(economy, Business.OUTSIDE, Purse.PLAYER, cents, "cauzione restituita", clock.day(), clock.minute_of_day())
	if r["ok"]:
		economy = r["state"]
	return "Ti hanno restituito la cauzione di %s. " % Purse.money(cents) if r["ok"] else ""


## Waiting ends at the release, or at the morning when a night comes first.
func _cell_choice(id: String) -> void:
	if jail_until <= clock.total_minutes:
		return  # the door is already opening
	if id == "lawyer":
		_call_lawyer()
		return
	if id == "bail":
		_pay_bail()
		return
	if id == "visit":
		_cell_visit()
		return
	if id == "escape":
		_try_escape()
		return
	if id != "wait":
		open_dialogue(id)
		return
	var collapse := int(_calendar.data["collapse"])
	var night := (floori((clock.total_minutes - collapse) / 1440.0) + 1) * 1440 + collapse
	if jail_until < night:
		fast_forward(jail_until)
		_release()
	else:
		_sleep_until_morning(false)


func _weapon_choice(id: String) -> void:
	fight["held"] = "" if fight["held"] == id else id
	_message_cell = player_cell()
	_hud.show_message(_texts()["pocket_title"], ("Hai in mano: %s." if fight["held"] != "" else "Hai riposto: %s.") % _combat.weapon(id)["label"])
	save_world()


func _buy_rifle() -> String:
	var cents := int(float(_combat.data["licence_cents"]) * _market.cpi(market))
	if arrest_hours > 0 or not fines_due.is_empty() or int(_rep.town(reputation, _alive_ids())["score"]) < int(_combat.data["licence_floor"]):
		return "Domanda respinta: hai multe o denunce aperte, oppure in paese si parla male di te."
	if not _charge(Business.OUTSIDE, cents, "porto d'armi e fucile"):
		return ""
	fight["owned"].append("rifle")
	fight["ammo"] = int(fight["ammo"]) + int(_combat.data["ammo"]["box"])
	return "Licenza concessa. Il fucile da caccia è nella tasca, con %d cartucce: da lì puoi impugnarlo." % int(_combat.data["ammo"]["box"])


func _ammo_price() -> int:
	return _market.price(_prices(), str(_combat.data["ammo"]["good"]))


func _buy_ammo() -> String:
	if not _charge(Business.OUTSIDE, _ammo_price(), "cartucce"):
		return ""
	market = Market.note(_prices(), str(_combat.data["ammo"]["good"]))
	fight["ammo"] = int(fight["ammo"]) + int(_combat.data["ammo"]["box"])
	return "Adesso hai %d cartucce." % int(fight["ammo"])


# --- groups (D-135) ---------------------------------------------------------------------

func _group_cents(key: String) -> int:
	return int(float(_groups.data[key]) * _market.cpi(market))


func _group_pay(from: String, to: String, cents: int, reason: String) -> bool:
	var r := _purse.pay(economy, from, to, cents, reason, clock.day(), clock.minute_of_day())
	economy = r["state"]
	return r["ok"]


## Dead people leave every group.
func _group_clean() -> void:
	var here := func(i: String) -> bool: return people_by_id.has(i) and Lifecycle.is_alive(people_by_id[i])
	for k in ["mine", "town"]:
		if not groups[k].is_empty():
			groups[k]["members"] = (groups[k]["members"] as Array).filter(here)
	if not groups["town"].is_empty() and not here.call(groups["town"]["leader"]):
		groups["town"] = {}


func _group_text() -> String:
	_group_clean()
	var g: Dictionary = groups["mine"]
	var out := "" if groups["town"].get("joined", false) else _groups.text("none")
	if not g.is_empty():
		var names := ", ".join(PackedStringArray(g["members"].filter(func(i: String) -> bool: return knows(i, "name")).map(func(i: String) -> String: return NpcCard.title_of(people_by_id[i], true))))
		out = _groups.text(g["kind"], {"n": g["members"].size(), "names": "" if names == "" else " (%s)" % names, "cash": Purse.money(Purse.balance(economy, Groups.ACCOUNT)),
			"fee": Purse.money(_group_cents("fee")), "shops": g["paying"].size(), "min": int(_groups.data["clan_min"])}) + _groups.text("meet_hint")
		if g["name"] != "":
			out = _groups.text("name_now", {"name": g["name"]}) + out
		if g["vice"] in g["members"]:
			out += _groups.text("vice_now", {"name": NpcCard.title_of(people_by_id[g["vice"]], true)})
	var t: Dictionary = groups["town"]
	if t.get("joined", false):
		out += ("" if out == "" else "\n") + _groups.text("joined", {"name": _mayor_name(t["leader"]), "n": t["members"].size() + 2})
	return out


func open_group() -> void:
	var told := _group_text()
	var g: Dictionary = groups["mine"]
	var options: Array = []
	if g.is_empty():
		options = [{"id": "club", "label": _groups.text("found_club")}, {"id": "clan", "label": _groups.text("found_clan")}]
	else:
		if g["kind"] == "club" and not g["members"].is_empty():
			options.append({"id": "dinner", "label": _groups.text("dinner", {"cents": Purse.money(_group_cents("dinner") * (g["members"].size() + 1))})})
		if _group_meeting(clock.minute_of_day()) and current_zone.building_id == str(_groups.data["dinner_to"]) and g["met"] != clock.day() and not g["members"].is_empty():
			options.append({"id": "meet", "label": _groups.text("meet")})
		options.append({"id": "name", "label": _groups.text("name")})
		if not g["members"].is_empty():
			options.append({"id": "vice", "label": _groups.text("vice")})
		options.append({"id": "close", "label": _groups.text("close")})
	if groups["town"].get("joined", false):
		options.append({"id": "leave", "label": _groups.text("leave", {"name": _mayor_name(groups["town"]["leader"])})})
	_ask("group", _groups.text("title"), told, options)


func _group_meeting(minute: int) -> bool:
	return minute >= int(_groups.data["meet"][0]) and minute < int(_groups.data["meet"][1])


## The name or the deputy picked from the list.
func _group_pick(id: String) -> void:
	var g: Dictionary = groups["mine"]
	if g.is_empty():
		return
	var told := ""
	if id.begins_with("n:"):
		g["name"] = id.substr(2)
		told = _groups.text("named", {"name": g["name"]})
	elif id in g["members"]:
		g["vice"] = id
		told = _groups.text("vice_done", {"name": NpcCard.title_of(people_by_id[id], true)})
	_message_cell = player_cell()
	_hud.show_message(_groups.text("title"), told)
	save_world()


func _group_choice(id: String) -> void:
	if id == "name":
		_ask("group_pick", _groups.text("name"), "", (_groups.data["names"][groups["mine"]["kind"]] as Array).map(func(n: String) -> Dictionary: return {"id": "n:" + n, "label": n}))
		return
	if id == "vice":
		_ask("group_pick", _groups.text("vice"), "", (groups["mine"]["members"] as Array).map(func(i: String) -> Dictionary: return {"id": i, "label": NpcCard.title_of(people_by_id[i], true)}))
		return
	var told := ""
	var g: Dictionary = groups["mine"]
	match id:
		"club", "clan":
			groups["mine"] = Groups.found(id)
			told = _groups.text("founded_" + id)
		"meet":
			g["met"] = clock.day()
			_group_warm(g["members"], int(_groups.data["weekly_warmth"]))
			fast_forward(clock.total_minutes + 30)
			told = _groups.text("met")
		"dinner":
			told = _groups.text("dinner_done")
			if _group_pay(Groups.ACCOUNT, str(_groups.data["dinner_to"]), _group_cents("dinner") * (g["members"].size() + 1), "cena del circolo"):
				_group_warm(g["members"], int(_groups.data["dinner_warmth"]))
			else:
				told = _groups.text("dinner_poor")
		"close":
			told = _groups.text("closed")
			if g["caught"] != "":  # too late: somebody has already told the police
				told += " " + _clan_caught(g["caught"])
			_group_close()
		"leave":
			groups["town"]["joined"] = false
			told = _groups.text("left")
	_hud.show_message(_groups.text("title"), told)
	save_world()


func _group_warm(ids: Array, by: int) -> void:
	for id: String in ids:
		var r: Dictionary = relations.get(id, PlayerRelations.empty())
		r["warmth"] = clampi(int(r["warmth"]) + by, -100, 100)
		relations[id] = r


## The club's money goes back to the members, the odd cents to the bar.
func _group_close() -> void:
	var members: Array = groups["mine"]["members"]
	var left := Purse.balance(economy, Groups.ACCOUNT)
	for id: String in members:
		_group_pay(Groups.ACCOUNT, people_by_id[id]["household"], left / members.size(), "cassa del circolo")
	_group_pay(Groups.ACCOUNT, str(_groups.data["dinner_to"]), Purse.balance(economy, Groups.ACCOUNT), "cassa del circolo")
	groups["mine"] = {}


## The shop `p` is working in right now, "" if none.
func _group_shop(p: Dictionary) -> String:
	var b := str(_workplaces.get(p.get("job", ""), ""))
	return b if _on_call == "" and b != "" and npc_where(p, clock.minute_of_day()) == b and economy["accounts"].has(b) else ""


func _group_topics(p: Dictionary) -> Array:
	var out: Array = []
	if _groups.data.is_empty() or economy.is_empty() or int(p["age"]) < 18 or p.get("tourist", false):
		return out
	var g: Dictionary = groups["mine"]
	var t: Dictionary = groups["town"]
	if not g.is_empty() and not p["id"] in g["members"] and _on_call == "":
		out.append("topic_" + g["kind"])
	if _groups.can_squeeze(g, p, _group_shop(p)):
		out.append("topic_pay")
	if t.get("leader", "") == p["id"] and not t["joined"]:
		out.append("topic_join")
	return out


func _group_asked(npc_id: String, p: Dictionary, topic: String) -> void:
	var g: Dictionary = groups["mine"]
	var roll := func(tag: String) -> int: return absi(hash([int(population.get("seed", 0)), clock.day(), npc_id, tag])) % 100
	var rel := _with_fame(npc_id, relations.get(npc_id, PlayerRelations.empty()))
	var key := ""
	match topic:
		"topic_join":
			key = "join" if Reputation.opinion(reputation, npc_id) >= -10 else "join_no"
			groups["town"]["joined"] = key == "join"
		"topic_pay":
			var b := _group_shop(p)
			key = _groups.squeeze(g, p, b, fight["held"] != "", clock.day(), roll.call("pizzo"), roll.call("denuncia"))
			if key in ["yes", "no", "report"]:
				_player_deed("racket", b, [npc_id])
				_group_warm([npc_id], int(_groups.data["warmth"]))
			key = key if key == "again" else "pay_" + key
		_:
			key = _groups.invite(g, p, rel, clock.day(), roll.call("gruppo"))
			if key == "shocked":
				_group_warm([npc_id], int(_groups.data["warmth"]))
			key = key + "_" + g["kind"] if key in ["yes", "no"] else key
	_hud.dialogue_panel.add_line(NpcCard.title_of(p, knows(npc_id, "name")), _groups.text("say_" + key, {"fee": Purse.money(_group_cents("fee"))}), false)
	save_world()
	Log.info("World", "gruppo: %s risponde %s" % [npc_id, key])


func _clan_caught(who: String) -> String:
	var fine := _group_cents("fine")
	_player_fine(Business.OUTSIDE, fine, "multa per associazione ed estorsione")
	arrest_hours = maxi(arrest_hours, int(_groups.data["hours"]))
	_player_deed("racket", "bld_municipio", _staff_of("bld_municipio"))
	groups["mine"]["caught"] = ""
	return _groups.text("news_caught_" + who) + " " + _groups.text("news_fined", {"fine": Purse.money(fine), "fee": _fee_text(_fine_lawyer(Purse.PLAYER, fine))})


## A new wake-up: fees, protection money, who talks, a villager's club.
func _groups_week() -> PackedStringArray:
	var out := PackedStringArray()
	if _groups.data.is_empty() or economy.is_empty():
		return out
	_group_clean()
	var seed := int(population.get("seed", 0))
	var g: Dictionary = groups["mine"]
	if g.get("kind", "") == "club":
		for id: String in g["members"]:
			_group_pay(people_by_id[id]["household"], Groups.ACCOUNT, _group_cents("fee"), "quota del circolo")
		_group_warm(g["members"], int(_groups.data["weekly_warmth"]))
	elif g.get("kind", "") == "clan":
		var rolls := {}
		for k: String in g["paying"] + g["members"]:
			rolls[k] = Calendar.weekly(absi(hash([seed, clock.day(), k, "parla"])) % 100)
		var who := _groups.talks(g, people_by_id, rolls)
		if who != "":
			out.append(_clan_caught(who))
			_group_close()
		else:
			out.append_array(_clan_money(g))
	g = groups["mine"]
	if not g.is_empty() and g["vice"] in g["members"]:
		var vice: String = g["vice"]
		var friends := living().filter(func(p: Dictionary) -> bool: return int((links.get(NpcInteractions.key(vice, p["id"]), {}).get("warmth", {}) as Dictionary).get(p["id"], 0)) > 0)
		var got := _groups.recruit(g, friends, Calendar.weekly(absi(hash([seed, clock.day(), vice, "recluta"])) % 100))
		if got != "":
			out.append(_groups.text("news_vice", {"vice": NpcCard.title_of(people_by_id[vice], true), "name": NpcCard.title_of(people_by_id[got], true)}))
	_town_club(seed, out)
	return out


func _clan_money(g: Dictionary) -> PackedStringArray:
	var got := 0
	for b: String in g["paying"]:
		var cents := _groups.racket(Purse.balance(economy, b))
		if cents > 0 and _group_pay(b, Purse.PLAYER, cents, "pizzo"):
			got += cents
	if got == 0:
		return PackedStringArray()
	var share: int = got / (g["members"].size() + 1)
	for id: String in g["members"]:
		_group_pay(Purse.PLAYER, people_by_id[id]["household"], share, "parte del clan")
	return PackedStringArray([_groups.text("news_pay", {"cents": Purse.money(got), "mine": Purse.money(got - share * g["members"].size())})])


## The club a villager leads: founded, joined and paid for on its own.
func _town_club(seed: int, out: PackedStringArray) -> void:
	var t: Dictionary = groups["town"]
	var pool := Politics.voters(living()).filter(func(p: Dictionary) -> bool:
		return not p.get("tourist", false) and int(p["traits"].get("extraversion", 50)) >= (int(_groups.data["npc_trait"]) if t.is_empty() else 50) and (t.is_empty() or (p["id"] != t["leader"] and not p["id"] in t["members"])))
	if t.is_empty():
		if not pool.is_empty() and absi(hash([seed, clock.day(), "circolo"])) % 100 < int(_groups.data["npc_pct"]):
			var lead: Dictionary = pool[absi(hash([seed, clock.day(), "chi fonda"])) % pool.size()]
			groups["town"] = {"leader": lead["id"], "members": [], "joined": false}
			out.append(_groups.text("news_club", {"name": _mayor_name(lead["id"])}))
		return
	if t["members"].size() < int(_groups.data["npc_max"]) and not pool.is_empty():
		t["members"].append(pool[absi(hash([seed, clock.day(), "chi entra"])) % pool.size()]["id"])
	var bar := str(_groups.data["dinner_to"])
	for id: String in t["members"] + [t["leader"]]:
		_group_pay(people_by_id[id]["household"], bar, _group_cents("fee"), "serata del circolo")
	if t["joined"]:
		if _group_pay(Purse.PLAYER, bar, _group_cents("fee"), "serata del circolo"):
			_group_warm(t["members"] + [t["leader"]], int(_groups.data["weekly_warmth"]))


# --- ideas and pacts (D-152) -----------------------------------------------------------

func _bond_topics(p: Dictionary) -> Array:
	var out: Array = []
	if economy.is_empty() or int(p["age"]) < 18 or p.get("tourist", false):
		return out
	if bonds["idea"] != "" and not p["id"] in bonds["believers"]:
		out.append({"id": "bond_idea", "label": _bonds.text("topic_idea", {"label": _bonds.idea(bonds["idea"])["label"]}), "keywords": []})
	if _bonds.can_pact(bonds, p, relations.get(p["id"], {})):
		out.append({"id": "bond_pact", "label": _bonds.text("topic_pact"), "keywords": []})
	elif bonds["pacts"].has(p["id"]):
		var due := int(bonds["pacts"][p["id"]]["due"])
		out.append({"id": "bond_keep", "label": _bonds.text("topic_keep", {"cents": Purse.money(due)}), "keywords": []} if due > 0 \
			else {"id": "bond_favour", "label": _bonds.text("topic_favour"), "keywords": []})
	return out


func _bond_asked(npc_id: String, p: Dictionary, what: String) -> void:
	var rel: Dictionary = _with_fame(npc_id, relations.get(npc_id, PlayerRelations.empty()))
	var key := ""
	var cents := 0
	var pact: Dictionary = bonds["pacts"].get(npc_id, {})
	match what:
		"idea":
			if bonds["idea"] == "":
				return
			key = _bonds.pitch(bonds, p, rel, clock.day(), absi(hash([int(population.get("seed", 0)), clock.day(), npc_id, "idea"])) % 100)
		"pact":
			if not _bonds.can_pact(bonds, p, relations.get(npc_id, {})):
				return
			bonds["pacts"][npc_id] = {"used": -99, "due": 0, "left": 0}
			key = "pact"
		"favour":
			if pact.is_empty():
				return
			cents = int((Purse.balance(economy, p["household"]) - int(_bonds.data["pact"]["keep"])) * float(_bonds.data["pact"]["give_share"]))
			if clock.day() - int(pact["used"]) < int(_bonds.data["pact"]["rest"]):
				key = "rest"
			elif cents <= 0 or not _group_pay(p["household"], Purse.PLAYER, cents, "patto di aiuto"):
				key = "broke"
			else:
				key = "gave"
				pact["used"] = clock.day()
		"keep":
			if int(pact.get("due", 0)) <= 0 or not _charge(p["household"], int(pact["due"]), "patto di aiuto"):
				return
			pact["due"] = 0
			_group_warm([npc_id], int(_bonds.data["pact"]["kept_warmth"]))
			key = "kept"
		_:
			return
	_hud.dialogue_panel.add_line(NpcCard.title_of(p, knows(npc_id, "name")), _bonds.text("say_" + key, {"cents": Purse.money(cents)}), false)
	save_world()
	Log.info("World", "%s: %s risponde %s" % [what, npc_id, key])


func open_idea() -> void:
	var options: Array = []
	var told := _bonds.text("none")
	if bonds["idea"] != "":
		var all := Politics.voters(living()).size()
		told = _bonds.text("now", {"label": _bonds.idea(bonds["idea"])["label"], "n": bonds["believers"].size(), "all": all, "need": ceili(all * int(_bonds.data["majority_pct"]) / 100.0)})
		options.append({"id": "drop", "label": _bonds.text("drop")})
	else:
		for id: String in _bonds.data["ideas"]:
			if not id in bonds["done"]:
				options.append({"id": id, "label": _bonds.idea(id)["label"]})
		if options.is_empty():
			told = _bonds.text("all_done")
	_ask("idea", _bonds.text("title"), told, options)


func _idea_choice(id: String) -> void:
	bonds["idea"] = "" if id == "drop" else id
	bonds["believers"] = []
	bonds["asked"] = {}
	_message_cell = player_cell()
	_hud.show_message(_bonds.text("title"), _bonds.text("dropped") if id == "drop" else _bonds.text("chosen", {"label": _bonds.idea(id)["label"]}))
	save_world()


func _bonds_week() -> PackedStringArray:
	var out := PackedStringArray()
	if economy.is_empty():
		return out
	var seed := int(population.get("seed", 0))
	var voters := Politics.voters(living())
	var ids := {}
	for p: Dictionary in voters:
		ids[p["id"]] = true
	bonds["believers"] = (bonds["believers"] as Array).filter(func(i: String) -> bool: return ids.has(i))
	for id: String in bonds["pacts"].keys():
		if not ids.has(id):
			bonds["pacts"].erase(id)
	if bonds["idea"] != "":
		var friends := {}
		for k: String in links:
			var two := k.split("|")
			if two.size() != 2 or not ids.has(two[0]) or not ids.has(two[1]):
				continue
			for i in 2:
				# the friend listens to people they like
				if int((links[k].get("warmth", {}) as Dictionary).get(two[1 - i], 0)) >= int(_bonds.data["friend_warmth"]):
					friends.get_or_add(two[i], []).append(two[1 - i])
		_bonds.spread(bonds, friends, func(i: String) -> int: return Calendar.weekly(absi(hash([seed, clock.day(), i, "convince"])) % 100))
		if _bonds.passes(bonds, voters.size()):
			var d := _bonds.idea(bonds["idea"])
			if _group_pay("comune", str(d["to"]), int(float(d["cents"]) * _market.cpi(market)), "idea: " + str(d["label"])):
				bonds["done"].append(bonds["idea"])
				politics["order"] = str(d.get("event", politics["order"]))
				bonds["idea"] = ""
				bonds["believers"] = []
				bonds["asked"] = {}
				out.append(str(d["done"]))
				_player_deed("sindaco_bene", "bld_municipio", _staff_of("bld_municipio"))
			else:
				out.append(_bonds.text("poor"))
	var ask := int(float(_bonds.data["pact"]["ask_cents"]) * _market.cpi(market))
	var r := _bonds.pact_week(bonds, ask, func(i: String) -> int: return Calendar.weekly(absi(hash([seed, clock.day(), i, "patto"])) % 100))
	for id: String in r["asked"]:
		out.append(_bonds.text("news_ask", {"name": NpcCard.title_of(people_by_id[id], true), "cents": Purse.money(ask)}))
	for id: String in r["broken"]:
		out.append(_bonds.text("news_broken", {"name": NpcCard.title_of(people_by_id[id], true)}))
		_group_warm([id], int(_bonds.data["pact"]["broken_warmth"]))
		_player_deed("promessa_mancata", "", [id])
	return out


# --- smuggling of protected animals (D-126) --------------------------------------------

func _smuggle_cents(cents: int) -> int:
	return int(float(cents) * (_market.cpi(market) if not _market.data.is_empty() else 1.0))


func _crate_text() -> String:
	return _smuggling.text("crate" if smuggle["mornings"] < int(_smuggling.data["buyer_mornings"]) else "crate_late", smuggle["animal"])


## The player proposes it to `p`, naming the animal ("?" = not named).
func _smuggle_proposed(npc_id: String, p: Dictionary, animal: String) -> void:
	var date := Calendar.date_of(clock.day())
	var key := _smuggling.answer(smuggle, p, int(relations.get(npc_id, {}).get("familiarity", 0)), date)
	if key == "yes" and animal == "?":
		key = "which"
	_hud.dialogue_panel.add_line(NpcCard.title_of(p, knows(npc_id, "name")), _smuggling.text("say_" + key), false)
	if key == "shocked":
		_player_deed("proposta_contrabbando", "", [npc_id])
	elif key == "yes":
		Smuggling.offer(smuggle, animal, date)
		_hud.dialogue_panel.add_line("Gioco", _smuggling.text("told"), true)
		_diary_note(_smuggling.text("told"))
	save_world()
	Log.info("World", "contrabbando: proposta a %s, %s" % [npc_id, key])


## What the wake-up brings, as a line for the message; "" if nothing.
func _smuggle_morning() -> String:
	if _smuggling.data.is_empty() or economy.is_empty():
		return ""
	var animal: String = smuggle["animal"]
	match _smuggling.morning(smuggle, absi(hash([int(population.get("seed", 0)), clock.day(), "contrabbando"])) % 100):
		"late":
			return _smuggling.text("morning_late")
		"found":
			return _smuggling.text("found", animal) + " " + _smuggle_caught()
	return ""


## Fine, cells at the next dawn, talk in town; the animal goes to the shelter.
func _smuggle_caught() -> String:
	var fine := _smuggle_cents(int(_smuggling.data["fine_cents"]))
	_player_fine(Business.OUTSIDE, fine, "multa per contrabbando di animali")
	arrest_hours = maxi(arrest_hours, int(_smuggling.data["hours"]))
	_player_deed("contrabbando", "", _staff_of("bld_rifugio"))
	Smuggling.close(smuggle, true)
	return _smuggling.text("fined", "", {"fine": Purse.money(fine), "fee": _fee_text(_fine_lawyer(Purse.PLAYER, fine))})


## The animal at the player's home or at the shelter, if it is in this zone.
func _crate_here() -> Dictionary:
	if current_zone == null or _smuggling.data.is_empty():
		return {}
	for k: Array in [["home", smuggle["animal"] if smuggle["stage"] == "hold" and residence["here"] == residence["home"] else ""], ["shelter", smuggle["rescued"]]]:
		var at: Dictionary = _smuggling.data[k[0]]
		if k[1] != "" and at["zone"] == current_zone.id:
			return {"id": k[0], "animal": k[1], "cell": Vector2i(int(at["cell"][0]), int(at["cell"][1]))}
	return {}


func _show_crate() -> void:
	var c := _crate_here()
	_zone_view.set_crate(str(c.get("animal", "")), c.get("cell", Vector2i.ZERO), _tile_size)


func _smuggle_focus(cell: Vector2i) -> Dictionary:
	var c := _crate_here()
	if not c.is_empty() and (c["cell"] - cell).length() < 1.5:
		return {"id": c["id"], "kind": "smuggling", "verb": "Guarda", "title": _smuggling.text("crate_title") if c["id"] == "home" else "Box", "text": ""}
	if smuggle["stage"] == "hold" and current_zone.id == _smuggling.data["truck"]["zone"] and _smuggling.can_deliver(smuggle, clock.minute_of_day()):
		for t: Array in _smuggling.data["truck"]["cells"]:
			if (Vector2i(int(t[0]), int(t[1])) - cell).length() < 1.5:
				return {"id": "truck", "kind": "smuggling", "verb": "Parla", "title": "Il camion", "text": ""}
	return {}


## `what`: "offer" (on the phone), "home", "shelter" or "truck".
func _smuggle_menu(what: String) -> void:
	var animal: String = smuggle["animal"]
	_message_cell = player_cell()
	match what:
		"offer":
			_ask("smuggling", _smuggling.text("title"), _smuggling.text("offer", animal, {"pay": Purse.money(_smuggle_cents(int(_smuggling.data["animals"][animal]["pay"]))),
				"fine": Purse.money(_smuggle_cents(int(_smuggling.data["fine_cents"])))}),
				[{"id": "report", "label": "Denuncia ai carabinieri forestali"}, {"id": "refuse", "label": "Rifiuta"}, {"id": "accept", "label": "Accetta"}], "Decido dopo")
		"home":
			_ask("smuggling", _smuggling.text("crate_title"), _crate_text(), [{"id": "save", "label": "Chiama il rifugio"}])
		"truck":
			_ask("smuggling", "Il camion", _smuggling.text("deliver"), [{"id": "deliver", "label": "Consegna la cassa"}], "Vai via")
		"shelter":
			_hud.show_message("Box", _smuggling.text("shelter", smuggle["rescued"]))


func _smuggle_choice(id: String) -> void:
	var animal: String = smuggle["animal"]
	var title := _smuggling.text("title")
	var told := ""
	if smuggle["stage"] == "offer" and id == "accept":
		Smuggling.accept(smuggle)
		told = _smuggling.text("accepted", animal)
	elif smuggle["stage"] == "offer" and id == "refuse":
		Smuggling.close(smuggle, false)
		told = _smuggling.text("refused")
	elif (smuggle["stage"] == "offer" and id == "report") or (smuggle["stage"] == "hold" and id == "save"):
		Smuggling.close(smuggle, true)
		_player_deed("salva_animale", "", _staff_of("bld_rifugio"))
		told = _smuggling.text("reported" if id == "report" else "saved", animal)
	elif id == "deliver" and _smuggling.can_deliver(smuggle, clock.minute_of_day()):
		title = "Il camion"
		told = _smuggle_deliver()
	if told == "":
		return
	_diary_note(told)
	_show_crate()
	save_world()
	_hud.show_message(title, told)
	Log.info("World", "contrabbando: %s, %s" % [id, animal])


## People at home are drawn by their door but do not see the street.
func _smuggle_deliver() -> String:
	var animal: String = smuggle["animal"]
	var seen_by: Array = []
	var rolls := {}
	for id: String in _views:
		var p: Dictionary = people_by_id.get(id, {})
		if p.is_empty() or not is_instance_valid(_views[id]) or npc_where(p, clock.minute_of_day()) == str(p["home"]) or (_cell_of(_views[id]) - player_cell()).length() > float(_rep.data["sight_cells"]):
			continue
		seen_by.append(p)
		rolls[id] = absi(hash([int(population.get("seed", 0)), clock.day(), id, "consegna"])) % 100
	if _smuggling.reporter(seen_by, rolls) != "":
		return _smuggling.text("caught", animal) + " " + _smuggle_caught()
	var pay := _smuggle_cents(int(_smuggling.data["animals"][animal]["pay"]))
	economy = _purse.pay(economy, Business.OUTSIDE, Purse.PLAYER, pay, "contanti", clock.day(), clock.minute_of_day(), true)["state"]
	Smuggling.close(smuggle, false)
	return _smuggling.text("delivered", animal, {"pay": Purse.money(pay)})


# --- the diary (D-122) -----------------------------------------------------------------

func _diary_note(text: String) -> void:
	Diary.note(diary, Calendar.date_of(clock.day()), text)


## The line that sums up the time since the previous wake-up.
func _diary_week() -> void:
	var money := Purse.balance(economy, Purse.PLAYER) if not economy.is_empty() else 0
	var known := Diary.people(population["people"], knowledge, relations).filter(func(x: Dictionary) -> bool: return x["state"] == "known").size()
	var d := Diary.since_last(diary, money, known)
	_diary_note("Hai %s%s. Persone che conosci: %d%s." % [Purse.money(money),
		"" if d["money"] == 0 else " (%s%s dal risveglio prima)" % ["+" if d["money"] > 0 else "", Purse.money(d["money"])],
		known, "" if d["known"] <= 0 else " (+%d)" % d["known"]])


func _due_text(due: int) -> String:
	return "entro il %s" % Calendar.date_text(Calendar.date_of(due)) if due > clock.day() else "adesso"


## What the player has to do or could do: [{title, text}].
func _missions() -> Array:
	var out: Array = []
	if not _dreams.data.is_empty():
		var id := str(dream_state["id"])
		out.append({"title": _dreams.text("title") if id == "" else "Il tuo sogno: %s" % _dreams.dream(id)["label"],
			"text": "Adesso non ne stai inseguendo nessuno." if id == "" else _dreams.describe(id, _dream_facts())})
		if not dream_state["done"].is_empty():
			out.append({"title": "Sogni realizzati", "text": "\n".join(PackedStringArray(dream_state["done"].map(func(i: String) -> String: return _dreams.dream(i)["label"])))})
	if not town_event.is_empty() and not town_event["joined"] and int(town_event["day"]) == clock.day() and clock.minute_of_day() < int(town_event["end"]):
		out.append({"title": "Oggi in paese", "text": _town.notice(town_event)})
	if not _artists.gig().is_empty() and clock.minute_of_day() < int(_artists.gig()["end"]):
		out.append({"title": "Musica", "text": _artists.notice()})
	if str(work_state.get("job", "")) != "" and _work.offers.has(work_state["job"]):
		var o: Dictionary = _work.offers[work_state["job"]]
		out.append({"title": "Il tuo lavoro", "text": "%s, ore %s." % [o["label"], PlayerWork.hours_label(o)]})
	if politics["running"]:
		out.append({"title": "Elezioni: %s" % _vote_date(), "text": _politics.text("running", {"n": politics["promised"].size()})})
	var plan := Projects.current(diary["plans"])
	if not plan.is_empty():
		out.append({"title": "Stai organizzando: %s" % _projects.kind(plan["project"]["id"]).get("label", plan["title"]), "text": _project_text(plan["project"])})
	if not _groups.data.is_empty() and (not groups["mine"].is_empty() or groups["town"].get("joined", false)):
		out.append({"title": _groups.text("title"), "text": _group_text()})
	if smuggle["stage"] == "hold":
		out.append({"title": _smuggling.text("crate_title"), "text": _crate_text()})
	for f: Dictionary in fines_due:
		out.append({"title": "Multa da pagare", "text": "%s: %s, in banca %s.%s" % [f["reason"], Purse.money(int(f["cents"])), _due_text(int(f["due"])), " Hai fatto ricorso." if f["appealed"] else ""]})
	for pr: Dictionary in promises:
		if people_by_id.has(pr["npc"]):
			out.append({"title": "Promessa", "text": "Dare %s a %s %s." % [Purse.money(int(pr["cents"])), NpcCard.title_of(people_by_id[pr["npc"]], knows(pr["npc"], "name")), _due_text(int(pr["due"]))]})
	for p: Dictionary in living():
		var g := Goals.of(p)
		if g.get("known", false):
			var help := "Parlaci per aiutare."
			if int(g["helped"]) >= 0:
				help = "Hai già dato una mano: puoi farlo ancora%s." % (" un altro giorno" if int(g["helped"]) == clock.day() else "")
			out.append({"title": "Il sogno di %s" % NpcCard.title_of(p, knows(p["id"], "name")), "text": "Vorrebbe %s. %s" % [_goals.say(p, "label", _foe_name(p)), help]})
	return out


func open_diary() -> void:
	if _transitioning or people_by_id.is_empty() or _hud.dialogue_panel.visible or _hud.choice_panel.visible or _hud.player_creation.visible or _hud.settings_panel.visible:
		return
	if _hud.map_panel.visible:
		_hud.map_panel.hide_map()
	_hud.hide_message()
	_player.input_enabled = false
	_player.velocity = Vector2.ZERO
	_hud.diary_panel.show_diary({"missions": _missions(), "diary": diary, "project": _project_view, "project_go": _project_go, "project_choose": _projects.choose, "kinds": _projects.data.get("projects", []), "hint": "" if _projects.data.is_empty() else _projects.text("hint"), "looks": _gen.appearance,
		"dream_label": "" if _dreams.data.is_empty() else "Scegli un sogno" if dream_state["id"] == "" else "Cambia sogno",
		"dates": func(d: int) -> String: return Calendar.date_text(d),
		"people": Diary.people(population["people"], knowledge, relations),
		"person": func(id: String) -> Dictionary: return people_by_id[id],
		"name": func(id: String) -> String: return NpcCard.title_of(people_by_id[id], knows(id, "name"))})


# --- the player's dream (D-119) --------------------------------------------------------

## What the dreams are measured on.
func _dream_facts() -> Dictionary:
	var money := Purse.balance(economy, Purse.PLAYER)
	var romance := 0
	for id: String in relations:  # P4 A: steps lived stay, the dead and gone included
		romance = maxi(romance, _peak(relations[id]))
	var mine := businesses.filter(func(r: Dictionary) -> bool: return r["owner"] == PLAYER_ID)
	var cheapest := 0
	for t: Dictionary in _biz.data.get("types", []):
		var cost := _opening_cost(t)
		cheapest = cost if cheapest == 0 else mini(cheapest, cost)
	# Before the first week there is no rent yet, so no price: 0 %.
	var down := int(_credit.mortgage_terms(_housing.price(home_rent, _loan_rate()), _mortgage_rate())["down"])
	var t := _rep.town(reputation, _alive_ids())
	return {"income": 1 if str(work_state.get("job", "")) != "" or not mine.is_empty() else 0,
		"home_down": 100 if not owned_units.is_empty() else (money * 100 / down if down > 0 else 0), "homes": owned_units.size(), "residence": 1 if owned_units.has(residence["home"]) else 0,
		"romance": romance, "biz": mine.size(), "biz_weeks": Dreams.firm_weeks(mine),
		"biz_money": 100 if not mine.is_empty() else money * 100 / maxi(cheapest, 1),
		"known": int(t["known"]), "fame": int(t["score"])}


## If the dream has come true: notes it and returns what to say, else "".
func _dream_come_true() -> String:
	var id := str(dream_state["id"])
	if id == "" or not _dreams.progress(id, _dream_facts())["true"]:
		return ""
	dream_state["done"].append(id)
	dream_state["id"] = ""
	Log.info("World", "sogno realizzato: %s" % id)
	return _dreams.text("come_true").format({"dream": str(_dreams.dream(id)["label"]).to_lower()})


func _choose_dream() -> void:
	var options := _dreams.options(dream_state)
	if options.is_empty() and dream_state["id"] == "":
		_hud.show_message(_dreams.text("title"), _dreams.text("all_done"))
		return
	if dream_state["id"] != "":
		options.append({"id": "none", "label": _dreams.text("drop")})
	_ask("dream", _dreams.text("title"), _dreams.text("choose"), options, _dreams.text("later") if dream_state["id"] == "" else "Chiudi")


## Progress of the current dream, or the choice when there is none.
func _show_dream() -> void:
	var id := str(dream_state["id"])
	if id == "":
		_choose_dream()
		return
	var done := _dream_come_true()
	if done != "":
		_diary_note(done)
		save_world()
		_show_epilogue()
		return
	_ask("dream_see", _dreams.dream(id)["label"], _dreams.describe(id, _dream_facts()), [{"id": "change", "label": _dreams.text("change")}])


## The panel for the dream that has just come true. Closing it changes nothing.
func _show_epilogue() -> void:
	var spouse := ""
	for p: Dictionary in living():
		if Courtship.stage(relations.get(p["id"], {})) == "married":
			spouse = NpcCard.title_of(p, true)
			break
	var firm := Dreams.told_firm(businesses.filter(func(r: Dictionary) -> bool: return r["owner"] == PLAYER_ID))
	var e: Dictionary = _dreams.epilogue(dream_state["done"][-1], dream_state, {
		"date": Calendar.date_text(Calendar.date_of(clock.day())), "homes": owned_units.size(), "spouse": spouse,
		"firm": "" if firm.is_empty() else str(_biz.type_of(firm["type"]).get("label", "")).to_lower(), "weeks": int(firm.get("weeks", 0)),
		"known": int(_rep.town(reputation, _alive_ids())["known"])})
	_ask("epilogue", e["title"], e["text"], e["options"], _dreams.text("go_on"))


## The morning message kept back by an epilogue, once its panels are closed.
func _tell_morning() -> void:
	if _morning_late.is_empty() or _hud.choice_panel.visible or _transitioning:
		return
	var m := _morning_late
	_morning_late = {}
	_message_cell = player_cell()
	_hud.show_message(m["title"], m["text"])


func _on_choice(id: String) -> void:
	var mode := _choice_mode
	_choice_mode = ""
	_restore_input()
	if mode in ["epilogue", "dream", "dream_see"]:
		_tell_morning.call_deferred()
	if mode == "epilogue":
		if id == "another":
			_choose_dream()
		return
	if mode == "brawl":
		_brawl_choice(id)
		return
	if mode == "care" and id != "":
		_message_cell = player_cell()
		var cost := _care_price("visit")
		var lent := _care_pay(Purse.PLAYER, "doctor", cost, "visita medica")
		sick_until = 0
		_hud.show_message("Poliambulatorio", "Il medico ti visita e ti dà le medicine. Ti senti già meglio. Costo: %s.%s" % [Purse.money(cost), _lent_text(lent)])
		return
	if mode in ["repair", "car_shop", "car", "stock"] and id != "":
		_message_cell = player_cell()
		_estate_choice(mode, id)
		return
	if mode == "task" and id == "":
		_task_done("")
		return
	if id == "":
		return
	var it: Dictionary = _subst.items.get(id, {})
	_message_cell = player_cell()
	if mode == "pocket" and id == "group":
		open_group()
		return
	if mode == "pocket" and id == "idea":
		open_idea()
		return
	if mode == "idea":
		_idea_choice(id)
		return
	if mode == "group_pick":
		_group_pick(id)
		return
	if mode == "group":
		_group_choice(id)
		return
	if mode == "pocket" and id == "dream":
		_show_dream()
		return
	if mode == "goal":
		_help_dream(_goal_npc)
		return
	if mode == "town_hall":
		_town_hall_choice(id)
		return
	if mode == "event":
		_join_event(id)
		return
	if mode == "dream_see":
		_choose_dream()
		return
	if mode == "dream":
		dream_state["id"] = "" if id == "none" else id
		save_world()
		if id != "none":
			_show_dream()
		return
	if mode == "home_map":
		_show_town_map()
		return
	if mode == "bed":
		if id == "sleep":
			go_to_bed(true)
		else:
			if id == "back" and not _with_player().is_empty():
				_hud.show_message("La tua prima casa", _courtship.cohabit_text("blocked_first"))
				return
			_ask_move(Housing.FIRST if id == "back" else "")
			_hud.show_message("La tua prima casa", "Dal prossimo risveglio torni ad abitare qui." if id == "back" else "Va bene: continui ad abitare in %s." % _unit_name(residence["home"]))
		return
	if mode == "bell":
		if id.begins_with("flat:"):
			_flat_choice(id.get_slice(":", 1), id.get_slice(":", 2))
		elif id.begins_with("work:"):
			_work_at_home(id.substr(5))
		else:
			_ring(id)
		return
	if mode == "bar":
		if not _charge("bld_bar_campanile", _purse.price(id), "bar: " + id):
			return
		market = Market.note(_prices(), id)
		if it["kind"] == "alcohol":
			_consume(id)
		else:
			use_state = _subst.buy(use_state, id)
			_hud.show_message(_texts()["order_title"], "Hai preso: %s." % it.get("pack_label", it["label"]))
		return
	if mode == "appeal":
		if not fines_due.is_empty():
			fines_due[-1]["appealed"] = true
		_hud.show_message("Ricorso", "L'avvocato presenta il ricorso. Saprai com'è andata al prossimo risveglio.")
		return
	if mode == "jobs":
		_choose_job(id)
		return
	if mode == "phone" and id == "smuggling":
		_smuggle_menu("offer")
		return
	if mode == "phone" and id == "counter":
		_counter_menu()
		return
	if mode == "counter":
		_counter_choice(id)
		return
	if mode == "cell":
		_cell_choice(id)
		return
	if mode == "smuggling":
		_smuggle_choice(id)
		return
	if mode == "phone" and id in ["car", "van"]:
		_car_menu(id == "van")
		return
	if mode == "phone" and id == "study":
		_study_choice(id)
		return
	if mode == "phone" and id == "orders" or mode == "orders":
		_orders_choice(id)
		return
	if mode == "phone" and id == "skills" or mode == "skills":
		_skills_choice(id)
		return
	if mode == "phone" and id == "taxi":
		_taxi_menu()
		return
	if mode == "taxi":
		_taxi_ride(id)
		return
	if mode == "phone" and id.begins_with("doctor:"):
		_doctor_home(id.substr(7))
		return
	if mode == "phone":
		_call(id)
		return
	if mode == "shop":
		_buy(id)
		return
	if mode == "bank":
		_bank_choice(id)
		return
	if mode.begins_with("biz"):
		_business_choice(mode, id)
		return
	if mode == "service":
		_service_bought(id)
		return
	if mode == "pocket" and id == "art" or mode == "art":
		_art.choice(id)
		return
	if mode == "music":
		_art.music(id)
		return
	if mode == "gift":
		_give(id)
		return
	if mode == "pocket" and id.begins_with("w:"):
		_weapon_choice(id.substr(2))
		return
	if mode == "moves":
		_move_choice(id)
		return
	if mode == "kitchen" and id == "cook":
		_cook()
		return
	if mode == "kitchen":
		fight["owned"].append("knife")
		_weapon_choice("knife")
		return
	if mode == "pocket" and id.begins_with("g:"):
		var gid := id.substr(2)
		if _shop.item(gid).has("wear"):
			worn = _shop.wear(worn, gid)
			_dress_player()
			_hud.show_message(_texts()["pocket_title"], _shop.text("wear" if gid in worn.values() else "unwear").format({"item": _shop.item(gid)["label"]}))
			save_world()
			return
		if _shop.item(gid).has("anchor") and not _shop.item(gid).get("eat", false):
			_use_object(gid)
			return
		goods = Shop.take(goods, gid)
		_hud.show_message(_texts()["pocket_title"], _shop.text("ate").format({"item": _shop.item(gid).get("label", gid)}))
		return
	if mode == "task":
		_task_done(id)
		return
	if mode == "pocket":
		var b := data.buildings.get_building(current_zone.building_id) if current_zone.kind == "interior" else {}
		if not visit.is_empty() or (not b.is_empty() and str(b.get("owner", "")) != PLAYER_ID and current_zone.id != "int_casa_giocatore"):
			_hud.show_message(_texts()["pocket_title"], _texts()["smoke_inside"])
			_player_deed("fumo_dentro")
			return
		use_state = _subst.take_from_stash(use_state, id)
		_consume(id)


func _consume(id: String) -> void:
	var it: Dictionary = _subst.items[id]
	var res: Dictionary = _subst.use(use_state, id, clock.total_minutes, _kg(player), str(player.get("gender", "M")))
	use_state = res["state"]
	_use_told.erase("craving")
	Log.info("World", "consumo: %s" % id)
	if res["passed_out"]:
		_sleep_until_morning(true, _texts()["pass_out"])
		return
	var text := ""
	match str(it["kind"]):
		"alcohol":
			var lv := _subst.level(float(use_state["bac"]))
			text = "Bevi: %s. %s" % [it["label"], "Ti senti %s." % lv if lv != "" else "Per ora sei lucido."]
		"tobacco":
			text = "Fumi: %s." % it["label"]
		"drug":
			text = "%s. La testa gira e i colori sono più forti." % it["label"] if id == "cannabis" \
				else "%s. Il cuore batte forte e ti senti invincibile." % it["label"]
			if _someone_here("police_officer"):
				text += "\n" + str(_texts()["report_drugs"])
	_hud.show_message(it["label"], text)


## Time wears effects off; the walk sways; cravings and public drunkenness.
func _use_tick() -> void:
	if _subst.data.is_empty():
		return
	if _last_use_minutes < 0.0 or clock.total_minutes < _last_use_minutes:
		_last_use_minutes = clock.total_minutes
	var hours := (clock.total_minutes - _last_use_minutes) / 60.0
	if hours >= 0.25:
		use_state = _subst.wear_off(use_state, hours)
		_last_use_minutes = clock.total_minutes
		var crave := _subst.craving(use_state, clock.total_minutes)
		if crave != "" and int(use_state["stash"].get(crave, 0)) > 0 and not _use_told.has("craving") and not _hud.is_message_visible():
			_use_told["craving"] = true
			_message_cell = player_cell()
			_hud.show_message(_texts()["pocket_title"], _texts()["craving"])
		if float(use_state["bac"]) >= float(_subst.data["public_drunk"]) and not _use_told.has("fined") \
				and current_zone != null and current_zone.id != "int_casa_giocatore" and _someone_here("police_officer"):
			_use_told["fined"] = true
			_message_cell = player_cell()
			_player_fine("comune", _purse.fine("public_drunk"), "multa: ubriachezza")
			var fee := _fine_lawyer(Purse.PLAYER, _purse.fine("public_drunk"))
			var told := "%s Multa: %s, da pagare in banca entro due settimane.%s" % [_texts()["fine_drunk"], Purse.money(_purse.fine("public_drunk")), _fee_text(fee)]
			if _choice_mode == "" and _player.input_enabled and not economy.is_empty() and _legal.at_work(living()):
				_ask("appeal", "Polizia locale", told, [{"id": "appeal:%d" % _purse.fine("public_drunk"),
					"label": "Fai ricorso contro il Comune\nSe perdi, altri %s all'avvocato" % Purse.money(int(_legal.data["comune"]["lost_appeal_fee"]))}], "Tieni la multa")
			else:
				_hud.show_message("Polizia locale", told)
			_player_deed("ubriaco")
	_player.sway = _subst.sway(use_state)
	_player.slow = 0.8 if clock.total_minutes < float(use_state["hangover_until"]) else 1.0
	if player_sick():
		_player.slow = minf(_player.slow, sick_slow)


# --- the player's job (D-056) ----------------------------------------------------------

func open_job_board() -> void:
	var options: Array = []
	for o: Dictionary in _work.data["offers"]:
		if o["id"] == work_state["job"]:
			continue
		var b := data.buildings.get_building(o["workplace"])
		# The pay of a job is found out by doing it (D-163).
		options.append({"id": o["id"], "label": "%s, %s\nOre %s" % [o["label"], b.get("name", ""), PlayerWork.hours_label(o)]})
	var text := "Lavori disponibili. Ogni giornata di lavoro vale %s di paga." % str(Calendar.SPAN_LABELS[Calendar.span])
	if not _rep.data.is_empty():
		text += "\nLa tua reputazione in paese: %s." % _rep.label(_rep.town(reputation, _alive_ids()))
	if work_state["job"] != "":
		text = "Ora lavori come %s, e %s. Puoi cambiare o lasciare%s." % [str(_work.offers[work_state["job"]]["label"]).to_lower(),
			WorkTasks.rating_label(int(work_state.get("rating", 60))), "" if not work_state.has("notice") else ": il preavviso finisce tra %d giorni di paese" % int(work_state["notice"])]
		options.append({"id": "quit", "label": "Lascia il lavoro"})
	for o: Dictionary in _vacancy_offers():
		if o["id"] != work_state["job"]:
			options.append({"id": o["id"], "label": "Posto libero: %s, %s\nOre %s" % [o["label"],
				data.buildings.get_building(o["workplace"]).get("name", ""), PlayerWork.hours_label(o)]})
	if not _biz.data.is_empty():
		options.append({"id": "biz", "label": "Attività in proprio"})
	if not _estate()["trade"].is_empty():
		options.append({"id": "load", "label": "Chi ha troppo lavoro"})
	_ask("jobs", "Annunci di lavoro", text, options)


## Something the player did in front of others becomes a story (D-059).
## Witnesses: villagers in sight; `also` hear it first-hand (coworkers).
func _player_deed(kind: String, place: String = "", also: Array = []) -> void:
	if _rep.data.is_empty() or _gossip.data.is_empty() or not _rep.is_deed(kind):
		return
	if place == "" and current_zone != null:
		place = current_zone.building_id if current_zone.kind == "interior" else ""
		if not visit.is_empty():
			place = visit["home"]
	var rec := Reputation.record(kind, place, clock.day(), clock.minute_of_day())
	var who := {}
	for id: String in _views:
		if is_instance_valid(_views[id]) and (current_zone.kind == "interior" or (_cell_of(_views[id]) - player_cell()).length() <= float(_rep.data["sight_cells"]) * (0.3 if _player.is_low() else 1.0)):
			who[id] = true
	for id: String in also:
		who[id] = true
	for id: String in who:
		if kind in ["contrabbando", "proposta_contrabbando", "aggressione", "aggressione_armata", "racket"] and int(people_by_id[id]["age"]) < 18:
			continue
		gossip = Gossip.learn(gossip, id, rec, clock.day(), true)
		reputation = _rep.learned(reputation, id, kind, true)
	Log.info("World", "reputazione: %s, visto da %d" % [kind, who.size()])


## The player offers a coffee or a hand (D-060). Returns the answer.
func _good_deed(kind: String, p: Dictionary, rel: Dictionary) -> String:
	var tone := DayQuirks.shifted_tone(PlayerRelations.shifted_tone(Dialogue.tone(p), _with_fame(p["id"], rel)), quirk_today(p))
	var at_bar := current_zone != null and current_zone.kind == "interior" and current_zone.building_id == "bld_bar_campanile"
	var cost := _purse.price(str(_deeds.data["kinds"][kind].get("price", ""))) if not _purse.data.is_empty() else 0
	var ctx := {"doing": str(needs.get(p["id"], {}).get("doing", "")), "at_bar": at_bar, "barista": _someone_here("barista"),
		"can_pay": economy.is_empty() or Purse.balance(economy, Purse.PLAYER) >= cost * 2}
	var v := _deeds.verdict(kind, p, rel, clock.day(), ctx)
	if v != "yes":
		return _deeds.text(v, tone)
	if kind == "treat" and cost > 0 and not _charge("bld_bar_campanile", cost * 2, "due caffè"):
		return _deeds.text("no_money", tone)
	if kind == "treat":
		market = Market.note(Market.note(_prices(), "coffee"), "coffee")
	relations[p["id"]] = _deeds.accepted(rel, kind, clock.day())
	_player_deed(str(_deeds.data["kinds"][kind]["deed"]))
	return _deeds.text(kind + "_yes", tone)


## The player in church during a funeral pays respects, once (D-061).
func _funeral_tick() -> void:
	if funerals.is_empty() or current_zone == null or current_zone.kind != "interior" or _transitioning:
		return
	var f := Funerals.ongoing(funerals, current_zone.building_id, clock.day(), clock.minute_of_day())
	if f.is_empty():
		return
	var key := "%s_%d" % [f["who"], int(f["day"])]
	if _funeral_seen.has(key):
		return
	_funeral_seen[key] = true
	var p: Dictionary = people_by_id.get(f["who"], {})
	_message_cell = player_cell()
	_hud.show_message("Funerale", "In chiesa si celebra il funerale di %s %s. Ti fermi in fondo, in silenzio." % [
		p.get("first_name", ""), p.get("surname", "")])
	_player_deed("funerale", str(f["place"]), f["mourners"])


## Villagers whose job is at `building`.
func _staff_of(building: String) -> Array:
	var out: Array = []
	for p: Dictionary in living():
		if str(p.get("job", "")) != "" and _workplaces.get(p["job"], "") == building:
			out.append(p["id"])
	return out


func _alive_ids() -> Dictionary:
	var out := {}
	for p: Dictionary in living():
		out[p["id"]] = true
	return out


## Personal warmth plus what the villager heard about the player.
func _with_fame(id: String, rel: Dictionary) -> Dictionary:
	var fame := Reputation.opinion(reputation, id)
	if lesson_day == clock.day():
		fame += int(_biz.type_of("home_lessons")["service"]["warmth"])
	fame += int(_shop.item(worn.get("top", "")).get("smart", 0))  # well dressed (D-148)
	if fame == 0:
		return rel
	var out := rel.duplicate()
	out["warmth"] = clampi(int(out.get("warmth", 0)) + fame, -100, 100)
	return out


## The answer to a task at work (D-058); "" when the panel was closed.
func _task_done(kind: String) -> void:
	if work_state["job"] == "" or _task_now.is_empty():
		return
	work_state = _tasks.answer(work_state, kind)
	_task_now = {}
	_message_cell = player_cell()
	var said := {"good": "Fatto bene.", "calm": "Fatto, con calma.", "sloppy": "Fatto, ma alla buona.", "bad": "Il titolare se ne accorge e non è contento.",
		"": "Hai lasciato perdere. Il titolare lo nota."}
	_hud.show_message("Al lavoro", str(said.get(kind, said[""])))


func _choose_job(id: String) -> void:
	_message_cell = player_cell()
	if id == "study" or id.begins_with("study:"):
		_study_choice(id)
		return
	if id == "load":
		_hud.show_message("Il lavoro in paese", _load_text())
		return
	if id == "biz":
		open_business_menu()
		return
	if id == "quit":
		_firms.leave_job("")
		return
	if not _rep.data.is_empty() and _rep.refuses_hire(_rep.town(reputation, _alive_ids())):
		_hud.show_message("Lavoro", "Il titolare ha sentito parlare di te e preferisce di no.")
		return
	var res := _work.hire(work_state, id, int(player.get("age", 18)), clock.day())
	if not res["ok"]:
		_hud.show_message("Lavoro", "Non puoi prendere questo lavoro (%s)." % res["reason"])
		return
	var o: Dictionary = _work.offers[id]
	if o.has("town_job"):
		vacancies[o["town_job"]] = maxi(0, int(vacancies.get(o["town_job"], 0)) - 1)
	if work_state["job"] != "":
		_firms.leave_job(id)
		return
	work_state = res["state"]
	_player_deed("assunto", o["workplace"], _staff_of(o["workplace"]))
	var b := data.buildings.get_building(o["workplace"])
	_hud.show_message("Assunto", "Lavori come %s a %s, ore %s. Presentati in orario: la paga arriva al risveglio." % [
		str(o["label"]).to_lower(), b.get("name", ""), PlayerWork.hours_label(o)])
	save_world()


## Counts minutes at the workplace during the hours.
func _work_tick() -> void:
	if _work.data.is_empty() or work_state["job"] == "":
		_last_work_minutes = clock.total_minutes
		return
	if _last_work_minutes < 0.0 or clock.total_minutes < _last_work_minutes:
		_last_work_minutes = clock.total_minutes
	var minutes := clock.total_minutes - _last_work_minutes
	_last_work_minutes = clock.total_minutes
	if current_zone == null or current_zone.kind != "interior" or _transitioning or jail_until > 0:
		return
	var before := float(work_state["worked"])
	work_state = _work.clock_in(work_state, current_zone.building_id, clock.minute_of_day(), holiday(), minutes)
	if float(work_state["worked"]) > before and _work_told_day != clock.day():
		_work_told_day = clock.day()
		_message_cell = player_cell()
		_hud.show_message("Al lavoro", "Sei al lavoro come %s. Resta qui durante l'orario." % str(_work.offers[work_state["job"]]["label"]).to_lower())
	elif not _tasks.data.is_empty() and _choice_mode == "" and not _hud.dialogue_panel.visible and _tasks.due(work_state):
		var ch := _tasks.challenge(work_state, str(_work.offers[work_state["job"]].get("class", "")), clock.day())
		if not ch.is_empty():
			_task_now = {"id": "challenge"}
			_choice_mode = "challenge"
			_hud.hide_message()
			_player.input_enabled = false
			_player.velocity = Vector2.ZERO
			_hud.challenge_panel.start(ch["mode"], "Al lavoro", ch["text"], ch["icon"], absi(hash([clock.day(), work_state["asked"]])))
			return
		_task_now = _tasks.pick(work_state, clock.day())
		if not _task_now.is_empty():
			_ask("task", "Al lavoro", _task_now["text"], _tasks.options(_task_now, clock.day()), "Lascia perdere")


## Pay for the day that ended, from the employer. Returns the text for the
## wake-up message, "" when there is no job.
func _payday(ended_holiday: bool) -> String:
	if _work.data.is_empty() or work_state["job"] == "":
		return ""
	var o: Dictionary = _work.offers[work_state["job"]]
	var praised := int(work_state.get("rating", 0)) >= int(_rep.data.get("praise_rating", 101)) and int(work_state.get("asked", 0)) > 0
	var craft := _my_trade()
	var notice := work_state.duplicate()
	var res := _work.settle(work_state, ended_holiday, _tasks.poor_day(work_state) if not _tasks.data.is_empty() else false)
	work_state = res["state"]
	res["cents"] = int(round(float(res["cents"]) * _span_passed / 7.0))  # weekly_net per week of town time (D-062)
	res["cents"] = int(round(float(res["cents"]) * float(_offer_pay(o)) / maxf(float(o["weekly_net"]), 1.0)))  # market wage (D-076)
	res["cents"] = int(int(res["cents"]) * clampf(_chains().rate(_craft(_me(), craft), float(_me()["fame"])), 0.85, 1.25))  # D-169
	_skills.work(_me(), craft, _span_passed / 7.0 * float(res["share"]), 0.7 + 0.6 * int(work_state.get("rating", 60)) / 100.0)
	_me()["fame"] = snappedf(_chains().fame(float(_me()["fame"]), _craft(_me(), craft), 0.7 + 0.3 * float(res["share"]), _span_passed / 7.0), 0.1)
	if res["fired"]:
		_player_deed("licenziato", o["workplace"], _staff_of(o["workplace"]))
	elif praised:
		_player_deed("lavora_bene", o["workplace"], _staff_of(o["workplace"]))
	var out := ""
	if int(res["cents"]) > 0 and not economy.is_empty():
		var paid := _purse.pay(economy, str(o.get("payer", o["workplace"])), Purse.PLAYER, int(res["cents"]), "paga: " + str(o["id"]), clock.day(), clock.minute_of_day())
		if paid["ok"]:
			economy = paid["state"]
			out = "Paga: %s (%d%% del turno, per %s di lavoro)." % [Purse.money(int(res["cents"])), int(round(float(res["share"]) * 100.0)),
				str(Calendar.SPAN_LABELS.get(_span_passed, "%d giorni" % _span_passed))]
		else:
			out = "Il datore di lavoro non ha i soldi per pagarti."
	if res["fired"]:
		out += " Sei stat%s licenziat%s: %s." % ((["a", "a"] if player.get("gender", "M") == "F" else ["o", "o"]) + ["lavoro fatto male" if res["why"] == "tasks" else "troppe assenze"])
	elif res["warned"] and res["why"] == "tasks":
		out += " Il titolare ti richiama: ieri il lavoro è stato fatto male."
	elif res["warned"]:
		out += " Il titolare ti richiama: ieri hai lavorato troppo poco."
	out += _firms.player_notice(_span_passed, notice)
	return out.strip_edges()


## A villager with drugs may pass some to a player they like (D-054).
func _offer_answer(p: Dictionary, rel: Dictionary) -> String:
	var h := _subst.habits_of(p, int(population.get("seed", 0)))
	var verdict := _subst.offer(p, h, int(rel.get("warmth", 0)))
	if verdict == "police":
		_player_deed("droga")
		return _texts()["offer_police"]
	if verdict == "yes":
		var cost := _purse.price(h["drug"]) if not _purse.data.is_empty() else 0
		if not economy.is_empty() and Purse.balance(economy, Purse.PLAYER) < cost:
			return "Costa %s, e tu non li hai." % Purse.money(cost)
		_charge(p["id"], cost, "da " + p["id"])
		market = Market.note(_prices(), h["drug"])
		use_state = _subst.buy(use_state, h["drug"])
		return "%s (%s)" % [_texts()["offer_yes"], _subst.items[h["drug"]]["label"]]
	return _texts()["offer_no"]


## Villagers still alive (D-052): the dead stay in the save for family
## history but never walk, meet or need anything.
func living() -> Array:
	if population.is_empty():
		return []
	return (population["people"] as Array).filter(func(p: Dictionary) -> bool: return Lifecycle.is_alive(p))


func _relations_mark() -> void:
	rel_morning = {}
	for id: String in relations:
		rel_morning[id] = {"w": int(relations[id].get("warmth", 0)), "f": int(relations[id].get("familiarity", 0))}


## With played days longer than a week, what happened today between the
## player and someone went on for weeks: the change counts sqrt(weeks) times.
func _relations_grow() -> void:
	var k := sqrt(_span_passed / 7.0) - 1.0
	if k <= 0.0 or rel_morning.has("old"):  # a save from before D-154
		return
	for id: String in relations:
		var r: Dictionary = relations[id]
		var was: Dictionary = rel_morning.get(id, {"w": 0, "f": 0})
		r["warmth"] = clampi(int(r.get("warmth", 0)) + roundi((int(r.get("warmth", 0)) - int(was["w"])) * k), -100, 100)
		r["familiarity"] = clampi(int(r.get("familiarity", 0)) + roundi((int(r.get("familiarity", 0)) - int(was["f"])) * k), 0, 100)


## The week behind the night (D-051): birthdays and births. Called once per
## wake-up, before the save. Returns {births, news}.
func live_week() -> Dictionary:
	if population.is_empty() or _lifecycle.data.is_empty():
		return {"births": [], "news": PackedStringArray()}
	var from := Calendar.anchor_date - _span_passed
	var out: Dictionary = _lifecycle.week(population["people"], people_by_id, population["households"],
		clock.day(), int(population["seed"]), _gen, Calendar.weeks_starting(from, _span_passed), _span_passed / 7.0,
		Calendar.played_days(int(_lifecycle.data["mourning_weeks"]) * 7))
	if not (out["news"] as PackedStringArray).is_empty():
		Log.info("World", "settimana: " + " ".join(out["news"]))
	_family_news(out["events"])
	# one round per week of town life (D-154)
	var rounds := roundi(_span_passed / 7.0) if _span_passed >= 7 else Calendar.weeks_starting(from, _span_passed).size()
	for i in rounds:
		_couple_round = clock.day() if i == 0 else clock.day() * 100 + i
		_couples_week()
	_blackmail_revenge()
	_player_birth()
	(out["news"] as PackedStringArray).append_array(_blackmail_news)
	_blackmail_news.clear()
	_end_bonds(out["deaths"], false)  # before the funeral: a widow(er) still pays and inherits
	if not _funerals.data.is_empty():
		funerals = funerals.filter(func(f: Dictionary) -> bool: return int(f["day"]) >= clock.day())
		for id: String in out["deaths"]:
			funerals.append(_funerals.plan(id, people_by_id, clock.day(), _workplaces))
			if not economy.is_empty():
				var wed := ["married", "widowed"].has(str((relations.get(id, {}) as Dictionary).get("romance", "")))
				var heir_news := _spouse_estate(id) if wed else ""  # marriage ch. 2: the player's share, after the funeral
				var res := _funerals.settle(economy, id, people_by_id, population["households"], clock.day())
				economy = res["state"]
				Log.info("World", "funerale di %s: pagati %s, eredità %s" % [id, Purse.money(int(res["paid"])), str(res["inherited"])])
				if wed:
					heir_news = (heir_news + " " + _spouse_home(id)).strip_edges()
				if heir_news != "":
					var told: PackedStringArray = out["news"]
					told.append(heir_news)
					out["news"] = told
				_shares_follow(id)
	var placed: PackedStringArray = out["news"]
	placed.append_array(_place_orphans(out["deaths"]))  # once the funeral is paid, before the week of money
	out["news"] = placed
	if not _rep.data.is_empty():
		reputation = _rep.fade(reputation, _span_passed / 7.0)
	if not economy.is_empty() and not _vmoney.data.is_empty():
		if _credit.data.has("bank"):
			economy = Purse.endow(economy, BANK, int(_credit.data["bank"]["capital"]), clock.day())
		economy = _vmoney.setup(economy, population["households"], _gen.jobs_cat, clock.day())
		_labour_week()
		_firms.notice_week(_span_passed)
		_firms.services_week()
		_firms.found_in_unit()
		_firms.found_at_home()
		_hiring_week()
		_firms.apply()  # who works where has changed
		var m := _vmoney.week(economy, population["people"], population["households"], _gen.jobs_cat, clock.day(), int(_purse.data["ledger_keep"]), _span_passed / 7.0,
			_market.food_index(market) if not _market.data.is_empty() else 1.0,
			_market.index_of(market, "energy") if not _market.data.is_empty() else 1.0,
			_market.cpi(market) if not _market.data.is_empty() else 1.0, _shop_need(), _estate()["earned"], _chain_ctx())
		estate["earned"] = {}
		_firms.bought = {}
		economy = m["state"]
		_chain_books(m["report"])
		_trade_week()
		_bank_cuts(m["report"])
		var suits: PackedStringArray = out["news"]
		suits.append_array(_comune_suits(_market.cpi(market) if not _market.data.is_empty() else 1.0))
		suits.append_array(_fines_week())
		_tourists_week()
		if not _shop.data.is_empty():
			var rs := _shop.restock(_purse, shop_stock, economy, clock.day(), _market, _prices())
			shop_stock = rs["stock"]
			economy = rs["economy"]
			market = rs["prices"]
			Log.info("World", "consegna ai negozi: %d articoli" % int(rs["bought"]))
			var tb := _shop.town_buy(shop_stock, living().size() + int(float(tourists_week) * float(_trade.data.get("shelf_share", 0.0))), _market, market, int(population.get("seed", 0)), clock.day())
			shop_stock = tb["stock"]
			market = tb["prices"]
			Log.info("World", "spesa del paese: %d articoli presi, %d non trovati" % [int(tb["sold"]), int(tb["unmet"])])
		var rep: Dictionary = m["report"]
		_firms.rents()
		suits.append_array(_care_week())
		suits.append_array(_shock_week())
		suits.append_array(_wear_week())
		_works_week()
		_shops_reopen()
		_workload_week()
		_parish_week()
		suits.append_array(_school_week())
		_study_week()
		suits.append_array(_skills_week())
		_feelings_week()
		suits.append_array(_peace_week(_span_passed / 7.0))
		_art.week(_span_passed / 7.0)
		suits.append_array(_artists.week(maxf(_span_passed / 7.0, 0.01)))
		_housing_week()
		_npc_credit_week()
		suits.append_array(_mortgage_week())
		if rounds > 0:  # like the couples: only when a week starts
			_homes.week(Calendar.weeks_starting(from, _span_passed))
		_migration_week()
		suits.append_array(_loan_week())
		out["news"] = suits
		_resale_week()
		_bank_close_week()
		if not _market.data.is_empty():
			var adults := living().filter(func(x: Dictionary) -> bool: return int(x.get("age", 0)) >= 18).size()
			var real := float(rep.get("spent", 0)) / maxf(_market.cpi(market), 0.01) / maxf(_span_passed / 7.0, 0.01)

			market = _market.week(_prices(), adults, int(population.get("seed", 0)), clock.day(), real / maxf(float(adults), 1.0))
			_quote()
			Log.info("World", "mercato: pane %s, indice spesa %.2f" % [Purse.money(_market.price(market, "bread")), _market.food_index(market)])
		Log.info("World", "soldi del paese: %d stipendi, %d non pagati, %d pensioni, %d famiglie in difficoltà" % [
			rep["wages"], rep["unpaid_wages"], rep["pensions"], (rep["short"] as Array).size()])
	if not _bond_news.is_empty():  # after the moves of the week
		var told: PackedStringArray = out["news"]
		told.append_array(_bond_news)
		out["news"] = told
		_bond_news.clear()
	return out


## Advances the clock to `target` (total minutes), running the town quarter
## by quarter so nothing is lost on the way.
func fast_forward(target: float) -> void:
	while clock.total_minutes < target:
		clock.total_minutes = minf(floorf(clock.total_minutes / 15.0) * 15.0 + 15.0, target)
		_needs_tick()
		_event_tick()
		_meet_tick()
	_last_quarter = clock.quarter()
	if current_zone != null:
		_spawn_npcs(current_zone, false)  # time jumped: so do the people


## At closing time a visitor inside is told to leave, once (D-047). They are
## not pushed out: the door works as always.
func _closing_tick() -> void:
	if current_zone == null or current_zone.kind != "interior" or _transitioning or jail_until > 0:
		_closing_told = false
		return
	var b := data.buildings.get_building(current_zone.building_id)
	if b.is_empty() or str(b.get("owner", "")) == PLAYER_ID:
		return
	var open := BuildingRegistry.is_open(b, clock.minute_of_day(), holiday()) \
		or _work.on_shift_at(work_state, current_zone.building_id, clock.minute_of_day(), holiday())
	if open:
		_closing_told = false
	elif not _closing_told:
		_closing_told = true
		_message_cell = player_cell()
		_hud.show_message(str(b.get("name", "")), "È orario di chiusura: ti accompagnano gentilmente alla porta. Orari: %s." % BuildingRegistry.hours_label(b, holiday()))


## Street manners (D-044): walkers sidestep to the right or wait behind.
func _crowd_tick() -> void:
	if _views.is_empty():
		return
	if _crowd == null:
		_crowd = Crowd.new()
		_crowd.load_default()
	if _crowd.data.is_empty():
		return
	var walkers: Array = []
	for v in _views.values():
		if is_instance_valid(v):
			walkers.append({"id": v.npc_id, "pos": v.position, "dir": v.heading()})
	var s: Dictionary = _crowd.steer(walkers, [{"id": PLAYER_ID, "pos": _player.position}])
	for v in _views.values():
		if not is_instance_valid(v):
			continue
		var r: Dictionary = s.get(v.npc_id, {})
		v.side_speed = float(_crowd.data["side_speed"])
		v.side_target = r.get("side", Vector2.ZERO)
		v.waiting = r.get("wait", false)


## Where someone arrives from or leaves by: outside, the door of the place;
## inside a building, its own entrance (D-045).
func _way_in_out(place_id: String) -> Variant:
	if current_zone.kind == "interior" and not current_zone.doors.is_empty():
		return current_zone.doors[0]["cell"]
	return _anchors.get(place_id)


func _points(from: Vector2i, to: Vector2i) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for c in _pathing.path(from, to):
		out.append(cell_center(c))
	return out


func _cell_of(view: Node2D) -> Vector2i:
	return Vector2i((view.position / _tile_size).floor())


## The villager in front of the player, or on the same cell, is the focus.
## Something to use in front comes before who is on the same cell, so a crowd
## cannot keep the player from a counter.
func _npc_focus(cell: Vector2i) -> Dictionary:
	var front: Vector2i = cell + _player.facing
	var thing := not current_zone.interactable_at(front).is_empty()
	var at := {}
	for id: String in _views:
		if is_instance_valid(_views[id]) and not (thing and _cell_of(_views[id]) != front):
			at[id] = _views[id].position
	var npc_id := NpcPlacement.addressed(_player.position, cell, front, at, _tile_size)
	if npc_id == "":
		return {}
	return {"id": npc_id, "kind": "npc", "verb": "Parla",
		"title": NpcCard.title_of(people_by_id[npc_id], knows(npc_id, "name")), "text": ""}


func open_npc_card(npc_id: String) -> void:
	var p: Dictionary = people_by_id.get(npc_id, {})
	if p.is_empty() or _transitioning:
		return
	if _hud.map_panel.visible:
		_hud.map_panel.hide_map()
	_hud.hide_message()
	_player.input_enabled = false
	_player.velocity = Vector2.ZERO
	var sections := NpcCard.describe(p, people_by_id, _gen, home_title(p),
		Config.get_bool("game.debug_mode", false), PackedStringArray(knowledge.get(npc_id, [])))
	var at := 2 if NpcCard.section(sections, "Aspetto") != "" else 1
	var shown: Dictionary = relations.get(npc_id, {})
	if _hates_me(p) == "sly" and _skills.level(_me(), "empathy") < 40.0:
		shown = shown.merged({"warmth": 20, "trust": 40}, true)  # they hide it well
	var bond := PlayerRelations.describe(shown)
	if int(shown.get("familiarity", 0)) >= 15:
		bond += " Si fida di te." if Feelings.of_player(shown) >= 50 else " Non si fida di te." if Feelings.of_player(shown) < 15 else ""
	var fame := Reputation.opinion(reputation, npc_id)
	if fame >= 5:
		bond += " Ha sentito parlare bene di te."
	elif fame <= -5:
		bond += " Ha sentito parlare male di te."
	if Courtship.stage(relations.get(npc_id, {})) != "":
		bond += " Tra voi: %s." % _courtship.stage_label(relations.get(npc_id, {}))
	if not Lifecycle.is_alive(p) and not p.get("moved_away", false):  # D-186: no present tense for the dead
		if not NpcMemory.entries(memories.get(npc_id, {})).is_empty():
			sections.insert(at, ["Cosa ricordava di te", "\n".join(_memory.describe(memories.get(npc_id, {}), _names()))])
		_hud.npc_card.show_card(p, sections, knows(npc_id, "name"))
		return
	sections.insert(at, ["Rapporto con te", bond])
	if Goals.of(p).get("known", false):
		sections.insert(at + 1, [_goals.text("title"), "Vorrebbe %s." % _goals.say(p, "label", _foe_name(p))])
	var good := _good_at(p)
	if good != "":
		sections.insert(at + 1, ["Che cosa sa fare", good])
	var feel := _read_person(p)
	if feel != "":
		sections.insert(at + 1, ["Che tipo è, secondo te", feel])
	sections.insert(at + 1, ["Cosa ricorda di te", "
".join(_memory.describe(memories.get(npc_id, {}), _names()))])
	if Config.get_bool("game.debug_mode", false) and quirk_today(p) != "":
		sections.append(["Oggi (dato interno, debug)", "Giornata fuori norma: " + _quirks.label(quirk_today(p)) + "."])
	if Config.get_bool("game.debug_mode", false):
		if Custody.is_held(custody, npc_id, clock.day(), clock.minute_of_day()):
			sections.append(["Celle (dato interno, debug)", _custody.describe(custody, npc_id, clock.day(), clock.minute_of_day())])
		var record := _crimes.describe(crimes, npc_id) if not _crimes.data.is_empty() else ""
		if record != "":
			sections.append(["Reati (dato interno, debug)", record])
		var news := story_text(Gossip.freshest(gossip, npc_id))
		var talk := Gossip.talked_about(gossip, npc_id)
		if news != "" or talk > 0:
			sections.append(["Voci (dato interno, debug)", "Ne parlano %d persone. Ultima voce che conosce: %s" % [talk, news if news != "" else "nessuna."]])
		if not _subst.data.is_empty() and _subst.allowed(p):
			var hb := _subst.habits_of(p, int(population.get("seed", 0)))
			var parts := PackedStringArray()
			if hb["tobacco"] != "":
				parts.append("fuma (%s)" % _subst.items[hb["tobacco"]]["label"].to_lower())
			if hb["drinker"]:
				parts.append("beve molto")
			if hb["drug"] != "":
				parts.append("fa uso di %s" % _subst.items[hb["drug"]]["label"].to_lower())
			sections.append(["Abitudini (dato interno, debug)", ", ".join(parts).capitalize() + "." if not parts.is_empty() else "Nessun vizio."])
		var cash := (VillagerMoney.describe(economy, p) + " " + _income_text(p)).strip_edges()
		if cash != "":
			sections.append(["Soldi (dato interno, debug)", cash])
		sections.append(["Competenze (dato interno, debug)", "\n".join(_skills.best(_skilled(p), 8).map(func(i: String) -> String: return _skills.describe(p, i)))])
		sections.append(["Bisogni (dato interno, debug)", _needs.describe(needs.get(npc_id, {}))])
		sections.append(["Rapporti in paese (dato interno, debug)", _meetings.describe(npc_id, links, _names())])
	if Config.get_bool("game.debug_mode", false) and relations.has(npc_id):
		var r: Dictionary = relations[npc_id]
		sections.append(["Rapporto (dato interno, debug)", "confidenza %d/100, simpatia %d, fiducia %d; antipatia: %s" % [int(r["familiarity"]), int(r["warmth"]), Feelings.of_player(r), Feelings.style(p)]])
	_hud.npc_card.show_card(p, sections, knows(npc_id, "name"))


## Readable name of a villager's home.
func home_title(p: Dictionary) -> String:
	var home: String = p["home"]
	if home.begins_with("house_"):
		return _building_name(home)
	return _unit_name("%s#%d" % [home, int(p["unit"])])


func knows(npc_id: String, fact: String) -> bool:
	return fact in (knowledge.get(npc_id, []) as Array)


func _restore_input() -> void:
	var busy: bool = _hud.dialogue_panel.visible or _hud.npc_card.visible or _hud.choice_panel.visible or _hud.challenge_panel.visible or _hud.diary_panel.visible or _transitioning
	_player.input_enabled = not busy


## Dialogue channel (GDD §18.9) with a villager who is present.
func open_dialogue(npc_id: String) -> void:
	var p: Dictionary = people_by_id.get(npc_id, {})
	if p.is_empty() or _transitioning:
		return
	var hate := _hates_me(p)
	if hate == "avoid" and _on_call == "" and visit.is_empty() and absi(hash([npc_id, clock.day(), "evita"])) % 2 == 0 and npc_where(p, clock.minute_of_day()) != str(_workplaces.get(p.get("job", ""), "-")):
		_message_cell = player_cell()
		_hud.show_message(NpcCard.title_of(p, knows(npc_id, "name")), "Ti vede, abbassa lo sguardo e tira dritto.")
		return
	if _hud.map_panel.visible:
		_hud.map_panel.hide_map()
	_hud.hide_message()
	_player.input_enabled = false
	_player.velocity = Vector2.ZERO
	var topics: Array = _dialogue.topics.duplicate()
	if not _phone.data.is_empty():
		topics.insert(maxi(topics.size() - 1, 0), _phone.data["topic"])
	if not _goals.data.is_empty():
		topics.insert(maxi(topics.size() - 1, 0), {"id": "dream", "label": _goals.text("topic"), "keywords": []})
	if p.get("job", "") == "police_officer" and not _crime_known().is_empty():
		topics.insert(maxi(topics.size() - 1, 0), {"id": "report_crime", "label": _blackmail.data["crime"]["topic"], "keywords": []})
	topics.insert(maxi(topics.size() - 1, 0), {"id": "weather", "label": _weather.data["talk"]["topic"], "keywords": []})
	if politics["running"]:
		topics.insert(maxi(topics.size() - 1, 0), {"id": "vote", "label": _politics.text("topic"), "keywords": []})
	if not _service_of(p).is_empty():
		topics.insert(maxi(topics.size() - 1, 0), {"id": "service", "label": _service_of(p)["service"]["label"], "keywords": []})
	for bt: Dictionary in _bond_topics(p):
		topics.insert(maxi(topics.size() - 1, 0), bt)
	for gt: String in _group_topics(p):
		topics.insert(maxi(topics.size() - 1, 0), {"id": gt, "label": _groups.text(gt), "keywords": []})
	var pr := _project_gathering()
	if not pr.is_empty():
		topics.insert(maxi(topics.size() - 1, 0), {"id": "project", "label": _projects.text("topic", {"label": _projects.kind(pr["id"])["label"]}), "keywords": []})
	if not _shop.data.is_empty() and _on_call == "":
		topics.insert(maxi(topics.size() - 1, 0), {"id": "gift", "label": _shop.text("gift_topic"), "keywords": []})
	if not _artists.topic(p).is_empty():
		topics.insert(maxi(topics.size() - 1, 0), _artists.topic(p))
	topics.insert(maxi(topics.size() - 1, 0), {"id": "comfort", "label": "Come stai davvero?", "keywords": []})
	_hud.dialogue_panel.show_dialogue(npc_id, NpcCard.title_of(p, knows(npc_id, "name")), topics)
	if hate in ["cold", "open", "sly"]:
		_hud.dialogue_panel.add_line(NpcCard.title_of(p, knows(npc_id, "name")), {"cold": "Dimmi, ma in fretta.", "open": "Ancora tu? Hai un bel coraggio.", "sly": "Ma che piacere vederti!"}[hate], false)
	_refresh_actions(npc_id)


## Small talk about the sky: once a day it brings people a little closer (D-148).
func _weather_talk(npc_id: String, p: Dictionary) -> void:
	var seed := int(population.get("seed", 0))
	var date := Calendar.date_of(clock.day())
	var key := "weather|%s|%d" % [npc_id, clock.day()]
	if not _tried.has(key):
		_tried[key] = true
		var rel: Dictionary = relations.get(npc_id, PlayerRelations.empty())
		rel["familiarity"] = clampi(int(rel["familiarity"]) + 1, 0, 100)
		relations[npc_id] = rel
	_hud.dialogue_panel.add_line(NpcCard.title_of(p, knows(npc_id, "name")), _weather.talk(sky(clock.minute_of_day()), seed, date, npc_id), false)


## Composer choices: people the player knows by name, levers that are true.
func _refresh_actions(npc_id: String) -> void:
	var targets: Array = []
	for id: String in knowledge:
		if id != npc_id and knows(id, "name") and people_by_id.has(id):
			targets.append({"id": id, "label": NpcCard.full_name(people_by_id[id]), "gone": not Lifecycle.is_alive(people_by_id[id])})
	targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["label"] < b["label"])
	var levers := _ops.levers_for(knowledge.get(npc_id, []), relations.get(npc_id, {}))
	levers.append({"id": _ops.data["lie"]["id"], "label": _ops.data["lie"]["label"]})
	levers.append_array(_ops.pressure_levers())
	_hud.dialogue_panel.set_actions(_ops.operations(), targets, levers)
	var rel: Dictionary = relations.get(npc_id, {})
	var bound := _official_partner()
	var court: Array = [] if player.is_empty() else _courtship.available(people_by_id.get(npc_id, {"age": 0}), rel, bound, clock.day())
	if rel.get("moving_in", false) or _household(str(people_by_id.get(npc_id, {}).get("household", ""))).get("with_player", false):
		court = court.filter(func(a: Dictionary) -> bool: return a["id"] != "come_live")
	if _is_promised(rel):
		court = court.filter(func(a: Dictionary) -> bool: return a["id"] != "propose")
	var held := "official|%s|%d" % [npc_id, clock.day()]
	if not player.is_empty() and not _tried.has(held) and people_by_id.has(npc_id) and _courtship.held_back(people_by_id[npc_id], rel, bound):
		_tried[held] = true  # once a day per person
		_hud.dialogue_panel.add_line("Nota", _courtship.official_line(), true)
	if _affair_known(npc_id) != "":
		court.append({"id": "blackmail", "label": str(_blackmail.data.get("label", "Ricatta"))})
	elif not _crime_known(npc_id).is_empty():
		court.append({"id": "blackmail", "label": str(_blackmail.data["crime"]["label"])})
	_hud.dialogue_panel.set_courtship(court, _bond_label(rel, people_by_id.get(npc_id, {})))


## Needs and free-time choices of every villager (D-041), once per game
## quarter hour, before villagers are placed; at most four missed quarters.
func _needs_tick() -> void:
	if people_by_id.is_empty() or _needs.data.is_empty():
		return
	var q := clock.quarter()
	if q == _last_needs_quarter:
		return
	var from := maxi(_last_needs_quarter + 1, q - 3) if _last_needs_quarter >= 0 else q
	_last_needs_quarter = q
	for quarter in range(from, q + 1):
		var minute := (quarter * 15) % 1440
		var usual := {}
		var alive := living()
		for p: Dictionary in alive:
			usual[p["id"]] = routine_where(p, minute, int(quarter * 15 / 1440) + 1)
		needs = _needs.tick(needs, alive, usual, minute, quarter, int(population["seed"]),
			Calendar.is_holiday(int(quarter * 15 / 1440) + 1))


## Where the player stands, for the save.
func _spot_now() -> Dictionary:
	if current_zone == null:
		return {}
	if not visit.is_empty():  # a visit does not outlast the game: back at the door
		var out := _visit_exit()
		return {"zone": WorldData.START_ZONE, "cell": [out.x, out.y]}
	var c := player_cell()
	return {"zone": current_zone.id, "cell": [c.x, c.y]}


## Puts the player back where they were at the last save (Phase 2).
func _restore_spot() -> void:
	var spot := PlayerProfile.saved_spot(_saved_spot, data.zones)
	if spot.is_empty():
		return
	if spot["zone"] != current_zone.id:
		var zone: ZoneData = data.zones[spot["zone"]]
		enter_zone(spot["zone"], zone.spawns.keys()[0])
	place_player(spot["cell"])
	_door_armed = current_zone.door_at(player_cell()).is_empty()
	_update_camera(true)


## Encounters between villagers (D-038), once per game quarter hour; when
## time jumps, at most four missed quarters are played.
func _meet_tick() -> void:
	if people_by_id.is_empty() or _meetings.data.is_empty():
		return
	var q := clock.quarter()
	if q == _last_meet_quarter:
		return
	var from := maxi(_last_meet_quarter + 1, q - 3) if _last_meet_quarter >= 0 else q
	_last_meet_quarter = q
	for quarter in range(from, q + 1):
		var minute := (quarter * 15) % 1440
		var where := {}
		for p: Dictionary in living():
			where[p["id"]] = npc_where(p, minute)
		var res := _meetings.tick(links, people_by_id, where, quarter, int(population["seed"]), _workplaces)
		links = res["links"]
		for ev: Dictionary in res["events"]:
			if quarter == q and not ev["again"]:
				_show_meeting(ev)
			if ev["faint"]:
				_spread(ev, quarter)
				continue
			if ev["rare"]:
				Log.info("World", "%s e %s: %s" % [ev["a"], ev["b"], ev["label"]])
			_tempers(ev, quarter, where, quarter == q)
			_dislike_shown(ev, quarter, where)
			_seen_encounter(ev, quarter, where)
			if not ev["again"]:
				_spread(ev, quarter)
		_confront_tick(quarter, where, quarter == q)
		_theft_tick(quarter, where)
		if minute == 0:
			_promises_due(int(quarter * 15 / 1440) + 1)
		if minute == 0 and not _gossip.data.is_empty():
			gossip = _gossip.forget(gossip, int(quarter * 15 / 1440) + 1, Calendar.played_days(int(_gossip.data["forget_days"]) * 7))


## D-177: does this clash come to blows? Cause, relation and character, then
## where they are and who is there (brawls.gd).
func _tempers(ev: Dictionary, quarter: int, where: Dictionary, now: bool) -> void:
	if _brawls.data.is_empty() and not _brawls.load_default():
		return
	if not _brawls.data["event"].has(ev["kind"]) or _crimes.data.is_empty():
		return
	var l: Dictionary = links[NpcInteractions.key(ev["a"], ev["b"])]
	var a: Dictionary = people_by_id[ev["a"]]
	var b: Dictionary = people_by_id[ev["b"]]
	var place := str(where[ev["a"]])
	var minute := (quarter * 15) % 1440
	var near: Array = where.keys().filter(func(i: String) -> bool: return where[i] == place and i != a["id"] and i != b["id"])
	var kids := near.any(func(i: String) -> bool: return int(people_by_id.get(i, {}).get("age", 30)) < 14)
	var scene := {"event": ev["kind"], "witnesses": near.size(), "kids": kids, "quiet": place in _brawls.data["quiet_places"],
		"police": near.any(func(i: String) -> bool: return people_by_id.get(i, {}).get("job", "") == "police_officer"),
		"drunk": _villager_drunk(a, place, minute) or _villager_drunk(b, place, minute),
		"family": a["household"] == b["household"] or NpcInteractions.known_family(a, b, people_by_id),
		"boss": place == str(_workplaces.get(a.get("job", ""), "-")) and place == str(_workplaces.get(b.get("job", ""), "-"))}
	var seen := l.duplicate()
	if l.has("was_cool"):  # this clash has already set the next weeks apart
		seen["cool"] = l["was_cool"]
		l.erase("was_cool")
	var date := Calendar.date_of(int(quarter * 15 / 1440) + 1)
	var seed := int(population["seed"])
	var d := _brawls.decide(seen, a, b, date, scene, Crimes.roll(seed, quarter, "brawl", a["id"] + b["id"]) / 100.0, Crimes.roll(seed, quarter, "leaves", a["id"] + b["id"]) / 100.0)
	if d.is_empty():
		return
	Log.info("World", "tensione: %s contro %s per %s, calore %d, testimoni %d, %s" % [d["by"], d["to"], _brawls.text(d["kind"]), int(d["heat"]), near.size(), "se ne va" if d["out"] == "leaves" else "rissa"])
	if d["out"] == "brawl":
		_brawl([d["by"], d["to"]], place, quarter, where, now, d)
		return
	_brawls.aftermath(l, d, date)
	var v: Variant = _views.get(d["to"])
	if now and is_instance_valid(v) and v.visible:
		v.say("Lascio perdere. Me ne vado.", 3.0, _camera.zoom.x)


var _sore: Array = []  # pairs with a wrong not yet settled, listed once a day
var _sore_day := -1


## Who was wronged faces the other when they find themselves together (D-177).
func _confront_tick(quarter: int, where: Dictionary, now: bool) -> void:
	if _brawls.data.is_empty() and not _brawls.load_default():
		return
	var day := int(quarter * 15 / 1440) + 1
	if _sore_day != day:
		_sore_day = day
		_sore = links.keys().filter(func(k: String) -> bool: return links[k].has("why"))
	var minute := (quarter * 15) % 1440
	if minute < 480 or minute > 1410:
		return
	for k: String in _sore:
		var ids := k.split("|")
		if not links.has(k) or str(where.get(ids[0], "")) == "" or where.get(ids[0], "") != where.get(ids[1], "-") or where[ids[0]] == Custody.CELLS:
			continue
		for pair: Array in [[ids[0], ids[1]], [ids[1], ids[0]]]:
			var l: Dictionary = links[k]
			if not l["warmth"].has(pair[0]) or not l["warmth"].has(pair[1]) or Crimes.roll(int(population["seed"]), quarter, "affronta", pair[0] + pair[1]) / 100.0 >= _brawls.confront_pct(l, people_by_id[pair[0]], Calendar.date_of(day)):
				continue
			l["why"][pair[0]]["told"] = true
			Log.info("World", "confronto: %s chiede conto a %s per %s" % [pair[0], pair[1], _brawls.text(l["why"][pair[0]]["kind"])])
			var ev := {"a": pair[0], "b": pair[1], "kind": "confront", "label": "ha chiesto conto", "rare": true, "again": false, "faint": false}
			if now:
				_show_meeting(ev)
			_seen_encounter(ev, quarter, where)
			_tempers(ev, quarter, where, now)
			break


## `viewer` holds `kind` against `culprit`.
func _wrong(viewer: String, culprit: String, kind: String) -> void:
	if viewer == culprit or not people_by_id.has(viewer) or not people_by_id.has(culprit):
		return
	_think_less(viewer, culprit, 0)  # makes sure the link is stored
	var l: Dictionary = links[NpcInteractions.key(viewer, culprit)]
	var old: Dictionary = (l.get("why", {}) as Dictionary).get(viewer, {})
	if str(old.get("kind", "")) != kind or Calendar.date_of(clock.day()) - int(old["date"]) > 91:  # the same thing again is no new wrong
		Brawls.wrong(l, viewer, kind, Calendar.date_of(clock.day()))


## Someone sees or hears that their partner courts another.
func _jealous(viewer: String, who: Array) -> void:
	if who.size() == 2 and str(people_by_id.get(viewer, {}).get("partner", "")) == who[0]:
		_wrong(viewer, who[0], "gelosia")
		_wrong(viewer, who[1], "gelosia")


## The adults of the family take it personally.
func _family_wrong(victim: String, culprit: String) -> void:
	for id: String in Lifecycle.close_family(victim, people_by_id):
		if id != culprit and int(people_by_id[id]["age"]) >= 18 and Lifecycle.is_alive(people_by_id[id]) and not culprit in Lifecycle.close_family(id, people_by_id):
			_wrong(id, culprit, "famiglia")


## Who fought may make peace, weeks later (D-177).
func _peace_week(weeks: float) -> PackedStringArray:
	var news := PackedStringArray()
	if _brawls.data.is_empty() and not _brawls.load_default():
		return news
	var date := Calendar.date_of(clock.day())
	for k: String in links:
		var l: Dictionary = links[k]
		if not l.has("brawl") or date < int(l.get("cool", -1)):
			continue
		var ids := k.split("|")
		var a: Dictionary = people_by_id.get(ids[0], {})
		var b: Dictionary = people_by_id.get(ids[1], {})
		if a.is_empty() or b.is_empty() or not Lifecycle.is_alive(a) or not Lifecycle.is_alive(b):
			continue
		var fond := func(i: String, o: String) -> bool: return int((links.get(NpcInteractions.key(i, o), {}).get("warmth", {}) as Dictionary).get(o, 0)) >= int(_brawls.data["peace"]["friend_warmth"])
		var friend := living().any(func(p: Dictionary) -> bool: return p["id"] != ids[0] and p["id"] != ids[1] and fond.call(p["id"], ids[0]) and fond.call(p["id"], ids[1]))
		if Crimes.roll(int(population["seed"]), clock.day(), "pace", k) / 100.0 < _brawls.peace_pct(a, b, friend) * weeks:
			_brawls.make_peace(l)
			Log.info("World", "pace: %s e %s%s" % [ids[0], ids[1], ", grazie a un amico comune" if friend else ""])
			if knows(ids[0], "name") and knows(ids[1], "name"):
				news.append("%s %s e %s %s hanno fatto pace%s." % [a["first_name"], a["surname"], b["first_name"], b["surname"], ", grazie a un amico comune" if friend else ""])
	return news


## D-172: who smiles and speaks ill turns a bystander against the other.
func _dislike_shown(ev: Dictionary, quarter: int, where: Dictionary) -> void:
	if ev["kind"] == "spite":
		var near: Array = where.keys().filter(func(i: String) -> bool: return where[i] == where[ev["a"]] and not i in [ev["a"], ev["b"]])
		if not near.is_empty():
			_think_less(near[absi(hash([quarter, ev["a"], ev["b"]])) % near.size()], ev["b"], 4)


## The week of trust; whoever secretly hates the player speaks ill of them.
func _feelings_week() -> void:
	var weeks := _span_passed / 7.0
	for k: String in links:
		Feelings.week_link(links[k], weeks)
	for id: String in relations:
		var r: Dictionary = relations[id]
		r["trust"] = Feelings.step(Feelings.of_player(r), Feelings.goal(int(r.get("familiarity", 0)), int(r.get("warmth", 0))), weeks)
	for id: String in relations.keys():
		var p: Dictionary = people_by_id.get(id, {})
		var h := absi(hash([int(population.get("seed", 0)), id, clock.day(), "sparla"]))
		if p.is_empty() or not Lifecycle.is_alive(p) or int(relations[id]["warmth"]) > Feelings.DISLIKE or Feelings.style(p) != "sly" or h % 100 >= 30:
			continue
		var ears: Array = relations.keys().filter(func(o: String) -> bool: return o != id and int((links.get(NpcInteractions.key(id, o), {}).get("warmth", {}) as Dictionary).get(o, 0)) >= 20)
		if not ears.is_empty():
			var r: Dictionary = relations[ears[(h / 100) % ears.size()]]
			r["warmth"] = clampi(int(r["warmth"]) - 4, -100, 100)


## How a villager who cannot stand the player behaves, "" for the others.
func _hates_me(p: Dictionary) -> String:
	return Feelings.style(p) if int(relations.get(p["id"], {}).get("warmth", 0)) <= Feelings.DISLIKE else ""


## What weighs on a villager now, "" if nothing.
func _trouble(p: Dictionary) -> String:
	if p.has("mourning_until"):
		return "È in lutto"
	if quirk_today(p) == "sick":
		return "Non sta bene"
	if not economy.is_empty() and (economy["accounts"] as Dictionary).has(p["household"]) and Purse.balance(economy, p["household"]) < 10000:
		return "Ha problemi di soldi"
	return ""


## A delicate talk: empathy and trust decide if they open up. Once a day.
func _comfort(npc_id: String, p: Dictionary) -> void:
	var title := NpcCard.title_of(p, knows(npc_id, "name"))
	var key := "comfort|%s|%d" % [npc_id, clock.day()]
	var trouble := _trouble(p)
	if trouble == "" or _tried.has(key):
		_hud.dialogue_panel.add_line(title, "Ne abbiamo già parlato." if _tried.has(key) else "Tutto bene, grazie di averlo chiesto.", false)
		return
	_tried[key] = true
	var rel: Dictionary = relations.get(npc_id, PlayerRelations.empty())
	var trust := Feelings.of_player(rel)
	if absi(hash([int(population.get("seed", 0)), key])) % 100 >= 25 + int(_skills.level(_me(), "empathy") / 2.0) + trust / 4:
		_hud.dialogue_panel.add_line(title, "Non mi va di parlarne.", false)
		return
	rel["warmth"] = clampi(int(rel["warmth"]) + 6, -100, 100)
	rel["familiarity"] = clampi(int(rel["familiarity"]) + 3, 0, 100)
	rel["trust"] = clampi(trust + 5, 0, 100)
	relations[npc_id] = rel
	_hud.dialogue_panel.add_line(title, {"È in lutto": "Mi manca tanto. Grazie di essere qui.", "Non sta bene": "Oggi sto male. Mi fa piacere che te ne sei accorto." if str(player.get("gender", "M")) == "M" else "Oggi sto male. Mi fa piacere che te ne sei accorta."}.get(trouble, "I soldi non bastano mai. Parlarne mi fa bene."), false)


## Shoplifting among those shopping now (D-048).
func _theft_tick(quarter: int, where: Dictionary) -> void:
	if _crimes.data.is_empty() or _needs.data.is_empty():
		return
	var places := {}
	for a: Dictionary in _needs.data["activities"]:
		places[a["id"]] = a["place"]
	for p: Dictionary in living():
		var doing := str(needs.get(p["id"], {}).get("doing", ""))
		if doing == "" or where[p["id"]] != places.get(doing, "-"):
			continue
		if _crimes.theft(p, doing, int(Crimes.roll(int(population["seed"]), quarter, "theft", p["id"]) / Calendar.weeks())):
			_crime("furto", [p["id"]], where[p["id"]], quarter, where)


## A story told aloud (D-049, D-053), to follow "Si dice che": "ieri Mario Rossi ha rubato all'Alimentari
## La Dispensa. L'hanno arrestato." "" when there is none.
func story_text(s: Dictionary) -> String:
	if s.is_empty():
		return ""
	if (s["who"] as Array).has(PLAYER_ID) and not _rep.data.is_empty() and _rep.is_deed(str(s["kind"])):  # a deed of the player; family news keep their own words
		var ago0 := clock.day() - int(s["crime_day"])
		var b0 := data.buildings.get_building(str(s["place"]))
		return _rep.story(str(s["kind"]), "oggi" if ago0 <= 0 else ("ieri" if ago0 == 1 else "%d giorni fa" % ago0),
			" " + str(b0["at"]) if not b0.is_empty() else "", str(player.get("gender", "M")) == "F")
	var names := PackedStringArray()
	for id: String in s["who"]:
		var p: Dictionary = people_by_id.get(id, {})
		names.append("%s %s" % [p.get("first_name", "qualcuno"), p.get("surname", "")] if not p.is_empty() else "qualcuno")
	var ago := clock.day() - int(s["crime_day"])
	var when := "oggi" if ago <= 0 else ("ieri" if ago == 1 else "%d giorni fa" % ago)
	var b := data.buildings.get_building(str(s["place"]))
	var where := " " + str(b["at"]) if not b.is_empty() else ""
	var plural := names.size() > 1
	var fem := str(people_by_id.get(s["who"][0], {}).get("gender", "")) == "F"
	var o := "a" if fem else "o"
	var extra: Array = s.get("extra", [])
	var baby: Dictionary = people_by_id.get(extra[0], {}) if not extra.is_empty() else {}
	match str(s["kind"]):
		"lite":
			return "%s %s e %s hanno litigato di brutto%s." % [when, names[0], names[1], where]
		"corteggiamento":
			return "%s %s faceva il galante con %s%s." % [when, names[0], names[1], where] if not fem 				else "%s %s faceva la galante con %s%s." % [when, names[0], names[1], where]
		"tradimento":
			return "%s %s, che ha già qualcuno, faceva il galante con %s%s. Chissà a casa…" % [when, names[0], names[1], where] if not fem 				else "%s %s, che ha già qualcuno, faceva la galante con %s%s. Chissà a casa…" % [when, names[0], names[1], where]
		"nascita":
			var parents := names[0] if names.size() < 2 else "%s e %s" % [names[0], names[1]]
			return "%s a %s è nat%s %s." % [when, parents, "o" if baby.get("gender", "") == "M" else "a", baby.get("first_name", "un bambino")]
		"morte":
			var dead: Dictionary = people_by_id.get(s["who"][0], {})
			return "%s è mort%s %s, a %d anni. Che dispiacere." % [when, o, names[0], int(dead.get("age", 0))]
		"pensione":
			return "%s %s è andat%s in pensione." % [when, names[0], o]
		"scuola":
			return "%s %s ha finito la scuola e cerca lavoro." % [when, names[0]]
		"fidanzamento":
			return "%s %s e %s si sono messi insieme." % [when, names[0], names[1]]
		"convivenza":
			return "%s %s è andat%s a vivere con %s." % [when, names[0], o, names[1]]
		"casa propria":
			var why := ": %s" % s["why"] if s.has("why") else ""
			if plural:
				var girls := (s["who"] as Array).all(func(id: String) -> bool: return str(people_by_id.get(id, {}).get("gender", "")) == "F")
				return "%s %s e %s sono andat%s a vivere per conto loro%s." % [when, names[0], names[1], "e" if girls else "i", why]
			return "%s %s è andat%s a vivere per conto suo%s." % [when, names[0], o, why]
		"matrimonio":
			return "%s %s e %s si sono sposati." % [when, names[0], names[1]]
		"separazione":
			if (s["who"] as Array).has(PLAYER_ID):  # the player broke up (P3 A)
				return "%s %s e te vi siete lasciati." % [when, names[0]]
			return "%s %s e %s si sono lasciati." % [when, names[0], names[1]]
		"riconciliazione":  # chapter 3: only the player's separation ends so
			return "%s %s e te siete tornati insieme." % [when, names[0]]
		"divorzio":
			return "%s %s e te avete divorziato." % [when, names[0]]
		"tradimento scoperto":
			var lover: Dictionary = people_by_id.get(extra[0], {}) if not extra.is_empty() else {}
			var who := "te" if not extra.is_empty() and extra[0] == PLAYER_ID else "%s %s" % [lover.get("first_name", "qualcuno"), lover.get("surname", "")]
			return "%s %s ha scoperto che %s se la intendeva con %s. Una notte di urla." % [when, names[0], names[1], who]
	var what := "%s hanno fatto a botte%s" % [" e ".join(names), ", per " + str(s["why"]) if s.has("why") else ""] if s["kind"] == "rissa" else ("%s ha ricattato qualcuno" if s["kind"] == "ricatto" else "%s ha rubato in negozio") % names[0]
	var end := {"arrested": "Li hanno arrestati." if plural else "L'hanno arrestato.",
		"reported": "Li hanno denunciati." if plural else "L'hanno denunciato.",
		"unsolved": "Ma nessuno l'ha fermato." if not plural else "Ma nessuno li ha fermati."}
	return "%s %s%s. %s" % [when, what, where, end.get(s["outcome"], "")]


## Friendly encounters pass on news about crimes (D-049).
func _spread(ev: Dictionary, quarter: int) -> void:
	if _gossip.data.is_empty() or gossip.is_empty():
		return
	var day := int(quarter * 15 / 1440) + 1
	var r := absi(hash([int(population["seed"]), quarter, ev["a"], ev["b"], "gossip"])) % 100
	var res := _gossip.spread(gossip, people_by_id[ev["a"]], people_by_id[ev["b"]], ev["kind"], day, r)
	if res["story"].is_empty():
		return
	gossip = res["state"]
	if (res["story"]["who"] as Array).has(PLAYER_ID) and not _rep.data.is_empty():
		reputation = _rep.learned(reputation, ev["b"], res["story"]["kind"], false)
	if not _gossip.blames(res["story"]["kind"]):
		return
	for c: String in Gossip.guilty(res["story"]):
		_blame(ev["b"], c, res["story"]["kind"], res["story"]["id"], false)
	if res["story"]["kind"] == "tradimento":
		_jealous(ev["b"], res["story"]["who"])


## A quarrel or a flirt in public is seen by whoever is there (D-053). A
## flirt by someone with another partner is a betrayal.
func _seen_encounter(ev: Dictionary, quarter: int, where: Dictionary) -> void:
	if _gossip.data.is_empty():
		return
	var kind := str(_gossip.data.get("seen_kinds", {}).get(ev["kind"], ""))
	if kind == "":
		return
	var a: Dictionary = people_by_id[ev["a"]]
	var who: Array = [ev["a"], ev["b"]]
	if kind == "corteggiamento" and str(a.get("partner", "")) not in ["", ev["b"]]:
		kind = "tradimento"
	var place := str(where.get(ev["a"], ""))
	if place == "" or place.begins_with("house_"):
		return  # only in public
	var record := {"day": int(quarter * 15 / 1440) + 1, "minute": (quarter * 15) % 1440, "kind": kind, "who": who,
		"place": place, "outcome": ""}
	for id: String in Gossip.witnesses(record, where):
		gossip = Gossip.learn(gossip, id, record, record["day"], true)
		if _gossip.blames(kind):
			_blame(id, ev["a"], kind, Gossip.story_id(record), true)
		if kind == "tradimento":
			_jealous(id, who)


## Life events of the week start as news in the family (D-053).
func _family_news(events: Array) -> void:
	for e: Dictionary in events:
		if e["kind"] == "nascita" and not (e["extra"] as Array).is_empty():
			var baby: Dictionary = people_by_id.get(str(e["extra"][0]), {})
			_estate()["births"].append(Purse.PLAYER if PLAYER_ID == (baby.get("parents", [""]) as Array)[0] else str(baby.get("household", "")))
	if _gossip.data.is_empty():
		return
	var day := clock.day()
	for e: Dictionary in events:
		var knowers := {}
		for id: String in e["who"]:
			for k: String in Lifecycle.close_family(id, people_by_id):
				knowers[k] = true
			var hh := str(people_by_id.get(id, {}).get("household", ""))
			for h: Dictionary in population["households"]:
				if h["id"] == hh:
					for m: String in h["members"]:
						knowers[m] = true
		var record := {"day": day, "minute": 0, "kind": e["kind"], "who": e["who"], "extra": e["extra"], "place": "", "outcome": ""}
		if e.has("why"):
			record["why"] = e["why"]
		for id: String in knowers:
			if not (e["who"] as Array).has(id) and not (e["extra"] as Array).has(id) and Lifecycle.is_alive(people_by_id[id]):
				gossip = Gossip.learn(gossip, id, record, day, false)  # told at home, not seen


## `viewer` thinks less of `culprit` (warmth of the pair link, D-038).
func _think_less(viewer: String, culprit: String, amount: int) -> void:
	if viewer == culprit or not people_by_id.has(viewer) or not people_by_id.has(culprit):
		return
	var l: Dictionary = _meetings.link(links, people_by_id[viewer], people_by_id[culprit], people_by_id, _workplaces).duplicate(true)
	l["warmth"][viewer] = clampi(int(l["warmth"][viewer]) - amount, -100, 100)
	links[NpcInteractions.key(viewer, culprit)] = l


## `viewer` learns that `culprit` did something wrong (D-174).
func _blame(viewer: String, culprit: String, kind: String, sid: String, seen: bool) -> void:
	if viewer == culprit or not people_by_id.has(viewer) or not people_by_id.has(culprit):
		return
	_think_less(viewer, culprit, 0)  # makes sure the link is stored
	var l: Dictionary = links[NpcInteractions.key(viewer, culprit)]
	l["warmth"][viewer] = clampi(int(l["warmth"][viewer]) - Feelings.blame(l, viewer, kind, sid, _gossip.drop(seen)), -100, 100)


func _lose_trust(viewer: String, culprit: String, by: int) -> void:
	var l: Dictionary = links.get(NpcInteractions.key(viewer, culprit), {})
	if not l.is_empty():
		Feelings.hit_link(l, viewer, -by)


## A crime happened: the police may catch who did it (D-048).
func _crime(kind: String, who: Array, place: String, quarter: int, where: Dictionary, why: String = "") -> void:
	var officers := 0
	for p: Dictionary in living():
		if p["job"] == "police_officer" and where.get(p["id"], "") == "bld_municipio":
			officers += 1
	var r := Crimes.roll(int(population["seed"]), quarter, "caught", ",".join(who)) % 100
	var day := int(quarter * 15 / 1440) + 1
	var record := {"day": day, "minute": (quarter * 15) % 1440, "kind": kind, "who": who, "place": place}
	if why != "":
		record["why"] = why
	var seen: Array = Gossip.witnesses(record, where) if not _gossip.data.is_empty() else []
	var bonus := seen.size() * int(_gossip.data.get("caught_per_witness", 0)) + int(_bonds.effect(bonds, "caught"))
	var res := _crimes.settle(kind, who, place, day, record["minute"], officers, r, custody, _custody, people_by_id, bonus, Calendar.span)
	if why != "":
		res["record"]["why"] = why
	for id: String in seen:
		gossip = Gossip.learn(gossip, id, res["record"], day, true)
		for c: String in Gossip.guilty(record):
			_blame(id, c, kind, Gossip.story_id(record), true)
			_lose_trust(id, c, 15)
		if kind == "furto" and str(_workplaces.get(people_by_id[id].get("job", ""), "-")) == place:
			_wrong(id, who[0], "furto")  # robbed under their own nose
	custody = res["custody"]
	crimes = _crimes.add(crimes, res["record"])
	if res["record"]["outcome"] != "unsolved":
		for id: String in who:
			_fine_villager(people_by_id[id], kind)
			_villager_lawyer(people_by_id[id])
	Log.info("World", "reato: %s di %s a %s, %s" % [kind, ", ".join(who), place, res["record"]["outcome"]])


## Bubbles over an encounter the player can see (D-039): both villagers in
## the current zone. Within hearing range (D-029) the player reads the
## words, farther away only a sign. The answer comes a moment later.
func _show_meeting(ev: Dictionary) -> void:
	var va: Node2D = _views.get(ev["a"])
	var vb: Node2D = _views.get(ev["b"])
	if va == null or vb == null or not is_instance_valid(va) or not is_instance_valid(vb):
		return
	# One conversation at a time in a crowd: bubbles must not cover each other.
	for v: Node2D in _views.values():
		if is_instance_valid(v) and v != va and v != vb and (v.has_bubble() or v.has_meta("bubble_pending")) 				and minf(v.position.distance_to(va.position), v.position.distance_to(vb.position)) < BUBBLE_GAP_TILES * _tile_size:
			return
	var secs := float(_meetings.data.get("bubble_seconds", 4.0))
	var zoom := _camera.zoom.x
	var h := hash([ev["a"], ev["b"], clock.quarter()])
	var near := func(v: Node2D) -> bool:
		return _hearing.data.is_empty() or Vector2(Vector2i((v.position / _tile_size).floor()) - player_cell()).length() 			<= _hearing.radius_tiles(false) + 0.001
	va.say(_meetings.bubble(ev["kind"], "a", near.call(va), h), secs, zoom)
	vb.set_meta("bubble_pending", true)
	var vb_id := vb.get_instance_id()  # the view may be gone by then
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		var other := instance_from_id(vb_id) as Node2D
		if other != null:
			other.remove_meta("bubble_pending")
			other.say(_meetings.bubble(ev["kind"], "b", near.call(other), h), secs, zoom))


## Today's quirk of a villager (D-037), "" on an ordinary day.
var _calls_day := -1
var _calls: Array = []


## Today's house calls (D-093), computed once a day.
func house_calls_today() -> Array:
	if _calls_day == clock.day():
		return _calls
	_calls_day = clock.day()
	_calls = []
	if _quirks.data.is_empty() or not _quirks.data.has("house_calls"):
		return _calls
	var job := str(_quirks.data["house_calls"]["doctor_job"])
	var sick: Array = []
	var doctor_free := false
	for p: Dictionary in living():
		var q := quirk_today(p)
		if p.get("job", "") == job and q != "sick":
			doctor_free = true
		elif q == "sick" and not p.get("tourist", false):
			sick.append(p)
	_calls = _quirks.house_calls(sick, doctor_free, int(population.get("seed", 0)), clock.day())
	if not _calls.is_empty():
		Log.info("World", "medico a domicilio: %d visite oggi" % _calls.size())
	return _calls


func quirk_today(p: Dictionary) -> String:
	return _quirks.quirk(p, clock.day(), int(population.get("seed", 0)))


## Where a villager is now: the routine, bent by today's quirk.
func npc_where(p: Dictionary, minute: int) -> String:
	if Custody.is_held(custody, p["id"], clock.day(), clock.minute_of_day()):
		return Custody.CELLS  # behind bars: seen only inside the Municipio (D-045)
	if clock.total_minutes < float(fight["out"].get(p["id"], 0)):
		return "bld_poliambulatorio"  # hurt in a fight (D-133)
	var rite := Funerals.attending(funerals, p["id"], clock.day(), minute)
	if not rite.is_empty():
		return str(rite["place"])  # at a funeral (D-061)
	if TownEvents.is_on(town_event, clock.day(), minute) and (town_event["crowd"] as Array).has(p["id"]):
		return str(_town.data["place"])  # in the piazza (D-120)
	var music := _artists.where(p["id"], minute)
	if music != "" and quirk_today(p) != "sick":
		return music  # plays or listens tonight (D-176)
	if p.get("tourist", false):
		return _sheltered(p, _trade.tourist_where(p, minute, clock.day()), minute)
	var calls := house_calls_today()
	var hc_job := str(_quirks.data.get("house_calls", {}).get("doctor_job", ""))
	if not calls.is_empty() and p.get("job", "") == hc_job and minute >= 7 * 60 and minute < 22 * 60:
		var visit := _quirks.doctor_at(calls, minute)
		if visit != "":
			return visit  # house call (D-093)
	if calls.any(func(c: Dictionary) -> bool: return c["patient"] == p["id"]) and minute >= 7 * 60 and minute < 22 * 60:
		return str(p["home"])  # waits for the doctor at home
	var usual := routine_where(p, minute, clock.day())
	usual = _needs.where(usual, needs.get(p["id"], {}))
	var place := _quirks.where(p, usual, minute, quirk_today(p), str(_workplaces.get(p["job"], "")))
	if place == p["home"] and not _groups.data.is_empty() and _group_meeting(minute) and (p["id"] in groups["mine"].get("members", []) or p["id"] in groups["town"].get("members", []) or p["id"] == groups["town"].get("leader", "")) \
			and quirk_today(p) != "sick" and not p.has("mourning_until") and BuildingRegistry.is_open(data.buildings.get_building(str(_groups.data["dinner_to"])), minute, holiday()):
		return str(_groups.data["dinner_to"])  # the group's evening at the bar (D-152)
	return place if place == str(_workplaces.get(p["job"], "")) else _sheltered(p, place, minute)


## Rain and snow send idle people indoors (D-139).
func _sheltered(p: Dictionary, place: String, minute: int) -> String:
	if not Weather.is_open_air(place):
		return place
	var open := BuildingRegistry.is_open(data.buildings.get_building("bld_bar_campanile"), minute, holiday())
	return _weather.shelter(p, place, sky(minute), open, int(population.get("seed", 0)), Calendar.date_of(clock.day()), minute)


func sky(minute: int) -> String:
	return _forced_weather if _forced_weather != "" else _weather.at(int(population.get("seed", 0)), Calendar.date_of(clock.day()), minute)


## An umbrella over everyone who is out in the rain or the snow (D-139).
func _update_umbrellas(wet: bool) -> void:
	for id: String in _views:
		var v: Variant = _views[id]
		if is_instance_valid(v):
			_umbrella(v, wet, 0.7 if int(people_by_id[id]["age"]) < 13 else 1.0, id, v.side())
	_umbrella(_player, wet and fight["held"] == "", 1.0, PLAYER_ID, Vector2.ZERO)


func _umbrella(who: Node2D, on: bool, k: float, id: String, side: Vector2) -> void:
	var u: Sprite2D = who.get_node_or_null("Umbrella")
	if u == null:
		if not on:
			return
		u = Sprite2D.new()
		u.name = "Umbrella"
		u.texture = preload("res://assets/sprites/furniture/item_umbrella.png")
		u.scale = Vector2.ONE * 0.625 * k
		u.modulate = UMBRELLAS[absi(hash(id)) % UMBRELLAS.size()]
		who.add_child(u)
	u.visible = on
	u.position = side + Vector2(3, -17) * k


## The player's body takes skin, hair and beard from their looks (D-064).
func _dress_player() -> void:
	var a: Dictionary = player.get("appearance", {})
	if a.is_empty() or _gen.appearance == null:
		return
	var age := float(player.get("age", 25))
	var beard := str(a.get("beard", "none")) in ["short", "full"]
	var top := str(_shop.item(worn.get("top", "")).get("color", player.get("choice", {}).get("clothes", "#2b4c7e")))
	_player.set_look(Color(top), _gen.appearance.hair_color(a, age), _gen.appearance.skin_color(a), beard,
		_gen.appearance.body_sprite(player), _gen.appearance.hairstyle(player), Color(str(_shop.item(worn.get("bottom", "")).get("color", "#2b2f3a"))))


func _on_player_created(choice: Dictionary) -> void:
	player = PlayerProfile.build(choice)
	_dress_player()
	_player.input_enabled = true
	save_world()
	Log.info("World", "personaggio creato")
	if not _autotest() and not _dreams.data.is_empty():
		_choose_dream()


## D-100: the affair of `npc_id` the player has heard of and that still goes
## on: its "a|b" key, or "".
func _affair_known(npc_id: String) -> String:
	if _blackmail.data.is_empty() or str(people_by_id.get(npc_id, {}).get("partner", "")) == "":
		return ""
	for sid: String in gossip.get(PLAYER_ID, {}):
		var s: Dictionary = gossip[PLAYER_ID][sid]
		var who: Array = s.get("who", [])
		if str(s.get("kind", "")) == "tradimento" and who.size() == 2 and who.has(npc_id):
			var k := NpcInteractions.key(str(who[0]), str(who[1]))
			if lovers.has(k):
				return k
	return ""


## D-149: the freshest theft, brawl or blackmail the player has heard of,
## with nobody caught; by `npc_id`, or by anyone when "".
func _crime_known(npc_id: String = "") -> Dictionary:
	var best := {}
	if _blackmail.data.is_empty() or _crimes.data.is_empty():
		return best
	for s: Dictionary in gossip.get(PLAYER_ID, {}).values():
		if not _crimes.data["kinds"].has(str(s["kind"])) or str(s["outcome"]) != "unsolved" or (npc_id != "" and not npc_id in s["who"]) \
				or not (s["who"] as Array).all(func(i: String) -> bool: return people_by_id.has(i) and Lifecycle.is_alive(people_by_id[i]) and int(people_by_id[i]["age"]) >= 18):
			continue
		if best.is_empty() or int(s["crime_day"]) > int(best["crime_day"]):
			best = s
	return best


## The police learn who did it: cells and a fine, and everybody's story changes.
func _crime_solved(s: Dictionary) -> void:
	var kind := str(s["kind"])
	var who: Array = s["who"]
	var outcome := "reported"
	for id: String in who:
		var p: Dictionary = people_by_id[id]
		var r: Dictionary = _custody.hold(custody, p, clock.day(), clock.minute_of_day(), int(_crimes.data["kinds"][kind]["hours"]), str(_crimes.data["kinds"][kind]["label"]), Calendar.span)
		if r["ok"]:
			custody = r["custody"]
			outcome = "arrested"
		_fine_villager(p, kind)
		_villager_lawyer(p)
	for k: String in gossip:
		for x: Dictionary in gossip[k].values():
			if x["kind"] == kind and x["who"] == who and int(x["crime_day"]) == int(s["crime_day"]):
				x["outcome"] = outcome
	for c: Dictionary in crimes:
		if c["kind"] == kind and c["who"] == who and int(c["day"]) == int(s["crime_day"]):
			c["outcome"] = outcome


## The player tells an officer what they know.
func _crime_told(npc_id: String, p: Dictionary) -> void:
	var s := _crime_known()
	if s.is_empty():
		return
	var names := " e ".join(PackedStringArray((s["who"] as Array).map(func(i: String) -> String: return NpcCard.title_of(people_by_id[i], true))))
	var told := "Grazie. Di %s ci occupiamo subito noi." % names
	if npc_id in s["who"]:
		told = "Parli di me? Fuori di qui."
	else:
		_crime_solved(s)
		for id: String in s["who"]:  # they guess who talked
			if absi(hash([int(population.get("seed", 0)), id, clock.day(), "chi ha parlato"])) % 100 < 50:
				_group_warm([id], -40)
		var rel: Dictionary = relations.get(npc_id, PlayerRelations.empty())
		rel["warmth"] = clampi(int(rel["warmth"]) + 5, -100, 100)
		relations[npc_id] = rel
	_hud.dialogue_panel.add_line(NpcCard.title_of(p, knows(npc_id, "name")), told, false)
	_refresh_actions(npc_id)
	save_world()
	Log.info("World", "denuncia del giocatore: %s" % s["kind"])


## D-149: villagers with few scruples squeeze each other over affairs.
func _villager_blackmail(events: Array) -> void:
	var v: Dictionary = _blackmail.data.get("villagers", {})
	if v.is_empty() or economy.is_empty() or _crimes.data.is_empty():
		return
	var seed := int(population.get("seed", 0))
	for k: String in lovers.keys():
		for id: String in gossip:
			var p: Dictionary = people_by_id.get(id, {})
			if p.is_empty() or not Lifecycle.is_alive(p) or p.get("tourist", false) or int(p["age"]) < 18 or int(p["traits"].get("honesty", 50)) > int(v["honesty"]) \
					or id in k.split("|") or absi(hash([seed, _couple_round, id, k, "ricatto tra abitanti"])) % 100 >= int(v["pct"]):
				continue
			var victim := ""
			for s: Dictionary in gossip[id].values():
				if s["kind"] == "tradimento" and s["who"].size() == 2 and NpcInteractions.key(s["who"][0], s["who"][1]) == k:
					victim = s["who"][0]
			var t: Dictionary = people_by_id.get(victim, {})
			if t.is_empty() or not Lifecycle.is_alive(t) or int(t["age"]) < 18 or str(t.get("partner", "")) in ["", id] or t["household"] == p["household"]:
				continue
			var have := Purse.balance(economy, t["household"])
			var ask := _blackmail.demand(have)
			var lk := NpcInteractions.key(victim, str(t["partner"]))
			var r := _blackmail.resolve(t, int((links.get(lk, {}).get("warmth", {}) as Dictionary).get(victim, 0)), have >= ask, absi(hash([seed, victim, id, clock.day(), "paga"])) % 100)
			_think_less(victim, id, -int(v["warmth"]))
			_lose_trust(victim, id, Feelings.BETRAYAL)
			if links.has(NpcInteractions.key(victim, id)):
				Brawls.wrong(links[NpcInteractions.key(victim, id)], victim, "ricatto", Calendar.date_of(clock.day()))
			if r["paid"]:
				_group_pay(t["household"], p["household"], ask, "ricatto")
			elif r["confess"]:
				var ids := k.split("|")
				_affair_found({"key": k, "partner": t["partner"], "cheater": victim, "lover": ids[1] if ids[0] == victim else ids[0]}, events)
			var record := {"day": clock.day(), "minute": 0, "kind": "ricatto", "who": [id], "place": "", "outcome": "unsolved"}
			crimes = _crimes.add(crimes, record)
			gossip = Gossip.learn(gossip, victim, record, clock.day(), true)
			if _blackmail.reports(t, absi(hash([seed, victim, id, clock.day(), "denuncia tra abitanti"])) % 100):
				_crime_solved({"kind": "ricatto", "who": [id], "crime_day": clock.day()})
				_blackmail_news.append(str(v["news"]).format({"name": NpcCard.title_of(p, true)}))
			Log.info("World", "ricatto tra abitanti: %s su %s, %s" % [id, victim, "pagato" if r["paid"] else "rifiutato"])
			break


## D-101: who paid may go to the carabinieri.
func _blackmail_revenge() -> void:
	if _blackmail.data.is_empty():
		return
	var keep: Array = []
	for b: Dictionary in blackmails:
		var p: Dictionary = people_by_id.get(str(b["npc"]), {})
		if p.is_empty() or not Lifecycle.is_alive(p) or clock.day() - int(b["day"]) > Calendar.played_days(7 * int(_blackmail.data["revenge"]["weeks"])):
			continue
		var seed := int(population.get("seed", 0))
		var asked := int(b.get("demand", 0)) > 0
		if asked and str(b.get("answer", "")) != "report" and absi(hash([seed, b["npc"], clock.day(), "minaccia vera"])) % 100 >= int(_blackmail.data["counter"]["report_pct"]):
			_blackmail_news.append(_blackmail.counter_text("dropped", p))
			continue
		if not asked and not _blackmail.reports(p, Calendar.weekly(absi(hash([seed, b["npc"], clock.day(), "denuncia"])) % 100)):
			if str(b.get("kind", "ricatto")) == "ricatto" and not keep.any(func(x: Dictionary) -> bool: return int(x.get("demand", 0)) > 0) \
					and _blackmail.counters(p, int(b.get("asks", 0)), Calendar.weekly(absi(hash([seed, b["npc"], clock.day(), "contro-ricatto"])) % 100)):
				b["asks"] = int(b.get("asks", 0)) + 1
				b["demand"] = int(float(b["cents"]) * float(_blackmail.data["counter"]["factor"]))
				_blackmail_news.append(_blackmail.counter_text("news", p))
				Log.info("World", "contro-ricatto di %s: %s" % [p["id"], Purse.money(int(b["demand"]))])
			keep.append(b)
			continue
		if str(b.get("kind", "ricatto")) == "minaccia":
			var th: Dictionary = _blackmail.data["threat"]
			var tf := int(float(th["fine_cents"]) * _market.cpi(market))
			_player_fine(Business.OUTSIDE, tf, "multa per minacce")
			arrest_hours = maxi(arrest_hours, int(th["hours"]))
			_blackmail_news.append("%s ti ha denunciato per le minacce: multa di %s, da pagare in banca entro due settimane.%s" % [p["first_name"], Purse.money(tf), _fee_text(_fine_lawyer(Purse.PLAYER, tf))])
			continue
		var cents := int(b["cents"])
		var back := mini(cents, Purse.balance(economy, Purse.PLAYER))
		if back > 0:
			economy = _purse.pay(economy, Purse.PLAYER, str(p.get("household", "")), back, "restituzione ricatto", clock.day(), 0)["state"]
		var fine := _blackmail.fine(cents)
		_player_fine(Business.OUTSIDE, fine, "multa per ricatto")
		_player_deed("ricatto", "", [p["id"]])
		arrest_hours = maxi(arrest_hours, int(_blackmail.data["revenge"].get("hours", 0)))
		_blackmail_news.append("%s ti ha denunciato per il ricatto. Restituisci %s e hai una multa di %s, da pagare in banca entro due settimane.%s Ora lo sa tutto il paese." % [p["first_name"], Purse.money(back), Purse.money(fine), _fee_text(_fine_lawyer(Purse.PLAYER, fine))])
		Log.info("World", "denuncia per ricatto da %s" % p["id"])
	blackmails = keep


## The demand waiting for an answer (D-142), {} if none.
func _counter_demand() -> Dictionary:
	for b: Dictionary in blackmails:
		if int(b.get("demand", 0)) > 0 and str(b.get("answer", "")) == "":
			return b
	return {}


func _counter_menu() -> void:
	var b := _counter_demand()
	var p: Dictionary = people_by_id.get(str(b.get("npc", "")), {})
	if p.is_empty():
		return
	var money := Purse.money(int(b["demand"]))
	var options: Array = [{"id": "pay", "label": "Paga %s" % money}, {"id": "refuse", "label": "Non rispondere"}]
	if _affair_known(p["id"]) != "":
		options.append({"id": "standoff", "label": "Se parli tu, parlo anch'io"})
	_ask("counter", NpcCard.title_of(p, true), _blackmail.counter_text("text", p, money), options, "Decido dopo")


func _counter_choice(id: String) -> void:
	var b := _counter_demand()
	var p: Dictionary = people_by_id.get(str(b.get("npc", "")), {})
	if p.is_empty():
		return
	var cents := int(b["demand"])
	var told := "refused"
	match id:
		"pay":
			if not _charge(str(p["household"]), cents, "contro-ricatto"):
				return
			told = "paid"
			b["demand"] = 0
			if not _blackmail.asks_again(p, int(b["asks"])):
				blackmails.erase(b)
		"standoff":
			if _blackmail.gives_in(p, absi(hash([int(population.get("seed", 0)), b["npc"], clock.day(), "parlo anch'io"])) % 100):
				told = "standoff_ok"
				blackmails.erase(b)
			else:
				told = "standoff_no"
				b["answer"] = "report"
		_:
			b["answer"] = "refused"
	_message_cell = player_cell()
	_hud.show_message(NpcCard.title_of(p, true), _blackmail.counter_text(told, p, Purse.money(cents)))
	Log.info("World", "contro-ricatto di %s: %s" % [p["id"], told])


## D-100: the player demands money for keeping quiet.
func _blackmail_npc(npc_id: String) -> void:
	var p: Dictionary = people_by_id[npc_id]
	var k := _affair_known(npc_id)
	var key := "court|blackmail|%s|%d" % [npc_id, clock.day()]
	var crime := _crime_known(npc_id) if k == "" else {}
	if (k == "" and crime.is_empty()) or _tried.has(key):
		return
	_tried[key] = true
	var hid := str(p.get("household", ""))
	var have := Purse.balance(economy, hid) if not economy.is_empty() else 0
	var ask := _blackmail.demand(have)
	var mate := str(p["partner"])
	var attach := int((links.get(NpcInteractions.key(npc_id, mate), {}).get("warmth", {}) as Dictionary).get(npc_id, 0))
	if k == "":
		attach = int(_blackmail.data["crime"]["fear"])
	var r := _blackmail.resolve(p, attach, have >= ask, absi(hash([int(population.get("seed", 0)), npc_id, clock.day(), "ricatto"])) % 100, k == "")
	_hud.dialogue_panel.add_line("Tu", "(%s. Il mio silenzio costa %s.)" % ["So della tua relazione" if k != "" else "So cosa hai fatto", Purse.money(ask)], true)
	_hud.dialogue_panel.add_line(NpcCard.title_of(p, knows(npc_id, "name")), r["text"], false)
	var rel: Dictionary = relations.get(npc_id, PlayerRelations.empty())
	rel["warmth"] = clampi(int(rel["warmth"]) + int(r["warmth"]), -100, 100)
	relations[npc_id] = rel
	if r["paid"]:
		var res := _purse.pay(economy, hid, Purse.PLAYER, ask, "ricatto", clock.day(), clock.minute_of_day())
		if res["ok"]:
			economy = res["state"]
		_remember(npc_id, "blackmailed", 3)
		blackmails.append({"npc": npc_id, "cents": ask, "day": clock.day()})
		if not _rep.data.is_empty():
			reputation = _rep.learned(reputation, npc_id, "ricatto", true)  # in private: only the victim knows
	elif r["confess"] and k == "":
		_crime_solved(crime)
	elif r["confess"]:
		var ids := k.split("|")
		var events: Array = []
		_affair_found({"key": k, "partner": mate, "cheater": npc_id, "lover": ids[1] if ids[0] == npc_id else ids[0]}, events)
		_family_news(events)
	_refresh_actions(npc_id)
	Log.info("World", "ricatto su %s: %s" % [npc_id, "pagato" if r["paid"] else ("confessa" if r["confess"] else "rifiuta")])


## A courtship step from the composer (D-035).
func _on_courtship_requested(action: String) -> void:
	var npc_id: String = _hud.dialogue_panel.npc_id
	if action == "blackmail":
		if people_by_id.has(npc_id):
			_blackmail_npc(npc_id)
		return
	var p: Dictionary = people_by_id.get(npc_id, {})
	if p.is_empty() or player.is_empty():
		return
	var label := action
	for a: Dictionary in _courtship.data["actions"]:
		if a["id"] == action:
			label = a["label"]
	_hud.dialogue_panel.add_line("Tu", "(%s)" % label, true)
	var key := "court|%s|%s|%d" % [action, npc_id, clock.day()]
	var rel: Dictionary = relations.get(npc_id, PlayerRelations.empty())
	var r := _courtship.resolve(action, p, {"rel": rel, "attraction": _gen.attraction.attraction(p, player),
		"tried": _tried.has(key), "seed": int(population.get("seed", 0)), "day": clock.day(), "bound_to": _official_partner(),
		"homeless": residence["home"] == ""})
	var fee := _divorce_fee() if action == "separate" and r["ok"] else 0
	if fee > 0 and not _charge(_divorce_payee(), fee, "separazione"):
		return  # chapter 3: no money for the fee, nothing changes
	if r["valid"]:
		_tried[key] = true
	var promise: bool = action == "propose" and r["ok"]
	if promise:  # M1 A: the yes makes the pair promised; only the wedding makes them married
		r["stage"] = Courtship.stage(rel)
		rel["promised"] = clock.day()
	rel["warmth"] = clampi(int(rel["warmth"]) + int(r["warmth"]), -100, 100)
	rel["familiarity"] = clampi(int(rel["familiarity"]) + int(r["familiarity"]), 0, 100)
	var was := Courtship.stage(rel)
	rel["romance"] = r["stage"]
	rel["peak"] = _peak(rel)
	if action == "separate" and r["ok"]:  # chapter 3: the marriage holds until the divorce
		rel["sep_date"] = Calendar.date_of(clock.day())
		rel["sep_fee"] = fee
		_family_news([{"kind": "separazione", "who": [npc_id, PLAYER_ID], "extra": []}])
	if action == "reconcile" and r["ok"]:  # the fee is not refunded; the story stays
		rel.erase("sep_date")
		rel.erase("sep_fee")
		_family_news([{"kind": "riconciliazione", "who": [npc_id, PLAYER_ID], "extra": []}])
	if action == "break_up" and r["ok"]:  # P3 A: cold for a while, and the town talks
		rel["cold_until"] = clock.day() + Calendar.played_days(int((_courtship.data.get("ended", {}) as Dictionary).get("cold_weeks", 0)) * 7)
		_family_news([{"kind": "separazione", "who": [npc_id, PLAYER_ID], "extra": []}])
	if r["ok"] and action in ["move_in", "come_live"]:
		rel["moving_in"] = true  # Complete SP 4: at the next wake-up
	relations[npc_id] = rel
	if action in ["break_up", "separate"] and r["ok"]:
		rel.erase("moving_in")
		_unpromise(rel)
		var fam := _household(str(p.get("household", "")))
		if fam.get("with_player", false):
			var gone := _family_out(fam)
			if gone != "":
				_diary_note(gone)
	var mate: Dictionary = people_by_id.get(str(p.get("partner", "")), {})
	if r["ok"] and _official(rel) and not _official({"romance": was}) and not mate.is_empty() and Lifecycle.is_alive(mate):
		var events: Array = []  # one official bond at a time: they leave their partner for the player
		_separate(p, mate, events)
		_family_news(events)
	if promise:
		_diary_note(_wedding_text("promised_note", p))
	if Courtship.stage(rel) != was:
		_diary_note("Tra te e %s: %s." % [NpcCard.title_of(p, knows(npc_id, "name")), _bond_label(rel, p) if Courtship.stage(rel) != "" else "è finita"])
	_hud.dialogue_panel.add_line(NpcCard.title_of(p, knows(npc_id, "name")), r["text"], false)
	if Config.get_bool("game.debug_mode", false) and r["valid"]:
		_hud.dialogue_panel.add_line("Debug", Courtship.explain(r), true)
	if action == "night" and r["ok"]:
		_player_night(p)
	_refresh_actions(npc_id)
	Log.info("World", "corteggiamento %s su %s: %s" % [action, npc_id, "sì" if r["ok"] else "no"])


## The player as a parent for PopulationGenerator.newborn: their looks; the
## genome of the other parent stands in, since the player has none.
func _player_parent(other: Dictionary) -> Dictionary:
	return {"id": PLAYER_ID, "surname": str(player.get("surname", other["surname"])), "first_name": "",
		"appearance": player.get("appearance", other["appearance"]), "genome": str(player.get("genome", other.get("genome", "")))}


## D-102: the player's baby is born and lives with the father's family.
func _player_birth() -> void:
	if pregnancy.is_empty() or clock.day() < int(pregnancy["due"]):
		return
	var dad: Dictionary = people_by_id.get(str(pregnancy["father"]), {})
	pregnancy = {}
	if dad.is_empty() or dad.get("deceased", false) or dad.get("tourist", false):
		_estate()["births"].append(Purse.PLAYER)
		_hud.show_message("Una nascita", "È nato tuo figlio. Il padre non c'è: lo cresci tu, lontano dal paese.")
		_message_cell = player_cell()
		return
	var mom := _player_parent(dad)
	mom.merge({"household": dad["household"], "home": dad["home"], "unit": dad.get("unit", -1)}, true)
	var baby: Dictionary = _gen.newborn(population["people"], mom, dad, int(population.get("seed", 0)))
	population["people"].append(baby)
	people_by_id[baby["id"]] = baby
	var h := _household(str(baby["household"]))
	if not h.is_empty():
		(h["members"] as Array).append(baby["id"])
	knowledge[baby["id"]] = ["name", "family", "home"]
	_family_news([{"kind": "nascita", "who": [dad["id"]], "extra": [baby["id"]]}])
	_message_cell = player_cell()
	_hud.show_message("Una nascita", "È nat%s %s, figli%s tuo e di %s. %s" % ["o" if baby["gender"] == "M" else "a", baby["first_name"], "o" if baby["gender"] == "M" else "a", dad["first_name"], _courtship.cohabit_text("born_here") if h.get("with_player", false) else "Vive con la famiglia del padre."])


## D-098: after a night with the player: a secret affair if the villager has
## a partner, and sometimes a child.
func _player_night(p: Dictionary) -> void:
	var n: Dictionary = _courtship.data.get("night", {})
	var mate: Dictionary = people_by_id.get(str(p.get("partner", "")), {})
	if not mate.is_empty() and Lifecycle.is_alive(mate):
		lovers[NpcInteractions.key(PLAYER_ID, p["id"])] = clock.day()
	if not n.is_empty() and str(player.get("gender", "M")) == "F" and p.get("gender", "") == "M" and pregnancy.is_empty() 			and int(player.get("age", 30)) <= int(n.get("max_player_mother_age", 45)) 			and absi(hash([int(population.get("seed", 0)), p["id"], clock.day(), "notte"])) % 100 < int(n["baby_pct"]):
		pregnancy = {"father": p["id"], "due": clock.day() + 7 * int(n.get("weeks", 38))}
		_hud.show_message("Una notizia", "Aspetti un bambino da %s." % p["first_name"])
		_message_cell = player_cell()
		return
	if n.is_empty() or p.get("gender", "") != "F" or str(player.get("gender", "M")) != "M" or int(p["age"]) > int(n["max_mother_age"]) or p.get("tourist", false):
		return
	if absi(hash([int(population.get("seed", 0)), p["id"], clock.day(), "notte"])) % 100 >= int(n["baby_pct"]):
		return
	var dad := _player_parent(p)
	var baby: Dictionary = _gen.newborn(population["people"], p, dad, int(population.get("seed", 0)))
	if not mate.is_empty():
		baby["surname"] = mate["surname"]
		baby["secret_father"] = PLAYER_ID
	population["people"].append(baby)
	people_by_id[baby["id"]] = baby
	var h := _household(str(baby["household"]))
	if not h.is_empty():
		(h["members"] as Array).append(baby["id"])
	_family_news([{"kind": "nascita", "who": [p["id"], mate["id"] if not mate.is_empty() else p["id"]], "extra": [baby["id"]]}])
	_hud.show_message("Una notizia", "%s aspetta un bambino. %s" % [p["first_name"], "Tuo, anche se porterà il cognome di %s." % mate["first_name"] if not mate.is_empty() else "È tuo."])
	_message_cell = player_cell()


## Promises falling due (D-072): paid by themselves if the money is there,
## else broken, which the villager remembers and tells.
func _promises_due(day: int) -> void:
	var keep: Array = []
	for pr: Dictionary in promises:
		if int(pr["due"]) > day:
			keep.append(pr)
			continue
		var id := str(pr["npc"])
		var p: Dictionary = people_by_id.get(id, {})
		if p.is_empty() or not Lifecycle.is_alive(p):
			continue
		var name := NpcCard.title_of(p, knows(id, "name"))
		var can := economy.is_empty() or Purse.balance(economy, Purse.PLAYER) >= int(pr["cents"])
		if can and _charge(id, int(pr["cents"]), "promessa"):
			_remember(id, "promise_kept", 2)
			_message_cell = player_cell()
			_hud.show_message("Promessa", "Hai dato %s a %s, come promesso." % [Purse.money(int(pr["cents"])), name])
		else:
			var rel: Dictionary = relations.get(id, PlayerRelations.empty())
			rel["warmth"] = clampi(int(rel["warmth"]) + int(_ops.promise_terms()["broken_warmth"]), -100, 100)
			relations[id] = rel
			_remember(id, "promise_broken", 3)
			_player_deed("promessa_mancata", "", [id])
			_message_cell = player_cell()
			_hud.show_message("Promessa", "Non avevi i soldi promessi a %s: promessa mancata." % name)
	promises = keep


## D-099: the player tells someone their partner cheats on them: if there
## really is an affair, it is found out now.
func _told_betrayal(listener: String, who: Array) -> void:
	if who.size() < 2:
		return
	var k := NpcInteractions.key(str(who[0]), str(who[1]))
	if not lovers.has(k):
		return
	for i in 2:
		if str(people_by_id.get(str(who[i]), {}).get("partner", "")) == listener:
			var events: Array = []
			_affair_found({"key": k, "partner": listener, "cheater": str(who[i]), "lover": str(who[1 - i])}, events)
			_family_news(events)
			_message_cell = player_cell()
			_hud.show_message("Un segreto svelato", "Hai aperto gli occhi a %s." % people_by_id[listener]["first_name"])
			return


## A social operation from the composer (GDD §18.4, §18.5).
func _on_action_requested(op: String, target_id: String, levers: Array) -> void:
	var npc_id: String = _hud.dialogue_panel.npc_id
	var p: Dictionary = people_by_id.get(npc_id, {})
	var t: Dictionary = people_by_id.get(target_id, {})
	if p.is_empty() or t.is_empty():
		return
	var op_label := ""
	for o: Dictionary in _ops.operations():
		if o["id"] == op:
			op_label = o["label"]
	_hud.dialogue_panel.add_line("Tu", "(%s: %s)" % [op_label, NpcCard.title_of(t, true)], true)
	var key := "%s|%s|%s|%d" % [op, npc_id, target_id, clock.day()]
	var story := Gossip.about(gossip, PLAYER_ID, target_id)
	var r := _ops.resolve(op, p, t, levers, {"people_by_id": people_by_id, "workplaces": _workplaces,
		"seed": int(population.get("seed", 0)), "day": clock.day(), "known": knowledge.get(npc_id, []),
		"rel": relations.get(npc_id, {}), "tried": _tried.has(key),
		"caught_before": NpcMemory.has(memories.get(npc_id, {}), "lie_caught"),
		"skill": int((_skills.level(_me(), "persuasion") - 45.0) / 3.0),
		"can_pay": economy.is_empty() or Purse.balance(economy, Purse.PLAYER) >= _ops.bribe_cents(),
		"broke_before": NpcMemory.has(memories.get(npc_id, {}), "promise_broken"),
		"story": gossip.get(PLAYER_ID, {}).get(story, {}),
		"npc_knows_story": gossip.get(npc_id, {}).has(story),
		"describe_facts": func(x: Dictionary) -> String:
			var occ: String = NpcCard.section(NpcCard.describe(x, people_by_id, _gen, home_title(x), true), "Occupazione")
			return "Occupazione: %s. Casa: %s." % [occ.to_lower(), home_title(x)]})
	if r["valid"]:
		_tried[key] = true
		_skills.learn(_me(), "persuasion", "practice", 2.0 * Calendar.weeks(), 1.0 if r["ok"] else 0.6)
	# D-071: the bribe passes only when taken; a failed payment undoes the deal.
	if int(r["pay"]) > 0 and not _charge(npc_id, int(r["pay"]), "corruzione"):
		r["ok"] = false
		r["learn"] = {}
		r["warmth"] = {}
		r["deed"] = ""
	# D-072: who tells about someone may also pass on the freshest story they know.
	var also_said := ""
	if op == "ask_about" and r["ok"]:
		var heard := Gossip.about(gossip, npc_id, target_id)
		if heard != "":
			gossip = Gossip.pass_on(gossip, npc_id, PLAYER_ID, heard, clock.day())
			also_said = "E poi: " + story_text(gossip[PLAYER_ID][heard])
	if r["tell"]:
		gossip = Gossip.pass_on(gossip, PLAYER_ID, npc_id, story, clock.day())
		var told: Dictionary = gossip[npc_id][story]
		if str(told["kind"]) == "tradimento":
			_told_betrayal(npc_id, told["who"])
		if (told["who"] as Array).has(PLAYER_ID) and not _rep.data.is_empty():
			reputation = _rep.learned(reputation, npc_id, str(told["kind"]), false)
		if _gossip.blames(str(told["kind"])):
			for c: String in Gossip.guilty(told):
				_blame(npc_id, c, str(told["kind"]), story, false)
	if int(r["promise"]) > 0:
		promises.append({"npc": npc_id, "cents": int(r["promise"]), "due": clock.day() + int(_ops.promise_terms()["days"])})
	for id: String in r["learn"]:
		var facts: Array = knowledge.get(id, [])
		for f: String in r["learn"][id]:
			if not f in facts:
				facts.append(f)
		knowledge[id] = facts
	for id: String in r["warmth"]:
		var rel: Dictionary = relations.get(id, PlayerRelations.empty())
		rel["warmth"] = clampi(int(rel["warmth"]) + int(r["warmth"][id]), -100, 100)
		relations[id] = rel
	relations[npc_id] = PlayerRelations.after_line(relations.get(npc_id, PlayerRelations.empty()), p, "", clock.day())
	if r["valid"] or r["caught"]:
		var kind := "lie_caught" if r["caught"] else (op if op in ["ask_about", "inform"] else op + ("_ok" if r["ok"] else "_no"))
		if kind == "ask_about":
			kind = "asked_about"
		elif kind == "inform":
			kind = "informed"
		_remember(npc_id, kind, 3 if r["caught"] else (2 if op == "good_word" else 1), "", target_id)
		match r["pressure"]:
			"threat":
				_remember(npc_id, "threatened", 3, "", target_id)
				blackmails.append({"npc": npc_id, "cents": 0, "day": clock.day(), "kind": "minaccia"})  # D-109
			"promise":
				if r["ok"]:
					_remember(npc_id, "promised", 2, "", target_id)
			"bribe":
				if r["ok"]:
					_remember(npc_id, "bribed", 3, "", target_id)
				elif r["offended"]:
					_remember(npc_id, "bribe_refused", 3, "", target_id)
	if not str(r["deed"]).is_empty():
		_player_deed(str(r["deed"]), "", [npc_id])
	var title := NpcCard.title_of(p, knows(npc_id, "name"))
	_hud.dialogue_panel.add_line(title, r["text"], false)
	if also_said != "":
		_hud.dialogue_panel.add_line(title, also_said, false)
	if Config.get_bool("game.debug_mode", false) and r["valid"]:
		_hud.dialogue_panel.add_line("Debug", "probabilità %d%%%s" % [int(r["chance"]), ", bugia scoperta" if r["caught"] else ""], true)
	_refresh_actions(npc_id)
	Log.info("World", "operazione %s su %s per %s: %s" % [op, npc_id, target_id, "riuscita" if r["ok"] else "fallita"])


## The player said `text` (or picked `topic`): the villager answers from
## what they know; what the player learns goes to `knowledge`.
func _on_line_sent(topic: String, text: String) -> void:
	var npc_id: String = _hud.dialogue_panel.npc_id
	var p: Dictionary = people_by_id.get(npc_id, {})
	if p.is_empty():
		return
	var said := _hearing.parse(text) if not _hearing.data.is_empty() else {"text": text, "whisper": false}
	text = said["text"]
	var whisper: bool = said["whisper"] or _hud.dialogue_panel.whispering()
	if topic.is_empty():
		topic = _dialogue.topic_from_text(text, people_by_id)
	_hud.dialogue_panel.add_line("Tu (sussurri)" if whisper else "Tu", text, true)
	if _on_call == "":
		_overhear(npc_id, whisper)
	if topic == "gift" and not _shop.data.is_empty():
		var g := _goods_menu().map(func(o: Dictionary) -> Dictionary: return {"id": str(o["id"]).substr(2), "label": o["label"], "icon": o["icon"]})
		g.append_array(_art.gifts())
		if g.is_empty():
			_hud.dialogue_panel.add_line("Gioco", _shop.text("gift_none"), true)
		else:
			_ask("gift", _shop.text("gift_title"), "", g)
		return
	if not _goals.data.is_empty() and (topic == "dream" or (_goals.data["texts"]["keywords"] as Array).any(func(k: String) -> bool: return text.to_lower().contains(k))):
		_dream_asked(npc_id, p)
		return
	if topic == "art":
		_artists.talk(p)
		return
	if topic == "comfort":
		_comfort(npc_id, p)
		return
	if topic.begins_with("bond_"):
		_bond_asked(npc_id, p, topic.substr(5))
		return
	if topic == "report_crime":
		_crime_told(npc_id, p)
		return
	if topic == "weather" or (_weather.data["talk"]["keywords"] as Array).any(func(k: String) -> bool: return text.to_lower().contains(k)):
		_weather_talk(npc_id, p)
		return
	if topic == "service":
		if not _service_of(p).is_empty():
			_service_asked(npc_id, _service_of(p))
		return
	if topic.begins_with("topic_"):
		if topic in _group_topics(p):
			_group_asked(npc_id, p, topic)
		return
	var pr := _project_gathering()
	if not pr.is_empty() and (topic == "project" or (_projects.data["texts"]["keywords"] as Array).any(func(k: String) -> bool: return text.to_lower().contains(k))):
		_project_asked(npc_id, p, pr)
		return
	if politics["running"] and (topic == "vote" or text.to_lower().contains("votami") or text.to_lower().contains("il tuo voto")):
		_vote_asked(npc_id, p)
		return
	if politics["next"] >= 0 and text.to_lower().contains("sindaco"):
		_mayor_asked(npc_id, p)
		return
	var deal := _smuggling.proposal(text) if not _smuggling.data.is_empty() and not economy.is_empty() else ""
	if deal != "":
		_smuggle_proposed(npc_id, p, deal)
		return
	if not _phone.data.is_empty() and (topic == "phone" or _asks_number(text)):
		_number_asked(npc_id, p)
		return
	var turn := int(_turns.get(npc_id, 0)) + 1
	_turns[npc_id] = turn
	var where := npc_where(p, clock.minute_of_day())
	var place := "home" if where == p["home"] else ("school" if where == Routine.SCHOOL else ("away" if where in ["", Custody.CELLS] else "work"))
	var sections := NpcCard.describe(p, people_by_id, _gen, home_title(p), true)
	var rel: Dictionary = PlayerRelations.after_line(relations.get(npc_id, PlayerRelations.empty()), p, topic, clock.day())
	relations[npc_id] = rel
	var day := clock.day()
	var mem: Dictionary = _memory.consolidate(memories.get(npc_id, NpcMemory.empty()), day)
	var met := NpcMemory.has_met(mem)
	var said_before := topic in ["name", "job", "family", "home"] and NpcMemory.told_today(mem, topic, day)
	var r := _dialogue.reply(p, "greet_again" if topic == "greet" and met else topic, {"people_by_id": people_by_id, "home_title": home_title(p),
		"occupation": NpcCard.section(sections, "Occupazione"), "place": place, "text": text, "turn": turn, "arrived": int(_household(p["household"]).get("arrived", 0)),
		"seed": int(population.get("seed", 0)), "workplaces": _workplaces, "story": story_text(Gossip.freshest(gossip, npc_id)),
		"story_seen": Gossip.freshest(gossip, npc_id).get("seen", false),
		"tone": DayQuirks.shifted_tone(PlayerRelations.shifted_tone(Dialogue.tone(p), {"warmth": 20} if _hates_me(p) == "sly" else _with_fame(p["id"], rel)), quirk_today(p))})
	var facts: Array = knowledge.get(npc_id, [])
	for f: String in r["learned"]:
		if not f in facts:
			facts.append(f)
	knowledge[npc_id] = facts
	# Hearing about the family, the player learns the relatives' names.
	if "family" in r["learned"]:
		var kin := Kinship.official_parents(p).duplicate()
		if p["partner"] != "":
			kin.append(p["partner"])
		elif people_by_id.has(str(p.get("late_partner", ""))):
			kin.append(p["late_partner"])
		for o: Dictionary in population["people"]:
			if npc_id in Kinship.official_parents(o):
				kin.append(o["id"])
		for k: String in kin:
			var kf: Array = knowledge.get(k, [])
			if not "name" in kf:
				kf.append("name")
			knowledge[k] = kf
	_refresh_actions(npc_id)
	var title := NpcCard.title_of(p, knows(npc_id, "name"))
	_hud.dialogue_panel.set_title(title)
	var answer: String = r["text"]
	if topic == "greet" and met:
		var recall := _memory.recall_line(mem, day, _names())
		if not recall.is_empty():
			answer += " " + recall
	elif said_before:
		answer = _memory.already_told() + " " + answer
	if topic in ["treat", "help"] and not _deeds.data.is_empty():
		answer = _good_deed(topic, p, rel)
		rel = relations[npc_id]
	elif topic == "offer" and not _subst.data.is_empty():
		answer = _offer_answer(p, rel)
	elif turn == 1 and float(use_state["bac"]) >= 0.8 and not _subst.data.is_empty():
		answer = str(_subst.data["texts"]["drunk_remark"]) + " " + answer
	_say(npc_id, p, title, answer, rel)
	memories[npc_id] = mem
	if topic in ["name", "job", "family", "home"]:
		_remember(npc_id, "asked", 1, topic)
	elif topic == "other":
		var about := Dialogue.mentioned(text, people_by_id)
		if not about.is_empty() and about != npc_id:
			_remember(npc_id, "asked_about", 1, "", about)
	else:
		_remember(npc_id, "", 0)
	Log.info("World", "dialogo %s: %s" % [npc_id, topic])


## D-029: who stands within earshot of the player hears the exchange (both
## lines: the villager answers at the same volume). Villagers remember it;
## the panel says who can hear. Other players: none yet (no multiplayer).
func _overhear(npc_id: String, whisper: bool) -> void:
	if _hearing.data.is_empty():
		return
	var cells := {}
	for id: String in _views:
		var v: Node2D = _views[id]
		if is_instance_valid(v) and v.visible:
			cells[id] = Vector2i((v.position / _tile_size).floor())
	var heard := _hearing.listeners(player_cell(), cells, whisper, [npc_id])
	var names := PackedStringArray()
	var strangers := 0
	var day := clock.day()
	for id: String in heard:
		if knows(id, "name"):
			names.append(NpcCard.title_of(people_by_id.get(id, {}), true))
		else:
			strangers += 1
		memories[id] = _memory.add(memories.get(id, NpcMemory.empty()), day, "overheard", 1, "", npc_id)
	if strangers > 0:
		names.append("una persona che non conosci" if strangers == 1 else "%d persone che non conosci" % strangers)
	_hud.dialogue_panel.set_hearers(names, whisper)
	if not heard.is_empty():
		Log.info("World", "dialogo con %s sentito da %s%s" % [npc_id, ", ".join(PackedStringArray(heard)), " (sussurro)" if whisper else ""])


## Shows the villager's line. With the AI voice ready (and not already busy),
## a "..." line appears and a worker thread asks for the rewrite; the template
## comes back on any failure (GDD §8.3: content from the simulation only).
func _say(npc_id: String, p: Dictionary, title: String, line: String, rel: Dictionary) -> void:
	var panel = _hud.dialogue_panel
	if not _voice.ready() or _voice_busy:
		panel.add_line(title, line, false)
		return
	var last: Array = Array(panel.lines()).slice(-4)
	panel.add_line(title, "…", false)
	var label: Label = panel.last_line()
	var sheet := {"name": "%s %s" % [p["first_name"], p["surname"]], "age": p["age"],
		"job": NpcCard.section(NpcCard.describe(p, people_by_id, _gen, home_title(p), true), "Occupazione"),
		"tone": DayQuirks.shifted_tone(PlayerRelations.shifted_tone(Dialogue.tone(p), _with_fame(p["id"], rel)), quirk_today(p)), "traits": p["traits"],
		"social": p.get("social", {}), "warmth": rel.get("warmth", 0),
		"familiarity": rel.get("familiarity", 0), "last": last}
	_voice_busy = true
	_voice_task = WorkerThreadPool.add_task(func() -> void:
		var r: Dictionary = _voice.rephrase(sheet, line)
		_voice_done.call_deferred(npc_id, label, title, r))


## Closing: stop the AI request still running and let its thread end first.
func _exit_tree() -> void:
	if _voice_task >= 0:
		OllamaProvider.abort_all = true
		WorkerThreadPool.wait_for_task_completion(_voice_task)
		_voice_task = -1


func _voice_done(npc_id: String, label: Label, title: String, r: Dictionary) -> void:
	if _voice_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_voice_task)
	_voice_task = -1
	_voice_busy = false
	_hud.dialogue_panel.set_line_text(label, title, r["text"])
	if r["ai"]:
		Log.info("World", "voce %s: riscritta" % npc_id)
		Log.debug("World", "voce %s: %s" % [npc_id, r["text"]])
	else:
		Log.info("World", "voce %s: battuta del modello (%s)" % [npc_id, r["why"]])


## Records a memory of the player; the first conversation is always remembered.
func _remember(npc_id: String, kind: String, weight: int, topic := "", about := "") -> void:
	var day := clock.day()
	var mem: Dictionary = memories.get(npc_id, NpcMemory.empty())
	if not NpcMemory.has_met(mem):
		mem = _memory.add(mem, day, "met", int(_memory.data["pin_weight"]))
	if not kind.is_empty():
		mem = _memory.add(mem, day, kind, weight, topic, about)
	if Feelings.MEMORIES.has(kind) and relations.has(npc_id):
		relations[npc_id]["trust"] = clampi(Feelings.of_player(relations[npc_id]) + int(Feelings.MEMORIES[kind]), 0, 100)
	memories[npc_id] = mem


## Full names by id, for the villagers' recollections.
func _names() -> Dictionary:
	var out := {}
	for id: String in people_by_id:
		out[id] = NpcCard.title_of(people_by_id[id], true)
	return out


# --- paid doctors, seizures, wear (D-155 to D-157) --------------------------------------

func _estate() -> Dictionary:
	for k: Array in [["index", 1.0], ["births", []], ["stock", []], ["wear", {}], ["cars", {}], ["lot", 2], ["sold", 0.0], ["trade", {}], ["patients", 0.0], ["operations", 0.0], ["born", 0.0], ["earned", {}], ["study", {}], ["school", {}], ["books", {}], ["income", {}], ["shock", {}], ["vans", {}], ["ref", 0.0], ["empty", {}]]:
		if not estate.has(k[0]):
			estate[k[0]] = k[1]
	return estate


func _cpi() -> float:
	return _market.cpi(market) if not _market.data.is_empty() else 1.0


func _care_price(kind: String, home := false) -> int:
	return _care.price(kind, float(_estate()["index"]), _cpi(), home)


## Who does `job` now: their household, the player, or 'fuori' if nobody.
func _worker_account(job: String) -> String:
	if str(work_state.get("job", "")) == "vac:" + job:
		return _firm(job) if _wear.data["van"]["depot"].has(job) else Purse.PLAYER
	for p: Dictionary in living():
		if p.get("job", "") == job:
			return str(p["household"])
	return Business.OUTSIDE


## Moves what `from` owes for care; the bank lends what is missing. Returns
## how much it lent.
func _care_pay(from: String, job: String, cents: int, reason: String) -> int:
	var to := _worker_account(job)
	if economy.is_empty() or cents <= 0 or to == from:
		return 0
	var lent := maxi(0, cents - maxi(0, Purse.balance(economy, from)))
	if lent > 0:
		_forced_loan(from, lent)
	economy = _purse.pay(economy, from, to, cents, reason, clock.day(), clock.minute_of_day(), true)["state"]
	return lent


## A loan nobody asked for, joined to the one already open. The head office
## ('fuori') helps when the branch is short of cash.
func _forced_loan(who: String, cents: int) -> void:
	if not _credit.bank_can(Purse.balance(economy, BANK), cents):
		economy = _purse.pay(economy, Business.OUTSIDE, BANK, cents, "fondi dalla sede centrale", clock.day(), 0)["state"]
	economy = _purse.pay(economy, BANK, who, cents, "prestito per il medico", clock.day(), 0, true)["state"]
	var old: Dictionary = loan if who == Purse.PLAYER else npc_loans.get(who, {})
	var fresh := _credit.open(cents + Credit.payoff(old), _credit.personal_rate(_loan_rate()), clock.day())
	fresh["missed"] = int(old.get("missed", 0))
	if who == Purse.PLAYER:
		loan = fresh
	else:
		npc_loans[who] = fresh


func _lent_text(lent: int) -> String:
	return " Non bastavano i soldi: la banca ti ha prestato %s, rata %s a settimana." % [Purse.money(lent), Purse.money(int(loan["instalment"]))] if lent > 0 else ""


## The player was carried to the clinic.
func _care_hurt() -> String:
	var kind := _care.kind(absi(hash([int(population.get("seed", 0)), int(clock.total_minutes), "ferito"])) % 100, true)
	var cents := _care_price(kind)
	var lent := _care_pay(Purse.PLAYER, "doctor", cents, str(_care.data["labels"][kind]))
	return "Ti hanno fatto una %s: %s.%s" % [_care.data["labels"][kind], Purse.money(cents), _lent_text(lent)]


## Yesterday's patients and the births pay the town's medics.
func _care_week() -> PackedStringArray:
	var news := PackedStringArray()
	var e := _estate()
	var seed := int(population.get("seed", 0))
	var day := clock.day() - 1
	var weeks := maxf(_span_passed / 7.0, 0.01)
	var sick: Array = living().filter(func(p: Dictionary) -> bool: return not p.get("tourist", false) and _quirks.quirk(p, day, seed) == "sick")
	var ill := {}
	for p: Dictionary in sick:
		ill[p["id"]] = true
	var at_home := {}
	for c: Dictionary in _quirks.house_calls(sick, _worker_account("doctor") != Business.OUTSIDE, seed, day):
		at_home[c["patient"]] = true
	var patients := 0
	var operations := 0
	var total := 0
	var jobs: Array = _care.data["specialists"]
	for p: Dictionary in living():
		if p.get("tourist", false):
			continue
		var hurt: bool = fight["out"].has(p["id"])
		var chance := weeks if ill.has(p["id"]) else weeks * float(_care.data["routine_pct"]) / 100.0
		var visits := floori(chance) + (1 if hurt else 0) + (1 if absi(hash([seed, p["id"], day, "visita"])) % 1000 < int(fposmod(chance, 1.0) * 1000.0) else 0)
		for i in visits:
			var r := absi(hash([seed, p["id"], day, i, "cura"]))
			var kind := _care.kind(r % 100, hurt and i == 0)
			var cents := _care_price(kind, kind == "visit" and i == 0 and at_home.has(p["id"]))
			_care_pay(str(p["household"]), jobs[(r / 100) % jobs.size()] if kind == "specialist" else "doctor", cents, str(_care.data["labels"][kind]))
			var by: String = jobs[(r / 100) % jobs.size()] if kind == "specialist" else "doctor"
			_earn(_worker_account(by), cents, by)
			patients += 1
			operations += 1 if kind == "operation" else 0
			total += cents
	for who: String in e["births"]:
		if who != Purse.PLAYER and _household(who).is_empty():
			continue
		var cents := _care_price("birth")
		var lent := _care_pay(who, "doctor", cents, "parto")
		total += cents
		if who == Purse.PLAYER:
			news.append("Il medico ti ha seguita durante il parto: %s.%s" % [Purse.money(cents), _lent_text(lent)])
	e["born"] = (e["births"] as Array).size() / weeks
	e["patients"] = patients / weeks
	e["operations"] = operations / weeks
	e["births"] = []
	var medics := 0
	for j: String in jobs:
		medics += 0 if _worker_account(j) == Business.OUTSIDE else 1
	e["index"] = _care.index(float(e["index"]), patients / weeks, medics)
	Log.info("World", "medici: %d visite e operazioni, incasso %s, indice %.2f" % [patients, Purse.money(total), e["index"]])
	return news


## The bank takes a thing worth `value`: returns what it credits.
func _to_bank(kind: String, value: int, key := "") -> int:
	if value <= 0:
		return 0
	_estate()["stock"].append({"kind": kind, "value": value, "key": key, "day": clock.day()})
	return int(value * float(_wear.data["seizure"]["bank_share"]))


func _seize_fee(debt: int) -> int:
	return _legal.fine_fee(debt, debt) if not _legal.data.is_empty() and not _vmoney.data.is_empty() and _legal.at_work(living()) else 0


## Closes a seizure: `got` was recovered on a debt of `owed` (lawyer's `fee`
## included). What is over goes back to the debtor.
func _close_seizure(who: String, owed: int, fee: int, got: int) -> void:
	if mini(fee, got) > 0:
		economy = _purse.pay(economy, BANK, _lawyer_account(), mini(fee, got), "avvocato: pignoramento", clock.day(), 0, true)["state"]
	if got > owed:
		economy = _purse.pay(economy, BANK, who, got - owed, "resto del pignoramento", clock.day(), 0, true)["state"]


func _take_cash(who: String, most: int) -> int:
	var cash := clampi(Purse.balance(economy, who), 0, maxi(most, 0))
	if cash > 0:
		economy = _purse.pay(economy, who, BANK, cash, "pignoramento", clock.day(), 0)["state"]
	return cash


## Closes a business: the till goes to the owner, where it is taken next.
func _seize_business(r: Dictionary) -> int:
	var worth: Dictionary = _firms.kind(r)
	_firms.close(r["id"])
	return _to_bank("equipment", int(worth.get("equipment", 0) * _cpi() * float(_wear.data["seizure"]["equipment_share"])))


func _home_value() -> int:
	return int(_housing.price(home_rent, _loan_rate()) * float(_housing.data["market"]["sell_share"])) if _housing.data.has("market") and home_rent > 0.0 else 0


func _seize_player() -> String:
	var debt := Credit.payoff(loan)
	var fee := _seize_fee(debt)
	var owed := debt + fee
	var lost := PackedStringArray()
	var got := _take_cash(Purse.PLAYER, owed)
	if got > 0:
		lost.append(Purse.money(got) + " in contanti")
	if got < owed and not goods.is_empty():
		var worth := 0.0
		for g: String in goods:
			worth += (_market.price(market, g) + _order_price(g)) * int(goods[g]) * float(_wear.data["seizure"]["goods_share"])
		goods = {}
		worn = {}
		_dress_player()
		got += _to_bank("goods", int(worth))
		lost.append("gli oggetti che avevi")
	if got < owed and _estate()["cars"].has(PLAYER_ID):
		got += _to_bank("car", _car_worth(PLAYER_ID))
		estate["cars"].erase(PLAYER_ID)
		lost.append("l'auto")
	for r: Dictionary in businesses.duplicate():
		if got < owed and r["owners"].size() == 1 and r["owner"] == PLAYER_ID:
			lost.append("l'attività «%s»" % _biz.type_of(r["type"]).get("label", ""))
			got += _seize_business(r)
			got += _take_cash(Purse.PLAYER, owed - got)
	var after := ""
	for k: String in _flats_to_lose():
		if got < owed and not mortgages.has(k):
			after += _lose_flat(k)
			got += _to_bank("home", _home_value(), k)
			lost.append("un appartamento")
	_firms.check_homes()
	_close_seizure(Purse.PLAYER, owed, fee, got)
	var left := maxi(0, debt + mini(fee, got) - got)  # nothing found, no fee added
	loan = _credit.open(left, _credit.personal_rate(_loan_rate()), clock.day()) if left > 0 else {}
	Log.info("World", "pignoramento al giocatore: debito %s, recuperati %s" % [Purse.money(owed), Purse.money(got)])
	return "Non paghi il prestito da settimane. %s%s%s%s" % ["La banca pignora: %s." % ", ".join(lost) if not lost.is_empty() else "La banca non trova niente da pignorare.",
		" L'avvocato prende %s." % Purse.money(mini(fee, got)) if mini(fee, got) > 0 else "", " Restano da pagare %s." % Purse.money(left) if left > 0 else " Il debito è saldato.", after]


func _seize_household(h: Dictionary, l: Dictionary) -> void:
	var id: String = h["id"]
	var debt := Credit.payoff(l)
	var fee := _seize_fee(debt)
	var owed := debt + fee
	var got := _take_cash(id, owed)
	if got < owed:
		got += _to_bank("goods", int(_wear.data["seizure"]["npc_goods"]))
	if got < owed and _estate()["cars"].has(id):
		got += _to_bank("car", _car_worth(id))
		estate["cars"].erase(id)
	for r: Dictionary in businesses.duplicate():
		if got < owed and r["owners"].size() == 1 and str(people_by_id.get(r["owner"], {}).get("household", "")) == id:
			got += _seize_business(r)
			got += _take_cash(id, owed - got)
	var value := _home_value()
	if value > 0 and owed - got >= value * float(_wear.data["seizure"]["home_min"]) and str(h.get("guest_of", "")) == "" and int(h.get("unit", -1)) >= 0 and not _pays_rent(h) and not mortgages.has(id):
		got += _to_bank("home", value, "%s#%d" % [h["home"], int(h["unit"])])
		h["renter"] = true
	_close_seizure(id, owed, fee, got)
	Log.info("World", "pignoramento alla famiglia %s: debito %s, recuperati %s" % [id, Purse.money(owed), Purse.money(got)])


## The bank resells what it took.
func _resale_week() -> void:
	var keep := []
	for s: Dictionary in _estate()["stock"]:
		var value := int(s["value"])
		var buyer := ""
		if s["kind"] == "home":
			buyer = _home_buyer(str(s["key"]), value)
		else:
			for b: String in (["bld_autosalone", "bld_officina"] if s["kind"] == "car" else ["bld_negozi_via_roma", "bld_portici_sud", "bld_falegnameria"]):
				if buyer == "" and Purse.balance(economy, b) >= value * 2:
					buyer = b
		if buyer == "" and clock.day() - int(s["day"]) >= int(_wear.data["seizure"]["sell_weeks"]):
			buyer = Business.OUTSIDE
		if buyer == "":
			keep.append(s)
			continue
		economy = _purse.pay(economy, buyer, BANK, value, "acquisto di beni pignorati", clock.day(), 0)["state"]
		_bank_profit += value - int(value * float(_wear.data["seizure"]["bank_share"]))
		if s["kind"] == "car" and buyer != Business.OUTSIDE:
			estate["lot"] = int(estate["lot"]) + 1
		Log.info("World", "banca: venduto %s a %s per %s" % [s["kind"], buyer, Purse.money(value)])
	estate["stock"] = keep


## The tenant of a seized home buys it, or a household that rents moves in.
func _home_buyer(key: String, value: int) -> String:
	var live := _live_households()
	var empty := key in _free_homes(live)
	for h: Dictionary in population["households"]:
		if not live.has(h["id"]) or not _pays_rent(h) or Purse.balance(economy, h["id"]) < value + int(_credit.data["mortgage"]["npc_buffer"]):
			continue
		var here := "%s#%d" % [h.get("home", ""), int(h.get("unit", -1))] == key
		if not here and not empty:
			continue
		if not here:
			h["home"] = key.get_slice("#", 0)
			h["unit"] = int(key.get_slice("#", 1))
			for m: String in h.get("members", []):
				if people_by_id.has(m):
					people_by_id[m]["home"] = h["home"]
					people_by_id[m]["unit"] = h["unit"]
		h["renter"] = false
		arrears.erase(h["id"])
		return h["id"]
	return ""


func _bank_stock() -> void:
	var options: Array = []
	for i in _estate()["stock"].size():
		var s: Dictionary = estate["stock"][i]
		if s["kind"] == "home":
			options.append({"id": str(i), "label": "%s: %s" % [_address(str(s["key"])), Purse.money(int(s["value"]))]})
	_ask("stock", "Case pignorate", "Se dentro abita qualcuno, pagherà l'affitto a te.", options)


# --- wear ---

func _repair_cost(r: Dictionary) -> int:
	var away := _worker_account(str(r["job"])) == Business.OUTSIDE
	var price := _wear.repair(r, _vmoney.wage(_job_def(str(r["job"]))), _cpi(), away) * (1.0 if away else float(_estate()["trade"].get(r["job"], {}).get("price", 1.0)) * _rate(str(r["job"])))
	var on := not away and _firms.services_on()
	return craft_price(price, on, float(_firms.caps.data["margin"]) if on else 0.0)


## With services on, the town's craftsman takes the same margin as the firms
## that compete with it; the price compared is the price paid.
static func craft_price(price: float, services_on: bool, margin: float) -> int:
	return int(price * (1.0 + margin)) if services_on else int(price)


## Craftsmen with a shop are paid through it, the others in hand (D-161).
func _repair_account(job: String) -> String:
	var who := _worker_account(job)
	var shop := _vmoney.payer_for(_job_def(job))
	return shop if who != Business.OUTSIDE and shop.begins_with("bld_") else who


func _pay_repair(from: String, r: Dictionary, cost: int, to: String, reason: String) -> bool:
	if to == from:
		return true
	var res := _purse.pay(economy, from, to, cost, reason, clock.day(), 0)
	economy = res["state"]
	if res["ok"]:
		_repair_paid(to, r, cost)
	return res["ok"]


## The parts of a repair come from the hardware shop; the rest is earned.
func _repair_paid(to: String, r: Dictionary, cost: int) -> void:
	if to == Business.OUTSIDE:
		return
	var shop: String = _workload.data["parts_to"]
	var parts := mini(int(float(r["parts"]) * _cpi()), cost)
	if to.begins_with("bld_"):
		_vat(to, cost)
		_book(str(r["job"]), cost, parts)
	else:
		_earn(to, cost - parts, str(r["job"]))
	economy = _purse.pay(economy, to, shop, parts, "ricambi", clock.day(), 0, true)["state"]
	_vat(shop, parts)
	_book("hardware_owner", parts, parts / 2)
	economy = _purse.pay(economy, shop, Business.OUTSIDE, parts / 2, "materie prime", clock.day(), 0, true)["state"]


func _earn(household: String, cents: int, job: String = "") -> void:
	if job != "" and cents > 0:
		var id := str(_worker(job).get("id", PLAYER_ID if household == Purse.PLAYER else ""))
		if id != "":
			_gain[id] = int(_gain.get(id, 0)) + cents
	if household != Purse.PLAYER and not household.begins_with("ditta_") and cents > 0:
		_estate()["earned"][household] = int(estate["earned"].get(household, 0)) + cents


## Uses one of the player's things. True (and the repair menu) if it is broken.
func _thing_broken(id: String) -> bool:
	if economy.is_empty() or _vmoney.data.is_empty() or not _wear.data.get("mine", {}).has(id):
		return false
	if id == "casa_bed" and not _calendar.can_sleep(clock.minute_of_day()):
		return false
	var thing: String = _wear.data["mine"][id]
	if not _estate()["wear"].has(PLAYER_ID):
		estate["wear"][PLAYER_ID] = {}
	var mine: Dictionary = estate["wear"][PLAYER_ID]
	if float(mine.get(thing, 0.0)) < 1.0:
		mine[thing] = float(mine.get(thing, 0.0)) + _wear.used(thing, 1.0, Calendar.weeks()) / float(_wear.data["player_life"])
		return false
	var t: Dictionary = _wear.data["things"][thing]
	var options: Array = [{"id": thing, "label": "Fai riparare: %s\n%s" % [Purse.money(_repair_cost(t)), _job_def(t["job"]).get("name", t["job"])]}]
	options.append({"id": "self:" + thing, "label": "Riparalo tu (2 ore): %s di pezzi\nRiesce %d volte su 100" % [Purse.money(int(float(t["parts"]) * _cpi())), _self_repair(t)]})
	if thing == "bed":
		options.append({"id": "sleep", "label": "Dormi lo stesso"})
	_ask("repair", t["label"], "Non funziona più: troppo uso.", options)
	return true


func _car_worth(owner: String) -> int:
	return int(_car_price("used") * float(_wear.data["car"]["resale"]) * (1.0 - 0.5 * clampf(float(estate["cars"].get(owner, 1.0)), 0.0, 1.0)))


func _car_price(which: String) -> int:
	return _wear.car_price(which, float(_estate()["sold"]), int(estate["lot"]), _cpi())


## A stretch of town time of use for homes, workplaces and cars; what breaks
## is repaired when there is money for it.
func _wear_week() -> PackedStringArray:
	var e := _estate()
	var c: Dictionary = _wear.data["car"]
	var weeks := _span_passed / 7.0
	var seed := int(population.get("seed", 0))
	var people := {}
	var staff := {}
	var km := {}
	var vans := {}  # {person: job}
	var van_homes := {}
	for p: Dictionary in living():
		if p.get("tourist", false):
			continue
		var hh := str(p["household"])
		people[hh] = int(people.get(hh, 0)) + 1
		var place := str(_workplaces.get(p.get("job", ""), ""))
		if place.begins_with("bld_"):
			staff[place] = int(staff.get(place, 0)) + 1
		km[hh] = maxf(float(km.get(hh, c["town_km"])), float(c["job_km"].get(p.get("job", ""), 0)))
		if _wear.data["van"]["km"].has(p.get("job", "")):
			vans[p["id"]] = p["job"]
			van_homes[hh] = true
	if not e.has("cars_set"):
		e["cars_set"] = true
		for hh: String in people:
			if km[hh] > float(c["town_km"]) or (not van_homes.has(hh) and absi(hash([seed, hh, "auto"])) % 100 < int(c["household_pct"])):
				e["cars"][hh] = float(absi(hash([seed, hh, "usura"])) % 90) / 100.0
	_count_hands(weeks)
	var fixed := 0
	var spent := 0
	for thing: String in _wear.data["things"]:
		var t: Dictionary = _wear.data["things"][thing]
		var here := _repair_cost(t)
		var shop := _repair_account(str(t["job"]))
		var far_cost := _wear.repair(t, _vmoney.wage(_job_def(str(t["job"]))), _cpi(), true)
		for owner: String in people.keys() + (staff.keys() if thing in _wear.data["places"] else []):
			var home := people.has(owner)
			if not e["wear"].has(owner):
				e["wear"][owner] = {}
			var w: Dictionary = e["wear"][owner]
			var uses := float(t["uses"]) * (int(people[owner]) if home else int(staff[owner]) * int(_wear.data["place_uses"]))
			var now := float(w.get(thing, float(absi(hash([seed, owner, thing])) % 100) / 100.0)) + _wear.used(thing, uses, weeks)
			var from := owner if home else _vmoney.payer_of(owner)
			var free := _has_hands(str(t["job"]), float(t["hours"]))
			var cost := here if free else far_cost
			var to := shop if free else Business.OUTSIDE
			if now >= 1.0 and home and _firms.services_broken(owner, thing, now):
				now = float(w.get(thing, now))  # a firm took it, or it was replaced
			elif now >= 1.0 and Purse.balance(economy, from) >= cost * 3 and _pay_repair(from, t, cost, to, "riparazione: " + str(t["label"]).to_lower()):
				now = 0.0
				_use_hands(str(t["job"]), float(t["hours"]), free)
				fixed += 1
				spent += cost
			w[thing] = snappedf(minf(now, 1.0), 0.0001)
	for owner: String in e["wear"].keys():
		if owner != PLAYER_ID and not people.has(owner) and not staff.has(owner):
			e["wear"].erase(owner)
	var cars := 0
	var car_here := _repair_cost(c["repair"])
	var car_far := _wear.repair(c["repair"], _vmoney.wage(_job_def("mechanic")), _cpi(), true)
	var car_spent := 0
	for owner: String in e["cars"].keys():
		if owner == PLAYER_ID:
			continue
		if not people.has(owner):
			e["cars"].erase(owner)
			continue
		var far := float(km[owner]) * weeks
		var now := minf(1.0, float(e["cars"][owner]) + _wear.driven(far, far * float(c["town_hours"]) / float(c["town_km"])))
		if now >= 1.0 and van_homes.has(owner):  # the firm's one is enough
			var sold := _purse.pay(economy, "bld_autosalone", owner, _car_worth(owner), "acquisto auto usata", clock.day(), 0)
			if sold["ok"]:
				economy = sold["state"]
				e["cars"].erase(owner)
				e["lot"] = int(e["lot"]) + 1
				continue
		var free := _has_hands("mechanic", float(c["repair"]["hours"]))
		var car_cost := car_here if free else car_far
		if now >= 1.0 and Purse.balance(economy, owner) >= car_cost * 2 and _pay_repair(owner, c["repair"], car_cost, _repair_account("mechanic") if free else Business.OUTSIDE, "riparazione dell'auto"):
			now = 0.0
			car_spent += car_cost
			_use_hands("mechanic", float(c["repair"]["hours"]), free)
			cars += 1
		e["cars"][owner] = snappedf(now, 0.0001)
	var firm_spent := _vans_week(vans, weeks)
	e["sold"] = float(e["sold"]) * pow(0.75, weeks)
	e["lot"] = clampi(int(e["lot"]), 1, 12)
	Log.info("World", "usura: %d riparazioni per %s, %d auto dal meccanico per %s, furgoni %s" % [fixed, Purse.money(spent), cars, Purse.money(car_spent), Purse.money(firm_spent)])
	return PackedStringArray(["La tua auto è ferma: serve il meccanico."]) if float(e["cars"].get(PLAYER_ID, 0.0)) >= 1.0 else PackedStringArray()


## Who pays for the vehicle of a job (D-168).
func _firm(job: String) -> String:
	if job in _wear.data["van"]["outside"]:
		return Business.OUTSIDE
	var shop := _vmoney.payer_for(_job_def(job))
	return shop if shop.begins_with("bld_") else "ditta_" + job


## The player's job if it comes with a vehicle, "" otherwise.
func _my_van() -> String:
	var job := str(work_state.get("job", ""))
	return job.trim_prefix("vac:") if job.begins_with("vac:") and _wear.data["van"]["km"].has(job.trim_prefix("vac:")) else ""


## The firms' vehicles wear out and the firms repair them. `vans` {person:
## job}. Returns the cents spent.
func _vans_week(vans: Dictionary, weeks: float) -> int:
	var v: Dictionary = _wear.data["van"]
	var c: Dictionary = _wear.data["car"]
	var all: Dictionary = _estate()["vans"]
	var repair: Dictionary = c["repair"]
	var spent := 0
	if _my_van() != "":
		vans = vans.merged({PLAYER_ID: _my_van()})
	for id: String in all.keys():
		if not vans.has(id):
			all.erase(id)
	for id: String in vans:
		var job: String = vans[id]
		var firm := _firm(job)
		var free := _has_hands("mechanic", float(repair["hours"]))
		var cost := _repair_cost(repair) if free else _wear.repair(repair, _vmoney.wage(_job_def("mechanic")), _cpi(), true)
		if firm.begins_with("ditta_"):
			var miss := cost * int(v["reserve"]) - Purse.balance(economy, firm)
			if id != PLAYER_ID and miss > 0:
				var fees := int(float(_estate()["income"].get(id, {}).get("compensi", 0)) * weeks * float(v["share"]))
				economy = _purse.pay(economy, people_by_id[id]["household"], firm, mini(miss, fees), "spese del furgone", clock.day(), 0)["state"]
			elif id == PLAYER_ID and -miss > int(v["keep"]):
				economy = _purse.pay(economy, firm, Purse.PLAYER, -miss - int(v["keep"]), "utili della ditta", clock.day(), 0)["state"]
		var far := (float(v["km"][job]) + float(c["town_km"])) * weeks
		var now := minf(1.0, float(all.get(id, float(absi(hash([int(population.get("seed", 0)), id, "furgone"])) % 90) / 100.0)) + _wear.driven(far, far * float(c["town_hours"]) / float(c["town_km"])))
		if now >= 1.0 and _pay_repair(firm, repair, cost, _repair_account("mechanic") if free else Business.OUTSIDE, "riparazione del furgone"):
			now = 0.0
			spent += cost
			_use_hands("mechanic", float(repair["hours"]), free)
		all[id] = snappedf(now, 0.0001)
	return spent


func _car_shop() -> void:
	_message_cell = player_cell()
	if not _someone_here("car_dealer"):
		_hud.show_message("Autosalone", "Il venditore non c'è.")
		return
	if _estate()["cars"].has(PLAYER_ID):
		_ask("car_shop", "Autosalone", "Vuoi dare indietro la tua auto?", [{"id": "sell", "label": "Vendi: %s" % Purse.money(_car_worth(PLAYER_ID))}])
		return
	var options: Array = [{"id": "new", "label": "Auto nuova: %s" % Purse.money(_car_price("new"))}]
	if int(estate["lot"]) > 0:
		options.append({"id": "used", "label": "Auto usata: %s" % Purse.money(_car_price("used"))})
	_ask("car_shop", "Autosalone", "L'auto si usa dal telefono.", options)


func _car_menu(van := false) -> void:
	var wear := float(_estate()["vans" if van else "cars"].get(PLAYER_ID, 0.0))
	if van:
		if wear >= 1.0:
			_message_cell = player_cell()
			_hud.show_message("Furgone della ditta", "Non parte più. La ditta lo fa riparare appena ha i soldi.")
			return
		var stops: Array = []
		for stop: String in _trade.data["taxi"]["stops"]:
			stops.append({"id": "van:" + stop, "label": _trade.data["taxi"]["stops"][stop]})
		_ask("car", "Furgone della ditta", "Usura: %d%%. Le riparazioni le paga la ditta. Dove vai?" % int(wear * 100.0), stops)
		return
	if wear >= 1.0:
		_ask("car", "La tua auto", "Non parte più.", [{"id": "repair", "label": "Chiama il meccanico: %s" % Purse.money(_repair_cost(_wear.data["car"]["repair"]))}])
		return
	var options: Array = []
	for stop: String in _trade.data["taxi"]["stops"]:
		options.append({"id": stop, "label": _trade.data["taxi"]["stops"][stop]})
	_ask("car", "La tua auto", "Usura: %d%%. Dove vai?" % int(wear * 100.0), options)


func _estate_choice(mode: String, id: String) -> void:
	var c: Dictionary = _wear.data["car"]
	if mode == "stock":
		var s: Dictionary = estate["stock"][int(id)]
		if _charge(BANK, int(s["value"]), "casa pignorata"):
			estate["stock"].remove_at(int(id))
			owned_units[s["key"]] = true
			_bank_profit += int(s["value"]) - int(int(s["value"]) * float(_wear.data["seizure"]["bank_share"]))
			_bought(s["key"])
	elif mode == "repair" and id == "sleep":
		go_to_bed()
		return
	elif mode == "repair" and id.begins_with("self:"):
		var t: Dictionary = _wear.data["things"][id.substr(5)]
		var chance := _self_repair(t)
		if _charge(_workload.data["parts_to"], int(float(t["parts"]) * _cpi()), "pezzi di ricambio"):
			var ok := absi(hash([int(population.get("seed", 0)), id, clock.total_minutes])) % 100 < chance
			_train("repair", "practice", 2.0, 1.0 if ok else 0.6)
			if ok:
				estate["wear"][PLAYER_ID][id.substr(5)] = 0.0
			_hud.show_message(t["label"], "Ce l'hai fatta: funziona." if ok else "Niente da fare: i pezzi sono sprecati, ma hai imparato qualcosa.")
	elif mode == "repair":
		var t: Dictionary = _wear.data["things"][id]
		var due := _repair_cost(t)
		if _charge(_repair_account(t["job"]), due, "riparazione"):
			if not _repair_account(t["job"]).begins_with("bld_"):
				_repair_paid(_repair_account(t["job"]), t, due)
			estate["wear"][PLAYER_ID][id] = 0.0
			_hud.show_message(t["label"], "Riparazione fatta: funziona come nuovo.")
	elif mode == "car_shop" and id == "sell":
		var worth := _car_worth(PLAYER_ID)
		var r := _purse.pay(economy, "bld_autosalone", Purse.PLAYER, worth, "acquisto auto usata", clock.day(), clock.minute_of_day())
		if not r["ok"]:
			_hud.show_message("Autosalone", "In cassa non ci sono abbastanza soldi per prenderla.")
			return
		economy = r["state"]
		estate["cars"].erase(PLAYER_ID)
		estate["lot"] = int(estate["lot"]) + 1
		_hud.show_message("Autosalone", "Auto venduta: %s." % Purse.money(worth))
	elif mode == "car_shop":
		var price := _car_price(id)
		if _charge("bld_autosalone", price, "acquisto auto"):
			estate["cars"][PLAYER_ID] = float(c["used_wear"]) if id == "used" else 0.0
			estate["sold"] = float(estate["sold"]) + 1.0
			if id == "used":
				estate["lot"] = int(estate["lot"]) - 1
			else:
				economy = _purse.pay(economy, "bld_autosalone", Business.OUTSIDE, int(price * float(c["supplier"])), "auto dalla fabbrica", clock.day(), 0)["state"]
			_hud.show_message("Autosalone", "L'auto è tua. La trovi nel telefono.")
	elif mode == "car" and id == "repair":
		if _charge(_repair_account("mechanic"), _repair_cost(c["repair"]), "riparazione dell'auto"):
			estate["cars"][PLAYER_ID] = 0.0
			_hud.show_message("Officina", "Il meccanico l'ha rimessa a nuovo.")
	elif mode == "car":
		var van := id.begins_with("van:")
		id = id.trim_prefix("van:")
		var mine: Dictionary = _estate()["vans" if van else "cars"]
		var town: ZoneData = data.zones.get("ext_borghetto")
		var from := _ride_from(town)
		var to := _stop_cell(id, from)
		var tiles := Vector2(to - from).length()
		var minutes := 2.0 + tiles * float(c["trip_minutes"])
		var times := float(c["trips"]) * Calendar.weeks()
		visit = {}
		_ride_to(id)
		clock.total_minutes += minutes
		mine[PLAYER_ID] = minf(1.0, float(mine.get(PLAYER_ID, 0.0)) + _wear.driven(tiles * float(c["trip_km"]) * times, minutes / 60.0 * times))
		_message_cell = player_cell()
		_hud.show_message("Furgone della ditta" if van else "La tua auto", "Arrivi a destinazione: %s.%s" % [_trade.data["taxi"]["stops"][id], " Il motore si spegne e non riparte: serve il meccanico." if float(mine[PLAYER_ID]) >= 1.0 else ""])
	save_world()


# --- who works for whom (D-159) ---------------------------------------------------------

var _absent := {}  # workers ill, hurt or held in that stretch
var _hands := {}  # job -> {workers, gave, used, repairs} in the stretch being settled
var _home_service := 0.0  # what each home pays a week for that work, for home_desk.gd


## Counts who can work in this stretch, before the repairs take their hours.
func _count_hands(weeks: float) -> void:
	_hands = {}
	if _workload.data.is_empty():
		return
	var seed := int(population.get("seed", 0))
	var away := {}
	for job: String in _workload.data["needs"]:
		_hands[job] = {"workers": 0, "gave": 0.0, "used": 0.0, "repairs": 0.0, "fixed": 0}
	for p: Dictionary in living():
		var job := str(p.get("job", ""))
		if not _hands.has(job):
			continue
		_hands[job]["workers"] += 1
		_absent.erase(p["id"])
		if _quirks.quirk(p, clock.day() - 1, seed) == "sick" or fight["out"].has(p["id"]) or Custody.is_held(custody, p["id"], clock.day(), clock.minute_of_day()):
			away[job] = int(away.get(job, 0)) + 1
			_absent[p["id"]] = true
	var mine := str(work_state.get("job", "")).trim_prefix("vac:")
	if str(work_state.get("job", "")).begins_with("vac:") and _hands.has(mine):
		_hands[mine]["workers"] += 1
	for job: String in _hands:
		_hands[job]["gave"] = _workload.given(int(_hands[job]["workers"]), int(away.get(job, 0)), weeks)


func _has_hands(job: String, hours: float) -> bool:
	return not _hands.has(job) or float(_hands[job]["used"]) + hours <= float(_hands[job]["gave"])


func _use_hands(job: String, hours: float, here: bool) -> void:
	if _hands.has(job):
		_hands[job]["repairs"] += hours
		_hands[job]["fixed"] += 1
		_hands[job]["used"] += hours if here else 0.0


## What the drivers of workload.json are worth in town now, for a week.
func _work_count(weeks: float) -> Dictionary:
	var e := _estate()
	var c := {"one": 1, "people": 0, "adults": 0, "preschool": 0, "pupils": 0, "elders": 0, "frail": 0,
		"tourists": tourists_week / weeks, "cars": (e["cars"] as Dictionary).size() + (e["vans"] as Dictionary).size(), "patients": e["patients"], "operations": e["operations"], "births": e["born"],
		"crimes": crimes.filter(func(x: Dictionary) -> bool: return int(x["day"]) >= clock.day() - 1).size() / weeks,
		"events": 0.3, "repairs": 0.0, "outside": _workload.data["outside_people"]}
	var homes := {}
	var places := {}
	for p: Dictionary in living():
		if p.get("tourist", false):
			continue
		var age := int(p["age"])
		homes[p["household"]] = true
		var place := str(_workplaces.get(p.get("job", ""), ""))
		if place.begins_with("bld_"):
			places[place] = true
		c["people"] += 1
		for g: Array in [["preschool", 3, 5], ["pupils", 6, 17], ["adults", 18, 999], ["elders", 65, 999], ["frail", 80, 999]]:
			c[g[0]] += 1 if age >= int(g[1]) and age <= int(g[2]) else 0
	c["households"] = homes.size()
	var kids := _school.pupils(living())
	var posts := _school.posts(kids)
	for l: String in kids:
		c[l] = kids[l]
		c[l + "_classes"] = maxi(posts[l], 1 if kids[l] > 0 else 0)
	c["workplaces"] = places.size()
	for job: String in _hands:
		c["repairs"] += int(_hands[job]["fixed"]) / weeks
	return c


## Settles the work of the stretch: queues, prices, what comes from outside.
func _workload_week() -> void:
	_home_service = 0.0
	if _hands.is_empty():
		return
	var weeks := maxf(_span_passed / 7.0, 0.01)
	var count := _work_count(weeks)
	var trade: Dictionary = _estate()["trade"]
	var shops: Dictionary = _vmoney.data["shops"]
	var families := 0
	var billed := 0
	var abroad := 0
	var due: Array = []
	var got := 0
	var town := 0
	for job: String in _hands:
		var hand: Dictionary = _hands[job]
		var base := _workload.asked(job, count)
		var hours := base * weeks + float(hand["repairs"])
		var old: Dictionary = trade.get(job, {})
		var r := _workload.step(float(old.get("queue", 0.0)), hours, float(hand["gave"]), weeks)
		trade[job] = {"load": snappedf(r["load"], 0.01), "queue": snappedf(r["queue"], 0.1), "price": snappedf(r["price"], 0.01), "served": snappedf(r["served"], 0.01),
			"asked": snappedf(base, 0.1), "ref": float(old.get("ref", snappedf(base, 0.1)))}
		var def := _job_def(job)
		if not def.is_empty() and _vmoney.payer_for(def) == _workload.data["billed"]:
			var who := _worker_account(job)
			var far := _workload.asked(job, {"outside": count["outside"]})
			var hour := float(r["price"]) * float(_workload.data["rates"].get(job, 1.0)) * _rate(job) * float(r["served"]) * weeks
			var near := _workload.bill(base - far, _vmoney.wage(def), hour)
			var away := _workload.bill(far, _vmoney.wage(def), hour)
			billed += near
			abroad += away
			if who != Business.OUTSIDE:
				due.append([who, near + away, job])
		if float(r["over"]) <= 0.0 or def.is_empty() or shops.has(_vmoney.payer_for(def)):
			continue
		var cost := _workload.outside_cost(float(r["over"]) * _workload.asked(job, count, true) * weeks / maxf(hours, 0.01), _vmoney.wage(def))
		if _school.level_of(job) != "":
			continue  # substitutes follow school.json (D-164)
		if job in _workload.data["public"]:
			town += cost
		else:
			families += cost
	if abroad > 0:
		got = abroad
		economy = _purse.pay(economy, Business.OUTSIDE, _workload.data["billed"], abroad, "lavori per le frazioni", clock.day(), 0)["state"]
	if town > 0:
		economy = _purse.pay(economy, "comune", Business.OUTSIDE, town, "supplenti da fuori", clock.day(), 0)["state"]
	var homes := _live_households()
	_home_service = float(families + billed) / maxi(homes.size(), 1) / weeks
	for h: String in homes:
		var had := Purse.balance(economy, _workload.data["billed"])
		for x: Array in [[Business.OUTSIDE, families, "lavori fatti da fuori"], [_workload.data["billed"], billed, "assistenza, lavori e lezioni"]]:
			var part := int(x[1]) / homes.size()
			if part > 0:
				economy = _purse.pay(economy, h, x[0], part, x[2], clock.day(), 0)["state"]
		got += Purse.balance(economy, _workload.data["billed"]) - had
	for x: Array in due:  # the till only passes on what came in
		x[1] = int(float(x[1]) * got / maxi(billed + abroad, 1))
		var r := _purse.pay(economy, _workload.data["billed"], x[0], mini(int(x[1]), Purse.balance(economy, _workload.data["billed"])), "lavoro fatto", clock.day(), 0)
		economy = r["state"]
		if r["ok"]:
			_earn(x[0], int(x[1]), x[2])
	Log.info("World", "lavoro: %s ai servizi del paese; da fuori %s le famiglie, %s il Comune" % [Purse.money(billed), Purse.money(families), Purse.money(town)])


## For every trade: how much its work is wanted against the start, and the
## share its staff managed to do.
func _shop_need() -> Dictionary:
	var sums := {}
	for job: String in _estate()["trade"]:
		var t: Dictionary = estate["trade"][job]
		var def := _job_def(job)
		if def.is_empty():
			continue
		var s: Array = sums.get_or_add(job, [0.0, 0.0, 0.0])
		s[0] += float(t["asked"])
		s[1] += float(t["ref"])
		s[2] += float(t["asked"]) * float(t["served"])
	var out := {}
	for acc: String in sums:
		var s: Array = sums[acc]
		if s[0] > 0.0 and s[1] > 0.0:
			out[acc] = {"weight": clampf(s[0] / s[1], 0.5, 2.0), "served": s[2] / s[0]}
	return out


func _load_text() -> String:
	var busy := PackedStringArray()
	var idle := PackedStringArray()
	var none := PackedStringArray()
	for job: String in estate["trade"]:
		var t: Dictionary = estate["trade"][job]
		var name := str(_job_def(job).get("name", job))
		var pct := float(t["load"])
		if pct < 0.0:
			none.append(name)
		elif pct > float(_workload.data["busy"]):
			busy.append("%s %d%%" % [name, int(pct * 100.0)])
		elif pct < float(_workload.data["idle"]):
			idle.append("%s %d%%" % [name, int(pct * 100.0)])
	var out := PackedStringArray()
	for x: Array in [["Troppo lavoro", busy], ["Poco lavoro", idle], ["Non lo fa nessuno, si chiama da fuori", none]]:
		if not (x[1] as PackedStringArray).is_empty():
			out.append("%s: %s." % [x[0], ", ".join(x[1])])
	return "Tutti hanno il lavoro giusto." if out.is_empty() else "\n".join(out)


# --- chains of the economy (D-165) ------------------------------------------------------

var _gain := {}  # {person: cents} earned for work done since the last settlement
var _till := {}  # {job: [sales, costs]} outside the families' shopping


func _chains() -> RefCounted:
	return _vmoney.chains


func _worker(job: String) -> Dictionary:
	for p: Dictionary in living():
		if p.get("job", "") == job:
			return p
	return {}


func _rate(job: String) -> float:
	var p := _me() if str(work_state.get("job", "")) == "vac:" + job else _worker(job)
	return 1.0 if p.is_empty() else _chains().rate(_craft(p), float(p.get("fame", 50.0)))


func _book(job: String, sales: int, costs: int) -> void:
	var t: Array = _till.get_or_add(job, [0, 0])
	t[0] += sales
	t[1] += costs


## Takings of a till shared by several trades, by the weight of each.
func _book_till(account: String, sales: int, costs: int) -> void:
	var w := {}
	var sum := 0.0
	for job: String in _chains().data["sellers"]:
		if _chains().data["sellers"][job]["at"] == account and not _worker(job).is_empty():
			w[job] = maxf(float(_chains().data["sellers"][job]["weight"]), 0.5)
			sum += w[job]
	for job: String in w:
		_book(job, int(sales * w[job] / sum), int(costs * w[job] / sum))


## What makes customers choose, for the settlement (see chains.gd).
func _chain_ctx() -> Dictionary:
	var seed := int(population.get("seed", 0))
	var e := _estate()
	var ctx := {"home": _home_first(), "held": {}, "appeal": {}, "thrift": {}, "near": {}, "taste": {}, "ref": e["ref"], "boost": {}, "supply": {}, "carriers": [], "carrier_jobs": _trade.data.get("carriers", []), "margin": {}}
	if not _firms.bought.is_empty():  # P1: bought from firms of phase 2, out of the same spending
		ctx["already"] = _firms.bought
	var wish := {}
	for p: Dictionary in living():
		if p.get("tourist", false):
			continue
		var job := str(p.get("job", ""))
		if int(p["age"]) >= 18:
			wish.get_or_add(p["household"], []).append(50 - int(p.get("traits", {}).get("prudence", 50)))
		if job == "":
			continue
		ctx["held"][job] = true
		ctx["appeal"][job] = _chains().rate(_craft(p), float(p.get("fame", 50.0)))
		ctx["thrift"][job] = _chains().thrift(p)
		if job in ctx["carrier_jobs"]:
			ctx["carriers"].append(str(p["household"]))
	var mine := str(work_state.get("job", "")).trim_prefix("vac:")
	if str(work_state.get("job", "")).begins_with("vac:"):
		ctx["held"][mine] = true
		ctx["appeal"][mine] = _rate(mine)
		ctx["thrift"][mine] = _chains().thrift(_me())
	_firms.customers_see(ctx)
	for hh: String in wish:
		ctx["taste"][hh] = clampf(wish[hh].reduce(func(a: int, b: int) -> int: return a + b, 0) / (wish[hh] as Array).size() / 50.0, -0.6, 0.6)
	var town: ZoneData = data.zones.get("ext_borghetto")
	var doors := NpcPlacement.home_anchors(town) if town != null else {}
	for h: Dictionary in population["households"]:
		if not wish.has(h["id"]) or not doors.has(h.get("home", "")):
			continue
		var far := {}
		for s: Dictionary in _chains().data["sellers"].values():
			if doors.has(s["at"]):
				far[s["at"]] = 1.0 / (1.0 + Vector2(doors[s["at"]] - doors[h["home"]]).length() / 80.0)
		ctx["near"][h["id"]] = far
	var s: Dictionary = _chains().shock(e["shock"])
	for job: String in _chains().data["sellers"]:
		for k: String in ["boost", "supply"]:
			var all := float(s.get(k, {}).get("all", 1.0)) if k == "supply" or _chains().data["sellers"][job].get("luxury", false) else 1.0
			ctx[k][job] = float(s.get(k, {}).get(job, all))
	for job: String in e["books"]:
		var b: Dictionary = e["books"][job]
		var def := _job_def(job)
		if not def.is_empty():
			ctx["margin"][job] = maxi(0, int(b["sales"]) - int(b["costs"]) - _vmoney.wage(def)) + _vmoney.wage(def) / 10
	return ctx


## Books of every trade and income of every worker, weekly averages. Skill
## grows with the weeks, the good name follows the work.
func _chain_books(rep: Dictionary) -> void:
	var e := _estate()
	var weeks := maxf(_span_passed / 7.0, 0.01)
	var part := 1.0 - pow(0.9, weeks)
	for job: String in rep["books"]:
		_book(job, rep["books"][job][0], rep["books"][job][1])
	for job: String in e["books"]:
		_book(job, 0, 0)
	for job: String in _till.keys():
		var now: Array = _till.get(job, [0, 0])
		var b: Dictionary = e["books"].get(job, {"sales": now[0] / weeks, "costs": now[1] / weeks})
		_till.erase(job)
		e["books"][job] = {"sales": int(lerpf(b["sales"], now[0] / weeks, part)), "costs": int(lerpf(b["costs"], now[1] / weeks, part))}
		if int(e["books"][job]["sales"]) == 0:
			e["books"].erase(job)
	e["ref"] = float(rep["free"]) / maxi(int(rep["heads"]), 1)
	var seed := int(population.get("seed", 0))
	var old: Dictionary = e["income"]
	e["income"] = {}
	for hh: String in rep["freight"]:
		e["earned"][hh] = int(e["earned"].get(hh, 0)) + int(rep["freight"][hh])
	for p: Dictionary in living():
		var job := str(p.get("job", ""))
		if job == "" or p.get("tourist", false):
			continue
		var paid: Array = rep["paid"].get(p["id"], [0, 0])
		var fees := int(_gain.get(p["id"], 0)) + (int(rep["freight"].get(p["household"], 0)) if job in _trade.data.get("carriers", []) else 0)
		var now := {"paga": paid[0] / weeks, "compensi": fees / weeks, "utili": paid[1] / weeks}
		var was: Dictionary = old.get(p["id"], now)
		for k: String in now:
			now[k] = int(lerpf(float(was.get(k, 0)), now[k], part))
		e["income"][p["id"]] = now
		var c: Dictionary = p.get_or_add("craft", {})
		c[job] = float(c.get(job, 0.0)) + weeks
		p["fame"] = snappedf(_chains().fame(float(p.get("fame", 50.0)), _craft(p), float(e["trade"].get(job, {}).get("served", 1.0)), weeks), 0.1)
	_gain = {}


func _income_text(p: Dictionary) -> String:
	var i: Dictionary = _estate()["income"].get(p["id"], {})
	if i.is_empty():
		return ""
	var parts := PackedStringArray()
	for k: String in i:
		if int(i[k]) > 0:
			parts.append("%s %s" % [k, Purse.money(int(i[k]))])
	return "A settimana: %s. Sul lavoro: %s, fama %d." % [", ".join(parts), _chains().level(_craft(p)), int(p.get("fame", 50))]


## One job of `parts` [[job, hours, cents]] paid by `who`: craftsmen of the town
## with the skill and the time, the others from outside.
func _do_work(who: String, parts: Array, min_skill: float, label: String) -> bool:
	var plan: Array = []
	var total := 0
	for x: Array in parts:
		var r := {"job": x[0], "hours": x[1], "parts": x[2]}
		var p := _worker(x[0])
		var here: bool = not p.is_empty() and str(p["household"]) != who and _has_hands(x[0], float(x[1])) and _craft(p) >= min_skill
		var cost := _repair_cost(r) if here else _wear.repair(r, _vmoney.wage(_job_def(x[0])), _cpi(), true)
		plan.append([r, cost, _repair_account(x[0]) if here else Business.OUTSIDE, here])
		total += cost
	var hh: Dictionary = {}
	for h: Dictionary in population["households"]:
		if h["id"] == who:
			hh = h
	var keep := int(float(_vmoney.data["savings"].get(hh.get("kind", ""), 500000)) * _cpi()) if not hh.is_empty() else 0
	if Purse.balance(economy, who) < total + keep:
		return false
	for x: Array in plan:
		if _pay_repair(who, x[0], x[1], x[2], "lavori: " + label):
			_use_hands(x[0]["job"], float(x[0]["hours"]), x[3])
	Log.info("World", "lavori: %s, %s per %s, %d su %d in paese" % [who, label, Purse.money(total), plan.filter(func(x: Array) -> bool: return x[3]).size(), plan.size()])
	return true


## Families that own their home and have savings do it up.
func _works_week() -> void:
	var e := _estate()
	var todo: Array = e.get("works", [])
	e["works"] = []
	var seed := int(population.get("seed", 0))
	var all: Array = _chains().data["works"]
	var live := _live_households()
	for h: Dictionary in _housed(live):
		if not _pays_rent(h) and absi(hash([seed, h["id"], clock.day(), "lavori"])) % 1000 < int(10.0 * float(_chains().data["works_pct"]) * _span_passed / 7.0):
			todo.append({"who": h["id"]})
	for t: Dictionary in todo:
		var w: Dictionary = t if t.has("parts") else all[absi(hash([seed, t["who"], clock.day(), "quali lavori"])) % all.size()]
		if economy["accounts"].has(t["who"]):
			_do_work(t["who"], w["parts"], float(w.get("min_skill", w.get("skill", 0.0))), w["label"])


## What the stalls of an event buy from the other trades.
func _event_supplies(to: String, total: int) -> void:
	var spent := 0
	for job: String in _chains().data["event_buys"]:
		var at := str(_chains().data["sellers"][job]["at"])
		if at != to and not _worker(job).is_empty():
			spent += _order(to, job, int(total * float(_chains().data["event_buys"][job])), "forniture per la festa")
	_book_till(to, total, spent)


## `from` buys work or goods from a trade of the town; outside if nobody does
## it. The trade pays its own goods and VAT. Returns the cents moved (D-166).
func _order(from: String, job: String, cents: int, reason: String) -> int:
	var who := _worker_account(job)
	var to := who
	if who != Business.OUTSIDE:
		to = "parrocchia" if job == "priest" else str(_chains().data["sellers"].get(job, {}).get("at", who))
	var r := _purse.pay(economy, from, to, cents, reason, clock.day(), 0)
	economy = r["state"]
	if not r["ok"]:
		return 0
	if to != Business.OUTSIDE and _chains().data["sellers"].has(job):
		var goods := int(cents * _vmoney.supply(to))
		economy = _purse.pay(economy, to, Business.OUTSIDE, goods, "merci", clock.day(), 0)["state"]
		_vat(to, cents - goods)
		_book(job, cents, goods)
	elif to == who and to != Business.OUTSIDE:
		_earn(to, cents, job)
	return cents


## Splits `total` among the trades in `buys` {job: share}; the rest goes outside.
func _order_all(from: String, total: int, buys: Dictionary, reason: String) -> void:
	var left := total
	for job: String in buys:
		var cents := int(total * float(buys[job]))
		_order(from, job, cents, reason)
		left -= cents
	economy = _purse.pay(economy, from, Business.OUTSIDE, left, reason, clock.day(), 0)["state"]


## People from outside come to a feast (D-166): they pay who runs it and buy at
## the open shops, the nearest first. Returns what the host is told.
func _event_visitors(e: Dictionary, taken: int) -> String:
	var v: Dictionary = _chains().data["visitors"]
	var seed := int(population.get("seed", 0))
	var mine: bool = e["spend_to"] == Purse.PLAYER
	var buys: Dictionary = _projects.kind(e["id"]).get("buys", _chains().data["event_buys"])
	var quality := 0.0
	for job: String in buys:
		quality += (0.7 if _worker(job).is_empty() else _rate(job)) / buys.size()
	var name := 1.0
	if mine and not (town_event["crowd"] as Array).is_empty():
		var sum := 0.0
		for id: String in town_event["crowd"]:
			sum += Reputation.opinion(reputation, id)
		name = clampf(1.0 + sum / (town_event["crowd"] as Array).size() / 100.0, 0.8, 1.2)
	var n: int = _chains().visitors(int(e["visitors"]), Trade.month_of(Calendar.date_of(clock.day())), sky(clock.minute_of_day()) != Weather.CLEAR,
		quality, name, float(town_event.get("fresh", 1.0)), absi(hash([seed, clock.day(), "visitatori"])) % 100 / 99.0)
	if e.has("ticket"):
		var r := _purse.pay(economy, Business.OUTSIDE, str(e["spend_to"]), n * int(e["ticket"]), "incasso: " + e["id"], clock.day(), 0)
		economy = r["state"]
		taken += n * int(e["ticket"]) if r["ok"] else 0
	var town: ZoneData = data.zones.get("ext_borghetto")
	var doors := NpcPlacement.home_anchors(town) if town != null else {}
	var w := {}
	var all := 0.0
	for job: String in _chains().data["sellers"]:
		var s: Dictionary = _chains().data["sellers"][job]
		if s.get("luxury", false) and s["at"] != e["spend_to"] and not _worker(job).is_empty() and doors.has(s["at"]) and doors.has(_town.data["anchor"]):
			w[job] = float(s["weight"]) / (1.0 + Vector2(doors[s["at"]] - doors[_town.data["anchor"]]).length() / float(v["reach"]))
			all += w[job]
	for job: String in w:
		_order(Business.OUTSIDE, job, int(n * int(v["near"]) * w[job] / all), "visitatori della festa")
	Log.info("World", "evento %s: %d da fuori, incasso %s" % [e["id"], n, Purse.money(taken)])
	if not mine:
		return ""
	var text := "Visitatori da fuori: %d. Incasso: %s, spesi %s." % [n, Purse.money(taken), Purse.money(int(_projects.kind(e["id"])["cost"]))]
	_diary_note("%s. %s" % [e["title"], text])
	return " " + text


## Is this relation with the player an official bond (engaged, living
## together, married)?
func _official(rel: Dictionary) -> bool:
	return ((_courtship.data.get("official", {}) as Dictionary).get("stages", []) as Array).has(Courtship.stage(rel))


## Villagers kept out of new couples by their bond with the player: the same
## rule as the dream of love (_goal_ctx), and a separated spouse is still
## married (chapter 3).
func _bound_to_player() -> Dictionary:
	var out := {}
	for id: String in relations:
		var s := Courtship.stage(relations[id])
		if Dreams.ROMANCE.has(s) or s == "separated":
			out[id] = true
	return out


## Who the player has an official bond with, still in town ("" if nobody):
## the dead and those who moved away bind no more. One at a time; a save
## from before the rule may hold more, and the first found counts.
func _official_partner() -> String:
	var ids := relations.keys()
	ids.sort()
	for id: String in ids:
		var p: Dictionary = people_by_id.get(id, {})
		if not _official(relations[id]) or p.is_empty():
			continue
		if Lifecycle.is_alive(p) and not p.get("moved_away", false):
			return id
		if Courtship.stage(relations[id]) == "separated" and p.get("moved_away", false):
			return id  # chapter 3: married until the divorce, wherever they live
	return ""


## The highest step ever reached with the player (P4 A): 1 dating .. 4
## married. Saves from before keep no peak: the stage they hold counts.
func _peak(rel: Dictionary) -> int:
	var lost := {"widowed": "married", "lost_fiance": "couple", "lost_partner": "living"}
	var now := str(lost.get(Courtship.stage(rel), Courtship.stage(rel)))
	return maxi(int(rel.get("peak", 0)), int(Dreams.ROMANCE.get(now, 0)))


## The stage as the card shows it, the stages a death leaves in the player's words.
func _bond_label(rel: Dictionary, p: Dictionary) -> String:
	if _is_promised(rel):
		return str(_courtship.data["wedding"]["promised"])
	return _courtship.stage_label(rel, str(player.get("gender", "M")) == "F", str(p.get("gender", "")) == "F")


## M1 A: the pair is promised (the yes to the proposal), not yet married.
func _is_promised(rel: Dictionary) -> bool:
	return rel.has("promised") and ["couple", "living"].has(Courtship.stage(rel))


func _unpromise(rel: Dictionary) -> void:
	for k: String in ["promised", "banns", "wedding"]:
		rel.erase(k)


func _wedding_text(key: String, p: Dictionary, extra := {}) -> String:
	var vars := {"name": NpcCard.title_of(p, knows(p["id"], "name"))}
	vars.merge(extra)
	return str(_courtship.data["wedding"][key]).format(vars)


## Who the player is promised to, still in town ("" if nobody).
func _promised_to() -> String:
	for id: String in relations:
		var p: Dictionary = people_by_id.get(id, {})
		if _is_promised(relations[id]) and not p.is_empty() and Lifecycle.is_alive(p) and not p.get("moved_away", false):
			return id
	return ""


## Days of the calendar since the banns were asked (-1: none).
func _banns_age(rel: Dictionary) -> int:
	return Calendar.date_of(clock.day()) - Calendar.date_of(int(rel["banns"])) if rel.has("banns") else -1


func _banns_lapsed(rel: Dictionary) -> bool:
	var d: Dictionary = _courtship.data["wedding"]
	return _banns_age(rel) > int(d["posted_days"]) + int(d["valid_days"])


## What the town hall offers for the player's wedding (C1: civil only).
func _wedding_options() -> Array:
	var id := _promised_to()
	if id == "" or not _courtship.data.has("wedding"):
		return []
	var rel: Dictionary = relations[id]
	var p: Dictionary = people_by_id[id]
	if not rel.has("banns") or _banns_lapsed(rel):
		return [{"id": "banns", "label": _wedding_text("banns", p, {"cents": Purse.money(int(_courtship.data["wedding"]["stamp_cents"]))})}]
	if not rel.get("wedding", false):
		return [{"id": "wed", "label": _wedding_text("fix", p)}]
	return []


## The banns, or the wedding fixed: the line for the diary ("" if nothing).
func _wedding_step(step: String) -> String:
	var id := _promised_to()
	if id == "":
		return ""
	var rel: Dictionary = relations[id]
	if step == "banns":
		if not _charge(Business.OUTSIDE, int(_courtship.data["wedding"]["stamp_cents"]), "pubblicazioni di matrimonio"):
			return ""
		rel["banns"] = clock.day()
		rel.erase("wedding")
		return _wedding_text("banns_done", people_by_id[id])
	if not rel.has("banns") or _banns_lapsed(rel):
		return ""
	rel["wedding"] = true
	return _wedding_text("fix_done", people_by_id[id])


## At the wake-up: promises that can no longer be kept end, lapsed banns
## end, and a wedding fixed is held once the banns allow it. The lines
## returned are the morning news, which the wake-up writes in the diary:
## they are not noted here too (only once in the diary).
func _wedding_wake() -> String:
	if not _courtship.data.has("wedding"):
		return ""
	var d: Dictionary = _courtship.data["wedding"]
	var out := PackedStringArray()
	for id: String in relations.keys():
		var rel: Dictionary = relations[id]
		if not rel.has("promised"):
			continue
		var p: Dictionary = people_by_id.get(id, {})
		if not _is_promised(rel) or p.is_empty() or not Lifecycle.is_alive(p) or p.get("moved_away", false):
			_unpromise(rel)
			if not p.is_empty():
				_diary_note(_wedding_text("cancelled", p))
			continue
		if rel.has("banns") and _banns_lapsed(rel):
			rel.erase("banns")
			rel.erase("wedding")
			out.append(_wedding_text("lapsed", p))
			continue
		if not rel.get("wedding", false) or _banns_age(rel) < int(d["posted_days"]) + int(d["wait_days"]):
			continue
		_unpromise(rel)
		rel["romance"] = "married"
		rel["peak"] = _peak(rel)
		_family_news([{"kind": "matrimonio", "who": [id, PLAYER_ID], "extra": []}])
		out.append(_wedding_text("married", p))
		Log.info("World", "matrimonio del giocatore con %s" % id)
	return " ".join(out)


## Bonds of the player with `ids`, who died (or moved out of town, `away`),
## end (Complete SP, point 3): the player reads it at the wake-up, and so in
## the diary. No break-up, so no cold weeks and no gossip.
func _end_bonds(ids: Array, away: bool) -> void:
	var e: Dictionary = _courtship.data.get("ended", {})
	if e.is_empty():
		return
	for id: String in ids:
		var rel: Dictionary = relations.get(id, {})
		var was := Courtship.stage(rel)
		var p: Dictionary = people_by_id.get(id, {})
		if p.is_empty() or not ["dating", "couple", "living", "married", "separated"].has(was):
			continue
		if was == "separated":
			if away:
				continue  # chapter 3: a move changes nothing, the divorce comes on its day
			was = "married"  # a death: still married, so a widow(er) who inherits
			rel.erase("sep_date")
			rel.erase("sep_fee")
		rel["peak"] = _peak(rel)
		var name := "%s %s" % [p["first_name"], p["surname"]]
		var f := int(str(p.get("gender", "")) == "F")
		var text := ""
		if away:
			rel["romance"] = "ex"
			text = str(e["away_dating" if was == "dating" else "away"]).format({"name": name})
		elif was == "dating":
			rel["romance"] = ""  # closed; the town's news of the death tells it
		else:
			rel["romance"] = {"married": "widowed", "couple": "lost_fiance", "living": "lost_partner"}[was]
			text = str(e["died_married" if was == "married" else "died"]).format({"name": name, "role": e["roles"][was][f],
				"widowed": e["labels"]["widowed"][int(str(player.get("gender", "M")) == "F")]})
		relations[id] = rel
		if text != "":
			_bond_news.append(text)  # the wake-up writes the week's news in the diary


## Chapter 3: the divorce comes at the first wake-up wait_days calendar days
## after the separation, whatever the days per played day. After the week, so
## that a death that night leaves a widow(er). Returns the morning's line.
func _divorce_wake() -> String:
	var d: Dictionary = _courtship.data.get("divorce", {})
	if d.is_empty():
		return ""
	var out := PackedStringArray()
	var ids := relations.keys()
	ids.sort()
	for id: String in ids:
		var rel: Dictionary = relations[id]
		var p: Dictionary = people_by_id.get(id, {})
		if p.is_empty() or Courtship.stage(rel) != "separated" or Calendar.date_of(clock.day()) - int(rel.get("sep_date", 0)) < int(d["wait_days"]):
			continue
		rel["romance"] = "ex"
		rel.erase("sep_date")
		rel.erase("sep_fee")
		rel["cold_until"] = clock.day() + Calendar.played_days(int((_courtship.data.get("ended", {}) as Dictionary).get("cold_weeks", 0)) * 7)
		relations[id] = rel
		_family_news([{"kind": "divorzio", "who": [id, PLAYER_ID], "extra": []}])
		out.append(str(d["divorced"]).format({"name": "%s %s" % [p["first_name"], p["surname"]]}))
		Log.info("World", "divorzio del giocatore da %s" % id)
	return " ".join(out)


## The separation fee of today: the data's, by the cpi (chapter 3).
func _divorce_fee() -> int:
	var cents := int((_courtship.data.get("divorce", {}) as Dictionary).get("fee_cents", 0))
	return cents if _market.data.is_empty() else int(cents * _market.cpi(market))


## Who gets the fee: the town lawyer's office, else outside.
func _divorce_payee() -> String:
	return _lawyer_account() if _legal.at_work(living()) else Business.OUTSIDE


func _player_spouse() -> Dictionary:
	for id: String in relations:
		if str(relations[id].get("romance", "")) == "married" and people_by_id.has(id) and Lifecycle.is_alive(people_by_id[id]):
			return people_by_id[id]
	return {}


func _wedding_due() -> bool:
	var dear := _player_spouse()
	return not dear.is_empty() and str(_estate().get("feasted", "")) != dear["id"]


## The couple is at its own feast; the guests' gifts go to `account`.
func _wedding_crowd(pair: Array, account: String, names: String) -> void:
	for id: String in pair:
		if not town_event["crowd"].has(id):
			town_event["crowd"].append(id)
	town_event["family"] = account
	town_event["family_name"] = names


## A couple that has lived together long enough marries (D-166).
func _villager_wedding(poor: Dictionary) -> bool:
	if economy.is_empty() or _chains().data.is_empty():
		return false
	var d: Dictionary = _chains().data["wedding"]
	for a: Dictionary in living():
		var b: Dictionary = people_by_id.get(str(a.get("partner", "")), {})
		if b.is_empty() or not Lifecycle.is_alive(b) or str(a["id"]) > str(b["id"]):
			continue
		var k := NpcInteractions.key(a["id"], b["id"])
		var ready: bool = (clock.day() - int(couple_since[k])) * Calendar.weeks() >= float(d["weeks"]) if couple_since.has(k) 			else maxi(int(a["age"]), int(b["age"])) <= int(d["unwed_age"]) and absi(hash([int(population.get("seed", 0)), k, "conviventi"])) % 100 < int(d["unwed_pct"])
		if not ready or a.get("partner", "") != b["id"] or a["household"] != b["household"] \
				or mini(int(a["age"]), int(b["age"])) < 18 or a.get("tourist", false) or b.get("tourist", false) or str(a.get("wed", "")) == b["id"] or a.has("mourning_until") or b.has("mourning_until") \
				or absi(hash([int(population.get("seed", 0)), k, clock.day(), "nozze"])) % 1000 >= int(10.0 * float(d["pct"]) * _span_passed / 7.0):
			continue
		var cost: int = _chains().wedding_cost(Purse.balance(economy, a["household"]), _cpi())
		if cost == 0:
			continue
		a["wed"] = b["id"]
		b["wed"] = a["id"]
		_order_all(a["household"], cost, d["buys"], "matrimonio")
		_start_event("matrimonio", poor)
		_wedding_crowd([a["id"], b["id"]], a["household"], "%s %s e %s %s" % [a["first_name"], a["surname"], b["first_name"], b["surname"]])
		_family_news([{"kind": "matrimonio", "who": [a["id"], b["id"]], "extra": []}])
		Log.info("World", "matrimonio: %s, %s" % [k, Purse.money(cost)])
		return true
	return false


func _shock_week() -> PackedStringArray:
	var e := _estate()
	var was := str(e["shock"].get("id", ""))
	var seed := int(population.get("seed", 0))
	e["shock"] = _chains().next_shock(e["shock"], _span_passed / 7.0, seed, clock.day())
	var s: Dictionary = _chains().shock(e["shock"])
	if s.is_empty() or s["id"] == was:
		return PackedStringArray()
	var text := str(s["text"])
	if s.has("fire"):
		var jobs: Array = _chains().data["sellers"].keys().filter(func(j: String) -> bool: return not _worker(j).is_empty())
		if jobs.is_empty():
			return PackedStringArray()
		var job: String = jobs[absi(hash([seed, clock.day(), "incendio"])) % jobs.size()]
		var at := str(_chains().data["sellers"][job]["at"])
		var lost := int(maxi(Purse.balance(economy, at), 0) * float(s["fire"]))
		var b := data.buildings.get_building(at)
		text = "%s: danni per %s, %s." % [text, Purse.money(lost), str(b.get("name", "Cantina"))]
		for x: Array in [["bricklayer", 0.4], ["carpenter", 0.35], ["electrician", 0.25]]:
			var to := _repair_account(x[0])
			var r := _purse.pay(economy, at, to, int(lost * float(x[1])), "danni dell'incendio", clock.day(), 0)
			economy = r["state"]
			if r["ok"] and to != at:
				_repair_paid(to, {"job": x[0], "parts": int(lost * float(x[1]) / 2.0 / _cpi())}, int(lost * float(x[1])))
	Log.info("World", "economia: " + text)
	return PackedStringArray([text])


## A shop left without staff and money finds a new investor from outside.
func _shops_reopen() -> void:
	var e := _estate()
	var staffed := {}
	for p: Dictionary in living():
		var def := _job_def(str(p.get("job", "")))
		if not def.is_empty():
			staffed[_vmoney.payer_for(def)] = true
	for s: Dictionary in _chains().data["sellers"].values():
		var at := str(s["at"])
		if staffed.has(at):
			e["empty"].erase(at)
			continue
		if staffed.has("seen:" + at):
			continue
		staffed["seen:" + at] = true
		e["empty"][at] = float(e["empty"].get(at, 0.0)) + _span_passed / 7.0
		var miss := int(_vmoney.data["business_capital"]) - Purse.balance(economy, at)
		if float(e["empty"][at]) >= float(_chains().data["reopen_weeks"]) and miss > 0:
			economy = _purse.pay(economy, Business.OUTSIDE, at, miss, "nuovo investitore", clock.day(), 0)["state"]
			e["empty"].erase(at)
			Log.info("World", "economia: un investitore rilancia %s" % at)


# --- VAT, parish, notary, studies (D-161) -----------------------------------------------

func _vat(account: String, gross: int) -> void:
	if _vmoney.data.is_empty() or economy.is_empty():
		return
	var tax := _vmoney.vat(account, gross)
	if tax > 0:
		economy = _purse.pay(economy, account, "comune", tax, "IVA", clock.day(), clock.minute_of_day())["state"]


## Now and then a generous household gives the parish something more.
func _parish_week() -> void:
	var weeks := _span_passed / 7.0
	var parts := {}
	for p: Dictionary in living():
		var give := int(p.get("traits", {}).get("generosity", 0))
		if int(p["age"]) >= 18 and not p.get("tourist", false) and give >= 60 and absi(hash([int(population.get("seed", 0)), p["id"], clock.day(), "donazione"])) % 1000 < int(80 * weeks):
			parts[str(p["household"])] = int((give - 50) * 100 * _cpi())
	economy = Purse.collect(economy, "parrocchia", parts, "donazioni", clock.day())["state"]


func _notary_fee(from: String, cents: int, reason: String) -> void:
	var to := _worker_account("notary")
	if cents <= 0 or from == to:
		return
	var r := _purse.pay(economy, from, to, cents, reason, clock.day(), 0)
	economy = r["state"]
	if r["ok"] and to != Business.OUTSIDE:
		_earn(to, cents, "notary")


## A lease goes through the notary when it starts and once a year; tenant and
## landlord pay half each.
func _lease_fee(h: Dictionary, unit: String) -> void:
	var l: Dictionary = _housing.data["lease"]
	var fresh := str(h.get("lease", "")) != unit
	if not h.has("lease"):
		h["lease_day"] = Calendar.date_of(clock.day()) - absi(hash(h["id"])) % 365
		fresh = h.has("arrived")
	if not fresh and Calendar.date_of(clock.day()) - int(h["lease_day"]) < 365:
		h["lease"] = unit
		return
	if h.has("lease") or fresh:
		h["lease_day"] = Calendar.date_of(clock.day())
	h["lease"] = unit
	var cents := int(home_rent * float(l["new_weeks" if fresh else "renew_weeks"]) / 2.0)
	_notary_fee(str(h["id"]), cents, "notaio: contratto di affitto")
	_notary_fee(Purse.PLAYER if owned_units.has(unit) else Business.OUTSIDE, cents, "notaio: contratto di affitto")


## Teachers move to the level that needs them; the most experienced one
## takes the principal's post when it is free (D-164).
func _school_moves() -> void:
	var staff := {}
	var head := false
	for p: Dictionary in living():
		head = head or p.get("job", "") == "principal"
		var l := _school.level_of(str(p.get("job", "")))
		if l != "":
			(staff.get_or_add(l, []) as Array).append(p)
	var mine := str(work_state.get("job", "")).trim_prefix("vac:")
	if not head and mine != "principal":
		var best: Dictionary = {}
		var top := float(_school.data["principal_years"])
		var def := _job_def("principal")
		for l: String in staff:
			for p: Dictionary in staff[l]:
				if l != "asilo" and int(p["age"]) >= int(def["age_min"]) and int(p["age"]) <= int(def["age_max"]) and _school.years(p, l) >= top:
					best = p
					top = _school.years(p, l)
		if not best.is_empty():
			(staff[_school.level_of(best["job"])] as Array).erase(best)
			best["job"] = "principal"
			Log.info("World", "scuola: %s diventa preside" % best["id"])
	var posts := _school.posts(_school.pupils(living()))
	for l: String in posts:
		if l == "asilo" or not (staff.get(l, []) as Array).is_empty() or posts[l] == 0 or mine == _school.data["levels"][l]["job"]:
			continue
		for o: String in staff:
			if o != "asilo" and (staff[o] as Array).size() > int(posts[o]):
				var p: Dictionary = (staff[o] as Array).pop_back()
				p["job"] = _school.data["levels"][l]["job"]
				staff[l] = [p]
				Log.info("World", "scuola: %s passa da %s a %s" % [p["id"], o, l])
				break


## Lessons of the stretch: who teaches whom, substitutes, marks, raises.
func _school_week() -> PackedStringArray:
	var news := PackedStringArray()
	var weeks := maxf(_span_passed / 7.0, 0.01)
	var all := living()
	var count := _school.pupils(all)
	var staff := {}
	var here := {}
	for p: Dictionary in all:
		var l := _school.level_of(str(p.get("job", "")))
		if l == "":
			p.erase("raise")
			continue
		(staff.get_or_add(l, []) as Array).append(_school.skill(p, l))
		if not _absent.has(p["id"]):
			(here.get_or_add(l, []) as Array).append(_school.skill(p, l))
	var mine := _school.level_of(str(work_state.get("job", "")).trim_prefix("vac:"))
	if mine != "":
		for d: Dictionary in [staff, here]:
			(d.get_or_add(mine, []) as Array).append(_craft(_me()))
	var payroll := 0
	for p: Dictionary in all:
		var def := _job_def(str(p.get("job", "")))
		payroll += _vmoney.wage(def) if not def.is_empty() and _vmoney.payer_for(def) == "comune" else 0
	var rich := Purse.balance(economy, "comune") >= payroll * int(_school.data["sub_weeks"])
	# An illness lasts a week at most: the rest of the stretch is normal.
	var ill := minf(1.0, 1.0 / weeks)
	var bad := _school.cover(count, here, rich)
	var good := _school.cover(count, staff, rich)
	var cost := 0.0
	var covering := {}
	for l: String in count:
		var wage := _vmoney.wage(_job_def(_school.data["levels"][l]["job"]))
		cost += (int(bad[l]["subs"]) * ill + int(good[l]["subs"]) * (1.0 - ill)) * weeks * wage * float(_workload.data["outside_price"])
		if bad[l]["how"] == "joined":
			covering[bad[l]["by"]] = true
		var was := str(_estate()["school"].get(l, {}).get("how", "own"))
		if bad[l]["how"] in ["joined", "none"] and was != bad[l]["how"]:
			news.append("Scuola: %s %s." % [l, str(_school.data["words"][bad[l]["how"]]) % ([bad[l]["by"]] if bad[l]["how"] == "joined" else [])])
	if cost > 0.0:
		economy = _purse.pay(economy, "comune", Business.OUTSIDE, int(cost), "supplenti a scuola", clock.day(), 0)["state"]
	for p: Dictionary in all:
		var job := _school.level_of(str(p.get("job", "")))
		if job != "":
			var t: Dictionary = p.get_or_add("taught", {})
			t[job] = float(t.get(job, 0.0)) + weeks
			p["raise"] = _school.raise(p, covering.has(job))
			continue
		for l: String in count:
			if _school.is_pupil(p, l):
				p["marks"] = snappedf(_school.learn(float(p.get("marks", 60.0)), float(bad[l]["quality"]) * ill + float(good[l]["quality"]) * (1.0 - ill), weeks), 0.1)
				if int(p["age"]) >= 6:
					_skilled(p)
					_skills.school(p, weeks, float(good[l]["quality"]))
	estate["school"] = bad
	Log.info("World", "scuola: %s, supplenti %s" % [", ".join(count.keys().map(func(l: String) -> String: return "%s %d %s %.2f" % [l, count[l], bad[l]["how"], bad[l]["quality"]])), Purse.money(int(cost))])
	return news


## Young people finish school: who can and wants to goes on studying.
func _study_week() -> void:
	var seed := int(population.get("seed", 0))
	var weeks := _span_passed / 7.0
	var fee := int(float(_study["tuition"]) * _cpi() * weeks)
	for p: Dictionary in living():
		if p.get("tourist", false) or p.get("status", "") != "unemployed" and not p.has("study"):
			continue
		var hh := str(p["household"])
		var keen := int(p.get("traits", {}).get("ambition", 0)) + int(p.get("traits", {}).get("curiosity", 0))
		var marks := float(p.get("marks", 60.0))
		keen += roundi((marks - 60.0) * float(_school.data["mark_keen"]))
		if not p.has("study"):
			if marks < float(_school.data["pass"]) or p.has("degree") or int(p["age"]) > 20 or int(p["age"]) < 18 or p.get("study_no", false) or keen < int(_study["keen"]) or Purse.balance(economy, hh) < int(_study["tuition"]) * int(_study["reserve_weeks"]):
				continue
			var jobs: Array = (_study["years"] as Dictionary).keys().filter(func(j: String) -> bool:
				return (keen >= int(_study["hard_keen"]) or int(_study["years"][j]) < int(_study["hard_from"])) and (j != "priest" or p["gender"] == "M"))
			jobs.sort()
			p["study"] = {"job": jobs[absi(hash([seed, p["id"], "studi"])) % jobs.size()], "weeks": 0.0}
			p["status"] = "student"
		var r := _purse.pay(economy, hh, Business.OUTSIDE, fee, "università", clock.day(), 0)
		economy = r["state"]
		var s: Dictionary = p["study"]
		s["weeks"] = float(s["weeks"]) + (weeks if r["ok"] else 0.0)
		if not r["ok"] or float(s["weeks"]) >= int(_study["years"][s["job"]]) * 52.0:
			p["status"] = "unemployed"
			p["degree" if r["ok"] else "study_no"] = s["job"] if r["ok"] else true
			p.erase("study")
			Log.info("World", "studi: %s %s" % [p["id"], "laurea per " + str(p["degree"]) if r["ok"] else "lascia, mancano i soldi"])



# --- skills (D-169) ---------------------------------------------------------------------

func _skilled(p: Dictionary) -> Dictionary:
	_skills.ensure(p, int(population.get("seed", 0)), people_by_id)
	return p


## The player as a person who learns, by the same rules as the villagers.
func _me() -> Dictionary:
	if not _estate().has("me"):
		var social := {}
		for ab: Dictionary in _gen.social_cat["abilities"]:
			social[ab["id"]] = 45 + absi(hash([int(population.get("seed", 0)), PLAYER_ID, ab["id"]])) % 15 - 7
		estate["me"] = {"id": PLAYER_ID, "age": int(player.get("age", 30)), "social": social, "fame": 50.0}
	estate["me"]["age"] = int(player.get("age", 30))
	return _skilled(estate["me"])


func _my_trade() -> String:
	return str(work_state.get("job", "")).trim_prefix("vac:")


## How good someone is at their job, or at `job`, 0..1.
func _craft(p: Dictionary, job: String = "") -> float:
	var j := str(p.get("job", "")) if job == "" else job
	if p.get("id", "") == PLAYER_ID and j == "":
		j = _my_trade()
	return _skills.able(_skilled(p), j) if _skills.field(j) != "" else float(_chains().data["usual_skill"])


## What people learned in the stretch: work, study, daily life, the yearly
## wish to get better at something. Now and then someone writes a book.
func _skills_week() -> PackedStringArray:
	var news := PackedStringArray()
	var weeks := maxf(_span_passed / 7.0, 0.01)
	var seed := int(population.get("seed", 0))
	var homes := {}
	var b: Dictionary = _skills.data["book"]
	var live := _firms.services_live()  # P2 step 4: lessons and the weekly cap (FASE_2_P2_PASSO4_PIANO.md)
	var wants := {}
	for p: Dictionary in living():
		if not p.get("tourist", false):
			_skilled(p)
			homes.get_or_add(p["household"], []).append(p)
	for hh: String in homes:
		for p: Dictionary in homes[hh]:
			if str(p.get("job", "")) != "":
				_skills.work(p, p["job"], weeks * (0.8 if _absent.has(p["id"]) else 1.0))
			if p.has("study"):
				_skills.degree(p, p["study"]["job"], weeks)
			_skills.live(p, weeks)
			var c := _skills.choice(p, homes[hh], seed, clock.day() / 364)
			if not c.is_empty():
				if live:
					wants[p["id"]] = c
				else:
					_skills.learn(p, c["id"], c["way"], float(_skills.data["improve"]["hours"]) * weeks, 1.0, float(c["by"]))
			_skills.sync(p)
			if int(p["age"]) >= 18 and _skills.writing(p) >= float(b["npc_from"]) and absi(hash([seed, p["id"], clock.day(), "libro"])) % 10000 < int(float(b["npc_pct"]) * 100.0 * weeks / 52.0):
				var r := _skills.publish(_skills.writing(p), float(absi(hash([seed, p["id"], clock.day(), "copie"])) % 100) / 100.0)
				economy = _purse.pay(economy, Business.OUTSIDE, hh, int(int(r["cents"]) * _cpi()), "diritti del libro", clock.day(), 0)["state"]
				news.append("%s %s ha pubblicato un libro: %s, %d copie." % [p["first_name"], p["surname"], r["review"], r["copies"]])
				Log.info("World", "libro: %s, %d copie" % [p["id"], r["copies"]])
	if live:
		_firms.skills_week(wants, Calendar.date_of(clock.day()) - _span_passed, _span_passed, clock.day() / 364, float(_skills.data["improve"]["hours"]))
		for hh: String in homes:
			for p: Dictionary in homes[hh]:
				_skills.sync(p)
	var me := _me()
	_skills.live(me, weeks)
	_skills.sync(me)
	return news


## One session of the player: it stands for the same time every day of the
## stretch a played day is worth. The second of the day is worth half.
func _train(id: String, way: String, hours: float, focus: float = 1.0, by: float = 100.0) -> void:
	var me := _me()
	if int(me.get("day", -1)) != clock.day():
		me["day"] = clock.day()
		me["sessions"] = 0
	_skills.learn(me, id, way, hours * 7.0 * Calendar.weeks(), focus * pow(float(_skills.data["player"]["tired"]), int(me["sessions"])), by)
	_skills.sync(me)
	me["sessions"] = int(me["sessions"]) + 1
	fast_forward(clock.total_minutes + hours * 60.0)
	_message_cell = player_cell()


## The best teacher of `id` among the people who like the player, {} if none.
func _mentor(id: String) -> Dictionary:
	var best := {}
	var top := maxf(float(_skills.data["player"]["teacher"]), _skills.level(_me(), id) + 5.0)
	for p: Dictionary in living():
		if int(p["age"]) >= 18 and not p.get("tourist", false) and int(relations.get(p["id"], {}).get("warmth", 0)) >= int(_skills.data["player"]["friend"]) and _skills.level(_skilled(p), id) >= top:
			top = _skills.level(p, id)
			best = p
	return best


## Fields of the professions that ask for a degree: outside university only
## books are open to the player.
func _closed_field(id: String) -> bool:
	var jobs: Array = (_skills.data["jobs"] as Dictionary).keys().filter(func(j: String) -> bool: return _skills.field(j) == id)
	return jobs.all(func(j: String) -> bool: return _study["years"].has(j) and not j in _estate()["study"].get("done", []))


func _skills_choice(id: String) -> void:
	var me := _me()
	var c: Dictionary = _skills.data["player"]
	var hours := float(c["hours"])
	var options: Array = []
	if id in ["skills", "fields", "arts"]:
		var ids: Array = (_skills.data[id] as Dictionary).keys()
		ids.sort_custom(func(a: String, b: String) -> bool: return _skills.level(me, a) > _skills.level(me, b))
		if id == "skills":
			options = [{"id": "fields", "label": "Mestieri e specializzazioni"}, {"id": "arts", "label": "Musica e pittura"}, {"id": "write", "label": "Scrivi un libro\n%d%%" % int(100.0 * float(me.get("draft", 0.0)) / float(_skills.data["book"]["weeks"]))}]
		for i: String in ids:
			options.append({"id": "s:" + i, "label": "%s: %d" % [_skills.def(i)["name"], roundi(_skills.level(me, i))]})
		_ask("skills", "Competenze", "Si impara leggendo, facendo, lavorando e da chi è più bravo. Ogni seduta dura %d ore; la seconda del giorno rende la metà." % int(hours), options)
		return
	_message_cell = player_cell()
	if id == "write":
		var b: Dictionary = _skills.data["book"]
		if int(me.get("wrote", -1)) == clock.day():
			_hud.show_message("Il tuo libro", "Per oggi hai scritto abbastanza.")
			return
		me["wrote"] = clock.day()
		me["draft"] = float(me.get("draft", 0.0)) + Calendar.weeks()
		_train("literature", "practice", hours)
		_skills.learn(me, "creativity", "practice", hours * 3.0 * Calendar.weeks())
		if float(me["draft"]) < float(b["weeks"]):
			_hud.show_message("Il tuo libro", "Hai scritto per %d ore. Il libro è al %d%%." % [int(hours), int(100.0 * float(me["draft"]) / float(b["weeks"]))])
		else:
			me["draft"] = 0.0
			var r := _skills.publish(_skills.writing(me), float(absi(hash([int(population.get("seed", 0)), clock.day(), "mio libro"])) % 100) / 100.0)
			var cents := int(int(r["cents"]) * _cpi())
			if cents > 0 and not economy.is_empty():
				economy = _purse.pay(economy, Business.OUTSIDE, Purse.PLAYER, cents, "diritti del libro", clock.day(), clock.minute_of_day())["state"]
			_hud.show_message("Il tuo libro è uscito", "La critica: %s. Copie vendute: %d. Incassi %s." % [r["review"], r["copies"], Purse.money(cents)])
		save_world()
		return
	var skill := id.get_slice(":", 1)
	var closed: bool = _skills.data["fields"].has(skill) and _closed_field(skill)
	var mentor := _mentor(skill) if not closed else {}
	var price := {"read": int(c["book"]), "practice": int(c["practice"]), "course": int(c["course"]), "mentor": int(c["lesson"])}
	for w: String in price:
		price[w] = int(int(price[w]) * _cpi() * Calendar.weeks())
	if id.begins_with("s:"):
		for w: String in price:
			if closed and w != "read" or w == "mentor" and mentor.is_empty() or w == "practice" and _skills.data["arts"].has(skill):
				continue
			options.append({"id": "w:%s:%s" % [skill, w], "label": "%s%s\n%s" % [_skills.data["sources"][w]["label"], " da " + str(mentor["first_name"]) if w == "mentor" else "", Purse.money(price[w])]})
		options.append({"id": "skills", "label": "Indietro"})
		_ask("skills", _skills.def(skill)["name"], _skills.describe(me, skill) + "." + (" Senza la laurea puoi solo leggere." if closed else " Per esercitarti usa lo strumento o i colori dalla tasca." if _skills.data["arts"].has(skill) else ""), options)
		return
	var way := id.get_slice(":", 2)
	var to := str(mentor.get("household", Business.OUTSIDE)) if way == "mentor" else Business.OUTSIDE
	if not price.has(way) or not _charge(to, price[way], "imparare"):
		return
	if way == "mentor":
		_earn(to, price[way], "")
	var before := _skills.level(me, skill)
	_train(skill, way, hours, 1.0 if way != "mentor" else 0.7 + _skills.level(mentor, "teaching") / 150.0, _skills.level(mentor, skill) if way == "mentor" else 100.0)
	_hud.show_message(_skills.def(skill)["name"], "%s: da %.1f a %.1f." % ["Lezione finita" if way in ["mentor", "course"] else "Fatto", before, _skills.level(me, skill)]
		+ (" Da solo, così, non vai più avanti: cambia metodo." if _skills.level(me, skill) - before < 0.05 else ""))
	save_world()


func _order_price(id: String) -> int:
	return _shop.order_price(id, int(population.get("seed", 0)), clock.day() / 7, _cpi())


## `from` pays an object of the catalogue to who sells it.
func _pay_order(from: String, id: String, cents: int) -> bool:
	var job := ""
	for g: Dictionary in _shop.catalogue.get("groups", []):
		if g["items"].has(id):
			job = g["job"]
	if job != "":
		return _order(from, job, cents, "ordine") > 0
	var r := _purse.pay(economy, from, Business.OUTSIDE, cents, "ordine", clock.day(), clock.minute_of_day())
	economy = r["state"]
	return r["ok"]


## Objects ordered by phone (D-171): a shop of the town sells them, or outside.
func _orders_choice(id: String) -> void:
	var groups: Array = _shop.catalogue.get("groups", [])
	var options: Array = []
	if id == "orders":
		for i in groups.size():
			options.append({"id": "c:%d" % i, "label": groups[i]["label"], "icon": str((groups[i]["items"] as Dictionary).keys()[0]).trim_prefix("obj_")})
		_ask("orders", "Compra", "Cosa ti serve?", options)
		return
	if id.begins_with("c:"):
		var g: Dictionary = groups[int(id.substr(2))]
		for o: String in g["items"]:
			if int(player.get("age", 18)) >= 18 or not g["items"][o].get("adults_only", false):
				options.append({"id": o, "label": "%s\n%s" % [g["items"][o]["label"], Purse.money(_order_price(o))], "icon": o.trim_prefix("obj_")})
		options.append({"id": "orders", "label": "Indietro"})
		_ask("orders", g["label"], "", options)
		return
	_message_cell = player_cell()
	var cents := _order_price(id)
	if cents <= 0:
		return
	if not economy.is_empty():
		if Purse.balance(economy, Purse.PLAYER) < cents:
			_charge(Business.OUTSIDE, cents, "")  # says how much is missing
			return
		_pay_order(Purse.PLAYER, id, cents)
	goods = Shop.add(goods, id, 1)
	Log.info("World", "ordine: %s" % id)
	_hud.show_message("Consegnato", "%s, %s. È in tasca: puoi usarlo o regalarlo." % [_shop.item(id)["label"], Purse.money(cents)])
	save_world()


## Using an object: free practice of its skill, if it has one.
func _use_object(id: String) -> void:
	var it := _shop.item(id)
	_message_cell = player_cell()
	if not it.has("skill"):
		_hud.show_message(it["label"], "È tuo. Puoi tenerlo o regalarlo.")
		return
	var s: String = it["skill"]
	if _skills.data["arts"].has(s):
		_art.use(id, s)
		return
	var before := _skills.level(_me(), s)
	_train(s, "practice", float(_skills.data["player"]["hours"]))
	_hud.show_message(it["label"], "%s: da %.1f a %.1f." % [_skills.def(s)["name"], before, _skills.level(_me(), s)])
	save_world()


func _dish_cost() -> int:
	return int(500.0 * _cpi() * (1.3 - 0.6 * _skills.level(_me(), "cooking") / 100.0))


## A dish cooked at home: better cooks waste less and burn less.
func _cook() -> void:
	if not _charge("bld_alimentari", _dish_cost(), "ingredienti"):
		return
	var q := _skills.level(_me(), "cooking") + absi(hash([int(population.get("seed", 0)), clock.total_minutes, "piatto"])) % 31 - 15
	_train("cooking", "practice", 1.0, 1.0 if q >= 12.0 else 0.7)
	var dish := "dish_chef" if q >= 70.0 else "dish_good" if q >= 42.0 else "dish_plain"
	if q >= 12.0:
		goods = Shop.add(goods, dish, 1)
	_hud.show_message("Cucina", "Si è bruciato tutto. La prossima andrà meglio." if q < 12.0 else "%s. È in tasca: puoi mangiarlo o regalarlo." % _shop.item(dish)["label"])
	save_world()


func _self_repair(t: Dictionary) -> int:
	return clampi(roundi(10.0 + 0.7 * _skills.level(_me(), "repair") + 0.3 * _skills.level(_me(), _skills.field(t["job"]))), 5, 98)


## What a villager is good at, for who knows them a little.
func _good_at(p: Dictionary) -> String:
	if int(relations.get(p["id"], {}).get("familiarity", 0)) < 20:
		return ""
	var out := PackedStringArray()
	for i: String in _skills.best(_skilled(p)):
		if _skills.level(p, i) >= 50.0:
			out.append("%s (%s)" % [_skills.def(i)["name"], _chains().level(_skills.level(p, i) / 100.0)])
	return ", ".join(out)


## Empathy: what the player senses of someone's character.
func _read_person(p: Dictionary) -> String:
	var sense := _skills.level(_me(), "empathy") + int(relations.get(p["id"], {}).get("familiarity", 0))
	var now := _trouble(p) + ". " if sense >= 40.0 and _trouble(p) != "" else ""
	if sense < 80.0:
		return now
	var t: Array = (_gen.traits_cat["traits"] as Array).duplicate()
	t.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absi(int(p["traits"][a["id"]]) - 50) > absi(int(p["traits"][b["id"]]) - 50))
	var out := PackedStringArray()
	for x: Dictionary in t.slice(0, 2):
		out.append("%s %s" % [str(x["name"]), "alta" if int(p["traits"][x["id"]]) > 50 else "bassa"])
	return now + ", ".join(out) + "."


func _study_choice(id: String) -> void:
	var s: Dictionary = _estate()["study"]
	var fee := int(float(_study["tuition"]) * _cpi() * Calendar.weeks())
	_message_cell = player_cell()
	if id.begins_with("study:"):
		var what := id.substr(6)
		if what == "stop":
			s.erase("job")
			_hud.show_message("Università", "Hai lasciato gli studi.")
		elif what == "go":
			if int(s.get("day", -1)) == clock.day():
				_hud.show_message("Università", "Per oggi hai già studiato.")
				return
			if not _charge(Business.OUTSIDE, fee, "università"):
				return
			s["day"] = clock.day()
			s["weeks"] = float(s.get("weeks", 0.0)) + Calendar.weeks()
			_skills.degree(_me(), s["job"], Calendar.weeks())
			clock.total_minutes += int(_study["hours"]) * 60
			var need := int(_study["years"][s["job"]]) * 52.0
			var name := str(_job_def(s["job"]).get("name", s["job"]))
			if float(s["weeks"]) >= need:
				s.get_or_add("done", []).append(s["job"])
				s.erase("job")
				s["weeks"] = 0.0
				_hud.show_message("Università", "Hai finito gli studi: ora puoi lavorare come %s, quando il posto è libero." % name.to_lower())
			else:
				_hud.show_message("Università", "Hai studiato %d ore. %s: %d%%." % [int(_study["hours"]), name, int(100.0 * float(s["weeks"]) / need)])
		else:
			s["job"] = what
			s["weeks"] = 0.0
			_hud.show_message("Università", "Iscrizione fatta. Studia dal telefono una volta al giorno: contano solo le giornate di studio.")
		save_world()
		return
	var options: Array = []
	if s.has("job"):
		options = [{"id": "study:go", "label": "Studia oggi (%d ore)\n%s" % [int(_study["hours"]), Purse.money(fee)]}, {"id": "study:stop", "label": "Lascia gli studi"}]
		_ask("jobs", "Università", "%s: %d%% del percorso." % [_job_def(s["job"]).get("name", ""), int(100.0 * float(s.get("weeks", 0.0)) / (int(_study["years"][s["job"]]) * 52.0))], options)
		return
	var jobs: Array = (_study["years"] as Dictionary).keys().filter(func(j: String) -> bool: return not j in s.get("done", []) and (j != "priest" or player.get("gender", "") == "M"))
	jobs.sort_custom(func(a: String, b: String) -> bool: return int(_study["years"][a]) > int(_study["years"][b]))
	for j: String in jobs:
		options.append({"id": "study:" + j, "label": "%s\n%d anni di studio" % [_job_def(j).get("name", j), int(_study["years"][j])]})
	_ask("jobs", "Università", "Scegli cosa diventare. Ogni giornata di studio vale %s e costa %s." % [str(Calendar.SPAN_LABELS[Calendar.span]), Purse.money(fee)], options)
