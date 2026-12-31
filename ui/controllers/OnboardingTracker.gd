class_name OnboardingTracker
extends RefCounted
## Optional, replayable 10-step first-run tutorial tracker.
## Teaches through production gameplay actions — never traps the player in modals
## and guarantees rewards cannot be claimed more than once.

const STEPS: Array = [
	{"id": "place_defender", "title": "Hold the line", "prompt": "Try Plasma Repeater on the inside of a bend."},
	{"id": "check_coverage", "title": "Check your range", "prompt": "Finish placement, then tap your defender."},
	{"id": "start_wave", "title": "Grid online", "prompt": "Press Start Wave to intercept the attack."},
	{"id": "observe_combat", "title": "First contact", "prompt": "Watch where your defender starts firing."},
	{"id": "learn_resources", "title": "Hold the exit", "prompt": "Kills pay Credits. Escapes cost Integrity."},
	{"id": "purchase_upgrade", "title": "Increase firepower", "prompt": "Tap a defender, then choose an upgrade."},
	{"id": "spot_cluster", "title": "Packets converging", "prompt": "Watch how close the Fragments travel."},
	{"id": "area_damage", "title": "Break the pack", "prompt": "Try Nova or Flux near a bend for splash."},
	{"id": "boss_encounter", "title": "Gatekeeper", "prompt": "Rapid fire breaks its three shield charges."},
	{"id": "claim_reward", "title": "Perimeter secure", "prompt": "Claim your reward for clearing the breach."},
]

var step_index: int = 0
var active: bool = false
var skipped: bool = false
var completed: bool = false
var reward_claimed: bool = false

func start(replay: bool = false) -> void:
	if completed and not replay:
		return
	step_index = 0
	completed = false
	active = true
	skipped = false

func current_step() -> Dictionary:
	if not active or step_index < 0 or step_index >= STEPS.size():
		return {}
	return STEPS[step_index]

func advance_for_event(event_id: String) -> bool:
	if not active:
		return false
	var cur := current_step()
	if str(cur.get("id", "")) != event_id:
		return false
	step_index += 1
	if step_index >= STEPS.size():
		active = false
		completed = true
	return true

func finish_opening() -> void:
	if active and not completed:
		step_index = STEPS.size() - 1

func skip() -> void:
	active = false
	skipped = true

func can_claim_reward() -> bool:
	return completed and not reward_claimed

func mark_reward_claimed() -> bool:
	if not can_claim_reward():
		return false
	reward_claimed = true
	return true
