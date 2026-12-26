extends CanvasLayer

# Visual editor for the weapon program. Renders each BlockNode as a GraphEdit
# GraphNode with named ports mapped onto GraphEdit's integer slots, and round-trips
# the graph back into a WeaponProgram the interpreter can run.
#
# Block definitions (ports, colors, which are unlocked) come from the BlockCatalog
# autoload. Toggle with the "toggle_block_editor" input action.

const BlockLessons := preload("res://Scripts/block_lessons.gd")
const Look := preload("res://Scripts/look.gd")
const BoardGraph := preload("res://Scripts/board_graph.gd")

# Each kind of value has its own plug shape, so the colour is never the only clue.
const PLUGS := {
	BlockCatalog.KIND_EXEC: preload("res://Assets/art/ui/port_run.svg"),
	BlockCatalog.KIND_ENEMY: preload("res://Assets/art/ui/port_enemy.svg"),
	BlockCatalog.KIND_NUMBER: preload("res://Assets/art/ui/port_number.svg"),
	BlockCatalog.KIND_BOOL: preload("res://Assets/art/ui/port_bool.svg"),
	BlockCatalog.KIND_POSITION: preload("res://Assets/art/ui/port_position.svg"),
}

signal program_applied(program: WeaponProgram)

# Palette is grouped into one dropdown per category so the toolbar stays compact no
# matter how many blocks you own. Order/labels here drive the toolbar; tweak freely.
const CATEGORY_ORDER := [
	{ "id": &"event", "label": "Events" },
	{ "id": &"control", "label": "Control" },
	{ "id": &"value", "label": "Values" },
	{ "id": &"operator", "label": "Operators" },
	{ "id": &"sensor", "label": "Sensors" },
	{ "id": &"verb", "label": "Actions" },
]

# Blocks that start a program. Only the first of each type runs (WeaponProgram.find_hat).
const LOOP_TYPES := [&"repeat", &"while"]
const HAT_TYPES := [&"on_fire_tick", &"on_kill", &"on_take_damage"]

var graph: GraphEdit
var _title: Label
var _status: Label
var _error_panel: PanelContainer
var _error_label: Label
var _category_menus: Dictionary = {}   # category id -> MenuButton
var _category_types: Dictionary = {}   # category id -> Array of types currently in its popup
var _wc: WeaponController
var _id_counter := 0
var _place_counter := 0
var _unapplied_dialog: ConfirmationDialog
var _opened_signature: Array = []      # the program as it was when the editor opened

func _init() -> void:
	# Process (and accept input) even while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pausing_overlay")

func _ready() -> void:
	_build_ui()

# Main wires us to the weapon controller so we can read/write its program directly.
func setup(weapon_controller: WeaponController) -> void:
	_wc = weapon_controller

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_block_editor"):
		if visible:
			_request_close()
		elif not SceneManager.is_overlay_open(self):
			open()
		get_viewport().set_input_as_handled()

# === UI construction ===

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color("0f1c22")
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	# Vertical split: a fixed toolbar strip on top, GraphEdit filling the rest. This
	# keeps the GraphEdit's own zoom controls clear of our toolbar (no overlap).
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 0)
	add_child(vbox)

	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _strip(SIDE_BOTTOM))
	vbox.add_child(bar)
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	bar.add_child(toolbar)

	_title = Label.new()
	_title.text = "Weapon Editor"
	_title.add_theme_font_size_override("font_size", 18)
	toolbar.add_child(_title)
	Settings.changed.connect(_show_title)
	_show_title()

	# One dropdown per category; their popups are filled in _rebuild_palette.
	for cat in CATEGORY_ORDER:
		var mb := MenuButton.new()
		mb.text = cat["label"]
		mb.flat = false
		mb.icon = _category_icon(cat["id"])
		mb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		toolbar.add_child(mb)
		mb.get_popup().id_pressed.connect(_on_palette_selected.bind(cat["id"]))
		_category_menus[cat["id"]] = mb

	# Spacer pushes Apply to the right edge.
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(spacer)

	var apply_btn := Button.new()
	apply_btn.text = "Apply & Close"
	apply_btn.icon = preload("res://Assets/art/ui/icon_enter.svg")
	apply_btn.theme_type_variation = "MainKey"
	apply_btn.pressed.connect(_on_apply)
	toolbar.add_child(apply_btn)

	graph = BoardGraph.new()
	graph.grid_pattern = GraphEdit.GRID_PATTERN_DOTS
	graph.connection_lines_thickness = 4.0
	graph.minimap_size = Vector2(200, 130)
	graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	graph.right_disconnects = true
	vbox.add_child(graph)
	graph.connection_request.connect(_on_connection_request)
	graph.disconnection_request.connect(_on_disconnection_request)
	graph.delete_nodes_request.connect(_on_delete_nodes_request)

	# Its own strip, so the text can grow without pushing the toolbar off screen.
	var status_bar := PanelContainer.new()
	status_bar.add_theme_stylebox_override("panel", _strip(SIDE_TOP))
	vbox.add_child(status_bar)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_bar.add_child(_status)

	# Red feedback box pinned to the bottom; hidden when the program has no issues.
	_error_panel = PanelContainer.new()
	var sb := Look.panel(Color("4a1530"), Look.THREAT, 2, 0)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	_error_panel.add_theme_stylebox_override("panel", sb)
	_error_label = Label.new()
	_error_label.add_theme_color_override("font_color", Color(1, 0.92, 0.92))
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_panel.add_child(_error_label)
	_error_panel.visible = false
	vbox.add_child(_error_panel)

	# Asked when closing with changes that were never applied. Cancel keeps editing.
	_unapplied_dialog = ConfirmationDialog.new()
	_unapplied_dialog.title = "Unapplied changes"
	_unapplied_dialog.dialog_text = "Your weapon hasn't been updated with these changes."
	_unapplied_dialog.ok_button_text = "Apply & Close"
	_unapplied_dialog.get_ok_button().theme_type_variation = "MainKey"
	_unapplied_dialog.cancel_button_text = "Keep Editing"
	_unapplied_dialog.add_button("Discard", false, "discard")
	_unapplied_dialog.confirmed.connect(_on_apply)
	_unapplied_dialog.custom_action.connect(_on_unapplied_dialog_action)
	add_child(_unapplied_dialog)
	get_viewport().size_changed.connect(_recentre_dialog)

# A bar across the whole window, with a line along the side that faces the board.
func _strip(side: Side) -> StyleBoxFlat:
	var strip := Look.panel(Look.PANEL, Look.EDGE, 0, 0)
	strip.set_border_width(side, 2)
	strip.content_margin_left = 16
	strip.content_margin_right = 16
	strip.content_margin_top = 8
	strip.content_margin_bottom = 8
	return strip

func _category_icon(category: StringName) -> Texture2D:
	return load("res://Assets/art/ui/icon_%s.svg" % category)

# The toolbar needs the title's room when text is larger.
func _show_title() -> void:
	_title.visible = Settings.text_size == 100

# How many of `type` are still free to place (owned minus already in the graph).
func _available(type: StringName) -> int:
	return BlockCatalog.get_owned(type) - _count_in_graph(type)

func _count_in_graph(type: StringName) -> int:
	var n := 0
	for child in graph.get_children():
		if child is GraphNode and child.get_meta("block_type") == type:
			n += 1
	return n

# Refill each category dropdown from the current inventory. Items show remaining
# counts and grey out at 0; a category with nothing owned greys out its whole menu.
func _rebuild_palette() -> void:
	_category_types.clear()
	for cat in CATEGORY_ORDER:
		var cat_id: StringName = cat["id"]
		var mb: MenuButton = _category_menus[cat_id]
		var popup := mb.get_popup()
		popup.clear()
		var types := _owned_types_in_category(cat_id)
		_category_types[cat_id] = types
		for i in types.size():
			var type: StringName = types[i]
			var spec := BlockCatalog.get_spec(type)
			var available := _available(type)
			popup.add_item("%s  (%d)" % [spec["display_name"], available], i)
			popup.set_item_icon(i, load(BlockCatalog.picture_of(type)))
			popup.set_item_icon_max_width(i, 96)
			popup.set_item_disabled(i, available <= 0)
			if available <= 0:
				popup.set_item_icon_modulate(i, Color(1, 1, 1, 0.3))
			popup.set_item_tooltip(i, _block_help(type))
		mb.disabled = types.is_empty()

func _block_help(type: StringName) -> String:
	return "%s\n\n%s" % [BlockCatalog.get_spec(type)["description"], BlockLessons.lesson_of(type)]

func _owned_types_in_category(category: StringName) -> Array:
	var out: Array = []
	for t in BlockCatalog.get_owned_types():
		var type: StringName = t
		if BlockCatalog.get_spec(type).get("category", &"") == category:
			out.append(type)
	return out

# A dropdown item was chosen: map its index back to the block type and place it.
func _on_palette_selected(item_id: int, category: StringName) -> void:
	var types: Array = _category_types.get(category, [])
	if item_id >= 0 and item_id < types.size():
		var type: StringName = types[item_id]
		_add_block(type)

func _update_status() -> void:
	var program := _build_program_from_graph()
	var hat := program.find_hat(&"on_fire_tick")
	var actions := _slowest_path(program, program.get_exec_targets(hat.id, &"next")) if hat != null else 0
	var has_loop := program.nodes.any(func(n: BlockNode) -> bool: return n.type in LOOP_TYPES)
	_status.text = "Reload: %.1fs%s      Threads: %d      Compute: %s      Number cap: %d" % [
		_wc.reload_time(actions), "+" if has_loop else "",  # loops add time we can't know yet
		BlockCatalog.threads,
		BlockCatalog.big_o_label(BlockCatalog.complexity_tier),
		BlockCatalog.number_cap,
	]

# Actions along the slowest route through the program, counting each loop body once.
func _slowest_path(program: WeaponProgram, nodes: Array[BlockNode]) -> int:
	var slowest := 0
	for node in nodes:
		var actions := 1 if BlockCatalog.is_action(node.type) else 0
		actions += maxi(
			_slowest_path(program, program.get_exec_targets(node.id, &"body")),
			_slowest_path(program, program.get_exec_targets(node.id, &"else")))
		actions += _slowest_path(program, program.get_exec_targets(node.id, &"next"))
		slowest = maxi(slowest, actions)
	return slowest

# === Open / close ===

func open() -> void:
	if _wc == null:
		push_warning("BlockEditor opened without a weapon controller; call setup() first.")
		return
	_populate(_wc.get_program())  # populate first so the palette can count placed blocks
	_opened_signature = _signature(_build_program_from_graph())
	_rebuild_palette()
	_refresh_errors()
	get_tree().paused = true
	visible = true

# Close, but check first if that would throw away changes.
func _request_close() -> void:
	if _signature(_build_program_from_graph()) == _opened_signature:
		_close()
	else:
		_unapplied_dialog.popup_centered()

# Popups are only centred when they open, so do it again if the window is resized.
func _recentre_dialog() -> void:
	if _unapplied_dialog.visible:
		_unapplied_dialog.popup_centered()

func _on_unapplied_dialog_action(action: StringName) -> void:
	if action == &"discard":
		_unapplied_dialog.hide()
		_close()

# What the program does, as comparable data. Ignores the order of blocks and wires, and
# where blocks sit, so only changes that affect the weapon count as unapplied. Position
# does matter once threads share x, because it decides which one goes first.
func _signature(program: WeaponProgram) -> Array:
	var parts: Array = []
	var shares_x := program.nodes.any(func(n: BlockNode) -> bool: return n.type in BlockCatalog.WRITES_VARIABLE)
	for node in program.nodes:
		parts.append("%s %s %s" % [node.id, node.type, node.params])
	for c in program.connections:
		parts.append(str(c))
		var branches := program.get_exec_targets(c["from_node"], c["from_port"])
		if shares_x and c["to_port"] == &"exec" and branches.size() > 1:
			parts.append("%s %s runs %s" % [c["from_node"], c["from_port"], branches.map(func(n: BlockNode) -> StringName: return n.id)])
	parts.sort()
	return parts

func _close() -> void:
	get_tree().paused = false
	visible = false

func _on_apply() -> void:
	var prog := _build_program_from_graph()
	_wc.set_program(prog)
	program_applied.emit(prog)
	_close()

# === Feedback box ===

# Re-run validation and show/hide the red box. Called on every edit. `notice` is a
# one-off message about the edit itself, shown until the next one.
func _refresh_errors(notice := "") -> void:
	if _error_panel == null:
		return
	_update_status()
	var msgs := _validate()
	if notice != "":
		msgs.push_front(notice)
	if msgs.is_empty():
		_error_panel.visible = false
		_error_label.text = ""
	else:
		var lines: Array = []
		for m in msgs:
			lines.append("⚠  " + m)
		_error_label.text = "\n".join(lines)
		_error_panel.visible = true

# Check the current graph for problems players should see.
func _validate() -> Array:
	var program := _build_program_from_graph()
	var msgs: Array = []

	# Rule 1: data inputs that aren't wired (the block can't work without them).
	for node in program.nodes:
		var spec := BlockCatalog.get_spec(node.type)
		for row in spec["rows"]:
			var left: Dictionary = row["left"]
			if left.is_empty() or left["kind"] == BlockCatalog.KIND_EXEC:
				continue
			var port_name: StringName = left["name"]
			if program.get_data_source(node.id, port_name).is_empty():
				msgs.append("%s: input '%s' isn't connected" % [spec["display_name"], port_name])

	# Rule 2: loops nested deeper than the current compute budget allows.
	var budget: int = BlockCatalog.max_loop_depth()
	var label: String = BlockCatalog.big_o_label(BlockCatalog.complexity_tier)
	for node in _overbudget_loops(program, budget):
		var sp := BlockCatalog.get_spec(node.type)
		msgs.append("%s is nested too deep for your %s budget and won't run" % [sp["display_name"], label])

	# Rule 3: extra copies of an event block, whose chains never run.
	for hat_type in HAT_TYPES:
		var count := _count_in_graph(hat_type)
		if count > 1:
			var hat_spec := BlockCatalog.get_spec(hat_type)
			msgs.append("%s: you placed %d, but only the first one placed will run" % [hat_spec["display_name"], count])
	return msgs

# Loop nodes whose nesting depth meets/exceeds the budget (so the interpreter skips them).
func _overbudget_loops(program: WeaponProgram, budget: int) -> Array:
	var over: Array = []
	var visited: Dictionary = {}
	for hat_type in HAT_TYPES:
		var hat := program.find_hat(hat_type)
		if hat != null:
			_walk_exec(program, program.get_exec_targets(hat.id, &"next"), 0, budget, visited, over)
	return over

func _walk_exec(program: WeaponProgram, nodes: Array[BlockNode], depth: int, budget: int, visited: Dictionary, over: Array) -> void:
	for node in nodes:
		if visited.has(node.id):
			continue
		visited[node.id] = true
		var t: StringName = node.type
		if t == &"repeat" or t == &"while":
			if depth >= budget:
				over.append(node)
			_walk_exec(program, program.get_exec_targets(node.id, &"body"), depth + 1, budget, visited, over)
		elif t == &"if":
			_walk_exec(program, program.get_exec_targets(node.id, &"body"), depth, budget, visited, over)
			_walk_exec(program, program.get_exec_targets(node.id, &"else"), depth, budget, visited, over)
		_walk_exec(program, program.get_exec_targets(node.id, &"next"), depth, budget, visited, over)

# === Graph <-> WeaponProgram ===

func _populate(program: WeaponProgram) -> void:
	# Free existing nodes immediately (queue_free is deferred and would clash names).
	graph.clear_connections()
	for child in graph.get_children():
		if child is GraphNode:
			graph.remove_child(child)
			child.free()

	for node in program.nodes:
		graph.add_child(_make_graph_node(node))

	for c in program.connections:
		var from_type: StringName = program.get_node_by_id(c["from_node"]).type
		var to_type: StringName = program.get_node_by_id(c["to_node"]).type
		var from_idx := _port_index(from_type, "right", c["from_port"])
		var to_idx := _port_index(to_type, "left", c["to_port"])
		if from_idx >= 0 and to_idx >= 0:
			graph.connect_node(String(c["from_node"]), from_idx, String(c["to_node"]), to_idx)

func _build_program_from_graph() -> WeaponProgram:
	var prog := WeaponProgram.new()
	# GraphEdit moves a clicked block to the end of its children, so go by the order the
	# blocks were placed. That order decides which of two identical event blocks runs.
	var blocks := graph.get_children().filter(func(child: Node) -> bool: return child is GraphNode)
	blocks.sort_custom(func(a: Node, b: Node) -> bool: return a.get_meta("place_order") < b.get_meta("place_order"))
	for gn in blocks:
		var t: StringName = gn.get_meta("block_type")
		var params := {}
		if gn.has_meta("value_spin"):
			params["value"] = int((gn.get_meta("value_spin") as SpinBox).value)
		prog.add_node(BlockNode.new(StringName(gn.name), t, params, gn.position_offset))
	for c in graph.get_connection_list():
		var from_id: StringName = c["from_node"]
		var to_id: StringName = c["to_node"]
		var from_type: StringName = prog.get_node_by_id(from_id).type
		var to_type: StringName = prog.get_node_by_id(to_id).type
		var from_port := _port_name(from_type, "right", c["from_port"])
		var to_port := _port_name(to_type, "left", c["to_port"])
		prog.connect_ports(from_id, from_port, to_id, to_port)
	return prog

func _make_graph_node(block: BlockNode) -> GraphNode:
	var spec := BlockCatalog.get_spec(block.type)
	var gn := GraphNode.new()
	gn.name = String(block.id)
	gn.title = spec["display_name"]
	gn.position_offset = block.position
	gn.tooltip_text = _block_help(block.type)
	gn.set_meta("block_type", block.type)
	_style_block(gn, block.type, spec["category"])
	_place_counter += 1
	gn.set_meta("place_order", _place_counter)

	# Removable blocks get a visible "x" in their title bar that returns them to the
	# palette. (The Delete key on a selected node does the same thing.)
	if spec.get("deletable", true):
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var close_btn := Button.new()
		close_btn.icon = preload("res://Assets/art/ui/icon_close.svg")
		close_btn.add_theme_constant_override("icon_max_width", 16)
		close_btn.add_theme_color_override("icon_normal_color", Look.DIM)
		for state in ["normal", "hover", "pressed"]:
			close_btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		close_btn.focus_mode = Control.FOCUS_NONE
		close_btn.tooltip_text = "Remove block (returns it to the palette)"
		var titlebar := gn.get_titlebar_hbox()
		titlebar.add_child(spacer)     # push the x to the right of the title
		titlebar.add_child(close_btn)
		close_btn.pressed.connect(_delete_node.bind(gn))

	var rows: Array = spec["rows"]
	for i in rows.size():
		var row: Dictionary = rows[i]
		gn.add_child(_make_row_control(row, block, gn))

		var has_left := not (row["left"] as Dictionary).is_empty()
		var has_right := not (row["right"] as Dictionary).is_empty()
		var type_left: int = row["left"]["kind"] if has_left else 0
		var type_right: int = row["right"]["kind"] if has_right else 0
		gn.set_slot(i, has_left, type_left, BlockCatalog.port_color(type_left), has_right, type_right, BlockCatalog.port_color(type_right), PLUGS[type_left], PLUGS[type_right])
	return gn

# A chip in its subject's colour, the same one as on its level-up card.
func _style_block(gn: GraphNode, type: StringName, category: StringName) -> void:
	var accent: Color = BlockLessons.TOPICS[BlockLessons.topic_of(type)]["color"]
	for selected: bool in [false, true]:
		var edge := Look.MINT if selected else accent.lerp(Look.PANEL, 0.45)
		var title := Look.panel(Look.PANEL.lerp(accent, 0.24), edge, 2, 9)
		title.corner_radius_bottom_left = 0
		title.corner_radius_bottom_right = 0
		title.border_width_bottom = 0
		title.content_margin_left = 10
		title.content_margin_right = 6
		title.content_margin_top = 5
		title.content_margin_bottom = 5
		gn.add_theme_stylebox_override("titlebar_selected" if selected else "titlebar", title)
		var body := Look.panel(Look.PANEL, edge, 2, 9)
		body.corner_radius_top_left = 0
		body.corner_radius_top_right = 0
		body.border_width_top = 0
		body.content_margin_left = 16
		body.content_margin_right = 16
		body.content_margin_top = 7
		body.content_margin_bottom = 9
		gn.add_theme_stylebox_override("panel_selected" if selected else "panel", body)
	var icon := TextureRect.new()
	icon.texture = _category_icon(category)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(18, 18)
	icon.modulate = accent
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var titlebar := gn.get_titlebar_hbox()
	titlebar.add_child(icon)
	titlebar.move_child(icon, 0)

# Build the Control for one row. Most rows are a Label; widget rows add an editor
# (e.g. the Number block's SpinBox), whose reference we stash for read-back.
func _make_row_control(row: Dictionary, block: BlockNode, gn: GraphNode) -> Control:
	if row.get("widget", "") == "int_value":
		var hb := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = row["label"]
		hb.add_child(lbl)
		var spin := SpinBox.new()
		spin.min_value = 1
		spin.max_value = BlockCatalog.number_cap  # scales as the player earns Number grants
		spin.step = 1
		spin.value = clampf(float(block.params.get("value", 1)), 1, BlockCatalog.number_cap)
		hb.add_child(spin)
		gn.set_meta("value_spin", spin)
		return hb
	# The plugs are arrows already, so drop the ones in the text, and put each word by its plug.
	var words: PackedStringArray = String(row["label"]).replace("▶", "").split(" ", false)
	if words.size() == 2 and words[0] == "exec":
		var both := HBoxContainer.new()
		both.add_theme_constant_override("separation", 28)
		both.add_child(Look.label("run", 15, Look.DIM))
		var next := Look.label("next", 15, Look.DIM)
		next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		next.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		both.add_child(next)
		return both
	var label := Look.label(" ".join(words), 15)
	if (row["left"] as Dictionary).is_empty():
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return label

# === Port name <-> slot index mapping ===

# Ports enabled on one side of a block, in slot order. Index == GraphEdit port index.
func _ports_on_side(type: StringName, side: String) -> Array:
	var result: Array = []
	for row in BlockCatalog.get_spec(type)["rows"]:
		var port: Dictionary = row[side]
		if not port.is_empty():
			result.append(port)
	return result

func _port_name(type: StringName, side: String, index: int) -> StringName:
	var ports := _ports_on_side(type, side)
	if index < 0 or index >= ports.size():
		return &""
	return ports[index]["name"]

func _port_index(type: StringName, side: String, port_name: StringName) -> int:
	var ports := _ports_on_side(type, side)
	for i in ports.size():
		if ports[i]["name"] == port_name:
			return i
	return -1

# === Toolbar / GraphEdit signal handlers ===

func _add_block(type: StringName) -> void:
	if _available(type) <= 0:
		return  # out of this block; palette button should already be disabled
	_id_counter += 1
	var id := StringName("%s_%d" % [type, _id_counter])
	var params := {}
	if type == &"number":
		params["value"] = 1
	var block := BlockNode.new(id, type, params, graph.scroll_offset + Vector2(240, 200))
	graph.add_child(_make_graph_node(block))
	_rebuild_palette()  # refresh availability counts
	_refresh_errors()

func _on_connection_request(from_node: StringName, from_port: int, to_node: StringName, to_port: int) -> void:
	if not _has_free_thread(from_node, from_port, to_node):
		_refresh_errors(_thread_limit_message())
		return
	if _closes_value_circle(from_node, to_node, to_port):
		_refresh_errors("That wire would make a circle, and a value can't be worked out from itself")
		return
	# Each input accepts a single source: drop any existing wire into this port first.
	for c in graph.get_connection_list():
		if c["to_node"] == to_node and c["to_port"] == to_port:
			graph.disconnect_node(c["from_node"], c["from_port"], c["to_node"], c["to_port"])
	graph.connect_node(from_node, from_port, to_node, to_port)
	_refresh_errors()

# Splitting an exec output into several branches takes a thread for each one. Value
# outputs can feed any number of blocks.
func _has_free_thread(from_node: StringName, from_port: int, to_node: StringName) -> bool:
	var type: StringName = graph.get_node(NodePath(from_node)).get_meta("block_type")
	if _ports_on_side(type, "right")[from_port]["kind"] != BlockCatalog.KIND_EXEC:
		return true
	var branches := graph.get_connection_list().filter(func(c: Dictionary) -> bool:
		return c["from_node"] == from_node and c["from_port"] == from_port and c["to_node"] != to_node)
	return branches.size() < BlockCatalog.threads

func _thread_limit_message() -> String:
	if BlockCatalog.threads == 1:
		return "One thread does one thing at a time. Chain blocks using 'next', or find a Multithreading upgrade"
	return "You have %d threads, so one output can split into %d branches at most" % [BlockCatalog.threads, BlockCatalog.threads]

# Whether a value wire would make a block depend on its own output. Looks back through
# everything that feeds `from_node`.
func _closes_value_circle(from_node: StringName, to_node: StringName, to_port: int) -> bool:
	if not _is_value_input(to_node, to_port):
		return false
	var sources: Array[StringName] = [from_node]
	var i := 0
	while i < sources.size():
		if sources[i] == to_node:
			return true
		for c in graph.get_connection_list():
			if c["to_node"] == sources[i] and _is_value_input(c["to_node"], c["to_port"]) and not sources.has(c["from_node"]):
				sources.append(c["from_node"])
		i += 1
	return false

func _is_value_input(node: StringName, port: int) -> bool:
	var type: StringName = graph.get_node(NodePath(node)).get_meta("block_type")
	return _ports_on_side(type, "left")[port]["kind"] != BlockCatalog.KIND_EXEC

func _on_disconnection_request(from_node: StringName, from_port: int, to_node: StringName, to_port: int) -> void:
	graph.disconnect_node(from_node, from_port, to_node, to_port)
	_refresh_errors()

# Delete-key path: GraphEdit hands us the selected node names.
func _on_delete_nodes_request(names: Array) -> void:
	for n in names:
		_delete_node(graph.get_node_or_null(NodePath(String(n))) as GraphNode)

# Remove one block from the graph and return it to the palette. Used by both the
# Delete key and each node's "x" button.
func _delete_node(gn: GraphNode) -> void:
	if gn == null:
		return
	if not BlockCatalog.get_spec(gn.get_meta("block_type")).get("deletable", true):
		return  # the hat block stays
	var id := StringName(gn.name)
	for c in graph.get_connection_list():
		if c["from_node"] == id or c["to_node"] == id:
			graph.disconnect_node(c["from_node"], c["from_port"], c["to_node"], c["to_port"])
	graph.remove_child(gn)
	# queue_free (not free): when triggered by the node's own "x" button, the button
	# is mid-emit and a locked object can't be freed immediately.
	gn.queue_free()
	_rebuild_palette()  # the block is now available again
	_refresh_errors()
