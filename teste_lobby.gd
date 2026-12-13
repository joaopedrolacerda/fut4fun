extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var menus := []
	for i in 4:
		var menu = preload("res://menu.tscn").instantiate()
		root.add_child(menu)
		menus.append(menu)
		menu.mode = 2
		menu.nickname = "Teste%d" % i
		menu.connect_room(i==0,"" if i==0 else menus[0].room.invite,false)
	var host = menus[0]
	var invite = host.room.invite
	await create_timer(0.35).timeout
	assert(host.room.total==4 and not host.launch.disabled)
	host.team_fields[0].text = "Falcões"
	host.team_fields[1].text = "Meteoros"
	host.save_names()
	var visitor = menus[1]
	var slot = visitor.room.my_slot
	visitor.nick_field.text = "Zeca"
	visitor.model_picker.select(7)
	visitor.room.profile(visitor.nick_field.text,visitor.side_picker.selected,visitor.model_picker.selected)
	await create_timer(0.2).timeout
	assert(host.room.nicks[slot]=="Zeca" and host.room.visuals[slot]==7)
	host.launch.pressed.emit()
	await create_timer(0.4).timeout
	assert(visitor.game.team_names[0]=="Falcões")
	host.game.goal(1)
	await create_timer(0.2).timeout
	assert(visitor.game.return_button.visible)
	visitor.game.return_button.pressed.emit()
	await create_timer(0.35).timeout
	for m in menus:
		assert(m.game==null and not m.room.playing)
		assert(m.room.total==4 and m.room.nicks[slot]=="Zeca")
	assert(host.room.invite==invite)
	host.launch.pressed.emit()
	await create_timer(0.4).timeout
	for m in menus:
		assert(m.game.score==[0,0] and not m.game.return_button.visible)
		m.queue_free()
	await create_timer(0.4).timeout
	print("OK: lobby com 4 menus, personalização, retorno pelo convidado e nova partida")
	quit()