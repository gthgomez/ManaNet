"""Run the shipped game with browser clicks. No simulation or save APIs."""
import argparse
import base64
import os
import json
import re
import threading
import time
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from playwright.sync_api import sync_playwright

root = Path(__file__).resolve().parents[2]
parser = argparse.ArgumentParser()
parser.add_argument("--url", help="Use an existing web export instead of localhost")
parser.add_argument("--headed", action="store_true")
parser.add_argument("--mobile-purchase", action="store_true",
                    help="Play a fresh 568x320 touch purchase, inspect, fold and pause journey")
parser.add_argument("--touch-menus", action="store_true", help="Swipe through sectors in mobile Chromium")
parser.add_argument("--menus", action="store_true", help="Check pre-game navigation and launch Arcana Plaza")
parser.add_argument("--manual", action="store_true", help="Play yourself in Chromium")
parser.add_argument("--showcase", action="store_true", help="Capture the six-defender Plaza at reference resolution")
parser.add_argument("--reload-before", type=int, help="Save and exit before this wave, reload the browser and resume")
parser.add_argument("--mode", choices=["beginner", "standard", "hard", "expert"], default="beginner")
parser.add_argument("--continue-to", choices=["next", "endless"])
parser.add_argument("--stop-after", type=int, help="Stop after resolving this wave, without claiming victory")
parser.add_argument("--adaptive", action="store_true", help="Respond to visible threats with branch purchases")
parser.add_argument("--comparison", action="store_true", help="Record a genuine defeat without failing other comparisons")
parser.add_argument("--hold", action="store_true", help="Keep the original seven-tower Spiral strategy")
parser.add_argument("--speed", type=int, default=3, choices=[1, 2, 3])
parser.add_argument("--map", choices=["spiral", "gauntlet", "s-curve", "plaza"], default="spiral")
parser.add_argument("--evidence-dir", type=Path, help="Unique directory for screenshots and reports")
parser.add_argument("--undefended", action="store_true", help="Verify defeat and return with no purchases")
parser.add_argument("--pause-probe", action="store_true")
args = parser.parse_args()
if args.hold and args.adaptive:
    parser.error("Choose one strategy")
if args.continue_to == "endless" and not args.stop_after:
    parser.error("Endless requires a finite --stop-after")
if args.stop_after is not None and args.stop_after < 1:
    parser.error("--stop-after must be positive")
if args.showcase:
    args.map = "plaza"
evidence = args.evidence_dir or root / "build" / "evidence"
evidence.mkdir(parents=True, exist_ok=True)

# Normal map coordinates, in purchase order.
# First six purchases form the reference lineup. Later reinforcements
# and upgrades use credits actually earned during the run.
plaza_loadout = ["lightning", "mage", "archer", "sniper", "cannon", "frost"]
spots = {
    "plaza": [(685, 167), (752, 323), (402, 325), (337, 188), (268, 301),
              (635, 274), (492, 300), (154, 215), (469, 160), (568, 275),
              (355, 305), (245, 158), (135, 373), (535, 145), (699, 321),
              (417, 172), (597, 148), (812, 218), (201, 369), (295, 148),
              (840, 359), (93, 239), (585, 337), (380, 121), (496, 355),
              (296, 373)],
    "spiral": [(360, 240), (520, 245), (380, 370), (655, 250), (245, 365),
              (590, 445), (140, 230), (665, 400), (350, 325), (830, 245),
              (455, 240), (655, 155), (125, 385), (526, 440), (420, 440),
              (400, 288), (235, 430)],
    "s-curve": [(330, 220), (375, 270), (525, 315), (575, 245),
                (315, 155), (170, 225), (730, 265),
                (390, 345), (515, 220), (385, 180), (585, 340),
                (320, 330), (180, 160), (720, 340), (530, 390),
                (590, 175), (795, 260), (260, 355), (385, 410),
                (705, 405)],
    "gauntlet": [(290, 260), (450, 255), (610, 405), (270, 410),
                 (480, 385), (130, 290), (640, 260),
                (205, 400), (495, 305), (340, 215), (605, 205),
                (435, 330), (545, 395), (350, 285), (790, 405),
                (145, 225), (130, 400), (630, 145), (700, 285),
                (670, 200)],
}


def hud():
    return page.evaluate("JSON.parse(window.manaHUD || '{}')")


def wait(condition, seconds=20):
    page.wait_for_function("() => { const h=JSON.parse(window.manaHUD||'{}'); return " +
                           condition + " }", timeout=seconds * 1000)
    page.wait_for_timeout(300)


def point(x, y):
    h = hud()
    box = page.locator("#canvas").bounding_box()
    page.mouse.click(box["x"] + x * box["width"] / h["width"],
                     box["y"] + y * box["height"] / h["height"], delay=70)
    page.wait_for_timeout(550)


def click(key):
    c = hud()[key]
    if c["disabled"]:
        raise RuntimeError(f"Disabled button: {key}")
    point(c["x"], c["y"])


def set_speed(multiplier):
    if "cycleSpeed" not in hud():
        click(f"speed{multiplier}")
        return
    for _ in range(3):
        if hud()["cycleSpeed"]["text"] == f"{multiplier}x":
            return
        click("cycleSpeed")
    raise RuntimeError(f"Speed selector did not reach {multiplier}x")


def pick_patch():
    if not args.adaptive or args.map != "plaza":
        click("patch0")
        return
    # Plaza has a short exit lane. Prefer lasting fire rate and range,
    # then extra damage or time to fire, using only the displayed offers.
    priority = ("Adrenaline", "Targeting Matrix", "Bounty Contract", "Power Surge",
                "Prep Time", "Entropy Field", "Prospector", "Windfall", "Expose",
                "+1 Integrity", "Supply Drop", "Frost Vanguard", "Emergency Protocol", "War Chest")
    panel = hud()
    offers = {key: panel["patchTitle" + key[5:]]["text"] for key in panel
              if re.fullmatch(r"patch[0-9]+", key)}
    rank = {name: i for i, name in enumerate(priority)}
    choice = min(offers, key=lambda k: rank.get(offers[k], len(rank)))
    print("Plaza Patch", offers, "picked", choice, flush=True)
    click(choice)


def buy_path(key):
    before = balance()
    click(key)
    if "promote" in hud():
        click("promote")
        wait("!h.promote")
    wait(f"h.credits && Number(h.credits.text.replace(/[^0-9]/g,'')) < {before}", 8)


def board(pos):
    x, y, scale = hud()["board"]
    point(x + pos[0] * scale, y + pos[1] * scale)


def capture(name):
    print(name, json.dumps({k: c["text"] for k, c in hud().items()
                           if k in ("wave", "integrity", "credits", "result", "summary", "preview")}),
          flush=True)
    page.screenshot(path=evidence / f"{name}.png", timeout=60000)
    if server and name in os.getenv("MANANET_REVIEW_FRAMES", "").split(","):
        frame = page.screenshot(type="jpeg", quality=63, timeout=60000)
        data = base64.b64encode(frame).decode("ascii")
        for i in range(0, len(data), 3000):
            print(f"FRAME-{name} " + data[i:i+3000], flush=True)


def balance():
    return int(re.sub(r"\D", "", hud()["credits"]["text"]))


def purchase(index):
    if args.map == "plaza" and index < len(plaza_loadout):
        return plaza_loadout[index]
    if args.adaptive and index == 7:
        return "lightning"
    return "sniper"


def price(kind):
    return int(re.sub(r"\D", "", hud()[kind + "Cost"]["text"]))


def open_detail_and_start(map_key, expected_title, mode="beginner", action=None, capture_name=None):
    """Follow the map-first flow: select map -> verify detail view -> choose difficulty -> Start."""
    act = action or click
    act(map_key)
    wait("h.detail && h.detailStart && !h.credits", 20)
    title = (hud().get("detailTitle") or {}).get("text", "")
    if expected_title.upper() not in title.upper():
        raise RuntimeError(f"Expected detail view for {expected_title}, got {title!r}")
    for m in ("beginner", "standard", "hard", "expert"):
        if f"diff_{m}" not in hud():
            raise RuntimeError(f"Missing difficulty card diff_{m} on {expected_title}")
    if capture_name:
        wait("h.startingCredits && h.detailRules && !h.detailInfo && h.network && h.network.text === 'Links OFF'")
        act("network")
        wait("h.network.text === 'Links ON' && !h.credits")
        act("diff_expert")
        wait("h.detailStart.text === 'Start Expert' && !h.credits")
        act("detailRules")
        wait("h.detailInfo && h.detailInfo.text.includes('Wave 60 boss')")
        act("detailRules")
        wait("!h.detailInfo")
        act("customize")
        wait("h.network && h.network.text === 'Links ON' && h.detailOverlay && !h.diff_beginner")
        act("customize")
        wait("h.diff_beginner && h.network && h.network.text === 'Links ON' && h.detailStart.text === 'Start Expert'")
        act("network")
        wait("h.network.text === 'Links OFF' && h.detailStart.text === 'Start Expert' && !h.credits")
    act(f"diff_{mode}")
    wait(f"h.detailStart.text === {json.dumps('Start ' + mode.capitalize())} && !h.credits", 10)
    if capture_name:
        capture(capture_name)
    act("detailStart")
    wait("h.start && h.credits", 60)


def touch_point(x, y):
    h = hud()
    box = page.locator("#canvas").bounding_box()
    page.touchscreen.tap(box["x"] + x * box["width"] / h["width"],
                         box["y"] + y * box["height"] / h["height"])
    page.wait_for_timeout(650)


def tap(key):
    control = hud()[key]
    if control["disabled"]:
        raise RuntimeError(f"Disabled button: {key}")
    touch_point(control["x"], control["y"])


def tap_plaza_tower():
    x, y, scale = hud()["board"]
    px, py = spots["plaza"][0]
    touch_point(x + px * scale, y + py * scale)


def mobile_purchase():
    """A complete small-screen purchase with real inputs and no state injection."""
    wait("h.play", 90)
    tap("play")
    wait("h.nextMaps && h.map3.x < h.width && h.map3.y > h.map0.y && h.map6.x > h.width")
    tap("nextMaps")
    wait("h.map11.x < h.width && h.map3.x < 0")
    tap("prevMaps")
    wait("h.map3.x > 0 && h.map3.x < h.width")
    capture("plaza-page")
    open_detail_and_start("map3", "Arcana Plaza", action=tap, capture_name="plaza-detail")
    if balance() != 600 or price("archer") != 80:
        raise RuntimeError("Unexpected starting resources or defender cost")
    tap("archer")
    tap_plaza_tower()
    if "confirm" in hud():
        tap("confirm")
    wait("h.preview && h.preview.text.includes('Placed')")
    if balance() != 520:
        raise RuntimeError("Placement was not charged exactly once")
    capture("placed")
    tap("archer")
    tap_plaza_tower()
    wait("h.details")
    tap("details")
    wait("h.tiers0 && h.buy0")
    tap("tiers0")
    wait("h.expanded && h.expanded.text.includes('5 ·')")
    capture("path")
    if "80 Credits" not in hud()["buy0"]["text"]:
        raise RuntimeError("Missing or incorrect path price")
    tap("buy0")
    wait("!h.closeDetails && h.details")
    if balance() != 440:
        raise RuntimeError("Upgrade was not charged exactly once")
    tap("details")
    wait("h.tiers0 && h.tiers0.text.includes('8% to 11%')")
    tap("closeDetails")
    wait("!h.closeDetails && h.closePanel")
    tap("closePanel")
    wait("h.start && !h.details")
    tap("start")
    wait("!h.start && h.fold && h.sim_ms > 0")
    tap("fold")
    wait("!h.archer && h.fold.text === 'Build'")
    capture("battle")
    tap("fold")
    wait("h.archer && h.fold.text === 'Hide tray'")
    tap("pause")
    wait("h.resume")
    frozen = hud()["sim_ms"]
    page.wait_for_timeout(500)
    if frozen != hud()["sim_ms"]:
        raise RuntimeError("Pause advanced the battle")
    tap("resume")
    wait(f"!h.resume && h.sim_ms > {frozen}")
    capture("resumed")
    print("Mobile purchase passed: 600 -> 520 -> 440", flush=True)


def swipe_to_plaza():
    """Exercise a real mobile touch sequence and leave the scroll container."""
    wait("h.play", 90)
    tap("settings")
    wait("h.Controls && h.pause_on_tower_info")
    auto_pause = hud()["pause_on_tower_info"]["text"]
    tap("pause_on_tower_info")
    wait(f"h.pause_on_tower_info.text !== {json.dumps(auto_pause)}")
    tap("Controls")
    wait("h.placement_mode")
    tap("back")
    wait("h.deck")
    tap("deck")
    wait("h.variants")
    tap("variants")
    wait("h.hint.text.includes('placements') && h.hint.text.includes('kills')")
    tap("back")
    wait("h.play")
    tap("play")
    wait("h.map3 && h.map3.x < h.width && h.map6.x > h.width")

    # Playwright's touchscreen.tap has no drag companion. Use Chromium's
    # input domain to send a finger across the center of the card row.
    session = page.context.new_cdp_session(page)
    for i in range(13):
        session.send("Input.dispatchTouchEvent", {
            "type": "touchMove" if i else "touchStart",
            "touchPoints": [{"x": 762 - 38 * i, "y": 207}],
        })
        page.wait_for_timeout(32)
    session.send("Input.dispatchTouchEvent", {"type": "touchEnd", "touchPoints": []})
    session.detach()
    wait("h.map6.x > 0 && h.map11.x < h.width && h.map0.x < 0")
    capture("swipe-second-page")
    tap("prevMaps")
    wait("h.map3.x > 0 && h.map3.x < h.width && h.prevMaps.disabled")
    capture("swipe-plaza")
    open_detail_and_start("map3", "Arcana Plaza", "beginner", action=tap, capture_name="touch-plaza-detail")
    capture("touch-plaza")
    if balance() != 600:
        raise RuntimeError("Touch launch did not open Arcana Plaza")

    # Keep the same run and pause dialog open across a physical rotation.
    tap("pause")
    wait("h.resume")
    page.set_viewport_size({"width": 390, "height": 844})
    wait("h.resume && h.height > h.width && h.width <= 600")
    capture("touch-pause-portrait")
    tap("resume")
    wait("h.start && !h.resume && h.pause.x < h.width - 20")
    tap("pause")
    wait("h.resume")
    page.set_viewport_size({"width": 960, "height": 540})
    wait("h.width > h.height && h.resume")
    tap("resume")
    wait("h.start && !h.resume")
    capture("touch-resumed")

    tap("archer")
    tap_plaza_tower()
    if "confirm" in hud():
        tap("confirm")
    wait("Number(h.credits.text.replace(/[^0-9]/g,'')) < 600")
    tap("archer")
    tap_plaza_tower()
    wait("h.details")
    for width, height in [(568, 320), (900, 600), (1280, 720)]:
        page.set_viewport_size({"width": width, "height": height})
        page.wait_for_timeout(900)
        tap("details")
        wait("h.buy0 && h.tiers0 && h.closeDetails")
        for idx in range(3):
            h = hud()
            buy = h[f"buy{idx}"]
            if not (0 < buy["x"] < h["width"] and 0 < buy["y"] < h["height"]):
                raise RuntimeError(f"Purchase outside {width}x{height}")
            tap(f"tiers{idx}")
            wait("h.expanded && h.expanded.text.includes('5 ·')")
            capture(f"tiers-{width}-{idx}")
        if width == 568:
            before = balance()
            price = int(re.search(r"\d+", hud()["buy0"]["text"])[0])
            tap("buy0")
            wait("!h.closeDetails && h.details")
            if balance() != before - price:
                raise RuntimeError("Incorrect path purchase charge")
            tap("details")
            wait("h.tiers0 && h.tiers0.text.includes('8% to 11%')")
            capture("grid-toxin-568")
        tap("closeDetails")
        wait("!h.closeDetails && h.details")
    tap("closePanel")
    wait("h.start && !h.details")
    tap("start")
    wait("!h.start")
    tap_plaza_tower()
    wait("h.details")
    tap("details")
    wait("h.closeDetails")
    start = hud()["sim_ms"]
    page.wait_for_timeout(650)
    if hud()["sim_ms"] <= start:
        raise RuntimeError("Details froze combat with auto-pause off")
    capture("touch-live-inspection")


def launch_with_evidence(url):
    """Hold the actual pack request to inspect the shell even on fast localhost."""
    pending = []
    page.route("**/index.pck", lambda route: pending.append(route), times=1)
    page.goto(url, wait_until="domcontentloaded")
    try:
        page.wait_for_selector("#launch .track[aria-valuenow]", timeout=30000)
        page.wait_for_function("document.querySelector('.scenery') && !window.manaFirstFrame")
        page.screenshot(path=evidence / "launch.png")
    finally:
        for request in pending:
            request.continue_()
    page.wait_for_function("window.manaFirstFrame && !document.querySelector('#launch')", timeout=90000)


def check_battle_menu():
    click("pause")
    wait("h.resume && h.quit")
    capture("pause")
    paused_at = hud()["sim_ms"]
    click("scan")
    wait("h.filter && h.back")
    click("filter")
    wait("h.filter.text === 'Detection'")
    capture("tactical")
    click("back")
    wait("h.resume && !h.filter")
    if hud()["sim_ms"] != paused_at:
        raise RuntimeError("Time advanced in Tactical View")
    before = hud()["mode"]["text"]
    click("mode")
    wait(f"h.mode.text !== {json.dumps(before)}")
    click("mode")
    wait(f"h.mode.text === {json.dumps(before)}")
    click("quit")
    wait("h.quit.text.includes('?')")
    capture("quit-confirm")
    click("restart")
    wait("h.restart.text.includes('?') && !h.quit.text.includes('?')")
    click("resume")
    wait("h.start && !h.resume")
    click("pause")
    wait("h.resume && !h.restart.text.includes('?') && !h.quit.text.includes('?')")
    page.keyboard.press("Escape")
    wait("h.start && !h.resume")
    # Inspect a real purchased defender. The observer exposes no input API.
    pos = spots["plaza"][0]
    click("lightning")
    board(pos)
    if "confirm" in hud():
        click("confirm")
    wait("Number(h.credits.text.replace(/[^0-9]/g,'')) < 600")
    click("lightning")
    board(pos)
    wait("h.details")
    click("details")
    wait("h.closeDetails && !h.resume")
    capture("upgrade-paths")
    page.mouse.move(360, 260)
    page.mouse.wheel(0, 580)
    page.wait_for_timeout(300)
    click("closeDetails")
    wait("h.details && !h.closeDetails && !h.resume")
    click("closePanel")
    wait("h.start && !h.details")
    print("Battle menu checks passed", flush=True)


def browse_menus():
    """Use only player inputs and the read-only HUD, with a fresh browser profile."""
    wait("h.play", 90)
    capture("home")
    click("city")
    wait("h.recordsTab && h.page === 0")
    capture("districts")
    click("recordsTab")
    wait("h.page === 1")
    click("trialsTab")
    wait("h.page === 2")
    capture("challenges")
    click("back")
    wait("h.archive")
    click("archive")
    wait("h.intel")
    if "0 / 30" not in hud()["intel"]["text"]:
        raise RuntimeError("Discoveries before a first encounter")
    capture("unknown")
    click("back")
    wait("h.play")
    click("settings")
    wait("h.fast_promotion_enabled")
    capture("settings")
    before = hud()["fast_promotion_enabled"]["text"]
    click("fast_promotion_enabled")
    wait(f"h.fast_promotion_enabled.text !== {json.dumps(before)}")
    click("Controls")
    wait("h.placement_mode")
    capture("controls")
    click("Audio & motion")
    wait("h.audio_muted")
    capture("audio")
    click("back")
    wait("h.play")
    click("settings")
    wait(f"h.fast_promotion_enabled && h.fast_promotion_enabled.text !== {json.dumps(before)}")
    click("fast_promotion_enabled")
    wait(f"h.fast_promotion_enabled.text === {json.dumps(before)}")
    page.keyboard.press("Escape")
    wait("h.play")
    click("deck")
    wait("h.variants")
    capture("starters")
    for key, phrase in [("perks", "highest tier owned"), ("mods", "two compatible challenges"),
                        ("links", "2 links per defender"), ("variants", "one per defender")]:
        click(key)
        wait(f"h.hint.text.includes({json.dumps(phrase)})")
        capture(key)
    wait("h.hint.text.includes('placements') && h.hint.text.includes('kills')")
    page.mouse.move(450, 300)
    page.mouse.wheel(0, 620)
    page.wait_for_timeout(600)
    capture("variants-scroll")
    click("back")
    wait("h.play")
    click("play")
    wait("h.nextMaps && h.map3.x < h.width && h.map3.y > h.map0.y && h.map6.x > h.width")
    capture("sectors")
    page.mouse.move(350, 210)
    page.mouse.wheel(0, 110)
    wait("h.map0.x < 0")
    click("prevMaps")
    wait("h.map0.x > 0 && h.prevMaps.disabled")
    for _ in range(12):
        if hud()["map3"]["x"] > 0 and hud()["map3"]["x"] < hud()["width"]:
            break
        if hud()["nextMaps"]["disabled"]:
            break
        previous = hud()["mapRange"]["text"]
        click("nextMaps")
        wait(f"h.mapRange.text !== {json.dumps(previous)}")
    wait("h.map3.x > 0 && h.map3.x < h.width")
    capture("plaza-card")
    open_detail_and_start("map3", "Arcana Plaza", "beginner", action=click, capture_name="plaza-detail")
    capture("plaza-open")
    if balance() != 600:
        raise RuntimeError("Expected a clean Arcana Plaza start")
    print("Pre-game browser checks passed", flush=True)
    check_battle_menu()


def measure_pause():
    # Browser frame intervals include software WebGL and compositor overhead.
    for label, duration in (("active", 1500), ("paused", 30000)):
        if label == "paused":
            click("pause")
            wait("h.resume")
        capture(label)
        before_frame = hud()
        frames = page.evaluate("""duration => new Promise(resolve => {
            const times = [];
            function sample(t) {
                times.push(t);
                if (t - times[0] >= duration) resolve(times);
                else requestAnimationFrame(sample);
            }
            requestAnimationFrame(sample);
        })""", duration)
        after_frame = hud()
        for field in ("battlefield", "sim_ms", "frames_drawn", "draw_calls"):
            print(label, field, before_frame[field], after_frame[field], flush=True)
        if label == "paused":
            for field in ("battlefield", "sim_ms", "credits", "integrity"):
                if before_frame[field] != after_frame[field]:
                    raise RuntimeError(f"{field} changed during pause")
        intervals = sorted(b-a for a, b in zip(frames, frames[1:]))
        print(label, "rAF ms p50/p95", intervals[len(intervals)//2],
              intervals[int(.95*len(intervals))], flush=True)
        (evidence / (label + ".json")).write_text(json.dumps(frames))
    before = hud()["mode"]["text"]
    click("mode")
    wait(f"h.mode.text !== {json.dumps(before)}")
    click("mode")
    wait(f"h.mode.text === {json.dumps(before)}")
    page.set_viewport_size({"width": 1280, "height": 720})
    wait("h.resume && h.width / h.height > 1.7")
    capture("paused-resized")
    if hud()["sim_ms"] != after_frame["sim_ms"]:
        raise RuntimeError("Settings or resize advanced paused combat")
    click("resume")
    wait("!h.resume")
    page.set_viewport_size({"width": 720, "height": 480})
    wait("h.width / h.height < 1.6")


def play():
    wait("h.play", 90)
    capture("menu")
    click("play")
    wait("h.map2")
    capture("maps")
    map_order = ["spiral", "gauntlet", "s-curve", "plaza"]
    map_titles = {"spiral": "Spiral", "gauntlet": "Gauntlet", "s-curve": "S-Curve", "plaza": "Arcana Plaza"}
    target_map = "map" + str(map_order.index(args.map))
    for _ in range(3):
        panel = hud()
        if 0 < panel[target_map]["x"] < panel["width"]:
            break
        click("nextMaps")
    open_detail_and_start(target_map, map_titles[args.map], args.mode, action=click)
    wait("h.start && h.sniper", 45)
    set_speed(args.speed)
    click("pause")
    wait("h.runInfo && h.resume")
    replay_info = hud()["runInfo"]["text"]
    print("Run", replay_info, flush=True)
    capture("run-info")
    click("resume")
    wait("h.start && !h.resume")
    # Reject clicks that could start combat instead of buying a defender.
    h = hud()
    x, y, scale = h["board"]
    for px, py in spots[args.map][:7 if args.hold else None]:
        if abs(x + px * scale - h["start"]["x"]) < 105 and abs(y + py * scale - h["start"]["y"]) < 28:
            raise RuntimeError(f"Start Wave covers placement {(px, py)}")
    started = time.monotonic()
    first_leak = None
    history = []
    built = []
    maxed = set()
    wave = 0
    continuation = args.continue_to
    decisions = []
    finished_paths = set()
    supported = set()
    while True:
        wave += 1
        wait("h.start && !h.patch0")
        if args.reload_before == wave:
            before_reload = hud()
            click("pause")
            wait("h.saveExit")
            if replay_info.split("#")[-1] != hud()["runInfo"]["text"].split("#")[-1]:
                raise RuntimeError("Continuation changed the seed")
            click("saveExit")
            wait("h.play")
            click("archive")
            wait("h.intel")
            known = hud()["intel"]["text"]
            if not 0 < int(known.split("/")[0].split()[-1]) <= 30:
                raise RuntimeError("Missing encounters")
            capture("archive")
            page.wait_for_timeout(2500)
            page.reload()
            wait("h.play", 90)
            click("archive")
            wait("h.intel")
            if hud()["intel"]["text"] != known:
                raise RuntimeError("Archive changed across reload")
            print("Persistent", known, flush=True)
            click("back")
            wait("h.play")
            click("play")
            wait("h.checkpoint")
            click("checkpoint")
            wait("h.start && !h.patch0", 60)
            for field in ("credits", "integrity", "wave"):
                if before_reload[field]["text"] != hud()[field]["text"]:
                    raise RuntimeError(f"Reload changed {field}")
            click("pause")
            wait("h.runInfo && h.resume")
            if replay_info.split("#")[-1] != hud()["runInfo"]["text"].split("#")[-1]:
                raise RuntimeError("Reload changed the seed")
            click("resume")
            wait("h.start && !h.resume")
            capture(f"resume-{wave}")
        label = hud()["wave"]["text"]
        goal_match = re.search(r"(\d+)\s*/\s*(\d+|∞|Endless)", label)
        if not goal_match or int(goal_match[1]) != wave:
            raise RuntimeError("Unexpected wave")
        goal = int(goal_match[2]) if goal_match[2].isdigit() else None
        if args.continue_to == "endless" and continuation is None and goal is not None:
            raise RuntimeError("Missing Endless HUD")
        warning = hud().get("preview", {}).get("text", "")
        target = len(spots[args.map])
        if args.map in ("gauntlet", "s-curve"):
            target = 7 if wave < 9 else (10 if wave < 11 else (14 if wave < 13 else target))
        elif args.map == "spiral" and (args.hold or wave < 11):
            target = 7
        elif args.map == "spiral" and wave < 13:
            target = 10
        elif args.map == "spiral" and wave < 14:
            target = 13
        elif args.map == "plaza":
            target = 6 if wave < 6 else (11 if wave < 10 else (17 if wave < 13 else target))
        if "closePanel" in hud():
            click("closePanel")
        if args.showcase:
            target = 6
        if args.hold:
            target = min(7, target)
        if args.undefended:
            target = 0
        armed = None
        while len(built) < target:
            kind = purchase(len(built))
            amount = price(kind)
            before = balance()
            if before < amount:
                break
            pos = spots[args.map][len(built)]
            if armed != kind:
                click(kind)
            board(pos)
            if "confirm" in hud():
                click("confirm")
            wait(f"h.credits && Number(h.credits.text.replace(/[^0-9]/g,'')) < {before}", 5)
            built.append(pos)
            armed = kind if balance() >= amount else None
        if armed:
            click(armed)
        if "closePanel" in hud():
            click("closePanel")
        if args.showcase and len(built) == target:
            # Keep the field clear and choose a stable 1x view of the live fight.
            page.set_viewport_size({"width": 1672, "height": 941})
            wait("h.width > 1040 && h.start", 30)
            page.wait_for_timeout(1200)
            set_speed(1)
            capture("plaza-ready")
            click("start")
            wait("!h.start")
            page.wait_for_timeout(3500)
            capture("plaza-contact")
            board(built[2])
            wait("h.closePanel", 15)
            capture("plaza-inspect")
            click("closePanel")
            page.wait_for_timeout(1500)
            capture("plaza-combat")
            return
        if args.adaptive and warning:
            for index, pos in enumerate(built):
                kind = purchase(index)
                counter = (kind == "sniper" and "Pierce" in warning
                           or kind == "lightning" and "EMP" in warning
                           or kind == "archer" and "Detect" in warning)
                if not counter or balance() < 80:
                    continue
                board(pos)
                if "path2" in hud() and not hud()["path2"]["disabled"]:
                    before = balance()
                    buy_path("path2")
                    if balance() < before:
                        decisions.append([wave, warning, kind, pos, "Bottom", before-balance()])
                        print("Counter", decisions[-1], flush=True)
                if "closePanel" in hud():
                    click("closePanel")
                if decisions and decisions[-1][0] == wave:
                    break
        if len(built) == target:
            for pos in built:
                if pos in maxed:
                    continue
                if balance() < 45:
                    break
                board(pos)
                if "upgrade" not in hud():
                    continue
                for _ in range(4):
                    if hud()["upgrade"]["disabled"]:
                        break
                    before = balance()
                    click("upgrade")
                    if balance() >= before:
                        break
                if "MAX" in hud().get("upgrade", {}).get("text", ""):
                    maxed.add(pos)
                if "closePanel" in hud():
                    click("closePanel")
        if args.adaptive and wave >= 16 and balance() >= 80:
            # Work through each sightline once. Avoid re-opening every capped
            # tower late in the run. Only buy while the HUD permits it.
            for index, pos in enumerate(built):
                if pos in finished_paths or purchase(index) != "sniper":
                    continue
                board(pos)
                for _ in range(5):
                    if "path0" not in hud() or hud()["path0"]["disabled"]:
                        if balance() >= 320:
                            finished_paths.add(pos)
                        break
                    before = balance()
                    buy_path("path0")
                    decisions.append([wave, warning, "sniper", pos, "Top", before - balance()])
                if "closePanel" in hud():
                    click("closePanel")
                break
        # Stagger range and reveal coverage after the first two chapters.
        if args.adaptive and wave > 30 and balance() >= 450:
            for index, pos in enumerate(built):
                if pos in supported or purchase(index) not in ("lightning", "sniper"):
                    continue
                board(pos)
                for _ in range(2):
                    if "path1" not in hud() or hud()["path1"]["disabled"]:
                        break
                    before = balance()
                    buy_path("path1")
                    decisions.append([wave, warning, purchase(index), pos, "Middle", before - balance()])
                supported.add(pos)
                if "closePanel" in hud():
                    click("closePanel")
                break
        print(f"Wave {wave}: {len(built)} built, {len(maxed)} at max base level", flush=True)
        capture(f"{wave:02}-ready")
        wait("h.start && !h.promote")
        wave_integrity = hud()["integrity"]["text"]
        click("start")
        wait("!h.start || h.result")
        if args.map == "plaza":
            page.wait_for_timeout(2400)
        if wave == 3 and args.pause_probe:
            measure_pause()
        capture(f"{wave:02}-combat")
        if args.map == "plaza" and wave == 7 and not hud().get("patch0"):
            board(built[1])
            if "closePanel" in hud():
                capture("plaza-selection")
                click("closePanel")
        deadline = time.monotonic() + 240
        while True:
            current = hud()
            integrity = current.get("integrity", {}).get("text")
            if first_leak is None and ((integrity and integrity != wave_integrity) or
                                       "GAME OVER" in current.get("result", {}).get("text", "").upper()):
                first_leak = wave
            if current.get("start") or current.get("patch0") or current.get("result"):
                break
            if time.monotonic() > deadline:
                raise TimeoutError(f"Wave {wave} did not resolve")
            page.wait_for_timeout(300)
        history.append(dict(wave=wave, elapsed=round(time.monotonic()-started, 2),
                            first_leak=first_leak, map=args.map, mode=args.mode, goal=goal, run_info=replay_info,
                            hold=args.hold, adaptive=args.adaptive, decisions=decisions.copy(),
                            undefended=args.undefended, placements=built.copy(),
                            max_base=len(maxed), hud=current))
        (evidence / "journey.json").write_text(json.dumps(history, indent=2))
        print("First leak", first_leak, "elapsed", history[-1]["elapsed"], flush=True)
        if "result" in hud():
            capture("result")
            if args.undefended:
                if "GAME OVER" not in hud()["result"]["text"].upper():
                    raise RuntimeError("Expected defeat without towers")
                click("review")
                wait("h.practice && !h.practice.disabled && h.scrub")
                capture("breach")
                click("scrub")
                wait("h.scrub.text === 'Pause'")
                click("back")
                wait("h.retry && !h.scrub")
                click("retry")
                wait("h.start && h.wave", 60)
                if not re.search(rf"\b1\s*/\s*{goal}\b", hud()["wave"]["text"]):
                    raise RuntimeError("Retry did not restore the selected campaign")
                capture("retry-wave-one")
                click("pause")
                wait("h.quit")
                click("quit")
                wait("h.quit.text.includes('?')")
                click("quit")
                wait("h.play", 45)
                return
            elif "GAME OVER" in hud()["result"]["text"].upper() and args.comparison:
                print(f"Comparison loss on wave {wave}", flush=True)
            elif wave != goal or "VICTORY" not in hud()["result"]["text"].upper():
                raise RuntimeError(f"Defeat on wave {wave}")
            elif continuation and (not args.stop_after or wave < args.stop_after):
                if continuation == "endless":
                    secured = int(re.search(r"(\d+) available", hud()["reward"]["text"])[1])
                    entry_wave = wave
                click(continuation)
                if not args.stop_after or continuation != "next":
                    continuation = None
                wait("h.patch0")
                pick_patch()
                continue
            click("menu")
            wait("h.play")
            capture("returned")
            return
        patch_due = wave % 5 == 0
        if bool(current.get("patch0")) != patch_due:
            raise RuntimeError(f"Unexpected Patch cadence after wave {wave}")
        capture(f"{wave:02}-patch" if patch_due else f"{wave:02}-cleared")
        if args.stop_after == wave:
            if goal is None:
                if patch_due:
                    pick_patch()
                wait("h.start && !h.patch0")
                if not re.search(rf"\b{wave + 1}\s*/\s*Endless", hud()["wave"]["text"]):
                    raise RuntimeError("Generated boss did not resolve")
                capture("endless-next")
                click("pause")
                wait("h.quit && h.quit.text.includes('Retire')")
                click("quit")
                wait("h.quit.text.includes('?')")
                click("quit")
                wait("h.play", 60)
                capture("retired")
                expected = secured + 6 * ((wave - entry_wave) // 5)
                actual = int(re.sub(r"\D", "", hud()["bank"]["text"]))
                if actual != expected or "1 retired" not in hud()["record"]["text"]:
                    raise RuntimeError(f"Expected {expected} Shards and one retirement, got {actual}")
                print("Retired after", wave, "bank", actual, "secured", secured, flush=True)
            print(f"Stopped after wave {wave}, no victory claimed", flush=True)
            return
        if patch_due:
            pick_patch()


server = None
if not args.url:
    handler = partial(SimpleHTTPRequestHandler, directory=str(root / "build/web"))
    server = ThreadingHTTPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    args.url = f"http://127.0.0.1:{server.server_port}/"

with sync_playwright() as pw:
    browser = pw.chromium.launch(headless=not (args.headed or args.manual),
                                 args=["--enable-unsafe-swiftshader", "--use-angle=swiftshader"])
    if args.mobile_purchase or args.touch_menus:
        viewport = {"width": 568, "height": 320} if args.mobile_purchase else {"width": 960, "height": 540}
        page = browser.new_page(viewport=viewport, has_touch=True, is_mobile=True)
    else:
        page = browser.new_page(viewport={"width": 720, "height": 480})
    errors = []

    def report_error(message):
        errors.append(str(message))
        print(message, flush=True)

    page.on("pageerror", report_error)
    page.on("console", lambda m: report_error(m.text) if m.type == "error" else None)
    try:
        target = args.url.split("#")[0] + ("" if args.manual else "#playtest")
        if args.menus:
            launch_with_evidence(target)
        else:
            page.goto(target)
        if args.manual:
            input("Play in the browser. Press Enter here to close.")
        elif args.mobile_purchase:
            mobile_purchase()
        elif args.touch_menus:
            swipe_to_plaza()
        elif args.menus:
            browse_menus()
        else:
            play()
        if errors and (args.touch_menus or args.menus or args.mobile_purchase):
            raise RuntimeError("Browser errors during menu journey: " + " ".join(errors))
    except Exception:
        print(hud())
        page.screenshot(path=evidence / "failure.png")
        raise
    finally:
        browser.close()
        if server:
            server.shutdown()
