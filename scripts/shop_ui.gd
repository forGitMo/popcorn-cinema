extends CanvasLayer
## Büro: eine Karte pro Upgrade-Linie mit Stufen-Punkten, „Als Nächstes“ und Kaufen-Knopf.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Upgrades := preload("res://scripts/upgrades.gd")
const UI := preload("res://scripts/ui_style.gd")

signal closed

## Kurzbeschreibung jeder Linie (was sie bewirkt).
const LINE_HELP := {
	"korb": "Mehr Wäsche auf einmal tragen",
	"seife": "Schneller schrubben, bügeln, falten",
	"kunden": "Mehr Kundschaft, bessere Preise",
	"strom": "Strom für Maschinen",
	"band": "Schnellere Förderbänder",
	"technik": "Schnellere Maschinen",
	"gebaeude": "Mehr Platz zum Bauen",
}

var _rows := {}
var _panel: PanelContainer
var _money_label: Label
var _progress_label: Label
var _title: Label
## Welche Upgrade-Linien gerade angezeigt werden.
var _lines: Array = _Upgrades.LINE_ORDER


func _ready() -> void:
	layer = 10
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UI.theme()
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.03, 0.08, 0.6)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UI.panel(Color(0.07, 0.11, 0.19, 0.97), 22, UI.BORDER, 2, 26))
	center.add_child(_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	_panel.add_child(vbox)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	vbox.add_child(head)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tv)
	_title = UI.label("Büro: Upgrades", 38, UI.TEXT, true)
	tv.add_child(_title)
	_progress_label = UI.label("", 18, UI.MUTED)
	tv.add_child(_progress_label)
	var money := PanelContainer.new()
	money.add_theme_stylebox_override("panel", UI.panel(Color(0.2, 0.16, 0.05, 0.9), 14, UI.GOLD, 2, 12))
	money.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(money)
	_money_label = UI.label("", 30, UI.GOLD, true)
	money.add_child(_money_label)
	var close := Button.new()
	close.text = "✕"
	close.custom_minimum_size = Vector2(56, 56)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.add_theme_font_size_override("font_size", 26)
	close.pressed.connect(close_shop)
	head.add_child(close)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	vbox.add_child(grid)
	for line in _Upgrades.LINE_ORDER:
		_rows[line] = _make_card(grid, line)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(foot)
	foot.add_child(UI.keycap("E", 16))
	foot.add_child(UI.label("oder", 18, UI.MUTED))
	foot.add_child(UI.keycap("Esc", 16))
	foot.add_child(UI.label("schließen", 18, UI.MUTED))

	GameState.money_changed.connect(_on_money_changed)
	GameState.upgrades_changed.connect(_refresh)


func _make_card(parent: Control, line: String) -> Dictionary:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	card.add_theme_stylebox_override("panel", UI.panel(UI.BG_LIGHT, 16, Color(0.36, 0.62, 0.95, 0.35), 2, 16))
	parent.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	info.add_child(top)
	var cat := UI.label(_Upgrades.LINE_NAMES[line].to_upper(), 16, UI.ACCENT, true)
	cat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(cat)
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 4)
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pips)
	var cur := UI.label("", 26, UI.TEXT, true)
	info.add_child(cur)
	var desc := UI.label("", 17, UI.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 330
	info.add_child(desc)
	var button := Button.new()
	button.custom_minimum_size = Vector2(170, 76)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(_on_buy.bind(line))
	row.add_child(button)
	return {"card": card, "cur": cur, "desc": desc, "button": button, "pips": pips}


func _on_buy(line: String) -> void:
	var nxt := GameState.next_upgrade(line)
	if nxt.is_empty() or not GameState.can_afford(nxt.cost):
		Sfx.play("deny")
		return
	Sfx.play("buy")
	GameState.request_buy(line)
	var card: Control = _rows[line].card
	card.pivot_offset = card.size / 2.0
	var tw := card.create_tween()
	tw.tween_property(card, "scale", Vector2.ONE * 1.04, 0.08)
	tw.tween_property(card, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_money_changed(_amount: int) -> void:
	if visible:
		_refresh()


func open_shop(lines: Array = _Upgrades.LINE_ORDER, title := "Büro: Upgrades") -> void:
	_lines = lines
	_title.text = title
	for line in _rows:
		_rows[line].card.visible = _lines.has(line)
	visible = true
	add_to_group("open_menu")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2.ONE * 0.92
	_panel.modulate.a = 0.0
	var tw := _panel.create_tween().set_parallel()
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.12)


func close_shop() -> void:
	if not visible:
		return
	visible = false
	remove_from_group("open_menu")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		close_shop()


func _refresh() -> void:
	_money_label.text = "%s $" % UI.money(GameState.money)
	_progress_label.text = "Welt %d %% sauber  ·  Alles auf Maximum = Spiel geschafft" % int(round(GameState.world_progress() * 100.0))
	for line in _lines:
		var row: Dictionary = _rows[line]
		var stages: Array = _Upgrades.LINES[line]
		var level: int = GameState.levels[line]
		var cur := GameState.current(line)
		var nxt := GameState.next_upgrade(line)
		row.cur.text = cur.name
		# Stufen-Punkte: gefüllt = gekauft.
		var pips: HBoxContainer = row.pips
		for c in pips.get_children():
			c.queue_free()
		for i in range(1, stages.size()):
			var col := UI.GOLD if i <= level else Color(1, 1, 1, 0.15)
			pips.add_child(UI.swatch(col, 12, 6))
		var button: Button = row.button
		if nxt.is_empty():
			row.desc.text = LINE_HELP[line] + " – alles gekauft!"
			button.text = "MAX"
			button.disabled = true
			button.remove_theme_stylebox_override("disabled")
			var gold := UI.panel(Color(0.45, 0.35, 0.08), 12, UI.GOLD, 2, 12)
			gold.shadow_size = 0
			button.add_theme_stylebox_override("disabled", gold)
			button.add_theme_color_override("font_disabled_color", UI.GOLD)
		else:
			row.desc.text = "Als Nächstes: %s – %s" % [nxt.name, nxt.desc]
			var afford := GameState.can_afford(nxt.cost)
			button.text = "Kaufen\n%s $" % UI.money(nxt.cost)
			button.disabled = not afford
			button.remove_theme_color_override("font_disabled_color")
			button.remove_theme_stylebox_override("disabled")
			if afford:
				var green := UI.panel(Color(0.18, 0.6, 0.32), 12, Color(0.6, 1.0, 0.7, 0.7), 2, 12)
				green.shadow_size = 4
				var green_h := green.duplicate()
				green_h.bg_color = Color(0.24, 0.72, 0.4)
				button.add_theme_stylebox_override("normal", green)
				button.add_theme_stylebox_override("hover", green_h)
			else:
				button.remove_theme_stylebox_override("normal")
				button.remove_theme_stylebox_override("hover")
				button.add_theme_color_override("font_disabled_color", Color(1.0, 0.6, 0.55))
