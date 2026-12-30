extends Node

# Mirror of MAPS from core.py
# path entries are Vector2 — Godot-native equivalent of (x, y) tuples.

const MAPS: Array = [
	{
		"id": 0,
		"name": "S-Curve",
		"subtitle": "COMPROMISED SECTOR",
		"desc": "Cover the sharp turns with a Rail Ballista between lanes.",
		"difficulty": 3,
		"path": [
			Vector2(-40, 300), Vector2(250, 300), Vector2(250, 100), Vector2(450, 100),
			Vector2(450, 450), Vector2(650, 450), Vector2(650, 200), Vector2(940, 200),
		],
	},
	{
		"id": 1,
		"name": "Gauntlet",
		"subtitle": "INDUSTRIAL FIREWALL",
		"desc": "The road doubles back. Guard the left bend to hit both lanes.",
		"difficulty": 2,
		"path": [
			Vector2(-40, 480), Vector2(380, 480), Vector2(380, 340), Vector2(200, 340),
			Vector2(200, 160), Vector2(550, 160), Vector2(550, 340), Vector2(720, 340),
			Vector2(720, 480), Vector2(940, 480),
		],
	},
	{
		"id": 2,
		"name": "Spiral",
		"subtitle": "CORPORATE PERIMETER",
		"desc": "Build near the center to cover both loops with one defender.",
		"difficulty": 1,
		"path": [
			Vector2(-40, 300), Vector2(200, 300), Vector2(200, 100), Vector2(750, 100),
			Vector2(750, 500), Vector2(300, 500), Vector2(300, 180), Vector2(600, 180),
			Vector2(600, 390), Vector2(450, 390), Vector2(450, 310), Vector2(940, 310),
		],
	},
	{
		"id": 3,
		"name": "Arcana Plaza",
		"deployment_bonus": 300,
		"subtitle": "NETWORK DIVISION",
		"desc": "Guard the central bend early. Enemies have a short run to the exit.",
		"difficulty": 3,
		"path": [
			Vector2(-40, 312), Vector2(4, 340), Vector2(31, 342), Vector2(178, 296),
			Vector2(192, 284), Vector2(204, 256), Vector2(219, 242), Vector2(250, 233),
			Vector2(284, 233), Vector2(366, 253), Vector2(401, 253), Vector2(583, 208),
			Vector2(615, 208), Vector2(643, 213), Vector2(897, 302), Vector2(921, 304),
			Vector2(940, 291),
		],
	},
	{
		"id": 4,
		"name": "Neon Harbor",
		"subtitle": "WATERFRONT PIERS",
		"desc": "Rain-slick piers form wide turns. Anchor area defenders at the central dock.",
		"difficulty": 2,
		"path": [
			Vector2(-40, 150), Vector2(210, 150), Vector2(210, 440), Vector2(430, 440),
			Vector2(430, 220), Vector2(670, 220), Vector2(670, 460), Vector2(940, 460),
		],
	},
	{
		"id": 5,
		"name": "Crystal Foundry",
		"subtitle": "ARCANA REFINERY",
		"desc": "Conduits loop back past the smelter core. Focus firepower inside the inner ring.",
		"difficulty": 2,
		"path": [
			Vector2(-40, 420), Vector2(260, 420), Vector2(260, 130), Vector2(620, 130),
			Vector2(620, 360), Vector2(420, 360), Vector2(420, 240), Vector2(760, 240),
			Vector2(760, 470), Vector2(940, 470),
		],
	},
	{
		"id": 6,
		"name": "Blackout District",
		"subtitle": "DAMAGED SUBGRID",
		"desc": "Narrow service bends hide incoming threats. Overlap stealth detection early.",
		"difficulty": 3,
		"path": [
			Vector2(-40, 200), Vector2(180, 200), Vector2(180, 490), Vector2(360, 490),
			Vector2(360, 110), Vector2(540, 110), Vector2(540, 490), Vector2(720, 490),
			Vector2(720, 180), Vector2(940, 180),
		],
	},
	{
		"id": 7,
		"name": "Skybridge",
		"deployment_bonus": 150,
		"subtitle": "ELEVATED TRANSIT",
		"desc": "High-altitude bridge spans demand fast interception along the central deck.",
		"difficulty": 3,
		"path": [
			Vector2(-40, 130), Vector2(300, 130), Vector2(450, 280), Vector2(300, 430),
			Vector2(600, 430), Vector2(760, 280), Vector2(940, 280),
		],
	},
]

const WIDTH: int = 900
const HEIGHT: int = 600
const PATH_RADIUS: int = 28
const TOWER_RADIUS: int = 22
const MAX_WAVE: int = 15
const FPS: int = 60
const PATH_KEYS: Array = ["Top", "Middle", "Bottom"]
const TARGET_MODES: Array = ["first", "last", "strong", "weak", "close"]
