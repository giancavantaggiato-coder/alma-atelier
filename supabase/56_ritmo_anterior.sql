-- Ritmo perdido: quantas semanas durou a última sequência (06/12/2026).
-- Usado no app quando o ritmo zera ("Sua última sequência foi de 7 semanas").
-- Mesma regra de semanas_ritmo (migração 55): 14 dias sem vir (21 no plano livre);
-- quinzenal, uma semana da aula dela sem vir.

create or replace function public.ritmo_anterior(p_aluno uuid)
returns int
language plpgsql stable security definer set search_path to 'public'
as $f$
declare
  v_tz constant text := 'America/Sao_Paulo';
  v_atual date := date_trunc('week', now() at time zone v_tz)::date;
  v_livre boolean; v_quinz boolean; v_ant timestamptz := now();
  v_gap numeric; v_neutras int; v_semana date; v_veio boolean; v_prev boolean; t record;
  v_quebras int := 0; v_fim date; v_ini date; v_lim int;
begin
  select coalesce(plano = 'livre', false) into v_livre from public.pessoas where id = p_aluno;
  select count(*) > 0 and coalesce(bool_and(quinzenal), false) into v_quinz
  from public.matriculas where aluno_id = p_aluno and (ate is null or ate >= current_date);

  v_lim := case when v_livre then 21 else 14 end;
  if v_quinz then
    v_semana := v_atual;
    loop
      exit when v_semana < v_atual - 400;
      select coalesce(bool_or(r.status in ('confirmada','presente') and a.inicia_em <= now()), false),
             coalesce(bool_or(r.tipo = 'fixa'), false)
        into v_veio, v_prev
      from public.reservas r join public.aulas a on a.id = r.aula_id
      where r.aluno_id = p_aluno and not a.cancelada
        and a.inicia_em >= (v_semana::timestamp at time zone v_tz)
        and a.inicia_em <  ((v_semana + 7)::timestamp at time zone v_tz);
      if v_veio then
        if v_quebras = 1 then v_ini := v_semana; v_fim := coalesce(v_fim, v_semana); end if;
      elsif v_semana < v_atual and v_prev then
        v_quebras := v_quebras + 1;
        exit when v_quebras = 2;
      end if;
      v_semana := v_semana - 7;
    end loop;
  else
    for t in
      select a.inicia_em from public.reservas r join public.aulas a on a.id = r.aula_id
      where r.aluno_id = p_aluno and r.status in ('confirmada','presente') and not a.cancelada and a.inicia_em <= now()
      order by a.inicia_em desc
    loop
      select count(*) into v_neutras
      from (select generate_series(date_trunc('week', t.inicia_em at time zone v_tz)::date + 7,
                                   date_trunc('week', v_ant at time zone v_tz)::date - 7, interval '7 days')::date s) w
      where not exists (
        select 1 from public.aulas a
        left join public.reservas r on r.aula_id = a.id and r.aluno_id = p_aluno and r.tipo = 'fixa'
        where not a.cancelada and (v_livre or r.id is not null)
          and a.inicia_em >= (w.s::timestamp at time zone v_tz)
          and a.inicia_em <  ((w.s + 7)::timestamp at time zone v_tz));
      v_gap := extract(epoch from v_ant - t.inicia_em) / 86400 - 7 * v_neutras;
      if v_gap >= v_lim then
        v_quebras := v_quebras + 1;
        exit when v_quebras = 2;
      end if;
      if v_quebras = 1 then
        v_ini := date_trunc('week', t.inicia_em at time zone v_tz)::date;
        v_fim := coalesce(v_fim, v_ini);
      end if;
      v_ant := t.inicia_em;
    end loop;
  end if;

  return case when v_ini is null then null else (v_fim - v_ini) / 7 + 1 end;
end $f$;
revoke all on function public.ritmo_anterior(uuid) from public, anon, authenticated;

create or replace function public.meu_ritmo_anterior()
returns int
language sql stable security definer set search_path to 'public'
as $g$ select case when public.meu_aluno_id() is null then null
                  else public.ritmo_anterior(public.meu_aluno_id()) end $g$;
revoke all on function public.meu_ritmo_anterior() from public, anon;
grant execute on function public.meu_ritmo_anterior() to authenticated;
