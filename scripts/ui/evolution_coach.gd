extends RefCounted
## The coach shows planned effects and handles the oldest personal reward first.

const Skills = preload("res://scripts/game/evolution_skills.gd")

static func build(menu, v: VBoxContainer) -> void:
	var session = menu.evo_skill_session
	var personal: Dictionary = session.profile()
	v.add_child(UIStyle.title("Combat skills", 30))
	if menu._can_evo_lesson():
		v.add_child(UIStyle.button("Try the yard lesson", menu._start_evo_lesson, true))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(550, 390)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)
	_style_choices(body, personal, session)
	if not personal.pending.is_empty():
		_offer(body, personal, session)
	_collection(body, personal, session)
	v.add_child(UIStyle.button("Return to the yard", menu._close_overlay))

static func _heading(parent: Control, text: String) -> void:
	parent.add_child(UIStyle.label(text, 18, UIStyle.GOLD))

static func _body(parent: Control, text: String) -> void:
	var label := UIStyle.label(text, 15, UIStyle.TEXT)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)

static func _style_choices(body: VBoxContainer, personal: Dictionary, session) -> void:
	_heading(body, "Specialization")
	_body(body, Loc.t("Favor a skill family in future rewards. Equipment and training remain available."))
	var row := HFlowContainer.new()
	body.add_child(row)
	for style in Skills.STYLES:
		var title := String(Skills.STYLES[style])
		if style == personal.style:
			title = Loc.t("Selected: %s") % Loc.t(title)
		row.add_child(UIStyle.button(title, func(): session.request("style", {"id": style}), style == personal.style))
	if not personal.style.is_empty():
		row.add_child(UIStyle.button("No preference", func(): session.request("style", {"id": ""})))

static func _replacement(parent: Control, equipped: Array) -> OptionButton:
	var pick := OptionButton.new()
	pick.add_item(Loc.t("Keep the current skills equipped"))
	for id in equipped:
		pick.add_item(Loc.t("Replace %s") % Loc.t(String(Skills.SKILLS[id][1])))
		pick.set_item_metadata(pick.item_count - 1, id)
	parent.add_child(pick)
	return pick

static func _effect(id: String, level: int) -> String:
	var spec: Array = Skills.SKILLS[id]
	return Loc.t(String(spec[2])) % spec[3][level - 1]

static func _card(parent: Control, id: String, level: int) -> void:
	var rank := "I" if level == 1 else "II"
	_heading(parent, Loc.t("%s · rank %s") % [Loc.t(String(Skills.SKILLS[id][1])), rank])
	_body(parent, _effect(id, level))

static func _offer(body: VBoxContainer, personal: Dictionary, session) -> void:
	var receipt: Dictionary = personal.pending[0]
	var bout: Dictionary = Ladder.bout(int(receipt.bout))
	var boss_title := Ladder.foe_name(bout.get("foes", []))
	_heading(body, Loc.t("Boss reward · %s") % boss_title)
	_body(body, Loc.t("%d pending. You can return to the coach when you are ready.") % personal.pending.size())
	var pick: OptionButton
	if personal.equipped.size() >= Skills.slots(personal.receipts.size()):
		pick = _replacement(body, personal.equipped)
	for id in receipt.offer:
		var option := HBoxContainer.new()
		option.add_theme_constant_override("separation", 14)
		body.add_child(option)
		var effect := VBoxContainer.new()
		effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		effect.add_theme_constant_override("separation", 2)
		option.add_child(effect)
		if Skills.SKILLS.has(id):
			_card(effect, id, int(personal.ranks.get(id, 0)) + 1)
		else:
			_heading(effect, String(Skills.FINISHES.get(id, "Trophy finish")))
			_body(effect, Loc.t("A cosmetic finish for this boss and campaign lap."))
		var select := func():
			var replace_id := "" if pick == null or pick.selected <= 0 else str(pick.get_item_metadata(pick.selected))
			session.request("choose", {"id": id, "receipt": receipt.id, "replace": replace_id})
		var choose := UIStyle.button("Choose", select, true)
		choose.custom_minimum_size.x = 126
		choose.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		option.add_child(choose)

static func _collection(body: VBoxContainer, personal: Dictionary, session) -> void:
	var slots := Skills.slots(personal.receipts.size())
	_heading(body, Loc.t("Equipped skills · %d/%d") % [personal.equipped.size(), slots])
	if slots < 3:
		_body(body, Loc.t("Slots unlock at your first, second, and fourth boss wins."))
	if not personal.trophies.is_empty():
		_heading(body, Loc.t("Trophy finishes: %d") % personal.trophies.size())
		for receipt in personal.trophies.keys().slice(-16):
			var bits: PackedStringArray = String(receipt).split("/")
			var bout := Ladder.bout(bits[2].to_int())
			var title := Ladder.foe_name(bout.get("foes", []))
			var finish := String(Skills.FINISHES[personal.trophies[receipt]])
			_body(body, "%s · %s · %s" % [title, Loc.t(finish), bits[1]])
	if personal.ranks.is_empty():
		return
	var pick: OptionButton
	if personal.equipped.size() >= slots:
		pick = _replacement(body, personal.equipped)
	for id in personal.ranks:
		_card(body, id, int(personal.ranks[id]))
		var equipped: bool = personal.equipped.has(id)
		var change := func():
			var replace_id := "" if pick == null or pick.selected <= 0 else str(pick.get_item_metadata(pick.selected))
			session.request("equip", {"id": id, "replace": replace_id, "equipped": not equipped})
		body.add_child(UIStyle.button("Unequip" if equipped else "Equip", change))
