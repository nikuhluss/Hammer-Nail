#!/usr/bin/env python3
"""Headless pacing simulation for Hammer!.

The "after" economy is parsed from GameCatalog.swift and Phase3Catalog.swift, so
this script follows the shipped numbers. The "before" economy is the balance at
commit 1890c36. The rules mirror GameModel.swift and ActiveEventEngine.swift.

`Hammer + NailTests/PacingSimulationTests.swift` plays the same strategy against
the real GameModel. `--check` compares the two through SHARED_CHECKPOINTS.

Usage:
    python3 ci_scripts/pacing_sim.py            # before/after report
    python3 ci_scripts/pacing_sim.py --check    # exit 1 if pacing targets fail
"""

import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "Hammer + Nail"

JOB_IDS = ["picture", "fence", "birdhouse", "porch", "closet", "picnic", "kitchen",
           "deck", "shed", "treehouse", "barn", "tinyhouse", "cabin"]
HELPER_IDS = ["apprentice", "nailgun", "framing", "pneumatic", "crane"]
HANDLE_NAMES = ["Basic Grip", "Worn Grip", "Taped Grip", "Hickory Handle",
                "Fiberglass Shaft", "Shock-Absorbing", "Titanium Core"]
HELPER_NAMES = ["Apprentice", "Nail Gun", "Framing Crew", "Pneumatic Rig", "Crane Crew"]
SYN_NAMES = ["Apprentice Framing Boost", "Nail Gun Tap Assist", "Pneumatic Crane Boost"]
PERKS = ["discount", "toolbox", "lucky", "perfect", "offline"]
PERK_COSTS = {p: [1, 2, 3, 4, 5] for p in PERKS}
PERK_COSTS["toolbox"] = [1, 2, 3, 5, 8]

# Seconds at which these events happen in the Swift simulation of the real
# GameModel. The same numbers are pinned in PacingSimulationTests.swift.
SHARED_CHECKPOINTS = {"job3": 83, "job8": 810, "job12": 2317}

BEFORE = dict(
    growth=1.15,
    handles=[(1, 0), (2, 15), (4, 75), (8, 250), (16, 800), (35, 2500), (75, 10000)],
    helpers=[(50, 0.5), (200, 2.0), (1000, 10.0), (5000, 50.0), (25000, 250.0)],
    jobs=[(25, 30), (55, 55), (140, 110), (350, 250), (800, 600), (2000, 1600), (5000, 4500),
          (15000, 15000), (50000, 60000), (110000, 175000), (280000, 420000),
          (750000, 1000000), (2000000, 2500000)],
    wo=(100000.0, 80000.0, 1.35),
    milestones=[10, 25, 50],
    syn=[(750, {0: 5, 2: 1}), (1500, {1: 3}), (12000, {3: 2, 4: 1})],
    af=0.02, ta=0.12, pc=0.08,
    golden=(75.0, 140.0, 0.28, 0.55, 5.0, 20.0, 12.0),
    stages={}, wo_stages=0, stage_pct=0,
    bp_bonus=0.10, bp_div=100000.0,
    toolbox=[0, 50, 200, 1000, 5000, 25000], toolbox_grace=0,
    golden_gate=0,
)


def num(text):
    return float(text.replace("_", ""))


def load_after():
    cat = (SRC / "GameCatalog.swift").read_text()
    p3 = (SRC / "Phase3Catalog.swift").read_text()
    rev = (SRC / "ProgressionReveal.swift").read_text()

    def const(src, name):
        m = re.search(r"static let %s(?:: \w+)? = ([\d_.e]+)" % name, src)
        if not m:
            sys.exit("pacing_sim: could not find %s" % name)
        return num(m.group(1))

    handles = [(int(num(h)), int(num(c))) for h, c in
               re.findall(r"HandleDefinition\(id:.*?nailsPerHit: ([\d_]+), cost: ([\d_]+)", cat)]
    helpers = [(int(num(c)), num(r)) for c, r in
               re.findall(r"HelperDefinition\(id:.*?baseCost: ([\d_]+), nailsPerSecond: ([\d_.]+)", cat)]
    jobs = [(int(num(n)), int(num(r))) for n, r in
            re.findall(r"JobDefinition\(id:.*?nailsRequired: ([\d_]+), builderBucksReward: ([\d_]+)", cat)]
    block = re.search(r"jobStagePayments: \[String: Int\] = \[(.*?)\]", cat, re.S).group(1)
    stages = {JOB_IDS.index(k): int(v) for k, v in re.findall(r'"(\w+)": (\d+)', block)}
    syn = []
    for cost, pre in re.findall(r"cost: ([\d_]+),\s*prerequisites: \[(.*?)\]", p3, re.S):
        syn.append((int(num(cost)), {HELPER_IDS.index(h): int(n) for h, n in
                                     re.findall(r'helperID: "(\w+)", ownedRequired: (\d+)', pre)}))
    tb = re.search(r"func starterToolboxBuilderBucks.*?\n     \}", p3, re.S).group(0)
    toolbox = [0] + [int(num(v)) for v in re.findall(r"case \d: return ([\d_]+)", tb)]
    assert len(handles) == 7 and len(helpers) == 5 and len(jobs) == 13 and len(syn) == 3 and len(toolbox) == 6
    return dict(
        growth=const(cat, "helperCostGrowth"),
        handles=handles, helpers=helpers, jobs=jobs,
        wo=(const(cat, "workOrderBaseNails"), const(cat, "workOrderBaseReward"), const(cat, "workOrderGrowth")),
        milestones=[int(v) for v in re.findall(r"CrewMilestone\(ownedRequired: (\d+)", cat)],
        syn=syn,
        af=const(p3, "apprenticeFramingBonusPerApprentice"),
        ta=const(p3, "nailgunTapIdleFraction"),
        pc=const(p3, "pneumaticCraneBonusPerRig"),
        golden=tuple(const(p3, n) for n in [
            "goldenNailBaseMinInterval", "goldenNailBaseMaxInterval", "goldenNailBurstJobShare",
            "foremanRushChance", "foremanRushMultiplier", "foremanRushBaseDuration", "goldenNailCatchWindow"]),
        stages=stages,
        wo_stages=int(const(cat, "workOrderStagePayments")),
        stage_pct=int(const(cat, "stagePaymentPercent")),
        bp_bonus=const(cat, "blueprintBonusPerBlueprint"),
        bp_div=const(cat, "blueprintNailDivisor"),
        toolbox=toolbox,
        toolbox_grace=int(const(p3, "starterToolboxGraceJobs")),
        golden_gate=int(const(rev, "goldenNailUnlockJobIndex")),
    )


def rnd(x):
    """Swift's .rounded(): halves go away from zero."""
    return int(math.floor(x + 0.5))


class Sim:
    def __init__(self, c, tap=4.0, on=40, off=20, perfect=0.25, catch=True, max_t=4 * 3600):
        self.c, self.tap, self.on, self.off = c, tap, on, off
        self.perfect, self.catch, self.max_t = perfect, catch, max_t
        self.duty = on / (on + off)
        self.t = self.bb = self.ji = self.jp = self.ht = self.run = 0
        self.bp = self.tbp = self.reno = 0
        self.h, self.syn = [0] * 5, set()
        self.perks = {p: 0 for p in PERKS}
        self.rem = self.trem = self.prem = self.gacc = 0.0
        self.rush_until = -1.0
        self.next_g = self.interval(0.45)
        self.first, self.buys, self.renos, self.samples = {}, [], [], []
        self.tapn = self.idlen = 0
        self.costs = [[max(b, rnd(b * c["growth"] ** o)) for o in range(200)] for b, _ in c["helpers"]]
        self.cache = None

    # --- rules mirrored from GameModel / catalogs ---
    def interval(self, roll):
        lo, hi = self.c["golden"][:2]
        return (lo + (hi - lo) * roll) * max(0.55, 1 - 0.08 * self.perks["lucky"])

    def job(self, i=None):
        i = self.ji if i is None else i
        if i < 13:
            return self.c["jobs"][i]
        n, r, g = self.c["wo"]
        k = g ** (i - 13)
        return max(1, rnd(n * k)), max(1, rnd(r * k))

    def paid(self, i, progress):
        cnt = self.c["stages"].get(i, 0) if i < 13 else self.c["wo_stages"]
        if not cnt or progress <= 0:
            return 0
        n, r = self.job(i)
        return min(cnt, progress * (cnt + 1) // n) * ((r * self.c["stage_pct"] // 100) // cnt)

    def mult(self):
        return 1 + self.c["bp_bonus"] * self.tbp

    def idle(self, h=None, syn=None):
        h = self.h if h is None else h
        syn = self.syn if syn is None else syn
        total = 0.0
        for i, o in enumerate(h):
            if not o:
                continue
            m = 2.0 ** sum(1 for need in self.c["milestones"] if o >= need)
            r = o * self.c["helpers"][i][1] * m
            if i == 2 and 0 in syn:
                r *= 1 + h[0] * self.c["af"]
            if i == 4 and 2 in syn:
                r *= 1 + h[3] * self.c["pc"]
            total += r
        return total * self.mult()

    def assist(self, idle, syn=None):
        syn = self.syn if syn is None else syn
        return rnd(idle * self.c["ta"]) if 1 in syn else 0

    def hit(self, ht, rush=1.0):
        return max(1, rnd(self.c["handles"][ht][0] * self.mult() * rush))

    def pbonus(self, hit):
        return max(1, math.ceil(hit * (0.5 + 0.25 * self.perks["perfect"])))

    def prate(self):
        return min(1.0, self.perfect * (0.14 + 0.03 * self.perks["perfect"]) / 0.14)

    def hcost(self, i, o):
        return max(1, rnd(self.costs[i][o] * (1 - 0.05 * self.perks["discount"])))

    def blueprints(self):
        if self.ji < 13:
            return 0
        return max(1, 6 + (self.ji - 13) + int(math.floor(math.sqrt(self.run / self.c["bp_div"]))))

    def apply(self, amount, tapped):
        if amount <= 0:
            return
        self.run += amount
        if tapped:
            self.tapn += amount
        else:
            self.idlen += amount
        earned = 0
        while amount > 0:
            n, r = self.job()
            before = self.paid(self.ji, self.jp)
            step = min(amount, n - self.jp)
            amount -= step
            self.jp += step
            if self.jp >= n:
                earned += r - before
                self.first.setdefault("job%d" % self.ji, self.t)
                self.ji += 1
                self.jp = 0
            else:
                earned += self.paid(self.ji, self.jp) - before
        if earned:
            self.bb += earned
            self.buy()

    # --- strategy: best nails/sec gained per Builder Buck ---
    def value(self, h, syn, ht):
        i = self.idle(h, syn)
        hit = self.hit(ht)
        per = hit + self.prate() * self.pbonus(hit) + self.assist(i, syn)
        return i + per * self.tap * self.duty

    def options(self):
        cur = self.value(self.h, self.syn, self.ht)
        out = []
        if self.ht < 6:
            cost = self.c["handles"][self.ht + 1][1]
            out.append(((self.value(self.h, self.syn, self.ht + 1) - cur) / cost, cost, "handle", self.ht + 1))
        for i in range(5):
            cost = self.hcost(i, self.h[i])
            h = list(self.h)
            h[i] += 1
            score = (self.value(h, self.syn, self.ht) - cur) / cost
            nxt = next((m for m in self.c["milestones"] if m > self.h[i]), None)
            if nxt and nxt - self.h[i] > 1:
                total = sum(self.hcost(i, o) for o in range(self.h[i], nxt))
                h[i] = nxt
                score = max(score, (self.value(h, self.syn, self.ht) - cur) / total)
            out.append((score, cost, "helper", i))
        for k, (cost, pre) in enumerate(self.c["syn"]):
            if k in self.syn or any(self.h[i] < n for i, n in pre.items()):
                continue
            gain = self.value(self.h, self.syn | {k}, self.ht) - cur
            if k == 1:
                gain *= 1.5  # permanent and grows with the crew
            out.append((gain / cost, cost, "syn", k))
        out.sort(key=lambda o: (-o[0], o[1]))
        return out

    def buy(self):
        while True:
            opts = self.options()
            best = opts[0]
            if best[1] > self.bb:
                n, r = self.job()
                income = self.value(self.h, self.syn, self.ht) * r / n
                if (best[1] - self.bb) / max(1e-9, income) < 15:
                    return
                affordable = [o for o in opts if o[1] <= self.bb and o[0] >= best[0] * 0.25]
                if not affordable:
                    return
                best = affordable[0]
            _, cost, kind, i = best
            self.bb -= cost
            if kind == "handle":
                self.ht = i
            elif kind == "helper":
                self.h[i] += 1
            else:
                self.syn.add(i)
            self.first.setdefault("%s%d" % (kind, i), self.t)
            self.buys.append((self.t, kind, i, cost))
            self.cache = None

    def renovate(self):
        earned = self.blueprints()
        self.renos.append((self.t, earned, self.ji - 13))
        self.bp += earned
        self.tbp += earned
        self.reno += 1
        self.ji = self.jp = self.run = 0
        self.h, self.rem = [0] * 5, 0.0
        self.bb = self.c["toolbox"][self.perks["toolbox"]]
        while True:
            choices = [(PERK_COSTS[p][self.perks[p]], k, p) for k, p in enumerate(PERKS) if self.perks[p] < 5]
            if not choices:
                break
            cost, _, p = min(choices)
            if cost > self.bp:
                break
            self.bp -= cost
            self.perks[p] += 1
            rank = self.perks[p]
            if p == "toolbox" and self.c["toolbox_grace"] > 0:
                self.bb += self.c["toolbox"][rank] - self.c["toolbox"][rank - 1]
            self.first.setdefault("perk_%s%d" % (p, rank), self.t)
        self.cache = None
        self.buy()

    def play(self, runs=1, extra=0):
        g = self.c["golden"]
        stop = None
        while self.t < self.max_t:
            if self.cache is None:
                i = self.idle()
                self.cache = (i, self.assist(i))
            i, a = self.cache
            if self.t >= self.next_g and (self.ji >= self.c["golden_gate"] or self.reno):
                self.next_g = self.t + g[6] + self.interval(0.5)
                if self.catch:
                    self.gacc += g[3]
                    self.first.setdefault("golden", self.t)
                    if self.gacc >= 1 - 1e-9:
                        self.gacc -= 1
                        self.rush_until = self.t + g[5] + 4 * self.perks["lucky"]
                    else:
                        self.bb += max(5, rnd(self.job()[1] * g[2]))
                        self.buy()
            rush = g[4] if self.t < self.rush_until else 1.0
            self.rem += i * rush
            whole = int(self.rem)
            self.rem -= whole
            self.apply(whole, False)
            if (self.t % (self.on + self.off)) < self.on or i == 0:
                self.trem += self.tap
                taps = int(self.trem)
                self.trem -= taps
                hit = self.hit(self.ht, rush)
                self.prem += taps * self.prate()
                perfects = int(self.prem)
                self.prem -= perfects
                self.apply(taps * (hit + a) + perfects * self.pbonus(hit), True)
            if self.t % 60 == 59:
                self.samples.append((self.t + 1, self.tapn, self.idlen, i))
            self.t += 1
            if self.ji >= 13:
                if stop is None:
                    stop = self.t + extra
                if self.t >= stop:
                    self.renovate()
                    stop = None
                    if self.reno >= runs:
                        break
        return self


def fmt(t):
    if t is None:
        return "not bought"
    t = int(t)
    return "%d:%02d" % (t // 60, t % 60)


def gaps(s):
    end = s.renos[0][0]
    ts = [0] + sorted({b[0] for b in s.buys if b[0] < end - 1}) + [end]
    return [(b - a, a) for a, b in zip(ts, ts[1:])]


def longest_gaps(s):
    """Longest wait between purchases in the first 10 minutes and afterwards."""
    g = gaps(s)
    return (max((d for d, st in g if st < 600), default=0),
            max((d for d, st in g if st >= 600), default=0))


def tap_share(s, minute):
    """Share of nails from taps during the minute ending at `minute`."""
    _, a, b, _ = s.samples[minute - 1]
    if minute > 1:
        _, pa, pb, _ = s.samples[minute - 2]
        a, b = a - pa, b - pb
    return a / max(1, a + b)


def report():
    after = load_after()
    b, a = Sim(BEFORE).play(runs=3), Sim(after).play(runs=3)

    def row(label, key):
        print("| %s | %s | %s |" % (label, fmt(b.first.get(key)), fmt(a.first.get(key))))

    print("| Milestone | Before | After |\n|---|---|---|")
    for i, j in enumerate(JOB_IDS):
        row("Job %d: %s" % (i + 1, j), "job%d" % i)
    for i in range(1, 7):
        row(HANDLE_NAMES[i], "handle%d" % i)
    for i in range(5):
        row("First " + HELPER_NAMES[i], "helper%d" % i)
    for i in range(3):
        row(SYN_NAMES[i], "syn%d" % i)
    row("First Golden Nail", "golden")
    for p in PERKS:
        for r in (1, 2, 3):
            row("Perk %s rank %d" % (p, r), "perk_%s%d" % (p, r))

    for name, c, s in (("BEFORE", BEFORE, b), ("AFTER", after, a)):
        print("\n##", name)
        print("renovations (t, blueprints, work orders):", s.renos)
        durs = [s.first["job%d" % i] - (s.first["job%d" % (i - 1)] if i else 0) for i in range(13)]
        print("job durations:", durs)
        g = gaps(s)
        end = s.renos[0][0]
        print("purchases:", sum(1 for x in s.buys if x[0] < end - 1), "moments:", len(g) - 1)
        for lo, hi in ((0, 120), (120, 600), (600, 10 ** 9)):
            seg = [d for d, st in g if lo <= st < hi]
            if seg:
                seg.sort()
                print("gaps from %ds: median %d mean %.0f max %d" % (lo, seg[len(seg) // 2], sum(seg) / len(seg), seg[-1]))
        print("longest gap first 10 min / after:", longest_gaps(s))
        print("longest gaps:", sorted(g, reverse=True)[:5])
        print("tap share:", " ".join("%d:%d%%" % (m, round(100 * tap_share(s, m)))
                                     for m in range(1, end // 60 + 1)))
        for extra in (300, 600, 1200):
            e = Sim(c).play(extra=extra)
            print("wait %d min after cabin: +%d blueprints, %d work orders" % (extra // 60, e.renos[0][1], e.renos[0][2]))
        for label, kw in (("3 taps/s", dict(tap=3)), ("5 taps/s", dict(tap=5)),
                          ("15s on / 45s off", dict(on=15, off=45)), ("no Golden Nails", dict(catch=False)),
                          ("nonstop hold 10/s", dict(tap=10, off=0, perfect=0))):
            v = Sim(c, **kw).play()
            print("%s: %s, longest gaps %s" % (label, fmt(v.renos[0][0]), longest_gaps(v)))


def check():
    c = load_after()
    s = Sim(c).play(runs=2)
    first, second = s.renos[0][0], s.renos[1][0] - s.renos[0][0]
    failures = []

    def expect(ok, msg):
        if not ok:
            failures.append(msg)

    expect(30 * 60 <= first <= 60 * 60, "first renovation at %s" % fmt(first))
    expect(s.renos[0][1] >= 10, "first renovation pays %d" % s.renos[0][1])
    expect(second < first * 0.6, "second run too slow: %s" % fmt(second))
    expect(s.first.get("helper0", 1e9) <= 90, "first helper too late")
    early, late = longest_gaps(s)
    expect(early < 90, "purchase gap of %ds in the first 10 minutes" % early)
    expect(late < 180, "purchase gap of %ds after 10 minutes" % late)
    expect(all(new[0] <= old[0] and new[1] >= old[1] for new, old in zip(c["helpers"], BEFORE["helpers"])),
           "a helper got weaker or pricier")
    expect(all(new[1] >= old[1] for new, old in zip(c["jobs"], BEFORE["jobs"])), "a job reward dropped")
    for key, swift in SHARED_CHECKPOINTS.items():
        expect(abs(s.first[key] - swift) <= max(5, swift * 0.1),
               "%s drifted from the Swift simulation: %d vs %d" % (key, s.first[key], swift))
    for f in failures:
        print("pacing check failed:", f)
    if not failures:
        print("pacing check passed (first renovation %s)" % fmt(first))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(check() if "--check" in sys.argv else report())
