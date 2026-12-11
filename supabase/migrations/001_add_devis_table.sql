-- PROPOSITION (non exécutée) — table `devis` pour l'Espace Artisan.
-- La table n'existe pas dans le schéma actuel (voir supabase/README.md).
-- À relire par l'équipe avant exécution ; adapter si le côté Client a déjà
-- prévu une autre structure.

create table if not exists public.devis (
  id_devis      bigint generated always as identity primary key,
  date_creation timestamptz not null default now(),
  titre         varchar     not null,
  description   text        not null,
  prix          numeric     not null check (prix > 0),
  statut        text        not null default 'en_attente'
                check (statut in ('en_attente', 'accepte', 'refuse')),
  demande_id    bigint      not null references public.demandes (id_demande),
  artisan_id    uuid        not null references public.artisans (id),
  client_id     uuid        not null references public.clients (id)
);

create index if not exists devis_artisan_idx on public.devis (artisan_id);
create index if not exists devis_client_idx  on public.devis (client_id);

alter table public.devis enable row level security;

-- L'artisan voit, crée et modifie (tant qu'en attente) ses propres devis.
create policy "artisan lit ses devis" on public.devis
  for select using (auth.uid() = artisan_id);

create policy "artisan cree ses devis" on public.devis
  for insert with check (auth.uid() = artisan_id);

create policy "artisan modifie ses devis en attente" on public.devis
  for update using (auth.uid() = artisan_id and statut = 'en_attente')
  with check (auth.uid() = artisan_id);

-- Le client concerné peut lire ses devis et répondre (accepter / refuser).
create policy "client lit ses devis" on public.devis
  for select using (auth.uid() = client_id);

create policy "client repond a ses devis" on public.devis
  for update using (auth.uid() = client_id)
  with check (auth.uid() = client_id);
