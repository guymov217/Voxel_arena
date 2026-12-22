#!/usr/bin/env python3
"""Analyse first-lap Legionary team outcomes. See campaign_balance.md for the contract."""
import argparse
import csv
import json
import math
import random
import statistics
from collections import Counter, defaultdict
from itertools import combinations
from pathlib import Path

SIZES = range(1, 5)
STAGES = range(1, 65)
DECIDED = {"win", "loss"}
NORMAL = {"ladder", "other", "boss", "main", "alternate", "regular"}
RESEARCH_POINTS = ((1, 96), (8, 92), (16, 88), (24, 84), (32, 80),
                   (40, 76), (48, 71), (56, 65), (64, 58))


def target(stage):
    if stage not in STAGES:
        raise ValueError("stage must be 1..64")
    return (9600 - 40 * min(stage - 1, 3) - 50 * min(max(stage - 4, 0), 20)
            - 40 * min(max(stage - 24, 0), 20) - 35 * max(stage - 44, 0)) / 10000


def research_target(stage):
    """Linear first-exposure goal by campaign position (CAMPAIGN_BALANCE_PLAN_HE §2)."""
    if stage not in STAGES:
        raise ValueError("stage must be 1..64")
    for (left, p), (right, q) in zip(RESEARCH_POINTS, RESEARCH_POINTS[1:]):
        if stage <= right:
            return ((right-stage)*p + (stage-left)*q) / (100*(right-left))


CURVES = {"baseline": target, "research": research_target}


def read_csv(path, fields):
    with open(path, encoding="utf-8-sig", newline="") as f:
        reader = csv.DictReader(f)
        missing = set(fields.split()) - set(reader.fieldnames or [])
        if len(reader.fieldnames or []) != len(set(reader.fieldnames or [])):
            raise ValueError(f"{path} duplicate CSV headers")
        if missing:
            raise ValueError(f"{path} missing {sorted(missing)}")
        for line, row in enumerate(reader, 2):
            if None in row or any(not (row[k] or "").strip() for k in fields.split()):
                raise ValueError(f"{path}:{line} malformed or empty required field")
            yield {k: (v or "").strip() for k, v in row.items()}


def bouts(path, human=False):
    sizes, runs, serials = {}, {}, {}
    fields = "id players attempt stage visit bout card arena result seconds"
    for r in read_csv(path, fields + (" group" if human else "")):
        for k in ("players", "attempt", "stage", "visit", "bout"):
            r[k] = int(r[k])
        r["seconds"] = float(r["seconds"])
        g = r["group"] = r.get("group") or r["id"]
        run = r["id"]
        if (r["players"] not in SIZES or r["stage"] not in STAGES or r["bout"] not in STAGES
                or r["visit"] < 1 or r["attempt"] <= serials.get(run, 0)
                or not math.isfinite(r["seconds"]) or r["seconds"] < 0
                or r["result"] not in DECIDED | {"timeout", "abandon", "disconnect", "error"}
                or sizes.setdefault(g, r["players"]) != r["players"] or runs.setdefault(run, g) != g):
            raise ValueError(f"invalid, duplicate or unordered team combat {run}/{r['attempt']}")
        serials[run] = r["attempt"]
        r["cell"] = (r["bout"], r["arena"])
        yield r


def primary(rows):
    seen = set()
    for r in rows:
        key = (r["group"], r["stage"])
        if key not in seen:
            seen.add(key)
            # A retry cannot take the place of a timeout or a special-card exposure.
            if (r["visit"] == 1 and r["card"] in NORMAL and r.get("centre", "0").lower() not in {"1", "true"}
                    and r.get("fixed", "0").lower() in {"0", "false", ""}
                    and r.get("skill", "intermediate") == "intermediate"):
                yield r


def counts(rows):
    c = Counter(r["result"] for r in rows)
    n = sum(c.values())
    d = c["win"] + c["loss"]
    return dict(starts=n, decided=d, unresolved=n-d, results=dict(c),
                win_decided=c["win"]/d if d else None, win_all=c["win"]/n if n else None,
                quality_review=n-d > .05*n)


def interval(values):
    x = sorted(v for v in values if v is not None)
    if len(x) < 2 or len(x) < .95 * len(values):
        return None
    return [x[math.floor(.025*(len(x)-1))], x[math.ceil(.975*(len(x)-1))]]


def decision(ci, low, high, ready=True):
    if not ready or ci is None:
        return "incomplete"
    if ci[0] >= low-1e-12 and ci[1] <= high+1e-12:
        return "pass"
    if ci[1] < low-1e-12 or ci[0] > high+1e-12:
        return "review"
    return "inconclusive"


def retry_stats(rows, chapter, checkpoint_interval=4):
    """A segment starts on its first stage. A team still playing is censored."""
    if checkpoint_interval not in (2, 4):
        raise ValueError("checkpoint interval must be 2 or 4")
    groups = defaultdict(list)
    for r in rows:
        groups[r["group"]].append(r)
    segments, repeat_share, stuck = [], [], []
    incomplete = 0
    for team in groups.values():
        won, spent, repeated = set(), 0., 0.
        for r in team:
            spent += r["seconds"]
            if r["stage"] in won:
                repeated += r["seconds"]
            if r["result"] == "win":
                won.add(r["stage"])
        if spent:
            repeat_share.append(repeated/spent)
        for start in range(chapter*8-7, chapter*8+1, checkpoint_interval):
            part = [r for r in team if start <= r["stage"] < start+checkpoint_interval]
            if not part:
                continue
            expected, tries, done = start, 0, False
            for r in part:
                if r["stage"] != expected or (tries == 0 and r["visit"] != 1):
                    break
                tries += int(expected == start)
                if r["result"] not in DECIDED:
                    break
                if r["result"] == "loss":
                    if tries == 5:
                        stuck.append(True)
                    expected = start
                elif expected == start+checkpoint_interval-1:
                    segments.append(tries)
                    if tries <= 5:
                        stuck.append(False)
                    done = True
                    break
                else:
                    expected += 1
            incomplete += int(not done)
    med = statistics.median(segments) if segments else None
    share = statistics.median(repeat_share) if repeat_share else None
    rate = statistics.mean(stuck) if stuck else None
    review = ((med is not None and med > (2 if chapter <= 6 else 3))
              or (rate is not None and rate > .25) or (share is not None and share > .35))
    return dict(completed=len(segments), censored=incomplete, median_attempts=med,
                stuck_after_five=rate, known_at_five=len(stuck), median_replayed_time_share=share,
                status="review" if review else "incomplete" if incomplete or not segments or share is None else "within_limits")


def bootstrap(rows, weights, samples, rng, goal=target):
    # Each draw uses the same team multiplicity for all positions and all cells.
    groups = sorted({r["group"] for r in rows})
    data = defaultdict(lambda: defaultdict(list))
    for r in rows:
        data[r["stage"]][r["cell"]].append(r)
    all_once = dict.fromkeys(groups, 1)
    stages, plans = {}, {}
    for s in STAGES:
        cells = data[s]
        raw = [r for cell in cells.values() for r in cell]
        out = stages[s] = counts(raw)
        out.update(target=goal(s), cards={k: counts([r for r in raw if r["card"] == k])
                                         for k in sorted({r["card"] for r in raw})})
        out["cells"] = [dict(bout=b, arena=a, baseline_starts=weights[s][b, a], **counts(cells.get((b, a), [])))
                        for b, a in sorted(set(cells) | set(weights[s]))]
        out["quality_review"] |= any(c["quality_review"] for c in out["cells"])
        out["arena_review"] = []
        for b in sorted({r["bout"] for r in raw}):
            rates = [c["win_decided"] for c in out["cells"] if c["bout"] == b and c["decided"]]
            if rates and max(rates)-min(rates) > .05000001:
                out["arena_review"].append(b)
        if set(weights[s]) == set(cells) and cells and all(c["decided"] for c in out["cells"]):
            plans[s] = [(weights[s][key]/sum(weights[s].values()),
                         [r["group"] for r in cell if r["result"] == "win"],
                         [r["group"] for r in cell if r["result"] == "loss"])
                        for key, cell in cells.items()]

    def score(plan, mult):
        total = 0.
        for weight, w, l in plan:
            yes = sum(map(mult.__getitem__, w))
            n = yes + sum(map(mult.__getitem__, l))
            if not n:
                return None
            total += weight * yes / n
        return total

    draws = defaultdict(list)
    if len(groups) >= 2 and plans:
        for _ in range(samples):
            mult = Counter(rng.choices(groups, k=len(groups)))
            for s, plan in plans.items():
                draws[s].append(score(plan, mult))
    for s, out in stages.items():
        rate = score(plans[s], all_once) if s in plans else None
        prev = stages[s-1]["standardized"] if s > 1 else None
        out.update(standardized=rate, ci95=interval(draws[s]), valid_draws=len(draws[s])-draws[s].count(None),
                   investigate=rate is not None and (abs(rate-out["target"]) > .10000001
                                 or (prev is not None and abs(prev-rate) > .10000001)))
    return stages, draws


def diagnostics(rows):
    controls = [float(r["control_seconds"]) for r in rows if r.get("control_seconds")]
    if any(not math.isfinite(x) or x < 0 for x in controls):
        raise ValueError("invalid control_seconds")
    flags = ("unavoidable", "double_lift", "ghost_limb", "save_error", "guest_mismatch")
    blockers = {}
    for field in flags:
        values = [r[field] for r in rows if r.get(field)]
        if set(values) - {"0", "1"}:
            raise ValueError(f"invalid {field}")
        blockers[field] = dict(measured=len(values), incidents=values.count("1"))
    crowd = [r for r in rows if r["card"] == "crowd"]
    survival = [r for r in crowd if r.get("survival") == "1" and r["result"] == "win"]
    paid = [r["double_paid"] for r in survival if r.get("double_paid") in {"0", "1"}]
    return dict(control_measured=len(controls), prolonged=sum(x >= 8 for x in controls),
                control_review=sum(x >= 8 for x in controls) > .05*len(controls) if controls else None,
                blockers=blockers, stop=any(v["incidents"] for v in blockers.values()),
                crowd=counts(crowd), survival_wins=len(survival), bonuses_measured=len(paid),
                survival_review=paid.count("0") < .15*len(paid) if paid and len(paid) == len(survival) else None)


def analyse(rows, baseline=None, samples=10000, seed=23, human=False, solo_checkpoint_interval=4,
            curve="baseline"):
    if curve not in CURVES:
        raise ValueError("unknown target curve")
    if solo_checkpoint_interval not in (2, 4):
        raise ValueError("solo checkpoint interval must be 2 or 4")
    first = list(primary(rows))
    weights = defaultdict(Counter)
    for r in first if baseline is None else primary(baseline):
        weights[r["stage"]][r["cell"]] += 1
    result = {"teams": {}, "comparisons": [], "weights": "pooled_exploratory" if baseline is None else "locked",
              "source": "human" if human else "simulation", "seed": seed, "samples": samples}
    if curve == "research":
        result["curve"] = curve
    chapter_draws = {}
    for p in SIZES:
        all_rows = [r for r in rows if r["players"] == p]
        span = solo_checkpoint_interval if p == 1 else 4
        for r in all_rows:
            if r.get("checkpoint_interval") not in (None, "", span, str(span)):
                raise ValueError(f"checkpoint interval mismatch in {r['id']}")
            if r.get("midpoint") not in (None, ""):
                flag = str(r["midpoint"]).lower()
                if flag not in ({"1", "true"} if span == 2 else {"0", "false"}):
                    raise ValueError(f"midpoint rule mismatch in {r['id']}")
        subset = [r for r in first if r["players"] == p]
        seen, repeats = set(), []
        for r in all_rows:
            key = r["group"], r["stage"]
            if r["visit"] > 1 or key in seen:
                repeats.append(r)
            seen.add(key)
        checks = diagnostics(all_rows)
        stages, draws = bootstrap(subset, weights, samples, random.Random(seed*10+p), CURVES[curve])
        for s in STAGES:
            stages[s]["all"] = counts([r for r in all_rows if r["stage"] == s])
            stages[s]["repeats"] = counts([r for r in repeats if r["stage"] == s])
        chapters = {}
        for c in range(1, 9):
            ss = range(8*c-7, 8*c+1)
            mean_goal = statistics.mean(stages[s]["target"] for s in ss)
            values = [stages[s]["standardized"] for s in ss]
            estimates = [sum(x)/8 if None not in x else None for x in zip(*(draws[s] for s in ss))]
            chapter_draws[p, c] = estimates
            ci = interval(estimates)
            ready = (not checks["stop"] and baseline is not None and samples >= 10000
                     and all(stages[s]["decided"] >= 100 and not stages[s]["quality_review"] for s in ss))
            chapters[c] = dict(target=mean_goal, mean=statistics.mean(values) if None not in values else None,
                               ci95=ci, valid_draws=len(estimates)-estimates.count(None),
                               status=decision(ci, mean_goal-.06, mean_goal+.06, ready),
                               retries=retry_stats([r for r in all_rows if r["stage"] in ss], c, span))
        means = [v["mean"] for v in chapters.values()]
        trend = None if None in means else sum((i-3.5)*v for i, v in enumerate(means)) < 0
        result["teams"][p] = dict(checkpoint_interval=span, all=counts(all_rows), first=counts(subset),
                                  repeats=counts(repeats), diagnostics=checks,
                                  stages=stages, chapters=chapters, declining_trend=trend)
        if curve == "research":
            # Ladder's bosses occupy every fourth bout. Gate choices can move them between stages.
            result["teams"][p]["bosses"] = {
                b: counts([r for r in subset if r["bout"] == b]) for b in range(4, 65, 4)
            }
    for a, b in combinations(SIZES, 2):
        for c in range(1, 9):
            ci = interval([x-y if x is not None and y is not None else None
                           for x, y in zip(chapter_draws[a, c], chapter_draws[b, c])])
            ready = all(result["teams"][p]["chapters"][c]["status"] != "incomplete" for p in (a, b))
            avg = [result["teams"][p]["chapters"][c]["mean"] for p in (a, b)]
            gap = avg[0]-avg[1] if None not in avg else None
            result["comparisons"].append(dict(a=a, b=b, chapter=c, difference=gap, ci95=ci,
                                              status=decision(ci, -.08, .08, ready)))
    result["incident_stop"] = any(t["diagnostics"]["stop"] for t in result["teams"].values())
    result["chapter_checks"] = dict(Counter(ch["status"] for t in result["teams"].values()
                                              for ch in t["chapters"].values()))
    result["pair_checks"] = dict(Counter(pair["status"] for pair in result["comparisons"]))
    return result


def ratings(path, humans):
    sizes = {r["group"]: r["players"] for r in humans}
    responses, seen = defaultdict(list), set()
    for r in read_csv(path, "group respondent counter fun lost retry"):
        g, person = r["group"], r["respondent"]
        if (g not in sizes or (g, person) in seen or int(r["fun"]) not in range(1, 6)
                or any(r[k] not in {"0", "1"} for k in ("lost", "retry", "counter"))):
            raise ValueError("invalid or duplicate human response")
        seen.add((g, person))
        responses[sizes[g]].append(r)
    out = {}
    for p in SIZES:
        rs = responses[p]
        ng = len({r["group"] for r in rs})
        if any(n > p for n in Counter(r["group"] for r in rs).values()):
            raise ValueError("more responses than players")
        lost = [int(r["retry"]) for r in rs if r["lost"] == "1"]
        counter = statistics.mean(int(r["counter"]) for r in rs) if rs else None
        fun = statistics.median(int(r["fun"]) for r in rs) if rs else None
        retry = statistics.mean(lost) if lost else None
        status = ("incomplete" if ng < 12 or len(rs) < ng*p or not lost else
                  "pass" if counter >= .8 and fun >= 4 and retry >= .7 else "review")
        out[p] = dict(groups=ng, respondents=len(rs), losers=len(lost), counter=counter, fun=fun, retry=retry, status=status)
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv", type=Path)
    for key in ("baseline", "humans", "ratings", "output"):
        parser.add_argument("--"+key, type=Path)
    parser.add_argument("--samples", type=int, default=10000)
    parser.add_argument("--seed", type=int, default=23)
    parser.add_argument("--curve", choices=CURVES, default="baseline",
                        help="First-exposure targets (default baseline). Research also reports bosses by bout.")
    parser.add_argument("--solo-checkpoint-interval", type=int, choices=(2, 4), default=4,
                        help="stages per solo segment in this study (default 4). Co-op stays at 4.")
    a = parser.parse_args()
    if a.samples <= 0 or (a.ratings and not a.humans):
        parser.error("samples must be positive and ratings require --humans")
    inputs = [p.resolve() for p in (a.csv, a.humans, a.baseline, a.ratings) if p]
    if a.output and a.output.resolve() in inputs:
        parser.error("output must differ from input files")
    if len(set(inputs)) != len(inputs):
        parser.error("use separate files for pilot, simulation, human encounters and ratings")
    try:
        base = list(bouts(a.baseline)) if a.baseline else None
        out = {"simulation": analyse(list(bouts(a.csv)), base, a.samples, a.seed,
                                     solo_checkpoint_interval=a.solo_checkpoint_interval, curve=a.curve)}
        if a.humans:
            human = list(bouts(a.humans, True))
            out["human"] = analyse(human, base, a.samples, a.seed, True, a.solo_checkpoint_interval, curve=a.curve)
            if a.ratings:
                out["human"]["ratings"] = ratings(a.ratings, human)
        text = json.dumps(out, indent=2, allow_nan=False)
        if a.output:
            a.output.write_text(text+"\n", encoding="utf-8")
        else:
            print(text)
    except (ValueError, OSError, csv.Error) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
