# Supabase — Base de données Fix it

Ce dossier centralise la documentation et les futurs scripts SQL versionnés pour le projet Supabase **Fix it** (PostgreSQL 17, région `eu-central-1`).

> **Important :** La base de données existante n'a pas été modifiée lors de l'initialisation de cette architecture. Aucune requête SQL n'a été exécutée.

## Structure du dossier

- `migrations/` : répertoire destiné aux futurs scripts SQL de migration (ex. `001_add_devis_table.sql`, politiques RLS, index, fonctions).
- `seed.sql` : script SQL optionnel pour les données de test ou de référence (ex. liste initiale des métiers).

## Schéma existant (9 tables dans `public`, RLS activé)

1. **`utilisateurs`**
   - `id` (`uuid`, PK, FK → `auth.users.id`)
   - `nom` (`varchar`)
   - `role` (`user_role` enum : `client`, `artisan`)
   - `ville` (`varchar`, nullable)
   - `cin` (`varchar`, nullable, unique)
   - `telephone` (`varchar`, nullable)
   - `sexe` (`varchar`, nullable)
   - `photo_profil` (`text`, nullable)

2. **`clients`**
   - `id` (`uuid`, PK, FK → `public.utilisateurs.id`)
   - `code_postal` (`varchar`, nullable)

3. **`artisans`**
   - `id` (`uuid`, PK, FK → `public.utilisateurs.id`)
   - `description` (`text`, nullable)
   - `localisation` (`text`, nullable)
   - `disponibilite` (`bool`, défaut `true`)

4. **`metiers`**
   - `id_metier` (`int8` identity, PK)
   - `nom_metier` (`varchar`, unique)

5. **`artisan_metiers`**
   - `artisan_id` (`uuid`, PK, FK → `public.artisans.id`)
   - `metier_id` (`int8`, PK, FK → `public.metiers.id_metier`)

6. **`demandes`**
   - `id_demande` (`int8` identity, PK)
   - `date_demande` (`timestamptz`, défaut `now()`)
   - `statut` (`demande_statut` enum : `en_attente`, `en_cours`, `cloture`, `refusee`, défaut `'en_attente'`)
   - `description` (`text`)
   - `artisan_id` (`uuid`, FK → `public.artisans.id`)
   - `client_id` (`uuid`, FK → `public.clients.id`)

7. **`messages`**
   - `id_message` (`int8` identity, PK)
   - `date_message` (`timestamptz`, défaut `now()`)
   - `contenu` (`text`)
   - `demande_id` (`int8`, FK → `public.demandes.id_demande`)
   - `sender_id` (`uuid`, FK → `public.utilisateurs.id`)

8. **`evaluations`**
   - `id_evaluation` (`int8` identity, PK)
   - `note` (`numeric`, contrainte `0 <= note <= 5`)
   - `commentaire` (`text`, nullable)
   - `date_evaluation` (`timestamptz`, défaut `now()`)
   - `client_id` (`uuid`, FK → `public.clients.id`)
   - `artisan_id` (`uuid`, FK → `public.artisans.id`)
   - `demande_id` (`int8`, unique, FK → `public.demandes.id_demande`)

9. **`notifications`**
   - `id_notification` (`int8` identity, PK)
   - `contenu` (`text`)
   - `date_envoi` (`timestamptz`, défaut `now()`)
   - `lu` (`bool`, défaut `false`)
   - `demande_id` (`int8`, FK → `public.demandes.id_demande`)
   - `artisan_id` (`uuid`, nullable, FK → `public.artisans.id`)
   - `client_id` (`uuid`, nullable, FK → `public.clients.id`)

> **Note :** Les dossiers et fichiers Flutter prévoient également la gestion des **devis** (`lib/models/devis.dart`, `lib/services/devis_service.dart`, `features/*/devis/`). Si une table `devis` doit être ajoutée ultérieurement, versionnez son script de création dans `supabase/migrations/`.
