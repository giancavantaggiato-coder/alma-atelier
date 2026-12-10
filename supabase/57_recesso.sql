-- Alma · recesso do atelier
-- Período em que o atelier fecha (ex.: fim de ano). Aparece para todos no app: no Hoje e no calendário.
-- As aulas do período são canceladas sem gerar reposição (o recesso já é previsto e a mensalidade segue normal)
-- e sem a notificação de "aula cancelada". Reposição marcada para um dia de recesso devolve o crédito.

create table if not exists public.recessos (
  id        uuid primary key default gen_random_uuid(),
  inicio    date not null,
  fim       date not null,
  titulo    text not null default 'Recesso de fim de ano',
  criado_em timestamptz not null default now(),
  check (fim >= inicio)
);
alter table public.recessos enable row level security;
drop policy if exists recessos_ler on public.recessos;
create policy recessos_ler on public.recessos for select to authenticated using (true);
grant select on public.recessos to authenticated;

create or replace function public.em_recesso(p_quando timestamptz) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.recessos r
                  where (p_quando at time zone 'America/Sao_Paulo')::date between r.inicio and r.fim)
$$;

-- aula cancelada pelo atelier: avisa quem estava nela (no recesso não avisa: o aviso é o próprio recesso no app)
create or replace function public.reservas_avisos() returns trigger
language plpgsql security definer set search_path = public as $$
declare a public.aulas;
begin
  if new.status = 'aula_cancelada' and old.status is distinct from 'aula_cancelada' then
    select * into a from public.aulas where id = new.aula_id;
    if a.inicia_em > now() and not public.em_recesso(a.inicia_em) then
      perform public.notificar(new.aluno_id, 'Aula cancelada',
        'A aula de ' || public.quando_txt(a.inicia_em) || ' foi cancelada pelo atelier. Sua reposição já está disponível no app.',
        './?ir=agenda', 'cancelada:' || new.id);
    end if;
  end if;
  return null;
end $$;

-- fecha as aulas do recesso
create or replace function public.aplicar_recesso(p_recesso uuid)
returns int language plpgsql security definer set search_path = public as $$
declare rc public.recessos; r record; n int := 0;
begin
  if auth.uid() is not null then perform public.exigir_equipe(); end if;
  select * into rc from public.recessos where id = p_recesso;
  if not found then raise exception 'Recesso não encontrado'; end if;
  update public.aulas set cancelada = true, motivo_cancelamento = rc.titulo
   where not cancelada and inicia_em > now()
     and (inicia_em at time zone 'America/Sao_Paulo')::date between rc.inicio and rc.fim;
  -- lista de espera desses dias sai antes, para ninguém receber aviso de vaga aberta
  delete from public.lista_espera le using public.aulas a
   where le.aula_id = a.id and a.cancelada
     and (a.inicia_em at time zone 'America/Sao_Paulo')::date between rc.inicio and rc.fim;
  for r in select rs.* from public.reservas rs join public.aulas a on a.id = rs.aula_id
            where rs.status = 'confirmada' and a.cancelada and a.inicia_em > now()
              and (a.inicia_em at time zone 'America/Sao_Paulo')::date between rc.inicio and rc.fim loop
    update public.reservas set status = 'aula_cancelada', atualizado_em = now() where id = r.id;
    if r.tipo = 'reposicao' then
      update public.creditos set usado_em_reserva_id = null where usado_em_reserva_id = r.id;
    end if;
    n := n + 1;
  end loop;
  return n;
end $$;
revoke execute on function public.aplicar_recesso(uuid) from public, anon;

-- aulas novas que caírem no recesso já nascem canceladas
create or replace function public.aulas_recesso_nova() returns trigger
language plpgsql security definer set search_path = public as $$
declare t text;
begin
  select titulo into t from public.recessos
   where (new.inicia_em at time zone 'America/Sao_Paulo')::date between inicio and fim limit 1;
  if t is not null then new.cancelada := true; new.motivo_cancelamento := t; end if;
  return new;
end $$;
drop trigger if exists aulas_recesso_nova on public.aulas;
create trigger aulas_recesso_nova before insert on public.aulas
  for each row execute function public.aulas_recesso_nova();

-- recesso de fim de ano 2026/2027: de 20/12 a 05/01, aulas voltam na quarta 06/01 (ajustado depois no banco)
insert into public.recessos (inicio, fim, titulo)
select '2026-12-20', '2027-01-05', 'Recesso de fim de ano'
 where not exists (select 1 from public.recessos where inicio = '2026-12-20');
select public.aplicar_recesso(id) from public.recessos where inicio = '2026-12-20';
