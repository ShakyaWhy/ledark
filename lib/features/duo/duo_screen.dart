import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/duo.dart';
import '../../core/invite.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';
import '../../widgets/poster.dart';
import '../detail/detail_screen.dart';

/// Dark Night for Two: start or join a shared deck.
class DuoScreen extends StatefulWidget {
  const DuoScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const DuoScreen()));

  @override
  State<DuoScreen> createState() => _DuoScreenState();
}

class _DuoScreenState extends State<DuoScreen> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  DuoSession? _resume;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Duo.saved().then((s) {
      if (mounted) setState(() => _resume = s);
    });
    Duo.savedName().then((n) {
      if (mounted && _name.text.isEmpty) setState(() => _name.text = n);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  /// The shared deck: Screen titles within the host's limits, best for the
  /// host first, ones streaming in their country ahead of the rest.
  List<String> _deck(AppState s) {
    final ranked = s.recommender().rank(
      s.catalog.works.where(
        (w) => w.world == World.tv && s.visible(w) && s.fresh(w),
      ),
    );
    final here = ranked.where((w) => w.offersIn(s.country).isNotEmpty);
    final rest = ranked.where((w) => w.offersIn(s.country).isEmpty);
    return [...here, ...rest].take(40).map((w) => w.id).toList();
  }

  Future<void> _run(Future<DuoSession> Function() f) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await f();
      await Duo.saveName(_name.text.trim());
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => DuoNight(session)),
      );
    } on DuoException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final name = _name.text.trim().isEmpty ? 'Me' : _name.text.trim();
    return Scaffold(
      appBar: AppBar(title: const Text('Dark Night for Two')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          const Text(
            'Swipe the same deck on two phones. You only see the titles you both kept, '
            'and nothing past either person’s comfort limits.',
            style: TextStyle(color: Palette.muted, height: 1.45),
          ),
          const SizedBox(height: 8),
          const Text(
            'No account. The night ends after 24 hours.',
            style: TextStyle(color: Palette.faint, fontSize: 12.5),
          ),
          if (_resume != null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(builder: (_) => DuoNight(_resume!)),
              ),
              icon: const Icon(Icons.history_rounded),
              label: Text('Back to night ${_resume!.code}'),
            ),
          ],
          const SizedBox(height: 20),
          TextField(
            controller: _name,
            maxLength: 24,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Your first name (shown to the other person)',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () => _run(
                    () => Duo.create(
                      name: name,
                      country: s.country.code,
                      deck: _deck(s),
                      services: s.services,
                    ),
                  ),
            icon: const Icon(Icons.nightlight_round),
            label: const Text('Start a night'),
          ),
          const SizedBox(height: 28),
          const Text(
            'GOT A CODE?',
            style: TextStyle(
              color: Palette.muted,
              fontSize: 11,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 6,
                  style: const TextStyle(
                    letterSpacing: 6,
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'ABC123',
                    counterText: '',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.tonal(
                // The theme's buttons are full-width; this one sits in a Row.
                style: FilledButton.styleFrom(minimumSize: const Size(96, 54)),
                onPressed: _busy || _code.text.trim().length != 6
                    ? null
                    : () => _run(
                        () => Duo.join(
                          code: _code.text,
                          name: name,
                          services: s.services,
                        ),
                      ),
                child: const Text('Join'),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Color(0xFFFF6B6B))),
          ],
          if (_busy) ...[
            const SizedBox(height: 16),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }
}

/// Someone's invite link was opened: one tap joins their night.
class DuoInviteScreen extends StatefulWidget {
  const DuoInviteScreen(this.code, {super.key});
  final String code;

  @override
  State<DuoInviteScreen> createState() => _DuoInviteScreenState();
}

class _DuoInviteScreenState extends State<DuoInviteScreen> {
  final _name = TextEditingController();
  bool _busy = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    _name.text = await Duo.savedName();
    final mine = await Duo.saved();
    if (!mounted) return;
    // My own link, or a night I'm already in: straight back to it.
    if (mine?.code == widget.code) return _open(mine!);
    setState(() => _busy = false);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _open(DuoSession session) {
    final state = AppScope.read(context);
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => DuoNight(session)));
    state.setInvite(null);
  }

  Future<void> _join() async {
    final s = AppScope.read(context);
    final name = _name.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await Duo.join(
        code: widget.code,
        name: name,
        services: s.services,
      );
      await Duo.saveName(name);
      // Not set up yet: assume they're where the host is until they say so.
      if (!s.onboarded) {
        final hide = s.hideMature;
        await s.setCountry(
          Country.fromCode(session.country),
          applyStrictDefault: true,
        );
        if (hide) await s.setHideMature(true);
      }
      if (mounted) _open(session);
    } on DuoException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Couldn’t reach LeDark. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          children: [
            const Wordmark(size: 26),
            const SizedBox(height: 40),
            const Align(
              alignment: Alignment.centerLeft,
              child: Icon(
                Icons.nightlight_round,
                size: 48,
                color: Palette.blood,
              ),
            ),
            const SizedBox(height: 20),
            Text('You’re invited to a dark night', style: t.headlineMedium),
            const SizedBox(height: 10),
            const Text(
              'You each swipe the same deck on your own phone. '
              'When you both want the same title, it’s a match.',
              style: TextStyle(color: Palette.muted, height: 1.45),
            ),
            const SizedBox(height: 28),
            TextField(
              controller: _name,
              maxLength: 24,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Your first name (optional, they’ll see it)',
                counterText: '',
              ),
            ),
            // Set-up comes after the night, so offer the one safety choice
            // that matters before the first card.
            if (!s.onboarded)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hide the most intense titles'),
                subtitle: const Text('Extreme violence, sex or gore'),
                value: s.hideMature,
                onChanged: s.setHideMature,
              ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _join,
              child: Text(_busy ? 'Joining…' : 'Join the night'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => s.setInvite(null),
              child: const Text('Not now'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Color(0xFFFF6B6B))),
            ],
            const SizedBox(height: 16),
            Text(
              'Night ${widget.code} · no account, ends after 24 hours',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Palette.faint, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// The shared night: swipe, watch matches arrive.
class DuoNight extends StatefulWidget {
  const DuoNight(this.session, {super.key});
  final DuoSession session;

  @override
  State<DuoNight> createState() => _DuoNightState();
}

class _DuoNightState extends State<DuoNight> {
  final _voted = <String>{};
  DuoState? _state;
  Timer? _poll;
  String? _error;
  Offset _drag = Offset.zero;

  DuoSession get _s => widget.session;

  @override
  void initState() {
    super.initState();
    _refresh();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => _refresh());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final st = await Duo.state(_s);
      if (!mounted) return;
      final firstLoad = _state == null;
      final before = _state?.matches.toSet() ?? const <String>{};
      final fresh = st.matches.where((m) => !before.contains(m)).toList();
      setState(() {
        _state = st;
        _error = null;
      });
      if (!firstLoad && fresh.isNotEmpty) {
        final w = AppScope.read(context).catalog.byId(fresh.last);
        if (w != null) {
          HapticFeedback.heavyImpact();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('It’s a match: ${w.title}'),
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 96),
            ),
          );
        }
      }
    } on DuoException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      // Network hiccup: try again on the next tick.
    }
  }

  /// Titles left for me, skipping (and quietly voting "no" on) any past my
  /// own limits: the other person's deck was built with theirs.
  List<Work> _left(AppState s) {
    final out = <Work>[];
    for (final id in _s.deck) {
      if (_voted.contains(id)) continue;
      final w = s.catalog.byId(id);
      if (w == null || !s.visible(w)) {
        _voted.add(id);
        Duo.vote(_s, id, false).ignore();
        continue;
      }
      out.add(w);
    }
    return out;
  }

  Future<void> _vote(Work w, bool keep) async {
    HapticFeedback.selectionClick();
    setState(() {
      _voted.add(w.id);
      _drag = Offset.zero;
    });
    try {
      await Duo.vote(_s, w.id, keep);
      await _refresh();
    } on DuoException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _leave() async {
    await Duo.save(null);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final st = _state;
    final other = st?.members.where((m) => m.seat != _s.seat).firstOrNull;
    final left = _left(s);
    final matches = [
      for (final id in st?.matches ?? const <String>[]) ?s.catalog.byId(id),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text('Night ${_s.code}'),
        actions: [TextButton(onPressed: _leave, child: const Text('Leave'))],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              code: _s.code,
              other: other,
              deckSize: _s.deck.length,
              matches: matches.length,
              onMatches: matches.isEmpty
                  ? null
                  : () => _showMatches(context, matches, st!),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Color(0xFFFF6B6B)),
                ),
              ),
            Expanded(
              child: left.isEmpty
                  ? _Done(
                      waiting: other == null || other.voted < _s.deck.length,
                      matches: matches,
                      onShow: matches.isEmpty
                          ? null
                          : () => _showMatches(context, matches, st!),
                    )
                  : _Card(
                      work: left.first,
                      drag: _drag,
                      onDrag: (d) => setState(() => _drag += d),
                      onEnd: () {
                        if (_drag.dx > 110) {
                          _vote(left.first, true);
                        } else if (_drag.dx < -110) {
                          _vote(left.first, false);
                        } else {
                          setState(() => _drag = Offset.zero);
                        }
                      },
                    ),
            ),
            if (left.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _vote(left.first, false),
                        icon: const Icon(Icons.close_rounded),
                        label: const Text('Not tonight'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _vote(left.first, true),
                        icon: const Icon(Icons.favorite_rounded),
                        label: const Text('I’m in'),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showMatches(BuildContext context, List<Work> matches, DuoState st) {
    final s = AppScope.read(context);
    final c = Country.fromCode(_s.country);
    final both = {for (final m in st.members) ...m.services};
    int rank(Work w) {
      final offers = w.offersIn(c);
      if (offers.any((o) => both.contains(o.provider))) return 0;
      return offers.isEmpty ? 2 : 1;
    }

    final sorted = [...matches]..sort((a, b) => rank(a).compareTo(rank(b)));
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text(
              'You both said yes',
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            const Text(
              'Ones on a service either of you has come first.',
              style: TextStyle(color: Palette.muted),
            ),
            const SizedBox(height: 12),
            for (final w in sorted)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: SizedBox(width: 44, child: Poster(w, showMeta: false)),
                title: Text(w.title),
                subtitle: Text(_where(w, c, both)),
                onTap: () => openWork(ctx, w),
              ),
            if (sorted.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Using ${s.country.label} for where to watch.',
                style: const TextStyle(color: Palette.faint, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _where(Work w, Country c, Set<String> both) {
    final offers = w.offersIn(c);
    final shared = offers.where((o) => both.contains(o.provider));
    if (shared.isNotEmpty) {
      return 'On ${shared.first.provider}, which one of you has';
    }
    if (offers.isNotEmpty) return 'On ${offers.first.provider}';
    return 'Not streaming in ${c.label} right now';
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.code,
    required this.other,
    required this.deckSize,
    required this.matches,
    required this.onMatches,
  });
  final String code;
  final DuoMember? other;
  final int deckSize;
  final int matches;
  final VoidCallback? onMatches;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: other == null
                ? FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () => Invite.share(code),
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('Send the invite link'),
                  )
                : Text(
                    '${other!.name} has swiped ${other!.voted} of $deckSize',
                    style: const TextStyle(color: Palette.muted),
                  ),
          ),
          const SizedBox(width: 12),
          ActionChip(
            avatar: const Icon(Icons.favorite_rounded, size: 16),
            label: Text('$matches'),
            onPressed: onMatches,
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.work,
    required this.drag,
    required this.onDrag,
    required this.onEnd,
  });
  final Work work;
  final Offset drag;
  final ValueChanged<Offset> onDrag;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GestureDetector(
        onPanUpdate: (d) => onDrag(Offset(d.delta.dx, 0)),
        onPanEnd: (_) => onEnd(),
        onTap: () => openWork(context, work),
        child: Transform.translate(
          offset: drag,
          child: Transform.rotate(
            angle: drag.dx / 1600,
            child: Container(
              decoration: BoxDecoration(
                color: Palette.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: drag.dx > 40
                      ? const Color(0xFF5CCB8A)
                      : drag.dx < -40
                      ? Palette.blood
                      : Palette.line,
                  width: 2,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Poster(work, big: true)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                work.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 19,
                                ),
                              ),
                            ),
                            RatingBadge(work),
                          ],
                        ),
                        Text(
                          '${work.format} · ${work.year}',
                          style: const TextStyle(
                            color: Palette.muted,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          work.vibe,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(height: 1.35),
                        ),
                        if (work.offersIn(s.country).firstOrNull
                            case final o?) ...[
                          const SizedBox(height: 6),
                          Text(
                            'On ${o.provider}',
                            style: const TextStyle(
                              color: Palette.muted,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({
    required this.waiting,
    required this.matches,
    required this.onShow,
  });
  final bool waiting;
  final List<Work> matches;
  final VoidCallback? onShow;

  @override
  Widget build(BuildContext context) {
    return EmptyNote(
      icon: matches.isEmpty
          ? Icons.hourglass_bottom_rounded
          : Icons.favorite_rounded,
      title: matches.isEmpty
          ? (waiting ? 'Your part is done' : 'No overlap this time')
          : '${matches.length} you both want',
      body: waiting
          ? 'Matches appear here as the other person swipes.'
          : matches.isEmpty
          ? 'Nothing you both kept. Start another night for a new deck.'
          : 'Pick one and press play.',
      action: onShow == null
          ? null
          : FilledButton(onPressed: onShow, child: const Text('See matches')),
    );
  }
}
