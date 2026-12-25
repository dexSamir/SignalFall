extends Control
## Last Haven main menu with 4-tab bottom navigation (Phase 6).
## Tabs: Home, World (green cleared regions + Archive), Crew (archetypes + pet), Arsenal (weapons + evolutions).

const BLACKOUT_SCENE_PATH: String = "res://scenes/blackout_district.tscn"

const COL_BG_CARD: Color = Color(0.085, 0.105, 0.145, 0.96)
const COL_BG_CARD_ALT: Color = Color(0.068, 0.082, 0.115, 0.92)
const COL_BG_CLEARED: Color = Color(0.065, 0.16, 0.115, 0.96)
const COL_AMBER: Color = Color(0.95, 0.72, 0.25, 1.0)
const COL_GREEN: Color = Color(0.26, 0.92, 0.56, 1.0)
const COL_CYAN: Color = Color(0.38, 0.85, 1.0, 1.0)
const COL_MUTED: Color = Color(0.62, 0.68, 0.78, 1.0)
const COL_BORDER_DIM: Color = Color(0.24, 0.29, 0.38, 0.85)
const COL_LOCKED: Color = Color(0.45, 0.49, 0.56, 0.85)

enum MenuTab { HOME, WORLD, CREW, ARSENAL, BAZAR }

const REGIONS: Array[Dictionary] = [
	{
		"id": "blackout_district",
		"name": "Blackout District",
		"desc": "Sönmüş enerji sektoru — 3 generator, 1 evakuasiya nöqtəsi.",
		"unlocked": true,
	},
	{
		"id": "old_city",
		"name": "Old City",
		"desc": "Dağılmış yaşayış məhəllələri (növbəti fəsil).",
		"unlocked": false,
	},
	{
		"id": "iron_depot",
		"name": "Iron Depot",
		"desc": "Ağır sənaye anbarları və güclü dəstələr (növbəti fəsil).",
		"unlocked": false,
	},
]

const ARCHIVE_NOTES: Array[Dictionary] = [
	{"id": "note_lumen_01", "title": "Radio Qeydi #01 — Sönmə Gecəsi", "preview": "Project Lumen generatorları birinci dalğanı dayandıra bilmədi..."},
	{"id": "note_lumen_02", "title": "Lab Qeydi #04 — Hound & Stalker", "preview": "Mutant heyvanlar güclü işıq sahəsinə girəndə sürətini itirir."},
	{"id": "note_lumen_03", "title": "Evakuasiya Protokolu — Sector B", "preview": "Yalnız ən azı bir mayak yandırıldıqdan sonra siqnal açılır."},
]

const CREW_ARCHETYPES: Array[Dictionary] = [
	{
		"id": "scout",
		"name": "Scout",
		"role": "Sürətli kəşfiyyatçı · Fənər partlayışı və çevik dash.",
		"unlocked": true,
	},
	{
		"id": "medic",
		"name": "Medic",
		"role": "Sığınacaq həkimi · HP bərpası və müdafiə aurası.",
		"unlocked": false,
	},
	{
		"id": "engineer",
		"name": "Engineer",
		"role": "Texnik · Generatorların tez yanması və dron gücü.",
		"unlocked": false,
	},
]

const PETS: Array[Dictionary] = [
	{"id": "echo", "name": "Echo", "desc": "Kəşfiyyat dronu — XP maqnit radiusunu dəstəkləyən yoldaş."},
	{"id": "beacon", "name": "Beacon", "desc": "Mini mayak dronu — qaranlıqda yol göstərən işıq yoldaşı."},
]

const BASE_WEAPONS: Array[Dictionary] = [
	{"id": "pulse_caster", "name": "PulseCaster", "role": "Sürətli tək-hədəf enerji impulsları və knockback.", "synergy": "Light Beacon → Solar Focus"},
	{"id": "thunder_core", "name": "Thunder Core", "role": "Düşmənlər arasında zəncirvari elektrik zərbəsi.", "synergy": "Light Beacon → Aurora Field"},
	{"id": "orbit_disc", "name": "Orbit Disc", "role": "Oyunçu ətrafında fırlanan müdafiə və kəsmə diskləri.", "synergy": "Yaxın məsafə nəzarəti"},
	{"id": "light_beacon", "name": "Light Beacon", "role": "Müvəqqəti işıq zonası · Davamlı zədə + Hound/Stalker yavaşlatma.", "synergy": "PulseCaster / Thunder Core"},
	{"id": "greatsword", "name": "Iron Cleaver", "role": "Berserk tərzi ağır qılınc · 140° qövs, güclü knockback və 0.045s hitstop.", "synergy": "Ağır kütlə nəzarəti"},
]

const SKILL_DEFS: Array[Dictionary] = [
	{"id": "power", "name": "Güc +", "desc": "Bütün silahların zədəsini +10%/Lv artırır."},
	{"id": "speed", "name": "Sürət +", "desc": "Oyunçunun hərəkət sürətini +6%/Lv artırır."},
	{"id": "health", "name": "HP +", "desc": "Maksimum sağlamlığı +20/Lv artırır."},
]

const EVOLUTIONS: Array[Dictionary] = [
	{"id": "solar_focus", "name": "Solar Focus", "recipe": "PulseCaster + Light Beacon", "desc": "Deşici (piercing) qızılı işıq şüası + yüksək crit şansı."},
	{"id": "aurora_field", "name": "Aurora Field", "recipe": "Thunder Core + Light Beacon", "desc": "İşıq zonasındakı bütün düşmənlərə periodik zəncirvari partlayış."},
]

var _active_tab: MenuTab = MenuTab.HOME

@onready var _content_root: VBoxContainer = $Layout/BodyMargin/ScrollArea/ContentRoot
@onready var _home_tab: Button = $Layout/BottomBar/NavRow/HomeTab
@onready var _world_tab: Button = $Layout/BottomBar/NavRow/WorldTab
@onready var _crew_tab: Button = $Layout/BottomBar/NavRow/CrewTab
@onready var _arsenal_tab: Button = $Layout/BottomBar/NavRow/ArsenalTab
@onready var _bazar_tab: Button = $Layout/BottomBar/NavRow/BazarTab


func _ready() -> void:
	GameManager.return_to_menu()
	_home_tab.pressed.connect(func() -> void: _switch_tab(MenuTab.HOME))
	_world_tab.pressed.connect(func() -> void: _switch_tab(MenuTab.WORLD))
	_crew_tab.pressed.connect(func() -> void: _switch_tab(MenuTab.CREW))
	_arsenal_tab.pressed.connect(func() -> void: _switch_tab(MenuTab.ARSENAL))
	_bazar_tab.pressed.connect(func() -> void: _switch_tab(MenuTab.BAZAR))
	_render_current_tab()


func _switch_tab(tab: MenuTab) -> void:
	SoundManager.play_sfx(&"ui_click", -4.0, 0.96, 1.04, 1.0, 45)
	_active_tab = tab
	_render_current_tab()


func _render_current_tab() -> void:
	for child in _content_root.get_children():
		child.queue_free()

	_update_nav_button_styles()

	match _active_tab:
		MenuTab.HOME:
			_build_home_tab()
		MenuTab.WORLD:
			_build_world_tab()
		MenuTab.CREW:
			_build_crew_tab()
		MenuTab.ARSENAL:
			_build_arsenal_tab()
		MenuTab.BAZAR:
			_build_bazar_tab()


func _update_nav_button_styles() -> void:
	var tabs: Array[Dictionary] = [
		{"btn": _home_tab, "tab": MenuTab.HOME},
		{"btn": _world_tab, "tab": MenuTab.WORLD},
		{"btn": _crew_tab, "tab": MenuTab.CREW},
		{"btn": _arsenal_tab, "tab": MenuTab.ARSENAL},
		{"btn": _bazar_tab, "tab": MenuTab.BAZAR},
	]
	for item in tabs:
		var btn: Button = item["btn"]
		var is_active: bool = item["tab"] == _active_tab
		btn.add_theme_stylebox_override("normal", _make_box_style(
			Color(0.18, 0.14, 0.08, 0.98) if is_active else Color(0.08, 0.1, 0.14, 0.92),
			COL_AMBER if is_active else COL_BORDER_DIM,
			2 if is_active else 1,
			14
		))
		btn.add_theme_stylebox_override("hover", _make_box_style(
			Color(0.22, 0.17, 0.09, 0.98) if is_active else Color(0.12, 0.15, 0.2, 0.95),
			COL_AMBER,
			2,
			14
		))
		btn.add_theme_color_override("font_color", COL_AMBER if is_active else COL_MUTED)


# --- Tab Builders ---

func _build_home_tab() -> void:
	# Status row: Loot + Discovered Notes.
	var stats_row: HBoxContainer = HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 14)
	stats_row.add_child(_make_stat_tile("QƏNİMƏT", "%d" % GameManager.loot_bank, COL_AMBER))
	stats_row.add_child(_make_stat_tile("KREDİT", "%d" % GameManager.credits_bank, COL_GREEN))
	stats_row.add_child(_make_stat_tile(
		"NOTLAR",
		"%d/%d" % [GameManager.discovered_notes.size(), ARCHIVE_NOTES.size()],
		COL_CYAN
	))
	_content_root.add_child(stats_row)

	# Selected region card.
	var region_data: Dictionary = _find_region(GameManager.selected_region_id)
	var region_id: String = str(region_data.get("id", "blackout_district"))
	var cleared: bool = GameManager.is_region_cleared(region_id)
	var pct: int = 100 if cleared else 0

	var region_card: PanelContainer = _make_card(
		COL_BG_CLEARED if cleared else COL_BG_CARD,
		COL_GREEN if cleared else COL_AMBER,
		3
	)
	var rv: VBoxContainer = _make_vbox(12)
	var tag: Label = _make_label(
		"SEÇİLMİŞ BÖLGƏ  •  %s" % ("TƏMİZLƏNMİŞ (100%)" if cleared else "QARANLIQ (0%)"),
		22,
		COL_GREEN if cleared else COL_AMBER
	)
	var rname: Label = _make_label(str(region_data.get("name", "Blackout District")), 42, Color.WHITE)
	var rdesc: Label = _make_label(str(region_data.get("desc", "")), 25, COL_MUTED, true)

	var bar: ProgressBar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 22)
	bar.max_value = 100.0
	bar.value = float(pct)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("fill", _make_box_style(COL_GREEN if cleared else COL_AMBER, Color.TRANSPARENT, 0, 8))

	var loadout_line: Label = _make_label(
		"Heyət: %s  |  Dron: %s  |  Silah: %s" % [
			_capitalize_id(GameManager.selected_character_id),
			_capitalize_id(GameManager.selected_pet_id),
			_get_weapon_display_name(GameManager.selected_weapon_id),
		],
		22,
		COL_CYAN,
		true
	)

	rv.add_child(tag)
	rv.add_child(rname)
	rv.add_child(rdesc)
	rv.add_child(bar)
	rv.add_child(loadout_line)
	region_card.add_child(rv)
	_content_root.add_child(region_card)

	# Large primary action button.
	var play_btn: Button = Button.new()
	play_btn.custom_minimum_size = Vector2(0, 118)
	play_btn.text = "EXPEDITION  /  BAŞLA"
	play_btn.add_theme_font_size_override("font_size", 38)
	play_btn.add_theme_color_override("font_color", Color(0.05, 0.06, 0.08))
	play_btn.add_theme_stylebox_override("normal", _make_box_style(COL_AMBER, Color(1.0, 0.88, 0.55), 2, 18))
	play_btn.add_theme_stylebox_override("hover", _make_box_style(Color(1.0, 0.8, 0.36), Color.WHITE, 2, 18))
	play_btn.add_theme_stylebox_override("pressed", _make_box_style(Color(0.82, 0.6, 0.18), Color.WHITE, 2, 18))
	play_btn.pressed.connect(_on_start_expedition_pressed)
	_content_root.add_child(play_btn)

	# Last run summary card.
	var summary_card: PanelContainer = _make_card(COL_BG_CARD_ALT, COL_BORDER_DIM, 2)
	var sv: VBoxContainer = _make_vbox(10)
	sv.add_child(_make_label("SON RUN XÜLASƏSİ", 24, COL_AMBER))

	if GameManager.last_run_summary.is_empty():
		sv.add_child(_make_label("Hələ tamamlanmış ekspedisiya yoxdur. Blackout District-dən başla.", 24, COL_MUTED, true))
	else:
		var s: Dictionary = GameManager.last_run_summary
		var evac: bool = bool(s.get("evacuated", false))
		var status_text: String = "EVAKUASIYA UĞURLU" if evac else "MƏĞLUBİYYƏT (%s)" % str(s.get("killer_type", "naməlum"))
		sv.add_child(_make_label(status_text, 28, COL_GREEN if evac else Color(0.95, 0.38, 0.38)))
		sv.add_child(_make_label(
			"Bölgə: %s  |  Vaxt: %.1fs  |  Dalğa: %d\nGenerator: %d/%d  |  Loot: +%d (itki: %d)" % [
				str(s.get("region_id", "blackout_district")),
				float(s.get("time_sec", 0.0)),
				int(s.get("wave", 1)),
				int(s.get("generators_lit", 0)),
				int(s.get("total_generators", 3)),
				int(s.get("loot_retained", 0)),
				int(s.get("loot_lost", 0)),
			],
			23,
			Color(0.86, 0.9, 0.95),
			true
		))
	summary_card.add_child(sv)
	_content_root.add_child(summary_card)


func _build_world_tab() -> void:
	_content_root.add_child(_make_label("BÖLGƏ XƏRİTƏSİ", 28, COL_AMBER))

	for i in range(REGIONS.size()):
		var reg: Dictionary = REGIONS[i]
		var rid: String = str(reg["id"])
		var unlocked: bool = bool(reg["unlocked"])
		var cleared: bool = GameManager.is_region_cleared(rid)
		var is_selected: bool = GameManager.selected_region_id == rid

		var bg: Color = COL_BG_CLEARED if cleared else (COL_BG_CARD if unlocked else COL_BG_CARD_ALT)
		var border: Color = COL_GREEN if cleared else (COL_AMBER if is_selected else COL_BORDER_DIM)
		var card: PanelContainer = _make_card(bg, border, 3 if (cleared or is_selected) else 2)
		var v: VBoxContainer = _make_vbox(10)

		var top: HBoxContainer = HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		var title: Label = _make_label(str(reg["name"]), 32, Color.WHITE if unlocked else COL_LOCKED)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var badge_text: String = "TƏMİZLƏNMİŞ" if cleared else ("AKTİV" if unlocked else "KİLİDLİ")
		var badge_col: Color = COL_GREEN if cleared else (COL_AMBER if unlocked else COL_LOCKED)
		var badge: Label = _make_label(badge_text, 22, badge_col)
		top.add_child(title)
		top.add_child(badge)

		v.add_child(top)
		v.add_child(_make_label(str(reg["desc"]), 23, COL_MUTED if unlocked else COL_LOCKED, true))

		if unlocked:
			var sel_btn: Button = Button.new()
			sel_btn.custom_minimum_size = Vector2(0, 62)
			sel_btn.text = "SEÇİLDİ" if is_selected else "BU BÖLGƏNİ SEÇ"
			sel_btn.disabled = is_selected
			sel_btn.add_theme_font_size_override("font_size", 24)
			sel_btn.pressed.connect(func() -> void:
				SoundManager.play_sfx(&"ui_click", -4.0, 0.96, 1.04, 1.0, 45)
				GameManager.select_region(rid)
				_render_current_tab()
			)
			v.add_child(sel_btn)

		card.add_child(v)
		_content_root.add_child(card)

		if i < REGIONS.size() - 1:
			var connector: Label = _make_label("│", 26, COL_GREEN if cleared else COL_BORDER_DIM)
			connector.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_content_root.add_child(connector)

	# Archive / Project Lumen section.
	_content_root.add_child(_make_label("ARXİV  •  PROJECT LUMEN NOTLARI", 26, COL_CYAN))
	for note in ARCHIVE_NOTES:
		var nid: String = str(note["id"])
		var found: bool = GameManager.discovered_notes.has(nid)
		var ncard: PanelContainer = _make_card(COL_BG_CARD_ALT, COL_CYAN if found else COL_BORDER_DIM, 2)
		var nv: VBoxContainer = _make_vbox(6)
		nv.add_child(_make_label(str(note["title"]) if found else "Şifrələnmiş Siqnal (%s)" % nid, 24, COL_CYAN if found else COL_LOCKED))
		nv.add_child(_make_label(str(note["preview"]) if found else "Ekspedisiya zamanı kəşf et.", 21, COL_MUTED if found else COL_LOCKED, true))
		ncard.add_child(nv)
		_content_root.add_child(ncard)


func _build_crew_tab() -> void:
	_content_root.add_child(_make_label("PERSONAJ ARXETİPLƏRİ", 28, COL_AMBER))

	for member in CREW_ARCHETYPES:
		var cid: String = str(member["id"])
		var unlocked: bool = bool(member["unlocked"])
		var selected: bool = GameManager.selected_character_id == cid
		var card: PanelContainer = _make_card(
			COL_BG_CARD if unlocked else COL_BG_CARD_ALT,
			COL_AMBER if selected else COL_BORDER_DIM,
			3 if selected else 2
		)
		var v: VBoxContainer = _make_vbox(10)
		var row: HBoxContainer = HBoxContainer.new()
		var title: Label = _make_label(str(member["name"]), 32, Color.WHITE if unlocked else COL_LOCKED)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var status: Label = _make_label("SEÇİLDİ" if selected else ("AÇIQ" if unlocked else "KİLİDLİ"), 22, COL_AMBER if selected else (COL_GREEN if unlocked else COL_LOCKED))
		row.add_child(title)
		row.add_child(status)
		v.add_child(row)
		v.add_child(_make_label(str(member["role"]), 23, COL_MUTED if unlocked else COL_LOCKED, true))

		if unlocked:
			var btn: Button = Button.new()
			btn.custom_minimum_size = Vector2(0, 62)
			btn.text = "AKTİV" if selected else "SEÇ"
			btn.disabled = selected
			btn.add_theme_font_size_override("font_size", 24)
			btn.pressed.connect(func() -> void:
				SoundManager.play_sfx(&"ui_click", -4.0, 0.96, 1.04, 1.0, 45)
				GameManager.select_character(cid)
				_render_current_tab()
			)
			v.add_child(btn)

		card.add_child(v)
		_content_root.add_child(card)

	_content_root.add_child(_make_label("PET / DRON YUVASI", 28, COL_CYAN))
	var pet_row: HBoxContainer = HBoxContainer.new()
	pet_row.add_theme_constant_override("separation", 16)
	for pet in PETS:
		var pid: String = str(pet["id"])
		var selected: bool = GameManager.selected_pet_id == pid
		var pcard: PanelContainer = _make_card(COL_BG_CARD, COL_CYAN if selected else COL_BORDER_DIM, 3 if selected else 2)
		pcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pv: VBoxContainer = _make_vbox(10)
		pv.add_child(_make_label(str(pet["name"]), 28, COL_CYAN if selected else Color.WHITE))
		pv.add_child(_make_label(str(pet["desc"]), 21, COL_MUTED, true))
		var pbtn: Button = Button.new()
		pbtn.custom_minimum_size = Vector2(0, 58)
		pbtn.text = "SEÇİLDİ" if selected else "SEÇ"
		pbtn.disabled = selected
		pbtn.add_theme_font_size_override("font_size", 22)
		pbtn.pressed.connect(func() -> void:
			SoundManager.play_sfx(&"ui_click", -4.0, 0.96, 1.04, 1.0, 45)
			GameManager.select_pet(pid)
			_render_current_tab()
		)
		pv.add_child(pbtn)
		pcard.add_child(pv)
		pet_row.add_child(pcard)
	_content_root.add_child(pet_row)


func _build_arsenal_tab() -> void:
	_content_root.add_child(_make_label("BAŞLANĞIC SİLAHLARI (5 ƏSAS)", 28, COL_AMBER))

	for w in BASE_WEAPONS:
		var wid: String = str(w["id"])
		var selected: bool = GameManager.selected_weapon_id == wid
		var card: PanelContainer = _make_card(COL_BG_CARD, COL_AMBER if selected else COL_BORDER_DIM, 3 if selected else 2)
		var v: VBoxContainer = _make_vbox(8)

		var row: HBoxContainer = HBoxContainer.new()
		var title: Label = _make_label(str(w["name"]), 30, Color.WHITE)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var badge: Label = _make_label("SEÇİLDİ" if selected else "HAZIR", 22, COL_AMBER if selected else COL_MUTED)
		row.add_child(title)
		row.add_child(badge)

		v.add_child(row)
		v.add_child(_make_label(str(w["role"]), 23, COL_MUTED, true))
		v.add_child(_make_label("Sinerji: %s" % str(w["synergy"]), 21, COL_CYAN, true))

		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(0, 58)
		btn.text = "BAŞLANĞIC SİLAH" if selected else "BAŞLANĞIC SEÇ"
		btn.disabled = selected
		btn.add_theme_font_size_override("font_size", 22)
		btn.pressed.connect(func() -> void:
			SoundManager.play_sfx(&"ui_click", -4.0, 0.96, 1.04, 1.0, 45)
			GameManager.select_weapon(wid)
			_render_current_tab()
		)
		v.add_child(btn)

		card.add_child(v)
		_content_root.add_child(card)

	_content_root.add_child(_make_label("EVOLUSİYA / FUSION (2)", 28, COL_GREEN))
	for evo in EVOLUTIONS:
		var ecard: PanelContainer = _make_card(COL_BG_CLEARED, COL_GREEN, 2)
		var ev: VBoxContainer = _make_vbox(8)
		ev.add_child(_make_label("%s  ★ EVOLUSİYA" % str(evo["name"]), 28, COL_GREEN))
		ev.add_child(_make_label("Resept: %s" % str(evo["recipe"]), 22, COL_AMBER))
		ev.add_child(_make_label(str(evo["desc"]), 22, Color(0.86, 0.93, 0.89), true))
		ecard.add_child(ev)
		_content_root.add_child(ecard)


func _build_bazar_tab() -> void:
	_content_root.add_child(_make_label("BAZA / BAZAR  (LDoE MÜBADİLƏ)", 28, COL_AMBER))

	var res_row: HBoxContainer = HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 16)
	res_row.add_child(_make_stat_tile("QƏNİMƏT (Salvage)", "%d" % GameManager.loot_bank, COL_AMBER))
	res_row.add_child(_make_stat_tile("KREDİT", "%d" % GameManager.credits_bank, COL_GREEN))
	_content_root.add_child(res_row)

	# Salvage -> Credit exchange card.
	var market_card: PanelContainer = _make_card(COL_BG_CARD, COL_AMBER, 2)
	var mv: VBoxContainer = _make_vbox(12)
	mv.add_child(_make_label("QƏNİMƏT SATIŞI  •  1 Qənimət = %d Kredit" % GameManager.SALVAGE_SELL_RATE, 24, COL_AMBER))
	mv.add_child(_make_label("Düşmənlərdən toplanan qəniməti sataraq bacarıqları yüksəlt.", 22, COL_MUTED, true))

	var sell_row: HBoxContainer = HBoxContainer.new()
	sell_row.add_theme_constant_override("separation", 14)

	var sell_10_btn: Button = Button.new()
	sell_10_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_10_btn.custom_minimum_size = Vector2(0, 68)
	sell_10_btn.text = "10 SAT (+%d)" % (10 * GameManager.SALVAGE_SELL_RATE)
	sell_10_btn.disabled = GameManager.loot_bank < 10
	sell_10_btn.add_theme_font_size_override("font_size", 24)
	sell_10_btn.pressed.connect(func() -> void:
		SoundManager.play_sfx(&"ui_click", -3.0, 0.96, 1.06, 1.0, 50)
		GameManager.sell_salvage(10)
		_render_current_tab()
	)

	var sell_all_btn: Button = Button.new()
	sell_all_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_all_btn.custom_minimum_size = Vector2(0, 68)
	sell_all_btn.text = "HAMISINI SAT (+%d)" % (GameManager.loot_bank * GameManager.SALVAGE_SELL_RATE)
	sell_all_btn.disabled = GameManager.loot_bank <= 0
	sell_all_btn.add_theme_font_size_override("font_size", 24)
	sell_all_btn.pressed.connect(func() -> void:
		SoundManager.play_sfx(&"ui_click", -2.0, 0.96, 1.06, 1.0, 50)
		GameManager.sell_salvage(GameManager.loot_bank)
		_render_current_tab()
	)

	sell_row.add_child(sell_10_btn)
	sell_row.add_child(sell_all_btn)
	mv.add_child(sell_row)
	market_card.add_child(mv)
	_content_root.add_child(market_card)

	# Player permanent skill upgrades.
	_content_root.add_child(_make_label("OYUNÇU BACARIQLARI (DAİMİ)", 28, COL_GREEN))
	for skill in SKILL_DEFS:
		var sid: String = str(skill["id"])
		var lvl: int = GameManager.get_skill_level(sid)
		var is_max: bool = lvl >= GameManager.MAX_SKILL_LEVEL
		var cost: int = GameManager.get_skill_upgrade_cost(sid)
		var can_buy: bool = (not is_max) and (GameManager.credits_bank >= cost)

		var scard: PanelContainer = _make_card(COL_BG_CLEARED if is_max else COL_BG_CARD, COL_GREEN if can_buy or is_max else COL_BORDER_DIM, 2)
		var sv: VBoxContainer = _make_vbox(10)
		var header_row: HBoxContainer = HBoxContainer.new()
		var stitle: Label = _make_label(str(skill["name"]), 30, Color.WHITE)
		stitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sbadge: Label = _make_label("Lv %d / %d" % [lvl, GameManager.MAX_SKILL_LEVEL], 24, COL_GREEN if is_max else COL_AMBER)
		header_row.add_child(stitle)
		header_row.add_child(sbadge)

		sv.add_child(header_row)
		sv.add_child(_make_label(str(skill["desc"]), 22, COL_MUTED, true))

		var up_btn: Button = Button.new()
		up_btn.custom_minimum_size = Vector2(0, 62)
		up_btn.text = "MAKSİMUM" if is_max else "YÜKSƏLT  (%d Kredit)" % cost
		up_btn.disabled = not can_buy
		up_btn.add_theme_font_size_override("font_size", 24)
		up_btn.pressed.connect(func() -> void:
			if GameManager.upgrade_skill(sid):
				SoundManager.play_sfx(&"generator_lit", -4.0, 0.98, 1.06, 1.0, 80)
				_render_current_tab()
		)
		sv.add_child(up_btn)
		scard.add_child(sv)
		_content_root.add_child(scard)


# --- Actions & Helpers ---

func _on_start_expedition_pressed() -> void:
	SoundManager.play_sfx(&"ui_click", -2.0, 0.98, 1.04, 1.0, 80)
	GameManager.start_run(
		GameManager.selected_region_id,
		GameManager.selected_character_id,
		GameManager.selected_weapon_id,
		GameManager.TOTAL_GENERATORS_DEFAULT
	)
	get_tree().change_scene_to_file(BLACKOUT_SCENE_PATH)


func _make_stat_tile(title: String, value: String, accent: Color) -> PanelContainer:
	var card: PanelContainer = _make_card(COL_BG_CARD, accent, 2)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v: VBoxContainer = _make_vbox(6)
	v.add_child(_make_label(title, 20, COL_MUTED))
	v.add_child(_make_label(value, 38, accent))
	card.add_child(v)
	return card


func _make_card(bg: Color, border: Color, border_width: int) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_box_style(bg, border, border_width, 16, 24, 20))
	return panel


func _make_box_style(
	bg: Color,
	border: Color,
	border_width: int,
	radius: int,
	pad_x: float = 16.0,
	pad_y: float = 12.0
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_width
	sb.border_width_top = border_width
	sb.border_width_right = border_width
	sb.border_width_bottom = border_width
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _make_vbox(separation: int) -> VBoxContainer:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", separation)
	return vb


func _make_label(text_val: String, font_size: int, color: Color, wrap: bool = false) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text_val
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	if wrap:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lbl


func _find_region(region_id: String) -> Dictionary:
	for reg in REGIONS:
		if str(reg["id"]) == region_id:
			return reg
	return REGIONS[0]


func _get_weapon_display_name(weapon_id: String) -> String:
	for w in BASE_WEAPONS:
		if str(w["id"]) == weapon_id:
			return str(w["name"])
	return _capitalize_id(weapon_id)


func _capitalize_id(raw: String) -> String:
	return raw.replace("_", " ").capitalize()
