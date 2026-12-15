-- Alma · escolher se o evento avisa todos os alunos
-- "notificar" ligado: o aviso sai quando o evento fica visível. Desligado: o evento aparece no app sem aviso.
-- Ligar depois, num evento já visível, manda o aviso na hora. Cada pessoa recebe no máximo um aviso por evento (chave).

alter table public.eventos add column if not exists notificar boolean not null default true;

create or replace function public.evento_publicado_avisa() returns trigger
language plpgsql security definer set search_path = public as $$
declare p record; v_corpo text;
begin
  if not new.publicado or not new.notificar or new.inicia_em <= now() then return null; end if;
  if tg_op = 'UPDATE' and old.publicado and old.notificar then return null; end if;
  v_corpo := new.titulo || ', ' || public.quando_txt(new.inicia_em)
    || case when new.inscricoes_ate is not null then '. Inscrições até ' || to_char(new.inscricoes_ate at time zone 'America/Sao_Paulo', 'DD/MM') else '' end
    || '. Veja no app e se inscreva.';
  for p in select id from public.pessoas where vinculo in ('aluno','pausado') and acesso_app and not fantasma loop
    perform public.notificar(p.id, 'Novo evento no atelier', v_corpo, './?evento=' || new.id, 'evento:' || new.id || ':' || p.id);
  end loop;
  return null;
end $$;

drop trigger if exists evento_publicado_avisa on public.eventos;
create trigger evento_publicado_avisa after insert or update of publicado, notificar on public.eventos
for each row execute function public.evento_publicado_avisa();
