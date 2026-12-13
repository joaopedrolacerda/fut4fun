extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var menu = preload("res://menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	menu.panel.get_child(7).pressed.emit()
	for id in 12:
		menu.select_model(id)
		assert(menu.models[0].get_meta("visual")==id)
	menu.choose_visual(1)
	menu.select_model(5)
	menu.home()
	await process_frame
	menu.settings_page()
	await process_frame
	assert(menu.panel.get_child(0).text=="FUT4FUN" and menu.panel.get_child(1).text=="CONFIGURAÇÕES")
	menu.home()
	await process_frame
	menu.panel.get_child(2).pressed.emit()
	assert(menu.mode==1)
	menu.panel.get_child(5).pressed.emit()
	await process_frame
	assert(menu.game.players[0].get_meta("visual")==11 and menu.game.players[1].get_meta("visual")==5)
	assert(menu.game.count==2 and menu.game.limit==3)
	var key := InputEventKey.new()
	key.keycode = KEY_F1
	key.pressed = true
	menu._input(key)
	await process_frame
	menu.panel.get_child(6).pressed.emit()
	await process_frame
	assert(menu.game.count==1 and menu.game.limit==0)
	menu.game.goal(0)
	assert(not menu.game.finished)
	menu.home()
	await process_frame
	menu.host_page()
	menu.lan_page()
	assert(menu.Room.private_address("192.168.1.5"))
	assert(menu.Room.private_address("172.16.0.4"))
	assert(not menu.Room.private_address("172.32.0.1"))
	assert(not menu.Room.private_address("8.8.8.8"))
	menu.join_page()
	menu.connect_room(false,"não é um convite")
	await process_frame
	assert(menu.room==null)
	menu.queue_free()
	await create_timer(0.3).timeout
	print("OK: menu, modo rápido, treino, F1 e convite inválido")
	quit()