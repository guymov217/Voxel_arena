extends Node
## --headless --fixed-fps 120 -- --probe tissue_blows
## Compare BLOW lines across builds. Tissue faces are logged separately.
func _ready() -> void:
	seed(57)
	Combat.canonical = true
	Physique.forced = "human"
	var m := Match.new()
	add_child(m)
	m.setup({"mode":"training", "training":{"enemy":"none"}, "headless":true, "seed":9, "decrees":[], "hazards":[]})
	for model in Data.beasts.keys() + ["cyclops","giant","minotaur","troll","titan","medusa","talos"]:
		var e = m.spawn_beast({"beast":model,"team":2,"pos":Vector3(0,.1,8),"yaw":PI}) if Data.beasts.has(model) else m.spawn_fighter(m.enemy_spec({"e":model,"boss":true},0,1))
		var f: Fighter = e.f
		var p := f.torso
		for part in f.parts:
			part.freeze = true
		var start := p.alive_count
		var peak := 0
		for k in 5:
			strike(f, k)
			peak = maxi(peak, p.fine.get("tissue_open", {}).size())
			print("BLOW ",model," ",k," ",p.alive_count," ",hash([p.alive,p.bone,p.organ,p.hp,p.bleed,f.blood,Match.pack_parts(f.parts)]))
		print("BACK ",model," removed=", start-p.alive_count, " peak=", peak)
		m._remove_entity(e)
		await get_tree().process_frame
	get_tree().quit()

static func strike(f: Fighter, k: int) -> void:
	var p := f.torso
	var basis := p.global_basis.orthonormalized()
	var d := (basis * Vector3(-.1,-1.,.05)).normalized()
	var local := p.half_ext * Vector3(.08,.93,-.42+.17*k)
	var hit := {"impulse":110.+k*10., "type":"edge", "hardness":.9, "sharpness":.7,
		"point":p.global_transform*local, "dir":d, "axis":basis.z, "edge":d, "heavy":1.,
		"wsz":1., "weapon":true, "mass":2.4, "blade":Vector3(.02,.06,1.)}
	p.hp = 100000.
	f.apply_hit(p, hit)
