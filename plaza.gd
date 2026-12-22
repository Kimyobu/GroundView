extends Node3D

var rng := RandomNumberGenerator.new()
var materials := {}
var area := Vector3.ZERO

func surface(color: String, lit := true) -> StandardMaterial3D:
	var key := color + str(lit)
	if not materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(color)
		m.roughness = 0.78
		if not lit: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		materials[key] = m
	return materials[key]

func place(mesh: Mesh, position_m: Vector3, material: Material) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = material
	obj.position = position_m
	add_child(obj)
	return obj

func box(size_m: Vector3, pos: Vector3, color: String, lit := true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size_m
	return place(mesh,pos,surface(color,lit))

func pole(pos: Vector3, height: float, radius: float, color: String) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.82
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	place(mesh,pos + Vector3.UP*height/2,surface(color))

var env := Environment.new()
var sky_mat := ShaderMaterial.new()
var moon := DirectionalLight3D.new()

func set_world(minutes: float, stars: float, clouds: float, light: float) -> void:
	var elevation := -cos(TAU*minutes/1440.0)
	var day := smoothstep(-0.19,0.34,elevation)
	var dusk := 1.0-smoothstep(0.0,0.29,absf(elevation))
	sky_mat.set_shader_parameter("daylight",day)
	sky_mat.set_shader_parameter("twilight",dusk)
	sky_mat.set_shader_parameter("stars_amount",stars)
	sky_mat.set_shader_parameter("clouds",clouds)
	env.ambient_light_energy = lerpf(0.24,0.96,day)*light
	env.ambient_light_color = Color("94a9dc").lerp(Color("fff6eb"),day)
	moon.light_energy = lerpf(0.18,1.15,day)*light
	moon.light_color = Color("abc2ff").lerp(Color("fff6e6"),day).lerp(Color("ff995d"),dusk)
	moon.rotation_degrees = Vector3(-12-52*absf(elevation),minutes/4-37,0)

func build() -> void:
	rng.seed = 824
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat.shader = preload("res://evening.gdshader")
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a3acc9")
	env.ambient_light_energy = 0.66
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	moon.rotation_degrees = Vector3(-29,-37,0)
	moon.light_color = Color("#b4c9ec")
	moon.light_energy = 0.5
	moon.shadow_enabled = true
	add_child(moon)
	var front := area.y/2+2 if area != Vector3.ZERO else 11.0
	var depth := maxf(70,area.x+2)
	var half_width := maxf(44,area.x/2)+6
	var extent := maxf(180,front+depth+60)
	box(Vector3(extent*2,0.2,extent*2),Vector3(0,-0.11,0),"344b40")
	if area != Vector3.ZERO:
		for side in [-1,1]:
			box(Vector3(area.x,0.02,0.16),Vector3(0,0,side*area.y/2),"69bcb0",false)
			box(Vector3(0.16,0.02,area.y),Vector3(side*area.x/2,0,0),"69bcb0",false)
	var ground := BoxMesh.new()
	ground.size = Vector3(half_width*2,0.12,depth)
	var paving := ShaderMaterial.new()
	paving.shader = preload("res://paving.gdshader")
	place(ground,Vector3(0,-0.06,front+depth/2),paving)
	for x in [2-half_width,half_width-2]:
		for z in range(int(front)+5,int(front+depth),12):
			pole(Vector3(x,0,z),3.0,0.065,"434b52")
			box(Vector3(0.42,0.28,0.42),Vector3(x,3.08,z),"ffdfa4",false)
			box(Vector3(0.55,0.07,0.55),Vector3(x,3.25,z),"404751")
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(x,2.95,z)
			lamp.light_color = Color("#ffc489")
			lamp.light_energy = 2.2
			lamp.omni_range = 9
			add_child(lamp)
			var bx: float = x-signf(x)*2
			for offset in [-0.18,0.0,0.18]:
				box(Vector3(0.15,0.09,2.1),Vector3(bx+offset,0.46,z+2),"986d48")
			for offset in [-0.78,0.78]:
				box(Vector3(0.53,0.44,0.09),Vector3(bx,0.22,z+2+offset),"404752")
	for side in [-1,1]:
		await get_tree().process_frame
		for i in range(16):
			var x: float = side*rng.randf_range(half_width+4,half_width+20)
			var z := rng.randf_range(-28,62)
			pole(Vector3(x,0,z),3.6,0.22,"584c43")
			for j in range(4):
				var crown := SphereMesh.new()
				crown.radial_segments = 10
				crown.rings = 5
				var obj := place(crown,Vector3(x+rng.randf_range(-1,1),3.8+rng.randf(),z+rng.randf_range(-1,1)),surface(["354f40","405943","304c43"][j%3]))
				obj.scale = Vector3(3.4,2.7,3.5)
	for i in range(28):
		var x := -100.0+i*7.5
		var h := rng.randf_range(3,11)
		var z := rng.randf_range(-68,-48)-area.y/2
		box(Vector3(6,h,6),Vector3(x,h/2,z),"364152")
		for level in range(1,int(h/2)):
			for col in [-2,0,2]:
				if rng.randf()<0.48:
					box(Vector3(0.7,0.52,0.05),Vector3(x+col,level*2,z+3.04),"cbac81",false)
