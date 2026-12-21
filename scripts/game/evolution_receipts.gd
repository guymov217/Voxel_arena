extends RefCounted
## A party's pending settlements and each guest's saved acknowledgments.

const OUTBOX := "coop_evo_outbox"
const PAID := "evo_guest_receipts_paid"
const LATEST := "evo_guest_result_id"
const PENDING_LIMIT := 32
const PAID_LIMIT := 64

static func attempt(id, run: int, revision: int) -> int:
	if not id is String or id.length() > 96:
		return 0
	var parts: PackedStringArray = id.split("/")
	if parts.size() != 6 or parts[0] != str(run) or parts[4] != str(revision):
		return 0
	for index in [1, 2, 3, 5]:
		var value := parts[index].to_int()
		if value <= 0 or str(value) != parts[index]:
			return 0
	return parts[5].to_int()

## Coordinates sent with a report or receipt must agree with the attempt.
## JSON loads whole numbers as floats, so compare the value before conversion.
static func coordinates_match(id: String, data: Dictionary, require_fields := true) -> bool:
	var parts := id.split("/")
	if parts.size() != 6:
		return false
	var keys := ["lap", "stage", "bout"]
	for i in keys.size():
		var expected := parts[i + 1].to_int()
		var upper := 2147483647 if i == 0 else Ladder.BOUTS.size()
		if expected < 1 or expected > upper or parts[i + 1] != str(expected):
			return false
		if not require_fields and not data.has(keys[i]):
			continue
		var value = data.get(keys[i])
		if not (value is int or value is float) or not is_finite(float(value)) or float(value) != float(expected):
			return false
	return true

## Read only whitelisted facts from the host. The guest applies the counts to
## their own mission board. An older packet has no counts but still identifies its boss.
static func apply_credit(result: Dictionary, packet: Dictionary) -> void:
	result.boss = GateChoice.boss_bout(int(result.bout))
	result.personal_kills = 0
	result.missions = {}
	var credit = packet.get("credit")
	if not credit is Dictionary:
		return
	result.personal_kills = clampi(int(Net.num(credit.get("kills"))), 0, Data.PARTY_FOES_MAX)
	var counts = credit.get("missions")
	if counts is Dictionary:
		for mission in Yard.MISSIONS.values():
			var n := clampi(int(Net.num(counts.get(mission.kind))), 0, int(mission.count))
			if n > 0:
				result.missions[mission.kind] = n

static func outbox() -> Array:
	var records = Save.get_value(OUTBOX, [])
	return records if records is Array else []

## The host calls this inside the same write as progression and the reward roster.
static func keep(recipients: Dictionary, run: int, revision: int) -> void:
	var records := outbox().filter(func(row): return row is Dictionary and attempt(row.get("id"), run, revision) > 0)
	for player in recipients:
		var result: Dictionary = recipients[player]
		if attempt(result.get("id"), run, revision) == 0:
			continue
		if records.any(func(row): return row.player == player and row.id == result.id):
			continue
		var row := result.duplicate(true)
		row.player = player
		records.append(row)
	Save.set_value(OUTBOX, records.slice(-PENDING_LIMIT))

static func pending(player: String, run: int, revision: int) -> Dictionary:
	for row in outbox():
		if row is Dictionary and row.get("player") == player and attempt(row.get("id"), run, revision) > 0:
			return row
	return {}

static func acknowledge(player: String, id: String, run: int, revision: int) -> bool:
	if attempt(id, run, revision) == 0:
		return false
	var records := outbox()
	for index in records.size():
		var row = records[index]
		if row is Dictionary and row.get("player") == player and row.get("id") == id:
			# It is safe to persist this deletion with the next normal save. A crash may resend it.
			records.remove_at(index)
			return true
	return false

static func paid_ids() -> Array:
	var ids = Save.get_value(PAID, [])
	return ids if ids is Array else []

static func is_paid(id: String) -> bool:
	var ids := paid_ids()
	if Save.get_value(LATEST, "") == id or ids.has(id):
		return true
	# A host can retain only 32 pending results. Once 64 newer awards have
	# settled, a replay outside that window must not become payable again.
	var run := Save.evolution_run(true)
	var revision := Save.evolution_revision(true)
	var serial := attempt(id, run, revision)
	if serial <= 0 or ids.size() < PAID_LIMIT:
		return false
	return ids.all(func(old): return attempt(old, run, revision) >= serial)

static func mark(id: String, serial: int, run: int, revision: int) -> void:
	var ids := (paid_ids() + [id]).filter(func(old): return attempt(old, run, revision) > 0)
	if ids.size() > PAID_LIMIT:
		ids.sort_custom(func(a, b): return attempt(a, run, revision) < attempt(b, run, revision))
		ids = ids.slice(-PAID_LIMIT)
	Save.set_value(PAID, ids)
	if serial > attempt(Save.get_value(LATEST), run, revision):
		Save.set_value(LATEST, id)
