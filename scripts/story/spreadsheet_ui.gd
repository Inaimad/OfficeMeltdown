class_name SpreadsheetUI
extends CanvasLayer
## "Work": a spreadsheet game. Each row has a calculation; type the result into column C (digits, Backspace) and press Enter.
## A wrong answer buzzes and clears the cell; when every row is right the work is done (signal `finished`).
## Up / Down move between rows, Esc stands up from the desk (your progress is kept).
## K (a testing shortcut) skips the whole sheet and goes straight to the finale.

signal finished

const ROWS := 10
const ITEMS := ["Staplers", "Coffee beans", "Software licences", "Pizza Friday", "Team building", "Printer toner",
	"Cloud (someone's PC)", "Consultants", "Motivation (est.)", "Cactus (desk)"]
const COL_W := [48, 250, 250, 220, 130]
const ROW_H := 32

var is_open := false
var errors := 0
var solved := 0

var tasks: Array[Dictionary] = []  # {text, answer, done, state}
var _cur := 0
var _buffer := ""
var _player: Player
var _rng := RandomNumberGenerator.new()
var _cells: Array = []  # [row][col] -> Label (row 0 = titles, rows 1.. = tasks)
var _window: Panel
var _name_box: Label
var _formula: Label
var _status: Label
var _blink := 0.0
var _finishing := false


func _ready() -> void:
	layer = 22
	add_to_group("spreadsheet")
	_rng.randomize()
	_make_tasks()
	_build()
	visible = false


func _make_tasks() -> void:
	tasks.clear()
	for i in ROWS:
		var a := 0
		var b := 0
		var c := 0
		var text := ""
		var ans := 0
		match i:
			0, 1, 2:
				a = _rng.randi_range(12, 89)
				b = _rng.randi_range(12, 89)
				text = "%d + %d" % [a, b]
				ans = a + b
			3, 4:
				a = _rng.randi_range(45, 99)
				b = _rng.randi_range(11, a - 5)
				text = "%d - %d" % [a, b]
				ans = a - b
			5, 6:
				a = _rng.randi_range(6, 19)
				b = _rng.randi_range(3, 9)
				text = "%d × %d" % [a, b]
				ans = a * b
			7:
				b = _rng.randi_range(3, 9)
				ans = _rng.randi_range(6, 19)
				a = b * ans
				text = "%d ÷ %d" % [a, b]
			8:
				a = _rng.randi_range(5, 30)
				b = _rng.randi_range(3, 9)
				c = _rng.randi_range(3, 9)
				text = "%d + %d × %d" % [a, b, c]
				ans = a + b * c
			_:
				a = _rng.randi_range(5, 20)
				b = _rng.randi_range(2, 12)
				c = _rng.randi_range(3, 9)
				text = "(%d + %d) × %d" % [a, b, c]
				ans = (a + b) * c
		tasks.append({"text": text, "answer": ans, "done": false, "state": ""})


func _style(bg: Color, border := Color(0.72, 0.72, 0.74), width := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.content_margin_left = 8
	s.content_margin_right = 8
	return s


func _cell(text: String, w: int, bg: Color, size := 20, color := Color(0.1, 0.1, 0.12), align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Ui.label(text, size, color)
	l.custom_minimum_size = Vector2(w, ROW_H)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = align
	l.clip_text = true
	l.add_theme_stylebox_override("normal", _style(bg))
	return l


func _build() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	Ui.fill(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	Ui.fill(dim)

	_window = Panel.new()
	var ws := StyleBoxFlat.new()
	ws.bg_color = Color(0.92, 0.92, 0.93)
	ws.border_color = Color(0.08, 0.28, 0.18)
	ws.set_border_width_all(3)
	_window.add_theme_stylebox_override("panel", ws)
	var total_w := 0
	for w in COL_W:
		total_w += w
	var win_w := total_w + 32
	var win_h := 34 + 26 + 36 + ROW_H * (ROWS + 2) + 6 + 34 + 4
	_window.custom_minimum_size = Vector2(win_w, win_h)
	_window.size = Vector2(win_w, win_h)
	root.add_child(_window)
	_window.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_window.offset_left = -win_w / 2.0
	_window.offset_right = win_w / 2.0
	_window.offset_top = -win_h / 2.0
	_window.offset_bottom = win_h / 2.0

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_window.add_child(v)
	v.position = Vector2(0, 0)
	v.size = Vector2(win_w, win_h)

	var title := ColorRect.new()
	title.color = Color(0.10, 0.36, 0.24)
	title.custom_minimum_size = Vector2(win_w, 34)
	v.add_child(title)
	var tl := Ui.label("Quarterly_Report_FINAL_v7_REAL.xlsx  -  Calc", 20, Color.WHITE)
	tl.position = Vector2(12, 3)
	title.add_child(tl)
	var tr := Ui.label("_  []  X", 20, Color.WHITE)
	tr.position = Vector2(win_w - 110, 3)
	title.add_child(tr)

	var menu := ColorRect.new()
	menu.color = Color(0.86, 0.86, 0.88)
	menu.custom_minimum_size = Vector2(win_w, 26)
	v.add_child(menu)
	var ml := Ui.label("File    Edit    View    Insert    Format    Data    Help", 17, Color(0.15, 0.15, 0.18))
	ml.position = Vector2(12, 1)
	menu.add_child(ml)

	var fbar := HBoxContainer.new()
	fbar.add_theme_constant_override("separation", 6)
	fbar.custom_minimum_size = Vector2(win_w, 36)
	v.add_child(fbar)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(6, 1)
	fbar.add_child(pad)
	_name_box = _cell("C2", 80, Color.WHITE, 19, Color(0.1, 0.1, 0.12), HORIZONTAL_ALIGNMENT_CENTER)
	fbar.add_child(_name_box)
	var fx := Ui.label("fx", 20, Color(0.3, 0.3, 0.35))
	fx.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fbar.add_child(fx)
	_formula = _cell("", total_w - 150, Color.WHITE, 19)
	fbar.add_child(_formula)

	var grid_wrap := MarginContainer.new()
	grid_wrap.add_theme_constant_override("margin_left", 16)
	grid_wrap.add_theme_constant_override("margin_top", 6)
	v.add_child(grid_wrap)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	grid_wrap.add_child(grid)
	var head_bg := Color(0.82, 0.84, 0.88)
	grid.add_child(_cell("", COL_W[0], head_bg))
	for c in 4:
		grid.add_child(_cell(char(65 + c), COL_W[c + 1], head_bg, 19, Color(0.2, 0.2, 0.25), HORIZONTAL_ALIGNMENT_CENTER))
	_cells.clear()
	for r in ROWS + 1:
		var row: Array = []
		var rh := _cell(str(r + 1), COL_W[0], head_bg, 18, Color(0.2, 0.2, 0.25), HORIZONTAL_ALIGNMENT_CENTER)
		grid.add_child(rh)
		row.append(rh)
		for c in 4:
			var l := _cell("", COL_W[c + 1], Color.WHITE, 20, Color(0.1, 0.1, 0.12), HORIZONTAL_ALIGNMENT_RIGHT if c >= 1 else HORIZONTAL_ALIGNMENT_LEFT)
			grid.add_child(l)
			row.append(l)
		_cells.append(row)

	var sbar := ColorRect.new()
	sbar.color = Color(0.86, 0.86, 0.88)
	sbar.custom_minimum_size = Vector2(win_w, 34)
	v.add_child(sbar)
	_status = Ui.label("", 16, Color(0.15, 0.15, 0.18))
	_status.position = Vector2(12, 4)
	sbar.add_child(_status)
	_refresh()


func _refresh() -> void:
	# titles
	var titles := ["ITEM", "CALCULATION", "RESULT", "CHECK"]
	for c in 4:
		var t := _cells[0][c + 1] as Label
		t.text = titles[c]
		t.add_theme_stylebox_override("normal", _style(Color(0.78, 0.86, 0.95)))
		t.add_theme_color_override("font_color", Color(0.08, 0.12, 0.3))
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for i in ROWS:
		var task := tasks[i]
		var row: Array = _cells[i + 1]
		(row[0] as Label).text = str(i + 2)
		(row[1] as Label).text = ITEMS[i]
		(row[2] as Label).text = task.text
		var res := row[3] as Label
		var chk := row[4] as Label
		var bg := Color.WHITE
		var border := Color(0.72, 0.72, 0.74)
		var width := 1
		if task.done:
			bg = Color(0.80, 0.94, 0.80)
			res.text = str(task.answer)
			chk.text = "OK"
			chk.add_theme_color_override("font_color", Color(0.05, 0.45, 0.1))
		elif i == _cur:
			res.text = _buffer + ("|" if fmod(_blink, 1.0) < 0.55 else "")
			chk.text = "ERR!" if task.state == "err" else ""
			chk.add_theme_color_override("font_color", Color(0.75, 0.1, 0.1))
			if task.state == "err":
				bg = Color(1.0, 0.86, 0.86)
		else:
			res.text = ""
			chk.text = ""
		if i == _cur and not task.done:
			border = Color(0.1, 0.6, 0.25)
			width = 3
		res.add_theme_stylebox_override("normal", _style(bg, border, width))
		chk.add_theme_stylebox_override("normal", _style(bg))
	_name_box.text = "C%d" % (_cur + 2)
	_formula.text = _buffer
	_status.text = "Done: %d/%d   Errors: %d      UP/DOWN row   ENTER ok   ESC leave   K skip" % [solved, ROWS, errors]


## Sits down at the desk and opens the sheet.
func open(player: Player) -> void:
	if is_open:
		return
	_player = player
	if _player != null:
		_player.locked = true
	is_open = true
	visible = true
	_finishing = false
	if solved >= ROWS:  # a finished sheet starts over
		solved = 0
		errors = 0
		_make_tasks()
	_buffer = ""
	_cur = _next_open(0)
	Sfx.play_2d(self, Sfx.click(), -4.0)
	_refresh()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	if _player != null and is_instance_valid(_player):
		_player.locked = false


func _next_open(from: int) -> int:
	for k in ROWS:
		var i := (from + k) % ROWS
		if not tasks[i].done:
			return i
	return from


func _process(delta: float) -> void:
	if is_open:
		_blink += delta
		_refresh_cursor()


func _refresh_cursor() -> void:
	var task := tasks[_cur]
	if task.done:
		return
	(_cells[_cur + 1][3] as Label).text = _buffer + ("|" if fmod(_blink, 1.0) < 0.55 else "")


## Types into the current cell (the keyboard calls this; tests too).
func type_text(s: String) -> void:
	for ch in s:
		if _buffer.length() < 6 and (ch >= "0" and ch <= "9" or (ch == "-" and _buffer.is_empty())):
			_buffer += ch
			Sfx.play_2d(self, Sfx.click(), -12.0)
	_refresh()


func backspace() -> void:
	if not _buffer.is_empty():
		_buffer = _buffer.substr(0, _buffer.length() - 1)
		_refresh()


## Enter: checks the answer in the current cell.
func submit() -> void:
	if _finishing or _buffer.is_empty() or tasks[_cur].done:
		return
	var task := tasks[_cur]
	if _buffer.is_valid_int() and int(_buffer) == int(task.answer):
		task.done = true
		task.state = "ok"
		solved += 1
		_buffer = ""
		Sfx.play_2d(self, Sfx.ding(), -8.0)
		if solved >= ROWS:
			_finish()
		else:
			_cur = _next_open(_cur + 1)
	else:
		errors += 1
		task.state = "err"
		_buffer = ""
		Sfx.play_2d(self, Sfx.denied(), -3.0)
		_shake()
	_refresh()


func move(delta_row: int) -> void:
	_cur = wrapi(_cur + delta_row, 0, ROWS)
	_buffer = ""
	_refresh()


func _shake() -> void:
	var tw := create_tween()
	var x0 := _window.position.x
	for k in 4:
		tw.tween_property(_window, "position:x", x0 + (10.0 if k % 2 == 0 else -10.0), 0.04)
	tw.tween_property(_window, "position:x", x0, 0.04)


## Testing shortcut (K): pretend all ten rows are right and go straight to the finale.
func skip() -> void:
	if not is_open or _finishing:
		return
	_finishing = true
	_status.text = "Sheet skipped (K)."
	close()
	finished.emit()


func _finish() -> void:
	_finishing = true
	_status.text = "All cells OK. Saving...  (this feels strange)"
	await get_tree().create_timer(1.1).timeout
	close()
	finished.emit()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey:
		var e := event as InputEventKey
		if e.pressed and not e.echo:
			match e.keycode:
				KEY_ENTER, KEY_KP_ENTER, KEY_DOWN, KEY_TAB:
					if _buffer.is_empty() and e.keycode == KEY_DOWN:
						move(1)
					else:
						submit()
				KEY_UP:
					move(-1)
				KEY_BACKSPACE:
					backspace()
				KEY_K:
					skip()
				KEY_ESCAPE:
					if not _finishing:
						close()
				_:
					if e.unicode > 0:
						type_text(char(e.unicode))
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
