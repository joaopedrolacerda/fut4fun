extends Node

const Room = preload("res://sala.gd")
const Pitch = preload("res://arena.gd")
const MODES := ["Clássico   ·   5 gols","Partida rápida   ·   3 gols","Gol de ouro   ·   1 gol"]
const BUMP_MODES := ["Todos","Só adversários","Sem queda"]
const LIMITS := [5,3,1]
const LIME := Color("bbff57")
const INK := Color("091932")
var room: Room
var game: Node3D
var preview: Pitch
var layer: CanvasLayer
var panel: VBoxContainer
var mode := 0
var skin := 0
var skin_button: Button
var volume := 1.0
var choices := [0,1]
var models: Array[Node3D] = []
var ball_preview: Node3D
var editing := -1
var rotate_time := 0.0
var status: Label
var slots: Label
var code: LineEdit
var launch: Button
var copy_button: Button
var updates := preload("res://atualizacoes.gd").new()
var update_badge: Button
var update_status: Label
var update_link: Button
var check_button: Button
var back_button: Button

func _ready():
	get_tree().auto_accept_quit = false
	add_child(updates)
	updates.changed.connect(refresh_updates)
	var audio_prefs := ConfigFile.new()
	if audio_prefs.load("user://audio.cfg")==OK:
		volume = clampf(float(audio_prefs.get_value("audio","volume",1.0)),0.0,1.0)
	apply_volume(volume)
	var prefs := ConfigFile.new()
	if prefs.load("user://elenco.cfg")==OK:
		skin = clampi(int(prefs.get_value("arena","skin",0)),0,Pitch.SKINS.size()-1)
		nickname = Room.clean(str(prefs.get_value("perfil","apelido","")),"")
		for i in 2:
			choices[i] = clampi(int(prefs.get_value("visual",str(i),i)),0,Pitch.ROSTER.size()-1)
	home(updates.confirm_start())
	updates.check()
	var timer := Timer.new()
	add_child(timer)
	timer.timeout.connect(updates.check)
	timer.start(3600)

func backdrop():
	if is_instance_valid(preview): return
	preview = Pitch.new()
	add_child(preview)
	preview.skin = room.skin if room else skin
	preview.build(false)
	get_viewport().msaa_3d = Viewport.MSAA_2X

	var cam := Camera3D.new()
	preview.add_child(cam)
	cam.position = Vector3(5,1.65,0)
	cam.look_at(Vector3(0,1.02,-0.91))
	cam.fov = 42
	cam.current = true
	ball_preview = preview.football()
	ball_preview.position = Vector3(1.15,0.36,-2.05)
	show_models()

func show_models():
	for p in models:
		if is_instance_valid(p): p.queue_free()
	models.clear()
	ball_preview.visible = editing<0
	for i in 2:
		var p := preview.athlete(i,choices[i])
		models.append(p)
		p.visible = editing<0 or editing==i
		p.position = Vector3(0.7-i*0.7,0,-1.25-i*1.65)
		p.look_at(Vector3(5,0,-2))
		p.get_node("Body/Torso/ArmL").rotation.z = -0.24
		p.get_node("Body/Torso/ArmR").rotation.z = 0.24
		if editing==i:
			p.position = Vector3(0.85,0,-1.96)
			p.look_at(Vector3(5,0,0))

func _process(dt):
	if closing:
		if bridges.is_empty():
			get_tree().quit()
			return
		var secs := ceili((bridges.back().expires-Time.get_ticks_msec())/1000.0)
		remaining.text = "O convite antigo continua ativo para os amigos. O jogo fecha em %d s." % secs
		return
	if editing>=0 and is_instance_valid(preview):
		rotate_time += dt
		models[editing].rotation.y = -2.01+0.51*sin(rotate_time*1.6)

func choose_visual(slot: int):
	editing = slot
	rotate_time = 0
	page("VESTIÁRIO   /   Escolha seu visual")
	show_models()
	var tabs := HBoxContainer.new()
	panel.add_child(tabs)
	for i in 2:
		var tab := button("Meu jogador" if i==0 else "P2 local",choose_visual.bind(i),slot==i)
		tab.reparent(tabs)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	panel.add_child(grid)
	for id in Pitch.ROSTER.size():
		var item := button(Pitch.ROSTER[id][0],select_model.bind(id),choices[slot]==id)
		item.reparent(grid)
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title("O primeiro visual vale para treino, jogo local e online. P2 usa o mesmo teclado.",16,Color("b6d2ff"))
	button("Confirmar",save_choices,true)

func select_model(id: int):
	choices[editing] = id
	choose_visual(editing)

func save_choices():
	var prefs := ConfigFile.new()
	prefs.load("user://elenco.cfg")
	prefs.set_value("perfil","apelido",nickname)
	for i in 2: prefs.set_value("visual",str(i),choices[i])
	prefs.save("user://elenco.cfg")
	home()

func style(color: Color) -> StyleBoxFlat:
	var bg := StyleBoxFlat.new()
	bg.bg_color = color
	bg.set_corner_radius_all(14)
	return bg

func title(words: String, size := 20, color := Color.WHITE) -> Label:
	var label := Label.new()
	panel.add_child(label)
	label.text = words
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func page(heading: String):
	backdrop()
	if is_instance_valid(layer): layer.queue_free()
	layer = CanvasLayer.new()
	add_child(layer)
	var bg := Panel.new()
	bg.position = Vector2(46,44)
	bg.size = Vector2(478,712)
	bg.add_theme_stylebox_override("panel",style(Color("071630f7")))
	layer.add_child(bg)
	panel = VBoxContainer.new()
	panel.position = Vector2(82,78)
	panel.size = Vector2(406,640)
	panel.add_theme_constant_override("separation",13)
	layer.add_child(panel)
	title("FUT4FUN",56,LIME)
	title(heading,20,Color("b6d2ff"))

func button(text: String, callback: Callable, primary := false) -> Button:
	var b := Button.new()
	panel.add_child(b)
	b.text = text
	b.custom_minimum_size.y = 54
	b.add_theme_font_size_override("font_size",19)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var color := LIME if primary else Color("203b60")
		if state=="hover" or state=="focus": color = color.lightened(0.2)
		if state=="disabled": color = Color("243145")
		b.add_theme_stylebox_override(state,style(color))
		if primary: b.add_theme_color_override("font_"+state+"_color",INK)
	b.add_theme_color_override("font_color",INK if primary else Color.WHITE)
	if callback.is_valid(): b.pressed.connect(callback)
	return b

func field() -> LineEdit:
	var entry := LineEdit.new()
	panel.add_child(entry)
	entry.custom_minimum_size.y = 48
	entry.placeholder_text = "Cole o convite aqui"
	entry.max_length = 220
	return entry

func home(message := ""):
	if is_instance_valid(game):
		game.queue_free()
		game = null
	if is_instance_valid(room):
		leave_room()
		if is_instance_valid(preview):
			preview.queue_free()
			preview = null
	page("JOGAR   /   Escolha uma partida")
	if editing>=0:
		editing = -1
		show_models()
	var selector := button(MODES[mode]+"    ›",Callable())
	selector.pressed.connect(func():
		mode = (mode+1)%3
		selector.text = MODES[mode]+"    ›")
	button("Criar sala   ·   Internet ou rede local",host_page,true)
	button("Entrar com convite",join_page)
	button("1 × 1   ·   Mesmo teclado",func(): play(2,0,LIMITS[mode]))
	button("Treino livre   ·   Solo",func(): play(1,0,0))
	button("Vestiário   ·   "+Pitch.ROSTER[choices[0]][0],choose_visual.bind(0))
	button("Sair",request_exit)
	title(message if message!="" else "Clique no modo para mudar a regra.\nOnline para 2 a 8 jogadores.",16,Color("ffbb9d") if message!="" else Color("afc5df"))

	update_badge = button("",open_updates)
	update_badge.reparent(layer)
	update_badge.position = Vector2(866,30)
	update_badge.size = Vector2(380,54)
	var settings_button := button("Configurações",settings_page)
	settings_button.reparent(layer)
	settings_button.position = Vector2(866,696)
	settings_button.size = Vector2(380,54)
	refresh_updates()

func settings_page():
	page("CONFIGURAÇÕES")
	title("VOLUME DO SOM",15,LIME)
	var sound_label := title("Som   ·   %d%%" % roundi(volume*100),18)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = volume
	slider.custom_minimum_size.y = 32
	slider.value_changed.connect(func(v: float):
		volume = v
		apply_volume(v)
		sound_label.text = "Som   ·   %d%%" % roundi(v*100)
		var ap := ConfigFile.new()
		ap.set_value("audio","volume",v)
		ap.save("user://audio.cfg"))
	panel.add_child(slider)
	var lock := CheckButton.new()
	var prefs := ConfigFile.new()
	prefs.load("user://mouse.cfg")
	lock.button_pressed = prefs.get_value("mouse","confined",false)
	lock.text = "Prender mouse ao jogar   ·   F2"
	lock.custom_minimum_size.y = 48
	lock.add_theme_font_size_override("font_size",18)
	for state in ["normal","pressed","hover","hover_pressed","focus"]:
		lock.add_theme_stylebox_override(state,style(INK))
	lock.toggled.connect(func(active):
		prefs.set_value("mouse","confined",active)
		prefs.save("user://mouse.cfg"))
	panel.add_child(lock)
	title("CAMPO PADRÃO (LOCAL)",15,LIME)
	skin_button = button("Campo   ·   "+Pitch.SKINS[skin]+"    ›",cycle_skin)
	title("No modo online, o anfitrião escolhe o campo dentro do lobby para toda a sala.",15,Color("afc5df"))
	button("Voltar",home)

func apply_volume(v: float):
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(v,0.0001)))
	AudioServer.set_bus_mute(0,v<=0.001)

func cycle_skin():
	skin = (skin+1)%Pitch.SKINS.size()
	var prefs := ConfigFile.new()
	prefs.load("user://elenco.cfg")
	prefs.set_value("arena","skin",skin)
	prefs.save("user://elenco.cfg")
	if is_instance_valid(skin_button):
		skin_button.text = "Campo   ·   "+Pitch.SKINS[skin]+"    ›"
	preview.queue_free()
	preview = null
	backdrop()

func refresh_updates():
	var available := updates.release_url!=""
	if is_instance_valid(update_badge):
		update_badge.text = "Nova versão %s   ·   Atualizar" % updates.latest if available else "v%s   ·   Verificar atualizações" % updates.version
		for state in ["normal","hover","pressed","focus"]:
			var color := LIME if available else INK
			if state=="hover": color = color.lightened(0.15)
			update_badge.add_theme_stylebox_override(state,style(color))
			update_badge.add_theme_color_override("font_"+state+"_color",INK if available else Color.WHITE)
		update_badge.add_theme_color_override("font_color",INK if available else Color.WHITE)
	if is_instance_valid(update_status):
		update_status.text = updates.message
		update_link.visible = available and not updates.installing
		update_link.text = "Atualizar e reiniciar" if updates.can_install() else "Abrir versão no GitHub"
		back_button.disabled = updates.installing
		check_button.visible = not updates.installing
		check_button.disabled = updates.checking
		check_button.text = "Verificando…" if updates.checking else "Verificar agora"

func open_updates():
	updates_page()
	if updates.can_install(): updates.install()

func updates_page():
	page("ATUALIZAÇÕES   /   GitHub Releases")
	title("Versão instalada   •   "+updates.version,22)
	update_status = title("",18,Color("cbe2ff"))
	update_link = button("Abrir nova versão no GitHub",open_release,true)
	check_button = button("Verificar agora",updates.check)
	title("Consulta automática ao abrir o jogo e a cada hora. Apenas versões estáveis.",16,Color("afc5df"))
	title("github.com/"+updates.repo,16,Color("afc5df"))
	back_button = button("Voltar",home)
	refresh_updates()

func open_release():
	if updates.can_install():
		updates.install()
		return
	if updates.release_url!="" and OS.shell_open(updates.release_url)!=OK:
		update_status.text = "Abra github.com/"+updates.repo+"/releases no navegador."

func host_page():
	page("CRIAR SALA   /   "+MODES[mode])
	title("Você será o anfitrião. Ao abrir a sala, o Cloudflare cria um túnel temporário para o jogo.",19)
	title("Compartilhe o convite só com os amigos. Quem tiver a chave pode entrar até a partida começar. Ao sair, o convite fica ativo por 3 minutos para a troca de dono.",18,Color("b6d2ff"))
	button("Abrir sala com Cloudflare",func(): connect_room(true),true)
	button("Mesma rede   ·   Sem Cloudflare",lan_page)
	button("Voltar",home)

func lan_page():
	page("REDE LOCAL   /   "+MODES[mode])
	title("Escolha o IP da sua rede privada. Os amigos devem estar na mesma rede e usar Entrar com convite.",18)
	var addresses := OptionButton.new()
	addresses.custom_minimum_size.y = 52
	panel.add_child(addresses)
	for ip in IP.get_local_addresses():
		if Room.private_address(ip): addresses.add_item(ip)
	if addresses.item_count>0:
		button("Abrir sala local",func(): connect_room(true,"",false,addresses.text),true)
		title("O convite inclui seu IP local e uma chave. Compartilhe só com quem vai jogar.",16,Color("b6d2ff"))
	else:
		title("Nenhum IPv4 de rede privada disponível.",17)
	button("Voltar",host_page)

func join_page():
	page("ENTRAR NA SALA")
	title("Peça o convite completo ao anfitrião e cole abaixo.",18)
	var entry := field()
	button("Entrar",func(): connect_room(false,entry.text),true)
	button("Voltar",home)
	entry.grab_focus()

var successor: Room
var bridges: Array[Room] = []
var closing := false
var transfer_label: Label
var accept_button: Button
var pass_button: Button
var exit_button: Button
var remaining: Label

func bind_room():
	room.changed.connect(refresh)
	room.failed.connect(home)
	room.started.connect(play)
	room.interrupted.connect(interrupted)
	room.redirected.connect(move_room)

func leave_room():
	if is_instance_valid(successor):
		successor.queue_free()
		successor = null
	if not is_instance_valid(room): return
	var old := room
	room = null
	if old.host and old.invite!="" and not old.is_queued_for_deletion():
		old.changed.disconnect(refresh)
		old.failed.disconnect(home)
		old.started.disconnect(play)
		old.interrupted.disconnect(interrupted)
		old.redirected.disconnect(move_room)
		bridges.append(old)
		old.tree_exited.connect(func(): bridges.erase(old))
		old.retire()
	else:
		old.queue_free()

func request_exit():
	if updates.installing or closing: return
	home()
	if bridges.is_empty():
		get_tree().quit()
		return
	closing = true
	page("ENCERRANDO   /   Convite temporário")
	remaining = title("",19)
	button("Voltar ao menu",func():
		closing = false
		home())
	button("Encerrar túneis e sair agora",get_tree().quit)

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready(): request_exit()

func pass_turn():
	room.client.send_text(JSON.stringify(["pass"]))
	accept_button.hide()
	pass_button.hide()

func accept_turn():
	if room.nominee!=room.my_slot or is_instance_valid(successor): return
	var online := room.endpoint.begins_with("wss://")
	var bind_ip := "127.0.0.1"
	if not online and not room.endpoint.begins_with("ws://127."):
		var addresses := Array(IP.get_local_addresses()).filter(func(ip): return Room.private_address(ip))
		if addresses.is_empty():
			pass_turn()
			return
		bind_ip = addresses[0]
		for ip in addresses:
			if room.endpoint.begins_with("ws://"+ip.get_slice(".",0)+"."+ip.get_slice(".",1)+"."+ip.get_slice(".",2)+"."):
				bind_ip = ip
				break
	room.client.send_text(JSON.stringify(["accept"]))
	accept_button.hide()
	pass_button.hide()
	status.text = "Abrindo a nova sala…"
	successor = Room.new()
	add_child(successor)
	successor.nick = room.nicks[room.my_slot]
	successor.visual = room.visuals[room.my_slot]
	successor.skin = room.skin
	successor.bump = room.bump
	successor.team_names = room.team_names.duplicate()
	successor.failed.connect(transfer_failed)
	successor.changed.connect(offer_room)
	successor.open_room(room.limit,online,bind_ip)
	if is_instance_valid(successor): offer_room()

func transfer_failed(reason: String):
	successor.queue_free()
	successor = null
	pass_turn()
	transfer_label.text = reason

func offer_room():
	if successor.invite=="": return
	successor.teams[0] = room.teams[room.my_slot]
	room.client.send_text(JSON.stringify(["ready",successor.invite]))
	successor.changed.disconnect(offer_room)

func move_room(address: String):
	var old := room
	if is_instance_valid(successor) and successor.invite==address:
		room = successor
		successor = null
		room.failed.disconnect(transfer_failed)
		bind_room()
		lobby_page(true)
		refresh()
	else:
		if is_instance_valid(successor):
			successor.queue_free()
			successor = null
		connect_room(false,address)
		if is_instance_valid(room) and old.my_slot<old.teams.size():
			room.nick = old.nicks[old.my_slot]
			room.visual = old.visuals[old.my_slot]
			room.restore_side = old.teams[old.my_slot]
	old.queue_free()

func connect_room(hosting: bool, address := "", online := true, bind_ip := "127.0.0.1"):
	room = Room.new()
	room.skin = skin
	room.visual = choices[0]
	room.nick = nickname
	add_child(room)
	bind_room()
	lobby_page(hosting)
	if hosting: room.open_room(LIMITS[mode],online,bind_ip)
	else: room.join_room(address)
	if is_instance_valid(room) and hosting: refresh()

var nickname := ""
var nick_field: LineEdit
var side_picker: OptionButton
var model_picker: OptionButton
var team_fields: Array[LineEdit] = []
var skin_picker: OptionButton
var skin_status: Label
var bump_picker: OptionButton
var bump_status: Label
var rosters: Array[Label] = []
var displayed := ""

func picker() -> OptionButton:
	var choice := OptionButton.new()
	choice.custom_minimum_size.y = 42
	choice.add_theme_font_size_override("font_size",18)
	return choice

func lobby_page(hosting: bool):
	page("LOBBY")
	panel.add_theme_constant_override("separation",9)
	panel.get_child(0).add_theme_font_size_override("font_size",38)
	slots = panel.get_child(1)
	status = title("Abrindo túnel…" if hosting else "Verificando convite…",16,Color("b6d2ff"))
	if hosting:
		code = field()
		code.editable = false
		code.placeholder_text = "Gerando convite…"
		copy_button = button("Copiar convite",func():
			DisplayServer.clipboard_set(room.invite)
			copy_button.text = "Convite copiado")
		copy_button.custom_minimum_size.y = 42
	title("SEU APELIDO",15,LIME)
	nick_field = field()
	nick_field.max_length = 14
	nick_field.placeholder_text = "Como quer ser chamado?"
	nick_field.text = nickname
	nick_field.text_submitted.connect(func(_v): save_profile())
	nick_field.focus_exited.connect(save_profile)
	var headers := HBoxContainer.new()
	panel.add_child(headers)
	for word in ["TIME","PERSONAGEM"]:
		var heading := title(word,15,LIME)
		heading.reparent(headers)
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	panel.add_child(row)
	side_picker = picker()
	model_picker = picker()
	for option in [side_picker,model_picker]:
		row.add_child(option)
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.disabled = true
	for name in Pitch.ROSTER: model_picker.add_item(name[0])
	model_picker.select(choices[0])
	side_picker.item_selected.connect(func(_idx): save_profile())
	model_picker.item_selected.connect(func(_idx): save_profile())
	team_fields.clear()
	if hosting:
		title("NOMES DOS TIMES",15,LIME)
		var names := HBoxContainer.new()
		panel.add_child(names)
		for i in 2:
			var entry := field()
			entry.reparent(names)
			entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			entry.max_length = 14
			entry.text = room.team_names[i]
			entry.placeholder_text = ["Azul","Coral"][i]
			entry.add_theme_color_override("font_color",[Color("83caff"),Color("ff977d")][i])
			team_fields.append(entry)
			entry.text_submitted.connect(func(_v): save_names())
			entry.focus_exited.connect(save_names)
		launch = button("Começar partida",room.start_game,true)
		launch.disabled = true
	else:
		transfer_label = title("",16,LIME)
		accept_button = button("Assumir sala",accept_turn,true)
		pass_button = button("Passar a vez",pass_turn)
		for item in [transfer_label,accept_button,pass_button]: item.hide()
	exit_button = button("Sair da sala",home)
	skin_picker = null
	skin_status = null
	bump_picker = null
	bump_status = null
	if hosting:
		skin_picker = picker()
		skin_picker.position = Vector2(552,504)
		skin_picker.size = Vector2(334,48)
		for sname in Pitch.SKINS: skin_picker.add_item("Campo   ·   "+sname)
		skin_picker.select(room.skin)
		skin_picker.item_selected.connect(func(idx):
			skin = idx
			var prefs := ConfigFile.new()
			prefs.load("user://elenco.cfg")
			prefs.set_value("arena","skin",idx)
			prefs.save("user://elenco.cfg")
			room.set_skin(idx))
		layer.add_child(skin_picker)
		bump_picker = picker()
		bump_picker.position = Vector2(902,504)
		bump_picker.size = Vector2(334,48)
		for label in BUMP_MODES: bump_picker.add_item("Esbarrão   ·   "+label)
		bump_picker.select(room.bump)
		bump_picker.item_selected.connect(func(idx): room.set_bump(idx))
		layer.add_child(bump_picker)
	else:
		skin_status = Label.new()
		skin_status.position = Vector2(552,504)
		skin_status.size = Vector2(334,48)
		skin_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		skin_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		skin_status.add_theme_font_size_override("font_size",18)
		skin_status.add_theme_color_override("font_color",Color("b6d2ff"))
		skin_status.add_theme_stylebox_override("normal",style(INK))
		skin_status.text = "Campo   ·   "+Pitch.SKINS[room.skin]
		layer.add_child(skin_status)
		bump_status = Label.new()
		bump_status.position = Vector2(902,504)
		bump_status.size = Vector2(334,48)
		bump_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bump_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bump_status.add_theme_font_size_override("font_size",18)
		bump_status.add_theme_color_override("font_color",Color("b6d2ff"))
		bump_status.add_theme_stylebox_override("normal",style(INK))
		bump_status.text = "Esbarrão   ·   "+BUMP_MODES[room.bump]
		layer.add_child(bump_status)
	rosters.clear()
	for i in 2:
		var roster := Label.new()
		layer.add_child(roster)
		roster.position = Vector2(552+i*350,568)
		roster.size = Vector2(334,172)
		roster.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		roster.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		roster.add_theme_font_size_override("font_size",17)
		roster.add_theme_color_override("font_color",[Color("83caff"),Color("ff977d")][i])
		roster.add_theme_stylebox_override("normal",style(INK))
		rosters.append(roster)
	displayed = ""
	if hosting: slots.text = "LOBBY   /   Criando sala"
	else: slots.text = "LOBBY   /   Conectando"

func save_names():
	if not room or room.playing or not room.host or team_fields.size()!=2: return
	room.rename_teams(team_fields[0].text,team_fields[1].text)

func save_profile():
	if not room or room.playing or room.teams.is_empty() or side_picker.selected<0: return
	nickname = Room.clean(nick_field.text,"")
	choices[0] = model_picker.selected
	room.profile(nickname,side_picker.selected,choices[0])
	var prefs := ConfigFile.new()
	prefs.load("user://elenco.cfg")
	prefs.set_value("perfil","apelido",nickname)
	prefs.set_value("visual","0",choices[0])
	prefs.save("user://elenco.cfg")

func refresh():
	if not is_instance_valid(room) or room.playing or room.teams.is_empty(): return
	if preview.skin!=room.skin:
		preview.queue_free()
		preview = null
		backdrop()
		displayed = ""
	slots.text = "LOBBY   %d / %d   ·   %s" % [room.total,Room.MAX_PLAYERS,MODES[LIMITS.find(room.limit)]]
	if room.host:
		if is_instance_valid(skin_picker) and skin_picker.selected!=room.skin:
			skin_picker.select(room.skin)
		if is_instance_valid(bump_picker) and bump_picker.selected!=room.bump:
			bump_picker.select(room.bump)
		code.text = room.invite
		copy_button.disabled = room.invite==""
		launch.disabled = not room.balanced()
		if room.downloading_tunnel: status.text = "Baixando cloudflared pela primeira vez…"
		elif room.invite!="": status.text = "Envie o convite aos amigos." if room.total<2 else "Escolha os times e inicie a partida."
		else: status.text = "Abrindo túnel…"
	else:
		status.text = "Aguardando o anfitrião iniciar a partida."
		if is_instance_valid(skin_status): skin_status.text = "Campo   ·   "+Pitch.SKINS[room.skin]
		if is_instance_valid(bump_status): bump_status.text = "Esbarrão   ·   "+BUMP_MODES[room.bump]
	if room.total>=2 and not room.balanced(): status.text = "Forme dois times com 1 a 4 jogadores cada."
	var me := room.my_slot
	if not room.host and room.nominee>=0:
		var chosen := room.nominee==me
		if not chosen and is_instance_valid(successor):
			successor.queue_free()
			successor = null
		accept_button.visible = chosen and not is_instance_valid(successor)
		pass_button.visible = accept_button.visible
		transfer_label.show()
		transfer_label.text = "O dono saiu. Aguardando outro jogador."
		if room.nominee>0:
			transfer_label.text = "Sorteado para assumir a sala  •  "+room.nicks[room.nominee]
		accept_button.text = "Assumir e abrir túnel Cloudflare" if room.endpoint.begins_with("wss://") else "Assumir na rede local"
		status.text = "Abra a sala ou passe a vez." if chosen else "Aguardando a transferência…"
		if is_instance_valid(successor): status.text = "Abrindo a nova sala…"
		slots.text = "TROCA DE DONO   ·   %d jogador(es)" % (room.total-1)
		nick_field.editable = false
	var team: int = room.teams[me]
	var model: int = room.visuals[me]
	if not nick_field.has_focus(): nick_field.text = room.nicks[me]
	side_picker.clear()
	for i in 2:
		side_picker.add_item(room.team_names[i])
		var names := PackedStringArray()
		for k in room.total:
			if k==0 and room.nominee>=0: continue
			if room.teams[k]==i:
				names.append(room.nicks[k]+("  •  você" if k==me else ""))
		rosters[i].text = room.team_names[i].to_upper()+"   "+str(names.size())+"/4\n"+("\n".join(names) if names.size()>0 else "Vaga livre")
		if room.host and not team_fields[i].has_focus(): team_fields[i].text = room.team_names[i]
	side_picker.select(team)
	model_picker.select(model)
	side_picker.disabled = room.nominee>=0
	model_picker.disabled = room.nominee>=0
	var key := "%d-%d" % [team,model]
	if displayed==key: return
	displayed = key
	for old in models:
		if is_instance_valid(old): old.queue_free()
	models.clear()
	ball_preview.hide()
	var player := preview.athlete(team,model)
	models.append(player)
	player.position = Vector3(0.26,0.28,-2.18)
	player.look_at(Vector3(5,0.28,0))

func interrupted():
	if is_instance_valid(game): game.queue_free()
	game = null
	lobby_page(room.host)
	refresh()

func play(total: int, seat: int, goals: int):
	if is_instance_valid(layer): layer.queue_free()
	if is_instance_valid(preview):
		preview.queue_free()
		preview = null
	game = preload("res://campo.tscn").instantiate()
	game.count = total
	game.seat = seat
	game.limit = goals
	game.skin = room.skin if room else skin
	game.bump = room.bump if room else 0
	game.room = room
	game.leave_match.connect(home)
	game.visuals = choices.duplicate()
	add_child(game)
	game.cam.current = true

func _input(event):
	if updates.installing or closing: return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F1:
		home()
