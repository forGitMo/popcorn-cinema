extends CanvasLayer
## Anzeige: Geld, getragene Wäsche, Strom, Welt-Sauberkeit, Fadenkreuz, Hinweise.
##
## Aufbau:  oben links Geld + Hände/Korb, oben Mitte Welt-Fortschritt, oben rechts Strom,
## unten Mitte der Hinweis zur Station unter dem Fadenkreuz (mit Tastensymbolen).
## H blendet die Steuerung ein und aus.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Factory := preload("res://scripts/factory.gd")
const _Laundry := preload("res://scripts/laundry.gd")
const _Player := preload("res://scripts/player.gd")
const UI := preload("res://scripts/ui_style.gd")

## Farbe je Zustand (schmutzig … gefaltet) für Punkte und Texte.
const STATE_COLORS := [
	Color(0.72, 0.52, 0.32), Color(0.45, 0.75, 1.0), Color(0.85, 0.95, 1.0),
	Color(0.75, 0.6, 1.0), Color(1.0, 0.82, 0.3)]
const CONTROLS := [
	["W A S D", "laufen"], ["Leertaste", "springen"], ["E", "benutzen: nehmen, hineinlegen, verkaufen"],
	["Q", "ein Stück zurücklegen"], ["Rechtsklick", "nur herausnehmen"],
	["Linksklick", "halten: schrubben, bügeln, falten"], ["B", "Bau-Modus"], ["Esc", "Pause"], ["H", "Hilfe aus/ein"]]

var _root: Control
var _money_label: Label
var _money_sub: Label
var _shown_money := 0.0
var _money_card: PanelContainer
var _carry_title: Label
var _carry_count: Label
var _carry_slots: HFlowContainer
var _carry_list: VBoxContainer
var _carry_card: PanelContainer
var _power_bar: ProgressBar
var _power_label: Label
var _power_note: Label
var _info_label: Label
var _progress: ProgressBar
var _progress_label: Label
var _prompt: PanelContainer
var _prompt_title: Label
var _prompt_status: Label
var _prompt_actions: VBoxContainer
var _prompt_warn: Label
var _crosshair: Panel
var _cross_style: StyleBoxFlat
var _help: PanelContainer
var _help_tip: Control
var _toast: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _popups: Control
var _player: _Player
var _factory: _Factory
var _info_timer := 0.0
var _cross_ok := false


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UI.theme()
	add_child(_root)

	_popups = Control.new()
	_popups.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_popups)

	_build_left()
	_build_top()
	_build_right()
	_build_prompt()
	_build_crosshair()
	_build_help()
	_build_toast()

	GameState.money_changed.connect(_on_money_changed)
	GameState.upgrades_changed.connect(_on_upgrades_changed)
	_shown_money = GameState.money
	_on_money_changed(GameState.money)
	_refresh_progress()


func _card(margin := 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.panel(UI.BG, 14, UI.BORDER, 2, margin))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _vbox(parent: Control, sep := 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(v)
	return v


func _hbox(parent: Control, sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	return h


# --- Aufbau ------------------------------------------------------------------

func _build_left() -> void:
	var col := _vbox(_root, 10)
	col.position = Vector2(24, 20)
	col.custom_minimum_size.x = 330

	_money_card = _card(12)
	col.add_child(_money_card)
	var row := _hbox(_money_card, 12)
	var coin := _coin(40)
	row.add_child(coin)
	var mv := _vbox(row, -4)
	_money_label = UI.label("0 $", 40, UI.GOLD, true)
	mv.add_child(_money_label)
	_money_sub = UI.label("", 17, UI.MUTED)
	mv.add_child(_money_sub)

	_carry_card = _card(12)
	col.add_child(_carry_card)
	var cv := _vbox(_carry_card, 8)
	var head := _hbox(cv, 8)
	_carry_title = UI.label("Zwei Arme", 20, UI.MUTED, true)
	_carry_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_carry_title)
	_carry_count = UI.label("0 / 2", 20, UI.TEXT, true)
	head.add_child(_carry_count)
	_carry_slots = HFlowContainer.new()
	_carry_slots.add_theme_constant_override("h_separation", 5)
	_carry_slots.add_theme_constant_override("v_separation", 5)
	_carry_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(_carry_slots)
	_carry_list = _vbox(cv, 2)


func _coin(size: int) -> Control:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = UI.GOLD
	s.border_color = Color(0.75, 0.5, 0.1)
	s.set_border_width_all(3)
	s.set_corner_radius_all(size)
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size = Vector2(size, size)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := UI.label("$", int(size * 0.6), Color(0.55, 0.35, 0.05), true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _build_top() -> void:
	var card := _card(10)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	card.offset_left = -250
	card.offset_right = 250
	card.offset_top = 18
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_root.add_child(card)
	var v := _vbox(card, 6)
	var row := _hbox(v, 8)
	var t := UI.label("Saubere Klamotten für die Welt", 18, UI.MUTED, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	_progress_label = UI.label("0 %", 18, UI.ACCENT, true)
	row.add_child(_progress_label)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.max_value = 1.0
	_progress.custom_minimum_size.y = 14
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_progress)


func _build_right() -> void:
	var card := _card(12)
	card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	card.offset_left = -330
	card.offset_right = -24
	card.offset_top = 20
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_root.add_child(card)
	var v := _vbox(card, 6)
	var row := _hbox(v, 8)
	var t := UI.label("Strom", 20, UI.MUTED, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	_power_label = UI.label("0 / 0 kW", 20, UI.TEXT, true)
	row.add_child(_power_label)
	_power_bar = ProgressBar.new()
	_power_bar.show_percentage = false
	_power_bar.max_value = 1.0
	_power_bar.custom_minimum_size.y = 12
	_power_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_power_bar)
	_power_note = UI.label("", 16, UI.MUTED)
	_power_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_power_note)
	var sep := HSeparator.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sep)
	_info_label = UI.label("", 16, UI.MUTED)
	v.add_child(_info_label)


func _build_prompt() -> void:
	_prompt = PanelContainer.new()
	_prompt.add_theme_stylebox_override("panel", UI.panel(Color(0.06, 0.1, 0.17, 0.88), 16, UI.BORDER, 2, 14))
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Rechts neben dem Fadenkreuz: da schaut man ohnehin hin, und unten bleibt der
	# Korb mit der Wäsche sichtbar.
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_END
	_prompt.grow_vertical = Control.GROW_DIRECTION_END
	_prompt.offset_left = 70
	_prompt.offset_top = -30
	_root.add_child(_prompt)
	var v := _vbox(_prompt, 6)
	var head := _hbox(v, 12)
	_prompt_title = UI.label("", 24, UI.TEXT, true)
	head.add_child(_prompt_title)
	_prompt_status = UI.label("", 18, UI.MUTED)
	_prompt_status.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(_prompt_status)
	_prompt_actions = _vbox(v, 6)
	_prompt_warn = UI.label("", 19, UI.WARN, true)
	v.add_child(_prompt_warn)
	_prompt.visible = false


func _build_crosshair() -> void:
	_crosshair = Panel.new()
	_cross_style = StyleBoxFlat.new()
	_cross_style.bg_color = Color(1, 1, 1, 0.9)
	_cross_style.border_color = Color(0, 0, 0, 0.6)
	_cross_style.set_border_width_all(2)
	_cross_style.set_corner_radius_all(20)
	_crosshair.add_theme_stylebox_override("panel", _cross_style)
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_crosshair)
	_set_cross_size(10)


func _set_cross_size(s: float) -> void:
	_crosshair.offset_left = -s / 2
	_crosshair.offset_right = s / 2
	_crosshair.offset_top = -s / 2
	_crosshair.offset_bottom = s / 2


func _build_help() -> void:
	_help = _card(12)
	_help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_help.offset_left = 24
	_help.offset_bottom = -24
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_help)
	var v := _vbox(_help, 4)
	v.add_child(UI.label("Steuerung", 17, UI.ACCENT, true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 3)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(grid)
	for c in CONTROLS:
		var k := UI.keycap(c[0], 13)
		k.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		grid.add_child(k)
		grid.add_child(UI.label(c[1], 15, UI.TEXT))
	_help.visible = Settings.show_help

	# Kleiner Hinweis, wenn die Hilfe aus ist.
	_help_tip = _hbox(_root, 8)
	_help_tip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_help_tip.offset_left = 24
	_help_tip.offset_top = -56
	_help_tip.offset_bottom = -24
	_help_tip.add_child(UI.keycap("H", 15))
	_help_tip.add_child(UI.outlined("Steuerung", 17, UI.TEXT))
	_help_tip.visible = not _help.visible


func _build_toast() -> void:
	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", UI.panel(Color(0.1, 0.2, 0.12, 0.95), 18, UI.GOOD, 3, 18))
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 110
	_root.add_child(_toast)
	_toast_label = UI.label("", 34, UI.TEXT, true)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_child(_toast_label)
	_toast.visible = false


# --- Verbindungen ------------------------------------------------------------

func bind_player(player: _Player) -> void:
	_player = player
	player.carried_changed.connect(_on_carried_changed)
	player.interact_hint_changed.connect(_on_interact_hint_changed)
	_on_carried_changed(player.carried, player.capacity)


func bind_factory(factory: _Factory) -> void:
	_factory = factory
	factory.sold.connect(_on_sold)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("help"):
		_help.visible = not _help.visible
		_help_tip.visible = not _help.visible
		Settings.show_help = _help.visible
		Settings.save_settings()


func _on_money_changed(amount: int) -> void:
	if amount > _shown_money + 0.5 and _money_card.is_inside_tree():
		_money_card.pivot_offset = _money_card.size / 2.0
		var tw := _money_card.create_tween()
		tw.tween_property(_money_card, "scale", Vector2.ONE * 1.06, 0.08)
		tw.tween_property(_money_card, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_money_sub.text = "%s Stück verkauft" % UI.money(GameState.items_sold)


func _on_carried_changed(items: PackedInt32Array, capacity: int) -> void:
	_carry_title.text = GameState.current("korb").name
	_carry_count.text = "%d / %d" % [items.size(), capacity]
	var full := items.size() >= capacity
	_carry_count.add_theme_color_override("font_color", UI.WARN if full else UI.TEXT)
	for c in _carry_slots.get_children():
		c.queue_free()
	# Kästchen: eins je Platz; belegt = Farbe der Art, Rand = Zustand.
	var slot := 22 if capacity <= 10 else 14
	for i in capacity:
		var p := Panel.new()
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(5)
		s.set_border_width_all(3 if i < items.size() else 2)
		if i < items.size():
			var code := items[i]
			var col: Color = _Laundry.KINDS[_Laundry.kind_of(code)].color
			if _Laundry.state_of(code) == _Laundry.State.DIRTY:
				col = col.lerp(_Laundry.DIRT, 0.55)
			s.bg_color = col
			s.border_color = STATE_COLORS[_Laundry.state_of(code)]
		else:
			s.bg_color = Color(1, 1, 1, 0.06)
			s.border_color = Color(1, 1, 1, 0.18)
		p.add_theme_stylebox_override("panel", s)
		p.custom_minimum_size = Vector2(slot, slot)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_carry_slots.add_child(p)
	# Liste: gleiche Stücke zusammengefasst.
	for c in _carry_list.get_children():
		c.queue_free()
	var counts := {}
	var order := []
	for code in items:
		if not counts.has(code):
			order.append(code)
		counts[code] = counts.get(code, 0) + 1
	if items.is_empty():
		_carry_list.add_child(UI.label("Hände leer", 17, UI.MUTED))
	for code in order.slice(0, 5):
		var row := _hbox(_carry_list, 8)
		var st := _Laundry.state_of(code)
		row.add_child(UI.swatch(STATE_COLORS[st], 12, 6))
		row.get_child(0).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(UI.label("%d× %s" % [counts[code], _Laundry.KINDS[_Laundry.kind_of(code)].name], 17, UI.TEXT))
		row.add_child(UI.label(_Laundry.STATE_NAMES[st], 17, STATE_COLORS[st], true))
	if order.size() > 5:
		_carry_list.add_child(UI.label("…", 17, UI.MUTED))
	if full:
		_carry_list.add_child(UI.label("Voll! Tauschen geht trotzdem mit E", 15, UI.WARN))
	_carry_card.pivot_offset = Vector2(20, 20)
	if _carry_card.is_inside_tree():
		var tw := _carry_card.create_tween()
		_carry_card.scale = Vector2.ONE * 1.04
		tw.tween_property(_carry_card, "scale", Vector2.ONE, 0.15)


func _on_interact_hint_changed(hint: Dictionary) -> void:
	_cross_ok = false
	if hint.is_empty() or hint.get("title", "") == "":
		_prompt.visible = false
		return
	_prompt.visible = true
	_prompt_title.text = hint.title
	_prompt_status.text = hint.get("status", "")
	_prompt_status.visible = _prompt_status.text != ""
	for c in _prompt_actions.get_children():
		_prompt_actions.remove_child(c)
		c.queue_free()
	for a in hint.get("actions", []):
		var key: String = a[0]
		var text: String = a[1]
		var ok: bool = a[2]
		_cross_ok = _cross_ok or ok
		var row := _hbox(_prompt_actions, 10)
		if key == "+":
			row.add_child(UI.label("und", 18, UI.MUTED))
		else:
			if key.begins_with("Linksklick"):
				key = "Linksklick"
				text = "halten: " + text
			var cap := UI.keycap(key, 18)
			cap.modulate.a = 1.0 if ok else 0.45
			row.add_child(cap)
		row.add_child(UI.label(text, 21, UI.TEXT if ok else UI.MUTED, ok))
	_prompt_warn.text = hint.get("warn", "")
	_prompt_warn.visible = _prompt_warn.text != ""
	_prompt.reset_size.call_deferred()


func _process(delta: float) -> void:
	# Geld zählt sichtbar hoch.
	var target := float(GameState.money)
	if absf(_shown_money - target) > 0.5:
		_shown_money = lerpf(_shown_money, target, clampf(delta * 8.0, 0.0, 1.0))
		if absf(_shown_money - target) < 1.0:
			_shown_money = target
	else:
		_shown_money = target
	_money_label.text = "%s $" % UI.money(int(round(_shown_money)))
	# Im Bau-Modus hat das Baumenü unten Vorrang.
	var building := _player != null and _player.building
	_help.modulate.a = 0.0 if building else 1.0
	_help_tip.modulate.a = 0.0 if building else 1.0
	# Fadenkreuz: grün und größer, wenn E etwas tut.
	var want := 16.0 if _cross_ok and _prompt.visible else 9.0
	var cur := _crosshair.offset_right * 2.0
	_set_cross_size(lerpf(cur, want, clampf(delta * 14.0, 0.0, 1.0)))
	_cross_style.bg_color = UI.GOOD if _cross_ok and _prompt.visible else Color(1, 1, 1, 0.9)
	_info_timer -= delta
	if _info_timer <= 0.0:
		_info_timer = 0.25
		_refresh_info()


func _refresh_info() -> void:
	var cap := GameState.power_capacity()
	var demand := _factory.power_demand if _factory else 0.0
	_power_label.text = "%s / %s kW" % [UI.num(demand), UI.num(cap)]
	var short := demand > cap + 0.001
	_power_bar.value = clampf(demand / cap, 0.0, 1.0) if cap > 0.0 else (1.0 if demand > 0.0 else 0.0)
	var fill := UI.panel(UI.BAD if short else UI.GOOD, 6, Color.TRANSPARENT, 0, 0)
	fill.shadow_size = 0
	_power_bar.add_theme_stylebox_override("fill", fill)
	if cap <= 0.0:
		_power_note.text = "Kein Anschluss – Maschinen stehen. Im Büro kaufen!" if demand > 0.0 else "Noch kein Anschluss (Waschbecken braucht keinen)"
		_power_note.add_theme_color_override("font_color", UI.BAD if demand > 0.0 else UI.MUTED)
	elif short:
		_power_note.text = "Zu wenig! Alles läuft mit %d %%" % int(cap / demand * 100.0)
		_power_note.add_theme_color_override("font_color", UI.BAD)
	else:
		_power_note.text = GameState.current("strom").name
		_power_note.add_theme_color_override("font_color", UI.MUTED)
	_info_label.text = "%s\nKundschaft alle %s s\nBänder ×%s · Maschinen ×%s" % [
		GameState.current("gebaeude").name, UI.num(GameState.current("kunden").interval),
		UI.num(GameState.current("band").speed), UI.num(GameState.current("technik").speed)]


func _refresh_progress() -> void:
	var p := GameState.world_progress()
	if _progress.is_inside_tree() and p > _progress.value:
		_progress.create_tween().tween_property(_progress, "value", p, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_progress.value = p
	_progress_label.text = "%d %%" % int(round(p * 100.0))


func _on_upgrades_changed() -> void:
	_refresh_progress()
	_refresh_info()
	if _player:
		_on_carried_changed(_player.carried, _player.capacity)


## Kurze Einblendung oben (z. B. nach einem Kauf).
func show_banner(text: String) -> void:
	_toast_label.text = text
	_toast.visible = true
	_toast.reset_size()
	_toast.offset_left = 0
	_toast.offset_right = 0
	_toast.pivot_offset = _toast.size / 2.0
	_toast.scale = Vector2.ONE * 0.4
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = _toast.create_tween()
	_toast_tween.tween_property(_toast, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_interval(2.2)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(func(): _toast.visible = false)


## „+12 $“ über der Ausgabe, wenn sie in Sichtweite ist.
func _on_sold(cell: Vector2i, amount: int) -> void:
	Sfx.play("pay")
	if _player == null or _player.camera == null or _factory == null:
		return
	var world := _factory.to_global(_Factory.cell_center(cell) + Vector3(0, 1.4, 0))
	var cam := _player.camera
	if not cam.is_inside_tree() or cam.is_position_behind(world) or world.distance_to(cam.global_position) > 14.0:
		return
	var label := UI.outlined("+%s $" % UI.money(amount), 36, UI.GOLD, true)
	_popups.add_child(label)
	var pos := cam.unproject_position(world)
	label.position = pos - Vector2(40, 20)
	label.pivot_offset = Vector2(40, 20)
	label.scale = Vector2.ONE * 0.5
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE * 1.15, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position:y", pos.y - 140.0, 1.0).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 1.0).set_delay(0.4)
	tween.tween_callback(label.queue_free)
