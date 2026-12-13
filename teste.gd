extends SceneTree

func _initialize():
	run.call_deferred()

func click_shot(game, ticks: int, lob := false, aim := Vector3.RIGHT) -> Vector3:
	game.kickoff()
	game.players[0].position = Vector3.LEFT
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(640,300)
	click.pressed = true
	click.ctrl_pressed = lob
	game._input(click)
	for tick in ticks: game._physics_process(1.0/120)
	assert(game.cooldown[0]==0)
	if ticks>=100:
		assert(game.gauges[0].value==1)
		assert(game.players[0].get_node("Body/LegR").rotation.x<0)
	var motion := InputEventMouseMotion.new()
	motion.position = game.cam.unproject_position(game.ball.position+aim*6)
	game._input(motion)
	game.update_reticle()
	assert(game.reticle.visible and game.reticle.target==motion.position)
	click.position = motion.position
	click.pressed = false
	game._input(click)
	assert(not game.reticle.visible)
	motion.position = Vector2.ZERO
	game._input(motion)
	for tick in 12:
		game._physics_process(1.0/120)
		if game.cooldown[0]>0: break
	assert(game.cooldown[0]>0)
	assert(game.players[0].get_node("Body/LegR").rotation.x>0.9)
	assert(game.gauges[0].value==0)
	return game.velocity

func test_aim_camera(game):
	for z in [-16,0,16]:
		game.kickoff()
		game.players[0].position = Vector3(-1,0,z)
		game.ball.position = Vector3(0,game.R,z)
		game.mouse_down = true
		var last_x := INF
		for pixel in [Vector2(270,220),Vector2(640,220),Vector2(1010,220)]:
			game.cursor = pixel
			for tick in 150: game.follow(1.0/120)
			var goal := Vector3(game.HALF_LENGTH,2.4,0)
			var point: Vector2 = game.cam.unproject_position(goal)
			assert(point.x<last_x)
			last_x = point.x
			for side in [-3,3]:
				var post: Vector2 = game.cam.unproject_position(goal+Vector3.BACK*side)
				assert(Rect2(0,76,1280,620).has_point(post))
			for tick in 60: game.follow(1.0/120)
			assert(point.distance_to(game.cam.unproject_position(goal))<0.1)
		game.cursor.y = 560
		for tick in 120: game.follow(1.0/120)
		assert(game.cam.unproject_position(Vector3(game.HALF_LENGTH,2.4,0)).y<200)
	game.kickoff()

func test_collisions(game):
	var moves: Array[Vector3] = [Vector3.RIGHT,Vector3.RIGHT]
	for scenario in 5:
		game.kickoff()
		game.players[0].position = Vector3(-0.55,0,3)
		game.players[1].position = Vector3(0.55,0,3)
		game.running = [1.0,1.0]
		game.mouse_down = true
		game.release_power(0,true,0.4)
		match scenario:
			0: moves.assign([Vector3.RIGHT,Vector3.RIGHT])
			1: moves.assign([Vector3(0.4,0,0.916),Vector3.ZERO])
			2: moves.assign([Vector3.RIGHT,Vector3.BACK])
			3: moves.assign([Vector3.ZERO,Vector3.LEFT])
			4: moves.assign([Vector3.RIGHT,Vector3.LEFT])
		game.collide_players(moves)
		assert((game.down[0]>0)==(scenario in [3,4]))
		assert((game.down[1]>0)==(scenario in [2,4]))
		assert(game.mouse_down==(scenario<3))
		if scenario==4:
			assert(game.charge[0]==0)
			for tick in 55: game._physics_process(1.0/120)
			assert(game.players[0].get_node("Body").rotation.x>1.5)
			assert(game.players[1].position.x>1)
			for tick in 90: game._physics_process(1.0/120)
			assert(game.down==[0.0,0.0] and game.pair_locks[Vector2i(0,1)]>0)
			assert(game.players[0].get_node("Body").transform==Transform3D.IDENTITY)
	game.kickoff()

func test_tackle(game):
	game.kickoff()
	game.players[0].position = Vector3(-2.6,0,0)
	game.players[1].position = Vector3(1,0,0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	game._input(click)
	for tick in 28: game._physics_process(1.0/120)
	assert(game.connected[0] and game.down[1]>0 and game.ball.position.x<0)
	assert(game.energy[0]==0.8 and game.recharge[0]>4)
	for tick in 55: game._physics_process(1.0/120)
	assert(game.tackle[0]==0 and game.players[0].position.x<2.2)
	game._input(click)
	game._physics_process(1.0/120)
	assert(game.tackle[0]==0)
	for tick in 500: game._physics_process(1.0/120)
	assert(game.recharge[0]==0)
	game.energy[0]=0.15
	game.begin_tackle(0,Vector3.LEFT)
	assert(game.tackle[0]==0)
	game.energy[0]=1
	game.begin_tackle(0,Vector3.LEFT)
	assert(game.tackle[0]>0 and game.facing[0]==Vector3.LEFT)
	game.kickoff()
	game.players[0].position = Vector3(-2.6,0,0)
	game._input(click)
	for tick in 16: game._physics_process(1.0/120)
	assert(game.connected[0] and game.velocity.x>15)
	game.impacts.kick.stop()
	game.kickoff()

func test_jump(game):
	game.kickoff()
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_SPACE
	game._input(key)
	for tick in 38: game._physics_process(1.0/120)
	assert(game.players[0].position.y>1 and game.energy[0]==1)
	game._input(key)
	game.begin_tackle(0,Vector3.RIGHT)
	assert(game.tackle[0]==0)
	game.players[1].position = Vector3(-8,0,0)
	game.begin_tackle(1,Vector3.LEFT)
	for tick in 15: game._physics_process(1.0/120)
	assert(game.down[0]==0 and game.players[1].position.x<game.players[0].position.x)
	game.ball.position = game.players[0].position+Vector3.RIGHT
	game.ball.position.y = game.R
	game.velocity = Vector3.ZERO
	game.touch(0,Vector3.ZERO,1,false)
	assert(game.velocity==Vector3.ZERO)
	game.ball.position.y = 2.1
	game.touch(0,Vector3.ZERO,1,false)
	assert(game.velocity.x>0)
	for tick in 27: game._physics_process(1.0/120)
	assert(game.players[0].position.y==0)
	game.kickoff()
	key.keycode = KEY_KP_1
	game._input(key)
	game._physics_process(1.0/120)
	assert(game.players[1].position.y>0 and game.players[0].position.y==0)
	game.kickoff()

func run():
	var game = load("res://campo.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	assert(game.find_children("*","Camera3D",true,false).size()==1)
	assert(root.get_camera_3d()==game.cam)
	assert(game.find_children("*","SubViewport",true,false).is_empty())
	for tick in 360: game.sprint(0,true,1.0/120)
	assert(is_equal_approx(game.energy[0],0.5))
	for tick in 360: game.sprint(0,true,1.0/120)
	assert(game.energy[0]==0 and game.tired[0])
	game.sprint(0,true,0.2)
	assert(game.pace[0]==game.NORMAL and game.energy[0]==0)
	for tick in 780: game.sprint(0,false,1.0/120)
	assert(game.energy[0]==1 and not game.tired[0])
	game.sprint(0,true,0.1)
	assert(game.pace[0]>game.NORMAL)
	test_jump(game)
	test_tackle(game)
	test_collisions(game)
	test_aim_camera(game)
	game.touch(0,Vector3.ZERO,1.0,false)
	assert(not game.impacts.kick.playing)
	var tap := click_shot(game,0)
	assert(game.impacts.kick.playing)
	var soft_db = game.impacts.kick.volume_db
	var medium := click_shot(game,45)
	var full := click_shot(game,110)
	assert(game.impacts.kick.volume_db>soft_db)
	assert(tap.x>6 and tap.x<medium.x and medium.x<full.x and full.x>29)
	assert(click_shot(game,110,true).y>10)
	for side in [-1,1]:
		var aim := Vector3(1,0,side).normalized()
		var shot := click_shot(game,55,false,aim)
		shot.y = 0
		assert(shot.normalized().dot(aim)>0.999)
		assert(game.players[0].position.distance_to(game.ball.position)<1.6)
	game.kickoff()
	for i in 2:
		game.animate(i,1,0.12)
		var body = game.players[i].get_node("Body")
		assert(body.get_node("LegL").rotation.x*body.get_node("Torso/ArmL").rotation.x<0)
		assert(body.get_node("LegR/Knee").rotation.x<0)
	game.kickoff()
	assert(game.release_power(0,true,0.1)<0)
	var weak = game.release_power(0,false,0)
	assert(weak>0 and weak<0.2)
	game.players[0].position = Vector3.LEFT
	game.follow(0,true)
	var cam = game.cam
	var feet = cam.unproject_position(game.players[0].position)
	var head = cam.unproject_position(game.players[0].position+Vector3.UP*2)
	var foot_ball = cam.unproject_position(game.ball.position)
	assert(foot_ball.y<head.y and head.y<feet.y)
	game.touch(0,Vector3.ZERO,weak,false)
	assert(game.velocity.length()<12)
	assert(game.release_power(1,true,2)<0)
	assert(game.release_power(1,false,0)==1)
	assert(game.release_power(1,false,0)<0)
	for i in 2:
		game.kickoff()
		game.players[i].position = -game.facing[i]
		game.touch(i,Vector3.ZERO,1.0,false)
		for tick in 180:
			game.advance_ball(1.0/120)
			if game.pause_time>0: break
		assert(game.score[i]==1)
	game.kickoff()
	game.players[0].position = Vector3(game.HALF_LENGTH-4,0,0)
	game.ball.position = Vector3(game.HALF_LENGTH-3,0.36,0)
	game.touch(0,Vector3.ZERO,1.0,true)
	for tick in 30: game.advance_ball(1.0/120)
	assert(game.velocity.x<0 and game.ball.position.y>2 and game.score==[1,1])
	game.kickoff()
	game.ball.position = Vector3(26,0.36,15)
	game.velocity = Vector3.BACK*20
	game.advance_ball(1.0/120)
	assert(game.ball.position.z>15 and game.ball.position.x==26)
	game.ball.position.z = game.HALF_WIDTH-0.4
	game.advance_ball(1.0/120)
	assert(game.velocity.z<0)
	game.impacts.frame.stop()
	game.ball.position = Vector3(game.HALF_LENGTH-0.4,0.36,7)
	game.velocity = Vector3.RIGHT*20
	game.advance_ball(1.0/120)
	assert(game.velocity.x<0 and not game.impacts.frame.playing)
	game.ball.position = Vector3(game.HALF_LENGTH-0.4,0.36,2.9)
	game.velocity = Vector3.RIGHT*20
	game.advance_ball(1.0/120)
	assert(game.velocity.x<0 and game.impacts.frame.playing)
	var post_pitch = game.impacts.frame.pitch_scale
	game.impacts.frame.stop()
	game.ball.position = Vector3(-game.HALF_LENGTH+0.4,2.4,0)
	game.velocity = Vector3.LEFT*20
	game.advance_ball(1.0/120)
	assert(game.velocity.x>0 and game.impacts.frame.playing)
	assert(game.impacts.frame.pitch_scale<post_pitch)
	for i in 4: game.goal(0)
	assert(game.finished and game.stats_label.visible and "CHUTES PRO GOL" in game.stats_label.text)
	assert(game.crowd.background.playing and game.crowd.roar.playing)
	assert(game.crowd.excitement==1)
	game.crowd.toggle_sound()
	assert(game.crowd.background.stream_paused and not game.crowd.roar.playing)
	game.crowd.toggle_sound()
	assert(not game.crowd.background.stream_paused)
	var key := InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	game._input(key)
	assert(not game.finished and game.score==[0,0])
	var cam_key := InputEventKey.new()
	cam_key.keycode = KEY_Q
	cam_key.pressed = true
	assert(not game.player_cam)
	game._input(cam_key)
	assert(game.player_cam)
	game.view_direction = Vector3.RIGHT
	game.facing[0] = Vector3.BACK
	game.players[0].position = Vector3(4,0,3)
	game.follow(0.2,true)
	assert(game.view_direction.is_equal_approx(Vector3.RIGHT))
	assert(game.cam.position.x < game.players[0].position.x)
	game._input(cam_key)
	assert(not game.player_cam)
	game.bump = 1
	game.teams = [0,0]
	game.players[0].position = Vector3.ZERO
	game.players[1].position = Vector3(0.4,0,0)
	var no_bump_moves: Array[Vector3] = [Vector3.RIGHT,Vector3.LEFT]
	game.collide_players(no_bump_moves)
	assert(is_equal_approx(game.players[0].position.x,0.0) and is_equal_approx(game.players[1].position.x,0.4))
	game.teams = [0,1]
	game.bump = 2
	game.running = [1.0,1.0]
	game.collide_players(no_bump_moves)
	assert(game.down==[0.0,0.0] and game.players[0].position.x<0.0)
	game.bump = 0
	game.crowd.background.stop()
	game.queue_free()
	await create_timer(0.25).timeout
	print("OK: pulo, carrinho, colisoes, chute, poste, travessao, torcida, som, mouse, corrida, contato, camera unica, carga, gols, chute alto, trave, vitoria e reinicio")
	quit()
