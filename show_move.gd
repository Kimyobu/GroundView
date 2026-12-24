extends Control

# Blender world coordinates X, Y, Z map to Godot X, -Z, Y.
const AXES := [Vector3.RIGHT, Vector3.FORWARD, Vector3.UP]
const COLORS := [Color("ff667a"), Color("77e19c"), Color("69baff")]
var camera: Camera3D
var center := Vector3.ZERO
var offset := Vector3.ZERO
var bounds := AABB()
var area := Vector3.ZERO
var active := false
var origin := Vector3.ZERO
var motion := Vector2.ZERO
var axis := -1
var planar := false
var number := ""
var snap := false
var old_mouse := Input.MOUSE_MODE_VISIBLE
var cursor := Vector2.ZERO
var undo: Array[Vector3] = []
var redo: Array[Vector3] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func configure(view: Camera3D, show_bounds: AABB, flight: Vector3) -> void:
	camera = view
	bounds = show_bounds
	center = bounds.get_center()
	area = flight
	offset = Vector3.ZERO
	undo.clear()
	redo.clear()

func outside() -> bool:
	var low := bounds.position + offset
	var high := bounds.end + offset
	if low.y < -0.0001: return true
	if area == Vector3.ZERO: return false
	return high.y > area.z or low.x < -area.x/2 or high.x > area.x/2 or low.z < -area.y/2 or high.z > area.y/2

func remember(value: Vector3) -> void:
	if offset.is_equal_approx(value): return
	undo.push_back(value)
	if undo.size() > 100: undo.pop_front()
	redo.clear()

func reset() -> void:
	remember(offset)
	offset = Vector3.ZERO

func history(reverse: bool) -> void:
	var source := redo if reverse else undo
	if source.is_empty(): return
	var target := undo if reverse else redo
	target.push_back(offset)
	offset = source.pop_back()

func begin() -> void:
	active = true
	origin = offset
	axis = -1
	planar = false
	motion = Vector2.ZERO
	number = ""
	snap = false
	old_mouse = Input.mouse_mode
	cursor = get_viewport().get_mouse_position()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	show()
	queue_redraw()

func finish(commit: bool) -> void:
	if commit: remember(origin)
	else: offset = origin
	active = false
	hide()
	Input.mouse_mode = old_mouse
	if old_mouse == Input.MOUSE_MODE_VISIBLE: Input.warp_mouse(cursor)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and active:
		finish(false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func displacement() -> Vector3:
	var base := center + origin
	var basis := camera.global_basis
	var depth := maxf(0.5, (camera.global_position-base).dot(basis.z))
	var mid := size * 0.5
	var scale := camera.project_position(mid+Vector2.RIGHT,depth).distance_to(camera.project_position(mid,depth))
	var delta := (basis.x*motion.x-basis.y*motion.y)*scale
	var unit := 0.1 if Input.is_key_pressed(KEY_SHIFT) else 1.0
	if axis >= 0:
		var normal: Vector3 = AXES[axis]
		if not planar:
			# Project the world axis at the pivot. Use vertical drag for an end-on axis.
			var projected := Vector2(normal.dot(basis.x),-normal.dot(basis.y))
			if not camera.is_position_behind(base):
				var step := minf(0.1,depth*0.05)
				projected = (camera.unproject_position(base+normal*step)-camera.unproject_position(base))*scale/step
			var distance := -motion.y*scale
			if projected.length_squared() > 0.02:
				distance = motion.dot(projected)*scale/projected.length_squared()
			elif normal.dot(basis.z)>0:
				distance = -distance
			if not number.is_empty(): distance = number.to_float()
			elif snap: distance = snappedf(distance,unit)
			return normal*distance
		var view := -basis.z
		if absf(normal.dot(view)) > 0.12:
			delta -= view * (normal.dot(delta)/normal.dot(view))
		else:
			delta = delta.slide(normal)
	if not number.is_empty():
		if delta.is_zero_approx():
			delta = Vector3.FORWARD if planar and axis==0 else Vector3.RIGHT
		return delta.normalized()*number.to_float()
	return delta.snapped(Vector3.ONE*unit) if snap else delta

func handle(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		motion += event.relative*(0.1 if event.shift_pressed else 1.0)
		snap = event.ctrl_pressed
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			finish(event.button_index==MOUSE_BUTTON_LEFT)
			return
	elif event is InputEventKey:
		snap = event.ctrl_pressed
		if event.pressed and not event.echo:
			var key: Key = event.keycode
			if key in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE]:
				finish(key!=KEY_ESCAPE)
				return
			if key in [KEY_X,KEY_Y,KEY_Z]:
				var index := [KEY_X,KEY_Y,KEY_Z].find(key)
				axis = -1 if axis==index and planar==event.shift_pressed else index
				planar = axis>=0 and event.shift_pressed
			elif key==KEY_BACKSPACE:
				number = number.left(-1)
			elif key in [KEY_MINUS,KEY_KP_SUBTRACT]:
				number = number.trim_prefix("-") if number.begins_with("-") else "-"+number
			elif key in [KEY_PERIOD,KEY_KP_PERIOD,KEY_COMMA] and not "." in number:
				number += "."
			elif number.length()<9:
				if key>=KEY_0 and key<=KEY_9: number += str(key-KEY_0)
				elif key>=KEY_KP_0 and key<=KEY_KP_9: number += str(key-KEY_KP_0)
	offset = origin + displacement()
	queue_redraw()

func _draw() -> void:
	if not active: return
	var base := center+offset
	var font := ThemeDB.fallback_font
	if not camera.is_position_behind(base):
		var pivot := camera.unproject_position(base)
		if not camera.is_position_behind(center+origin):
			draw_dashed_line(camera.unproject_position(center+origin),pivot,Color(1,1,1,0.6),1.5,6)
		for i in 3:
			if axis>=0 and ((i==axis)==planar): continue
			var dir: Vector3 = AXES[i]
			var ray := camera.unproject_position(base+dir*0.01)-pivot
			if ray.length_squared()<0.00001: continue
			var line := ray.normalized()
			if axis>=0: draw_line(pivot-line*size.length(),pivot+line*size.length(),Color(COLORS[i],0.48),1.5,true)
			draw_line(pivot,pivot+line*44,COLORS[i],2.5,true)
			draw_string(font,pivot+line*58+Vector2(-5,5),"XYZ"[i],HORIZONTAL_ALIGNMENT_LEFT,-1,16,COLORS[i])
		draw_circle(pivot,6,Color.WHITE,false,2,true)
	var pos := Vector2(20,size.y-110)
	var rect := Rect2(pos,Vector2(minf(size.x-40,660),94))
	draw_rect(rect,Color("091323f5"))
	var tint: Color = COLORS[axis] if axis>=0 else Color("8de3ef")
	draw_rect(Rect2(pos,Vector2(3,94)),tint)
	var lock: String = "View" if axis<0 else ("Plane "+["YZ","XZ","XY"][axis] if planar else "Axis "+"XYZ"[axis])
	var delta := offset-origin
	var title := "G   Move show    /    "+lock+("    "+number+" m" if number!="" else "")+("    SNAP" if snap else "")
	draw_string(font,pos+Vector2(15,24),title,HORIZONTAL_ALIGNMENT_LEFT,-1,17,tint)
	var values := "Delta    X  %.2f     Y  %.2f     Z  %.2f  m" % [delta.x,0.0 if absf(delta.z)<0.005 else -delta.z,delta.y]
	draw_string(font,pos+Vector2(15,50),values,HORIZONTAL_ALIGNMENT_LEFT,-1,16)
	if outside(): draw_string(font,pos+Vector2(390,50),"Outside preview bounds",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("ffac76"))
	draw_string(font,pos+Vector2(15,77),"X Y Z   Axis     Shift + axis   Plane     Ctrl   Snap     Enter   Apply     Esc   Cancel",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("bccce2"))
