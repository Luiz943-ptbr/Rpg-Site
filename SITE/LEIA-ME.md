# Site RPG — v22

## Novidades da v22
Rolagens de dados com histórico de 24 h, edição de itens em caixa flutuante e ficha com atributos fixos.
**Banco já na v20:** rode apenas `banco/MIGRACAO_v22.sql`.

## Novidades da v21
Novo visual (`css/tema.css`, `js/visual.js`) e troca entre cores claras e escuras. Sem mudança no banco.

## Novidades da v20
Melhorias na ficha (modificadores, tipos de ataque, itens próprios) e classificação das Homebrews.
**Banco já na v19:** rode apenas `banco/MIGRACAO_v20.sql`.

## Novidades da v19
Ficha de Ordem Paranormal automatizada (regras em `js/op/`).
**Banco já na v18:** rode apenas `banco/MIGRACAO_v19.sql`.

## Novidades da v18
Apagar avisos e atos, chat sem monstros, Ideias de sessão, capas inteiras, conversas privadas e Teste de Tecnologia.
**Banco já na v17:** rode apenas `banco/MIGRACAO_v18.sql`.

## Novidades da v17
Esquiva, testes opcionais, cadastro de criaturas em Registros, foto de perfil, avisos com capa e cor, Divisor de Arco e Apagar Tudo no chat.
**Banco já na v16:** rode apenas `banco/MIGRACAO_v17.sql`.

## Novidades da v16
Barras coloridas editáveis, atributos em quadrados, valores negativos e rodadas morrendo/enlouquecendo.
**Banco já na v15:** rode apenas `banco/MIGRACAO_v16.sql`.

## Novidades da v15
Ficha de criatura em página própria, abas e cores por elemento, e edição completa pelo mestre.
**Banco já na v14:** rode apenas `banco/MIGRACAO_v15.sql`.

## Novidades da v14
- Campanhas com sistema **Ordem Paranormal** recebem 61 monstros em **Registros**, ocultos dos jogadores.
- A ficha (números, ataques, testes, condições e página do livro) é visível só ao mestre.
- Sub-abas em Integrantes, Objetivos, Registros e Escudo do Mestre.

**Banco já na v13:** rode apenas `banco/MIGRACAO_v14.sql`.

## Novidades da v13
- **Monstros e Seres diversos** junto dos NPCs (Área privada).
- **Estatísticas** nos personagens.
- **Escudo do Mestre:** Agentes e Combates (iniciativa e buffs de aliados).

**Banco já na v12:** rode apenas `banco/MIGRACAO_v13.sql`.

## Novidades da v12
Anotações compartilhadas recebem comentários; o mestre pode corrigir as que são públicas para todos.
**Banco já na v11:** rode apenas `banco/MIGRACAO_v12.sql`.

## Novidades da v11
- **NPCs conhecidos:** o mestre marca na Área privada; os jogadores veem nome, imagem e histórico em **Registros**.
- **Organizações:** filtros de NPCs, exclusivos do mestre.
- **Anotações:** privadas, públicas para jogadores ou para todos; as dos outros ficam em **Anotações de amigos**.

**Banco já na v10:** rode apenas `banco/MIGRACAO_v11.sql`.

## Novidade da v10: Homebrews
Aba no menu principal para guardar blocos de texto, vinculá-los a personagens e campanhas e marcar **Em uso** e **Aprovada pelo mestre** (marcação feita pelo próprio dono). Cada pessoa vê só as suas.

**Banco já na v9:** rode apenas `banco/MIGRACAO_v10.sql`. **Banco vazio:** rode o SCHEMA.

## 1. Banco de dados (Supabase) — qual script usar?

Primeiro, rode **`banco/VERIFICAR_BANCO.sql`** (só lê, não altera nada): ele mostra o que o seu banco já tem e o que falta.

| Situação | O que rodar |
|---|---|
| Banco **vazio** (projeto novo) | `SCHEMA_SUPABASE_SITE_RPG.sql` |
| Banco **com dados que você quer manter** e o verificador mostra "FALTA" | só a migração indicada: `MIGRACAO_v4.sql`, `v6`, `v7`, `v8` ou `v9` (seguras de repetir) |
| Deu o erro **`relation "perfis" already exists`** (rodou o SCHEMA num banco que já tem tabelas) | veja abaixo |
| Quer **começar do zero** (pode perder os dados de teste) | `RECRIAR_BANCO_DO_ZERO.sql` |

### Começar do zero (apaga os dados do site)
- **`RECRIAR_BANCO_DO_ZERO.sql`**: limpa tudo e recria numa só execução. Basta trocar `'NAO'` por `'SIM'` na linha marcada.
- Ou, em dois passos: `LIMPAR_BANCO.sql` (troque `'NAO'` por `'SIM'`) e depois `SCHEMA_SUPABASE_SITE_RPG.sql`.
- **Apaga:** campanhas, integrantes, personagens, sessões, missões, avisos, NPCs, informações privadas, atividades, perfis.
- **Preserva:** contas de login (os perfis são refeitos sozinhos) e os arquivos de imagem já enviados.
- Roda em uma transação: se algo falhar no meio, **nada** é alterado.
- A migração v5 não é mais necessária (a v7 já a inclui).

## 2. Como rodar o site
1. Use um **servidor local**: extensão *Live Server* do VS Code, ou `python3 -m http.server 5500` nesta pasta.
2. Supabase → *Authentication → URL Configuration*: adicione `http://localhost:5500/**` em *Redirect URLs*.

## 3. O que há no site
**Menu principal:** Início · Campanhas · Meus Personagens · **Cartinhas**

**Dentro de cada campanha:** Resumo · Integrantes · Objetivos · Avisos · Auxiliares · Área privada* · Configurações*  (*só o mestre)

### Novidades da v9 (precisa da `MIGRACAO_v9.sql`)
- **Perfil clicável:** clique no nome de um usuário para ver nome, pronomes e descrição (até 40 caracteres). Clique no **seu próprio nome** (canto do menu) para editar. Só aparece para quem divide campanha com você.
- **Histórico de sessões:** o mestre pode **apagar** sessões concluídas/canceladas (botão *Apagar* no Histórico) e, em *Configurações*, escolher se o histórico é **público** (padrão) ou **privado**. Privado: os jogadores não veem as sessões do histórico nem as missões ligadas só a elas.
- **Chat:** o mestre pode **apagar qualquer mensagem** (de jogadores ou dele), nos dois modos.
- **Cartinhas:** o jogador envia ao mestre (homebrew, habilidade nova, orientação sobre habilidade, item, ação entre sessões, alteração de personagem, dúvida de regra, sugestão, outro). O mestre responde de 4 formas:
  1. **Aceita** (sem pontos a tratar); 2. **Aceita com ressalvas** (com a versão balanceada dele);
  3. **Não aceita** (sem retorno); 4. **Abrir discussão** (os dois conversam até um encerrar).
  **Encerrar apaga a cartinha** para os dois. Só o mestre e quem enviou veem a cartinha.

### Auxiliares — o chat (`MIGRACAO_v8.sql`)
Um chat por campanha, ligado pelo mestre: *Chat de personagens* ou *Chat CRIS*. Todos leem tudo; *Confidencial/Pública* é só um rótulo de RP.

## 4. Segurança
`js/supabase.js` tem só a chave **publishable**. Nunca coloque ali a chave *secret* / *service_role*.
