import 'package:flutter_test/flutter_test.dart' hide Evaluation;
import 'package:material_ui/material_ui.dart';

import 'package:fix_it/core/theme/app_theme.dart';
import 'package:fix_it/features/client/devis/devis_page.dart';
import 'package:fix_it/features/client/evaluations/evaluation_page.dart';
import 'package:fix_it/features/client/messages/messages_page.dart';
import 'package:fix_it/features/client/profile/profile_page.dart';
import 'package:fix_it/models/devis.dart';
import 'package:fix_it/models/evaluation.dart';
import 'package:fix_it/models/message.dart';
import 'package:fix_it/services/storage_service.dart';

void main() {
  group('Client models Supabase mapping', () {
    test('Devis parses and serializes real Supabase columns', () {
      final devis = Devis.fromJson({
        'id_devis': 42,
        'date_creation': '2026-12-10T10:30:00Z',
        'titre': 'Réparation fuite cuisine',
        'description': 'Changement siphon et joint',
        'prix': 350,
        'statut': 'en_attente',
        'demande_id': 7,
        'artisan_id': 'artisan-uuid',
        'client_id': 'client-uuid',
      });

      expect(devis.idDevis, 42);
      expect(devis.titre, 'Réparation fuite cuisine');
      expect(devis.prix, 350);
      expect(devis.statut, StatutDevis.enAttente);
      expect(devis.demandeId, 7);
      expect(devis.artisanId, 'artisan-uuid');
      expect(devis.clientId, 'client-uuid');

      final json = devis.toJson();
      expect(json['titre'], 'Réparation fuite cuisine');
      expect(json['prix'], 350);
      expect(json['statut'], 'en_attente');
      expect(json['demande_id'], 7);
      expect(json['artisan_id'], 'artisan-uuid');
      expect(json['client_id'], 'client-uuid');
    });

    test('Message parses and serializes real Supabase columns', () {
      final msg = Message.fromJson({
        'id_message': 99,
        'date_message': '2026-12-10T12:00:00Z',
        'contenu': 'Bonjour, je passe à 14h.',
        'demande_id': 7,
        'sender_id': 'user-uuid',
      });

      expect(msg.idMessage, 99);
      expect(msg.contenu, 'Bonjour, je passe à 14h.');
      expect(msg.demandeId, 7);
      expect(msg.senderId, 'user-uuid');

      final json = msg.toJson();
      expect(json['contenu'], 'Bonjour, je passe à 14h.');
      expect(json['demande_id'], 7);
      expect(json['sender_id'], 'user-uuid');
      expect(json.containsKey('lu'), isFalse);
      expect(json.containsKey('id_expediteur'), isFalse);
    });

    test('Evaluation encodes/decodes positive tags inside commentaire', () {
      final eval = Evaluation(
        note: 5,
        commentaire: 'Intervention rapide et efficace.',
        dateEvaluation: DateTime.utc(2026, 12, 10, 15, 0),
        clientId: 'client-uuid',
        artisanId: 'artisan-uuid',
        demandeId: 7,
        pointsPositifs: const ['Ponctuel', 'Travail soigné'],
      );

      final json = eval.toJson();
      expect(json['note'], 5);
      expect(json['client_id'], 'client-uuid');
      expect(json['artisan_id'], 'artisan-uuid');
      expect(json['demande_id'], 7);
      expect(json.containsKey('points_positifs'), isFalse);

      final roundTrip = Evaluation.fromJson({
        'id_evaluation': 12,
        ...json,
      });
      expect(roundTrip.pointsPositifs, ['Ponctuel', 'Travail soigné']);
      expect(roundTrip.commentaire, 'Intervention rapide et efficace.');
    });

    test('StorageService extracts bucket path from public URL', () {
      expect(
        StorageService.pathFromPublicUrl(
          'https://demo.supabase.co/storage/v1/object/public/avatars/u1/avatar.png?t=123',
        ),
        'u1/avatar.png',
      );
      expect(
        StorageService.pathFromPublicUrl('https://demo.supabase.co/other/file'),
        isNull,
      );
    });
  });

  group('Client pages without demo data', () {
    testWidgets('DevisPage requires authentication instead of showing mock data',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const DevisPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Connexion requise'), findsOneWidget);
      expect(find.text('Ahmed Bennani'), findsNothing);
    });

    testWidgets(
        'MessagesPage requires authentication instead of showing mock chats',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const MessagesPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Connexion requise'), findsOneWidget);
      expect(find.text('Ahmed Bennani'), findsNothing);
    });

    testWidgets(
        'EvaluationPage requires authentication instead of showing mock artisan',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const EvaluationPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Connexion requise'), findsOneWidget);
      expect(find.text('Ahmed Bennani'), findsNothing);
    });

    testWidgets(
        'ProfilePage requires authentication instead of showing mock profile',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ProfilePage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Connexion requise'), findsOneWidget);
      expect(find.text('Youssef Alami'), findsNothing);
    });
  });
}
