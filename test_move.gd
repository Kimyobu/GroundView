extends SceneTree

var game

func _initialize():
	run.call_deferred()

func key(code: Key, shift:=false, ctrl:=false, alt:=false):
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	e.shift_pressed = shift
	e.ctrl_pressed = ctrl
	e.alt_pressed = alt
	root.push_input(e)

func drag(x: float,y: float,ctrl:=false):
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(x,y)
	e.ctrl_pressed = ctrl
	root.push_input(e)

func click(button: MouseButton):
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = true
	root.push_input(e)

func run():
	game = load("res://field.tscn").instantiate()
	root.add_child(game)
	while game.loading: await process_frame
	var mover = game.mover
	key(KEY_P)
	var t = game.elapsed
	var first = game.lamps[0].position
	var last = game.lamps.back().position
	var viewer = game.camera.global_transform
	key(KEY_G)
	assert(mover.active and root.get_camera_3d()==game.edit_camera)
	var initial = game.edit_camera.global_transform
	key(KEY_TAB)
	drag(100,50)
	click(MOUSE_BUTTON_WHEEL_UP)
	assert(game.edit_camera.global_transform!=initial and mover.offset==Vector3.ZERO)
	assert(game.camera.global_transform==viewer)
	key(KEY_TAB)
	key(KEY_F)
	key(KEY_Z)
	key(KEY_1)
	key(KEY_2)
	key(KEY_PERIOD)
	key(KEY_5)
	await process_frame
	await process_frame
	assert(mover.offset==Vector3(0,12.5,0))
	assert(game.lamps[0].position.is_equal_approx(first+mover.offset))
	assert(game.lamps.back().position.is_equal_approx(last+mover.offset))
	assert(game.elapsed==t)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("TEMP")+"/move_test.png")
	key(KEY_TAB)
	drag(30,20)
	assert(mover.offset==Vector3(0,12.5,0))
	key(KEY_ENTER)
	assert(root.get_camera_3d()==game.camera and game.camera.global_transform==viewer)
	assert(not mover.active and not game.playing)
	key(KEY_G)
	key(KEY_Y)
	key(KEY_MINUS)
	key(KEY_7)
	click(MOUSE_BUTTON_LEFT)
	assert(mover.offset==Vector3(0,12.5,7))
	key(KEY_G)
	key(KEY_X)
	drag(120,-90,true)
	assert(mover.offset.x>0 and mover.offset.x==round(mover.offset.x))
	click(MOUSE_BUTTON_RIGHT)
	assert(mover.offset==Vector3(0,12.5,7))
	key(KEY_G)
	key(KEY_Z,true)
	drag(80,30)
	assert(mover.offset.y==12.5 and mover.offset.x>0)
	key(KEY_ESCAPE)
	key(KEY_Z,false,true)
	assert(mover.offset==Vector3(0,12.5,0))
	key(KEY_Z,true,true)
	assert(mover.offset==Vector3(0,12.5,7))
	key(KEY_F)
	assert((-game.camera.global_basis.z).dot(game.camera.position.direction_to(game.focus+mover.offset))>0.999)
	key(KEY_G,false,false,true)
	assert(mover.offset==Vector3.ZERO)
	key(KEY_P)
	key(KEY_G)
	drag(-10,5)
	await process_frame
	await process_frame
	assert(game.elapsed==t and mover.offset.length()>0)
	key(KEY_ESCAPE)
	assert(game.playing and mover.offset==Vector3.ZERO)
	print("PASS show move: ",game.lamps.size()," drones")
	quit()
