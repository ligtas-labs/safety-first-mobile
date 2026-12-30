extends Control
## Printed record shared by the clipboard preview and magnified document.
const INK := Color("282f34")
const BLUE := Color("204773")
const RED := Color("a13224")
const RULE := Color("b5b09b")
var file := {}

func bind(data: Dictionary) -> void:
	file = data
	visible = not file.is_empty()
	queue_redraw()

func _ready() -> void:
	resized.connect(queue_redraw)

func _type(x: float, y: float, text: String, points: int, color := INK) -> void:
	draw_string(get_theme_default_font(), Vector2(x,y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)

func _circle(x: float, y: float, w: float) -> void:
	var points := PackedVector2Array()
	for i in 81:
		var t := float(i) * TAU / 76.0
		points.append(Vector2(x + cos(t)*w + 1.6*sin(3*t), y + sin(t)*34.0 - 5.0*cos(t) + 1.8*cos(4*t)))
	draw_polyline(points, RED, 4.5, true)

func _draw() -> void:
	if file.is_empty(): return
	var scale_factor := minf(size.x / 920.0, size.y / 640.0)
	if scale_factor <= 0: return
	var origin := (size - Vector2(920,640)*scale_factor) * 0.5
	draw_set_transform(origin, 0, Vector2.ONE*scale_factor)
	draw_rect(Rect2(0,0,920,640), Color("fff9e8"))
	draw_rect(Rect2(0,0,920,13), Color("336459"))
	draw_line(Vector2(62,128),Vector2(62,601),Color("e6b5a2"),2)
	_type(82,63,"EAST FACADE    /    MORNING SHIFT",24)
	_type(82,119,file.title,44)
	_type(708,65,file.code,30,RED)
	draw_line(Vector2(34,145), Vector2(884,145), INK,3)
	for i in 3:
		var y := 220.0 + i*105
		draw_circle(Vector2(30,y-10),10,Color("b7a37f"))
		draw_line(Vector2(64,y+32), Vector2(884,y+32),RULE,2)
		_type(82,y,file.rows[i][0],31)
		var value: String = file.rows[i][1]
		var width := get_theme_default_font().get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,38).x
		if i == file.highlight:
			draw_colored_polygon(PackedVector2Array([Vector2(429,y-29),Vector2(468+width,y-34),Vector2(461+width,y+9),Vector2(421,y+13)]),Color("ffe46b"))
		_type(444,y,value,38,BLUE)
		if i == file.circle: _circle(444 + width/2,y-12,width/2 + 28)
	draw_line(Vector2(85,520), Vector2(854,520),RULE,2)
	_type(83,574,file.note,29,RED)
	draw_line(Vector2(83,588),Vector2(264,585),RED,3,true)
