import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fix_it/models/metier.dart';
import 'package:fix_it/models/reservation.dart';
import 'package:fix_it/services/demande_service.dart';

/// Présente les demandes du client comme des réservations (pas de table dédiée).
class ReservationService {
  ReservationService({DemandeService? demandes, SupabaseClient? client})
    : _demandes = demandes ?? DemandeService(client: client),
      _clientForce = client;

  final DemandeService _demandes;
  final SupabaseClient? _clientForce;

  SupabaseClient get _client {
    final force = _clientForce;
    if (force != null) return force;
    try {
      return Supabase.instance.client;
    } catch (_) {
      throw Exception('Supabase n\'est pas initialisé.');
    }
  }

  Future<List<Reservation>> listerMesReservations() async {
    try {
      final demandes = await _demandes.listerMesDemandes();
      if (demandes.isEmpty) return [];

      final artisanIds = {for (final demande in demandes) demande.artisanId}
          .toList();

      final resultats = await Future.wait<List<dynamic>>([
        _client
            .from('utilisateurs')
            .select('id, nom, ville, telephone, photo_profil')
            .inFilter('id', artisanIds),
        _client
            .from('artisan_metiers')
            .select('artisan_id, metier_id')
            .inFilter('artisan_id', artisanIds),
        _client.from('metiers').select('id_metier, nom_metier'),
      ]);

      final utilisateurs = resultats[0];
      final liens = resultats[1];
      final metiers = resultats[2];

      final nomParId = <String, String>{};
      final photoParId = <String, String?>{};
      final villeParId = <String, String?>{};
      final telParId = <String, String?>{};
      for (final ligne in utilisateurs) {
        final map = Map<String, dynamic>.from(ligne as Map);
        final id = map['id'].toString();
        final nom = (map['nom'] as String?)?.trim();
        nomParId[id] = (nom == null || nom.isEmpty) ? 'Artisan' : nom;
        final photo = (map['photo_profil'] as String?)?.trim();
        photoParId[id] = (photo == null || photo.isEmpty) ? null : photo;
        final ville = (map['ville'] as String?)?.trim();
        villeParId[id] = (ville == null || ville.isEmpty) ? null : ville;
        final tel = (map['telephone'] as String?)?.trim();
        telParId[id] = (tel == null || tel.isEmpty) ? null : tel;
      }

      final nomMetierParId = <int, String>{};
      for (final ligne in metiers) {
        final metier = Metier.fromMap(Map<String, dynamic>.from(ligne as Map));
        if (metier.nomMetier.isNotEmpty) {
          nomMetierParId[metier.idMetier] = metier.nomMetier;
        }
      }

      final metiersParArtisan = <String, List<String>>{};
      for (final ligne in liens) {
        final map = Map<String, dynamic>.from(ligne as Map);
        final artisanId = map['artisan_id'].toString();
        final nom = nomMetierParId[entierSupabase(map['metier_id'])];
        if (nom == null) continue;
        metiersParArtisan.putIfAbsent(artisanId, () => []).add(nom);
      }
      for (final noms in metiersParArtisan.values) {
        noms.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      }

      return [
        for (final demande in demandes)
          Reservation(
            demande: demande,
            nomArtisan: nomParId[demande.artisanId] ?? 'Artisan',
            photoProfil: photoParId[demande.artisanId],
            nomsMetiers: List.unmodifiable(
              metiersParArtisan[demande.artisanId] ?? const [],
            ),
            villeArtisan: villeParId[demande.artisanId],
            telephoneArtisan: telParId[demande.artisanId],
          ),
      ];
    } on PostgrestException catch (erreur) {
      throw Exception(erreur.message);
    }
  }
}
