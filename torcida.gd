extends Node3D

const GROUPS := 16
const SKINS := [Color("80472f"),Color("cf875e"),Color("f4bb8e"),Color("aa6443")]
const HAIR := [Color("322330"),Color("623826"),Color("26202a"),Color("df9c45")]
var batches := []
var groups: Array[MultiMeshInstance3D] = []
var rng := RandomNumberGenerator.new()
var clock := 0.0
var excitement := 0.0
var background := AudioStreamPlayer.new()
var roar := AudioStreamPlayer.new()
var muted := false

func build(length: float, width: float, kits: Array, with_sound := true):
	rng.seed = 936
	for j in GROUPS*2: batches.append([])
	for s in [-1,1]:
		for row in 4:
			section(length+5,width+2+row,s,row,false,kits)
			section(width+1.5,length+3.5+row,s,row,true,kits)
	var sphere := SphereMesh.new()
	sphere.radial_segments = 8
	sphere.rings = 4
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1
	for j in batches.size():
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = sphere if j<GROUPS else BoxMesh.new()
		multi.instance_count = batches[j].size()
		for k in multi.instance_count:
			multi.set_instance_transform(k,batches[j][k][0])
			multi.set_instance_color(k,batches[j][k][1])
		var group := MultiMeshInstance3D.new()
		group.multimesh = multi
		group.material_override = mat
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(group)
		groups.append(group)
	batches.clear()
	add_child(background)
	add_child(roar)
	background.stream = preload("res://arquibancada.res")
	background.volume_db = -16
	if with_sound: background.play()
	roar.stream = preload("res://comemoracao.res")
	roar.volume_db = -5

func part(batch: int, base: Transform3D, pos: Vector3, size: Vector3, color: Color, tilt := 0.0):
	var shape := Basis(Vector3.BACK,tilt).scaled_local(size)
	batches[batch].append([base*Transform3D(shape,pos),color])

func section(span: float, depth: float, s: int, row: int, end: bool, kits: Array):
	var count := int(span*2/0.78)
	var axis := Vector3.RIGHT if end else Vector3.BACK
	var basis := Basis.looking_at(-axis*s)
	for j in count:
		if j%13==0: continue
		var x := (j-(count-1)*0.5)*0.78
		var pos := axis*s*depth+basis.x*x+Vector3.UP*(0.43+row*0.63)
		var base := Transform3D(basis,pos)
		var team: Color = kits[0 if pos.x<0 else 1]
		var shirt: Color = [team,team,team,Color.WHITE,team.darkened(0.33),Color("ffcc4d")][rng.randi_range(0,5)]
		var skin: Color = SKINS[rng.randi_range(0,3)]
		var batch := rng.randi_range(0,GROUPS-1)
		var h := rng.randf_range(0.68,0.86)
		part(batch,base,Vector3(0,0.29,0),Vector3(0.62,h,0.48),shirt)
		part(batch,base,Vector3(0,h,0),Vector3(0.48,0.49,0.47),skin)
		part(batch,base,Vector3(0,h+0.15,0.03),Vector3(0.51,0.27,0.49),HAIR[rng.randi_range(0,3)])
		var scarf := j%5==1 and row%2==1
		var raised := scarf or rng.randf()<0.46
		for side in [-1,1]:
			part(batch,base,Vector3(0.345*side,0.67 if raised else 0.3,0),Vector3(0.15,0.64,0.17),skin,-0.36*side if raised else 0.28*side)
			part(batch,base,Vector3(0.3*side,0.47,0),Vector3(0.22,0.28,0.25),shirt)
			part(batch,base,Vector3(0.09*side,h,-0.222),Vector3(0.048,0.068,0.044),Color("181126"))
		if scarf:
			part(batch+GROUPS,base,Vector3(0,1.08,-0.12),Vector3(1.31,0.19,0.08),team)
			for side in [-1,1]:
				part(batch+GROUPS,base,Vector3(0.49*side,1.08,-0.12),Vector3(0.12,0.2,0.09),Color.WHITE)

func celebrate():
	excitement = 1
	roar.pitch_scale = rng.randf_range(0.94,1.06)
	if not muted: roar.play()

func toggle_sound():
	muted = not muted
	background.stream_paused = muted
	if muted: roar.stop()

func _process(dt: float):
	clock += dt
	excitement = maxf(0,excitement-dt/4)
	for j in groups.size():
		var k := j%GROUPS
		var beat := sin(clock*(5.1+k*0.21)+k*2.39)
		groups[j].position.y = (0.07+0.12*excitement)*(1+beat)+0.26*excitement*absf(sin(clock*7))
		groups[j].position.x = 0.055*cos(clock*3+k)