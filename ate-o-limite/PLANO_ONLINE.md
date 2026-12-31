# Jogar online: o plano

Escrito em 30/12/2026 e aprovado no mesmo dia para começar pela etapa 1. **Situação em 31/12/2026:** as quatro etapas estão prontas (seções 15q e 15r do `GAME_PLAN.md`). Falta jogar com pessoas em casas diferentes.

## O que se ganha

Até 8 pessoas na mesma cidade, ao mesmo tempo. Cada uma entra com o login que já usa no site, vê os outros carros com o nome em cima e pode bater, correr e passear junto.

## As etapas

| Etapa | O que dá para fazer no fim dela | Mexe no servidor |
|---|---|---|
| 1. Passeio junto | Criar ou entrar numa sala por um código de 4 letras, ver os outros andando, buzinar, achar os amigos no mapa | Sim: um programa novo |
| 2. Batida entre jogadores | Bater no carro do outro, amassar e derrubar, com o mesmo estrago nas duas telas | Não |
| 3. Corrida | Quem criou a sala escolhe uma missão de corrida e todos largam juntos, com resultado no fim | Pouco: a contagem da largada e a ordem de chegada |
| 4. Celular e TV pelo aplicativo | O APK, que hoje funciona sem internet e sem login, ganha a tela de entrar | Sim: um jeito de o aplicativo provar quem é |

Cada etapa vai ao ar sozinha e já serve para jogar. Pelo navegador, o celular entra desde a etapa 1.

## Como funciona

- **Cada aparelho cuida do próprio carro.** Ele calcula a direção como hoje e manda a posição 20 vezes por segundo. O volante não fica com atraso. O carro dos outros é adiantado até onde deve estar agora, para dar para fechar alguém no muro.
- **A batida é decidida por quem bateu.** O aparelho avisa a força e o lugar; o outro aplica o mesmo choque. O jogo já guarda o estrago como uma lista de choques, para o replay: a mesma lista serve aqui.
- **O trânsito é de cada um nas etapas 1 e 2.** Dois amigos lado a lado veem carros comuns diferentes. Na corrida, todos usam o mesmo sorteio, mas ele pode se afastar depois das primeiras batidas. Igualar o trânsito inteiro custa bem mais e não entra neste plano.
- **O servidor só repassa.** Um programa pequeno guarda as salas na memória e passa as mensagens adiante. Não grava nada em disco.

## No servidor

- Um contêiner novo, `ate-o-limite-sala`, na rede interna que já existe, sem porta aberta para fora, com limite de 128 MB de memória e as mesmas travas dos outros dois.
- Node com um pacote só, o `ws`, para a conexão contínua. O porteiro de hoje, em Python puro, não faz isso.
- No nginx, um endereço novo, `/sala`, que passa pelo mesmo login do resto. Sem sessão válida, não conecta.
- Conta por sala cheia: cada pessoa recebe cerca de 5 KB por segundo e o servidor envia cerca de 40 KB por segundo. É estimativa, a medir na etapa 1.

## Cuidados

- O nome que aparece é o do login, posto pelo servidor: ninguém se passa por outro.
- Sem conversa por texto nem voz: só buzina e sinais prontos ("Vamos!", "Foi mal"). Assim não há o que moderar.
- O servidor confere tamanho, ritmo e formato de cada mensagem, recusa conexão vinda de outro site e derruba quem exagera.
- Como cada aparelho manda na própria posição, dá para trapacear. Entre amigos convidados isso é aceitável; numa lista pública de recordes não seria. Por isso as estrelas e os recordes das missões não contam no online.
- Se a conexão cair, o jogo segue sozinho e tenta voltar. O jogo de um jogador não depende de nada disto.

## Como será testado

- Vários navegadores abertos na mesma sala, com robôs dirigindo, medindo atraso e tráfego.
- Atraso e perda de pacotes de propósito, para ver se o movimento continua aceitável.
- Provas de segurança: sem login, com sessão vencida, vindo de outro site, com mensagem malformada e com excesso de mensagens.
- No fim de cada etapa, o Guilherme joga com alguém em outra casa antes de seguir para a próxima.

## O que decidir

1. **Pode criar o programa novo na VPS?** Sem isso o online não existe.
2. **Começar pela etapa 1 e parar para jogar?** É o que recomendo: se o passeio não for divertido, não vale fazer o resto.
3. **Quem cria sala?** Sugestão: qualquer pessoa com login, com no máximo 4 salas abertas ao mesmo tempo.
