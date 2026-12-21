#!/usr/bin/env python3
"""Run reproducible, isolated campaign journeys or fixed loadout fights. Python 3.10+."""
import argparse
import concurrent.futures
import csv
import hashlib
import itertools
import json
import os
from collections import Counter, defaultdict
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ROUTES = ("ladder", "other", "crowd")
TRIALS = {"tactics","opening","counter","regroup","volleys","bosses","care","repairs","loan",
          "crowd","flank","reserve","purse","favourite","relief"}
BOUT_FIELDS = "id players attempt stage visit bout card arena result seconds seed fixed pay back control_seconds survival double_paid".split()


def cases(players=(1,2,3,4), openings=(150,60), routes=ROUTES, policies=range(4),
          seed=5, seeds=1, stages=(), budget=320, seconds=150, host=False):
    for n in range(seeds):
        sd = seed+n
        if stages:
            for stage, size in itertools.product(stages,players):
                yield dict(id=f"fight-{stage:02}-p{size}-s{sd}", fixed=stage, style=n%4, seed=sd,
                           players=size, opening=150, policy=0, route="ladder", host=host,
                           budget=1, seconds=seconds)
        else:
            for route, policy, cash, size in itertools.product(routes,policies,openings,players):
                yield dict(id=f"run-{route}-{policy}-{cash}-p{size}-s{sd}", seed=sd,
                           players=size, opening=cash, policy=policy, route=route, host=host,
                           budget=budget, seconds=seconds)


def check(condition, message):
    if not condition:
        raise ValueError(message)


def parse(text, spec):
    """Reject a partial run, missing seat, duplicate payment or any unexplained wallet delta."""
    events = defaultdict(list)
    for line in text.splitlines():
        check(not line.startswith(("SCRIPT ERROR:", "ERROR:", "SHADER ERROR:")), line)
        if line.startswith("JOURNEY_"):
            tag, data = line.split(" ",1)
            row = json.loads(data)
            check(row["id"] == spec["id"], "mixed journey identifiers")
            events[tag[8:]].append(row)
    visits, bouts, ends = (events[k] for k in ("VISIT","BOUT","END"))
    size = spec["players"]
    check(len(ends)==1 and 0<len(bouts)==ends[0]["bouts"]<=spec["budget"],"partial run")
    check(ends[0]["players"]==size and len(visits)==size*len(bouts),"missing visits")
    check(all(v["before"]==visits[0]["before"] for v in visits[:size]),"mixed opening balances")
    previous,counts = {},Counter()
    stage = spec.get("fixed",1)
    reason = "limit"
    for n,b in enumerate(bouts,1):
        check(reason=="limit" and b["attempt"]==n and b["stage"]==stage and 1<=stage<=64,"stage sequence")
        counts[stage]+=1
        check(len(b["seats"])==size==b["players"] and b["visit"]==counts[stage],"seat or visit count")
        check(b["fixed"]==("fixed" in spec) and b["seed"]==spec["seed"],"wrong configuration")
        check(len({seat["id"] for seat in b["seats"]})==size,"duplicate seat")
        check(b["result"] in {"win","loss","timeout"},"invalid outcome")
        for i,v in enumerate(visits[(n-1)*size:n*size],1):
            check(v["player"]==i and all(v[k]==b[k] for k in ("bout","attempt","stage","visit")),"visit identity")
            cash=v["before"]
            check(cash==previous.get(i,cash) and cash>=0,"unexplained wallet change")
            for receipt in v["receipts"]:
                if receipt["category"]=="repair_quote":
                    continue
                check(cash==receipt["before"],"receipt discontinuity")
                check(type(receipt["paid"]) is bool and receipt["paid"] == (receipt["price"] <= cash),
                      "invalid affordability")
                if receipt["paid"]:
                    cash-=receipt["price"]
                check(cash>=0 and cash==receipt["after"],"charge mismatch")
            check(cash==v["after"],"visit total")
            if not b["fixed"] and b["result"]!="timeout":
                check(len(b["accounts"])==size,"missing settlement")
                a=b["accounts"][i-1]
                check(a["player"]==i and a["before"]==cash and cash+a["delta"]==a["after"]>=0,"settlement mismatch")
                previous[i]=a["after"]
        if b["result"]=="timeout":
            reason="timeout"
        elif b["fixed"]:
            reason="fixed"
        elif b["result"]=="win":
            if stage==64:
                reason="completed"
            stage+=1
        elif b["back"]==0:
            reason="reset"
        else:
            check(1<b["back"]<=stage and b["back"]%4==1,"invalid checkpoint")
            stage=b["back"]
    check(ends[0]["reason"]==reason and ends[0]["stage"]==bouts[-1]["stage"],"invalid end")
    check(reason!="limit" or len(bouts)==spec["budget"],"premature limit")
    return dict(case=spec,visits=visits,bouts=bouts,end=ends[0])


def csv_file(path, rows, keys):
    with path.open("w", encoding="utf-8", newline="") as out:
        writer=csv.DictWriter(out,keys,extrasaction="ignore")
        writer.writeheader()
        writer.writerows(rows)


def chapter_report(rows):
    # Group participants, never treat 4 players' wallets as 4 independent teams.
    cells = defaultdict(list)
    for v in rows:
        cells[(v["players"],v["opening"],v["policy"],v["route"],(v["stage"]-1)//8+1)].append(v)
    result = []
    for key,visits in sorted(cells.items()):
        players,opening,policy,route,chapter = key
        first = [v for v in visits if v["visit"]==1]
        known = [v for v in first if v["minimum"] is not None]
        accounts = defaultdict(Counter)
        for v in visits:
            account = accounts[(v["id"],v["player"])]
            account["spent"] += v["spent"]
            account["credited"] += v["win_credit"] or 0
        ratios = sorted(a["spent"]/a["credited"] for a in accounts.values() if a["credited"]>0)
        def percentile(p):
            if not ratios:
                return None
            position = (len(ratios)-1)*p
            left = int(position)
            return round(ratios[left]+(position-left)*(ratios[min(left+1,len(ratios)-1)]-ratios[left]),4)
        result.append(dict(players=players,opening=opening,policy=policy,route=route,chapter=chapter,
            teams=len({v["id"] for v in visits}),participants=len(accounts),first_visits=len(first),
            repeat_visits=len(visits)-len(first),known_costs=len(known),
            blocked=sum(v["quote"]=="blocked" for v in first),
            missing=sum(v["quote"]!="blocked" and v["minimum"] is None for v in first),
            shortfalls=sum(v["shortfall"]>0 for v in known),
            teams_short=len({v["id"] for v in known if v["shortfall"]>0}),
            actual_spending=sum(a["spent"] for a in accounts.values()),
            win_credit=sum(a["credited"] for a in accounts.values()),
            without_win_credit=len(accounts)-len(ratios),burden_p10=percentile(.1),
            burden_p50=percentile(.5),burden_p90=percentile(.9)))
    return result


def retained_visits(data):
    """Attempts whose shopping is still on this Legionary run's saved route.

    Walk-in saves happen after the clinic and shopping on 5, 9, ... . A retry
    keeps those purchases, even when the checkpoint fight itself was lost.
    """
    saved = set()
    checkpoint = None
    size = data["case"]["players"]
    for b in data["bouts"]:
        n, stage = b["attempt"], b["stage"]
        saved.add(n)
        if stage > 1 and stage % 4 == 1:
            visits = data["visits"][(n-1)*size:n*size]
            checkpoint = (stage, saved.copy(), [v["after"] for v in visits])
        if b["result"] != "loss":
            continue
        if b["back"] == 0:
            check(checkpoint is None, "unexpected full reset after checkpoint")
            saved.clear()
        else:
            check(checkpoint and checkpoint[0] == b["back"], "wrong restore point")
            check([a["after"] for a in b["accounts"]] == checkpoint[2],
                  "restored wallets differ from checkpoint")
            saved = checkpoint[1].copy()
    return saved


def spending_report(purchases):
    """Track requested and actually paid items per participant and chapter."""
    groups = defaultdict(Counter)
    for item in purchases:
        if item["category"] == "repair_quote":
            continue
        key = item["id"], item["player"], (item["stage"]-1)//8+1, item["category"]
        totals = groups[key]
        if item["paid"]:
            totals["accepted"] += 1
            totals["spent"] += item["price"]
            if item["retained"]:
                totals["retained"] += item["price"]
        else:
            totals["unaffordable"] += 1
            totals["largest_gap"] = max(totals["largest_gap"], item["price"] - item["before"])
    return [dict(id=key[0],player=key[1],chapter=key[2],category=key[3],
                 accepted=t["accepted"],spent=t["spent"],retained=t["retained"],
                 rolled_back=t["spent"]-t["retained"],unaffordable=t["unaffordable"],
                 largest_gap=t["largest_gap"]) for key,t in sorted(groups.items())]


def report(folder):
    manifest=json.loads((folder/"manifest.json").read_text())
    runs=[]; bouts=[]; finances=[]; purchases=[]
    for spec in manifest["cases"]:
        f=folder/(spec["id"]+".json")
        if not f.exists():
            continue
        data=json.loads(f.read_text())
        check(data["case"]==spec,"incompatible case")
        runs.append(dict(**spec, end=data["end"]["reason"], reached=max(b["stage"] for b in data["bouts"]),
                         fights=len(data["bouts"]),wins=sum(b["result"]=="win" for b in data["bouts"])))
        bouts.extend(data["bouts"])
        if "fixed" in spec:
            continue
        retained = retained_visits(data)
        for v in data["visits"]:
            b=data["bouts"][v["attempt"]-1]
            key={k:v[k] for k in ("id","attempt","stage","visit","player")}
            for receipt in v["receipts"]:
                purchases.append({**key,**receipt,"retained":v["attempt"] in retained if receipt.get("paid") else None})
            cost=v.get("minimum",{}).get("cost")
            delta=None if b["result"]=="timeout" else b["accounts"][v["player"]-1]["delta"]
            finances.append(dict(**key,players=spec["players"],opening=spec["opening"],actual_opening=data["visits"][0]["before"],policy=spec["policy"],
                route=spec["route"],card=b["card"],result=b["result"],before=v["before"],after=v["after"],
                spent=v["before"]-v["after"],retained_spent=v["before"]-v["after"] if v["attempt"] in retained else 0,minimum=cost,quote=v.get("minimum",{}).get("reason","unavailable"),
                shortfall=None if cost is None else max(0,cost-v["before"]),
                win_credit=delta if b["result"]=="win" else None,
                loss_adjustment=delta if b["result"]=="loss" else None))
    csv_file(folder/"bouts.csv",bouts,BOUT_FIELDS)
    csv_file(folder/"runs.csv",runs,"id players seed opening route policy host end reached fights wins".split())
    csv_file(folder/"wallets.csv",finances,"id attempt stage visit player players opening actual_opening policy route card result before after spent minimum quote shortfall win_credit loss_adjustment retained_spent".split())
    csv_file(folder/"receipts.csv",purchases,"id attempt stage visit player category item price paid before after quote replace retained".split())
    csv_file(folder/"spending.csv",spending_report(purchases),
             "id player chapter category accepted spent retained rolled_back unaffordable largest_gap".split())
    csv_file(folder/"chapters.csv",chapter_report(finances),
             ("players opening policy route chapter teams participants first_visits repeat_visits "
              "known_costs blocked missing shortfalls teams_short actual_spending win_credit "
              "without_win_credit burden_p10 burden_p50 burden_p90").split())
    summary=dict(planned=len(manifest["cases"]),recorded=len(runs),missing=len(manifest["cases"])-len(runs),
                 exits=Counter(r["end"] for r in runs),outcomes=Counter(b["result"] for b in bouts))
    (folder/"summary.json").write_text(json.dumps(summary,indent=2)+"\n")
    return summary


def paired_spending(before, after):
    """Compare the same team at the same gate, stopping when paths diverge."""
    spec = before["case"]
    check(after["case"] == spec and "fixed" not in spec, "expected matching natural journeys")
    size = spec["players"]
    rows = []
    for a,b in zip(before["bouts"], after["bouts"]):
        keys = ("attempt","stage","visit","bout","card","arena")
        if any(a[k] != b[k] for k in keys):
            break
        row = dict(id=spec["id"],players=size,policy=spec["policy"],route=spec["route"],
                   **{k:a[k] for k in keys})
        for run,fight,label in ((before,a,"baseline"),(after,b,"trial")):
            end = fight["attempt"]*size
            seats = run["visits"][end-size:end]
            row[label+"_before"] = sum(v["before"] for v in seats)
            row[label+"_spent"] = sum(v["before"]-v["after"] for v in seats)
            row[label+"_short"] = sum(
                any(r.get("paid") is False for r in v["receipts"]) for v in seats)
            row[label+"_result"] = fight["result"]
        rows.append(row)
        if a["result"] != b["result"]:
            break
    return rows


def compare(baseline, trial):
    # Require identical inputs even for missing starts. A reset experiment
    # can legitimately produce different observed opening balances.
    def index(folder):
        specs = json.loads((folder/"manifest.json").read_text())["cases"]
        ids = {s["id"]:s for s in specs}
        check(len(ids)==len(specs) and all("fixed" not in s for s in specs), "invalid comparison plan")
        return ids
    plan = index(baseline)
    check(plan == index(trial), "mismatched comparison plans")
    comparisons = []
    for key,spec in plan.items():
        pair = [root/(key+".json") for root in (baseline,trial)]
        if all(p.exists() for p in pair):
            a,b = (json.loads(p.read_text()) for p in pair)
            check(a["case"] == spec, "incompatible baseline")
            comparisons.extend(paired_spending(a,b))
    csv_file(trial/"paired.csv",comparisons,
             ("id players policy route attempt stage visit bout card arena baseline_before baseline_spent "
              "baseline_short baseline_result trial_before trial_spent trial_short trial_result").split())
    paired = len({row["id"] for row in comparisons})
    return dict(planned=len(plan),paired=paired,unpaired=len(plan)-paired,matched_gates=len(comparisons))


def build_id(path):
    digest=hashlib.sha256()
    for group in ("scripts/**/*.gd","data/**/*.json","tools/campaign_journey.gd","project.godot","override.cfg"):
        for file in sorted(path.glob(group)):
            digest.update(str(file.relative_to(path)).encode())
            digest.update(file.read_bytes())
    return digest.hexdigest()


def matrix_environment(source):
    # The matrix labels each case by its planned policy. Interactive journey
    # settings would silently reuse a checkpoint or change a participant.
    return {k: v for k, v in source.items()
            if not k.startswith("VA_JOURNEY_") and k not in {"VA_CAPTURE_BOUT", "VA_REPLAY_BOUT"}}


def run(spec, args):
    out=args.run/(spec["id"]+".json")
    if out.is_file():
        return
    log=out.with_suffix(".log")
    with tempfile.TemporaryDirectory(prefix="campaign-") as tmp:
        env=dict(matrix_environment(os.environ), XDG_DATA_HOME=tmp+"/data",XDG_CACHE_HOME=tmp+"/cache",
                 XDG_CONFIG_HOME=tmp+"/config",GODOT_SILENCE_ROOT_WARNING="1",
                 VA_EVOLUTION_OFF="",VA_CAMPAIGN_TRIALS=args.trials,VA_RELIEF_CHAPTERS=args.chapters,
                 WRECKSMITH_LEDGER="0",VA_JOURNEYS=json.dumps([spec]))
        with log.open("w") as stream:
            proc=subprocess.run([args.godot,"--headless","--fixed-fps","120","--path",
                str(args.project.resolve()),"--","--probe","campaign_journey"],env=env,
                stdout=stream,stderr=subprocess.STDOUT,timeout=args.timeout)
        check(not proc.returncode,f"Godot failed, see {log}")
        data=parse(log.read_text(),spec)
    scratch=out.with_suffix(".tmp")
    scratch.write_text(json.dumps(data,ensure_ascii=False))
    scratch.replace(out)
    log.unlink()
    print(spec["id"],data["end"]["reason"],data["end"]["bouts"],flush=True)


def selection(value, valid):
    choices=list(valid)
    if value=="all":
        return choices
    selected=[type(choices[0])(word) for word in value.split(",")]
    check(len(set(selected))==len(selected) and set(selected)<=set(choices),"invalid or repeated selection "+value)
    return selected


def main():
    p=argparse.ArgumentParser(description=__doc__)
    action=p.add_mutually_exclusive_group(required=True)
    for name in ("run","plan","read"):
        action.add_argument("--"+name,type=Path)
    p.add_argument("--compare",type=Path,help="with --read, compare matched spending against a baseline folder")
    p.add_argument("--project",type=Path,default=ROOT)
    p.add_argument("--godot",default="godot")
    for option in ("players","openings","policies","routes"):
        p.add_argument("--"+option,default="all")
    p.add_argument("--fixed",help="stage list or all, ignores shopping settings")
    p.add_argument("--host",action="store_true",help="also use host mode for one seat")
    p.add_argument("--trials",default="")
    p.add_argument("--chapters",default="")
    p.add_argument("--shard",default="1/1",help="one-based index/count, separate directory per shard")
    for key,default in (("seed",5),("seeds",1),("seconds",150),("budget",320),("jobs",1),("timeout",43200)):
        p.add_argument("--"+key,type=int,default=default)
    a=p.parse_args()
    if a.compare and not a.read:
        p.error("--compare requires --read")
    if a.read:
        results=report(a.read)
        if a.compare:
            results["comparison"]=compare(a.compare,a.read)
        print(json.dumps(results))
        return
    index,count=map(int,a.shard.split("/"))
    check(1<=index<=count and min(a.seed,a.seeds,a.seconds,a.budget,a.jobs,a.timeout)>0,"invalid limits")
    if a.trials:
        selection(a.trials,sorted(TRIALS))
    if "relief" in a.trials.split(","):
        check(a.chapters!="all" and selection(a.chapters,range(1,9)),"specify --chapters")
    specs=list(cases(selection(a.players,range(1,5)),selection(a.openings,[150,60]),
                     selection(a.routes,ROUTES),selection(a.policies,range(4)),a.seed,a.seeds,
                     selection(a.fixed,range(1,65)) if a.fixed else (),a.budget,a.seconds,a.host))[index-1::count]
    check(specs,"empty shard")
    folder=a.run or a.plan
    folder.mkdir(parents=True,exist_ok=True)
    path=folder/"manifest.json"
    check((a.project/"tools/campaign_journey.gd").exists(),"missing campaign probe")
    manifest=dict(build=build_id(a.project),trials=a.trials,chapters=a.chapters,cases=specs)
    if path.exists():
        check(json.loads(path.read_text())==manifest,"build or inputs changed, use a separate directory")
    else:
        path.write_text(json.dumps(manifest,indent=2)+"\n")
    if a.run:
        try:
            with concurrent.futures.ThreadPoolExecutor(a.jobs) as pool:
                list(pool.map(lambda spec:run(spec,a),specs))
        finally:
            print(json.dumps(report(folder)))
    else:
        print(len(specs),"planned, no fights run")


if __name__=="__main__":
    main()
