#!/usr/bin/env python3
"""Reconcile a single player's opt-in campaign_ledger.jsonl. Stop on any mismatch."""
import argparse
import json
from collections import Counter
from pathlib import Path


def check(condition, message):
    if not condition:
        raise ValueError(message)


def number(row, key, signed=False):
    value = row[key]
    check(type(value) is int and (signed or value >= 0), f"invalid {key}")
    return value


def reconcile(rows):
    summary = {"run": rows[0]["run"], "party": rows[0]["party"], "roles": sorted({r["role"] for r in rows}),
               "sizes": sorted({r["party_size"] for r in rows}), "income": Counter(), "purse_parts": Counter(),
               "charges": Counter(), "credits": Counter(), "adjustments": Counter(), "order_shortfall": Counter(),
               "pre_dragon": [], "observed_quotes": [], "voided_receipts": []}
    balance = stock = checkpoint = None
    visits = {}
    chapters = {}
    summary["first_visits"] = []
    pending = Counter()
    retained = []
    for r in rows:
        event = r["event"]
        stage = number(r, "stage")
        size = number(r, "party_size")
        chapter = (stage + 7) // 8
        key = (r["lap"], chapter, size)
        segment = chapters.setdefault(key, dict(lap=r["lap"], chapter=chapter, size=size, income=0,
                                                charges=Counter(), valid=0, missing=0, blocked=0, short=0))
        if event == "cash":
            category = r["category"]
            before, after, income, credit, charge = (number(r, k) for k in ("before", "after", "income", "credit", "charge"))
            restore = number(r, "restore", True)
            check(balance is None or before == balance, "discontinuous wallet")
            check(after - before == number(r, "delta", True) == income + credit - charge + restore, "cash mismatch")
            if category in ("restore", "reset", "adjustment"):
                check(not (income or credit or charge), "adjustment counted as pay")
                summary["adjustments"][category] += restore
                if category == "restore":
                    if checkpoint is None:
                        retained = None
                    else:
                        check(after == checkpoint[0], "wrong checkpoint balance")
                        if retained is not None:
                            summary["voided_receipts"].extend(k for k, _ in retained[checkpoint[1]:])
                            del retained[checkpoint[1]:]
                elif category == "reset":
                    retained, checkpoint = [], None
                stock = None
            else:
                check(restore == 0, "unlabelled adjustment")
                if category in ("purse", "purse_late", "missions"):
                    check(not (charge or credit), "bad income receipt")
                    summary["income"][category] += income
                    segment["income"] += income
                    if "parts" in r:
                        parts = r["parts"]
                        check(sum(number(parts, k) for k in parts) == income, "unreconciled pay breakdown")
                        summary["purse_parts"].update(parts)
                else:
                    check(income == 0, "purchase counted as income")
                    summary["charges"][category] += charge
                    summary["credits"][category] += credit
                    segment["charges"][category] += charge - credit
                    if retained is not None:
                        retained.append((r["receipt"], charge - credit))
                    if category in ("market", "supply"):
                        pending[r["item"]] += 1
            if category == "reset" and not visits:
                summary["opening"] = after
            summary.setdefault("opening", before)
            balance = after
        elif event == "order":
            got, qty = number(r, "received"), number(r, "requested")
            check(got <= qty and got == pending[r["item"]], "order differs from paid count")
            if got < qty:
                check(r["reason"] in ("cash", "capacity"), "missing order reason")
                summary["order_shortfall"][r["reason"]] += qty - got
        elif event == "checkpoint":
            checkpoint = (number(r, "balance"), len(retained or []))
        else:
            check(event in ("inventory", "yard", "yard_gate", "gate"), "unexpected event")
            current = number(r, "balance")
            check(balance is None or balance == current, "saved balance differs from ledger")
            balance = current
            summary.setdefault("opening", balance)
            latest = {key: number(r["stock"], key) for key in r["stock"]}
            for item, count in pending.items():
                check(event == "inventory", "missing inventory receipt")
                old = (stock or {}).get(item, 0)
                have = latest.get(item, 0)
                check(have >= count if stock is None else have == old + count, "stock differs from purchase")
            stock = latest
            pending.clear()
            if event == "gate" and r["stage"] == 64:
                summary["pre_dragon"].append(balance)
            if event in ("yard", "yard_gate") and "quote" in r:
                q = r["quote"]
                summary["observed_quotes"].append(dict(stage=r["stage"], lap=r["lap"], balance=balance,
                                                       care=number(q, "care"), repair=number(q, "repair")))
                stage = (r["lap"], r["stage"])
                if stage not in visits:
                    quote = r.get("minimum", {})
                    cost = number(quote, "cost") if quote.get("cost") is not None else None
                    visits[stage] = dict(lap=r["lap"], stage=r["stage"], balance=balance, cost=cost,
                                         reason=quote.get("reason", "unmeasured"),
                                         shortfall=None if cost is None else max(0, cost - balance))
                    summary["first_visits"].append(visits[stage])
                    if cost is None:
                        segment["blocked" if quote.get("reason") == "blocked" else "missing"] += 1
                    else:
                        segment["valid"] += 1
                        segment["short"] += int(cost > balance)
    check(not pending, "purchase without inventory receipt")
    for segment in chapters.values():
        segment["shortage_rate"] = segment["short"] / segment["valid"] if segment["valid"] else None
        segment["net_spent"] = segment.pop("charges")
        segment["burden"] = ({k: v / segment["income"] for k, v in segment["net_spent"].items()}
                              if segment["income"] else None)
    summary["chapters"] = list(chapters.values())
    summary["closing"] = balance
    summary["net_spent"] = sum(summary["charges"].values()) - sum(summary["credits"].values())
    summary["retained_net_spent"] = None if retained is None else sum(cost for _, cost in retained)
    return summary


def report(lines):
    receipts = set()
    runs = {}
    for line in lines:
        r = json.loads(line)
        check(isinstance(r, dict), "invalid event")
        key = r["receipt"]
        check(isinstance(key, str) and key and key not in receipts, "missing or duplicate receipt")
        receipts.add(key)
        check(r["event"] != "write_failed", "failed save, discard affected comparison")
        runs.setdefault((r["party"], number(r, "run", True)), []).append(r)
    check(runs, "empty ledger")
    return [reconcile(rows) for rows in runs.values()]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ledger", type=Path)
    args = parser.parse_args()
    try:
        with args.ledger.open(encoding="utf-8") as file:
            print(json.dumps(report(file), indent=2))
    except (OSError, ValueError, KeyError, TypeError) as exc:
        parser.error(str(exc))
