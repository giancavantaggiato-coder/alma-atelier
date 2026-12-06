-- Ritmo pela frequência de cada aluno (06/12/2026, refeito no mesmo dia).
-- O ritmo mede se a pessoa mantém o contato vindo ao atelier, independente de ter desmarcado.
--   1x ou 2x+ por semana: zera quando passa duas semanas (14 dias) sem vir.
--     Desmarcou e remarcou na mesma semana, ou não chegou a 14 dias, segue o ritmo.
--   Quinzenal: zera se a semana da aula dela passa sem ela vir (não remarcou na mesma semana).
--   Plano livre: zera com três semanas (21 dias) sem vir.
-- Semanas sem aula prevista para a pessoa (recesso, aula cancelada pelo atelier) não contam nos dias.
-- O número é de semanas corridas desde a primeira semana com aula da sequência.

create or replace function public.semanas_ritmo(p_aluno uuid)
returns int
language plpgsql stable security definer set search_path to 'public'
as $$
declare
  v_tz constant text := 'America/Sao_Paulo';
  v_atual date := date_trunc('week', now() at time zone v_tz)::date;
  v_livre boolean; v_quinz boolean; v_inicio date; v_ant timestamptz := now();
  v_gap numeric; v_neutras int; v_semana date; v_veio boolean; v_prev boolean; t record;
begin
  select coalesce(plano = 'livre', false) into v_livre from public.pessoas where id = p_aluno;
  select count(*) > 0 and coalesce(bool_and(quinzenal), false) into v_quinz
  from public.matriculas where aluno_id = p_aluno and (ate is null or ate >= current_date);
  if v_quinz then
    v_semana := v_atual;
    loop
      select coalesce(bool_or(r.status in ('confirmada','presente') and a.inicia_em <= now()), false),
             coalesce(bool_or(r.tipo = 'fixa'), false)
        into v_veio, v_prev
      from public.reservas r join public.aulas a on a.id = r.aula_id
      where r.aluno_id = p_aluno and not a.cancelada
        and a.inicia_em >= (v_semana::timestamp at time zone v_tz)
        and a.inicia_em <  ((v_semana + 7)::timestamp at time zone v_tz);
      if v_veio then v_inicio := v_semana;
      elsif v_semana < v_atual and v_prev then exit;
      end if;
      exit when v_semana < v_atual - 400;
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
      exit when v_gap >= case when v_livre then 21 else 14 end;
      v_inicio := date_trunc('week', t.inicia_em at time zone v_tz)::date;
      v_ant := t.inicia_em;
    end loop;
  end if;
  return case when v_inicio is null then 0 else (v_atual - v_inicio) / 7 + 1 end;
end $$;
revoke all on function public.semanas_ritmo(uuid) from public, anon, authenticated;
