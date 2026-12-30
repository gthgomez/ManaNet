extends Node

# Mirror of TOWER_TYPES / BASE_LEVEL_COSTS / PATH_UPGRADE_COSTS from core.py

const TOWER_TYPES: Dictionary = {
	"archer": {
		"cost": 80, "range": 130, "damage": 18, "cooldown": 450,
		"color": Color(0.0, 0.84, 1.0), "name": "Plasma Repeater"
	},
	"mage": {
		"cost": 140, "range": 110, "damage": 58, "cooldown": 1050,
		"color": Color(0.655, 0.545, 1.0), "name": "Flux Crucible"
	},
	"cannon": {
		"cost": 180, "range": 105, "damage": 78, "cooldown": 1350,
		"color": Color(1.0, 0.545, 0.29), "name": "Nova Bombard"
	},
	"sniper": {
		"cost": 150, "range": 230, "damage": 52, "cooldown": 1250,
		"color": Color(0.65, 0.91, 1.0), "name": "Rail Ballista"
	},
	"frost": {
		"cost": 110, "range": 108, "damage": 18, "cooldown": 720,
		"color": Color(0.42, 0.94, 1.0), "name": "Cryo Obelisk"
	},
	"lightning": {
		"cost": 160, "range": 105, "damage": 34, "cooldown": 470,
		"color": Color(0.72, 0.62, 1.0), "name": "Tesla Spire"
	},
	"conduit": {
		"cost": 130, "range": 140, "damage": 16, "cooldown": 820,
		"color": Color(0.22, 0.94, 0.75), "name": "Mana Conduit"
	},
	"prism": {
		"cost": 170, "range": 155, "damage": 28, "cooldown": 580,
		"color": Color(1.0, 0.42, 0.84), "name": "Prism Array"
	},
	"foundry": {
		"cost": 210, "range": 160, "damage": 24, "cooldown": 900,
		"color": Color(1.0, 0.75, 0.33), "name": "Drone Foundry"
	},
	"entropy": {
		"cost": 155, "range": 120, "damage": 22, "cooldown": 1000,
		"color": Color(0.62, 0.48, 1.0), "name": "Entropy Well"
	},
	"chrono": {
		"cost": 145, "range": 135, "damage": 14, "cooldown": 950,
		"color": Color(0.39, 0.71, 1.0), "name": "Chrono Anchor"
	},
	"firewall": {
		"cost": 125, "range": 112, "damage": 30, "cooldown": 780,
		"color": Color(1.0, 0.42, 0.29), "name": "Firewall Gen"
	},
}

const BASE_LEVEL_COSTS: Array = [45, 60, 80, 105]   # level 1->2 .. 4->5
const PATH_UPGRADE_COSTS: Array = [80, 120, 175, 235, 320]

const CORE_TYPES_LIST: Array = ["archer", "mage", "cannon", "sniper", "frost", "lightning"]
const TECH_TYPES_LIST: Array = ["conduit", "prism", "foundry", "entropy", "chrono", "firewall"]
const TOWER_TYPES_LIST: Array = ["archer", "mage", "cannon", "sniper", "frost", "lightning", "conduit", "prism", "foundry", "entropy", "chrono", "firewall"]
