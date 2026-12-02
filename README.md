# DockFixo

**Tem um monitor abaixo do principal e a Dock vai parar nele? O DockFixo prende a Dock no monitor de cima.**

## O problema

```text
 ┌──────────────────────┐
 │  Monitor principal   │  ← você quer a Dock aqui
 └──────────────────────┘
    ┌────────────────┐
    │ Monitor abaixo │     ← o macOS leva a Dock para cá
    └────────────────┘
```

Com a Dock na parte inferior, o macOS a leva para a tela em que o cursor encosta na borda de baixo. Com um monitor embaixo do principal, isso acontece o tempo todo: o cursor desce, bate no fim da tela e a Dock muda de lugar. O macOS não tem um ajuste para fixá-la em uma tela.

## A solução

Escolha o monitor uma vez. O DockFixo passa a:

- **Impedir a troca:** segura o cursor 3 px antes da borda inferior dos outros monitores.
- **Deixar o cursor passar:** você continua descendo do monitor de cima para o de baixo normalmente.
- **Corrigir sozinho:** se a Dock mudar de tela ao acordar o Mac ou reconectar um monitor, ele a traz de volta, movendo o cursor por cerca de 1 segundo.

Para um fix permanente, ligue **Abrir ao iniciar sessão**. A trava vale enquanto o app estiver aberto.

## Instalação rápida

1. Abra `DockFixo.dmg` e arraste o **DockFixo** para **Aplicativos**.
2. Ejete o DMG e abra o DockFixo pela pasta Aplicativos.
3. Ative **DockFixo** em Ajustes do Sistema → Privacidade e Segurança → Acessibilidade. O cadeado na barra de menus fecha em cerca de 2 segundos.
4. Clique no cadeado, escolha o monitor e ligue **Abrir ao iniciar sessão**.

**O macOS bloqueou a abertura?** O app não é notarizado pela Apple, então isso acontece quando o DMG é baixado da internet. Se você confia na origem, tente abrir uma vez e depois clique em **Abrir Mesmo Assim** em Ajustes do Sistema → Privacidade e Segurança.

**Requisitos:** macOS 14 ou superior, Apple Silicon, Dock na parte inferior e "Telas com Spaces separados" ativado em Ajustes do Sistema → Mesa e Dock.

## Como posicionar o monitor de baixo

O macOS só mostra a Dock no monitor de cima se **parte da borda inferior dele não tiver outra tela embaixo**. É um limite do sistema, que o app não contorna.

| Monitor de baixo | Funciona? |
| --- | --- |
| Mais estreito que o de cima | Sim, sobra borda livre |
| Mesma largura ou mais largo, deslocado para o lado | Sim, se sobrar borda livre |
| Cobre toda a borda inferior | Não: o menu mostra "borda inferior coberta" |

No último caso, abra Ajustes do Sistema → Telas → Organizar e arraste o monitor de baixo um pouco para o lado.

Arranjo em que o app foi usado: principal de 1920 px em cima e um de 1600 px centralizado embaixo, com cerca de 160 px livres de cada lado.

## Menu

| Item | Função |
| --- | --- |
| Travar Dock | Liga ou desliga a trava |
| Lista de monitores | Escolhe onde a Dock fica |
| Trazer Dock agora | Move a Dock para o monitor escolhido (a trava precisa estar ligada) |
| Abrir ao iniciar sessão | Inicia o app no login |

## Bom saber

- Também funciona com monitores lado a lado.
- Cantos ativos inferiores dos outros monitores podem não funcionar com a trava ligada.
- O app não usa rede e só lê a posição do mouse e da Dock.

## Desenvolvimento

Requer Xcode ou Command Line Tools.

```sh
./build.sh   # gera DockFixo.app
./dmg.sh     # gera DockFixo.dmg
```

- `main.swift`: o app inteiro
- `build.sh`: compila, assina e roda o selftest
- `dmg.sh`: empacota o app já compilado em `DockFixo.dmg` (`dmg-background.swift` desenha o fundo)
- `icon.swift`: gera `AppIcon.icns` (`swift icon.swift`)

Se a Dock ainda escapar, aumente `edgeMargin` em `main.swift`.

A assinatura é ad hoc, então cada recompilação que altera o app invalida a permissão. Para dar de novo:

```sh
pkill -x DockFixo
tccutil reset Accessibility local.dockfixo
open DockFixo.app
```

Diagnóstico (mostra a permissão e onde a Dock está):

```sh
open -n -W --stdout /tmp/dockfixo.txt DockFixo.app --args --status; cat /tmp/dockfixo.txt
```

## Desinstalar

Desligue "Abrir ao iniciar sessão", clique em Sair, rode `tccutil reset Accessibility local.dockfixo` e apague o DockFixo de Aplicativos.
