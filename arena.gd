extends Node3D

const HALF_LENGTH := 36.0
const HALF_WIDTH := 22.0
const WHITE = Color("f8fff1")
const DARK = Color("11233b")
const KITS = [Color("2086ff"), Color("ff4938")]
const SKINS := ["Clássico","Noite neon"]
var skin := 0
var crowd := preload("res://torcida.gd").new()
var materials := {}
var cube := BoxMesh.new()

func box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, shadow := true) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = cube
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.92
		materials[color] = mat
	part.material_override = materials[color]
	part.position = pos
	part.scale = size
	if not shadow:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func line(x: float, z: float, w: float, d: float):
	box(self, Vector3(x,0.012,z),Vector3(w,0.018,d),WHITE,false)

func build(with_sound := true):
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-53,-34,0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70
	sun.light_energy = 0.78
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101537") if skin else Color("86c6ef")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e4eeff")
	env.ambient_light_energy = 0.42
	if skin:
		env.ambient_light_color = Color("b3cbff")
		env.ambient_light_energy = 0.54
		sun.light_color = Color("e4edff")
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	box(self,Vector3(0,-0.3,0),Vector3(2*HALF_LENGTH+14,0.4,2*HALF_WIDTH+18),Color("141c40") if skin else Color("103e36"))
	var stripe := HALF_LENGTH/8
	for i in 16:
		var x := (i-7.5)*stripe
		if skin:
			for j in 10:
				box(self,Vector3(x,-0.1,(j-4.5)*4.4),Vector3(stripe,0.2,4.4),Color("126760") if (i+j)%2 else Color("14766b"),false)
		else:
			box(self,Vector3(x,-0.1,0),Vector3(stripe,0.2,2*HALF_WIDTH),Color("208747") if i%2 else Color("19773f"),false)
	line(0,0,0.09,2*HALF_WIDTH)
	line(0,0,0.28,0.28)
	for i in 64:
		var a := TAU*i/64
		var mark := box(self,Vector3(5.3*cos(a),0.013,5.3*sin(a)),Vector3(0.09,0.016,0.53),WHITE,false)
		mark.rotation.y = -a
	for s in [-1,1]:
		line(0,HALF_WIDTH*s,2*HALF_LENGTH,0.11)
		line(HALF_LENGTH*s,0,0.11,2*HALF_WIDTH)
		line((HALF_LENGTH-10)*s,0,0.1,22)
		line((HALF_LENGTH-3)*s,0,0.1,11.4)
		line((HALF_LENGTH-6.6)*s,0,0.22,0.22)
		for t in [-1,1]:
			line((HALF_LENGTH-5)*s,11*t,10,0.1)
			line((HALF_LENGTH-1.5)*s,5.7*t,3,0.1)
			box(self,Vector3(HALF_LENGTH*s,1.2,3*t),Vector3(0.16,2.4,0.16),WHITE)
			box(self,Vector3((HALF_LENGTH+0.7)*s,2.4,3*t),Vector3(1.4,0.1,0.1),WHITE)
		box(self,Vector3(HALF_LENGTH*s,2.4,0),Vector3(0.16,0.16,6.16),WHITE)
		for j in 21:
			box(self,Vector3((HALF_LENGTH+1.4)*s,1.2,-3+j*0.3),Vector3(0.044,2.4,0.044),WHITE,false)
			box(self,Vector3((HALF_LENGTH+0.7)*s,2.4,-3+j*0.3),Vector3(1.4,0.044,0.044),WHITE,false)
		for j in 9:
			box(self,Vector3((HALF_LENGTH+1.4)*s,j*0.3,0),Vector3(0.03,0.03,6),WHITE,false)
			for t in [-1,1]:
				box(self,Vector3((HALF_LENGTH+0.7)*s,j*0.3,3*t),Vector3(1.4,0.03,0.03),WHITE,false)
		if skin: night_lights(s)
		stands(s)
		goal_label(s)
	add_child(crowd)
	crowd.build(HALF_LENGTH,HALF_WIDTH,KITS,with_sound)

func night_lights(s: int):
	var tint := Color("38f6ff") if s<0 else Color("ff58d9")
	var rail := box(self,Vector3((HALF_LENGTH+2.9)*s,0.34,0),Vector3(0.12,0.24,2*HALF_WIDTH+4),tint,false)
	rail.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box(self,Vector3(0,0.52,(HALF_WIDTH+1.28)*s),Vector3(77,0.12,0.18),tint,false)
	for side in [-1,1]:
		var base := Vector3((HALF_LENGTH+7)*s,0,side*(HALF_WIDTH+5))
		box(self,base+Vector3.UP*6,Vector3(0.38,12,0.38),DARK)
		var rig := Node3D.new()
		add_child(rig)
		rig.position = base+Vector3.UP*12
		rig.look_at(Vector3.ZERO)
		box(rig,Vector3.ZERO,Vector3(5.5,2,0.24),DARK)
		for j in 8:
			var lamp := box(rig,Vector3((j%4-1.5)*1.32,0.44 if j<4 else -0.44,-0.16),Vector3(1.18,0.74,0.1),Color("dafaff"),false)
			lamp.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func goal_label(s: int):
	var label := Label3D.new()
	label.text = "FUT 4 FUN"
	label.font_size = 80
	label.pixel_size = 0.011
	label.outline_size = 0
	label.modulate = Color("baffa4")
	label.rotation_degrees.x = -90
	label.rotation_degrees.y = -90*s
	label.position = Vector3((HALF_LENGTH+2.1)*s,0,0)
	add_child(label)

func stands(s: int):
	for row in 4:
		var h := 0.5+row*0.63
		box(self,Vector3(0,h/2-0.1,(HALF_WIDTH+2+row)*s),Vector3(2*HALF_LENGTH+10,h,1),DARK)
		box(self,Vector3((HALF_LENGTH+3.5+row)*s,h/2-0.1,0),Vector3(1,h,2*HALF_WIDTH+3),DARK)
	for j in 32:
		box(self,Vector3((j-15.5)*2.45,0.18,(HALF_WIDTH+1.28)*s),Vector3(2.39,0.58,0.18),(DARK if j%2 else Color("6750cc")) if skin else [DARK,Color("9feb56"),DARK,Color("4757cf")][j%4])

var round_mesh := SphereMesh.new()
var body_mesh := CapsuleMesh.new()

func oval(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var part := box(parent,pos,size,color)
	part.mesh = round_mesh
	return part

func joint(parent: Node3D, title: String, pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = title
	pivot.position = pos
	parent.add_child(pivot)
	return pivot

const ROSTER := [
	["Davi","b56b49","281e2d","ffdb45"],
	["Theo","ffbd83","803e23","78e5ee"],
	["Luna","df9161","432035","fa699f"],
	["Bento","884a36","ffda78","4ef2bf"],
	["Yumi","ffd1a1","24203d","ff7293"],
	["Ravi","be7040","171a2e","8aff4f"],
	["Mel","804633","341e2b","ffb22b"],
	["Nico","f3ad78","b93c26","fae557"],
	["Lia","a45e42","492859","51ecdc"],
	["Caio","eb9f6c","25324d","ff8042"],
	["Sol","ffc493","f69a33","842df1"],
	["Ivo","92563e","dce5ff","f95371"]
]

func hairstyle(torso: Node3D, id: int, hair: Color, accent: Color):
	if id not in [3,5,9]:
		oval(torso,Vector3(0,1.79,0.065),Vector3(0.906,0.62,0.87),hair)
		oval(torso,Vector3(0,1.65,0.158),Vector3(0.806,0.55,0.608),hair)
	match id:
		0,6:
			var radius := 0.305 if id==0 else 0.36
			for j in 12:
				var a := j*TAU/12
				oval(torso,Vector3(radius*cos(a),1.91+0.03*cos(3*a),radius*sin(a)),Vector3(0.35,0.36,0.35),hair)
			oval(torso,Vector3(0,1.967,0),Vector3(0.6,0.38,0.6),hair)
			if id==6:
				for side in [-1,1]:
					oval(torso,Vector3(0.36*side,2.13,0.09),Vector3.ONE*0.45,hair)
					oval(torso,Vector3(0.37*side,1.98,0.04),Vector3(0.39,0.1,0.44),accent)
		1,10:
			for j in 4:
				oval(torso,Vector3(-0.22+j*0.14,1.898,-0.26),Vector3(0.28,0.44-j*0.035,0.31),hair).rotation.z = -0.68
			if id==10:
				for side in [-1,1]:
					for k in 5:
						oval(torso,Vector3(side*(0.39+k*0.017),1.77-0.103*k,0.15),Vector3.ONE*(0.235-0.017*k),hair if k!=3 else accent)
		2:
			oval(torso,Vector3(0,2.08,0.31),Vector3(0.29,0.22,0.29),accent)
			oval(torso,Vector3(0,1.97,0.52),Vector3(0.4,0.74,0.37),hair).rotation.x = -0.47
			oval(torso,Vector3(0,1.81,-0.016),Vector3(0.93,0.115,0.91),accent)
		3:
			oval(torso,Vector3(0,1.85,0.045),Vector3(0.83,0.4,0.79),Color("382332"))
			for j in 5:
				oval(torso,Vector3(0,2.04-j*0.04,-0.32+j*0.165),Vector3(0.24,0.46,0.25),hair).rotation.x = -0.32
		4:
			for side in [-1,1]:
				oval(torso,Vector3(0.357*side,1.64,0.06),Vector3(0.27,0.72,0.58),hair)
			for j in 5:
				oval(torso,Vector3(-0.26+j*0.13,1.89,-0.26),Vector3(0.21,0.32,0.26),hair)
			for k in 2:
				oval(torso,Vector3(0.32,1.83+k*0.066,-0.325),Vector3(0.16,0.046,0.065),accent).rotation.z = -0.35
		5:
			oval(torso,Vector3(0,1.82,0.035),Vector3(0.855,0.45,0.8),hair)
			for side in [-1,1]:
				oval(torso,Vector3(0.15*side,1.607,-0.391),Vector3(0.268,0.207,0.075),accent)
				oval(torso,Vector3(0.15*side,1.607,-0.414),Vector3(0.216,0.154,0.061),DARK)
				oval(torso,Vector3(0.13*side,1.635,-0.446),Vector3(0.075,0.024,0.018),WHITE)
			oval(torso,Vector3(0,1.63,-0.41),Vector3(0.11,0.045,0.035),accent)
		7:
			oval(torso,Vector3(0,1.49,0.007),Vector3(0.82,0.44,0.77),hair)
			oval(torso,Vector3(0,1.51,-0.361),Vector3(0.21,0.14,0.065),Color("f3ad78"))
			oval(torso,Vector3(0,2.135,0.15),Vector3(0.39,0.36,0.4),hair)
		8:
			for j in 9:
				var a := PI*j/8
				oval(torso,Vector3(0.4*cos(a),1.62,0.4*sin(a)),Vector3(0.145,0.8,0.165),hair)
				oval(torso,Vector3(0.4*cos(a),1.36,0.4*sin(a)),Vector3(0.135,0.075,0.15),accent)
			oval(torso,Vector3(0,1.81,-0.016),Vector3(0.93,0.115,0.91),accent)
		9:
			oval(torso,Vector3(0,1.83,0.01),Vector3(0.93,0.62,0.88),hair)
			oval(torso,Vector3(0,1.82,0.01),Vector3(0.97,0.2,0.94),accent)
			oval(torso,Vector3(0,2.16,0.01),Vector3.ONE*0.23,accent)
		11:
			for j in 6:
				oval(torso,Vector3(-0.32+j*0.125,1.99,-0.095),Vector3(0.195,0.43,0.49),hair).rotation.z = -0.47

func athlete(i: int, id := -1) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	if id<0 or id>=ROSTER.size(): id = i
	root.name = ROSTER[id][0]
	root.set_meta("visual",id)
	var skin := Color(ROSTER[id][1])
	var hair := Color(ROSTER[id][2])
	var accent := Color(ROSTER[id][3])
	var body := joint(root,"Body",Vector3.ZERO)
	var torso := joint(body,"Torso",Vector3.ZERO)
	for s in [-1,1]:
		var leg := joint(body,"LegL" if s<0 else "LegR",Vector3(0.156*s,0.65,0))
		var knee := joint(leg,"Knee",Vector3(0,-0.25,0))
		oval(leg,Vector3(0,-0.14,0),Vector3(0.23,0.39,0.23),WHITE)
		oval(leg,Vector3(0,-0.19,0),Vector3(0.236,0.105,0.24),KITS[i])
		oval(knee,Vector3(0,-0.10,0),Vector3(0.216,0.38,0.22),WHITE)
		oval(knee,Vector3(0,-0.26,-0.07),Vector3(0.31,0.25,0.49),DARK)
		oval(knee,Vector3(0,-0.33,-0.07),Vector3(0.30,0.13,0.47),accent)
	oval(body,Vector3(0,0.69,0),Vector3(0.68,0.42,0.51),DARK)
	var shirt := oval(torso,Vector3(0,1.065,0),Vector3(0.705,0.39,0.54),KITS[i])
	shirt.mesh = body_mesh
	oval(torso,Vector3(0,1.16,0),Vector3(0.725,0.115,0.56),WHITE)
	oval(torso,Vector3(0,1.62,-0.025),Vector3(0.82,0.77,0.76),skin)
	for s in [-1,1]:
		var arm := joint(torso,"ArmL" if s<0 else "ArmR",Vector3(0.387*s,1.18,0))
		oval(arm,Vector3(0.06*s,-0.22,0),Vector3(0.21,0.43,0.24),skin).rotation.z = 0.22*s
		oval(arm,Vector3(0.03*s,-0.085,0),Vector3(0.26,0.18,0.30),WHITE)
		oval(arm,Vector3.ZERO,Vector3(0.295,0.36,0.34),KITS[i])
		oval(torso,Vector3(0.391*s,1.585,0),Vector3(0.14,0.191,0.136),skin)
		oval(torso,Vector3(0.147*s,1.60,-0.376),Vector3(0.081,0.126,0.06),DARK)
		oval(torso,Vector3(0.147*s-0.011,1.625,-0.403),Vector3.ONE*0.025,WHITE)
		oval(torso,Vector3(0.148*s,1.71,-0.356),Vector3(0.125,0.035,0.035),hair).rotation.z = s*0.14
	oval(torso,Vector3(0,1.48,-0.383),Vector3(0.095,0.037,0.045),DARK)
	hairstyle(torso,id,hair,accent)
	# Girar o tronco a partir da cintura.
	torso.position.y = 0.75
	for part in torso.get_children():
		part.position.y -= torso.position.y
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.68
	torus.outer_radius = 0.77
	ring.mesh = torus
	ring.material_override = materials[KITS[i]]
	ring.position.y = 0.07
	root.add_child(ring)
	return root

func football() -> Node3D:
	var ball := Node3D.new()
	add_child(ball)
	var shell := box(ball,Vector3.ZERO,Vector3.ONE,WHITE)
	var sphere := SphereMesh.new()
	sphere.radius = 0.36
	sphere.height = 0.72
	shell.mesh = sphere
	for axis in [Vector3.UP,Vector3.RIGHT,Vector3.BACK]:
		for s in [-1,1]:
			box(ball,axis*s*0.32,Vector3.ONE*0.22-axis*0.13,DARK)
	return ball
