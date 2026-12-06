-- Aniversários no calendário do atelier (06/12/2026).
-- Guarda só o dia e o mês (sem ano): é o que aparece para todos.
-- Equipe usa o cadastro ligado em equipe.pessoa_id.

alter table public.pessoas add column if not exists aniversario_dia smallint;
alter table public.pessoas add column if not exists aniversario_mes smallint;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'pessoas_aniversario_ok') then
    alter table public.pessoas add constraint pessoas_aniversario_ok check (
      (aniversario_dia is null and aniversario_mes is null)
      or (aniversario_mes between 1 and 12 and aniversario_dia between 1 and
          extract(day from (make_date(2000, aniversario_mes, 1) + interval '1 month - 1 day'))::int)
    );
  end if;
end $$;

-- quem a pessoa logada é, para gravar o próprio aniversário
create or replace function public.meu_cadastro_aniversario()
returns uuid
language sql stable security definer set search_path to 'public'
as $$
  select coalesce(
    case when public.sou_equipe() and not public.vendo_como_aluno()
         then (select pessoa_id from public.equipe where auth_user_id = auth.uid()) end,
    public.meu_inscrito_id()
  )
$$;
revoke all on function public.meu_cadastro_aniversario() from public, anon, authenticated;

create or replace function public.definir_aniversario(p_dia int, p_mes int)
returns void
language plpgsql security definer set search_path to 'public'
as $$
declare v_id uuid := public.meu_cadastro_aniversario();
begin
  if v_id is null then raise exception 'Cadastro não encontrado.'; end if;
  if (p_dia is null) <> (p_mes is null) then raise exception 'Informe o dia e o mês.'; end if;
  update public.pessoas set aniversario_dia = p_dia, aniversario_mes = p_mes where id = v_id;
end $$;
revoke all on function public.definir_aniversario(int, int) from public, anon;
grant execute on function public.definir_aniversario(int, int) to authenticated, service_role;

create or replace function public.meu_aniversario()
returns table(dia int, mes int)
language sql stable security definer set search_path to 'public'
as $$
  select aniversario_dia::int, aniversario_mes::int from public.pessoas where id = public.meu_cadastro_aniversario()
$$;
revoke all on function public.meu_aniversario() from public, anon;
grant execute on function public.meu_aniversario() to authenticated, service_role;

-- aniversários de alunos, alunos suspensos e equipe (só primeiro nome, dia e mês)
create or replace function public.aniversarios()
returns table(id uuid, nome text, avatar_url text, dia int, mes int, sou_eu boolean)
language sql stable security definer set search_path to 'public'
as $$
  select p.id, public.nome_curto(p),
         coalesce(p.avatar_url, (select e.avatar_url from public.equipe e where e.pessoa_id = p.id limit 1)),
         p.aniversario_dia::int, p.aniversario_mes::int,
         p.id = public.meu_cadastro_aniversario()
    from public.pessoas p
   where p.aniversario_dia is not null
     and (public.meu_inscrito_id() is not null or public.sou_equipe())
     and (not p.fantasma or p.id = public.meu_cadastro_aniversario())
     and (p.vinculo in ('aluno','pausado') or exists (select 1 from public.equipe e where e.pessoa_id = p.id))
$$;
revoke all on function public.aniversarios() from public, anon;
grant execute on function public.aniversarios() to authenticated, service_role;
