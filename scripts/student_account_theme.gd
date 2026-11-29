extends RefCounted

const NAVY := Color("#0B2545")
const AMBER := Color("#FFB400")
const PAPER := Color("#F9FAFC")
const INK := Color("#122A47")
const MUTED := Color("#475A70")
const BORDER := Color("#AAB8C6")
const WHITE := Color("#FFFFFF")
const FONT = preload("res://assets/branding/inter-variable.woff2")

static func surface(fill: Color, border := Color.TRANSPARENT, width := 0, radius := 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style

static func make() -> Theme:
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 16
	var bold := FontVariation.new()
	bold.base_font = FONT
	bold.variation_embolden = 0.45

	var brand := surface(NAVY, Color.TRANSPARENT, 0, 0)
	brand.set_content_margin_all(20)
	var workspace := surface(PAPER, Color.TRANSPARENT, 0, 0)
	workspace.set_content_margin_all(18)
	var compact_workspace := workspace.duplicate() as StyleBoxFlat
	compact_workspace.content_margin_top = 36
	var masthead := surface(NAVY, Color.TRANSPARENT, 0, 10)
	masthead.set_content_margin_all(10)
	theme.set_type_variation("AccountBrand", "PanelContainer")
	theme.set_type_variation("AccountWorkspace", "PanelContainer")
	theme.set_type_variation("AccountWorkspaceCompact", "AccountWorkspace")
	theme.set_type_variation("AccountMasthead", "PanelContainer")
	theme.set_stylebox("panel", "AccountBrand", brand)
	theme.set_stylebox("panel", "AccountWorkspace", workspace)
	theme.set_stylebox("panel", "AccountWorkspaceCompact", compact_workspace)
	theme.set_stylebox("panel", "AccountMasthead", masthead)
	var app_bar := surface(NAVY)
	app_bar.content_margin_top = 3
	app_bar.content_margin_bottom = 3
	theme.set_type_variation("StudentAppBar", "PanelContainer")
	theme.set_stylebox("panel", "StudentAppBar", app_bar)
	theme.set_type_variation("StudentClassCard", "PanelContainer")
	theme.set_stylebox("panel", "StudentClassCard", surface(WHITE, Color("#D5DEE9"), 1))

	theme.set_color("font_color", "Label", INK)
	theme.set_type_variation("AccountHeading", "Label")
	theme.set_font("font", "AccountHeading", bold)
	theme.set_font_size("font_size", "AccountHeading", 30)
	theme.set_type_variation("AccountDescription", "Label")
	theme.set_color("font_color", "AccountDescription", MUTED)
	theme.set_type_variation("AccountBrandHeading", "AccountHeading")
	theme.set_font_size("font_size", "AccountBrandHeading", 25)
	theme.set_color("font_color", "AccountBrandHeading", WHITE)
	theme.set_type_variation("AccountBrandDescription", "Label")
	theme.set_font_size("font_size", "AccountBrandDescription", 14)
	theme.set_color("font_color", "AccountBrandDescription", Color("#D4E0EE"))

	theme.set_type_variation("AccountNotice", "PanelContainer")
	theme.set_stylebox("panel", "AccountNotice", surface(Color("#EAF2FC"), Color("#A4BDDB"), 1))
	theme.set_type_variation("AccountError", "PanelContainer")
	theme.set_stylebox("panel", "AccountError", surface(Color("#FFF0F0"), Color("#C27B80"), 1))
	theme.set_type_variation("AccountErrorText", "Label")
	theme.set_color("font_color", "AccountErrorText", Color("#832E38"))

	var focus := surface(Color.TRANSPARENT, Color("#17599A"), 2)
	theme.set_font("font", "Button", bold)
	theme.set_stylebox("normal", "Button", surface(AMBER))
	theme.set_stylebox("hover", "Button", surface(Color("#FFC344")))
	theme.set_stylebox("pressed", "Button", surface(Color("#E9A400")))
	theme.set_stylebox("disabled", "Button", surface(Color("#E4E9F0")))
	theme.set_stylebox("focus", "Button", focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state, "Button", NAVY)
	theme.set_color("font_disabled_color", "Button", MUTED)
	theme.set_type_variation("AccountLink", "Button")
	theme.set_stylebox("normal", "AccountLink", surface(Color.TRANSPARENT))
	theme.set_stylebox("hover", "AccountLink", surface(Color("#EAF2FC")))
	theme.set_stylebox("pressed", "AccountLink", surface(Color("#DDEAF8")))
	theme.set_type_variation("StudentAppBarAction", "Button")
	theme.set_stylebox("normal", "StudentAppBarAction", surface(Color("#E8EFFB"), Color.TRANSPARENT, 0, 24))
	theme.set_stylebox("hover", "StudentAppBarAction", surface(Color("#D4E2F8"), Color.TRANSPARENT, 0, 24))
	theme.set_stylebox("pressed", "StudentAppBarAction", surface(Color("#C0D3EF"), Color.TRANSPARENT, 0, 24))
	theme.set_stylebox("focus", "StudentAppBarAction", surface(Color.TRANSPARENT, AMBER, 2, 24))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(state, "StudentAppBarAction", NAVY)

	theme.set_type_variation("AccountFieldLabel", "Label")
	theme.set_font("font", "AccountFieldLabel", bold)
	theme.set_font_size("font_size", "AccountFieldLabel", 14)
	theme.set_type_variation("AccountSectionHeading", "AccountFieldLabel")
	theme.set_font_size("font_size", "AccountSectionHeading", 20)
	for type in ["LineEdit", "OptionButton"]:
		theme.set_stylebox("normal", type, surface(WHITE, BORDER, 1))
		theme.set_stylebox("focus", type, focus)
		theme.set_color("font_color", type, INK)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	theme.set_color("caret_color", "LineEdit", NAVY)
	theme.set_stylebox("hover", "OptionButton", surface(WHITE, Color("#17599A"), 1))
	theme.set_stylebox("pressed", "OptionButton", surface(Color("#EAF2FC"), Color("#17599A"), 1))
	theme.set_stylebox("panel", "PopupMenu", surface(WHITE, BORDER, 1))
	theme.set_constant("v_separation", "PopupMenu", 18)
	theme.set_stylebox("hover", "PopupMenu", surface(Color("#EAF2FC")))
	theme.set_color("font_color", "PopupMenu", INK)
	theme.set_color("font_hover_color", "PopupMenu", INK)
	theme.set_color("font_disabled_color", "PopupMenu", MUTED)

	var track := surface(Color("#E4E9F0"))
	var fill := surface(AMBER)
	track.set_content_margin_all(0)
	fill.set_content_margin_all(0)
	theme.set_stylebox("background", "ProgressBar", track)
	theme.set_stylebox("fill", "ProgressBar", fill)

	var scrollbar := surface(Color("#E4E9F0"))
	var grabber := surface(Color("#8195AA"))
	scrollbar.set_content_margin_all(4)
	grabber.set_content_margin_all(4)
	theme.set_stylebox("scroll", "VScrollBar", scrollbar)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(state, "VScrollBar", grabber)
	var nav := surface(WHITE, Color("#D5DEE9"), 1, 12)
	nav.set_content_margin_all(5)
	theme.set_type_variation("StudentNav", "PanelContainer")
	theme.set_stylebox("panel", "StudentNav", nav)
	theme.set_type_variation("StudentNavTab", "Button")
	theme.set_stylebox("normal", "StudentNavTab", surface(Color.TRANSPARENT))
	theme.set_stylebox("hover", "StudentNavTab", surface(Color("#EAF2FC")))
	theme.set_stylebox("pressed", "StudentNavTab", surface(AMBER))
	return theme
