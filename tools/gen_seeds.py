"""Generates Vestiges/Seeds.lua from cross-checked public data.

Run:  python3 tools/gen_seeds.py
Every entry records its source and confidence in the generated comment.

Confidence levels
  V  verified: precise WoW Forever client coordinates (metabot.gg NPC pages,
     data from client 1.60.1) that agree with a second source, or two
     independent guides agreeing on a landmark.
  P  probable: one source only (LFCarry rare list, Nov 2026), integer
     coordinates. Cross-checks showed these can be ~2.5% of the map off
     (~50 yd). Phrasing uses "?" / "probably" so the wording stays honest.

Exclusions (deliberate)
  - rares with several spawn points (a vestige would point at the wrong one)
  - entries whose position could not be found for Forever (Hogger, Mor'Ladim)
  - anything closer than MIN_SPACING to another entry of the same zone
"""
import math, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
LOCALES = (ROOT / "Vestiges" / "Locales.lua").read_text(encoding="utf-8")
OUT = ROOT / "Vestiges" / "Seeds.lua"

# --- phrase book lookup (by English text, so the data stays readable) --------
TEMPLATES = {"ahead": 1, "no": 2, "wary": 3, "try": 4, "could": 5, "ifonly": 6,
             "visions": 7, "timefor": 8, "!": 9, "?": 10, "praise": 11, "seek": 12,
             "likely": 13, "ahh": 14, "herelay": 15}
CONJ = {"and then": 1, "but": 2, "therefore": 3, "or": 4, "however": 5,
        "all the more": 6, "in short": 7, "except": 8, "by the way": 9, "and yet": 10}
block = LOCALES[LOCALES.index("local RAW_WORDS"):LOCALES.index("ns.WORD_BLOCKS")]
WORDS = {en: i + 1 for i, (_, fr, en) in enumerate(re.findall(r'\{(\d), "([^"]+)", "([^"]+)"\}', block))}
# future words: [index] = {cat, fr, en} in MORE_WORDS (comment lines ignored)
more = LOCALES[LOCALES.index("local MORE_WORDS"):LOCALES.index("ns.Words = {}")]
for line in more.splitlines():
    m = re.match(r'\s*\[(\d+)\]\s*=\s*\{(\d), "([^"]+)", "([^"]+)"\}', line)
    if m: WORDS[m.group(4)] = int(m.group(1))
assert len(WORDS) >= 94, len(WORDS)

# Short keys kept in DATA for readability; the phrase book now says "rare enemy".
ALIASES = {"rare": "rare enemy", "elite": "elite enemy"}

def phrase(spec):
    spec = tuple(ALIASES.get(v, v) for v in spec)
    t1, w1, *rest = spec
    out = [TEMPLATES[t1], WORDS[w1], 0, 0, 0]
    if rest:
        c, t2, w2 = rest
        out[2:] = [CONJ[c], TEMPLATES[t2], WORDS[w2]]
    return tuple(out)

POOLS = {
    "V":  [("wary", "rare"), ("ahead", "rare"), ("seek", "rare"), ("likely", "rare"),
           ("wary", "rare", "therefore", "!", "fleeing")],
    "P":  [("?", "rare"), ("could", "rare"), ("likely", "rare"), ("seek", "rare"),
           ("?", "rare", "and then", "!", "loot"), ("ifonly", "luck"),
           ("could", "rare", "or", "?", "illusion"), ("?", "rare", "but", "!", "caution"),
           ("likely", "rare", "but", "!", "patience")],
    "PE": [("?", "elite"), ("could", "elite"), ("likely", "elite", "therefore", "try", "group"),
           ("?", "elite", "but", "!", "caution"), ("likely", "elite"), ("wary", "elite")],
}

# --- uiMapIDs: Forever uses the Classic ids (Elwynn 1429 and Duskwood 1431 ---
# confirmed on guildorder.com's Forever map pages built from client data).
MAPS = {"Elwynn Forest": 1429, "Westfall": 1436, "Duskwood": 1431, "Dun Morogh": 1426,
        "Loch Modan": 1432, "Teldrassil": 1438, "Darkshore": 1439, "Durotar": 1411,
        "Mulgore": 1412, "Tirisfal Glades": 1420, "Silverpine Forest": 1421, "The Barrens": 1413,
        "Arathi Highlands": 1417, "Swamp of Sorrows": 1435, "The Hinterlands": 1425,
        "Badlands": 1418, "Desolace": 1443, "Dustwallow Marsh": 1445, "Western Plaguelands": 1422,
        "Wetlands": 1437}

# id, zone, name, x, y, kind, confidence, source, custom phrase (optional)
# IDS ARE FROZEN: never renumber, never reuse (see RETIRED). New entries get new ids.
M, L, G = "metabot.gg (Forever client)", "lfcarry.com", "warcrafttavern.com + warcraft.wiki.gg"
C = "classicdb.ch player notes (Classic position, check in Forever)"
D = "metabot.gg dungeon entrances (Forever client map points)"
DATA = [
    # Around Stormwind ------------------------------------------------------
    ("s00001", "Elwynn Forest", "Morgaine the Sly", 30.8, 64.7, "rare", "V", M + " / " + L, None),
    ("s00002", "Elwynn Forest", "Narg the Taskmaster", 40.9, 77.5, "rare", "V", M, ("ahead", "kobold", "but", "likely", "rare")),
    ("s00003", "Elwynn Forest", "Fedfennel", 67, 41, "rare", "P", L, ("ahead", "gnoll", "and then", "could", "chest")),
    ("s00004", "Elwynn Forest", "Gruff Swiftbite", 27, 90, "rare", "P", L, None),
    ("s00005", "Westfall", "Master Digger", 46.5, 19.0, "rare", "V", M + " / " + L, None),
    ("s00006", "Westfall", "Foe Reaper 4000", 44.8, 35.4, "rare", "V", M + " / " + L, ("!", "Defias", "and then", "?", "treasure")),
    ("s00007", "Westfall", "Deadmines (Defias Hideout)", 42, 72, "landmark", "V", G, ("ahead", "Defias", "therefore", "?", "group")),
    ("s00008", "Westfall", "Sergeant Brashclaw", 37, 32, "rare", "P", L, None),
    ("s00009", "Westfall", "Marisa du'Paige", 44, 79, "elite", "P", L, None),
    ("s00010", "Duskwood", "Naraxis", 86.4, 47.6, "rare", "V", M + " / " + L, ("ahead", "spider", "but", "likely", "rare")),
    ("s00011", "Duskwood", "Lord Malathrom", 21.1, 27.2, "rare", "V", M + " / " + L, None),
    # Alliance -----------------------------------------------------------------
    ("s00012", "Dun Morogh", "Edan the Howler", 41, 47, "rare", "P", L, None),
    ("s00013", "Dun Morogh", "Timber", 34, 41, "rare", "P", L, None),
    ("s00016", "Dun Morogh", "Hammerspine", 72, 52, "rare", "P", L, None),
    ("s00017", "Loch Modan", "Grizlak", 35, 27, "rare", "P", L, None),
    ("s00018", "Loch Modan", "Shanda the Spinner", 78, 52, "rare", "P", L, ("?", "spider")),
    ("s00019", "Loch Modan", "Magosh (now: a chest among troggs)", 70, 66, "rare", "P", L, ("likely", "chest", "however", "wary", "trogg")),
    ("s00020", "Teldrassil", "Threggil", 52, 51, "rare", "P", L, None),
    ("s00021", "Teldrassil", "Uruson", 67, 58, "rare", "P", L, None),
    ("s00022", "Teldrassil", "Fury Shelda", 36, 38, "rare", "P", L, None),
    ("s00026", "Darkshore", "Shadowclaw", 40, 38, "rare", "P", L, None),
    ("s00027", "Darkshore", "Lord Sinslayer", 56, 35, "rare", "P", L, None),
    ("s00028", "Darkshore", "Lady Moongazer", 43, 61, "rare", "P", L, None),
    # Horde --------------------------------------------------------------------
    ("s00031", "Durotar", "Warlord Kolkanis", 48, 79, "rare", "P", L, None),
    ("s00032", "Durotar", "Watch Commander Zalaphil", 59, 58, "rare", "P", L, None),
    ("s00033", "Durotar", "Death Flayer", 37, 51, "rare", "P", L, None),
    ("s00034", "Durotar", "Felweaver Scornn", 52, 9, "elite", "P", L, None),
    ("s00035", "Mulgore", "Snagglespear (two spawn points: now hints at a treasure too)", 51, 73, "rare", "P", L, ("could", "rare", "and then", "could", "treasure")),
    ("s00036", "Tirisfal Glades", "Farmer Solliden", 36, 51, "rare", "P", L, None),
    ("s00038", "Tirisfal Glades", "Tormented Spirit", 46, 33, "rare", "P", L, ("could", "ghost")),
    ("s00040", "Tirisfal Glades", "Fellicent's Shade", 76, 61, "rare", "P", L, ("?", "ghost")),
    ("s00041", "Silverpine Forest", "Krethis Shadowspinner", 35, 10, "rare", "P", L, None),
    ("s00042", "Silverpine Forest", "Dalaran Spellscribe", 63, 64, "rare", "P", L, None),
    ("s00043", "Silverpine Forest", "Ravenclaw Regent", 58, 71, "rare", "P", L, None),
    ("s00045", "The Barrens", "Rathorian", 48, 19, "rare", "P", L, None),
    ("s00046", "The Barrens", "Elder Mystic Razorsnout", 59, 26, "elite", "P", L, None),
    ("s00047", "The Barrens", "Rocklance", 54, 42, "elite", "P", L, None),
    ("s00048", "The Barrens", "Geopriest Gukk'rok", 43, 49, "rare", "P", L, None),
    ("s00050", "The Barrens", "Swiftmane", 60, 32, "elite", "P", L, None),
    # Secrets: a hint, never the answer -----------------------------------------
    ("s00051", "Arathi Highlands", "Thandol Span: letter under the bridge", 44, 93, "secret", "P", C,
        ("try", "jumping", "and then", "!", "looking down")),
    ("s00052", "Swamp of Sorrows", "Riddle clue under the ornate bridge", 22, 48, "secret", "P", C,
        ("ifonly", "quest", "but", "try", "looking down")),
    ("s00053", "The Hinterlands", "Riddle clue: waterfall jump", 80, 47, "secret", "P", C,
        ("try", "jumping", "therefore", "?", "secret")),
    # v1.3.2: Forever secrets (two sources each) and dungeon entrances -----------
    ("s00054", "Westfall", "Alexston Farmstead: burned remains (Cozy Sleeping Bag)", 37.14, 50.13, "secret", "V",
        "method.gg (/way #1436) + leprestore.com", ("visions", "journey")),
    ("s00055", "Loch Modan", "Stonewrought Dam: carved figurine on a ledge", 49, 12, "secret", "V",
        "warcrafttavern.com (Forever) + dotesports.com", ("wary", "deadly fall", "but", "try", "jumping")),
    ("s00056", "The Barrens", "Wailing Caverns: hidden quest givers in the cave above the entrance", 46, 36.3, "secret", "V", D, ("seek", "hidden passage", "and then", "!", "quest")),
    ("s00057", "Badlands", "Uldaman entrance", 44.2, 12.2, "dungeon", "V", D, ("!", "dungeon", "but", "ifonly", "group")),
    ("s00058", "Desolace", "Maraudon entrance", 29.2, 62.5, "dungeon", "V", D, ("ahead", "dungeon", "therefore", "?", "group")),
    ("s00059", "Dustwallow Marsh", "Onyxia's Lair entrance", 52.3, 76.1, "dungeon", "V", D, ("!", "boss", "but", "ifonly", "key")),
    ("s00060", "Western Plaguelands", "Scholomance entrance", 69.7, 73.4, "dungeon", "V", D, ("could", "dungeon", "or", "?", "illusion")),
    # v1.3.3: Horde start of the Cozy Sleeping Bag chain, and a few light-hearted ones
    ("s00061", "The Barrens", "Burnt tower south of Camp Taurajo (Cozy Sleeping Bag)", 46.4, 73.9, "secret", "V",
        "warcraft.wiki.gg + warcrafttavern.com (Forever)", ("visions", "journey")),
    ("s00062", "Westfall", "Top of the Sentinel Hill tower", 56.6, 47.3, "fun", "V",
        "mobalytics.gg (Forever, Scout Riell)", ("!", "beautiful view")),
    ("s00063", "Elwynn Forest", "Northshire Abbey", 49.6, 39.6, "fun", "V",
        "warcrafttavern.com (Forever trainers)", ("ahh", "the good old days")),
    ("s00064", "Durotar", "Valley of Trials", 42.8, 69.2, "fun", "V",
        "warcrafttavern.com (Forever trainers)", ("visions", "nostalgia")),
    ("s00065", "Dun Morogh", "Kharanos (Thunderbrew inn)", 47.4, 52.0, "fun", "V",
        "warcrafttavern.com (Forever trainers)", ("timefor", "napping")),
    # v1.4.1: fixed treasures and hidden spots (wowhandbook.com, Forever guides) and a danger warning
    ("s00066", "Westfall", "Captain Sander's Hidden Treasure: footlocker by the anchor", 25.91, 47.75, "treasure", "P",
        "wowhandbook.com + gamer.org (Forever)", ("ifonly", "quest", "but", "try", "murloc")),
    ("s00067", "Elwynn Forest", "Applejack Still by Thunder Falls (4 Shiny Red Apples)", 24.6, 58.0, "treasure", "P",
        "wowhandbook.com (Forever)", ("ifonly", "food")),
    ("s00068", "Wetlands", "The Drunken Dwarf: hidden tavern above Dun Algaz", 53.0, 79.6, "secret", "P",
        "wowhandbook.com + lostwow.com (Forever)", ("praise", "summit")),
    ("s00069", "Tirisfal Glades", "Shadowvale cellar entrance (Whispering Horror inside)", 12.9, 65.9, "secret", "P",
        "wowhandbook.com (Forever)", ("try", "looking down", "but", "wary", "monster")),
    ("s00070", "Duskwood", "South road to Stranglethorn Vale (level 30+ zone ahead)", 45.5, 79.2, "danger", "P",
        "wowhandbook.com (road point, Forever)", ("no", "safe spot", "therefore", "!", "caution")),
    # v1.4.2: a handful of Forever library books (low-level zones, single spawn point) and a deadly fall
    ("s00071", "Elwynn Forest", "Library book: Archmage Theocritus' Research Journal (Tower of Azora)", 65.4, 70.1, "book", "P",
        "wowhandbook.com library books (Forever)", ("seek", "book", "therefore", "!", "looking up")),
    ("s00072", "Tirisfal Glades", "Library book: The Apothecary's Metaphysical Primer (Brill)", 59.4, 52.3, "book", "P",
        "wowhandbook.com library books (Forever)", ("?", "book")),
    ("s00073", "Silverpine Forest", "Library book: Ataeric, On Arcane Curiosities (The Sepulcher)", 43.4, 41.2, "book", "P",
        "wowhandbook.com library books (Forever)", ("seek", "book")),
    ("s00074", "Darkshore", "Library book: Nar'thalas Almanac, Vol. 74 (Ruins of Mathystra, down the stairs)", 59.6, 22.2, "book", "P",
        "wowhandbook.com library books (Forever) + founder in game (down the stairs)", ("try", "looking down", "and then", "seek", "book")),
    ("s00075", "The Barrens", "Library book: Baxtan, On Destructive Magics (Ratchet, engineering building)", 62.7, 36.3, "book", "P",
        "wowhandbook.com library books (Forever)", ("visions", "book")),
    ("s00076", "Duskwood", "Library book: Crimes Against Anatomy", 16.6, 28.5, "book", "P",
        "wowhandbook.com library books (Forever)", ("?", "book", "but", "!", "caution")),
    ("s00077", "Teldrassil", "Deadly fall spot chosen by the founder (was the Aldrassil ramp)", 71.8, 52.5, "danger", "P",
        "classicdb.ch (Gilshalan, base of the ramp) + warcrafttavern.com (Shadowglen fall hotspot)",
        ("wary", "deadly fall")),
    # v1.8.3: second clue of Cortello's Riddle, so the three steps of the chain are covered
    ("s00078", "Dustwallow Marsh", "Cortello's Riddle: Musty Scroll in Bloodfen Burrow (quest needed)", 34.2, 63.5, "secret", "P",
        "warcraft.wiki.gg (Cortello's Riddle quest chain) + founder in game", ("ahead", "cave", "but", "ifonly", "quest")),
]

# Retired ids: never reuse them (players may have votes/discoveries on them).
RETIRED = {"s00049",
           # v1.4.1: max 3 rares per zone, so treasures and secrets weigh as much
           "s00014", "s00015", "s00023", "s00024", "s00025", "s00029", "s00030", "s00037", "s00039", "s00044"}

# --- Corrections made in game with the Atelier (/vga corrections) -------------
# tools/corrections.txt survives every regeneration:
#   move ID X Y                          new map position (hundredths of a percent)
#   remove ID                            seed removed
#   add ID MAP X Y T1 W1 C T2 W2         seed created in the Atelier
# Text after "#" is a comment; for "add", it becomes the note of the seed.
CORRECTIONS = ROOT / "tools" / "corrections.txt"

def load_corrections(path=CORRECTIONS):
    moves, removed, added, errors = {}, set(), {}, []
    if not path.exists():
        return moves, removed, added, errors
    for n, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line, _, comment = raw.partition("#")
        parts = line.split()
        if not parts:
            continue
        try:
            op, sid, nums = parts[0], parts[1], [int(v) for v in parts[2:]]
            if not re.fullmatch(r"s\d{5}", sid):
                raise ValueError("bad id")
            if op == "move" and len(nums) == 2 and all(0 <= v <= 10000 for v in nums):
                moves[sid] = (nums[0], nums[1])
            elif op == "remove" and not nums:
                removed.add(sid)
            elif op == "add" and len(nums) == 8 and all(0 <= v <= 10000 for v in nums[1:3]):
                added[sid] = (nums, comment.strip())
            else:
                raise ValueError("bad fields")
        except (ValueError, IndexError):
            errors.append(f"{path.name} line {n}: cannot read '{raw.strip()}'")
    return moves, removed, added, errors

# --- Approach shift for dangerous seeds (rare, elite) --------------------------
# The vestige should be read BEFORE the monster: it moves APPROACH_YD along the
# most likely way in. Same 10 yd trigger for every vestige; an in-game
# correction (/vga move) always wins over this automatic shift.
#
# The direction is a weighted mix of what we know, without terrain data:
#   1. villages and quest hubs: players come from there. Every hub pulls,
#      the nearest ones much harder (weight 1 / distance^2).
#   2. probable roads: roads link villages, so the road network is approximated
#      by linking each hub to its nearest neighbours (minimum spanning tree).
#      The nearest of those links pulls the point towards it.
#   3. map edges: zone borders are mostly mountains or coast. Closer than
#      EDGE_YD to an edge, the point is pushed away from it.
# The vestige is then read ~45 yd from the monster (10 yd trigger), before it
# aggroes (~20 yd at the same level).
APPROACH_YD = 35
ROAD_YD = 400       # roads further than this have no pull
EDGE_YD = 250       # edges closer than this push
W_HUB, W_ROAD, W_EDGE = 1.0, 0.8, 0.7
# Zone sizes in yards (approximate, from addon map libraries; a 20% error only
# changes the shift by a few yards).
ZONE_YARDS = {"Elwynn Forest": (3470, 2315), "Westfall": (3500, 2333), "Duskwood": (2700, 1800),
    "Dun Morogh": (4925, 3283), "Loch Modan": (2758, 1840), "Teldrassil": (5092, 3394),
    "Darkshore": (6550, 4367), "Durotar": (5288, 3525), "Mulgore": (5450, 3633),
    "Tirisfal Glades": (4519, 3013), "Silverpine Forest": (4200, 2800), "The Barrens": (10133, 6756)}
# Villages and quest hubs (map percent). No city gates: a levelling player
# comes from the hub where they take their quests, not from the capital.
HUBS = {
    "Elwynn Forest": [("Goldshire", 42.1, 65.9), ("Northshire", 48.0, 42.0), ("Eastvale Logging Camp", 81.0, 66.0),
                      ("Westbrook Garrison", 24.1, 73.2), ("Tower of Azora", 65.4, 70.1)],
    "Westfall": [("Sentinel Hill", 56.3, 47.5), ("Saldean's Farm", 56.0, 31.0), ("Furlbrow's Pumpkin Farm", 59.0, 19.0)],
    "Duskwood": [("Darkshire", 75.0, 47.0), ("Raven Hill", 18.0, 56.0)],
    "Dun Morogh": [("Kharanos", 47.0, 52.0), ("Coldridge Valley", 29.0, 71.0)],
    "Loch Modan": [("Thelsamar", 35.0, 47.0), ("Farstrider Lodge", 83.0, 63.0), ("Algaz Station", 24.0, 18.0)],
    "Teldrassil": [("Dolanaar", 55.6, 59.8), ("Shadowglen", 58.7, 44.3)],
    "Darkshore": [("Auberdine", 37.0, 44.0)],
    "Durotar": [("Razor Hill", 52.0, 43.0), ("Sen'jin Village", 55.0, 75.0), ("Valley of Trials", 43.0, 69.0)],
    "Mulgore": [("Bloodhoof Village", 47.0, 58.0), ("Camp Narache", 45.0, 77.0)],
    "Tirisfal Glades": [("Brill", 60.0, 52.0), ("Deathknell", 32.0, 63.0)],
    "Silverpine Forest": [("The Sepulcher", 43.0, 41.0), ("Pyrewood Village", 46.0, 72.0)],
    "The Barrens": [("The Crossroads", 52.0, 30.0), ("Ratchet", 62.0, 37.0), ("Camp Taurajo", 45.0, 59.0)],
}

def _roads(zone):
    """Probable roads: minimum spanning tree over the zone's hubs (in yards)."""
    w, h = ZONE_YARDS[zone]
    pts = [(n, x * w / 100, y * h / 100) for n, x, y in HUBS[zone]]
    if len(pts) < 2:
        return []
    inside, edges = {0}, []
    while len(inside) < len(pts):
        i, j = min(((i, j) for i in inside for j in range(len(pts)) if j not in inside),
                   key=lambda e: math.dist(pts[e[0]][1:], pts[e[1]][1:]))
        edges.append((pts[i], pts[j])); inside.add(j)
    return edges

def _closest_on_segment(px, py, a, b):
    ax, ay, bx, by = a[1], a[2], b[1], b[2]
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy or 1)))
    return ax + t * dx, ay + t * dy

def approach(zone, x, y):
    """Moves (x, y) APPROACH_YD along the weighted direction. Returns x, y, reason."""
    w, h = ZONE_YARDS[zone]
    px, py = x * w / 100, y * h / 100                      # yards
    vx = vy = 0.0
    hubs = [(n, hx * w / 100, hy * h / 100) for n, hx, hy in HUBS[zone]]
    nearest = min(hubs, key=lambda hb: math.dist((px, py), hb[1:]))
    total = 0.0
    for n, hx, hy in hubs:                                  # 1. hubs, 1/d^2
        d = math.dist((px, py), (hx, hy)) or 1
        k = 1 / (d * d)
        vx += (hx - px) / d * k; vy += (hy - py) / d * k; total += k
    vx, vy = vx / total * W_HUB, vy / total * W_HUB
    reasons = [nearest[0]]
    best = None                                             # 2. nearest probable road
    for a, b in _roads(zone):
        cx, cy = _closest_on_segment(px, py, a, b)
        d = math.dist((px, py), (cx, cy))
        if best is None or d < best[0]:
            best = (d, cx, cy, f"road {a[0]}-{b[0]}")
    if best and 1 < best[0] < ROAD_YD:
        d, cx, cy, label = best
        k = W_ROAD * (1 - d / ROAD_YD)
        vx += (cx - px) / d * k; vy += (cy - py) / d * k
        reasons.append(label)
    for dist_edge, ex, ey in ((px, 1, 0), (w - px, -1, 0), (py, 0, 1), (h - py, 0, -1)):   # 3. edges
        if dist_edge < EDGE_YD:
            k = W_EDGE * (1 - dist_edge / EDGE_YD)
            vx += ex * k; vy += ey * k
            if "away from edge" not in reasons: reasons.append("away from edge")
    norm = math.hypot(vx, vy)
    if norm < 1e-9:
        return x, y, "no shift"
    step = min(APPROACH_YD, math.dist((px, py), nearest[1:]) / 2)   # never past half way to the hub
    nx, ny = px + vx / norm * step, py + vy / norm * step
    return nx / w * 100, ny / h * 100, ", ".join(reasons)

MIN_SPACING = 3.0   # map percent between two seeds of the same zone
MAX_PER_ZONE = 8

def pool_for(kind, conf):
    if kind in ("secret", "dungeon", "fun", "treasure", "danger", "book"):
        return []          # secrets always carry a hand-written hint
    if conf == "V":
        return POOLS["V"]
    return POOLS["PE"] if kind == "elite" else POOLS["P"]

def main(corrections=CORRECTIONS, out_path=OUT):
    errors, lines, used, per_zone, kept = [], [], {}, {}, []
    seen_ids = set()
    moves, removed, added, cerrors = load_corrections(corrections)
    errors += cerrors
    known = {d[0] for d in DATA}
    for sid in list(moves) + list(removed):
        if sid not in known:
            errors.append(f"correction for unknown id {sid}")
    warnings = []
    for sid in list(added):
        if sid in RETIRED:
            # Older Atelier versions listed retired Keeper vestiges as "added":
            # a retired id never comes back.
            warnings.append(f"ignored: {sid} is a retired Keeper vestige, not an Atelier addition")
            del added[sid]
        elif sid in known:
            errors.append(f"added id {sid} already exists")
    for sid, zone, name, x, y, kind, conf, src, custom in DATA:
        if sid in removed:
            continue
        corrected = sid in moves
        shifted = None
        if corrected:
            x, y = moves[sid][0] / 100, moves[sid][1] / 100
        elif kind in ("rare", "elite"):
            if zone not in HUBS or zone not in ZONE_YARDS:
                errors.append(f"{name}: no hub/size for {zone} (needed for the approach shift)"); continue
            x, y, shifted = approach(zone, x, y)
        if not re.fullmatch(r"s\d{5}", sid) or sid in seen_ids or sid in RETIRED:
            errors.append(f"{name}: bad, duplicate or retired id {sid}"); continue
        seen_ids.add(sid)
        if zone not in MAPS:
            errors.append(f"unknown zone {zone}"); continue
        if not (0 <= x <= 100 and 0 <= y <= 100):
            errors.append(f"{name}: coordinates out of range"); continue
        for (z2, n2, x2, y2) in kept:
            if not corrected and z2 == zone and math.hypot(x - x2, y - y2) < MIN_SPACING:
                errors.append(f"{name} too close to {n2} ({zone})")
        per_zone[zone] = per_zone.get(zone, 0) + 1
        if per_zone[zone] > MAX_PER_ZONE:
            errors.append(f"{zone}: more than {MAX_PER_ZONE} seeds")
        zone_used = used.setdefault(zone, set())
        pool = pool_for(kind, conf)
        shift = list(MAPS).index(zone) % len(pool) if pool else 0
        candidates = ([custom] if custom else []) + pool[shift:] + pool[:shift]
        spec = next((c for c in candidates if phrase(c) not in zone_used), None)
        if not spec:
            errors.append(f"{name}: no unused phrase left in {zone}"); continue
        p = phrase(spec)
        zone_used.add(p)
        kept.append((zone, name, x, y))
        lines.append((sid, zone, name, x, y, conf, src + (" | corrected in game" if corrected else "") + (f" | approach {APPROACH_YD} yd: {shifted}" if shifted else ""), spec, p))
    by_map = {v: k for k, v in MAPS.items()}
    extra = []
    for sid, (nums, note) in sorted(added.items()):
        mp, ax, ay, *ph = nums
        if mp not in by_map:
            errors.append(f"{sid}: unknown map {mp}"); continue
        extra.append((sid, by_map[mp], note or "added in game", ax, ay, ph))
    for w in warnings: print("WARNING " + w)
    if errors:
        print("\n".join("ERROR " + e for e in errors)); sys.exit(1)

    out = ["-- Vestiges - Seeds: the Keeper's vestiges",
           "-- Generated by tools/gen_seeds.py from cross-checked public data; the",
           "-- Atelier (/vga export) can extend it. Do not edit by hand.",
           "-- Map-only entries: the addon places them from map coordinates.",
           "-- Confidence: V = verified (Forever client coordinates or two sources),",
           "--             P = probable (one source, about +/- 50 yd).",
           "local ADDON, ns = ...", "ns.SEED_VERSION = 1", "ns.SEEDS = {"]
    for sid, zone, name, x, y, conf, src, spec, p in lines:
        out.append('    { id = "%s", map = %d, x = %d, y = %d, t1 = %d, w1 = %d, c = %d, t2 = %d, w2 = %d }, -- %s | %s | %s: %s'
                   % (sid, MAPS[zone], round(x * 100), round(y * 100), *p, conf, zone, name, src))
    for sid, zone, note, ax, ay, ph in extra:
        out.append('    { id = "%s", map = %d, x = %d, y = %d, t1 = %d, w1 = %d, c = %d, t2 = %d, w2 = %d }, -- Atelier | %s | %s'
                   % (sid, MAPS[zone], ax, ay, *ph, zone, note))
    out.append("}")
    out.append("-- Retired ids: never shipped again. The Atelier drops them from its saved copy.")
    out.append("ns.SEEDS_RETIRED = { " + " ".join('%s = true,' % r for r in sorted(RETIRED)) + " }")
    out_path.write_text("\n".join(out) + "\n", encoding="utf-8")
    v = sum(1 for l in lines if l[5] == "V")
    print(f"{len(lines) + len(extra)} seeds in {len(per_zone)} zones ({v} verified, {len(lines) - v} probable, "
          f"{len(extra)} added in game, {len(moves)} moved, {len(removed)} removed) -> {out_path.name}")
    for z in MAPS:
        if z in per_zone: print(f"  {z}: {per_zone[z]}")

if __name__ == "__main__":
    main()
