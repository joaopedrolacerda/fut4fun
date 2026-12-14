extends HTTPRequest

signal changed
var version := str(ProjectSettings.get_setting("application/config/version",""))
var repo := str(ProjectSettings.get_setting("updates/github/repository",""))
var latest := ""
var message := ""
var checking := false
var release_url := ""

var updater_bytes := PackedByteArray()

func _ready():
	timeout = 9.0
	body_size_limit = 1024*1024
	max_redirects = 2
	request_completed.connect(completed)
	if FileAccess.file_exists("res://Atualizador.bin"):
		updater_bytes = FileAccess.get_file_as_bytes("res://Atualizador.bin")

func valid_repo() -> bool:
	var pattern := RegEx.new()
	pattern.compile("^[A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9_][A-Za-z0-9_.-]{0,99}$")
	return pattern.search(repo)!=null

static func parts(tag: String) -> Array[int]:
	var result: Array[int] = []
	var pattern := RegEx.new()
	pattern.compile("^[vV]?([0-9]{1,9})[.]([0-9]{1,9})(?:[.]([0-9]{1,9}))?(?:[+][0-9A-Za-z.-]+)?$")
	var parsed := pattern.search(tag.strip_edges())
	if parsed:
		for i in range(1,4): result.append(parsed.get_string(i).to_int())
	return result

static func newer(candidate: String, installed: String) -> bool:
	var a := parts(candidate)
	var b := parts(installed)
	if a.is_empty() or b.is_empty(): return false
	for i in 3:
		if a[i]!=b[i]: return a[i]>b[i]
	return false

func check():
	if checking or installing: return
	if not valid_repo():
		message = "O repositório de atualizações ainda não foi configurado."
		changed.emit()
		return
	checking = true
	message = "Consultando o GitHub…"
	changed.emit()
	var error := request("https://api.github.com/repos/"+repo+"/releases/latest",
		PackedStringArray(["Accept: application/vnd.github+json","User-Agent: Fut4Fun/"+version]))
	if error!=OK: finish("Sem conexão com o GitHub. Tente de novo mais tarde.")

func finish(info: String):
	checking = false
	print_verbose("Fut4Fun Releases ",version," / ",info)
	message = info
	changed.emit()

func completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray):
	if result!=HTTPRequest.RESULT_SUCCESS:
		finish("Não foi possível acessar o GitHub. Você pode jogar normalmente.")
		return
	if code==404:
		finish("Nenhuma versão pública encontrada no GitHub. Você pode continuar jogando.")
		return
	if code==403 or code==429:
		finish("O GitHub limitou as consultas. Tente novamente mais tarde.")
		return
	if code!=200:
		finish("O GitHub não respondeu como esperado. Tente novamente.")
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if not data is Dictionary or data.get("draft",true)!=false or data.get("prerelease",true)!=false:
		finish("Não foi possível confirmar uma versão estável.")
		return
	var tag := str(data.get("tag_name",""))
	if parts(tag).is_empty() or parts(version).is_empty():
		finish("A versão publicada não tem um número reconhecido.")
		return
	latest = tag.trim_prefix("v").trim_prefix("V")
	release_url = ""
	asset_url = ""
	if newer(tag,version):
		select_asset(data,tag)
		release_url = "https://github.com/"+repo+"/releases/tag/"+tag.uri_encode()
		if can_install():
			finish("Versão %s disponível. Ao atualizar, o jogo será reiniciado automaticamente." % latest)
		else:
			finish("Versão %s disponível. O instalador automático precisa do Fut4Fun.exe no Windows e de um ZIP oficial com SHA-256. Você pode baixar pelo GitHub." % latest)
	else:
		finish("Você já está com o jogo atualizado.")

const PACKAGE := "Fut4Fun-Windows.zip"
const MAX_SIZE := 256*1024*1024
var asset_url := ""
var digest := ""
var size := 0
var installing := false
var stage := ""
var helper := -1
var downloading := false
var progress := -1
var transfer: HTTPRequest

func select_asset(data: Dictionary, tag: String):
	asset_url = ""
	digest = ""
	size = 0
	var assets = data.get("assets",[])
	if not assets is Array: return
	for asset in assets:
		if not asset is Dictionary or asset.get("name")!=PACKAGE or asset.get("state")!="uploaded": continue
		var checksum := str(asset.get("digest",""))
		var pattern := RegEx.new()
		pattern.compile("^sha256:[a-f0-9]{64}$")
		if not pattern.search(checksum): continue
		if typeof(asset.get("size")) not in [TYPE_FLOAT,TYPE_INT]: continue
		var length := int(asset.size)
		if length<1 or length>MAX_SIZE: continue
		asset_url = "https://github.com/"+repo+"/releases/download/"+tag.uri_encode()+"/"+PACKAGE
		digest = checksum.trim_prefix("sha256:")
		size = length
		return

static func valid_updater(bytes: PackedByteArray) -> bool:
	return bytes.size()>=4096 and bytes[0]==0x4D and bytes[1]==0x5A

func can_install() -> bool:
	return OS.has_feature("windows") and OS.has_feature("template") and OS.get_executable_path().get_file().to_lower()=="fut4fun.exe" and asset_url!="" and valid_updater(updater_bytes)

func install():
	if checking or installing or not can_install(): return
	installing = true
	stage = OS.get_executable_path().get_base_dir().path_join("fut-update-"+Crypto.new().generate_random_bytes(12).hex_encode())
	if DirAccess.make_dir_absolute(stage)!=OK:
		stage = ""
		abort_install("Sem acesso à pasta. Extraia o jogo em uma pasta onde você possa gravar.")
		return
	transfer = HTTPRequest.new()
	add_child(transfer)
	transfer.use_threads = true
	transfer.timeout = 300
	transfer.body_size_limit = size
	transfer.max_redirects = 5
	transfer.accept_gzip = false
	transfer.download_file = stage.path_join("pacote.zip")
	transfer.request_completed.connect(downloaded)
	message = "Baixando a versão "+latest+"…"
	progress = -1
	downloading = true
	changed.emit()
	if transfer.request(asset_url,PackedStringArray(["User-Agent: Fut4Fun/"+version]))!=OK:
		abort_install("Não foi possível iniciar o download.")

func downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray):
	downloading = false
	transfer.queue_free()
	transfer = null
	if result!=HTTPRequest.RESULT_SUCCESS or code!=200 or FileAccess.get_size(stage.path_join("pacote.zip"))!=size:
		abort_install("Download incompleto. Verifique sua conexão e tente novamente.")
		return
	message = "Verificando o pacote e preparando a instalação…"
	changed.emit()
	if not valid_updater(updater_bytes):
		abort_install("Não foi possível preparar o atualizador. Feche o jogo e abra o Fut4Fun.exe novamente.")
		return
	var file := FileAccess.open(stage.path_join("Atualizador.exe"),FileAccess.WRITE)
	if not file:
		abort_install("Não foi possível gravar o atualizador.")
		return
	file.store_buffer(updater_bytes)
	file.close()
	helper = OS.create_process(stage.path_join("Atualizador.exe"),[str(OS.get_process_id()),digest,latest],false)
	if helper<=0: abort_install("O Windows não iniciou o atualizador. A versão atual foi mantida.")

func _process(_delta: float):
	if not installing: return
	if downloading:
		var value := clampi(int(100.0*transfer.get_downloaded_bytes()/size),0,100)
		if progress!=value:
			progress = value
			message = "Baixando v%s   •   %d%%\nO jogo vai fechar e reabrir automaticamente." % [latest,progress]
			changed.emit()
	elif helper>0:
		if not OS.is_process_running(helper):
			helper = -1
			abort_install("Não foi possível validar o pacote. A versão atual foi mantida.")
		elif FileAccess.file_exists(stage.path_join("pronto")):
			var marker := FileAccess.open(stage.path_join("instalar"),FileAccess.WRITE)
			if not marker:
				abort_install("Falha ao preparar a instalação. A versão atual foi mantida.")
				return
			marker.store_string("ok")
			marker.close()
			helper = -1
			get_tree().quit()

func abort_install(reason: String):
	if is_instance_valid(transfer):
		transfer.cancel_request()
		transfer.queue_free()
		transfer = null
	downloading = false
	installing = false
	if stage!="" and helper<=0: cleanup(stage)
	stage = ""
	helper = -1
	finish(reason)

static func cleanup(folder: String):
	for name in ["pacote.zip","Atualizador.exe","pronto","esperado","instalar","erro","novo.exe","iniciado","concluido","anterior.exe"]:
		var path := folder.path_join(name)
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder)

func confirm_start() -> String:
	if not OS.has_feature("template"): return ""
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or args[0] not in ["--atualizado","--restaurado"]: return ""
	var pattern := RegEx.new()
	pattern.compile("^fut-update-[a-f0-9]{24}$")
	if not pattern.search(args[1]): return ""
	var folder := OS.get_executable_path().get_base_dir().path_join(args[1])
	if not FileAccess.file_exists(folder.path_join("instalar")): return ""
	var restored := args[0]=="--restaurado"
	if not restored:
		if FileAccess.get_file_as_string(folder.path_join("esperado")).strip_edges()!=version:
			get_tree().quit(1)
			return ""
		acknowledge.call_deferred(folder)
	else:
		remove_stage_later(folder)
	return "Falha na atualização. Versão anterior restaurada." if restored else "Jogo atualizado para v"+version+"!"

func acknowledge(folder: String):
	await get_tree().process_frame
	await get_tree().process_frame
	var file := FileAccess.open(folder.path_join("iniciado"),FileAccess.WRITE)
	if not file:
		get_tree().quit(1)
		return
	file.store_string(version)
	file.close()
	remove_stage_later(folder)

func remove_stage_later(folder: String):
	await get_tree().create_timer(4.0).timeout
	if FileAccess.file_exists(folder.path_join("concluido")) or not FileAccess.file_exists(folder.path_join("anterior.exe")):
		cleanup(folder)