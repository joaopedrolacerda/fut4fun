# Fut4Fun

Futebol 3D em terceira pessoa para jogar com amigos. Treine sozinho, dispute um 1 contra 1 no mesmo teclado ou crie uma sala para até quatro jogadores.

**[Baixar para Windows 64 bits](https://github.com/joaopedrolacerda/fut4fun/releases/latest/download/Fut4Fun-Windows.zip)** · [Histórico de versões](https://github.com/joaopedrolacerda/fut4fun/releases)

Extraia o ZIP em uma pasta com permissão de gravação e abra `Fut4Fun.exe`. Mantenha esse nome para instalar as próximas atualizações pelo menu.

## Como jogar

Escolha seu personagem no Vestiário. No menu, clique no modo para alternar entre Clássico (5 gols), Partida rápida (3 gols) e Gol de ouro (1 gol).

- **WASD** movimenta o jogador. Segure o botão esquerdo do mouse para carregar a força, mire e solte para chutar. Use **Shift** para acelerar por até 6 segundos. Segure **Ctrl** ao soltar para levantar a bola.
- **Setas** e **Enter** controlam o segundo jogador no teclado compartilhado. Ele acelera com **0 do teclado numérico**.
- **Espaço** para pular e desviar de carrinhos ou chutar uma bola alta. O pulo não gasta energia. P2 usa 1 no teclado numérico.
- **Botão direito** dá um carrinho na direção do movimento. Custa 20% da energia e tem recarga de 4,5 segundos. P2 usa a tecla decimal do teclado numérico.
- **F2** prende ou solta o cursor durante a partida. A opção também fica no menu e é salva neste computador.
- **M** ativa ou silencia a torcida. **F1** volta ao menu e encerra a sala se você for o anfitrião.

## Jogar em rede

Todos devem usar a mesma versão. Em **Criar sala**, escolha **Mesma rede** para jogar na rede local ou **Abrir sala com Cloudflare** para jogar pela internet. Para a segunda opção, o anfitrião precisa do [cloudflared](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/).

Compartilhe o convite em particular. Os convidados devem colar o texto completo em **Entrar com convite**. Com dois a quatro participantes, o anfitrião pode iniciar a partida. No lobby, escolha seu apelido, time e personagem. O anfitrião pode renomear os times. Cada lado precisa ter um ou dois jogadores. Ao final da partida, **Voltar ao lobby** reúne todos na mesma sala e mantém o convite.

## Projeto

Importe `project.godot` no Godot 4.7.2 e pressione **F5**. Consulte as [instruções de exportação e publicação](PUBLICAR.md) para gerar o pacote do Windows.

Para rodar os testes, use `godot --headless --script teste.gd` e repita com `teste_menu.gd`, `teste_sala.gd`, `teste_lobby.gd` e `teste_atualizacoes.gd`.
