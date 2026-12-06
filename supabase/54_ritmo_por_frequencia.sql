-- Ritmo pela frequência de cada aluno, não por dias corridos (06/12/2026).
-- Semana = segunda a domingo, horário de São Paulo. A semana em andamento nunca conta como falta.
--   1x ou 2x+ por semana: o ritmo para depois de DUAS semanas seguidas, com aula prevista, sem vir.
--     Faltar uma semana e voltar na seguinte mantém o ritmo.
--   Quinzenal: o ritmo para se faltar à aula da sua semana e não remarcar na mesma semana.
--   Plano livre: o ritmo para depois de três semanas seguidas, com atelier aberto, sem vir.
-- Semana sem aula prevista (a semana de folga da quinzenal, recesso, aula cancelada pelo atelier)
-- não conta contra. O número é de semanas corridas desde a primeira semana com aula da sequência.

create or replace function public.semanas_ritmo(p_aluno uuid)
returns int
language plpgsql stable security definer set search_path to 'public'
as $$
declare
  v_tz constant text := 'America/Sao_Paulo';
  v_atual date := date_trunc('week', now() at time zone v_tz)::date;
  v_semana date := v_atual;
  v_primeira date; v_inicio date; v_livre boolean; v_quinz boolean; v_tol int;
  v_seguidas int := 0; v_veio boolean; v_prevista boolean;
begin
  select date_trunc('week', min(a.inicia_em at time zone v_tz))::date into v_primeira
  from public.reservas r join public.aulas a on a.id = r.aula_id
  where r.aluno_id = p_aluno and r.status in ('confirmada','presente') and not a.cancelada and a.termina_em <= now();
  if v_primeira is null then return 0; end if;

  select coalesce(plano = 'livre', false) into v_livre from public.pessoas where id = p_aluno;
  select count(*) > 0 and coalesce(bool_and(quinzenal), false) into v_quinz
  from public.matriculas where aluno_id = p_aluno and (ate is null or ate >= current_date);
  v_tol := case when v_quinz then 1 when v_livre then 3 else 2 end;

  while v_semana >= v_primeira loop
    select coalesce(bool_or(r.status in ('confirmada','presente') and a.termina_em <= now()), false),
           coalesce(bool_or(r.tipo = 'fixa'), false)
      into v_veio, v_prevista
    from public.reservas r join public.aulas a on a.id = r.aula_id
    where r.aluno_id = p_aluno and not a.cancelada
      and a.inicia_em >= (v_semana::timestamp at time zone v_tz)
      and a.inicia_em <  ((v_semana + 7)::timestamp at time zone v_tz);

    if v_livre then
      select exists(select 1 from public.aulas a where not a.cancelada
                      and a.inicia_em >= (v_semana::timestamp at time zone v_tz)
                      and a.inicia_em <  ((v_semana + 7)::timestamp at time zone v_tz))
        into v_prevista;
    end if;

    if v_veio then v_inicio := v_semana; v_seguidas := 0;
    elsif v_semana = v_atual then null;            -- semana em andamento
    elsif v_prevista then
      v_seguidas := v_seguidas + 1;
      exit when v_seguidas >= v_tol;
    end if;
    v_semana := v_semana - 7;
  end loop;

  return case when v_inicio is null then 0 else (v_atual - v_inicio) / 7 + 1 end;
end $$;
revoke all on function public.semanas_ritmo(uuid) from public, anon, authenticated;
