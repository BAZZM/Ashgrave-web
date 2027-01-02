extends Control

signal spin_requested(result: int)
signal leave_table

const RED := [1,3,5,7,9,12,14,16,18,19,21,23,25,27,30,32,34,36]
const CHIPS := [1, 5, 10, 25]
const P := preload("res://scripts/lantern_page.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const INK := Color("#10131f")
const FELT := Color("#0b544e")
const RUBY := Color("#ac3545")
const ACTIONS := ["UNDO", "CLEAR", "REPEAT", "SPIN", "RETURN"]

var balance := 0
var result := -1
var spinning := false
var status := "Select a chip and place your bets."
var chip := 1
var bets: Array[Dictionary] = []
var previous: Array[Dictionary] = []
var cells: Array[Dictionary] = []
var hover := -1
var born := 0
var art  # land/lantern_feel.gd, on a desktop: draws the chips and sends them about
var rng := RandomNumberGenerator.new()

func _init() -> void:
	size = Vector2(620,545)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(_out)
	born = Time.get_ticks_msec()
	# More specific hit areas first. Split/corner strips share the printed lines.
	for x in 12:
		for y in 3:
			var n := 3*x + 3-y
			var u := 63 + 40*x
			var v := 122 + 47*y
			if x > 0 and y > 0:
				_cell(Rect2(u-6,v-6,12,12), "", [n-3,n-2,n,n+1])
			if x > 0:
				_cell(Rect2(u-5,v+6,10,35), "", [n-3,n])
			if y > 0:
				_cell(Rect2(u+6,v-5,28,10), "", [n,n+1])
			if x == 0:
				_cell(Rect2(u-5,v+6,10,35), "", [0,n])
	_cell(Rect2(23,122,40,141),"0",[0],FELT)
	for x in 12:
		for y in 3:
			var n := 3*x + 3-y
			_cell(Rect2(63+40*x,122+47*y,40,47),str(n),[n],RUBY if n in RED else INK)
	for i in 3:
		_cell(Rect2(543,122+47*i,54,47),"2:1",range(3-i,37,3))
		_cell(Rect2(63+160*i,263,160,40),["1 – 12","13 – 24","25 – 36"][i],range(1+12*i,13+12*i))
	var black := []
	for n in range(1,37):
		if n not in RED:
			black.append(n)
	var outside := [range(1,19), range(2,37,2), RED, black, range(1,37,2), range(19,37)]
	for i in 6:
		var bg := [FELT,FELT,RUBY,INK,FELT,FELT]
		_cell(Rect2(63+80*i,303,80,42),["1 – 18","EVEN","RED","BLACK","ODD","19 – 36"][i],outside[i],bg[i])

func _cell(rect: Rect2, title: String, numbers: Array, bg := FELT) -> void:
	cells.append({"rect":rect,"title":title,"numbers":numbers,"bg":bg})

func set_bank(value: int) -> void:
	if spinning:
		return
	bets.clear()
	balance = maxi(value,0)
	status = "Select a chip and place your bets." if balance else "You need garlic to bet."
	queue_redraw()

func _total(slips: Array[Dictionary]) -> int:
	var amount := 0
	for b in slips:
		amount += b.amount
	return amount

func _hit(p: Vector2) -> int:
	for i in cells.size():
		if cells[i].rect.has_point(p):
			return i
	return -1

func _chip_center(i: int) -> Vector2:
	return Vector2(195 + i*78,392)

func _button(i: int) -> Rect2:
	return Rect2(23+i*115,437,111,51)

## Where a press counts, for the arrow keys and the pad: the chip in hand first, then the mat, the chips and the buttons.
## The lines between numbers (splits, corners) only when `fine`.
func spots(fine: bool) -> Array:
	if spinning:
		return []
	var out: Array = [_chip_center(CHIPS.find(chip))]
	for c in cells:
		if fine or c.title != "":
			out.append(c.rect.get_center())
	for i in CHIPS.size():
		if CHIPS[i] != chip:
			out.append(_chip_center(i))
	for i in ACTIONS.size():
		out.append(_button(i).get_center())
	return out

## Say what lies under `p`, as when the mouse is over it.
func point(p: Vector2) -> void:
	hover = _hit(p)
	queue_redraw()

func _out() -> void:
	hover = -1
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	# The tap that opened the table comes a second time (as the touch it was made from): it is not a bet.
	if spinning or event.device == InputEvent.DEVICE_ID_EMULATION or Time.get_ticks_msec()-born < 300:
		return
	if event is InputEventMouseMotion:
		var h := _hit(event.position)
		if h != hover:
			hover = h
			queue_redraw()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_press(event.position)
		accept_event()
	elif event is InputEventScreenTouch and event.index == 0 and event.pressed:
		_press(event.position)
		accept_event()

func _press(p: Vector2) -> void:
	if spinning:
		return
	queue_redraw()
	for i in CHIPS.size():
		if p.distance_to(_chip_center(i)) <= 32:
			chip = CHIPS[i]
			Sfx.ui("ui_click",-18.0)
			status = "Selected %d garlic." % chip
			return
	for i in ACTIONS.size():
		if _button(i).has_point(p):
			_action(i)
			return
	var index := _hit(p)
	if index < 0 or chip not in CHIPS:
		return
	if balance < chip:
		status = "Not enough garlic for that chip."
		return
	balance -= chip
	bets.append({"index":index,"amount":chip})
	Sfx.ui("coin",-16.0)
	status = "%s   +%d garlic" % [_describe(index),chip]

func _describe(index: int) -> String:
	var c := cells[index]
	var title: String = c.title
	if title.is_empty():
		title = ("Split " if c.numbers.size() == 2 else "Corner ") + str(c.numbers).trim_prefix("[").trim_suffix("]").replace(", ", " / ")
	elif title == "2:1":
		title = "Column %d" % c.numbers[0]
	return "%s   •   pays %d:1" % [title, int(36.0 / c.numbers.size())-1]

func _action(i: int) -> void:
	if spinning:
		return
	queue_redraw()
	match i:
		0:
			if bets.size():
				balance += bets.pop_back().amount
				Sfx.ui("ui_click",-18.0)
				status = "Last chip removed."
		1,4:
			if not bets.is_empty():
				Sfx.ui("ui_close",-17.0)
			balance += _total(bets)
			bets.clear()
			status = "Bets cleared."
			if i == 4:
				leave_table.emit()
		2:
			if previous.is_empty() or not bets.is_empty():
				return
			if balance < _total(previous):
				status = "Not enough garlic to repeat."
				return
			balance -= _total(previous)
			bets.assign(previous)
			Sfx.ui("coin",-16.0)
			status = "Last round repeated."
		3:
			if bets.is_empty():
				return
			spinning = true
			hover = -1
			result = rng.randi_range(0,36)
			status = "No more bets."
			spin_requested.emit(result)

func cancel_spin() -> void:
	if not spinning:
		return
	spinning = false
	result = -1
	balance += _total(bets)
	bets.clear()
	status = "Spin cancelled. Garlic returned."
	queue_redraw()

## Gross payout. A locked wheel has a known pocket before the animation.
func payout(pocket: int) -> int:
	var paid := 0
	for b in bets:
		var nums: Array = cells[b.index].numbers
		if pocket in nums:
			paid += int(36.0 / nums.size()) * int(b.amount)
	return paid

func settle() -> void:
	if result < 0 or result > 36:
		cancel_spin()
		return
	if not spinning:
		return
	var paid := payout(result)
	var net := paid - _total(bets)
	balance += paid
	previous.assign(bets)
	bets.clear()
	spinning = false
	var hue := "Green" if not result else ("Red" if result in RED else "Black")
	status = "%s %d    •    Returned %d    •    Net %+d garlic" % [hue,result,paid,net]
	queue_redraw()

func _text(box: Rect2, s: String, px: int, tint := P.INK) -> void:
	P.say(self,s,Vector2(box.get_center().x,box.get_center().y+px*0.36),px,tint,true,box.size.x)

## The printed mat, one kept mesh: felt with the lines brushed on, and a dab of red or black for each number.
func _mat(pen: InkUi.Pen) -> void:
	var edge := PackedVector2Array([Vector2(23,122),Vector2(597,122),Vector2(597,263),Vector2(543,263),Vector2(543,345),Vector2(63,345),Vector2(63,263),Vector2(23,263),Vector2(23,122)])
	pen.line(edge,9,P.INK)
	pen.poly(edge.slice(0,8),FELT)
	var thread := Color(P.PAPER,0.42)
	for x in 13:
		pen.line(PackedVector2Array([Vector2(63+40*x,124),Vector2(63+40*x,263)]),1.6,thread)
	for y in 2:
		pen.line(PackedVector2Array([Vector2(63,169+47*y),Vector2(595,169+47*y)]),1.6,thread)
	for y in 2:
		pen.line(PackedVector2Array([Vector2(63,263+40*y),Vector2(543,263+40*y)]),1.6,thread)
	for x in [223,383]:
		pen.line(PackedVector2Array([Vector2(x,263),Vector2(x,303)]),1.6,thread)
	for x in range(1,6):
		pen.line(PackedVector2Array([Vector2(63+80*x,303),Vector2(63+80*x,343)]),1.6,thread)
	for i in cells.size():
		var c := cells[i]
		if c.title!="" and c.bg!=FELT:
			var dab: PackedVector2Array = InkUi._blob(1.0,i,0.05)
			var s: Vector2 = c.rect.size*0.5-Vector2(3.5,4)
			for k in dab.size():
				dab[k] = c.rect.get_center()+dab[k]*s
			pen.poly(dab,c.bg)

## Where a chip on a place lies: in the corner of one with a name, so that it stays readable.
func spot_of(index: int) -> Vector2:
	var c := cells[index]
	return c.rect.get_center() if c.title=="" else c.rect.end-Vector2(11,11)

func _draw() -> void:
	InkUi.slip(self,Rect2(0,0,620,545),11)
	InkUi.stroke(self,Rect2(20,16,192,58),P.CLOTH,2,1.0,"house ")
	for i in 3:
		var box := Rect2(22+i*193,18,189,54)
		_text(Rect2(box.position,Vector2(189,22)),["Your garlic","On the table","Chip"][i],16,P.DIM if i else P.PAPER)
		_text(Rect2(box.position+Vector2(0,19),Vector2(189,35)),str([balance,_total(bets),chip][i]),24,P.INK if i else P.COUNT)
	_text(Rect2(15,76,590,40),_describe(hover) if hover >= 0 else status,17,P.RUST if hover >= 0 else P.INK)
	draw_mesh(InkUi._keep("house mat",_mat),null)
	for c in cells:
		if c.title != "":
			_text(c.rect,c.title,18 if c.numbers.size()==1 else 16,P.PAPER)
	if hover >= 0:
		draw_rect(cells[hover].rect,P.JADE,false,3)
	var placed := {}
	for b in bets:
		placed[b.index] = placed.get(b.index,0) + b.amount
	if art:
		art.placed(self,placed)
		placed.clear()
	for k in placed:
		var pt := spot_of(k)
		var label := str(placed[k])
		var r := maxf(12,4.4*label.length()+4)
		InkUi.seal(self,pt,r,"",false,P.BRASS)
		_text(Rect2(pt-Vector2(r,r),Vector2.ONE*2*r),label,16,P.INK)
	_text(Rect2(23,365,122,54),"Chip in hand",16,P.DIM)
	for i in CHIPS.size():
		var p := _chip_center(i)
		var active: bool = chip == CHIPS[i]
		if art:
			art.token(self,p,28,CHIPS[i],active)
			draw_circle(p,17,P.PAPER,true,-1,true)
		else:
			InkUi.seal(self,p,28,"",active,P.BRASS if active else P.NAVY)
		_text(Rect2(p-Vector2(25,25),Vector2(50,50)),str(CHIPS[i]),20,P.INK if active or art else P.PAPER)
	for i in ACTIONS.size():
		var enabled := not spinning and (i == 4 or (bets.is_empty() and not previous.is_empty() if i==2 else not bets.is_empty()))
		P.brush(self,_button(i),ACTIONS[i],i==3,false,enabled,16)
	_text(Rect2(14,494,592,40),"Bet on a number, an edge for a split, or a corner for four.",16,P.DIM)
