extends SceneTree

const Room = preload("res://sala.gd")
var games := []
var rejected := false

func _initialize():
	run.call_deferred()

func spawn(total,seat,limit,room):
	var game = preload("res://campo.tscn").instantiate()
	game.room = room
	game.count = total
	game.seat = seat
	game.limit = limit
	root.add_child(game)
	games.append(game)

func make_room() -> Room:
	var room := Room.new()
	root.add_child(room)
	room.started.connect(spawn.bind(room))
	return room

func run():
	var server := make_room()
	server.visual = 11
	server.open_room(1,false)
	assert(server.port>0)
	var clients := []
	for i in 7:
		var guest := make_room()
		guest.visual = (i+4)%server.visual_count
		guest.join_room(server.invite)
		clients.append(guest)
	for tick in 180:
		await process_frame
		if server.total==8: break
	assert(server.total==8)
	var extra := make_room()
	extra.failed.connect(func(_message): rejected = true)
	extra.join_room(server.invite)
	for tick in 100:
		await process_frame
		if rejected or extra.retry_at>0: break
	assert((rejected or extra.retry_at>0) and server.total==8)
	extra.queue_free()
	server.rename_teams("Tubarões","Leões")
	server.set_bump(false)
	await create_timer(0.1).timeout
	clients[0].profile("Duda",0,8)
	server.profile("Bia",1,11)
	await create_timer(0.15).timeout
	assert(server.balanced() and server.nicks.has("Duda") and not clients[0].bump)
	server.start_game()
	for tick in 180:
		await process_frame
		if games.size()==8: break
	assert(games.size()==8)
	var host = games[0]
	assert(host.count==8 and host.limit==1)
	for game in games:
		assert(game.players.size()==8)
		assert(game.room.nicks==server.nicks and game.room.teams==server.teams)
		assert(game.team_names==["Tubarões","Leões"])
		assert(game.room.visuals==server.visuals and server.visuals[0]==11)
		for k in 8: assert(game.players[k].get_meta("visual")==server.visuals[k])
		if game!=host:
			game.set_physics_process(false)
			game.room.send_values(PackedFloat32Array([1,0,0,-1,1,0,0,1,0,0]))
	await create_timer(0.18).timeout
	assert(host.energy[3]<1 and host.pace[3]==host.FAST)
	for i in range(1,8):
		assert(games[i].snapshot.size()==10+8*19)
		games[i].network_tick(0.05)
	games[2].jump_requested[games[2].seat] = true
	games[2].network_tick(0.01)
	games[1].requested[games[1].seat] = true
	games[1].network_tick(0.01)
	await create_timer(0.16).timeout
	var k = games[1].seat
	assert(host.tackle[k]>0 and host.recharge[k]>4)
	assert(games[2].tackle[k]>0 and games[2].recharge[k]>4)
	games[3].network_tick(0.05)
	assert(host.players[games[2].seat].position.y>0.3)
	assert(games[3].players[games[2].seat].position.y>0.1)
	host.goal(0)
	await create_timer(0.15).timeout
	for game in games: assert(game.finished and game.score[0]==1)
	clients[0].back_to_lobby()
	await create_timer(0.12).timeout
	assert(not server.playing and server.total==8 and server.nicks.has("Duda"))
	for client in clients: assert(not client.playing)
	clients[0].queue_free()
	await create_timer(0.3).timeout
	assert(server.total==7 and not server.playing)
	for game in games: game.queue_free()
	for child in root.get_children(): child.queue_free()
	await create_timer(0.3).timeout
	print("OK: 8 participantes, limite, controles, sincronização, gol de ouro, saída")
	quit()
