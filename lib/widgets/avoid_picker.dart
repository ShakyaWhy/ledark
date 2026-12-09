import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../core/warnings.dart';

/// "Dark, but not that": pick content to keep out entirely.
class AvoidPicker extends StatelessWidget {
  const AvoidPicker({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final counts = {for (final a in Avoid.values) a: 0};
    for (final w in s.catalog.works) {
      for (final a in avoidsIn(w)) {
        counts[a] = counts[a]! + 1;
      }
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Keep the darkness, skip what you can’t sit through. Titles that contain these are hidden everywhere in LeDark.',
            style: TextStyle(color: Palette.muted, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in Avoid.values)
                FilterChip(
                  label: Text('${a.label} · ${counts[a]}'),
                  selected: s.avoid.contains(a),
                  showCheckmark: false,
                  avatar: s.avoid.contains(a)
                      ? const Icon(Icons.block_rounded, size: 16)
                      : null,
                  onSelected: (on) => s.setAvoid(a, on),
                ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Based on LeDark’s own warnings plus TMDB keywords and AniList tags. The number is how many titles in the catalogue have it. Tags are added by people and can miss things.',
            style: TextStyle(color: Palette.faint, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }
}
