# Alma Atelier · beta

App do aluno (Hoje, Agenda, Eventos, Você) e painel da equipe (Chamada, Pessoas, Horários, Eventos).

## Pastas
- `site/` — o app. É esta pasta que vai para a hospedagem.
- `supabase/01_schema.sql` — tabelas, regras de reposição e segurança do banco `alma-alunos`.

## Base de pessoas
Uma tabela só (`pessoas`) para todo mundo que se relaciona com o Alma. Cada pessoa tem um registro para a vida toda; o vínculo muda com o tempo:
- **Aluno** e **Matrícula pausada**: entram no app (pausado vê tudo, mas não marca reposição).
- **Interessado** e **Ex-aluno**: ficam na base, sem acesso ao app. Ao virar ex-aluno, as turmas são encerradas e as vagas futuras liberadas automaticamente; se voltar, o histórico continua.
- **Compra na loja**: marcação independente do vínculo. Os campos `shopify_customer_id` e `bling_contato_id` já existem para a integração futura.
- Cada cadastro precisa de e-mail ou WhatsApp; alunos precisam de e-mail (é o login).
- Consentimento para receber novidades (LGPD) fica registrado com data.

## Regras que o banco aplica
- Desmarcar com 1h ou mais de antecedência gera 1 reposição. As reposições não vencem e não ficam presas a um dia: o aluno usa em qualquer aula com vaga, ou para remarcar uma aula que desmarcou.
- Aviso com menos de 1h fica registrado como ausência, sem reposição.
- Máximo de 8 reposições acumuladas.
- Reposição só em aula com vaga; desmarcar uma reposição devolve o crédito.
- Aula cancelada pelo atelier: quem estava confirmado ganha reposição (ou recebe o crédito de volta).
- Presença: aula encerrada conta como presença, a menos que a equipe marque "Faltou" na chamada.

## Configuração no painel do Supabase (uma vez) · projeto alma-cadastros
1. **SQL Editor → New query**: cole `supabase/colar-no-sql-editor.sql` e clique em Run.
   Confirme o aviso de "destructive operation" se aparecer (são as regras de desmarcar aula, sair de turma e cancelar inscrição; nada é apagado).
2. **Authentication → Emails → SMTP Settings**: ligue um envio de e-mail próprio.
   Com Google Workspace: host `smtp.gmail.com`, porta `465`, usuário giancarlo@almaestudosvisuais.com.br e uma *senha de app* do Google.
   Sem isso o Supabase só envia e-mails para membros da equipe da conta, poucos por hora.
3. **Authentication → Emails → Templates → Magic Link**: troque o corpo por algo como
   `Seu código para entrar no Alma: {{ .Token }}` — é esse código de 6 dígitos que o app pede.
4. **Authentication → URL Configuration → Site URL**: o endereço onde o app ficar (ex.: `https://app.almaestudosvisuais.com.br`).

## Acesso ao app
- Quem está cadastrado como **Aluno** com e-mail entra direto: no primeiro acesso o app manda o código para esse e-mail.
- Depois de entrar, a pessoa fica logada até sair da conta.
- **Aluno, celular conhecido**: se sair, volta digitando só o e-mail, sem código e sem senha. O app guarda um token no aparelho; o banco guarda só o hash (`aparelhos_app`, Edge Function `entrar-aparelho`).
- **Aluno, celular novo** (ou se o celular apagou os dados do app): recebe o código por e-mail uma vez.
- **Equipe**: continua com a **senha de 4 números**, porque dá acesso ao painel.
  - Sequências óbvias (1234, 1111) não são aceitas. **Esqueci a senha** manda o código por e-mail.
  - 5 senhas erradas bloqueiam a senha; a pessoa entra pelo código e cria outra.
  - Trocar a senha: aba **Você → Trocar senha de acesso**.
  - Por trás: tabela `senhas_app` (só o hash), funções em `supabase/13_senha_pin.sql` e a Edge Function `entrar-pin`.
- Para cadastrar vários de uma vez: Equipe → Alunos → **Adicionar alunos por e-mail**.
- No primeiro acesso o aluno completa primeiro nome, sobrenome, quantas vezes por semana vem e escolhe os dias (só aparecem horários com vaga). Se a equipe já marcou os dias dele, eles aparecem prontos.
- Para bloquear alguém: desligue **Acesso ao app** na ficha da pessoa. E-mail fora da base nem recebe o código.
- As aulas das próximas 10 semanas são criadas sozinhas (toda segunda às 9h, horário UTC).
- Trava extra no servidor (uma vez): **Authentication → Auth Hooks → Before User Created → Postgres → função `hook_antes_de_criar_usuario`** → Create/Enable.

## Quem vai aos eventos
- Embaixo de cada evento aparecem as fotinhas de quem se inscreveu (foto de perfil ou iniciais), com "Ana vai", "Você e mais 3" etc. Na ficha do evento, a lista completa.
- Banco: função `inscritos_eventos()` (migração 17). Fantasma só aparece para ele mesmo.

## Publicar
O app fica em https://app.almaestudosvisuais.com.br, publicado pelo GitHub Pages (workflow em `.github/workflows/pages.yml`) a cada alteração na branch main.
DNS na GoDaddy: CNAME `app` → `giancavantaggiato-coder.github.io`. A loja usa CNAME `loja` → `shops.myshopify.com`.
O app confere `version.json` ao voltar para a tela e recarrega sozinho quando sai versão nova.

## Instalar no iPhone
Abrir o endereço no Safari → Compartilhar → Adicionar à Tela de Início.
O login é por código de 6 dígitos (e não por link) justamente para funcionar dentro do app instalado.

## Tela inicial da equipe
- O admin abre em **Hoje**: saudação, se o atelier está aberto, quem está em aula agora, próxima aula (quantos vêm e "Ver quem vem"), pedidos de mudança (só quando há algum) e a agenda pessoal. Adicionar alunos, criar evento e pedidos ficam em **Você**.

## Agenda pessoal (só a equipe)
- Em **Hoje → Seu dia**: tarefas e compromissos do dia, o que ficou para trás e os próximos 7 dias. Toque no círculo para marcar como feita. Deslizar para a direita marca como urgente (fica no topo, com fundo dourado); para a esquerda remove, com Desfazer (se repete, tira só aquele dia). Ordem: urgentes no topo; depois as sem horário, que dá para segurar e arrastar (coluna `ordem`); depois as com horário, pelo relógio.
- Cada item tem dia, horário opcional (e fim), repetição (todo dia, toda semana, todo mês, com data final opcional), lembrete no celular (na hora até 1 semana antes) e anotações. Item que repete pode ser apagado só de um dia.
- No **Calendário**, um pontinho embaixo do número marca dia com coisa sua; ao tocar no dia aparece "Sua agenda" junto com as aulas.
- Banco: tabela `agenda_pessoal` (migração 27). Só o próprio dono, sendo da equipe, lê e escreve; alunos e o modo "ver como aluno" não enxergam.
- Lembretes: `gerar_lembretes_agenda()` roda a cada minuto (pg_cron `alma-agenda-lembretes`) e cria avisos (destino `equipe` com `auth_user_id` do dono), e a `enviar-push` manda só para esse login. Sem horário, o lembrete conta a partir das 8h.
- Menu do admin: Hoje · Calendário · Pessoas · Eventos · Você. **Horários** fica em Você → Horários do atelier.

## Primeiros passos da equipe
1. Entrar com o e-mail da equipe → aba **Equipe**.
2. **Horários**: conferir dias, horários e vagas.
3. **Pessoas → Adicionar alunos por e-mail**: colar os e-mails dos alunos.
4. Avisar os alunos para instalarem o app e entrarem com esse e-mail.

## Login fantasma
- `gianc.avantaggiato@gmail.com` entra como aluno fantasma: vê e usa todas as telas de aluno, mas não aparece em "alunos em aula", na chamada, nas vagas, nos inscritos de eventos nem na lista de Alunos (só em Alunos → Todos, marcado como "Fantasma").
- Mensalidade aparece como "Em construção" para os alunos por enquanto.

## Ver como aluno (dentro do app)
- Em Você → "Ver o app como aluno", a equipe passa a ver e usar o app como o seu cadastro fantasma (`equipe.fantasma_id`), sem sair da conta.
- O app manda o cabeçalho `x-alma-ver-como: aluno` e `meu_aluno_id()` devolve o fantasma. Uma faixa no topo volta para a equipe.

## Diário do aluno
- Aba Você → Diário: registros com tipo (anotação, obra, aula, referência), título, texto e até 10 fotos, em lista por mês.
- Tabela `diario` e bucket privado `diario` (fotos na pasta do login). A equipe vê o diário pelo cadastro do aluno (Ver diário).

## Lista de espera
- Em aula lotada o aluno entra na fila (`entrar_lista_espera`). Quando abre vaga, quem está na fila recebe aviso; quem marca primeiro fica com a vaga.

## Lembretes no celular
- `site/sw.js` recebe os avisos. Inscrições em `push_inscricoes`; avisos em `notificacoes`, enviados pela função `enviar-push`.
- Chaves no Vault: `vapid_publica`, `vapid_privada`, `push_segredo`. A pública também está em `config.js`.
- Avisos: véspera da aula (19h, pg_cron), aula cancelada, vaga aberta na lista de espera, pedido de mudança (equipe e aluno), reposição marcada por aluno (equipe, migração 30) e lembretes da agenda pessoal.
- No iPhone só funciona com o app instalado na tela de início (iOS 16.4+).

## Alertas da equipe
- `equipe_alertas()`: 2+ aulas seguidas sem vir, 6+ reposições acumuladas, aulas com lista de espera. Aparecem no Hoje da equipe.

## Quem leva o quê
- Evento com **Dividir quem leva salgado, doce e vinho** ligado (formulário do evento) ganha a seção "Quem leva o quê" entre Sobre e Mural.
- As vagas são os inscritos divididos por três; a sobra vai primeiro para salgado, depois doce (10 pessoas: 4, 3, 3). Categoria completa fica apagada.
- Quem não se inscreveu só escolhe a categoria que está faltando (a de menos gente) e, ao escolher, já fica inscrito.
- Inscritos sem escolha veem um aviso no Hoje; fechar no X esconde só naquele dia. A equipe toca num nome para definir ou tirar a escolha de alguém.
- Banco: tabela `evento_mesa`, funções `mesa_evento`, `escolher_mesa`, `sair_mesa`, `equipe_definir_mesa`, `mesa_pendentes` (migração 40).
- Mais de uma opção: depois da escolha principal, a pessoa pode tocar em "Levar mais alguma coisa" e somar algo em outra categoria (ex.: doce e também vinho). O que é a mais não ocupa vaga. A equipe faz o mesmo pela ficha da pessoa (Adicionar algo a mais). Banco: coluna `extra`, função `mesa_extra` e `equipe_definir_mesa(..., p_extra)` (migração 41).

## Frase na página Você
- Bloco na página Você do aluno (e do acesso reduzido), antes dos ajustes: só a frase e o autor, sem título e sem abrir nada.
- No admin, o mesmo bloco fica na página Você, com setas para passar as frases (a escolhida fica até virar o dia, só naquele aparelho). Não muda nada para os alunos. Começa na mesma frase do widget.
- Acervo em `site/frases.js` (193 frases, tradução livre: artes plásticas, cinema, fotografia, música, literatura, teoria, cozinha, pensamento japonês e chinês). Em 16/12/2026 entraram 103: 69 lidas numa fonte ou citação de terceiros durante a pesquisa e 34 bastante documentadas, mas com a fonte não aberta (Tanizaki, Kenkō, Sei Shōnagon, Suzuki, Ozu, Kusama, Qi Baishi, Guo Xi, Artemisia Gentileschi, O'Keeffe de 1939, Frida Kahlo, Tarsila, Lygia Clark, Lina Bo Bardi, Clarice, Augusta Savage, Alma Thomas, Simone Weil, Alice Guy, Adams, Evans, Welles, Godard, Chaplin, Guimarães Rosa, Gullar, Klee e algumas outras). Cada aluno vê uma por dia, diferente dos outros: a posição sai do id da pessoa e da data, sem nada no banco. Com gente nova, duas pessoas podem coincidir; nesse caso, trocar `FRASE_SAL`.

## Central (oculta)
- Escondida desde 16/12/2026: some o menu e o bloco no Hoje. Código e dados continuam. Para voltar, `CENTRAL_OCULTA = false` em `site/app.js`.

## Modo vinho
- Sexta, das 22h à meia-noite (hora do aparelho), o app inteiro fica bordô (Cinzento 02 do brandbook), com detalhes em vermelho e creme. Vale para todos.
- No Hoje da equipe, sem aula, aparece "Provavelmente brindando" com duas taças (o mesmo desenho da opção Vinho) se tocando. A página Você mantém as cores do tema escolhido (claro ou escuro), inclusive o menu de baixo e a barra do topo.
- Para ver fora do horário: no app da equipe, Você → Luminosidade (Automático, Valor alto, Valor baixo, Vinho). Alunos não têm a opção Vinho. Também dá para abrir `app.almaestudosvisuais.com.br/?vinho=1`.

## Central (gestão, só a direção)
- Aba **Central** no menu do admin, visível só para quem tem `equipe.direcao = true` (hoje, só giancarlo@almaestudosvisuais.com.br). O resto da equipe e os alunos não veem a aba nem os dados.
- Seções: **Para você** (tudo o que depende da direção, por assunto: e-mails, conteúdo para revisar, pautas, contas até 3 dias; e, à parte, o que está com o Claude em atraso), **Conteúdo** (calendário das contas do atelier, da loja e do blog, com as etapas ideia, texto, arte, em revisão, aprovado, agendado e publicado), **Financeiro** (lançamentos a pagar e a receber, contas mensais que se renovam ao pagar) e **Loja** (fornecedores com prazo de entrega, pedido mínimo e condição de pagamento).
- O **Hoje** da direção ganha o bloco "Central" quando há conta em atraso, conta a vencer em 3 dias ou publicação do dia.
- Avisos no celular: 7h, resumo do dia (aulas, publicações, contas); 18h, publicação de amanhã ainda não aprovada. Função `avisos_central`, pg_cron `alma-central-manha` e `alma-central-tarde`.
- Banco: tabelas `cont_pecas`, `fin_contas`, `loja_fornecedores` e função `sou_direcao()` (migração 47). A coluna `fin_contas.origem` já prevê o Asaas, a Shopify, o Bling, o Inter e a Ton.
- Código: `site/central.js`.
- **Etapas do conteúdo** (migração 48): texto, revisão do texto, design, revisão do design, agendar e conferir a publicação. Cada etapa tem prazo contado a partir do dia da publicação: posts 7, 5, 4, 2, 1 e 0 dias antes; blog 14, 10, 6, 3, 1 e 0. Desde a migração 50 as etapas moram na tabela `cont_etapas` (ordem, nome, quem faz: você ou o Claude, e os dias de prazo de post e de blog); `cont_prazo` e o app leem dali, então muda-se num lugar só. Conteúdo abre em **Produção**: para você revisar, para agendar, pautas para aprovar (6 visíveis, "Ver todas"), com o Claude, ideias. **Calendário** mostra por dia de publicação; tocar num dia leva às publicações dele ou cria uma nova naquela data.
- **E-mails** (migração 48): a tarefa agendada "Central Alma: leitura do e-mail" (Claude, 7h47, 12h47 e 17h47) lê o Gmail, grava o que é importante em `central_emails` com resumo e sugestão de resposta, e lança faturas em `fin_contas` com origem `email`. No app, a direção decide: **Aprovar, o Claude envia** (envia exatamente o texto aprovado na próxima leitura; o app não deixa aprovar com trechos entre colchetes ainda por completar), **Eu mesmo respondo** ou **Arquivar**. Só combinações válidas de `decisao` e `estado` entram no banco (migração 50). E-mail novo gera aviso no celular (`central_email_aviso`).
- **Calendário do mês** (aba Conteúdo, primeira visão): grade do mês com uma marca por publicação (A atelier, L loja, B blog; vazada = pauta, escura = em produção, amarela = pronta, cinza = publicada) e, embaixo, a lista compacta do mês por semana. "Aprovar N pautas" aprova as do mês. Tocar numa linha abre a tela de leitura.
- **Estrutura** (migração 50): `cont_etapas` como fonte das etapas; `central_emails` com checagem de combinações válidas; `fin_contas.categoria` com lista fechada e contas mensais ligadas por `serie_id` (a próxima do mês não depende mais da descrição); aviso das 7h conta só o que depende da direção.
- **Pauta e revisão** (migração 49): o cronograma entra como `pauta`; na aba Conteúdo → **Pautas**, a direção aprova uma a uma ou todas. Aprovada, vai para `texto` e a tarefa agendada "Central Alma: textos dos posts" (a cada 2h, das 8h às 20h) escreve o texto e a legenda e passa para `revisao_texto`, com aviso no celular. Tocar numa publicação abre a **tela de leitura** (slides separados por `---`, legenda à parte) com Aprovar, Pedir ajuste (coluna `ajuste`, o Claude reescreve) e Editar em tela cheia.

## Recesso
- Tabela `recessos` (migração 57): início, fim e título. Aparece para todos no app: aviso no Hoje (a partir de 3 semanas antes, até o fim) e faixa no calendário, com legenda "Recesso"; tocar no dia mostra o período e a data de volta.
- `aplicar_recesso(id)` cancela as aulas do período sem gerar reposição e sem notificação de aula cancelada; reposição marcada nesses dias devolve o crédito. Aulas criadas depois dentro do período já nascem canceladas.
- Recesso de fim de ano 2026/2027: de 20/12 a 05/01, aulas voltam na quarta 06/01.
