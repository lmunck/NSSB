#!/usr/bin/env python3
"""Give a simulator's copy of the app a plausible break history.

    python3 scripts/seed-screenshots.py <udid> com.lmunck.NSSB [--lit 75] [--cost 12]
    python3 scripts/seed-screenshots.py <udid> com.lmunck.NSSB.watchkitapp --lit 80

Why this exists: a fresh install says "Today 0 / Daily average 0.0 / All time
0", which is an honest empty state and a poor screenshot. The numbers come
from the saved file, so this writes one: about three months of weekday-heavy
breaks and three so far today, with the same seed every time so two passes
photograph the same history. `--lit N` starts a break N seconds ago, which is
the only way to show a burning cigarette on a watch simulator, where nothing
can tap. `--cost` sets the price of a pack, which turns the score row from
breaks into money.

The app has to have run once (so the container exists) and must not be
running when this writes, or it saves over it on the way out. Then:

    xcrun simctl launch <udid> com.lmunck.NSSB -NSSBCrowd 9 -AppleLocale en_US

`-NSSBCrowd` is the Debug-only stand-in courtyard (DEVELOPMENT.md), so
nothing in a screenshot pass touches Firestore. docs/APP_STORE_2_0.md has the
shot list, and scripts/asc-screenshots.mjs puts the results on the record.

Simulators only, and it overwrites the save without asking. Never point it
at anything with a real history in it.
"""
import json, random, subprocess, sys, time, datetime, os, argparse
ap = argparse.ArgumentParser(); ap.add_argument('udid'); ap.add_argument('bundle')
ap.add_argument('--lit', type=float); ap.add_argument('--cost', type=float, default=0)
ap.add_argument('--title', default='Olive Terrace'); a = ap.parse_args()
REF = 978307200
random.seed(20)
now = datetime.datetime.now()
today = now.replace(hour=0, minute=0, second=0, microsecond=0)
breaks = []
for back in range(96, 0, -1):                       # a little over three months
    day = today - datetime.timedelta(days=back)
    n = random.choice([1, 2, 2, 3, 3, 3, 4, 4, 5]) if day.weekday() < 5 else random.choice([0, 1, 1, 2])
    for _ in range(n):
        breaks.append(day + datetime.timedelta(hours=random.uniform(8, 18)))
for h, m in [(10, 12), (13, 40), (16, 5)]:          # three so far today
    breaks.append(today + datetime.timedelta(hours=h, minutes=m))
breaks = sorted(b.timestamp() - REF for b in breaks)
data = {
    "lastUpdate": time.time() - REF, "costPer20": a.cost, "accentHue": 220, "breaks": breaks,
    "cigDesign": {"filterPercentage": 0.25, "title": a.title, "widthPercentage": 0.1, "glowPercentage": 0.1,
        "ash": {"red": 0.4, "green": 0.4, "blue": 0.4}, "filter": {"red": 1, "green": 0.8, "blue": 0.5},
        "body": {"red": 1, "green": 1, "blue": 1}, "glow": {"red": 1, "green": 0.24, "blue": 0},
        "background": {"red": 0.3, "green": 0.533, "blue": 1}}}
if a.lit is not None:
    data["breakStarted"] = time.time() - REF - a.lit
c = subprocess.check_output(['xcrun', 'simctl', 'get_app_container', a.udid, a.bundle, 'data'], text=True).strip()
os.makedirs(c + '/Documents', exist_ok=True)
json.dump(data, open(c + '/Documents/userData', 'w'))
print(f"seeded {len(breaks)} breaks, cost {a.cost}, lit={a.lit} -> {c}/Documents/userData")
