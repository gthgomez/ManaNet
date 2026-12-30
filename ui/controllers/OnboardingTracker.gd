class_name OnboardingTracker
extends RefCounted
## Optional, replayable 10-step first-run tutorial tracker.
## Teaches through production gameplay actions — never traps the player in modals
## and guarantees rewards cannot be claimed more than once.

const STEPS: Array = [
	{"id": "place_defender", "title": "Deploy a Defender", "prompt": "Select a defender and place it near a bend."},
	{"id": "check_coverage", "title": "Inspect Coverage", "prompt": "Select your defender to inspect its lane coverage."},
	{"id": "start_wave", "title": "Launch Wave 1", "prompt": "Press Start Wave when your defense is ready."},
	{"id": "observe_combat", "title": "Watch the Grid", "prompt": "Observe incoming threats and targeting priority."},
	{"id": "learn_resources", "title": "Credits & Integrity", "prompt": "Earn Credits from kills and keep Integrity above 0."},
	{"id": "purchase_upgrade", "title": "Upgrade a Defender", "prompt": "Spend Credits to upgrade an active path."},
	{"id": "spot_cluster", "title": "Clustered Threats", "prompt": "Watch for tightly grouped packs approaching bends."},
	{"id": "area_damage", "title": "Add Area Damage", "prompt": "Deploy Nova Bombard or Flux Crucible for crowds."},
	{"id": "boss_encounter", "title": "Boss Incoming", "prompt": "Prepare for the Wave 5 Gatekeeper shield."},
	{"id": "claim_reward", "title": "Tutorial Complete", "prompt": "You are ready to defend the network."},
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
