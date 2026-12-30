extends Node
## Full-autoload integration test for Assignment 45J production systems:
## - PlanModeController (BuildPlan UI lifecycle, zero spend before deploy, atomic deploy)
## - OnboardingOverlay (real event advancement, one-time Shards reward, replay safety)
## - StoryCampaign + Progression.record_story_clear (first-clear reward uniqueness)
## - StoryCampaignScreen scene load & chapter navigation
## - ProtocolModalController (Endless milestone activation, MAX_ACTIVE=2)
## - BreachLab.queue("Practice") + compare_outcomes integration

const Maps := preload("res://data/maps.gd")
const Story := preload("res://simulation/core/StoryCampaign.gd")
const Lab := preload("res://simulation/core/BreachLab.gd")
const PlanCtrl := preload("res://ui/controllers/PlanModeController.gd")
const OnboardCtrl := preload("res://ui/controllers/OnboardingOverlay.gd")
const ProtoCtrl := preload("res://ui/controllers/ProtocolModalController.gd")

var _passed := 0
var _failed := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s" % label)

func _ready() -> void:
	_test_plan_mode_controller()
	_test_onboarding_and_story_persistence()
	_test_story_campaign_screen()
	_test_protocol_modal_controller()
	_test_breach_lab_practice_compare()
	print("SystemsIntegrationTest: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _test_plan_mode_controller() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 42, "mana_network_enabled": true}, 0)
	gs.gold = 600
	var ctrl := PlanCtrl.new(layer, func(): return gs)
	ctrl.enter_mode()
	_check(ctrl.active and ctrl.bar.visible, "J1: PlanMode enters cleanly and shows bar")
	_check(ctrl.stage_ghost("frost", Vector2(180, 220)), "J1: stages frost ghost")
	_check(ctrl.stage_ghost("lightning", Vector2(180, 150)), "J1: stages lightning ghost")
	_check(gs.gold == 600 and gs.towers.is_empty(), "J1: staging ghosts spends 0 Credits and modifies no towers")
	_check(not ctrl.deploy_btn.disabled, "J1: valid plan enables Deploy button")
	ctrl._on_undo()
	_check(ctrl.plan.entries.size() == 1, "J1: Undo removes last staged ghost")
	ctrl._on_redo()
	_check(ctrl.plan.entries.size() == 2, "J1: Redo restores staged ghost")
	ctrl._on_deploy()
	_check(not ctrl.active and gs.towers.size() == 2 and gs.network_links.size() == 1, "J1: Deploy commits ghosts atomically and creates link")
	_check(gs.gold < 600, "J1: Deploy deducts Credits once")
	gs.dispose()
	layer.queue_free()

func _test_onboarding_and_story_persistence() -> void:
	var prog = preload("res://autoloads/Progression.gd").new()
	var tmp := OS.get_temp_dir().path_join("mananet_j_test_%d.json" % Time.get_ticks_usec())
	prog.set_save_path(tmp)
	prog.initialize(tmp)
	var missions := Story.all_missions()
	var m1: Dictionary = missions[0]
	var r1: Dictionary = prog.record_story_clear(str(m1.id), int(m1.shards))
	_check(bool(r1.ok) and bool(r1.first_clear) and int(r1.bonus_shards) == int(m1.shards), "J3: first story clear grants bonus Shards")
	var r2: Dictionary = prog.record_story_clear(str(m1.id), int(m1.shards))
	_check(bool(r2.ok) and not bool(r2.first_clear) and int(r2.bonus_shards) == 0, "J3: replay story clear prevents duplicate reward")
	_check(prog.is_story_mission_completed(str(m1.id)), "J3: mission completion persisted")
	var t1: Dictionary = prog.mark_tutorial_completed(15)
	_check(bool(t1.ok) and int(t1.bonus_shards) == 15, "J2: tutorial completion grants +15 Shards once")
	var t2: Dictionary = prog.mark_tutorial_completed(15)
	_check(bool(t2.ok) and int(t2.bonus_shards) == 0, "J2: duplicate tutorial reward blocked")
	_check(prog.is_tutorial_completed() and prog.is_tutorial_reward_claimed(), "J2: tutorial flags persisted")
	if FileAccess.file_exists(tmp):
		DirAccess.remove_absolute(tmp)
	prog.free()

	var layer := CanvasLayer.new()
	add_child(layer)
	var ob := OnboardCtrl.new(layer)
	ob.tracker.start(true)
	ob._refresh()
	_check(ob.panel.visible and ob.title_lbl.text.contains("1/10"), "J2: OnboardingOverlay shows step 1/10")
	ob.notify("place_defender")
	_check(ob.title_lbl.text.contains("2/10"), "J2: OnboardingOverlay advances to step 2/10 on real event")
	ob.notify("wrong_event")
	_check(ob.title_lbl.text.contains("2/10"), "J2: OnboardingOverlay ignores out-of-order event")
	for step_ev in ["check_coverage", "start_wave", "observe_combat", "learn_resources", "purchase_upgrade", "spot_cluster", "area_damage", "boss_encounter"]:
		ob.notify(step_ev)
	_check(ob.title_lbl.text.contains("10/10") and ob.skip_btn.text == "Claim", "P1-1: OnboardingOverlay reaches step 10/10 with Claim button")
	ob._on_skip()
	_check(ob.tracker.completed and not ob.panel.visible, "P1-1: clicking Claim completes onboarding cleanly")
	layer.queue_free()

func _test_story_campaign_screen() -> void:
	var scene: PackedScene = load("res://scenes/StoryCampaignScreen.tscn")
	_check(scene != null, "J3: StoryCampaignScreen.tscn loads cleanly")
	if scene != null:
		var inst := scene.instantiate()
		add_child(inst)
		_check(inst._tab_btns.size() == 5, "J3: StoryCampaignScreen exposes all 5 chapters")
		inst._select_chapter(4)
		_check(inst._active_chapter == 4, "J3: Chapter 5 selectable")
		inst.queue_free()

func _test_protocol_modal_controller() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "expert", "rng_seed": 42}, 0)
	gs.endless = true
	gs.entry_goal = 60
	gs.wave = 61
	var modal := ProtoCtrl.new(layer)
	modal.protocol_chosen.connect(func(pid: String): gs.add_protocol(pid))
	modal.open(gs, layer)
	_check(modal.is_open(), "J4: ProtocolModal opens for Endless milestone")
	modal._on_pick("ricochet_matrix")
	_check(gs.has_protocol("ricochet_matrix") and not modal.is_open(), "J4: selecting protocol activates it and closes modal")
	modal.open(gs, layer)
	modal._on_pick("network_amp")
	_check(gs.active_protocols.size() == 2, "J4: second protocol fills MAX_ACTIVE=2")
	gs.dispose()
	layer.queue_free()

func _test_breach_lab_practice_compare() -> void:
	var lab := Lab.new()
	var gs := GameState.new(Maps.MAPS[0].path, {"mode": "beginner", "rng_seed": 12, "run_id": "lab-j5"}, 0)
	gs.wave_ready = true
	lab.begin(gs)
	lab.outcome = {"wave": 1, "map": 0, "leaks": [{}, {}], "kills": 6, "credits": 100, "cleared": false}
	_check(lab.queue(lab.boundary, "Practice"), "J5: BreachLab queues Practice from boundary")
	_check((lab.original_outcome.get("leaks", []) as Array).size() == 2, "J5: Practice preserves original_outcome for compare")
	var cmp := Lab.compare_outcomes(lab.original_outcome, {"wave": 1, "map": 0, "leaks": [], "kills": 8, "credits": 140, "cleared": true})
	_check(bool(cmp.improved) and int(cmp.leak_delta) == -2, "J5: BreachLab.compare_outcomes flags improvement accurately")
	var rec := lab.take()
	_check(rec != null and rec.exercise == "Practice", "J5: BreachLab.take returns isolated Practice state")
	if rec != null:
		rec.dispose()
	gs.dispose()
