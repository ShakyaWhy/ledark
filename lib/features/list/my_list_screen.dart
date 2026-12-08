import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';
import '../search/search_screen.dart' show WorkRow;
import '../deck/taste_dna.dart';

/// One list for all four worlds.
class MyListScreen extends StatefulWidget {
  const MyListScreen({super.key});

  @override
  State<MyListScreen> createState() => _MyListScreenState();
}

class _MyListScreenState extends State<MyListScreen> {
  ListStatus _status = ListStatus.want;
  World? _world;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final entries = s.list.entries
        .where((e) => e.value == _status)
        .map((e) => s.catalog.byId(e.key)!)
        .where((w) => _world == null || w.world == _world)
        .toList()
        .reversed
        .toList();
    int count(ListStatus st) => s.list.values.where((v) => v == st).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My List'),
        actions: [
          TextButton.icon(
            onPressed: () => TasteDnaScreen.open(context),
            icon: const Icon(Icons.fingerprint_rounded, size: 18),
            label: const Text('Your dark DNA'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<ListStatus>(
                segments: [
                  for (final st in ListStatus.values)
                    ButtonSegment(
                      value: st,
                      label: Text('${st.label} · ${count(st)}'),
                    ),
                ],
                selected: {_status},
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: Palette.blood.withValues(alpha: 0.2),
                  selectedForegroundColor: Palette.text,
                  side: const BorderSide(color: Palette.line),
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onSelectionChanged: (v) => setState(() => _status = v.first),
              ),
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              children: [
                _WorldFilter(
                  label: 'All',
                  selected: _world == null,
                  onTap: () => setState(() => _world = null),
                ),
                for (final w in World.values)
                  _WorldFilter(
                    label: w.label,
                    color: w.color,
                    selected: _world == w,
                    onTap: () =>
                        setState(() => _world = _world == w ? null : w),
                  ),
              ],
            ),
          ),
          Expanded(
            child: entries.isEmpty
                ? EmptyNote(
                    icon: Icons.bookmark_border_rounded,
                    title: s.list.isEmpty
                        ? 'Your list is empty'
                        : 'Nothing in “${_status.label}”',
                    body: s.list.isEmpty
                        ? 'Add shows, manga, books and games from any title page. They all live here together.'
                        : 'Change a title’s status from its page or with the menu on each row.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 6, 8, 24),
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final w = entries[i];
                      return Dismissible(
                        key: ValueKey(w.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 24),
                          decoration: BoxDecoration(
                            color: Palette.bloodDeep,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.delete_outline_rounded),
                        ),
                        onDismissed: (_) {
                          final was = s.statusOf(w);
                          s.setStatus(w, null);
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(
                                content: Text('Removed ${w.title}'),
                                action: SnackBarAction(
                                  label: 'Undo',
                                  onPressed: () => s.setStatus(w, was),
                                ),
                              ),
                            );
                        },
                        child: WorkRow(w, trailing: _StatusMenu(w)),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _WorldFilter extends StatelessWidget {
  const _WorldFilter({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        avatar: color == null
            ? null
            : CircleAvatar(backgroundColor: color, radius: 5),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

class _StatusMenu extends StatelessWidget {
  const _StatusMenu(this.work);
  final Work work;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    // A null menu value counts as "cancelled", so removal uses its own id.
    const remove = 'remove';
    return PopupMenuButton<String>(
      tooltip: 'Change status',
      icon: const Icon(Icons.more_vert_rounded, color: Palette.muted),
      onSelected: (v) =>
          s.setStatus(work, v == remove ? null : ListStatus.fromId(v)),
      itemBuilder: (_) => [
        for (final st in ListStatus.values)
          CheckedPopupMenuItem(
            value: st.id,
            checked: s.statusOf(work) == st,
            child: Text(st.activeLabel(work.world)),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem(value: remove, child: Text('Remove')),
      ],
    );
  }
}
