-- Medição do site: eventos anônimos (acessos, cliques, formulários, passos na Mesa)
create table if not exists public.site_events (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  event text not null check (char_length(event) between 1 and 60),
  path text check (char_length(path) <= 300),
  props jsonb not null default '{}'::jsonb check (pg_column_size(props) <= 4000),
  session_id text check (char_length(session_id) <= 64),
  referrer text check (char_length(referrer) <= 500),
  utm_source text check (char_length(utm_source) <= 100),
  utm_medium text check (char_length(utm_medium) <= 100),
  utm_campaign text check (char_length(utm_campaign) <= 100)
);
create index if not exists site_events_created_idx on public.site_events (created_at desc);
create index if not exists site_events_event_idx on public.site_events (event, created_at desc);
alter table public.site_events enable row level security;
drop policy if exists "site registra eventos" on public.site_events;
create policy "site registra eventos" on public.site_events for insert to anon, authenticated
  with check (created_at > now() - interval '5 minutes' and created_at < now() + interval '5 minutes');
grant insert on public.site_events to anon, authenticated;

-- Resumo para o painel de admin (só administradores)
create or replace function public.admin_site(dias int default 30)
returns json language plpgsql security definer set search_path = public as $$
declare desde timestamptz := now() - make_interval(days => greatest(1, least(dias, 365)));
begin
  if not public.is_admin() then raise exception 'acesso negado'; end if;
  return (
    with e as (select * from public.site_events where created_at >= desde)
    select json_build_object(
      'dias', dias,
      'eventos', (select count(*) from e),
      'sessoes', (select count(distinct session_id) from e),
      'pageviews', (select count(*) from e where event = 'page_view'),
      'diario', coalesce((select json_agg(x order by x.dia) from (
          select to_char(date_trunc('day', created_at at time zone 'America/Sao_Paulo'), 'YYYY-MM-DD') as dia,
                 count(*) filter (where event = 'page_view') as views, count(distinct session_id) as sessoes
          from e group by 1) x), '[]'::json),
      'paginas', coalesce((select json_agg(x) from (
          select path, count(*) as n, count(distinct session_id) as sessoes from e where event = 'page_view'
          group by path order by n desc limit 12) x), '[]'::json),
      'eventos_por_tipo', coalesce((select json_object_agg(event, n) from (select event, count(*) as n from e group by event) x), '{}'::json),
      'ctas', coalesce((select json_agg(x) from (
          select props->>'cta' as cta, count(*) as n, count(distinct session_id) as sessoes from e
          where event = 'cta_click' and props ? 'cta' group by 1 order by n desc limit 15) x), '[]'::json),
      'origens', coalesce((select json_agg(x) from (
          select coalesce(utm_source, nullif(split_part(split_part(referrer, '://', 2), '/', 1), ''), 'direto') as origem,
                 count(distinct session_id) as sessoes from e where event = 'page_view' group by 1 order by 2 desc limit 12) x), '[]'::json),
      'funil', json_build_object(
          'visitou', (select count(distinct session_id) from e where event = 'page_view'),
          'viu_mesa', (select count(distinct session_id) from e where event = 'page_view' and path like '/zero-to-first/toolkit%'),
          'clicou_oferta', (select count(distinct session_id) from e where event = 'cta_click' and path like '/zero-to-first/toolkit%'),
          'enviou_cadastro', (select count(distinct session_id) from e where event = 'lead_submit'),
          'cadastro_ok', (select count(distinct session_id) from e where event = 'lead_success'),
          'erro_cadastro', (select count(distinct session_id) from e where event = 'lead_error'),
          'criou_conta', (select count(distinct session_id) from e where event = 'app_signup'),
          'entrou', (select count(distinct session_id) from e where event in ('app_login', 'app_signup')),
          'criou_projeto', (select count(distinct session_id) from e where event = 'project_created'),
          'copiou_prompt', (select count(distinct session_id) from e where event in ('prompt_copied', 'prompt_opened', 'prompt_downloaded')),
          'salvou_artefato', (select count(distinct session_id) from e where event = 'artifact_saved'),
          'agendou', (select count(distinct session_id) from e where event = 'cta_click' and props->>'cta' ilike '%schedule%'),
          'pediu_mentoria', (select count(distinct session_id) from e where event = 'mentoria_requested')
      )
    )
  );
end $$;
revoke all on function public.admin_site(int) from public, anon;
grant execute on function public.admin_site(int) to authenticated;
