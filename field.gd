extends Node3D

@export var show_height := 9.0
var camera := Camera3D.new()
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

func _ready() -> void:
	add_child(camera)
	camera.position = Vector3(0,1.65,24)
	camera.fov = 52
	add_child(status)
	status.position = Vector2(20,14)
	status.add_theme_constant_override("outline_size",5)
	add_child(import_button)
	import_button.text = "Import .blend  [I]"
	import_button.focus_mode = Control.FOCUS_NONE
	import_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	import_button.position = Vector2(get_viewport().get_visible_rect().size.x-182,16)
	import_button.size = Vector2(164,40)
	import_button.pressed.connect(open_picker)
	add_child(feedback)
	feedback.position = Vector2(20,66)
	feedback.add_theme_constant_override("outline_size",5)
	add_child(picker)
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.blend ; Blender show"])
	picker.title = "Import Blender show"
	picker.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	picker.file_selected.connect(import_blend)
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--preview" and FileAccess.file_exists(args[1]):
		var preview = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
		if preview is Dictionary and preview.has_all(["frames","ids","fps"]) and not preview.frames.is_empty():
			load_show(preview)
			feedback.text = "Blender preview   /   %d drones" % lamps.size()
			return
	var source := "res://show.json" if FileAccess.file_exists("res://show.json") else "res://demo.json"
	load_show(JSON.parse_string(FileAccess.get_file_as_string(source)))

func open_picker() -> void:
	if blender_pid == -1:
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
	var data = JSON.parse_string(FileAccess.get_file_as_string(output_path))
	DirAccess.remove_absolute(output_path)
	if data is Dictionary and not data.frames.is_empty() and not data.ids.is_empty():
		load_show(data)
		feedback.text = "%s   /   %d drones   /   %.2f fps" % [selected_file, lamps.size(), fps]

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
	frames = data.frames
	fps = data.fps
	elapsed = 0
	playing = true
	var bounds := AABB()
	var first := true
	for row in frames:
		for point in row:
			var pos := Vector3(point[0],point[2]+height_offset,-point[1])
			if first:
				bounds.position = pos
				first = false
			bounds = bounds.expand(pos)
	focus = bounds.get_center()
	flying = false
	camera.position = Vector3(0,1.65,clampf(bounds.end.z+maxf(bounds.size.x*0.82,bounds.size.y*1.3),maxf(24,nearest+5),farthest))
	face_show()
	for _id in data.ids:
		var ball := SphereMesh.new()
		ball.radius = 0.18
		ball.height = 0.36
		lamps.append(object_mesh(ball, Color.WHITE, Vector3.ZERO))
		var halo := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.65,1.65)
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
	if frames.is_empty():
		return
	if playing:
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
		lamps[i].position = p.lerp(q,s) + Vector3.UP*height_offset
		var color := Color(float(start[3]),float(start[4]),float(start[5]))
		var target := Color(float(end[3]),float(end[4]),float(end[5]))
		var led := color.lerp(target,s).linear_to_srgb()
		lamps[i].material_override.albedo_color = led
		halos[i].set_shader_parameter("tint",led)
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
	var mode := "FLY   Space up / Shift down" if flying else "WALK   Shift jog"
	status.text = "%s    WASD move    Double Space switch    Click to look    Esc release\nF face show    P pause/resume    R replay     %.1f s  %s" % [mode,elapsed,"" if playing else "PAUSED"]

	if area != Vector3.ZERO:
		status.text += "    Area Flight  %.1f x %.1f x %.1f m" % [area.x,area.y,area.z]

func face_show() -> void:
	camera.look_at(focus)
	pitch = camera.rotation.x
	yaw = camera.rotation.y

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x*0.0023
		pitch = clampf(pitch-event.relative.y*0.0023,-1.45,1.45)
		camera.rotation = Vector3(pitch,yaw,0)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_I:
			open_picker()
		if event.keycode == KEY_ESCAPE:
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
