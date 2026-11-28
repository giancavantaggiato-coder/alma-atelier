-- Alma · aluno suspenso com acesso ao app: foto de perfil, capa e participação plena nos eventos
-- (comentar no mural, reagir, ver o perfil de quem vai e receber aviso de evento novo)

create or replace function public.meu_suspenso_id() returns uuid
language sql stable security definer set search_path = public as $$
  select id from public.pessoas where auth_user_id = auth.uid() and vinculo = 'pausado' and acesso_app
$$;

create or replace function public.atualizar_fotos(p_avatar text, p_capa text) returns void
language sql security definer set search_path = public as $$
  update public.pessoas
     set avatar_url = coalesce(p_avatar, avatar_url), capa_url = coalesce(p_capa, capa_url)
   where id = coalesce(public.meu_aluno_id(), public.meu_suspenso_id())
$$;

create or replace function public.comentar_evento(p_evento uuid, p_texto text) returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if auth.uid() is null or (public.meu_aluno_id() is null and public.meu_suspenso_id() is null and not public.sou_equipe()) then
    raise exception 'O mural é para alunos e equipe do atelier.';
  end if;
  p_texto := trim(coalesce(p_texto, ''));
  if p_texto = '' then raise exception 'Escreva o comentário'; end if;
  if char_length(p_texto) > 500 then raise exception 'O comentário pode ter até 500 caracteres'; end if;
  if not exists (select 1 from public.eventos where id = p_evento and (publicado or public.sou_equipe())) then
    raise exception 'Evento não encontrado';
  end if;
  insert into public.comentarios_evento (evento_id, user_id, texto) values (p_evento, auth.uid(), p_texto) returning id into v_id;
  return v_id;
end $$;

create or replace function public.reagir_evento(p_evento uuid, p_emoji text) returns text
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_atual text;
begin
  if v_uid is null or (public.meu_aluno_id() is null and public.meu_suspenso_id() is null and not public.sou_equipe()) then
    raise exception 'Reações são para alunos e equipe do atelier.';
  end if;
  if p_emoji not in ('❤️','😍','👏','🎨','🔥','😂','🍷') then raise exception 'Emoji inválido'; end if;
  if not exists (select 1 from public.eventos where id = p_evento and (publicado or public.sou_equipe())) then raise exception 'Evento não encontrado'; end if;
  select emoji into v_atual from public.reacoes where evento_id = p_evento and user_id = v_uid;
  if v_atual = p_emoji then
    delete from public.reacoes where evento_id = p_evento and user_id = v_uid;
    return null;
  end if;
  insert into public.reacoes (evento_id, user_id, emoji) values (p_evento, v_uid, p_emoji)
  on conflict (evento_id, user_id) do update set emoji = excluded.emoji, criado_em = now();
  return p_emoji;
end $$;

create or replace function public.perfil_publico(p_pessoa uuid)
returns table(id uuid, nome text, avatar_url text, capa_url text, cargo text, dias text, aluno_desde date, sou_eu boolean, semanas_ritmo integer)
language sql stable security definer set search_path = public as $$
  select p.id, public.nome_curto(p),
         p.avatar_url, p.capa_url, p.cargo_publico,
         (select string_agg(
                   (array['Domingos','Segundas','Terças','Quartas','Quintas','Sextas','Sábados'])[t.dia_semana + 1]
                   || ', ' || to_char(t.inicio, 'FMHH24') || 'h'
                   || case when m.quinzenal then ', semana sim, semana não' else '' end,
                   '; ' order by case when t.dia_semana = 0 then 7 else t.dia_semana end, t.inicio)
            from public.matriculas m join public.turmas t on t.id = m.turma_id
           where m.aluno_id = p.id and m.ate is null and t.ativa),
         case when p.vinculo in ('aluno','pausado') then p.aluno_desde end,
         p.id = coalesce(public.meu_aluno_id(), public.meu_suspenso_id()),
         case when p.vinculo = 'aluno' then public.semanas_ritmo(p.id) end
    from public.pessoas p
   where p.id = p_pessoa
     and (public.meu_aluno_id() is not null or public.meu_suspenso_id() is not null or public.sou_equipe())
     and (not p.fantasma or p.id = public.meu_aluno_id())
     and (p.vinculo in ('aluno','pausado') or p.cargo_publico is not null)
$$;

-- aviso de evento novo também para alunos suspensos com acesso ao app
create or replace function public.evento_publicado_avisa() returns trigger
language plpgsql security definer set search_path = public as $$
declare p record; v_corpo text;
begin
  if not new.publicado or new.inicia_em <= now() then return null; end if;
  if tg_op = 'UPDATE' and old.publicado then return null; end if;
  v_corpo := new.titulo || ', ' || public.quando_txt(new.inicia_em)
    || case when new.inscricoes_ate is not null then '. Inscrições até ' || to_char(new.inscricoes_ate at time zone 'America/Sao_Paulo', 'DD/MM') else '' end
    || '. Veja no app e se inscreva.';
  for p in select id from public.pessoas where vinculo in ('aluno','pausado') and acesso_app and not fantasma loop
    perform public.notificar(p.id, 'Novo evento no atelier', v_corpo, './?evento=' || new.id, 'evento:' || new.id || ':' || p.id);
  end loop;
  return null;
end $$;

grant execute on function public.meu_suspenso_id() to authenticated;
