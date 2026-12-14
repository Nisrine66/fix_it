# Fix it


![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-3ECF8E?style=for-the-badge&logo=supabase&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-4169E1?style=for-the-badge&logo=postgresql&logoColor=white)

Application mobile **Flutter / Dart** mettant en relation des **clients (particuliers)** et des **artisans**, adossée à **Supabase** (authentification, API et base de données **PostgreSQL**).

## Architecture du projet

```text
fix_it/
├── lib/
│   ├── main.dart                     # Point d'entrée Flutter (préservé)
│   ├── app.dart                      # Configuration racine de l'application (MaterialApp, thème, routes)
│   ├── core/                         # Socle transversal de l'application
│   │   ├── config/
│   │   │   └── app_config.dart       # Variables d'environnement et configuration Supabase
│   │   ├── constants/
│   │   │   └── app_constants.dart    # Constantes globales
│   │   ├── theme/
│   │   │   └── app_theme.dart        # Thème global (couleurs, typographie, styles)
│   │   ├── routes/
│   │   │   └── app_routes.dart       # Définition centralisée des routes
│   │   ├── utils/                    # Utilitaires partagés
│   │   └── errors/                   # Gestion et types d'erreurs
│   ├── models/                       # Modèles de données Dart
│   │   ├── utilisateur.dart
│   │   ├── client.dart
│   │   ├── artisan.dart
│   │   ├── metier.dart
│   │   ├── demande.dart
│   │   ├── devis.dart
│   │   ├── message.dart
│   │   ├── evaluation.dart
│   │   └── notification.dart
│   ├── services/                     # Services d'accès aux données et API Supabase
│   │   ├── supabase_service.dart
│   │   ├── auth_service.dart
│   │   ├── storage_service.dart
│   │   ├── demande_service.dart
│   │   ├── devis_service.dart
│   │   ├── message_service.dart
│   │   └── notification_service.dart
│   ├── features/                     # Modules fonctionnels organisés par rôle
│   │   ├── auth/
│   │   │   ├── screens/
│   │   │   └── services/
│   │   ├── client/
│   │   │   ├── recherche/
│   │   │   ├── reservations/
│   │   │   ├── demandes/
│   │   │   ├── devis/
│   │   │   ├── messages/
│   │   │   ├── evaluations/
│   │   │   └── profile/
│   │   └── artisan/
│   │       ├── demandes/
│   │       ├── reviews/
│   │       ├── calendrier/
│   │       ├── devis/
│   │       ├── messages/
│   │       └── profile/
│   └── shared/                       # Éléments UI transversaux
│       ├── widgets/
│       └── components/
├── supabase/
│   ├── migrations/                   # Futurs scripts SQL versionnés
│   ├── seed.sql                      # Données initiales / de référence optionnelles
│   └── README.md                     # Documentation du schéma PostgreSQL existant
├── .env.example                      # Modèle des variables d'environnement
└── .gitignore                        # Règles d'exclusion Git (inclut .env et .env.*)
```

## Organisation du travail en équipe

Chaque membre de l'équipe peut travailler de manière isolée sur un sous-dossier de `lib/features/` (ex. `features/client/recherche/` ou `features/artisan/calendrier/`) sans modifier les dossiers des autres modules.
Les contrats transversaux (modèles dans `lib/models/`, services communs dans `lib/services/`, routes et thème dans `lib/core/`) sont centralisés pour éviter les conflits.

## Configuration de l'environnement

1. Copiez `.env.example` à la racine du projet et renommez la copie en `.env`.
2. Renseignez `SUPABASE_URL` et `SUPABASE_ANON_KEY` avec les identifiants de votre projet Supabase.
3. Vérifiez que `.env` reste ignoré par Git (déjà configuré dans `.gitignore`). Ne commitez jamais de clés secrètes ou de fichier `.env`.

## Base de données Supabase

Consultez [supabase/README.md](supabase/README.md) pour la documentation détaillée des 9 tables existantes (`utilisateurs`, `clients`, `artisans`, `metiers`, `artisan_metiers`, `demandes`, `messages`, `evaluations`, `notifications`) et les conventions pour `supabase/migrations/`.

## Lancer le projet en local

```bash
flutter pub get
flutter run
```
