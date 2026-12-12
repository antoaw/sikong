import 'package:flutter/material.dart';
import '../screens/glossary_screen.dart';
import '../services/help_service.dart';

/// Tombol ikon `?` standar untuk pojok atas setiap layar utama.
/// Membuka panel bantuan khusus layar tersebut (100% offline).
class HelpActionButton extends StatelessWidget {
  final String screenKey;

  const HelpActionButton({super.key, required this.screenKey});

  Future<void> _openHelpSheet(BuildContext context) async {
    final bundle = await HelpService.load();
    final data = bundle.screens[screenKey];
    if (!context.mounted || data == null) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            Row(
              children: [
                Icon(Icons.help_outline, color: Colors.green.shade800),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    data.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              data.purpose,
              style: const TextStyle(fontSize: 15, height: 1.4),
            ),
            const SizedBox(height: 14),
            const Text(
              'Langkah Pemakaian:',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...data.steps.asMap().entries.map(
                  (e) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: Colors.green.shade100,
                          child: Text(
                            '${e.key + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            e.value,
                            style: const TextStyle(fontSize: 14.5, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            if (data.tips.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.amber.shade300),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.lightbulb_outline,
                        color: Colors.orange.shade800, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Tips: ${data.tips}',
                        style: const TextStyle(fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (data.glossaryTerms.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Istilah terkait di Glosarium:',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: data.glossaryTerms
                    .map(
                      (term) => ActionChip(
                        avatar: const Icon(Icons.menu_book, size: 15),
                        label: Text(term),
                        onPressed: () {
                          Navigator.pop(ctx);
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => GlossaryScreen(initialQuery: term),
                            ),
                          );
                        },
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      tooltip: 'Bantuan layar ini',
      icon: const Icon(Icons.help_outline),
      onPressed: () => _openHelpSheet(context),
    );
  }
}
