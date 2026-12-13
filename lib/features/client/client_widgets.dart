import 'package:material_ui/material_ui.dart';

import 'package:fix_it/shared/widgets/fix_it_logo.dart';
import 'package:fix_it/shared/widgets/user_avatar.dart';

/// Couleurs et composants visuels alignés sur les maquettes Fix it (docs/ui).
class FixitColors {
  const FixitColors._();

  static const Color navy = Color(0xFF1D3B5E);
  static const Color orange = Color(0xFFF26B3A);
  static const Color orangeClair = Color(0xFFFDE7DD);
  static const Color fond = Color(0xFFFAF9F8);
  static const Color bordure = Color(0xFFE8E8E8);
  static const Color gris = Color(0xFF6B7785);
  static const Color vert = Color(0xFF2E9E5B);
  static const Color rouge = Color(0xFFD64545);
  static const Color jaune = Color(0xFFD99014);
}

String formatDateHeure(DateTime d) {
  String deux(int n) => n.toString().padLeft(2, '0');
  return '${deux(d.day)}/${deux(d.month)}/${d.year} ${deux(d.hour)}:${deux(d.minute)}';
}

String formatDate(DateTime d) {
  String deux(int n) => n.toString().padLeft(2, '0');
  return '${deux(d.day)}/${deux(d.month)}/${d.year}';
}

/// En-tête de page principal (fond clair et titre navy gras, comme sur les maquettes).
class FixitHeader extends StatelessWidget {
  const FixitHeader({super.key, required this.titre, this.sousTitre});

  final String titre;
  final String? sousTitre;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const FixItLogo.appBar(
                widthFactor: 0.14,
                minWidth: 32,
                maxWidth: 44,
                maxHeight: 32,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  titre,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: FixitColors.navy,
                  ),
                ),
              ),
            ],
          ),
          if (sousTitre != null) ...[
            const SizedBox(height: 12),
            Text(
              sousTitre!,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: FixitColors.navy,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// AppBar légère pour les écrans secondaires (ex. détails d'un artisan).
AppBar fixitAppBar(String titre, {List<Widget>? actions}) {
  return AppBar(
    title: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const FixItLogo.appBar(
          widthFactor: 0.14,
          minWidth: 32,
          maxWidth: 44,
          maxHeight: 32,
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            titre,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: FixitColors.navy,
            ),
          ),
        ),
      ],
    ),
    backgroundColor: FixitColors.fond,
    foregroundColor: FixitColors.navy,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    centerTitle: false,
    actions: actions,
  );
}

class FixitButton extends StatelessWidget {
  const FixitButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.outlined = false,
    this.loading = false,
    this.couleur = FixitColors.orange,
    this.icone,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool outlined;
  final bool loading;
  final Color couleur;
  final IconData? icone;

  @override
  Widget build(BuildContext context) {
    final forme = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    final contenu = loading
        ? SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: outlined ? couleur : Colors.white,
            ),
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icone != null) ...[
                Icon(icone, size: 18),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ],
          );

    final action = loading ? null : onPressed;
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: outlined
          ? OutlinedButton(
              onPressed: action,
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: couleur,
                side: BorderSide(color: couleur.withValues(alpha: 0.45)),
                shape: forme,
              ),
              child: contenu,
            )
          : ElevatedButton(
              onPressed: action,
              style: ElevatedButton.styleFrom(
                backgroundColor: couleur,
                foregroundColor: Colors.white,
                elevation: 2,
                shadowColor: couleur.withValues(alpha: 0.35),
                shape: forme,
              ),
              child: contenu,
            ),
    );
  }
}

class FixitCard extends StatelessWidget {
  const FixitCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: FixitColors.bordure),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class SectionTitre extends StatelessWidget {
  const SectionTitre(this.texte, {super.key});
  final String texte;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 4),
      child: Text(
        texte,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: FixitColors.navy,
        ),
      ),
    );
  }
}

class InfoLigne extends StatelessWidget {
  const InfoLigne({super.key, required this.icone, required this.texte});
  final IconData icone;
  final String texte;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 17, color: FixitColors.orange),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texte,
              style: const TextStyle(color: FixitColors.gris, fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }
}

class PillMetier extends StatelessWidget {
  const PillMetier(this.texte, {super.key});
  final String texte;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: FixitColors.orangeClair,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        texte,
        style: const TextStyle(
          color: FixitColors.orange,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class AvatarArtisan extends StatelessWidget {
  const AvatarArtisan({
    super.key,
    required this.nom,
    this.photoUrl,
    this.rayon = 28,
  });

  final String nom;
  final String? photoUrl;
  final double rayon;

  @override
  Widget build(BuildContext context) {
    return ProfileAvatar(
      url: photoUrl,
      radius: rayon,
      backgroundColor: const Color(0xFFEDEDED),
      iconColor: FixitColors.gris,
    );
  }
}

class Etoiles extends StatelessWidget {
  const Etoiles(this.note, {super.key, this.taille = 16});
  final double note;
  final double taille;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            note >= i
                ? Icons.star_rounded
                : (note >= i - 0.5
                      ? Icons.star_half_rounded
                      : Icons.star_outline_rounded),
            size: taille,
            color: FixitColors.orange,
          ),
      ],
    );
  }
}

class StatutBadge extends StatelessWidget {
  const StatutBadge({super.key, required this.statut, required this.libelle});
  final String statut;
  final String libelle;

  @override
  Widget build(BuildContext context) {
    late final Color couleur;
    late final IconData? icone;
    switch (statut) {
      case 'en_cours':
        couleur = FixitColors.vert;
        icone = Icons.check_circle_rounded;
      case 'refusee':
        couleur = FixitColors.rouge;
        icone = Icons.cancel_rounded;
      case 'cloture':
        couleur = FixitColors.gris;
        icone = null;
      default:
        couleur = FixitColors.jaune;
        icone = Icons.hourglass_empty_rounded;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: couleur.withValues(alpha: 0.08),
        border: Border.all(color: couleur.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            libelle,
            style: TextStyle(
              color: couleur,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          if (icone != null) ...[
            const SizedBox(width: 4),
            Icon(icone, size: 14, color: couleur),
          ],
        ],
      ),
    );
  }
}

class ErreurVue extends StatelessWidget {
  const ErreurVue({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 46, color: FixitColors.rouge),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: FixitColors.navy),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 180,
              child: FixitButton(label: 'Réessayer', onPressed: onRetry),
            ),
          ],
        ),
      ),
    );
  }
}

class VideVue extends StatelessWidget {
  const VideVue({super.key, required this.icone, required this.message});
  final IconData icone;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 52, color: FixitColors.gris),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: FixitColors.gris, fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }
}

/// Retire le préfixe « Exception: » pour afficher un message propre.
String messageErreur(Object erreur) {
  return erreur.toString().replaceFirst('Exception: ', '');
}
