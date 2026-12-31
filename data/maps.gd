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
		"mechanic": "harbor_piers",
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
		"mechanic": "foundry_surge",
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
		"mechanic": "blackout_grid",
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
		"mechanic": "skybridge_deck",
		"deployment_bonus": 150,
		"subtitle": "ELEVATED TRANSIT",
		"desc": "High-altitude bridge spans demand fast interception along the central deck.",
		"difficulty": 3,
		"path": [
			Vector2(-40, 130), Vector2(300, 130), Vector2(450, 280), Vector2(300, 430),
			Vector2(600, 430), Vector2(760, 280), Vector2(940, 280),
		],
	},
	{
		"id": 8,
		"name": "The Undergrid",
		"mechanic": "undergrid_tunnel",
		"subtitle": "SUBTERRANEAN CONDUIT",
		"desc": "Subterranean tunnels funnel packs into sharp ambush pockets.",
		"difficulty": 2,
		"path": [
			Vector2(-40, 380), Vector2(220, 380), Vector2(220, 180), Vector2(460, 180),
			Vector2(460, 420), Vector2(690, 420), Vector2(690, 140), Vector2(940, 140),
		],
	},
	{
		"id": 9,
		"name": "Data Cathedral",
		"mechanic": "amp_nodes",
		"subtitle": "SACRED RELAY HALL",
		"desc": "Twin amplification nodes boost defenders anchored inside the nave.",
		"difficulty": 2,
		"path": [
			Vector2(-40, 140), Vector2(240, 140), Vector2(240, 450), Vector2(450, 450),
			Vector2(450, 160), Vector2(680, 160), Vector2(680, 460), Vector2(940, 460),
		],
	},
	{
		"id": 10,
		"name": "Fractured Core",
		"mechanic": "fractured_core",
		"subtitle": "UNSTABLE REACTOR",
		"desc": "Shattered core corridors pay +15% bonus Credits per wave clear.",
		"difficulty": 3,
		"path": [
			Vector2(-40, 480), Vector2(180, 480), Vector2(310, 280), Vector2(180, 120),
			Vector2(560, 120), Vector2(430, 320), Vector2(680, 480), Vector2(940, 280),
		],
	},
	{
		"id": 11,
		"name": "Singularity Gate",
		"mechanic": "singularity_gate",
		"deployment_bonus": 200,
		"subtitle": "APEX BREACH",
		"desc": "Final frontier combining Energy Surges and a central Amplification Node.",
		"difficulty": 3,
		"path": [
			Vector2(-40, 280), Vector2(200, 120), Vector2(450, 120), Vector2(700, 280),
			Vector2(450, 480), Vector2(200, 480), Vector2(450, 300), Vector2(940, 300),
		],
	},
]

const WIDTH: int = 900
const HEIGHT: int = 600
const PATH_RADIUS: int = 28
const TOWER_RADIUS: int = 22
# Inclusive limits for a defender's center, shared with the tactical preview.
const BUILD_MIN := Vector2(25, 25)
const BUILD_MAX := Vector2(WIDTH - 25, HEIGHT - 135)
const LANE_CLEARANCE := PATH_RADIUS + TOWER_RADIUS - 4
const MAX_WAVE: int = 15
const FPS: int = 60
const PATH_KEYS: Array = ["Top", "Middle", "Bottom"]
const TARGET_MODES: Array = ["first", "last", "strong", "weak", "close"]
