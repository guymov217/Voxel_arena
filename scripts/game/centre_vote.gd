extends RefCounted
## Host-only agreement. An unanswered invite never adds a condition to a bout.
const LIMIT_MS := 10000
var ticket := 0
var expires := 0
var ballots := {}
var opts := {}

func begin(request: int, peers: Array, now: int, fight: Dictionary) -> void:
	ticket = request
	expires = now + LIMIT_MS
	opts = fight.duplicate(true)
	ballots.clear()
	for id in peers:
		ballots[int(id)] = null

func reply(id: int, envelope) -> void:
	if not ballots.has(id) or ballots[id] != null or not (envelope is Dictionary):
		return
	if envelope.get("ticket") != ticket or not (envelope.get("accept") is bool):
		return
	ballots[id] = envelope.accept

## -1 = launch the original fight, 0 = wait, 1 = everybody accepted.
func result(now: int, connected: Array) -> int:
	if now >= expires or connected.size() != ballots.size() or ballots.values().has(false):
		return -1
	for id in connected:
		if not ballots.has(int(id)):
			return -1
	return 0 if ballots.values().has(null) else 1
