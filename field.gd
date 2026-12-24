extends Node3D

@export var show_height := 9.0
var camera := Camera3D.new()
var edit_camera := Camera3D.new()
var status := Label.new()
var lamps: Array[MeshInstance3D] = []
var frames: Array
var fps: float
var elapsed := 0.0
var playing := true
var halos: Array[ShaderMaterial] = []
var yaw := 0.0
var pitch := 0.0
var walk_phase := 0.0
var focus := Vector3.ZERO
var plaza: Node3D
var area := Vector3.ZERO
var height_offset := 0.0
var nearest := 12.0
var farthest := 80.0
var walk_limit := 44.0
var import_button := Button.new()
var picker := FileDialog.new()
var feedback := Label.new()
var blender_pid := -1
var output_path := ""
var selected_file := ""
var flying := false
var last_space := -1000

func object_mesh(shape: Mesh, tint: Color, pos: Vector3) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = shape
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	obj.material_override = mat
	add_child(obj)
	obj.position = pos
	return obj

var mover := preload("res://show_move.gd").new()
var hud := preload("res://world_panel.gd").new()
var loading := true
var reader := Thread.new()

func _exit_tree() -> void:
	if reader.is_started():
		reader.wait_to_finish()

func _ready() -> void:
	add_child(hud)
	hud.add_child(mover)
	hud.progress(2,"Starting viewer")
	hud.changed.connect(func(m,s,c,l):
		if plaza: plaza.set_world(m,s,c,l))
	await get_tree().process_frame
	await get_tree().process_frame
	add_child(camera)
	camera.make_current()
	add_child(edit_camera)
	edit_camera.fov = 52
	edit_camera.far = 20000
	camera.position = Vector3(0,1.65,24)
	camera.fov = 52
	add_child(status)
	status.position = Vector2(20,14)
	status.add_theme_constant_override("outline_size",5)
	add_child(import_button)
	import_button.text = "Import .blend  [I]"
	import_button.focus_mode = Control.FOCUS_NONE
	import_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	import_button.position = Vector2(get_viewport().get_visible_rect().size.x-342,16)
	import_button.size = Vector2(164,40)
	import_button.pressed.connect(open_picker)
	add_child(feedback)
	feedback.position = Vector2(20,40)
	feedback.add_theme_constant_override("outline_size",5)
	add_child(picker)
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.blend ; Blender show"])
	picker.title = "Import Blender show"
	picker.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	picker.file_selected.connect(import_blend)
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--preview":
		if await open_show(args[1], "Blender preview"):
			return
	var source := "res://show.json" if FileAccess.file_exists("res://show.json") else "res://demo.json"
	if await open_show(source,""): return
	if source != "res://demo.json" and await open_show("res://demo.json","Demo"): return
	await hud.finish()
	loading = false

static func read_show(path: String, update: Callable) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.has_all(["frames","ids","fps"]): return {}
	if not data.frames is Array or data.frames.is_empty() or not data.ids is Array or data.ids.is_empty(): return {}
	if typeof(data.fps) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(data.fps) or data.fps <= 0: return {}
	var dims = data.get("flight_area",[0,0,0])
	if not dims is Array or dims.size()!=3: return {}
	for v in dims:
		if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(v) or v<0: return {}
	var bounds := AABB()
	var first := true
	var total: int = data.frames.size()
	var interval := maxi(1,ceili(total/25.0))
	for i in total:
		if i%interval == 0:
			update.call_deferred(30+20.0*i/total, "Checking frames   %d / %d" % [i,total])
		var row = data.frames[i]
		if not row is Array or row.size()!=data.ids.size(): return {}
		for pt in row:
			if not pt is Array or pt.size()!=6: return {}
			for v in pt:
				if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(v): return {}
			var pos := Vector3(pt[0],pt[2],-pt[1])
			if first:
				bounds.position = pos
				first = false
			bounds = bounds.expand(pos)
	data.bounds = bounds
	return data

func open_show(path: String, title: String) -> bool:
	loading = true
	hud.close()
	hud.progress(12,"Reading flight data")
	await get_tree().process_frame
	var data := {}
	if reader.start(read_show.bind(path,hud.progress)) == OK:
		while reader.is_alive():
			await get_tree().process_frame
		data = reader.wait_to_finish()
		await get_tree().process_frame
	if data.is_empty():
		feedback.text = "Could not read show data. Check the file and Drones collection."
		if not frames.is_empty():
			await hud.finish()
			loading = false
		return false
	hud.progress(52,"Building plaza and sky")
	await get_tree().process_frame
	await load_show(data)
	feedback.text = "%s   /   %d drones   /   %.2f fps" % [title, lamps.size(), fps] if title else ""
	hud.progress(96,"Preparing first frame")
	_process_show(0.0)
	await get_tree().process_frame
	hud.progress(100,"Ready")
	await hud.finish()
	loading = false
	return true

func open_picker() -> void:
	if not loading and blender_pid == -1:
		hud.close()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		picker.popup_centered_ratio(0.8)

func import_blend(path: String) -> void:
	if blender_pid != -1 or path.get_extension().to_lower() != "blend":
		return
	var blender := "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe"
	if not FileAccess.file_exists(blender):
		blender = "C:/Program Files/Blender Foundation/Blender 4.5/blender.exe"
	var script := ProjectSettings.globalize_path("res://export_from_blender.py")
	if not OS.has_feature("editor"):
		script = OS.get_cache_dir().path_join("groundview_%d.py" % OS.get_process_id())
		var file := FileAccess.open(script,FileAccess.WRITE)
		if not file:
			feedback.text = "Cannot create Blender import script."
			return
		file.store_string(FileAccess.get_file_as_string("res://export_from_blender.py"))
		file.close()
	output_path = OS.get_cache_dir().path_join("groundview_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()])
	selected_file = path.get_file()
	blender_pid = OS.create_process(blender, ["-b","--factory-startup","--disable-autoexec",path,"--python-exit-code","1","-P",script,"--",output_path])
	import_button.disabled = blender_pid != -1
	feedback.text = "Reading " + selected_file if import_button.disabled else "Could not start Blender."

func finish_import() -> void:
	blender_pid = -1
	import_button.disabled = false
	feedback.text = "Import failed. Check the .blend file and its Drones collection."
	if not FileAccess.file_exists(output_path):
		return
	await open_show(output_path,selected_file)
	DirAccess.remove_absolute(output_path)

func load_show(data: Dictionary) -> void:
	for lamp in lamps:
		lamp.queue_free()
	lamps.clear()
	halos.clear()
	var dims: Array = data.get("flight_area", [0,0,0])
	area = Vector3(dims[0],dims[1],dims[2])
	height_offset = 0.0 if area != Vector3.ZERO else show_height
	nearest = area.y/2.0 + 3.0 if area != Vector3.ZERO else 12.0
	farthest = nearest + maxf(68,area.x)
	walk_limit = maxf(44,area.x/2)
	if plaza:
		remove_child(plaza)
		plaza.queue_free()
	plaza = preload("res://plaza.gd").new()
	plaza.area = area
	add_child(plaza)
	await plaza.build()
	hud.refresh()
	frames = data.frames
	fps = data.fps
	elapsed = 0
	playing = true
	var bounds: AABB = data.bounds
	bounds.position.y += height_offset
	focus = bounds.get_center()
	mover.configure(camera,edit_camera,bounds,area)
	flying = false
	camera.position = Vector3(0,1.65,clampf(bounds.end.z+maxf(bounds.size.x*0.82,bounds.size.y*1.3),maxf(24,nearest+5),farthest))
	face_show()
	var ball := SphereMesh.new()
	ball.radius = 0.18
	ball.height = 0.36
	ball.radial_segments = 12
	ball.rings = 6
	var quad := QuadMesh.new()
	quad.size = Vector2(1.65,1.65)
	for i in data.ids.size():
		if i%48 == 0:
			hud.progress(65+30.0*i/data.ids.size(),"Drone lights   %d / %d" % [i,data.ids.size()])
			await get_tree().process_frame
		lamps.append(object_mesh(ball, Color.WHITE, Vector3.ZERO))
		var halo := MeshInstance3D.new()
		halo.mesh = quad
		var glow := ShaderMaterial.new()
		glow.shader = preload("res://halo.gdshader")
		halo.material_override = glow
		lamps.back().add_child(halo)
		halos.append(glow)
	print("Loaded ", lamps.size(), " lights and ", frames.size(), " frames")

func _process(delta: float) -> void:
	if blender_pid != -1 and not OS.is_process_running(blender_pid):
		finish_import()
	if loading or frames.is_empty(): return
	_process_show(delta)

func _process_show(delta: float) -> void:
	if playing and not mover.active:
		elapsed = fmod(elapsed + delta, frames.size()/fps)
	var frame := elapsed*fps
	var a := mini(int(frame),frames.size()-1)
	var b := mini(a+1,frames.size()-1)
	for i in lamps.size():
		var start: Array = frames[a][i]
		var end: Array = frames[b][i]
		var s := frame-a
		var p := Vector3(start[0],start[2],-start[1])
		var q := Vector3(end[0],end[2],-end[1])
		lamps[i].position = p.lerp(q,s) + Vector3.UP*height_offset + mover.offset
		var color := Color(float(start[3]),float(start[4]),float(start[5]))
		var target := Color(float(end[3]),float(end[4]),float(end[5]))
		var led := color.lerp(target,s).linear_to_srgb()
		lamps[i].material_override.albedo_color = led
		halos[i].set_shader_parameter("tint",led)
	if mover.active:
		mover.navigate(delta)
		status.text = "EDIT CAM    WASD move    Q/E down/up    MMB look    Wheel zoom    F frame"
		return
	var dx := int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A))
	var dz := int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W))
	var movement := Vector3(dx,0,dz).normalized().rotated(Vector3.UP,yaw)
	var speed := 5.0 if Input.is_key_pressed(KEY_SHIFT) else 2.4
	if flying: speed = 10.0
	camera.position += movement*speed*delta
	camera.position.x = clampf(camera.position.x,-walk_limit,walk_limit)
	camera.position.z = clampf(camera.position.z,nearest,farthest)
	if flying:
		var climb := int(Input.is_key_pressed(KEY_SPACE))-int(Input.is_key_pressed(KEY_SHIFT))
		camera.position.y = clampf(camera.position.y+climb*delta*8,1.65,maxf(140,area.z+20))
	else:
		if movement.length_squared()>0: walk_phase += delta*speed*3.4
		camera.position.y = move_toward(camera.position.y,1.65+0.018*sin(walk_phase),delta*18)
	var mode := "FLY" if flying else "WALK"
	status.text = "%s    %.1f s  %s" % [mode,elapsed,"" if playing else "PAUSED"]

	if area != Vector3.ZERO:
		status.text += "    Area Flight  %.1f x %.1f x %.1f m" % [area.x,area.y,area.z]

	if mover.outside(): status.text += "    Outside preview bounds"

func face_show() -> void:
	var target := focus + mover.offset
	var direction := camera.position.direction_to(target)
	if direction.is_zero_approx(): return
	if absf(direction.y)>0.99999:
		camera.rotation.x = signf(direction.y)*1.55
	else:
		camera.look_at(target)
	pitch = camera.rotation.x
	yaw = camera.rotation.y

func _input(event: InputEvent) -> void:
	if mover.active:
		get_viewport().set_input_as_handled()
		mover.handle(event)

func _unhandled_input(event: InputEvent) -> void:
	if loading: return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		hud.close()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x*0.0023
		pitch = clampf(pitch-event.relative.y*0.0023,-1.45,1.45)
		camera.rotation = Vector3(pitch,yaw,0)

func _unhandled_key_input(event: InputEvent) -> void:
	if loading: return
	if event is InputEventKey and event.pressed and not event.echo:
		if not frames.is_empty() and blender_pid==-1 and not picker.visible:
			if event.keycode==KEY_G:
				hud.close()
				last_space = -1000
				if event.alt_pressed: mover.reset()
				else: mover.begin()
				return
			if event.ctrl_pressed and event.keycode==KEY_Z:
				mover.history(event.shift_pressed)
				return
		if event.keycode == KEY_I:
			open_picker()
		if event.keycode == KEY_ESCAPE:
			hud.close()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if event.keycode == KEY_F:
			face_show()
		if event.keycode == KEY_SPACE:
			var now := Time.get_ticks_msec()
			if now-last_space <= 350:
				flying = not flying
				last_space = -1000
				if flying: camera.position.y = maxf(camera.position.y,2.5)
			else:
				last_space = now
		if event.keycode == KEY_P:
			playing = not playing
		if event.keycode == KEY_R:
			elapsed = 0
			playing = true
