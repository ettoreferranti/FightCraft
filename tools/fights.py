#!/usr/bin/env python3
"""Reads the fights people had against computer fighters (see scripts/recorder.gd).

  tools/fights.py [folder]   who won, and in what situation each side got hurt
"""
import collections, glob, json, math, os, sys

STATES = ["idle", "attack", "block", "dodge", "stun", "climb", "dead"]
LEVELS = ["easy", "normal", "hard", "legendary"]
folder = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/Library/Application Support/Godot/app_userdata/FightCraft/fights")


def situation(me, foe):
    """What somebody was doing when they got hurt, and where the enemy was."""
    dx, dy, dz = foe[1] - me[1], foe[2] - me[2], foe[3] - me[3]
    flat = math.hypot(dx, dz) or 0.01
    facing = (-math.sin(me[4]) * dx - math.cos(me[4]) * dz) / flat
    words = [STATES[me[5]]]
    if dy > 1.0: words.append("enemy above")
    if dy < -1.0: words.append("enemy below")
    if facing < 0.2: words.append("back turned")
    if me[12] < 20: words.append("tired")
    if foe[10]: words.append("shot at")
    return ", ".join(words)


won = collections.defaultdict(collections.Counter)
hurt = collections.defaultdict(collections.Counter)
for name in sorted(glob.glob(folder + "/*.jsonl")):
    lines = [json.loads(l) for l in open(name)]
    head, frames = lines[0], lines[1:]
    who = {w["id"]: w for w in head["who"]}
    bots = [w for w in who.values() if w["bot"]]
    people = [w for w in who.values() if not w["bot"]]
    last = {f[0]: f for f in frames[-1][1:]}
    text = ", ".join("%s %s %d/%d" % (LEVELS[w["level"]] if w["bot"] else "person", w["weapon"], last[w["id"]][11], w["hp"]) for w in who.values())
    print("%s  %3.0f s  %s" % (os.path.basename(name)[:19], frames[-1][0], text))
    if len(who) != 2 or not bots or not people:
        continue
    b, p = bots[0]["id"], people[0]["id"]
    level = LEVELS[bots[0]["level"]]
    left = {i: last[i][11] / who[i]["hp"] for i in (b, p)}
    won[level]["computer" if left[b] > left[p] else "person"] += 1
    for old, new in zip(frames, frames[1:]):
        o, n = {f[0]: f for f in old[1:]}, {f[0]: f for f in new[1:]}
        for me, foe, side in ((b, p, level), (p, b, "person")):
            lost = o[me][11] - n[me][11]
            if lost > 0:
                hurt[side][situation(o[me], o[foe])] += lost
for level, c in won.items():
    print("\none against one, %s: computer won %d, person %d" % (level, c["computer"], c["person"]))
for side, c in hurt.items():
    total = sum(c.values())
    print("\n%s got hurt while:" % side)
    for k, v in c.most_common(10):
        print("  %3.0f%%  %s" % (100 * v / total, k))
