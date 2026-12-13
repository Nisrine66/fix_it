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
  static const Color _orange = Color(0xFFFF7A00);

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
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _index,
        selectedItemColor: _orange,
        unselectedItemColor: Colors.black45,
        selectedFontSize: 11,
        unselectedFontSize: 11,
        backgroundColor: Colors.white,
        onTap: (i) => setState(() => _index = i),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.search),
            activeIcon: Icon(Icons.search),
            label: 'Recherche',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month_outlined),
            activeIcon: Icon(Icons.calendar_month),
            label: 'Réserv.',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment_outlined),
            activeIcon: Icon(Icons.assignment),
            label: 'Demandes',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.description_outlined),
            activeIcon: Icon(Icons.description),
            label: 'Devis',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.chat_bubble_outline),
            activeIcon: Icon(Icons.chat_bubble),
            label: 'Messages',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
