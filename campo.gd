extends "res://arena.gd"

signal leave_match
var teams := [0,1,0,1]
var team_names := ["Azul","Coral"]
var return_button: Button
const NORMAL := 7.8
const FAST := 11.4
var pace := [NORMAL,NORMAL,NORMAL,NORMAL]
var energy := [1.0,1.0,1.0,1.0]
var tired := [false,false,false,false]
var rest := [0.0,0.0,0.0,0.0]
var sprint_input := [false,false,false,false]
var meters: Array[ProgressBar] = []
var count := 2
var visuals := [0,1,2,3]
var seat := 0
var limit := 5
const Room = preload("res://sala.gd")
var room: Room
var net_time := 0.0
var remote_moves := [Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var remote_aim := remote_moves.duplicate()
var remote_pressed := [false,false,false,false]
var last_input := [0,0,0,0]
var snapshot := PackedFloat32Array()
var frame_id := 0
var frame_speed := 0.0
var frame_bar := false

const KEYS = [[KEY_A,KEY_D,KEY_W,KEY_S],[KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]]
const R = 0.36
var players: Array[Node3D] = []
var ball: Node3D
var impacts := preload("res://impactos.gd").new()
const FRAME_RADIUS := 0.08
const GOAL_HALF_WIDTH := 3.0
const BAR_HEIGHT := 2.4
var velocity := Vector3.ZERO
var facing := [Vector3.RIGHT,Vector3.LEFT]
var score := [0,0]
var cooldown := [0.0,0.0]
const FALL_TIME := 1.12
var down := [0.0,0.0]
var slide := [Vector3.ZERO,Vector3.ZERO]
var pair_locks := {}
var stride := [0.0,0.0]
var pause_time := 0.0
var finished := false
var paused := false
var bump := 0
var sound_hint: Label
var board: Label
var banner: Label

var cam := Camera3D.new()
var player_cam := false
var cam_hint: Label
var aim_blend := 0.0
var look_offset := Vector2.ZERO
var view_direction := Vector3.RIGHT
var gauges: Array[ProgressBar] = []
var charge := [0.0,0.0]
var held := [false,false]
const CHARGE_TIME := 0.78
const SWING := 0.075
var reticle := preload("res://mira.gd").new()
var cursor := Vector2.ZERO
var shot_direction := Vector3.RIGHT
var mouse_down := false
var mouse_released := false
var mouse_high := false
var pending := [-1.0,-1.0]
var windup := [0.0,0.0]
var high := [false,false]
var running := [0.0,0.0]
var last_power := [0.0,0.0]
var hints: Array[Label] = []
const HINTS = ["WASD   •   Segure o clique e mire","Setas   •   Segure e solte ENTER"]

const TACKLE_TIME := 0.60
const RELOAD := 4.5
const COST := 0.20
const SPRINT_SECONDS := 6.0
const JUMP_TIME := 0.64
const JUMP_HEIGHT := 1.05
const PLAYER_FIELDS := 19
var shots := [0]
var saves := [0]
var goals_scored := [0]
var last_team_touch := [-1,-1]
var shot_danger_team := -1
var shot_danger_time := 0.0
var stats_label: Label
var jump_requested := [false,false,false,false]
var jump_timer := [0.0,0.0,0.0,0.0]
var tackle := [0.0,0.0,0.0,0.0]
var recharge := [0.0,0.0,0.0,0.0]
var requested := [false,false,false,false]
var connected := [false,false,false,false]
var tackle_labels: Array[Label] = []
var confined := false
var mouse_hint: Label

func mouse_mode():
	var active := confined and not paused and not finished and get_window().has_focus()
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED if active else Input.MOUSE_MODE_VISIBLE
	mouse_hint.text = "F2  •  Soltar mouse" if confined else "F2  •  Prender mouse"

func _exit_tree():
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func tackle_status(i: int):
	var label := tackle_labels[i]
	if not label.visible: return
	var key := "Botão direito" if i==0 or room else "Ponto numérico"
	var status := key+"  •  Carrinho"
	var tint := Color("9ce8ff")
	if recharge[i]>0:
		status = "Carrinho  •  %.1f s" % snappedf(ceilf(recharge[i]*10)/10,0.1)
		tint = Color("ffcc78")
	elif energy[i]<COST or tired[i]:
		status = "Carrinho  •  Sem energia"
		tint = Color("ff9378")
	if label.text!=status:
		label.text = status
		label.add_theme_color_override("font_color",tint)

func update_jump(i: int, dt: float):
	jump_timer[i] = maxf(0,jump_timer[i]-dt)
	if jump_requested[i] and jump_timer[i]<=0 and down[i]<=0 and tackle[i]<=0:
		jump_timer[i] = JUMP_TIME+0.32-dt
	jump_requested[i] = false
	var t := clampf((jump_timer[i]-0.32)/JUMP_TIME,0,1)
	players[i].position.y = 4*JUMP_HEIGHT*t*(1-t)

func begin_tackle(i: int, move: Vector3):
	if players[i].position.y>0 or recharge[i]>0 or down[i]>0 or tired[i] or energy[i]<COST or cooldown[i]>0 or pending[i]>=0: return
	if move.length_squared()>0.01: facing[i] = move.normalized()
	players[i].look_at(players[i].position+facing[i])
	energy[i] = maxf(0,energy[i]-COST)
	rest[i] = 1.2
	tackle[i] = TACKLE_TIME
	recharge[i] = RELOAD
	connected[i] = false
	running[i] = 0.0
	release_power(i,false,0)
	if i==seat:
		mouse_down = false
		mouse_released = false
		reticle.hide()

func tackle_pose(i: int):
	var t: float = TACKLE_TIME-tackle[i]
	var slide_weight := smoothstep(0,0.12,t)*(1-smoothstep(0.37,TACKLE_TIME,t))
	var body := players[i].get_node("Body") as Node3D
	body.position.y = -0.36*slide_weight
	body.rotation.z = 0.18*slide_weight
	body.get_node("Torso").rotation = Vector3(0.44,-0.18,0.12)*slide_weight
	for side in [-1,1]:
		var leg := body.get_node("LegL" if side<0 else "LegR")
		var arm := body.get_node("Torso/ArmL" if side<0 else "Torso/ArmR")
		leg.rotation.x = (1.4 if side>0 else 1.68)*slide_weight
		leg.get_node("Knee").rotation.x = (-0.1 if side>0 else -1.33)*slide_weight
		arm.rotation = Vector3(-0.58*slide_weight,0,side*0.86*slide_weight)

func sliding(i: int) -> bool:
	return tackle[i]>0.16 and tackle[i]<0.56

func tackle_ball(i: int):
	if connected[i] or not sliding(i) or ball.position.y>0.85: return
	var delta_pos := ball.position-players[i].position
	delta_pos.y = 0
	if delta_pos.length()>1.4 or delta_pos.dot(facing[i])<0: return
	velocity = facing[i]*16.0+Vector3.UP*2.0
	impacts.shoot(0.42)
	connected[i] = true
	record_touch(i)

func record_touch(i: int):
	last_team_touch[teams[i]] = i
	if shot_danger_time>0 and shot_danger_team>=0 and teams[i]!=shot_danger_team:
		var defend_x := -HALF_LENGTH if teams[i]==0 else HALF_LENGTH
		if absf(ball.position.x-defend_x)<14.0:
			saves[i] += 1
			shot_danger_time = 0.0

func reset_stats():
	for i in count:
		shots[i] = 0
		saves[i] = 0
		goals_scored[i] = 0

func player_name(i: int) -> String:
	if room and i<room.nicks.size(): return room.nicks[i]
	return "Jogador %d" % (i+1)

func show_stats():
	var team_shots := [0,0]
	var team_saves := [0,0]
	var top_goals := 0
	var top_saves := 0
	for i in count:
		team_shots[teams[i]] += shots[i]
		team_saves[teams[i]] += saves[i]
		if goals_scored[i]>top_goals: top_goals = goals_scored[i]
		if saves[i]>top_saves: top_saves = saves[i]
	var scorers := PackedStringArray()
	var keepers := PackedStringArray()
	for i in count:
		if top_goals>0 and goals_scored[i]==top_goals: scorers.append(player_name(i))
		if top_saves>0 and saves[i]==top_saves: keepers.append(player_name(i))
	var lines := PackedStringArray([
		"CHUTES PRO GOL:   %s %d  ×  %d %s" % [team_names[0],team_shots[0],team_shots[1],team_names[1]],
		"DEFESAS:   %s %d  ×  %d %s" % [team_names[0],team_saves[0],team_saves[1],team_names[1]],
		"ARTILHEIRO:   %s (%d gol%s)" % [", ".join(scorers),top_goals,"" if top_goals==1 else "s"] if top_goals>0 else "ARTILHEIRO:   Nenhum gol",
	])
	if top_saves>0:
		lines.append("PAREDÃO:   %s (%d defesa%s)" % [", ".join(keepers),top_saves,"" if top_saves==1 else "s"])
	var details := PackedStringArray()
	for i in count:
		details.append("%s (%dG · %dC · %dD)" % [player_name(i),goals_scored[i],shots[i],saves[i]])
	if count<=4:
		lines.append("   |   ".join(details))
	else:
		var half := ceili(count/2.0)
		lines.append("   |   ".join(details.slice(0,half)))
		lines.append("   |   ".join(details.slice(half)))
	banner.position.y = 148
	return_button.position.y = 488
	stats_label.text = "\n".join(lines)
	stats_label.show()

func setup_view(layer: CanvasLayer):
	get_viewport().msaa_3d = Viewport.MSAA_2X
	cam.fov = 66
	add_child(cam)
	cam.current = true
	for i in count:
		var bar := ProgressBar.new()
		bar.position = Vector2(125+i*642,765)
		bar.size = Vector2(388,15)
		bar.max_value = 1
		bar.step = 0.001
		bar.show_percentage = false
		for key in ["background","fill"]:
			var style := StyleBoxFlat.new()
			style.bg_color = DARK if key=="background" else KITS[teams[i]]
			style.set_corner_radius_all(6)
			bar.add_theme_stylebox_override(key,style)
		layer.add_child(bar)
		gauges.append(bar)

func follow(dt: float, snap := false):
	var p := players[seat].position
	p.y = 0
	var offset := ball.position-p
	offset.y = 0
	var distance := offset.length()
	var zoom := smoothstep(1.0,6.0,distance)
	if snap:
		aim_blend = 0
		look_offset = Vector2.ZERO
	var aiming: bool = mouse_down or mouse_released or pending[seat]>=0
	var blend := 1-exp(-10*dt)
	aim_blend = lerpf(aim_blend,1.0 if aiming else 0.0,blend)
	# A posição absoluta limita o giro e evita deriva com o mouse parado.
	var pointer := (cursor/get_viewport().get_visible_rect().size*2-Vector2.ONE).clamp(-Vector2.ONE,Vector2.ONE)
	look_offset = look_offset.lerp(pointer if mouse_down else Vector2.ZERO,blend)
	if player_cam:
		var base_dir := Vector3.RIGHT if teams[seat]==0 else Vector3.LEFT
		var yaw := view_direction.signed_angle_to(base_dir,Vector3.UP)
		var turn := clampf(yaw*(1-exp(-9*dt)),-5.5*dt,5.5*dt)
		view_direction = view_direction.rotated(Vector3.UP,turn).normalized()
		var forward := view_direction.rotated(Vector3.UP,-look_offset.x*0.43)
		var desired := p-forward*6.2+Vector3.UP*5.4+forward.cross(Vector3.UP)*1.2
		cam.position = desired if snap else cam.position.lerp(desired,1-exp(-14*dt))
		cam.look_at(p+forward*(4.5-look_offset.y*1.9)+Vector3.UP*0.9)
		return
	var focus := aim_blend*(1-zoom)
	var goal_dir := Vector3((HALF_LENGTH if teams[seat]==0 else -HALF_LENGTH)-p.x,0,-p.z).normalized()
	var target := view_direction
	if distance>2.8:
		target = offset.normalized()
	if aiming and distance<4.5:
		target = goal_dir
	var yaw := view_direction.signed_angle_to(target,Vector3.UP)
	var turn := clampf(yaw*(1-exp(-9*dt)),-5.5*dt,5.5*dt)
	view_direction = view_direction.rotated(Vector3.UP,turn).normalized()
	var forward := view_direction.rotated(Vector3.UP,-look_offset.x*0.43)
	var back := lerpf(3.9+2.0*zoom,5.8,focus)
	var height := lerpf(9.6-3.9*zoom,7.1,focus)
	var shoulder := lerpf(1.75*(1-zoom),2.75,focus)
	var desired := p-forward*back+Vector3.UP*height+forward.cross(Vector3.UP)*shoulder
	cam.position = desired if snap else cam.position.lerp(desired,1-exp(-14*dt))
	var ahead := lerpf(4.4+zoom*0.2,7.0,focus)-look_offset.y*1.9
	cam.look_at(p+forward*ahead+Vector3.UP*0.55)

func release_power(i: int, pressed: bool, dt: float) -> float:
	var power := -1.0
	if pressed:
		charge[i] = minf(1,charge[i]+dt/CHARGE_TIME)
	elif held[i]:
		power = charge[i]
		charge[i] = 0.0
	held[i] = pressed
	if i>=gauges.size() or (room and i!=seat): return power
	gauges[i].value = charge[i]
	var fill := gauges[i].get_theme_stylebox("fill") as StyleBoxFlat
	fill.bg_color = KITS[teams[i]].lerp(Color("ffe153"),smoothstep(0.45,0.9,charge[i]))
	hints[i].text = "FORÇA   %d%%   •   Solte para chutar" % roundi(charge[i]*100) if pressed else HINTS[0 if room else i]
	return power

func caption(layer: CanvasLayer, pos: Vector2, size: Vector2, words: String, tint: Color, font_size: int) -> Label:
	var label := Label.new()
	layer.add_child(label)
	label.position = pos
	label.size = size
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",tint)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("0b1832f5")
	bg.set_corner_radius_all(12)
	label.add_theme_stylebox_override("normal",bg)
	return label

func _ready():
	if room:
		teams = room.teams.duplicate()
		team_names = room.team_names.duplicate()
	add_child(impacts)
	build()
	for values in [teams,visuals,pace,energy,tired,rest,sprint_input,remote_moves,remote_aim,remote_pressed,last_input,jump_requested,jump_timer,tackle,recharge,requested,connected,facing,cooldown,down,slide,stride,charge,held,pending,windup,high,running,last_power,shots,saves,goals_scored]:
		while values.size()<count: values.append(values[0])
	for i in count:
		var player := athlete(teams[i],room.visuals[i] if room else visuals[i])
		players.append(player)
		if room:
			var tag := Label3D.new()
			tag.text = room.nicks[i]
			tag.modulate = Color("96daff") if teams[i]==0 else Color("ffb098")
			tag.position.y = 2.55
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.pixel_size = 0.012
			tag.visible = i!=seat
			player.add_child(tag)
	if room: room.received.connect(receive_packet)
	ball = football()
	var layer := CanvasLayer.new()
	add_child(layer)
	setup_view(layer)
	sound_hint = caption(layer,Vector2(1070,22),Vector2(190,42),"M  •  Silenciar torcida",WHITE,16)
	var mouse_prefs := ConfigFile.new()
	mouse_prefs.load("user://mouse.cfg")
	confined = mouse_prefs.get_value("mouse","confined",false)
	mouse_hint = caption(layer,Vector2(1070,69),Vector2(190,34),"",WHITE,15)
	cam_hint = caption(layer,Vector2(1070,108),Vector2(190,34),"Q  •  Câmera: Bola",WHITE,15)
	layer.add_child(reticle)
	reticle.hide()
	caption(layer,Vector2(20,22),Vector2(206,42),team_names[0],Color("76c5ff"),17)
	board = caption(layer,Vector2(232,17),Vector2(112,52),"",WHITE,27)
	caption(layer,Vector2(350,22),Vector2(206,42),team_names[1],Color("ff8772"),17)
	for i in count:
		hints.append(caption(layer,Vector2(125+i*642,710),Vector2(388,46),HINTS[0 if room else i],WHITE,18))
	if room or count==1:
		for i in count:
			hints[i].visible = i==seat
			gauges[i].visible = i==seat
			hints[i].position.x = 446
			gauges[i].position.x = 446
	var mode := "Treino livre" if limit==0 else ("Gol de ouro" if limit==1 else "Até %d gols" % limit)
	if room: mode += "   •   "+room.nicks[seat]
	caption(layer,Vector2(581,22),Vector2(330,42),mode+"   •   F1 menu",WHITE,16)
	banner = caption(layer,Vector2(323,312),Vector2(634,85),"",WHITE,24)
	stats_label = caption(layer,Vector2(283,234),Vector2(714,240),"",Color("dcecff"),17)
	stats_label.hide()
	return_button = Button.new()
	layer.add_child(return_button)
	return_button.position = Vector2(483,414)
	return_button.size = Vector2(314,58)
	return_button.text = "Voltar ao lobby" if room else "Voltar ao menu"
	return_button.add_theme_font_size_override("font_size",22)
	return_button.pressed.connect(func():
		if not finished: return
		if room: room.back_to_lobby()
		else: leave_match.emit())
	for i in count:
		var meter := gauges[i].duplicate() as ProgressBar
		layer.add_child(meter)
		meters.append(meter)
		meter.position = gauges[i].position+Vector2(0,-69)
		meter.size.y = 10
		var fill := StyleBoxFlat.new()
		fill.set_corner_radius_all(5)
		meter.add_theme_stylebox_override("fill",fill)
		var label := caption(layer,Vector2(24 if i==0 or room else 1016,87),Vector2(240,36),"",WHITE,16)
		if i==1 and not room: label.position.y = 110
		label.visible = meter.visible
		tackle_labels.append(label)
		if meter.visible:
			var hotkeys := "Shift correr   ·   Espaço pular   ·   Ctrl chute alto" if i==0 or room else "Num 0 correr   ·   Num 1 pular   ·   Ctrl chute alto"
			caption(layer,meter.position-Vector2(0,32),Vector2(388,30),hotkeys,WHITE,15)
	kickoff()

func show_energy(i: int):
	meters[i].value = energy[i]
	var fill := meters[i].get_theme_stylebox("fill") as StyleBoxFlat
	fill.bg_color = Color("ff885a") if tired[i] else Color("baff59")

func sprint(i: int, wanted: bool, dt: float):
	var active: bool = wanted and not tired[i] and energy[i]>0
	pace[i] = FAST if active else NORMAL
	if active:
		energy[i] = maxf(0,energy[i]-dt/SPRINT_SECONDS)
		rest[i] = 1.2
		if energy[i]<=0.0001:
			tired[i] = true
			energy[i] = 0.0
	elif rest[i]>0:
		rest[i] -= dt
	else:
		energy[i] = minf(1,energy[i]+dt/5.0)
		if energy[i]>=0.3: tired[i] = false
	show_energy(i)

func kickoff():
	return_button.hide()
	return_button.position.y = 414
	stats_label.hide()
	banner.position.y = 312
	last_team_touch = [-1,-1]
	shot_danger_team = -1
	shot_danger_time = 0.0
	if room: room.ended = false
	pair_locks.clear()
	cancel_input()
	velocity = Vector3.ZERO
	ball.position = Vector3(0,R,0)
	for i in count:
		facing[i] = Vector3.RIGHT if teams[i]==0 else Vector3.LEFT
		requested[i] = false
		jump_timer[i] = 0.0
		tackle[i] = 0.0
		recharge[i] = 0.0
		pace[i] = NORMAL
		energy[i] = 1.0
		tired[i] = false
		rest[i] = 0.0
		tackle_status(i)
		show_energy(i)
		var side_count := teams.slice(0,count).count(teams[i])
		var slot_index := 0
		for j in i:
			if teams[j]==teams[i]: slot_index += 1
		var lateral := 0.0 if side_count<=1 else (slot_index-(side_count-1)*0.5)*5.5
		players[i].position = -facing[i]*9+Vector3.BACK*lateral
		players[i].look_at(Vector3.ZERO)
		cooldown[i] = 0.0
		running[i] = 0.0
		stride[i] = 0.0
		down[i] = 0.0
		slide[i] = Vector3.ZERO
		players[i].get_node("Body").transform = Transform3D.IDENTITY
		animate(i,0,0)
	view_direction = facing[seat]
	follow(0,true)
	board.text = "%d   ×   %d" % score
	banner.hide()
	pause_time = 0
	paused = false
	finished = false
	mouse_mode()

func aim_direction(pixel: Vector2) -> Vector3:
	# Projetar na altura do centro da bola mantém a linha alinhada com o chute.
	var ray := cam.project_ray_normal(pixel)
	var start := cam.project_ray_origin(pixel)
	var offset := start+ray*((start.y-ball.position.y)/maxf(-ray.y,0.001))-ball.position
	offset.y = 0
	return offset.normalized() if offset.length()>0.05 else facing[seat]

func update_reticle():
	if mouse_down and not finished and pause_time<=0 and not cam.is_position_behind(ball.position):
		reticle.update_aim(cam.unproject_position(ball.position),cursor,charge[seat])
		if players[seat].position.distance_to(ball.position)<1.8:
			players[seat].look_at(players[seat].position+aim_direction(cursor))
	else:
		reticle.hide()

func cancel_input():
	reticle.hide()
	mouse_down = false
	mouse_released = false
	for i in count:
		jump_requested[i] = false
		release_power(i,false,0)
		pending[i] = -1.0
		windup[i] = 0.0

func _notification(what):
	if not is_node_ready(): return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_input()
		requested[seat] = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN: mouse_mode()

func shot_input(i: int, dt: float) -> float:
	var pressed := mouse_down if i==0 else Input.is_physical_key_pressed(KEY_ENTER)
	if room and i>0: pressed = remote_pressed[i]
	if i==0 and mouse_released:
		# Mesmo um clique inteiro entre dois passos de física conta.
		if not held[i]: release_power(i,true,dt)
		pressed = false
		mouse_released = false
	var released := release_power(i,pressed,dt)
	if released>=0 and (not room or i==0) and cooldown[i]<=0 and pending[i]<0:
		pending[i] = released
		high[i] = mouse_high if i==0 else Input.is_key_pressed(KEY_CTRL)
		windup[i] = SWING
	if pending[i]>=0:
		windup[i] -= dt
		if windup[i]<=0:
			var power: float = pending[i]
			pending[i] = -1.0
			return power
	return -1.0

func animate(i: int, speed: float, dt: float):
	var body := players[i].get_node("Body") as Node3D
	var torso := body.get_node("Torso") as Node3D
	running[i] = move_toward(running[i],speed,dt*9)
	var run: float = running[i]
	stride[i] += dt*15.5*run*(pace[i]/NORMAL)
	var step := sin(float(stride[i]))*run
	var prep: float = charge[i] if held[i] else 0.0
	var blend := 0.0
	var kick := 0.0
	var bend := 0.0
	if pending[i]>=0:
		var t := clampf(1.0-windup[i]/SWING,0,1)
		prep = lerpf(0.24,1,pending[i])*(1-smoothstep(0.25,1,t))
		blend = 1
		kick = lerpf(-0.65,0.98,smoothstep(0.22,1,t))
		bend = -0.85*(1-smoothstep(0.35,1,t))
	elif cooldown[i]>0:
		var age: float = 0.36-cooldown[i]
		blend = 1-smoothstep(0.08,0.34,age)
		kick = 0.98+smoothstep(0,0.08,age)*(0.14+0.45*last_power[i])
		bend = -0.1
	elif prep>0:
		blend = smoothstep(0,0.32,prep)*(1-0.68*run)
		kick = -0.35-0.36*prep
		bend = -0.35-0.65*prep
	var swing := kick*blend
	body.position.y = 0.064*step*step*(1-blend)
	torso.rotation = Vector3(-0.16*run+0.12*prep-0.16*swing,0.16*step-0.28*swing,0.055*step+0.13*blend)
	for side in [-1,1]:
		var leg := body.get_node("LegL" if side<0 else "LegR") as Node3D
		var arm := torso.get_node("ArmL" if side<0 else "ArmR") as Node3D
		var phase: float = step*side
		var knee := -maxf(0,-cos(float(stride[i]))*side)*run*1.05
		leg.rotation.x = lerpf(phase*0.69-knee*0.44,kick if side>0 else -0.08,blend)
		leg.get_node("Knee").rotation.x = lerpf(knee,bend if side>0 else 0.0,blend)
		arm.rotation.x = lerpf(-phase*0.83+0.12*run,-side*kick*0.62,blend)
		arm.rotation.z = side*(0.09*run+0.48*blend+0.15*prep)

		var air := smoothstep(0, JUMP_HEIGHT, players[i].position.y)
		leg.rotation.x = lerpf(leg.rotation.x,0.75+0.35*side,air*(1-blend))
		var joint := leg.get_node("Knee") as Node3D
		joint.rotation.x = lerpf(joint.rotation.x,-1.15,air*(1-blend))
		arm.rotation.z += side*air*0.98

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F2:
		confined = not confined
		var prefs := ConfigFile.new()
		prefs.set_value("mouse","confined",confined)
		prefs.save("user://mouse.cfg")
		mouse_mode()
	if not paused and not finished and pause_time<=0:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode==KEY_SPACE: jump_requested[seat] = true
			if not room and count==2 and event.keycode==KEY_KP_1: jump_requested[1] = true
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
			requested[seat] = true
		if not room and count==2 and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_KP_PERIOD:
			requested[1] = true
	if event is InputEventMouseMotion and mouse_down:
		cursor = event.position
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if paused or finished or pause_time>0 or down[seat]>0 or tackle[seat]>0: return
		cursor = event.position
		if mouse_down and not event.pressed:
			shot_direction = aim_direction(cursor)
			reticle.hide()
			mouse_released = true
			mouse_high = event.ctrl_pressed
		mouse_down = event.pressed
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Q:
			player_cam = not player_cam
			cam_hint.text = "Q  •  Câmera: Jogador" if player_cam else "Q  •  Câmera: Bola"
		elif event.keycode == KEY_M:
			crowd.toggle_sound()
			sound_hint.text = "M  •  Ativar torcida" if crowd.muted else "M  •  Silenciar torcida"
		elif event.keycode == KEY_R and (not room or (room.host and finished)):
			score = [0,0]
			reset_stats()
			kickoff()
		elif event.keycode == KEY_ESCAPE and not room and not finished and pause_time <= 0:
			cancel_input()
			paused = not paused
			mouse_mode()
			banner.visible = paused
			banner.text = "PAUSA    •    ESC volta    /    R reinicia"

func collide_players(moves: Array[Vector3]):
	for left in count:
		for right in range(left+1,count):
			resolve_pair(moves,left,right)

func resolve_pair(moves: Array[Vector3], left: int, right: int):
	if bump==1 and teams[left]==teams[right]: return
	var gap := players[right].position-players[left].position
	if absf(gap.y)>0.65: return
	gap.y = 0
	var distance := gap.length()
	if distance>=1.18: return
	var normal := gap/distance if distance>0.001 else Vector3.RIGHT
	if bump!=2 or teams[left]!=teams[right]:
		var correction := normal*(1.18-distance)*0.5
		players[left].position -= correction
		players[right].position += correction
	var pair := Vector2i(left,right)
	if pair_locks.get(pair,0.0)>0 or down[left]>0 or down[right]>0: return
	var from_left: bool = sliding(left) and facing[left].dot(normal)>0.45 and (bump==0 or teams[left]!=teams[right])
	var from_right: bool = sliding(right) and facing[right].dot(-normal)>0.45 and (bump==0 or teams[left]!=teams[right])
	if from_left or from_right:
		if from_left: knock_down(right,normal,9)
		if from_right: knock_down(left,-normal,9)
		pair_locks[pair] = FALL_TIME+0.55
		return
	if bump==2: return
	# Só a velocidade de aproximação conta, não a corrida paralela.
	var a: float = moves[left].dot(normal)*pace[left]*running[left]
	var b: float = -moves[right].dot(normal)*pace[right]*running[right]
	var hit := a+b
	if hit<5.8: return
	if hit>=10.5:
		knock_down(left,-normal,hit)
		knock_down(right,normal,hit)
	elif a>b:
		knock_down(right,normal,hit)
	else:
		knock_down(left,-normal,hit)
	pair_locks[pair] = FALL_TIME+0.55

func knock_down(i: int, away: Vector3, hit: float):
	jump_timer[i] = 0.0
	players[i].position.y = 0
	tackle[i] = 0.0
	down[i] = FALL_TIME
	slide[i] = away*clampf(hit*0.52,3,7)
	facing[i] = -away
	players[i].look_at(players[i].position-away)
	running[i] = 0.0
	cooldown[i] = 0.0
	pending[i] = -1.0
	windup[i] = 0.0
	release_power(i,false,0)
	if i==seat:
		mouse_down = false
		mouse_released = false
		reticle.hide()

func fall_pose(i: int):
	var t: float = FALL_TIME-down[i]
	var tilt := smoothstep(0,0.29,t)*(1-smoothstep(0.65,FALL_TIME,t))
	var lift := sin(PI*clampf(t/0.29,0,1))
	var sit := smoothstep(0.54,0.8,t)*(1-smoothstep(0.81,FALL_TIME,t))
	var body := players[i].get_node("Body") as Node3D
	body.rotation.x = tilt*PI*0.5
	body.position.y = 0.41*tilt+0.21*lift
	body.position.z = -0.56*tilt
	body.get_node("Torso").rotation = Vector3(-0.72*sit,0,0)
	for side in [-1,1]:
		var leg := body.get_node("LegL" if side<0 else "LegR")
		var arm := body.get_node("Torso/ArmL" if side<0 else "Torso/ArmR")
		leg.rotation.x = (0.31+0.12*side)*tilt+0.4*lift+0.43*sit
		leg.get_node("Knee").rotation.x = -0.55*tilt-0.7*sit
		arm.rotation = Vector3(0.85*lift+0.34*tilt,0,side*(0.93*tilt+0.42*lift))

func _physics_process(dt: float):
	if room:
		network_tick(dt)
		if not room.host: return
	if finished or paused: return
	if pause_time > 0:
		pause_time -= dt
		if pause_time <= 0: kickoff()
		return
	if shot_danger_time > 0: shot_danger_time = maxf(0.0,shot_danger_time-dt)
	for pair in pair_locks: pair_locks[pair] = maxf(0,pair_locks[pair]-dt)
	var moves: Array[Vector3] = []
	for i in count:
		update_jump(i,dt)
		recharge[i] = maxf(0,recharge[i]-dt)
		tackle_status(i)
		if down[i]>0:
			requested[i] = false
			sprint(i,false,dt)
			down[i] = maxf(0,down[i]-dt)
			players[i].position += slide[i]*dt
			slide[i] *= exp(-5.5*dt)
			moves.append(Vector3.ZERO)
			if down[i]<=0: players[i].get_node("Body").transform = Transform3D.IDENTITY
			continue
		var move := Vector3.ZERO
		if room and i>0:
			if Time.get_ticks_msec()-last_input[i]<450: move = remote_moves[i]
			else: remote_pressed[i] = false
		else: move = movement(KEYS[i])
		if requested[i]:
			begin_tackle(i,move)
			requested[i] = false
		if tackle[i]>0:
			tackle[i] = maxf(0,tackle[i]-dt)
			var speed := 16.0*(1-smoothstep(0.0,0.49,TACKLE_TIME-tackle[i]))
			players[i].position += facing[i]*speed*dt
			sprint(i,false,dt)
			moves.append(Vector3.ZERO)
			if tackle[i]<=0: players[i].get_node("Body").transform = Transform3D.IDENTITY
			continue
		var fast := Input.is_physical_key_pressed(KEY_SHIFT if i==0 else KEY_KP_0)
		if room and i>0: fast = sprint_input[i]
		sprint(i,fast and move!=Vector3.ZERO,dt)
		moves.append(move)
		var p := players[i]
		if move != Vector3.ZERO:
			facing[i] = move
			p.look_at(p.position+move)
			p.position += move*dt*pace[i]
		cooldown[i] = maxf(0,cooldown[i]-dt)
	collide_players(moves)
	for i in count:
		var p := players[i]
		p.position.x = clampf(p.position.x,0.5-HALF_LENGTH,HALF_LENGTH-0.5)
		p.position.z = clampf(p.position.z,0.5-HALF_WIDTH,HALF_WIDTH-0.5)
		if down[i]>0:
			fall_pose(i)
			continue
		if tackle[i]>0:
			tackle_pose(i)
			tackle_ball(i)
			continue
		var power := shot_input(i,dt)
		var direction: Vector3 = shot_direction if i==0 else facing[i]
		if room and i>0: direction = remote_aim[i]
		touch(i,moves[i],power,high[i],direction)
		animate(i,moves[i].length(),dt)
	advance_ball(dt)
	follow(dt)
	update_reticle()

func touch(i: int, move: Vector3, power: float, lob: bool, direction := Vector3.ZERO):
	var delta_pos := ball.position-players[i].position
	if delta_pos.y > 1.65 or delta_pos.y < -R: return
	delta_pos.y = 0
	var distance := delta_pos.length()
	var normal: Vector3 = delta_pos.normalized() if distance>0.001 else facing[i]
	if power>=0 and cooldown[i]<=0 and distance<1.58:
		var speed := lerpf(7,20 if lob else 30,power)
		var lift := lerpf(5,12,power) if lob else lerpf(0.7,3,power)
		if direction!=Vector3.ZERO:
			facing[i] = direction
			players[i].look_at(players[i].position+direction)
		record_touch(i)
		var attack_dir := 1.0 if teams[i]==0 else -1.0
		if facing[i].x*attack_dir>0.15:
			shots[i] += 1
			shot_danger_team = teams[i]
			shot_danger_time = 2.2
		velocity = facing[i]*speed+Vector3.UP*lift
		impacts.shoot(power)
		last_power[i] = power
		cooldown[i] = 0.36
	elif players[i].position.y<=0 and (held[i] or pending[i]>=0) and distance<1.35 and ball.position.y<0.85 and cooldown[i]<=0 and velocity.length()<13:
		# Amortecer o toque enquanto o jogador escolhe a força.
		record_touch(i)
		var target: Vector3 = players[i].position+facing[i]*1.04+facing[i].cross(Vector3.UP)*0.17+Vector3.UP*R
		velocity = move*pace[i]+(target-ball.position)*10
	elif distance < 0.96 and cooldown[i]<=0.08:
		record_touch(i)
		ball.position += normal*(0.96-distance)
		var impact: float = (move*pace[i]-velocity).dot(normal)
		if impact>0:
			velocity += normal*impact*1.22
			if move.dot(normal)>0.55 and impact<12:
				velocity = move*(pace[i]+0.65)+Vector3.UP*velocity.y

func advance_ball(dt: float):
	velocity.y -= 26*dt
	ball.position += velocity*dt
	var b := ball.position
	if b.y <= R:
		b.y = R
		velocity.y = -velocity.y*0.46 if velocity.y < -1.5 else 0.0
		velocity = velocity.move_toward(Vector3.ZERO,6.2*dt)
	var roll_axis := Vector3(velocity.z,0,-velocity.x)
	if roll_axis.length()>0.01:
		ball.global_rotate(roll_axis.normalized(),roll_axis.length()*dt/R)
	if absf(b.z)>HALF_WIDTH-R:
		b.z = signf(b.z)*(HALF_WIDTH-R)
		velocity.z = -signf(b.z)*absf(velocity.z)*0.78
	if absf(b.x)>HALF_LENGTH-R:
		var clearance := R+FRAME_RADIUS
		var side := absf(b.z)-GOAL_HALF_WIDTH
		var top := b.y-BAR_HEIGHT
		if side < -clearance and top < -clearance:
			if absf(b.x)>=HALF_LENGTH+R:
				goal(0 if b.x>0 else 1)
		else:
			# Só o contato com a estrutura produz som metálico.
			var post := absf(side)<=clearance and top<=clearance
			var bar := absf(top)<=clearance and side<=clearance
			if (post or bar) and velocity.x*signf(b.x)>0:
				frame_id = (frame_id+1)%1000
				frame_speed = absf(velocity.x)
				frame_bar = bar
				impacts.hit_frame(frame_speed,bar)
			b.x = signf(b.x)*(HALF_LENGTH-R)
			velocity.x = -signf(b.x)*absf(velocity.x)*0.78
	ball.position = b

func goal(i: int):
	crowd.celebrate()
	if last_team_touch[i]>=0: goals_scored[last_team_touch[i]] += 1
	score[i] += 1
	board.text = "%d   ×   %d" % score
	finished = limit>0 and score[i]>=limit
	pause_time = 1.35
	banner.show()
	var team: String = team_names[i]
	return_button.visible = finished
	mouse_mode()
	if room: room.ended = finished
	banner.text = team+" VENCEU!   •   R reinicia" if finished else "GOL DO "+team+"!"
	if finished: show_stats()
	else: stats_label.hide()

func movement(keys: Array) -> Vector3:
	var move := Vector3(
		int(Input.is_physical_key_pressed(keys[1]))-int(Input.is_physical_key_pressed(keys[0])),0,
		int(Input.is_physical_key_pressed(keys[3]))-int(Input.is_physical_key_pressed(keys[2]))).normalized()
	return view_direction.cross(Vector3.UP)*move.x-view_direction*move.z

func network_tick(dt: float):
	net_time += dt
	if room.host:
		if net_time<1.0/30: return
		net_time = 0
		var b := ball.position
		var data := PackedFloat32Array([b.x,b.y,b.z,score[0],score[1],pause_time,int(finished),frame_id,frame_speed,int(frame_bar)])
		for i in count:
			var p := players[i]
			data.append_array(PackedFloat32Array([p.position.x,p.position.z,p.rotation.y,running[i],down[i],cooldown[i],last_power[i],charge[i],windup[i],pending[i],energy[i],pace[i],int(tired[i]),tackle[i],recharge[i],p.position.y,shots[i],saves[i],goals_scored[i]]))
		room.send_values(data)
		return
	var move := movement(KEYS[0])
	var power := -1.0
	if down[seat]>0 or tackle[seat]>0 or finished or pause_time>0:
		move = Vector3.ZERO
		if mouse_down or mouse_released: cancel_input()
	else:
		if mouse_released and not held[seat]: release_power(seat,true,dt)
		power = release_power(seat,mouse_down and not mouse_released,dt)
	mouse_released = false
	if net_time>=1.0/30 or power>=0 or requested[seat] or jump_requested[seat]:
		net_time = 0
		room.send_values(PackedFloat32Array([move.x,move.z,int(mouse_down),power,shot_direction.x,shot_direction.z,int(mouse_high),int(Input.is_physical_key_pressed(KEY_SHIFT)),int(requested[seat]),int(jump_requested[seat])]))
		jump_requested[seat] = false
		requested[seat] = false
	if not snapshot.is_empty():
		var alpha := 1-exp(-32*dt)
		var next := Vector3(snapshot[0],snapshot[1],snapshot[2])
		var shift := next-ball.position
		if shift.length()>3: ball.position = next
		else:
			ball.position += shift*alpha
			var axis := Vector3(shift.z,0,-shift.x)
			if axis.length()>0.001: ball.global_rotate(axis.normalized(),axis.length()*alpha/R)
		for i in count:
			var idx := 10+i*PLAYER_FIELDS
			var p := players[i]
			var target := Vector3(snapshot[idx],clampf(snapshot[idx+15],0,JUMP_HEIGHT),snapshot[idx+1])
			p.position = target if p.position.distance_to(target)>3 else p.position.lerp(target,alpha)
			p.rotation.y = lerp_angle(p.rotation.y,snapshot[idx+2],alpha)
			if down[i]>0: fall_pose(i)
			elif tackle[i]>0: tackle_pose(i)
			else:
				p.get_node("Body").transform = Transform3D.IDENTITY
				animate(i,snapshot[idx+3],dt)
	follow(dt)
	update_reticle()

func receive_packet(slot: int, data: PackedFloat32Array):
	if room.host:
		if slot<1 or slot>=count or data.size()!=10 or down[slot]>0 or finished or pause_time>0: return
		remote_moves[slot] = Vector3(data[0],0,data[1]).limit_length()
		remote_pressed[slot] = data[2]>0
		sprint_input[slot] = data[7]>0
		if data[9]>0: jump_requested[slot] = true
		if data[8]>0: requested[slot] = true
		if tackle[slot]>0: return
		last_input[slot] = Time.get_ticks_msec()
		if data[3]>=0 and cooldown[slot]<=0 and pending[slot]<0:
			remote_aim[slot] = Vector3(data[4],0,data[5]).normalized()
			pending[slot] = clampf(data[3],0,1)
			high[slot] = data[6]>0
			windup[slot] = SWING
		return
	if data.size()!=10+count*PLAYER_FIELDS: return
	var new_score := [int(data[3]),int(data[4])]
	if new_score[0]+new_score[1]>score[0]+score[1]: crowd.celebrate()
	score = new_score
	board.text = "%d   ×   %d" % score
	pause_time = data[5]
	if finished!=(data[6]>0):
		finished = data[6]>0
		mouse_mode()
	if frame_id!=int(data[7]):
		frame_id = int(data[7])
		impacts.hit_frame(data[8],data[9]>0)
	banner.visible = finished or pause_time>0
	room.ended = finished
	return_button.visible = finished
	if finished: banner.text = team_names[0 if score[0]>score[1] else 1]+" VENCEU!"
	elif pause_time>0: banner.text = "GOL!"
	for i in count:
		var idx := 10+i*PLAYER_FIELDS
		down[i] = clampf(data[idx+4],0,FALL_TIME)
		if data[idx+5]>cooldown[i]+0.05: impacts.shoot(clampf(data[idx+6],0,1))
		cooldown[i] = data[idx+5]
		last_power[i] = data[idx+6]
		if i!=seat:
			charge[i] = data[idx+7]
			held[i] = charge[i]>0
		windup[i] = data[idx+8]
		pending[i] = data[idx+9]
		energy[i] = clampf(data[idx+10],0,1)
		pace[i] = clampf(data[idx+11],NORMAL,FAST)
		tired[i] = data[idx+12]>0
		tackle[i] = clampf(data[idx+13],0,TACKLE_TIME)
		recharge[i] = clampf(data[idx+14],0,RELOAD)
		shots[i] = int(data[idx+16])
		saves[i] = int(data[idx+17])
		goals_scored[i] = int(data[idx+18])
		tackle_status(i)
		show_energy(i)
	if finished: show_stats()
	else: stats_label.hide()
	snapshot = data
