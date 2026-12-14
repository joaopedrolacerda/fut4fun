extends SceneTree

const Updates = preload("res://atualizacoes.gd")

func _initialize():
	run.call_deferred()

func run():
	assert(Updates.newer("v0.10.0","0.9.9"))
	assert(Updates.newer("1.0.0","0.99.99"))
	assert(not Updates.newer("v1.2","1.2.0"))
	assert(not Updates.newer("v1.0.0-beta","0.1.0"))
	assert(not Updates.newer("v0.1.0","0.1.1"))
	assert(Updates.valid_updater(FileAccess.get_file_as_bytes("res://Atualizador.bin")))
	assert(not Updates.valid_updater(PackedByteArray([0,0,0,0])))
	var menu = preload("res://menu.tscn").instantiate()
	root.add_child(menu)
	var api = menu.updates
	assert(api.valid_repo() and api.repo=="joaopedrolacerda/fut4fun")
	if "--online" in OS.get_cmdline_user_args():
		if api.checking: await api.changed
		print("GitHub: ",api.message)
	else: api.cancel_request()
	api.version = "0.1.0"
	api.completed(0,404,[],PackedByteArray())
	assert(api.release_url=="" and "Nenhuma" in api.message)
	api.completed(0,429,[],PackedByteArray())
	assert("limitou" in api.message)
	api.completed(0,200,[],'{"tag_name":"v0.2.0","draft":false,"prerelease":true}'.to_utf8_buffer())
	assert(api.release_url=="")
	api.completed(0,200,[],'{"tag_name":"v0.1.0","draft":false,"prerelease":false}'.to_utf8_buffer())
	assert(api.release_url=="" and "atualizado" in api.message)
	api.completed(0,200,[],'{"tag_name":"v0.1.1","draft":false,"prerelease":false,"html_url":"https://example.org"}'.to_utf8_buffer())
	assert(api.release_url=="https://github.com/joaopedrolacerda/fut4fun/releases/tag/v0.1.1")
	assert(api.asset_url=="")
	var asset := {"state":"uploaded","name":"Fut4Fun-Windows.zip","size":40000000,"digest":"sha256:"+"a".repeat(64),"browser_download_url":"https://example.org/not-the-game"}
	api.select_asset({"assets":[asset]},"v0.1.1")
	assert(api.asset_url=="https://github.com/joaopedrolacerda/fut4fun/releases/download/v0.1.1/Fut4Fun-Windows.zip")
	assert(api.digest=="a".repeat(64))
	asset.digest = "sha256:abcd"
	api.select_asset({"assets":[asset]},"v0.1.1")
	assert(api.asset_url=="")
	asset.digest = "sha256:"+"a".repeat(64)
	asset.name = "Fut4Fun-amigos.zip"
	api.select_asset({"assets":[asset]},"v0.1.1")
	assert(api.asset_url=="")
	assert("Nova versão 0.1.1" in menu.update_badge.text)
	menu.update_badge.pressed.emit()
	await process_frame
	assert(menu.update_link.visible and not menu.check_button.disabled)
	api.completed(1,0,[],PackedByteArray())
	assert(not api.checking and "normalmente" in api.message)
	menu.home()
	await process_frame
	assert("Nova versão" in menu.update_badge.text)
	menu.queue_free()
	await process_frame
	print("OK: versões, avisos, link, rede indisponível e limites")
	quit()