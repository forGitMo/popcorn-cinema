class_name ShopUI
extends CanvasLayer
## Upgrade-Shop: eine Zeile pro Upgrade-Linie mit Kaufen-Knopf.

signal closed

var _rows := {}
var _panel: PanelContainer
var _money_label: Label
var _finale_row: HBoxContainer
var _finale_button: Button


func _ready() -> void:
	layer = 10
	visible = false
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.45)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_sibling(bg)
	center.move_to_front()

	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.18, 0.1, 0.22)
	style.border_color = Color(1.0, 0.8, 0.2)
	style.set_border_width_all(4)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(28)
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	_panel.add_child(vbox)
	var title := _label("Kino-Shop", 48, Color(1.0, 0.85, 0.2))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	_money_label = _label("", 30, Color.WHITE)
	_money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_money_label)

	for line in Upgrades.LINE_ORDER:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 24)
		var info := VBoxContainer.new()
		info.custom_minimum_size.x = 620
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var head := _label("", 30, Color.WHITE)
		var desc := _label("", 22, Color(0.85, 0.85, 0.9))
		info.add_child(head)
		info.add_child(desc)
		row.add_child(info)
		var button := Button.new()
		button.custom_minimum_size = Vector2(240, 64)
		button.add_theme_font_size_override("font_size", 26)
		button.pressed.connect(_on_buy.bind(line))
		row.add_child(button)
		vbox.add_child(row)
		_rows[line] = {"head": head, "desc": desc, "button": button}

	# Finale, nur im letzten Saal sichtbar.
	_finale_row = HBoxContainer.new()
	_finale_row.add_theme_constant_override("separation", 24)
	var finale_info := _label("Gala-Premiere: %d Popcorn regnen von der Decke. Räumt alles weg, um das Spiel zu gewinnen!" % Locations.FINALE_POPCORN, 24, Color(1.0, 0.85, 0.2))
	finale_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	finale_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_finale_row.add_child(finale_info)
	_finale_button = Button.new()
	_finale_button.custom_minimum_size = Vector2(240, 64)
	_finale_button.add_theme_font_size_override("font_size", 26)
	_finale_button.pressed.connect(func():
		GameState.request_finale()
		close_shop())
	_finale_row.add_child(_finale_button)
	vbox.add_child(_finale_row)

	var close := Button.new()
	close.text = "Schließen (E)"
	close.add_theme_font_size_override("font_size", 24)
	close.pressed.connect(close_shop)
	vbox.add_child(close)

	GameState.money_changed.connect(_on_money_changed)
	GameState.upgrades_changed.connect(_refresh)
	GameState.finale_changed.connect(_refresh)


func _on_buy(line: String) -> void:
	var nxt := GameState.next_upgrade(line)
	if nxt.is_empty() or not GameState.can_afford(nxt.cost):
		Sfx.play("deny")
		return
	Sfx.play("buy")
	GameState.request_buy(line)


func _on_money_changed(_amount: int) -> void:
	_refresh()


func open_shop() -> void:
	visible = true
	add_to_group("open_menu")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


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
	_money_label.text = "Geld: %d $  ·  Popcorn bringt %d $" % [GameState.money, GameState.popcorn_value()]
	for line in Upgrades.LINE_ORDER:
		var row: Dictionary = _rows[line]
		var cur := GameState.current(line)
		var nxt := GameState.next_upgrade(line)
		row.head.text = "%s: %s" % [Upgrades.LINE_NAMES[line], cur.name]
		if line == "hall":
			row.head.text = "Saal: %s" % Locations.hall_title(GameState.levels.hall)
		if nxt.is_empty():
			row.desc.text = "Letzter Saal erreicht." if line == "hall" else "Alles gekauft."
			row.button.text = "Maximum"
			row.button.disabled = true
		else:
			row.desc.text = "Nächstes: %s. %s" % [nxt.name, nxt.desc]
			row.button.text = "%s (%d $)" % [nxt.name, nxt.cost]
			row.button.disabled = not GameState.can_afford(nxt.cost)
	_finale_row.visible = GameState.finale_available()
	_finale_button.text = "Gala starten (%d $)" % Locations.FINALE_COST
	_finale_button.disabled = not GameState.can_afford(Locations.FINALE_COST)



func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label
