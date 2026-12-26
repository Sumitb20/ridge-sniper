extends Node3D
## Orchestrates a mission: builds world, connects HUD, tracks score/combo/timer/stars, pause & win/fail.

const MissionDataScript := preload("res://scripts/core/mission_data.gd")
const WorldBuilderScript := preload("res://scripts/world/world_builder.gd")
const HUDScript := preload("res://scripts/ui/hud.gd")

var world_cfg: Dictionary
var builder: WorldBuilder
var hud: GameHUD

var score: int = 0
var elapsed: float = 0.0
var enemies_alive: int = 0
var enemies_total: int = 0
var civilians_hurt: int = 0
var combo: int = 0
var combo_timer: float = 0.0
var finished: bool = false
var paused: bool = false

func _ready() -> void:
	world_cfg = MissionDataScript.WORLDS[clampi(GameState.current_world_id, 0, MissionDataScript.WORLDS.size() - 1)]

	builder = WorldBuilderScript.new()
	add_child(builder)
	builder.enemy_killed.connect(_on_enemy_killed)
	builder.civilian_hurt.connect(_on_civilian_hurt)
	builder.counts_updated.connect(_on_counts_updated)
	builder.build_world(world_cfg)

	hud = HUDScript.new()
	add_child(hud)
	hud.attach_player(builder.player)
	hud.resume_pressed.connect(func(): _set_paused(false))
	hud.restart_pressed.connect(_restart)
	hud.menu_pressed.connect(_go_menu)

	builder.player.connect("player_died", _on_player_died)

	if not GameState.is_touch_active():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	hud.show_message(String(world_cfg.get("goal", "Eliminate all targets")))
	hud.update_mission_hud(enemies_alive, enemies_total, elapsed, score)

func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	if event.is_action_pressed("pause"):
		_set_paused(not paused)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not finished:
		_set_paused(not paused)

func _process(delta: float) -> void:
	if finished or paused:
		return
	elapsed += delta
	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo = 0
	hud.update_mission_hud(enemies_alive, enemies_total, elapsed, score)

func _set_paused(on: bool) -> void:
	paused = on
	get_tree().paused = on
	hud.show_pause(on)
	if not GameState.is_touch_active():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED

func _on_counts_updated(alive: int, total: int) -> void:
	enemies_alive = alive
	enemies_total = total
	if total > 0 and alive <= 0 and not finished:
		_complete_mission()

func _on_enemy_killed(enemy_type: String, headshot: bool, dist_m: float, score_delta: int) -> void:
	combo = mini(5, combo + 1)
	combo_timer = 5.0
	var gained := score_delta * combo
	score += gained
	var msg := "%s down (+%d)" % [enemy_type, gained]
	if headshot:
		msg = "HEADSHOT! " + msg
	if dist_m >= 80.0:
		msg += "  [%dm]" % int(dist_m)
	hud.show_message(msg)

func _on_civilian_hurt() -> void:
	civilians_hurt += 1
	score = maxi(0, score - 250)
	if builder.player and builder.player.has_method("penalty_civilian_hit"):
		builder.player.penalty_civilian_hit()

func _on_player_died(reason: String) -> void:
	if finished:
		return
	finished = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.record_mission_result(int(world_cfg["id"]), score, 0, false)
	hud.show_end_screen(false, "MISSION FAILED", "%s\nScore: %d  •  Targets left: %d" % [reason, score, enemies_alive])

func _complete_mission() -> void:
	finished = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var stars := 1
	if elapsed <= float(world_cfg.get("par_time", 240.0)):
		stars += 1
	if civilians_hurt == 0:
		stars += 1
	GameState.record_mission_result(int(world_cfg["id"]), score, stars, true)
	var stats := "Stars: %s\nTime: %02d:%02d\nScore: %d\nCivilians hurt: %d" % [
		"★".repeat(stars) + "☆".repeat(3 - stars),
		int(elapsed / 60.0), int(elapsed) % 60, score, civilians_hurt
	]
	hud.show_end_screen(true, "MISSION COMPLETE", stats)

func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _go_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

