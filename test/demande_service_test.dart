import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fix_it/models/demande.dart';
import 'package:fix_it/services/demande_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  const artisanId = 'art-123';
  const clientId = 'client-456';
  const demandeId = 42;
  late HttpServer server;
  late SupabaseClient supabase;
  late DemandeService service;
  late List<_CapturedRequest> requests;
  var updateReturnsNoRows = false;
  var currentStatus = Demande.enAttente;

  setUp(() async {
    requests = [];
    updateReturnsNoRows = false;
    currentStatus = Demande.enAttente;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final body = await utf8.decoder.bind(request).join();
      requests.add(_CapturedRequest(request.method, request.uri, body));

      request.response.headers.contentType = ContentType.json;
      if (request.uri.path == '/rest/v1/demandes' &&
          request.method == 'PATCH') {
        request.response.write(
          jsonEncode(
            updateReturnsNoRows
                ? <Object>[]
                : [
                    {
                      'id_demande': demandeId,
                      'date_demande': '2025-01-01T10:00:00Z',
                      'statut': jsonDecode(body)['statut'],
                      'description': 'Réparer une fuite',
                      'artisan_id': artisanId,
                      'client_id': clientId,
                    },
                  ],
          ),
        );
      } else if (request.uri.path == '/rest/v1/demandes' &&
          request.method == 'GET') {
        request.response.write(
          jsonEncode([
            {'statut': currentStatus},
          ]),
        );
      } else if (request.uri.path == '/rest/v1/notifications' &&
          request.method == 'GET') {
        request.response.write('[]');
      } else if (request.uri.path == '/rest/v1/notifications' &&
          request.method == 'POST') {
        request.response.statusCode = HttpStatus.created;
        request.response.write('[]');
      } else {
        request.response.statusCode = HttpStatus.notFound;
        request.response.write('{"message":"Unexpected request"}');
      }
      await request.response.close();
    });

    supabase = SupabaseClient(
      'http://${server.address.address}:${server.port}',
      'test-anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final expiry = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
    final payload = base64Url
        .encode(utf8.encode(jsonEncode({'exp': expiry, 'sub': artisanId})))
        .replaceAll('=', '');
    await supabase.auth.recoverSession(
      jsonEncode({
        'access_token': 'eyJhbGciOiJub25lIn0.$payload.signature',
        'refresh_token': 'test-refresh-token',
        'token_type': 'bearer',
        'expires_in': 3600,
        'user': {
          'id': artisanId,
          'aud': 'authenticated',
          'role': 'authenticated',
          'created_at': '2025-01-01T00:00:00Z',
          'app_metadata': <String, dynamic>{},
          'user_metadata': <String, dynamic>{},
        },
      }),
    );
    service = DemandeService(client: supabase);
  });

  tearDown(() async {
    await supabase.dispose();
    await server.close(force: true);
  });

  test(
    'updates only the artisan pending request and notifies the client',
    () async {
      final updated = await service.changerStatutParArtisan(
        idDemande: demandeId,
        statut: Demande.enCours,
      );

      expect(updated.statut, Demande.enCours);
      final update = requests.singleWhere(
        (request) => request.method == 'PATCH',
      );
      expect(update.uri.queryParameters['id_demande'], 'eq.$demandeId');
      expect(update.uri.queryParameters['artisan_id'], 'eq.$artisanId');
      expect(update.uri.queryParameters['statut'], 'eq.${Demande.enAttente}');

      await service.notifierClientDecision(updated);
      final notificationRequest = requests.singleWhere(
        (request) => request.method == 'POST',
      );
      expect(notificationRequest.uri.path, '/rest/v1/notifications');
      expect(jsonDecode(notificationRequest.body), {
        'contenu': 'Votre demande a été acceptée par l’artisan.',
        'lu': false,
        'demande_id': demandeId,
        'client_id': clientId,
      });
    },
  );

  test('explains when RLS prevents an update returning any rows', () async {
    updateReturnsNoRows = true;

    await expectLater(
      service.changerStatutParArtisan(
        idDemande: demandeId,
        statut: Demande.enCours,
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('RLS'),
        ),
      ),
    );

    expect(requests.map((request) => request.method), ['PATCH', 'GET']);
  });

  test('explains when the request is no longer pending', () async {
    updateReturnsNoRows = true;
    currentStatus = Demande.enCours;

    await expectLater(
      service.changerStatutParArtisan(
        idDemande: demandeId,
        statut: Demande.refusee,
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains(Demande.enCours),
        ),
      ),
    );

    expect(requests, hasLength(2));
  });

  test('rejects unsupported status values before writing', () async {
    await expectLater(
      service.changerStatutParArtisan(idDemande: demandeId, statut: 'accepted'),
      throwsA(isA<ArgumentError>()),
    );

    expect(requests, isEmpty);
  });
}

class _CapturedRequest {
  const _CapturedRequest(this.method, this.uri, this.body);

  final String method;
  final Uri uri;
  final String body;
}
