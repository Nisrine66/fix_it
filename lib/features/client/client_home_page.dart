import 'package:material_ui/material_ui.dart';

import 'package:fix_it/features/client/demandes/mes_demandes_page.dart';
import 'package:fix_it/features/client/devis/devis_page.dart';
import 'package:fix_it/features/client/messages/messages_page.dart';
import 'package:fix_it/features/client/profile/profile_page.dart';
import 'package:fix_it/features/client/recherche/recherche_page.dart';
import 'package:fix_it/features/client/reservations/reservations_page.dart';

/// Page d'accueil du client : barre de navigation vers toutes ses pages.
class ClientHomePage extends StatefulWidget {
  const ClientHomePage({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<ClientHomePage> createState() => _ClientHomePageState();
}

class _ClientHomePageState extends State<ClientHomePage> {
  static const Color _orange = Color(0xFFF26B3A);
  static const Color _orangeClair = Color(0xFFFDE7DD);
  static const Color _navy = Color(0xFF1D3B5E);

  late int _index = widget.initialIndex;

  Widget _page() {
    switch (_index) {
      case 0:
        return RecherchePage();
      case 1:
        return ReservationsPage();
      case 2:
        return MesDemandesPage();
      case 3:
        return DevisPage();
      case 4:
        return MessagesPage();
      default:
        return ProfilePage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // La page est reconstruite a chaque changement d'onglet (donnees a jour).
      body: KeyedSubtree(key: ValueKey(_index), child: _page()),
      bottomNavigationBar: NavigationBarTheme(
        data: const NavigationBarThemeData(
          labelTextStyle: WidgetStatePropertyAll(
            TextStyle(fontSize: 11, color: _navy),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          indicatorColor: _orangeClair,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.search, color: _navy),
              selectedIcon: Icon(Icons.search, color: _orange),
              label: 'Recherche',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined, color: _navy),
              selectedIcon: Icon(Icons.calendar_month, color: _orange),
              label: 'Réserv.',
            ),
            NavigationDestination(
              icon: Icon(Icons.assignment_outlined, color: _navy),
              selectedIcon: Icon(Icons.assignment, color: _orange),
              label: 'Demandes',
            ),
            NavigationDestination(
              icon: Icon(Icons.description_outlined, color: _navy),
              selectedIcon: Icon(Icons.description, color: _orange),
              label: 'Devis',
            ),
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline, color: _navy),
              selectedIcon: Icon(Icons.chat_bubble, color: _orange),
              label: 'Messages',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline, color: _navy),
              selectedIcon: Icon(Icons.person, color: _orange),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}
