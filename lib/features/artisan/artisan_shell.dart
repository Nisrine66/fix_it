import 'package:material_ui/material_ui.dart';

import 'artisan_data.dart';
import 'calendrier/calendrier_page.dart';
import 'demandes/demandes_page.dart';
import 'devis/devis_page.dart';
import 'messages/messages_page.dart';
import 'profile/profile_page.dart';
import 'reviews/reviews_page.dart';

/// Coque de l'Espace Artisan : navigation inférieure fixe à 6 destinations.
/// Les pages sont construites à la première visite puis conservées
/// (IndexedStack) pour une navigation fluide sans tout reconstruire.
///
/// Point d'entrée à brancher dans le routage : `const ArtisanShell()`.
class ArtisanShell extends StatefulWidget {
  const ArtisanShell({super.key, this.initialIndex = 0});
  final int initialIndex;

  @override
  State<ArtisanShell> createState() => _ArtisanShellState();
}

class _ArtisanShellState extends State<ArtisanShell> {
  late int _index = widget.initialIndex;
  int _calendarRefreshToken = 0;
  late final List<bool> _visited =
      List.generate(_tabs.length, (i) => i == widget.initialIndex);

  static const _tabs = <_Tab>[
    _Tab('Demandes', Icons.assignment_outlined, Icons.assignment),
    _Tab('Reviews', Icons.star_outline, Icons.star),
    _Tab('Calendar', Icons.calendar_month_outlined, Icons.calendar_month),
    _Tab('Devis', Icons.receipt_long_outlined, Icons.receipt_long),
    _Tab('Messages', Icons.chat_bubble_outline, Icons.chat_bubble),
    _Tab('Profile', Icons.person_outline, Icons.person),
  ];

  Widget _page(int i) => switch (i) {
        0 => const DemandesPage(),
        1 => const ReviewsPage(),
        2 => CalendrierPage(key: ValueKey(_calendarRefreshToken)),
        3 => const DevisPage(),
        4 => const MessagesPage(),
        _ => const ProfilePage(),
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: IndexedStack(
        index: _index,
        children: [
          for (var i = 0; i < _tabs.length; i++)
            _visited[i] ? _page(i) : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _index,
        selectedItemColor: kOrange,
        unselectedItemColor: Colors.black45,
        selectedFontSize: 11,
        unselectedFontSize: 11,
        backgroundColor: Colors.white,
        onTap: (i) => setState(() {
          _index = i;
          _visited[i] = true;
          if (i == 2) _calendarRefreshToken++;
        }),
        items: [
          for (final t in _tabs)
            BottomNavigationBarItem(
              icon: Icon(t.icon),
              activeIcon: Icon(t.activeIcon),
              label: t.label,
            ),
        ],
      ),
    );
  }
}

class _Tab {
  const _Tab(this.label, this.icon, this.activeIcon);
  final String label;
  final IconData icon;
  final IconData activeIcon;
}
