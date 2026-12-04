extends RefCounted
## Einheitlicher Look für alle Menüs und Anzeigen: Farben, Panels, Knöpfe, Tastensymbole.
## Alle Fenster setzen `theme = UIStyle.theme()` auf ihren obersten Control-Knoten.

const BG := Color(0.07, 0.11, 0.19, 0.9)
const BG_LIGHT := Color(0.12, 0.18, 0.29, 0.95)
const BORDER := Color(0.36, 0.62, 0.95, 0.55)
const ACCENT := Color(0.38, 0.78, 1.0)
const GOLD := Color(1.0, 0.82, 0.3)
const GOOD := Color(0.42, 0.9, 0.5)
const BAD := Color(1.0, 0.45, 0.4)
const WARN := Color(1.0, 0.75, 0.3)
const TEXT := Color(0.95, 0.97, 1.0)
const MUTED := Color(0.68, 0.75, 0.86)

static var _theme: Theme
static var _bold: FontVariation


## Fette Variante der Standardschrift (für Überschriften und Zahlen).
static func bold_font() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.9
	return _bold


static func panel(bg := BG, radius := 16, border := BORDER, border_width := 2, margin := 18) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 3)
	s.anti_aliasing = true
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 24
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "PanelContainer", panel())
	t.set_stylebox("panel", "Panel", panel())
	# Knöpfe: kräftig, rund, mit Hover.
	var normal := panel(Color(0.2, 0.42, 0.75), 12, Color(0.5, 0.75, 1.0, 0.6), 2, 12)
	normal.shadow_size = 4
	var hover := normal.duplicate()
	hover.bg_color = Color(0.27, 0.53, 0.9)
	hover.border_color = Color(0.8, 0.92, 1.0)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.15, 0.33, 0.6)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.18, 0.21, 0.27)
	disabled.border_color = Color(0.3, 0.33, 0.4)
	disabled.shadow_size = 0
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color(1, 1, 1, 0.7)
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(12)
	for b in ["Button", "CheckBox"]:
		t.set_stylebox("normal", b, normal if b == "Button" else StyleBoxEmpty.new())
		t.set_stylebox("hover", b, hover if b == "Button" else StyleBoxEmpty.new())
		t.set_stylebox("pressed", b, pressed if b == "Button" else StyleBoxEmpty.new())
		t.set_stylebox("disabled", b, disabled if b == "Button" else StyleBoxEmpty.new())
		t.set_stylebox("focus", b, focus)
		t.set_color("font_color", b, TEXT)
		t.set_color("font_hover_color", b, Color.WHITE)
		t.set_color("font_pressed_color", b, Color.WHITE)
		t.set_color("font_disabled_color", b, Color(0.55, 0.6, 0.68))
	t.set_font("font", "Button", bold_font())
	# Eingabefeld
	var edit := panel(Color(0.04, 0.07, 0.13), 10, Color(0.36, 0.62, 0.95, 0.6), 2, 10)
	edit.shadow_size = 0
	t.set_stylebox("normal", "LineEdit", edit)
	var edit_focus := edit.duplicate()
	edit_focus.border_color = ACCENT
	t.set_stylebox("focus", "LineEdit", edit_focus)
	t.set_color("font_color", "LineEdit", TEXT)
	# Fortschrittsbalken
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0, 0, 0, 0.45)
	bar_bg.set_corner_radius_all(8)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = ACCENT
	bar_fill.set_corner_radius_all(8)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	# Schieberegler
	var slider := StyleBoxFlat.new()
	slider.bg_color = Color(0, 0, 0, 0.45)
	slider.set_corner_radius_all(6)
	slider.content_margin_top = 6
	slider.content_margin_bottom = 6
	var slider_fill := slider.duplicate()
	slider_fill.bg_color = ACCENT
	t.set_stylebox("slider", "HSlider", slider)
	t.set_stylebox("grabber_area", "HSlider", slider_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)
	_theme = t
	return t


static func label(text: String, size := 24, color := TEXT, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", bold_font())
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Label mit dunkler Kontur (für Texte direkt über dem 3D-Bild).
static func outlined(text: String, size := 24, color := TEXT, bold := false) -> Label:
	var l := label(text, size, color, bold)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", maxi(4, size / 5))
	return l


## Tastensymbol, z. B. [E].
static func keycap(key: String, size := 20) -> PanelContainer:
	var p := PanelContainer.new()
	var s := panel(Color(0.93, 0.95, 1.0), 7, Color(0.55, 0.62, 0.75), 2, 0)
	s.content_margin_left = 9
	s.content_margin_right = 9
	s.content_margin_top = 1
	s.content_margin_bottom = 3
	s.shadow_size = 0
	s.border_width_bottom = 4
	p.add_theme_stylebox_override("panel", s)
	p.add_child(label(key, size, Color(0.1, 0.13, 0.2), true))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Farbiger Punkt/Quadrat (z. B. für Wäschestücke).
static func swatch(color: Color, size := 18, radius := 5) -> Panel:
	var p := Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = color.darkened(0.45)
	s.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size = Vector2(size, size)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Zahl mit Tausenderpunkten: 1234567 → „1.234.567“.
static func money(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if v < 0 else "") + s + out


static func num(v: float) -> String:
	if is_equal_approx(v, round(v)):
		return str(int(round(v)))
	return ("%.1f" % v).replace(".", ",")
