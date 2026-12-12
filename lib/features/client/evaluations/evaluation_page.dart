import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fix_it/models/evaluation.dart';

// ─── Palette ────────────────────────────────────────────────────────────────
const Color _kBackground = Color(0xFFF7F8FA);
const Color _kBorder = Color(0xFFEAECEF);
const Color _kPrimary = Color(0xFFF26522);
const Color _kPrimaryLight = Color(0xFFFFF3EC);
const Color _kTextDark = Color(0xFF1F2933);
const Color _kTextGrey = Color(0xFF6B7280);
const Color _kFieldBg = Color(0xFFF3F4F6);
const Color _kStarOff = Color(0xFFD9DCE1);

/// Page permettant au client d'évaluer un artisan après une intervention.
class EvaluationPage extends StatefulWidget {
  final String idArtisan;
  final String nomArtisan;
  final String metier;
  final String ville;
  final String? photoArtisan; // URL ; si null → icône par défaut
  final String titreService;
  final String dateIntervention; // déjà formatée, ex. "15 mars 2025"
  final num montant;
  final int? idDemande;

  const EvaluationPage({
    super.key,
    this.idArtisan = 'artisan-test-id',
    this.nomArtisan = 'Ahmed Bennani',
    this.metier = 'Plombier',
    this.ville = 'Casablanca',
    this.photoArtisan,
    this.titreService = "Réparation fuite d'eau",
    this.dateIntervention = '15 mars 2025',
    this.montant = 350,
    this.idDemande,
  });

  @override
  State<EvaluationPage> createState() => _EvaluationPageState();
}

class _EvaluationPageState extends State<EvaluationPage> {
  static const int _maxChars = 500;

  /// Tags proposés : libellé + icône.
  static const List<_Tag> _tags = [
    _Tag('Ponctuel', Icons.access_time),
    _Tag('Travail soigné', Icons.auto_awesome),
    _Tag('Prix juste', Icons.sell_outlined),
    _Tag('Professionnel', Icons.verified_user_outlined),
    _Tag('Bonne communication', Icons.chat_bubble_outline),
    _Tag('Propre', Icons.cleaning_services_outlined),
  ];

  final TextEditingController _commentController = TextEditingController();
  final Set<String> _selectedTags = {};
  int _rating = 0;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Rafraîchit le compteur de caractères à chaque frappe.
    _commentController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  // ─── Logique ──────────────────────────────────────────────────────────────

  String get _ratingLabel {
    switch (_rating) {
      case 1:
        return 'Très insatisfait';
      case 2:
        return 'Insatisfait';
      case 3:
        return 'Correct';
      case 4:
        return 'Très satisfait !';
      case 5:
        return 'Excellent !';
      default:
        return 'Touchez une étoile pour noter';
    }
  }

  String get _prenomArtisan => widget.nomArtisan.trim().split(' ').first;

  String get _montantFormate {
    final m = widget.montant;
    return m == m.roundToDouble() ? '${m.toInt()} MAD' : '${m.toStringAsFixed(2)} MAD';
  }

  void _showSnack(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? Colors.red.shade600 : Colors.green.shade600,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _submit() async {
    if (_isLoading) return;

    // Une note est obligatoire.
    if (_rating == 0) {
      _showSnack('Veuillez sélectionner une note avant de publier.', error: true);
      return;
    }

    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) {
      _showSnack('Vous devez être connecté pour publier un avis.', error: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final evaluation = Evaluation(
        note: _rating.toDouble(),
        commentaire: _commentController.text.trim(),
        dateEvaluation: DateTime.now(),
        pointsPositifs: _selectedTags.toList(),
        idClient: userId,
        idArtisan: widget.idArtisan,
        idDemande: widget.idDemande,
      );

      await client.from('evaluations').insert(evaluation.toJson());

      if (!mounted) return;
      _showSnack('Merci ! Votre avis a été publié.');
      Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      if (!mounted) return;
      _showSnack('Erreur Supabase : ${e.message}', error: true);
    } catch (e) {
      if (!mounted) return;
      _showSnack("Une erreur est survenue. Veuillez réessayer.", error: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ─── UI ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: _kTextDark),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text(
          'Évaluer le service',
          style: TextStyle(
            color: _kTextDark,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _kBorder),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _buildSummaryCard(),
              const SizedBox(height: 16),
              _buildRatingCard(),
              const SizedBox(height: 16),
              _buildTagsCard(),
              const SizedBox(height: 16),
              _buildCommentCard(),
              const SizedBox(height: 24),
              _buildActionZone(),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  /// Carte blanche générique (bords arrondis + fine bordure).
  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kBorder),
      ),
      child: child,
    );
  }

  // Carte 1 — Résumé artisan + intervention
  Widget _buildSummaryCard() {
    final hasPhoto = widget.photoArtisan != null && widget.photoArtisan!.isNotEmpty;

    return _card(
      child: Column(
        children: [
          Row(
            children: [
              // Avatar + badge vérifié
              Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: _kFieldBg,
                    backgroundImage: hasPhoto ? NetworkImage(widget.photoArtisan!) : null,
                    child: hasPhoto
                        ? null
                        : const Icon(Icons.person, size: 36, color: _kTextGrey),
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: _kPrimary,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(Icons.check, size: 12, color: Colors.white),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.nomArtisan,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: _kTextDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${widget.metier} • ${widget.ville}',
                      style: const TextStyle(color: _kTextGrey, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _kPrimaryLight,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        widget.titreService,
                        style: const TextStyle(
                          color: _kPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: _kBorder),
          ),
          Row(
            children: [
              const Icon(Icons.calendar_today_outlined, size: 18, color: _kTextGrey),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Intervention du ${widget.dateIntervention}',
                  style: const TextStyle(color: _kTextGrey, fontSize: 14),
                ),
              ),
              Text(
                _montantFormate,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: _kTextDark,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Carte 2 — Notation par étoiles
  Widget _buildRatingCard() {
    return _card(
      child: Column(
        children: [
          const Text(
            "Comment évaluez-vous l'intervention ?",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: _kTextDark,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              final starValue = index + 1;
              final selected = starValue <= _rating;
              return GestureDetector(
                onTap: () => setState(() => _rating = starValue),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(
                    Icons.star_rounded,
                    size: 46,
                    color: selected ? _kPrimary : _kStarOff,
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),
          Text(
            _ratingLabel,
            style: TextStyle(
              color: _rating == 0 ? _kTextGrey : _kPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  // Carte 3 — Points positifs (multi-sélection)
  Widget _buildTagsCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Points positifs (optionnel)',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: _kTextDark,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _tags.map((tag) {
              final selected = _selectedTags.contains(tag.label);
              return GestureDetector(
                onTap: () => setState(() {
                  selected
                      ? _selectedTags.remove(tag.label)
                      : _selectedTags.add(tag.label);
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected ? _kPrimaryLight : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: selected ? _kPrimary : _kBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(tag.icon,
                          size: 16, color: selected ? _kPrimary : _kTextGrey),
                      const SizedBox(width: 6),
                      Text(
                        tag.label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: selected ? _kPrimary : _kTextDark,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // Carte 4 — Commentaire
  Widget _buildCommentCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Votre commentaire (optionnel)',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: _kTextDark,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _commentController,
            maxLines: 4,
            maxLength: _maxChars,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Partagez votre expérience avec $_prenomArtisan...',
              hintStyle: const TextStyle(color: _kTextGrey, fontSize: 14),
              filled: true,
              fillColor: _kFieldBg,
              counterText: '', // on affiche notre propre compteur
              contentPadding: const EdgeInsets.all(14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _kPrimary, width: 1.2),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${_commentController.text.length} / $_maxChars caractères',
              style: const TextStyle(color: _kTextGrey, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  // Zone d'action — bouton + mention
  Widget _buildActionZone() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: _isLoading ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: _kPrimary,
              disabledBackgroundColor: _kPrimary.withOpacity(0.7),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: _isLoading
                ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white,
              ),
            )
                : const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.send_rounded, size: 20),
                SizedBox(width: 10),
                Text(
                  'Publier mon avis',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          "Votre avis sera visible sur le profil de l'artisan",
          textAlign: TextAlign.center,
          style: TextStyle(color: _kTextGrey, fontSize: 12.5),
        ),
      ],
    );
  }
}

/// Petit modèle interne pour un chip "point positif".
class _Tag {
  final String label;
  final IconData icon;
  const _Tag(this.label, this.icon);
}