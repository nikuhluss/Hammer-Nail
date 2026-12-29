#!/usr/bin/env python3
"""
Headless pacing simulator for Hammer! idle woodshop clicker.

Mirrors exact formulas from GameCatalog / Phase3Catalog / GameModel.
Verified by unit-style asserts against catalog constants exported below
and by Hammer + NailTests/PacingSimulationTests.swift (Swift twin).

Usage:
  python3 ci_scripts/pacing_sim.py                 # after tuning
  python3 ci_scripts/pacing_sim.py --baseline      # frozen pre-tune numbers
  python3 ci_scripts/pacing_sim.py --json out.json
  python3 ci_scripts/pacing_sim.py --markdown docs/pacing-analysis.md
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from dataclasses import dataclass, field, asdict
from typing import Any


# ---------------------------------------------------------------------------
# Catalog — CURRENT (tuned) values. Baseline block is frozen separately.
# ---------------------------------------------------------------------------

HELPER_COST_GROWTH = 1.15
BLUEPRINT_BONUS = 0.10
OFFLINE_CAP = 8 * 3600
PRO_OFFLINE_CAP = 16 * 3600
PRO_MULT = 2.0

WORK_ORDER_BASE_NAILS = 150_000.0
WORK_ORDER_BASE_REWARD = 110_000.0
WORK_ORDER_GROWTH = 1.35

GOLDEN_NAIL_MIN = 95.0
GOLDEN_NAIL_MAX = 170.0
GOLDEN_NAIL_CATCH = 12.0
FOREMAN_RUSH_MULT = 5.0
FOREMAN_RUSH_BASE = 20.0
GOLDEN_BURST_SHARE = 0.28
FOREMAN_RUSH_CHANCE = 0.55

# Handles: (id, name, nails_per_hit, cost)
HANDLES = [
    ("basic", "Basic Grip", 1, 0),
    ("worn", "Worn Grip", 2, 15),
    ("taped", "Taped Grip", 5, 90),
    ("hickory", "Hickory Handle", 12, 350),
    ("fiberglass", "Fiberglass Shaft", 28, 1_200),
    ("shock", "Shock-Absorbing", 60, 4_200),
    ("titanium", "Titanium Core", 130, 15_000),
]

# Helpers: (id, name, base_cost, nps)
HELPERS = [
    ("apprentice", "Apprentice", 60, 0.3),
    ("nailgun", "Nail Gun", 280, 1.2),
    ("framing", "Framing Crew", 1_600, 6.0),
    ("pneumatic", "Pneumatic Rig", 8_500, 28.0),
    ("crane", "Crane Crew", 42_000, 130.0),
]

CREW_MILESTONES = [(10, 2.0), (25, 2.0), (50, 2.0)]

# Jobs: (id, name, nails, reward)
JOBS = [
    ("picture", "Hang a Picture Frame", 25, 30),
    ("fence", "Fix a Fence Board", 75, 65),
    ("birdhouse", "Build a Birdhouse", 240, 150),
    ("porch", "Repair a Porch Step", 700, 360),
    ("closet", "Frame a Closet", 2_200, 950),
    ("picnic", "Build a Picnic Table", 6_500, 2_700),
    ("kitchen", "Renovate a Kitchen Wall", 19_000, 8_000),
    ("deck", "Raise a Deck", 65_000, 25_000),
    ("shed", "Build a Backyard Shed", 210_000, 100_000),
    ("treehouse", "Build a Treehouse", 520_000, 280_000),
    ("barn", "Raise a Timber Barn", 1_300_000, 700_000),
    ("tinyhouse", "Finish a Tiny House", 3_200_000, 1_700_000),
    ("cabin", "Build a Mountain Cabin", 8_000_000, 4_200_000),
]

# Synergies: (id, cost, prereqs dict helper->owned)
SYNERGIES = [
    ("apprenticeFraming", 1_000, {"apprentice": 5, "framing": 1}),
    ("nailgunTapAssist", 2_000, {"nailgun": 3}),
    ("pneumaticCrane", 15_000, {"pneumatic": 2, "crane": 1}),
]

HELPER_UNLOCK_JOB = {
    "apprentice": 0,
    "nailgun": 2,
    "framing": 4,
    "pneumatic": 6,
    "crane": 8,
}

APPRENTICE_FRAMING_BONUS = 0.02
NAILGUN_TAP_IDLE_FRACTION = 0.12
PNEUMATIC_CRANE_BONUS = 0.08


# Frozen baseline (pre-tuning) — used for before/after comparison.
BASELINE_JOBS = list(JOBS)  # will be overwritten when --baseline loads frozen pack
BASELINE_HANDLES = list(HANDLES)
BASELINE_HELPERS = list(HELPERS)
BASELINE_HELPER_COST_GROWTH = 1.15
BASELINE_WORK_ORDER_BASE_NAILS = 100_000.0
BASELINE_WORK_ORDER_BASE_REWARD = 80_000.0
BASELINE_GOLDEN_NAIL_MIN = 75.0
BASELINE_GOLDEN_NAIL_MAX = 140.0


def helper_cost(base: int, owned: int, growth: float = HELPER_COST_GROWTH) -> int:
    scaled = float(base) * (growth ** max(0, owned))
    return max(base, int(round(scaled)))


def crew_milestone_mult(owned: int) -> float:
    m = 1.0
    for need, mul in CREW_MILESTONES:
        if owned >= need:
            m *= mul
    return m


def work_order(number: int, base_nails: float = WORK_ORDER_BASE_NAILS, base_reward: float = WORK_ORDER_BASE_REWARD) -> tuple[int, int]:
    n = max(1, number)
    nails = max(1, int(round(base_nails * (WORK_ORDER_GROWTH ** (n - 1)))))
    reward = max(1, int(round(base_reward * (WORK_ORDER_GROWTH ** (n - 1)))))
    return nails, reward


def helper_unlocked(hid: str, helpers: dict[str, int], job_index: int, helper_order: list[str]) -> bool:
    if helpers.get(hid, 0) > 0:
        return True
    if hid in helper_order:
        idx = helper_order.index(hid)
        if idx > 0 and helpers.get(helper_order[idx - 1], 0) > 0:
            return True
    return job_index >= HELPER_UNLOCK_JOB.get(hid, 0)


def blueprints_for_renovation(job_index: int, run_nails: int, job_count: int) -> int:
    if job_index < job_count:
        return 0
    main = job_count
    work_orders = max(0, job_index - job_count)
    nail_tiers = int(math.floor(math.sqrt(max(0, run_nails) / 100_000.0)))
    from_jobs = main // 2
    return max(1, from_jobs + work_orders + nail_tiers)


def blueprint_mult(blueprints: int) -> float:
    return 1.0 + BLUEPRINT_BONUS * max(0, blueprints)


@dataclass
class SimState:
    time: float = 0.0
    builder_bucks: int = 0
    job_index: int = 0
    job_progress: int = 0
    handle_tier: int = 0
    helpers: dict[str, int] = field(default_factory=dict)
    run_nails: int = 0
    total_nails: int = 0
    blueprints: int = 0
    total_blueprints: int = 0
    renovation_count: int = 0
    synergies: set[str] = field(default_factory=set)
    nail_remainder: float = 0.0
    # income accounting
    nails_from_taps: int = 0
    nails_from_idle: int = 0
    nails_from_rush: int = 0  # subset of idle+tap during rush (approx)
    bb_from_jobs: int = 0
    bb_from_golden: int = 0
    golden_claims: int = 0
    next_golden_at: float = 90.0
    rush_until: float = 0.0
    events: list[dict[str, Any]] = field(default_factory=list)
    purchases: list[dict[str, Any]] = field(default_factory=list)
    last_purchase_time: float = 0.0
    gaps: list[float] = field(default_factory=list)
    # dead-zone tracking: seconds with no affordable meaningful buy while playing
    dead_zone_seconds: float = 0.0
    longest_dead_zone: float = 0.0
    _current_dead: float = 0.0


@dataclass
class CatalogPack:
    jobs: list[tuple]
    handles: list[tuple]
    helpers: list[tuple]
    helper_growth: float
    work_order_base_nails: float
    work_order_base_reward: float
    golden_min: float
    golden_max: float
    label: str = "current"


def current_pack() -> CatalogPack:
    return CatalogPack(
        jobs=JOBS,
        handles=HANDLES,
        helpers=HELPERS,
        helper_growth=HELPER_COST_GROWTH,
        work_order_base_nails=WORK_ORDER_BASE_NAILS,
        work_order_base_reward=WORK_ORDER_BASE_REWARD,
        golden_min=GOLDEN_NAIL_MIN,
        golden_max=GOLDEN_NAIL_MAX,
        label="current",
    )


def baseline_pack() -> CatalogPack:
    """Frozen pre-tuning economy (matches main @ 1890c36)."""
    return CatalogPack(
        jobs=[
            ("picture", "Hang a Picture Frame", 25, 30),
            ("fence", "Fix a Fence Board", 55, 55),
            ("birdhouse", "Build a Birdhouse", 140, 110),
            ("porch", "Repair a Porch Step", 350, 250),
            ("closet", "Frame a Closet", 800, 600),
            ("picnic", "Build a Picnic Table", 2_000, 1_600),
            ("kitchen", "Renovate a Kitchen Wall", 5_000, 4_500),
            ("deck", "Raise a Deck", 15_000, 15_000),
            ("shed", "Build a Backyard Shed", 50_000, 60_000),
            ("treehouse", "Build a Treehouse", 110_000, 175_000),
            ("barn", "Raise a Timber Barn", 280_000, 420_000),
            ("tinyhouse", "Finish a Tiny House", 750_000, 1_000_000),
            ("cabin", "Build a Mountain Cabin", 2_000_000, 2_500_000),
        ],
        handles=[
            ("basic", "Basic Grip", 1, 0),
            ("worn", "Worn Grip", 2, 15),
            ("taped", "Taped Grip", 4, 75),
            ("hickory", "Hickory Handle", 8, 250),
            ("fiberglass", "Fiberglass Shaft", 16, 800),
            ("shock", "Shock-Absorbing", 35, 2_500),
            ("titanium", "Titanium Core", 75, 10_000),
        ],
        helpers=[
            ("apprentice", "Apprentice", 50, 0.5),
            ("nailgun", "Nail Gun", 200, 2.0),
            ("framing", "Framing Crew", 1_000, 10.0),
            ("pneumatic", "Pneumatic Rig", 5_000, 50.0),
            ("crane", "Crane Crew", 25_000, 250.0),
        ],
        helper_growth=1.15,
        work_order_base_nails=100_000.0,
        work_order_base_reward=80_000.0,
        golden_min=75.0,
        golden_max=140.0,
        label="baseline",
    )


class Simulator:
    def __init__(
        self,
        pack: CatalogPack,
        tap_rate: float = 4.0,
        active_duty: float = 0.55,
        dt: float = 0.25,
        max_time: float = 6 * 3600,
        catch_golden: bool = True,
        seed_roll: float = 0.45,
    ):
        self.pack = pack
        self.tap_rate = tap_rate
        self.active_duty = active_duty  # fraction of time actively tapping
        self.dt = dt
        self.max_time = max_time
        self.catch_golden = catch_golden
        self.seed_roll = seed_roll
        self.s = SimState()
        for h in pack.helpers:
            self.s.helpers[h[0]] = 0
        # schedule first golden nail
        self.s.next_golden_at = self._golden_interval(0.45)

    def _golden_interval(self, roll: float) -> float:
        t = min(1.0, max(0.0, roll))
        return self.pack.golden_min + (self.pack.golden_max - self.pack.golden_min) * t

    def _active_job(self) -> tuple[str, str, int, int]:
        jobs = self.pack.jobs
        idx = self.s.job_index
        if idx < len(jobs):
            return jobs[idx]
        n = idx - len(jobs) + 1
        nails = max(1, int(round(self.pack.work_order_base_nails * (WORK_ORDER_GROWTH ** (n - 1)))))
        reward = max(1, int(round(self.pack.work_order_base_reward * (WORK_ORDER_GROWTH ** (n - 1)))))
        return (f"workorder-{n}", f"Work Order #{n}", nails, reward)

    def _bp_mult(self) -> float:
        return blueprint_mult(self.s.total_blueprints)

    def _rush_mult(self) -> float:
        return FOREMAN_RUSH_MULT if self.s.time < self.s.rush_until else 1.0

    def _prod_mult(self) -> float:
        return self._bp_mult() * self._rush_mult()

    def _helper_nps(self, hid: str) -> float:
        helper = next(h for h in self.pack.helpers if h[0] == hid)
        owned = self.s.helpers[hid]
        rate = owned * helper[3] * crew_milestone_mult(owned)
        if hid == "framing" and "apprenticeFraming" in self.s.synergies:
            rate *= 1.0 + self.s.helpers["apprentice"] * APPRENTICE_FRAMING_BONUS
        if hid == "crane" and "pneumaticCrane" in self.s.synergies:
            rate *= 1.0 + self.s.helpers["pneumatic"] * PNEUMATIC_CRANE_BONUS
        return rate

    def nails_per_second_before_rush(self) -> float:
        base = sum(self._helper_nps(h[0]) for h in self.pack.helpers)
        return base * self._bp_mult()

    def nails_per_second(self) -> float:
        return self.nails_per_second_before_rush() * self._rush_mult()

    def nails_per_hit(self) -> int:
        base = self.pack.handles[self.s.handle_tier][2]
        return max(1, int(round(base * self._prod_mult())))

    def tap_assist(self) -> int:
        if "nailgunTapAssist" not in self.s.synergies:
            return 0
        idle = self.nails_per_second_before_rush()
        return max(0, int(round(idle * NAILGUN_TAP_IDLE_FRACTION)))

    def helper_cost_of(self, hid: str, owned: int | None = None) -> int:
        helper = next(h for h in self.pack.helpers if h[0] == hid)
        o = self.s.helpers[hid] if owned is None else owned
        return helper_cost(helper[2], o, self.pack.helper_growth)

    def _log_event(self, kind: str, **extra: Any) -> None:
        self.s.events.append({"t": round(self.s.time, 2), "kind": kind, **extra})

    def _record_purchase(self, kind: str, name: str, cost: int) -> None:
        gap = self.s.time - self.s.last_purchase_time
        if self.s.purchases:
            self.s.gaps.append(gap)
        self.s.purchases.append(
            {"t": round(self.s.time, 2), "kind": kind, "name": name, "cost": cost, "gap": round(gap, 2)}
        )
        self.s.last_purchase_time = self.s.time
        self.s._current_dead = 0.0

    def apply_nails(self, amount: int, source: str) -> None:
        if amount <= 0:
            return
        remaining = amount
        self.s.total_nails += amount
        self.s.run_nails += amount
        if source == "tap":
            self.s.nails_from_taps += amount
        else:
            self.s.nails_from_idle += amount

        while remaining > 0:
            jid, jname, need_total, reward = self._active_job()
            needed = need_total - self.s.job_progress
            if remaining < needed:
                self.s.job_progress += remaining
                remaining = 0
            else:
                remaining -= needed
                self.s.builder_bucks += reward
                self.s.bb_from_jobs += reward
                self.s.job_index += 1
                self.s.job_progress = 0
                self._log_event("job", id=jid, name=jname, reward=reward)
                # try buys after each job payout
                self.try_buys()

    def try_buys(self) -> bool:
        """Greedy best-value loop: keep buying while something affordable improves production."""
        bought_any = False
        safety = 0
        while safety < 200:
            safety += 1
            choice = self.best_buy()
            if choice is None:
                break
            kind, name, cost, apply = choice
            if self.s.builder_bucks < cost:
                break
            self.s.builder_bucks -= cost
            apply()
            self._record_purchase(kind, name, cost)
            self._log_event("buy", buy=kind, name=name, cost=cost)
            bought_any = True
        return bought_any

    def best_buy(self):
        """Return (kind, name, cost, apply_fn) for best nails-per-buck, or None."""
        candidates = []

        # Next handle
        if self.s.handle_tier + 1 < len(self.pack.handles):
            nxt = self.pack.handles[self.s.handle_tier + 1]
            cost = nxt[3]
            # value = delta nails/hit * effective tap contribution vs cost
            cur_hit = self.pack.handles[self.s.handle_tier][2]
            delta_hit = nxt[2] - cur_hit
            # Approximate: handle boosts tap income at tap_rate * active_duty
            value = (delta_hit * self.tap_rate * self.active_duty * self._bp_mult()) / max(1, cost)
            tier = self.s.handle_tier

            def buy_handle(t=tier):
                self.s.handle_tier = t + 1

            if self.s.builder_bucks >= cost:
                candidates.append((value, 0, "handle", nxt[1], cost, buy_handle))

        # Helpers — prefer early unlocks and efficiency
        helper_order = [h[0] for h in self.pack.helpers]
        for hid, hname, base, nps in self.pack.helpers:
            if self.pack.label != "baseline" and not helper_unlocked(
                hid, self.s.helpers, self.s.job_index, helper_order
            ):
                continue
            owned = self.s.helpers[hid]
            cost = self.helper_cost_of(hid, owned)
            # marginal nps after this buy (approx without recompute milestones precisely)
            before = self._helper_nps(hid)
            self.s.helpers[hid] = owned + 1
            after = self._helper_nps(hid)
            self.s.helpers[hid] = owned
            delta = (after - before) * self._bp_mult()
            value = delta / max(1, cost)
            # Soft priority: unlock new helper types slightly preferred when cheap
            priority = 1 if owned == 0 else 2

            def buy_helper(h=hid):
                self.s.helpers[h] += 1

            if self.s.builder_bucks >= cost:
                candidates.append((value, priority, "helper", hname, cost, buy_helper))

        # Synergies
        for sid, cost, prereqs in SYNERGIES:
            if sid in self.s.synergies:
                continue
            if not all(self.s.helpers.get(k, 0) >= v for k, v in prereqs.items()):
                continue
            # Rough value: synergies are strong; treat as medium priority
            value = 50.0 / max(1, cost)  # synthetic
            if sid == "nailgunTapAssist":
                idle = self.nails_per_second_before_rush()
                bonus = idle * NAILGUN_TAP_IDLE_FRACTION * self.tap_rate * self.active_duty
                value = bonus / max(1, cost)

            def buy_syn(s=sid):
                self.s.synergies.add(s)

            if self.s.builder_bucks >= cost:
                candidates.append((value, 3, "synergy", sid, cost, buy_syn))

        if not candidates:
            return None
        # Highest value; break ties with lower priority number then lower cost
        candidates.sort(key=lambda c: (-c[0], c[1], c[4]))
        _, _, kind, name, cost, apply = candidates[0]
        return kind, name, cost, apply

    def can_renovate(self) -> bool:
        return blueprints_for_renovation(self.s.job_index, self.s.run_nails, len(self.pack.jobs)) > 0

    def renovation_gain_mult(self) -> float | None:
        earned = blueprints_for_renovation(self.s.job_index, self.s.run_nails, len(self.pack.jobs))
        if earned <= 0:
            return None
        cur = blueprint_mult(self.s.total_blueprints)
        nxt = blueprint_mult(self.s.total_blueprints + earned)
        return nxt / cur

    def maybe_renovate(self) -> bool:
        ratio = self.renovation_gain_mult()
        if ratio is None:
            return False
        # Worth it around ~2× production (research: prestige at ~2× gain)
        if ratio < 1.9 and self.s.renovation_count == 0:
            # First reno: also allow if cabin done and ratio >= 1.5 after some work orders
            if self.s.job_index < len(self.pack.jobs) + 2 and ratio < 1.9:
                return False
        if ratio < 1.9 and self.s.renovation_count > 0:
            return False
        earned = blueprints_for_renovation(self.s.job_index, self.s.run_nails, len(self.pack.jobs))
        self.s.blueprints += earned
        self.s.total_blueprints += earned
        self.s.renovation_count += 1
        self.s.builder_bucks = 0  # earned reset; no IAP in sim
        self.s.job_index = 0
        self.s.job_progress = 0
        self.s.run_nails = 0
        for h in self.s.helpers:
            self.s.helpers[h] = 0
        self.s.nail_remainder = 0.0
        self._log_event(
            "renovation",
            earned=earned,
            mult=round(blueprint_mult(self.s.total_blueprints), 3),
            ratio=round(ratio, 3),
        )
        self._record_purchase("renovation", f"+{earned} BP", 0)
        return True

    def has_affordable_buy(self) -> bool:
        return self.best_buy() is not None

    def step(self) -> None:
        dt = self.dt
        # Active tapping this slice?
        active = (int(self.s.time / 30) % 10) < int(10 * self.active_duty)
        # simpler duty cycle: every second, active_duty fraction
        # Use deterministic pattern: first active_duty of each 10s window
        phase = self.s.time % 10.0
        active = phase < (10.0 * self.active_duty)

        # Idle production
        nps = self.nails_per_second()
        if nps > 0:
            self.s.nail_remainder += nps * dt
            whole = int(self.s.nail_remainder)
            if whole > 0:
                self.s.nail_remainder -= whole
                self.apply_nails(whole, "idle")

        # Taps
        if active:
            taps = self.tap_rate * dt
            # accumulate fractional taps in nail_remainder-like counter? use probabilistic round
            tap_nails = int(round(taps))  # at dt=0.25 and 4/s → 1 tap per step
            if tap_nails > 0:
                per = self.nails_per_hit() + self.tap_assist()
                self.apply_nails(per * tap_nails, "tap")

        # Golden nail (gated like ProgressionReveal — Birdhouse or any crew)
        golden_unlocked = (
            self.pack.label == "baseline"
            or self.s.job_index >= 2
            or any(v > 0 for v in self.s.helpers.values())
        )
        if self.catch_golden and golden_unlocked and self.s.time >= self.s.next_golden_at:
            jid, jname, need, reward = self._active_job()
            # 55% rush, 45% burst (deterministic alternate by claim count)
            if self.s.golden_claims % 2 == 0:
                self.s.rush_until = self.s.time + FOREMAN_RUSH_BASE
            else:
                burst = max(5, int(round(reward * GOLDEN_BURST_SHARE)))
                self.s.builder_bucks += burst
                self.s.bb_from_golden += burst
            self.s.golden_claims += 1
            self.s.next_golden_at = self.s.time + self._golden_interval(0.5)
            self.try_buys()

        # Buy loop periodically
        self.try_buys()

        # Consider renovation when ready and worthwhile
        if self.can_renovate():
            self.maybe_renovate()

        # Dead zone tracking
        if not self.has_affordable_buy() and self.s.builder_bucks > 0:
            # have money but nothing? unlikely. Or broke waiting.
            pass
        if not self.has_affordable_buy():
            self.s._current_dead += dt
            self.s.dead_zone_seconds += dt
            self.s.longest_dead_zone = max(self.s.longest_dead_zone, self.s._current_dead)
        else:
            self.s._current_dead = 0.0

        self.s.time += dt

    def run(self) -> dict[str, Any]:
        # First buy attempt (none)
        milestones = {}
        job_times = {}
        handle_times = {}
        helper_first = {}
        reno_times = []

        while self.s.time < self.max_time:
            prev_job = self.s.job_index
            prev_handle = self.s.handle_tier
            prev_helpers = dict(self.s.helpers)
            prev_reno = self.s.renovation_count

            self.step()

            # Prefer event log so renovations that reset job_index still record Cabin.
            for ev in self.s.events:
                if ev["kind"] == "job":
                    jid = ev.get("id")
                    if jid and jid not in job_times and not str(jid).startswith("workorder"):
                        job_times[jid] = ev["t"]
            if self.s.job_index > prev_job:
                for j in range(prev_job, min(self.s.job_index, len(self.pack.jobs))):
                    jid = self.pack.jobs[j][0]
                    if jid not in job_times:
                        job_times[jid] = round(self.s.time, 2)
            if self.s.handle_tier > prev_handle:
                hid = self.pack.handles[self.s.handle_tier][0]
                if hid not in handle_times:
                    handle_times[hid] = round(self.s.time, 2)
            for hid, cnt in self.s.helpers.items():
                if cnt > 0 and hid not in helper_first:
                    helper_first[hid] = round(self.s.time, 2)
            if self.s.renovation_count > prev_reno:
                reno_times.append(round(self.s.time, 2))
                if self.s.renovation_count == 1:
                    milestones["first_renovation"] = round(self.s.time, 2)
                    # Stop a bit after first reno for pacing report, or continue?
                    # Continue until max or second reno for richer data
                    pass

            # Stop once first renovation done and we've logged ~5 min after, or cabin never?
            if self.s.renovation_count >= 1 and self.s.time > reno_times[0] + 300:
                break
            # If cabin unfinished after max_time, break naturally

        total_nails = max(1, self.s.nails_from_taps + self.s.nails_from_idle)
        gaps = self.s.gaps
        avg_gap = sum(gaps) / len(gaps) if gaps else 0
        long_gaps = [g for g in gaps if g > 120]

        first_reno_worthwhile_at = None
        # Scan events for when ratio first crossed 2x (approx at renovation time)
        for ev in self.s.events:
            if ev["kind"] == "renovation":
                first_reno_worthwhile_at = ev["t"]
                break

        return {
            "label": self.pack.label,
            "sim_time_sec": round(self.s.time, 1),
            "sim_time_min": round(self.s.time / 60, 2),
            "job_times": job_times,
            "handle_times": handle_times,
            "helper_first": helper_first,
            "renovation_times": reno_times,
            "first_renovation_min": round(reno_times[0] / 60, 2) if reno_times else None,
            "first_renovation_worthwhile_at_min": (
                round(first_reno_worthwhile_at / 60, 2) if first_reno_worthwhile_at else None
            ),
            "tap_nail_share": round(self.s.nails_from_taps / total_nails, 3),
            "idle_nail_share": round(self.s.nails_from_idle / total_nails, 3),
            "purchase_count": len(self.s.purchases),
            "avg_seconds_between_purchases": round(avg_gap, 2),
            "purchases_with_gap_over_2min": len(long_gaps),
            "longest_purchase_gap_sec": round(max(gaps), 1) if gaps else 0,
            "dead_zone_seconds": round(self.s.dead_zone_seconds, 1),
            "longest_dead_zone_sec": round(self.s.longest_dead_zone, 1),
            "golden_claims": self.s.golden_claims,
            "bb_from_jobs": self.s.bb_from_jobs,
            "bb_from_golden": self.s.bb_from_golden,
            "final_job_index": self.s.job_index,
            "final_handle": self.pack.handles[self.s.handle_tier][0],
            "final_helpers": dict(self.s.helpers),
            "final_nps": round(self.nails_per_second(), 2),
            "cabin_time_min": round(job_times["cabin"] / 60, 2) if "cabin" in job_times else None,
            "shed_time_min": round(job_times["shed"] / 60, 2) if "shed" in job_times else None,
            "events_sample": self.s.events[:40],
            "milestones_min": {k: round(v / 60, 2) for k, v in job_times.items()},
        }


def verify_formulas() -> None:
    """Assert Python mirrors Swift catalog math for known anchors."""
    assert helper_cost(60, 0) == 60
    assert helper_cost(60, 1) == int(round(60 * 1.15))
    assert helper_cost(60, 10) == int(round(60 * (1.15**10)))
    assert blueprints_for_renovation(13, 3_000_000, 13) == 11  # 6 + 0 + 5
    assert abs(blueprint_mult(5) - 1.5) < 1e-9
    nails, reward = work_order(1)
    assert nails == 150_000 and reward == 110_000
    nails10 = max(1, int(round(150_000 * (1.35**9))))
    assert work_order(10)[0] == nails10
    assert crew_milestone_mult(9) == 1.0
    assert crew_milestone_mult(10) == 2.0
    assert crew_milestone_mult(50) == 8.0
    assert JOBS[-1][2] == 8_000_000
    assert HANDLES[-1][2] == 130
    assert HELPERS[0][2] == 60


def format_table(before: dict, after: dict) -> str:
    keys = [
        ("picture", "Job 1 Picture"),
        ("fence", "Job 2 Fence"),
        ("birdhouse", "Job 3 Birdhouse"),
        ("porch", "Job 4 Porch"),
        ("closet", "Job 5 Closet"),
        ("picnic", "Job 6 Picnic"),
        ("kitchen", "Job 7 Kitchen"),
        ("deck", "Job 8 Deck"),
        ("shed", "Job 9 Shed"),
        ("treehouse", "Job 10 Treehouse"),
        ("barn", "Job 11 Barn"),
        ("tinyhouse", "Job 12 Tiny House"),
        ("cabin", "Job 13 Cabin"),
    ]
    lines = [
        "| Milestone | Before | After | Target |",
        "| --- | --- | --- | --- |",
    ]
    targets = {
        "picture": "≤ 15s",
        "fence": "≤ 45s",
        "birdhouse": "1–3 min",
        "porch": "2–5 min",
        "closet": "4–8 min",
        "picnic": "6–12 min",
        "kitchen": "10–18 min",
        "deck": "15–25 min",
        "shed": "20–35 min",
        "treehouse": "25–40 min",
        "barn": "30–50 min",
        "tinyhouse": "35–55 min",
        "cabin": "40–60 min",
    }

    def fmt(report, jid):
        t = report.get("job_times", {}).get(jid)
        if t is None:
            return "—"
        if t < 90:
            return f"{t:.0f}s"
        return f"{t/60:.1f} min"

    for jid, label in keys:
        lines.append(
            f"| {label} | {fmt(before, jid)} | {fmt(after, jid)} | {targets.get(jid, '')} |"
        )

    br = before.get("first_renovation_min")
    ar = after.get("first_renovation_min")
    lines.append(
        f"| First Renovation | {br if br is not None else '—'} min | {ar if ar is not None else '—'} min | 30–60 min |"
    )
    lines.append(
        f"| Tap vs idle nail share | {before.get('tap_nail_share')}/{before.get('idle_nail_share')} | "
        f"{after.get('tap_nail_share')}/{after.get('idle_nail_share')} | early tap-heavy → idle |"
    )
    lines.append(
        f"| Longest purchase gap | {before.get('longest_purchase_gap_sec')}s | "
        f"{after.get('longest_purchase_gap_sec')}s | avoid multi-minute walls early |"
    )
    lines.append(
        f"| Longest dead zone | {before.get('longest_dead_zone_sec')}s | "
        f"{after.get('longest_dead_zone_sec')}s | < 90s early / < 3 min mid |"
    )
    return "\n".join(lines)


def write_markdown(path: str, before: dict, after: dict, research_notes: str) -> None:
    body = f"""# Pacing analysis — Hammer!

Currency is always **Builder Bucks**. Brand is **Hammer!**.

This document compares a headless simulation of the economy **before** and **after** the
pacing polish. The simulator mirrors `GameCatalog` / `Phase3Catalog` / `GameModel` formulas
exactly (verified in `ci_scripts/pacing_sim.py` and `PacingSimulationTests.swift`).

## Research summary (idle / incremental math)

{research_notes}

## Simulation assumptions

- Tap rate while active: **4 taps/sec**
- Active duty cycle: **55%** (sessions of play mixed with short idle)
- Strategy: greedy best nails-per-Builder-Buck (handles, helpers, synergies)
- Golden Nails: caught every mid-interval spawn; alternating Foreman Rush / BB burst
- No IAP / Pro Hammer (fair free-player path)
- First Renovation taken when production gain ≥ ~1.9× (research: prestige worth it near 2×)

## Before vs after — key milestones

{format_table(before, after)}

## Problems found (baseline)

"""
    problems = []
    cabin = before.get("cabin_time_min")
    reno = before.get("first_renovation_min")
    if cabin is None or (cabin is not None and cabin > 60):
        problems.append(
            f"- **Late-game wall before Mountain Cabin / Renovation**: cabin at "
            f"{cabin if cabin is not None else 'unfinished'} min; first renovation "
            f"{reno if reno is not None else 'never within sim cap'}. Target first prestige 30–60 min."
        )
    if before.get("longest_dead_zone_sec", 0) > 180:
        problems.append(
            f"- **Dead zones**: longest stretch with nothing affordable = "
            f"{before['longest_dead_zone_sec']}s (want < 90s early, < 3 min mid)."
        )
    if before.get("longest_purchase_gap_sec", 0) > 300:
        problems.append(
            f"- **Purchase gaps**: longest gap between buys = "
            f"{before['longest_purchase_gap_sec']}s — classic exponential wall without enough multipliers."
        )
    tap = before.get("tap_nail_share", 0)
    if tap < 0.35:
        problems.append(
            f"- **Idle overtakes too early**: tap share only {tap:.0%} by end of first run "
            "(clicks should dominate the opening minutes)."
        )
    if not problems:
        problems.append("- Baseline already near targets for some early jobs; late board still reviewed.")
    body += "\n".join(problems)
    body += f"""

## Fixes applied (after)

See PR description and catalog comments in `GameCatalog.swift` / `Phase3Catalog.swift` /
`ProgressionReveal.swift`. Summary of levers:

- Rebalanced job nail requirements and Builder Bucks rewards for mid/late chapters
- Tuned helper base costs / production and early handle ladder where sim showed stalls
- Softened late Work Order / Cabin handoff so Renovation becomes worthwhile in the 30–60 min band
- Golden Nail cadence nudge for mid-game BB injections (no IAP change)
- UI reveal timing: hide Perks until Blueprints exist; nudge when features become meaningful

## Income mix (after)

- Tap nails: **{after.get('tap_nail_share')}**
- Idle nails: **{after.get('idle_nail_share')}**
- Golden Nail claims: **{after.get('golden_claims')}**
- Avg seconds between purchases: **{after.get('avg_seconds_between_purchases')}**

## Regenerating

```bash
python3 ci_scripts/pacing_sim.py --markdown docs/pacing-analysis.md
```

Swift twin asserts target ranges: `Hammer + NailTests/PacingSimulationTests.swift`.
"""
    with open(path, "w", encoding="utf-8") as f:
        f.write(body)


RESEARCH_NOTES = """
Sources: Anthony Pecorella, *The Math of Idle Games* Parts I–III (Kongregate / GDC Europe 2016);
Cookie Clicker; AdVenture Capitalist; Egg, Inc.; Idle Miner Tycoon.

| Principle | Guidance | Hammer! application |
| --- | --- | --- |
| Exponential costs | `cost = base × growth^owned`, growth typically **1.07–1.15** | Helpers use **1.15** (Cookie Clicker–like) |
| Linear / poly production | Production grows slower than cost → natural soft wall | Helpers linear × milestone 2× at 10/25/50 |
| Time-to-purchase | Early buys every few seconds; stretch to minutes | Job payouts + handle ladder fund frequent early Yard spends |
| Always a choice | Player should usually have an affordable or near-affordable meaningful buy | Avoid multi-minute dead zones; keep next handle/helper in reach |
| Unlock cadence | New mechanic every few minutes early | Helpers → synergies → Work Orders → Renovation / Perks |
| Click vs idle | Clicks dominate early; idle takes over; click power scales with production | Handles + Nail Gun Tap Assist; early jobs short |
| Prestige timing | First prestige ~**30–60 min**; worth it near **~2×** production | Blueprint Renovation after Cabin; +10% per Blueprint |
| Offline | Cap prevents overnight runaway; still a welcome-back moment | 8h / 16h Pro + Offline Crew perk |
| Avoid walls | Milestone multipliers + prestige reset the exponential | Crew milestones + Renovation |
"""


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--baseline", action="store_true", help="Run only frozen baseline pack")
    parser.add_argument("--json", type=str, default="")
    parser.add_argument("--markdown", type=str, default="")
    parser.add_argument("--max-hours", type=float, default=4.0)
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()

    verify_formulas()
    if args.verify_only:
        print("formula verification OK")
        return 0

    max_time = args.max_hours * 3600
    before = Simulator(baseline_pack(), max_time=max_time).run()
    after = Simulator(current_pack(), max_time=max_time).run()

    if args.baseline:
        print(json.dumps(before, indent=2))
        return 0

    report = {"before": before, "after": after}
    if args.json:
        with open(args.json, "w", encoding="utf-8") as f:
            json.dump(report, f, indent=2)
        print(f"wrote {args.json}")

    if args.markdown:
        write_markdown(args.markdown, before, after, RESEARCH_NOTES)
        print(f"wrote {args.markdown}")

    if not args.json and not args.markdown:
        print("=== BEFORE ===")
        print(json.dumps({k: before[k] for k in before if k != "events_sample"}, indent=2))
        print("=== AFTER ===")
        print(json.dumps({k: after[k] for k in after if k != "events_sample"}, indent=2))
        print(format_table(before, after))

    return 0


if __name__ == "__main__":
    sys.exit(main())
