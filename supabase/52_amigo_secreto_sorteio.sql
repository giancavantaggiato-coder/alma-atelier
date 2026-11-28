-- Alma · sorteio do amigo secreto pelo app e correio secreto
-- Ninguém vê os pares: nem a equipe, nem a direção. As tabelas ficam fechadas (RLS sem nenhuma política)
-- e cada pessoa só recebe, pelas funções abaixo, quem ela mesma tirou.

create table if not exists public.amigo_pares (
  evento_id uuid not null references public.eventos(id) on delete cascade,
  doador uuid not null references public.pessoas(id) on delete cascade,
  recebedor uuid not null references public.pessoas(id) on delete cascade,
  visto_em timestamptz,
  primary key (evento_id, doador),
  unique (evento_id, recebedor),
  check (doador <> recebedor)
);
alter table public.amigo_pares enable row level security;
revoke all on public.amigo_pares from anon, authenticated;

create table if not exists public.amigo_sorteios (
  evento_id uuid primary key references public.eventos(id) on delete cascade,
  feito_em timestamptz not null default now(),
  participantes int not null
);
alter table public.amigo_sorteios enable row level security;
revoke all on public.amigo_sorteios from anon, authenticated;

-- correio secreto: cada conversa é de um par (doador -> recebedor); autor diz quem escreveu
create table if not exists public.amigo_mensagens (
  id uuid primary key default gen_random_uuid(),
  evento_id uuid not null,
  doador uuid not null,
  autor text not null check (autor in ('doador','recebedor')),
  texto text not null check (char_length(texto) between 1 and 500),
  criado_em timestamptz not null default now(),
  lido_em timestamptz,
  foreign key (evento_id, doador) references public.amigo_pares(evento_id, doador) on delete cascade
);
create index if not exists amigo_mensagens_par on public.amigo_mensagens (evento_id, doador, criado_em);
alter table public.amigo_mensagens enable row level security;
revoke all on public.amigo_mensagens from anon, authenticated;

-- aviso no celular sem nenhum nome no texto
create or replace function public.amigo_avisar(p_pessoa uuid, p_titulo text, p_corpo text, p_url text, p_chave text) returns void
language sql security definer set search_path = public as $$
  insert into public.notificacoes (destino, pessoa_id, auth_user_id, titulo, corpo, url, chave)
  select 'pessoa', p.id, coalesce(p.auth_user_id, (select e.auth_user_id from public.equipe e where e.pessoa_id = p.id limit 1)),
         p_titulo, p_corpo, p_url, p_chave
    from public.pessoas p where p.id = p_pessoa
  on conflict (chave) do nothing
$$;
revoke execute on function public.amigo_avisar(uuid, text, text, text, text) from public, anon, authenticated;

-- sorteio: um ciclo único embaralhado (ninguém tira a si mesmo, nem dois se tiram entre si). Só uma vez por evento.
create or replace function public.sortear_amigo_secreto(p_evento uuid) returns int
language plpgsql security definer set search_path = public as $$
declare v_ids uuid[]; n int; i int; e public.eventos;
begin
  if auth.uid() is not null then perform public.exigir_equipe(); end if;
  select * into e from public.eventos where id = p_evento and dicas_presente for update;
  if not found then raise exception 'Evento de amigo secreto não encontrado'; end if;
  if exists (select 1 from public.amigo_sorteios where evento_id = p_evento) then raise exception 'O sorteio deste evento já foi feito'; end if;
  select array_agg(i.pessoa_id order by random()) into v_ids
    from public.inscricoes i join public.pessoas p on p.id = i.pessoa_id and not p.fantasma
   where i.evento_id = p_evento;
  n := coalesce(cardinality(v_ids), 0);
  if n < 3 then raise exception 'São precisos pelo menos 3 participantes'; end if;
  for i in 1..n loop
    insert into public.amigo_pares (evento_id, doador, recebedor) values (p_evento, v_ids[i], v_ids[(i % n) + 1]);
  end loop;
  insert into public.amigo_sorteios (evento_id, participantes) values (p_evento, n);
  for i in 1..n loop
    perform public.amigo_avisar(v_ids[i], e.titulo, 'O sorteio saiu. Abra o app para ver quem você tirou.',
      './?evento=' || p_evento, 'amigo:sorteio:' || p_evento || ':' || v_ids[i]);
  end loop;
  return n;
end $$;
revoke execute on function public.sortear_amigo_secreto(uuid) from public, anon;
grant execute on function public.sortear_amigo_secreto(uuid) to authenticated;

-- o que cada pessoa vê. Para a equipe: só se o sorteio foi feito e quantos já abriram, nunca os pares.
create or replace function public.meu_amigo_secreto(p_evento uuid) returns json
language plpgsql security definer set search_path = public as $$
declare v_eu uuid := public.meu_participante_id(); s public.amigo_sorteios; par public.amigo_pares; quem public.pessoas; r json;
begin
  if auth.uid() is null then return null; end if;
  select * into s from public.amigo_sorteios where evento_id = p_evento;
  select * into par from public.amigo_pares where evento_id = p_evento and doador = v_eu;
  if par.recebedor is not null then select * into quem from public.pessoas where id = par.recebedor; end if;
  select json_build_object(
    'sorteado', s.evento_id is not null,
    'feito_em', s.feito_em,
    'participantes', s.participantes,
    'abriram', case when public.sou_equipe() and s.evento_id is not null then (select count(*) from public.amigo_pares where evento_id = p_evento and visto_em is not null) end,
    'participo', par.doador is not null,
    'amigo', case when par.doador is not null then json_build_object(
        'nome', public.nome_curto(quem), 'avatar_url', quem.avatar_url,
        'dicas', (select texto from public.evento_dicas where evento_id = p_evento and pessoa_id = quem.id)) end,
    'visto', par.visto_em is not null,
    -- conversa com quem eu tirei (eu escrevo como amigo secreto) e com quem me tirou (anônimo para mim)
    'nao_lidas_para', (select count(*) from public.amigo_mensagens m where m.evento_id = p_evento and m.doador = v_eu and m.autor = 'recebedor' and m.lido_em is null),
    'nao_lidas_de', (select count(*) from public.amigo_mensagens m join public.amigo_pares x on x.evento_id = m.evento_id and x.doador = m.doador
                      where m.evento_id = p_evento and x.recebedor = v_eu and m.autor = 'doador' and m.lido_em is null),
    'tem_de', exists (select 1 from public.amigo_mensagens m join public.amigo_pares x on x.evento_id = m.evento_id and x.doador = m.doador
                      where m.evento_id = p_evento and x.recebedor = v_eu)
  ) into r;
  return r;
end $$;
grant execute on function public.meu_amigo_secreto(uuid) to authenticated;

create or replace function public.marcar_amigo_visto(p_evento uuid) returns void
language sql security definer set search_path = public as $$
  update public.amigo_pares set visto_em = coalesce(visto_em, now())
   where evento_id = p_evento and doador = public.meu_participante_id()
$$;
grant execute on function public.marcar_amigo_visto(uuid) to authenticated;

-- p_lado: 'para' = conversa com quem eu tirei; 'de' = conversa com quem me tirou
create or replace function public.correio_secreto(p_evento uuid, p_lado text) returns table(id uuid, minha boolean, texto text, criado_em timestamptz)
language plpgsql security definer set search_path = public as $$
declare v_eu uuid := public.meu_participante_id(); v_doador uuid; v_eu_sou text;
begin
  if v_eu is null then return; end if;
  if p_lado = 'para' then v_doador := v_eu; v_eu_sou := 'doador';
  elsif p_lado = 'de' then select doador into v_doador from public.amigo_pares where evento_id = p_evento and recebedor = v_eu; v_eu_sou := 'recebedor';
  else raise exception 'Conversa inválida'; end if;
  if v_doador is null or not exists (select 1 from public.amigo_pares where evento_id = p_evento and doador = v_doador) then return; end if;
  update public.amigo_mensagens set lido_em = now()
   where evento_id = p_evento and doador = v_doador and autor <> v_eu_sou and lido_em is null;
  return query select m.id, m.autor = v_eu_sou, m.texto, m.criado_em
    from public.amigo_mensagens m where m.evento_id = p_evento and m.doador = v_doador order by m.criado_em;
end $$;
grant execute on function public.correio_secreto(uuid, text) to authenticated;

create or replace function public.enviar_correio_secreto(p_evento uuid, p_lado text, p_texto text) returns void
language plpgsql security definer set search_path = public as $$
declare v_eu uuid := public.meu_participante_id(); par public.amigo_pares; v_autor text; v_dest uuid;
begin
  if v_eu is null then raise exception 'Cadastro não encontrado'; end if;
  p_texto := trim(coalesce(p_texto, ''));
  if p_texto = '' then raise exception 'Escreva a mensagem'; end if;
  if char_length(p_texto) > 500 then raise exception 'A mensagem pode ter até 500 caracteres'; end if;
  if p_lado = 'para' then select * into par from public.amigo_pares where evento_id = p_evento and doador = v_eu; v_autor := 'doador';
  elsif p_lado = 'de' then select * into par from public.amigo_pares where evento_id = p_evento and recebedor = v_eu; v_autor := 'recebedor';
  else raise exception 'Conversa inválida'; end if;
  if par.doador is null then raise exception 'O sorteio ainda não foi feito'; end if;
  if exists (select 1 from public.eventos where id = p_evento and termina_em < now()) then raise exception 'O amigo secreto já aconteceu'; end if;
  if v_autor = 'recebedor' and not exists (select 1 from public.amigo_mensagens where evento_id = p_evento and doador = par.doador) then
    raise exception 'Espere seu amigo secreto escrever primeiro';
  end if;
  insert into public.amigo_mensagens (evento_id, doador, autor, texto) values (p_evento, par.doador, v_autor, p_texto);
  v_dest := case when v_autor = 'doador' then par.recebedor else par.doador end;
  -- mesmo texto nos dois sentidos, para o aviso não dizer quem escreveu para quem
  perform public.amigo_avisar(v_dest, 'Correio secreto', 'Chegou uma mensagem no amigo secreto. Abra o app para ler.',
    './?evento=' || p_evento,
    'amigo:msg:' || gen_random_uuid());
end $$;
grant execute on function public.enviar_correio_secreto(uuid, text, text) to authenticated;
