class_name Hud
extends CanvasLayer
## Anzeige: Geld, Popcorn in der Hand, Fadenkreuz und Steuerungshinweise.

var _money_label: Label
var _carry_label: Label
var _context_label: Label
var _location_label: Label
var _finale_label: Label
var _leave_button: Button
## Wird von der Spielszene gesetzt: zurück ins Menü.
var leave_action: Callable


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_money_label = _label(root, 56, Color(1.0, 0.85, 0.2))
	_money_label.position = Vector2(32, 20)
	_carry_label = _label(root, 32, Color.WHITE)
	_carry_label.position = Vector2(36, 100)
	_location_label = _label(root, 24, Color(0.85, 0.85, 1.0))
	_location_label.position = Vector2(36, 146)

	_finale_label = _label(root, 44, Color(1.0, 0.85, 0.2))
	_finale_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_finale_label.offset_top = 24
	_finale_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finale_label.grow_horizontal = Control.GROW_DIRECTION_BOTH

	var crosshair := _label(root, 32, Color.WHITE)
	crosshair.text = "+"
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_context_label = _label(root, 30, Color(0.6, 1.0, 0.6))
	_context_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_context_label.offset_top = -140
	_context_label.offset_bottom = -100
	_context_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_context_label.grow_horizontal = Control.GROW_DIRECTION_BOTH

	var help := _label(root, 20, Color(1, 1, 1, 0.8))
	help.text = "WASD laufen · Maus umsehen · Leertaste springen · Linksklick halten: aufsammeln · Rechtsklick: werfen · E: Mülleimer / Shop · Esc: Maus freigeben"
	help.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	help.offset_top = -50
	help.offset_bottom = -20
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.grow_horizontal = Control.GROW_DIRECTION_BOTH

	_leave_button = Button.new()
	_leave_button.text = "Zurück zum Menü"
	_leave_button.add_theme_font_size_override("font_size", 26)
	_leave_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_leave_button.offset_left = -300
	_leave_button.offset_top = 24
	_leave_button.offset_right = -24
	_leave_button.visible = false
	_leave_button.pressed.connect(func(): if leave_action.is_valid(): leave_action.call())
	root.add_child(_leave_button)

	GameState.money_changed.connect(_on_money_changed)
	GameState.upgrades_changed.connect(_refresh_info)
	GameState.finale_changed.connect(_refresh_info)
	_on_money_changed(GameState.money)
	_refresh_info()


func _process(_delta: float) -> void:
	# Nur sichtbar, wenn die Maus frei ist (nach Esc) und kein anderes Menü offen ist.
	_leave_button.visible = Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and not get_tree().get_nodes_in_group("open_menu").size()


func bind_player(player: Player) -> void:
	player.carried_changed.connect(_on_carried_changed)
	player.interact_hint_changed.connect(_on_interact_hint_changed)
	_on_carried_changed(player.carried, player.hand_capacity)


func _label(parent: Control, size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", maxi(4, size / 6))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _on_money_changed(amount: int) -> void:
	_money_label.text = "%d $" % amount


func _on_carried_changed(count: int, capacity: int) -> void:
	_carry_label.text = "%s: %d / %d Popcorn" % [GameState.current("container").name, count, capacity]
	_carry_label.add_theme_color_override("font_color", Color(1.0, 0.5, 0.4) if count >= capacity else Color.WHITE)


func _on_interact_hint_changed(text: String) -> void:
	_context_label.text = text


func _refresh_info() -> void:
	_location_label.text = "%s  ·  %d $ pro Popcorn" % [Locations.hall_title(GameState.levels.hall), GameState.popcorn_value()]
	match GameState.finale:
		GameState.Finale.RUNNING:
			_finale_label.text = "Gala-Premiere! Noch %d Popcorn" % GameState.finale_remaining
		_:
			_finale_label.text = ""
