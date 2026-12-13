import 'package:material_ui/material_ui.dart';

import '../artisan_data.dart';

/// Avis clients (table `evaluations`) : note moyenne, total, cartes d'avis,
/// du plus récent au plus ancien.
class ReviewsPage extends StatelessWidget {
  const ReviewsPage({super.key});

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await db
        .from('evaluations')
        .select()
        .eq('artisan_id', requireUid())
        .order('date_evaluation', ascending: false);
    final users = await fetchUsers(rows.map((r) => r['client_id']));
    return [
      for (final r in rows)
        <String, dynamic>{...r, '_client': users[r['client_id']]}
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: artisanAppBar('Reviews'),
      body: AsyncView<List<Map<String, dynamic>>>(
        load: _load,
        isEmpty: (d) => d.isEmpty,
        emptyIcon: Icons.star_outline,
        emptyText: 'Aucun avis pour le moment',
        builder: (context, reviews, _) {
          final notes = reviews
              .map((r) => (r['note'] as num?)?.toDouble() ?? 0)
              .toList();
          final avg = notes.reduce((a, b) => a + b) / notes.length;
          return ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: reviews.length + 1,
            itemBuilder: (_, i) => i == 0
                ? _Summary(average: avg, total: reviews.length)
                : _ReviewCard(review: reviews[i - 1]),
          );
        },
      ),
    );
  }
}

class StarRow extends StatelessWidget {
  const StarRow(this.rating, {super.key, this.size = 18, this.color = kOrange});
  final double rating;
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 1; i <= 5; i++)
        Icon(
          rating >= i
              ? Icons.star
              : (rating >= i - 0.5 ? Icons.star_half : Icons.star_border),
          color: color,
          size: size,
        ),
    ]);
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.average, required this.total});
  final double average;
  final int total;
  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 16),
      color: kOrange,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(children: [
          Text(average.toStringAsFixed(1),
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 44,
                  fontWeight: FontWeight.bold)),
          const SizedBox(width: 16),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            StarRow(average, size: 22, color: Colors.white),
            const SizedBox(height: 4),
            Text('$total avis',
                style: const TextStyle(color: Colors.white, fontSize: 14)),
          ]),
        ]),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});
  final Map<String, dynamic> review;
  @override
  Widget build(BuildContext context) {
    final client = review['_client'] as Map<String, dynamic>?;
    final comment = review['commentaire']?.toString() ?? '';
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            UserAvatar(
                url: client?['photo_profil'] as String?,
                name: userName(client)),
            const SizedBox(width: 12),
            Expanded(
              child:
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(userName(client),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15)),
                Text(fmtDate(review['date_evaluation']),
                    style:
                        const TextStyle(color: Colors.black54, fontSize: 12)),
              ]),
            ),
            StarRow((review['note'] as num?)?.toDouble() ?? 0),
          ]),
          if (comment.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(comment),
          ],
        ]),
      ),
    );
  }
}
