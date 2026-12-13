# Publicar o Fut4Fun para Windows

1. Altere `config/version` no `project.godot` para uma versão superior à anterior, por exemplo `0.1.2`.
2. Se mudar `Atualizador.cs`, execute `./compilar-atualizador.ps1` no Windows com o compilador do .NET Framework 4.x. O Godot inclui `Atualizador.bin` no jogo pelo preset Windows Desktop.
3. Exporte em modo release para `dist/Fut4Fun.exe`, com o PCK embutido. O preset deste projeto usa o modelo de Windows 64 bits do Godot 4.7.2 em `.local/windows_release_x86_64.exe`. Em outra máquina, instale os modelos correspondentes e desmarque o modelo personalizado ou indique o caminho local.
4. Monte o ZIP sem pasta intermediária e teste a versão extraída.

```powershell
Compress-Archive -LiteralPath dist/Fut4Fun.exe,dist/LEIA-ME.txt,dist/LICENCAS.txt -DestinationPath Fut4Fun-Windows.zip -Force
```

5. Em https://github.com/joaopedrolacerda/fut4fun/releases crie uma release estável com tag igual ao número do executável, por exemplo `v0.1.2`. Anexe `Fut4Fun-Windows.zip` e defina a release como a mais recente. O instalador confere o tamanho e o digest SHA-256 do anexo fornecidos pelo GitHub. Se o anexo ou digest faltar, a instalação é manual.

O instalador troca somente o executável. Versões a partir de 0.1.1 precisam manter a confirmação de inicialização em `atualizacoes.gd`. Teste a instalação em pasta gravável antes de publicar. A versão 0.1.0 precisa ser substituída manualmente uma vez.