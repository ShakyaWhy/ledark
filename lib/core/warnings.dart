import 'models.dart';

/// Things people want to stay away from even when they want something dark.
/// A title counts as containing one when LeDark's own warnings say so, or
/// when TMDB keywords / AniList tags (synced as `extra.warn`) do. Tags are
/// crowd-edited, so a missing tag is not a promise.
enum Avoid {
  sexualViolence(
    'sexual_violence',
    'Sexual violence',
    r'sexual (violence|assault|abuse)|\brape|non-?consen|molest',
  ),
  childHarm(
    'child_harm',
    'Harm to children',
    r'child(ren)? (death|abuse|sexual abuse|endangerment|trafficking|murder|harm|killer)|death of (a )?child|infanticide|paedophil|pedophil',
  ),
  animalHarm(
    'animal_harm',
    'Animal harm or death',
    r'animal (death|harm|cruelty|abuse|killing)|killing (an )?animal|death of (a |his |her )?(dog|pet|cat|horse)|dog (dies|killed)|dead dog',
  ),
  suicide(
    'suicide',
    'Suicide & self-harm',
    r'suicid|self[- ]?harm|self[- ]?mutilat',
  ),
  torture('torture', 'Torture', r'tortur'),
  cannibalism('cannibalism', 'Cannibalism', r'cannibal'),
  incest('incest', 'Incest', r'incest'),
  domesticAbuse(
    'domestic_abuse',
    'Domestic abuse',
    r'domestic (abuse|violence)|spousal abuse|emotional abuse|abusive (relationship|husband|wife|parent|father|mother)',
  ),
  drugs(
    'drugs',
    'Drug & alcohol addiction',
    r'drug (use|abuse|addiction)|addict|heroin|overdose|alcoholi',
  ),
  pregnancyLoss(
    'pregnancy_loss',
    'Pregnancy loss',
    r'miscarriage|stillbirth|pregnancy loss|forced abortion',
  );

  const Avoid(this.id, this.label, this._pattern);
  final String id;
  final String label;
  final String _pattern;

  RegExp get _re => _res[index];
  static final _res = [
    for (final a in Avoid.values) RegExp(a._pattern, caseSensitive: false),
  ];

  static Avoid? tryId(String id) {
    for (final a in values) {
      if (a.id == id) return a;
    }
    return null;
  }
}

/// Where a match came from, for showing the evidence.
typedef AvoidHit = ({Avoid avoid, String term, String source});

final _hits = Expando<List<AvoidHit>>();

/// Every warning group [w] touches, with the words that put it there.
List<AvoidHit> avoidHits(Work w) => _hits[w] ??= _compute(w);

Set<Avoid> avoidsIn(Work w) => {for (final h in avoidHits(w)) h.avoid};

List<AvoidHit> _compute(Work w) {
  final out = <AvoidHit>[];
  final seen = <String>{};
  void scan(String term, String source) {
    for (final a in Avoid.values) {
      if (a._re.hasMatch(term) && seen.add('${a.id}|${term.toLowerCase()}')) {
        out.add((avoid: a, term: term, source: source));
      }
    }
  }

  for (final t in w.triggers) {
    scan(t, 'LeDark');
  }
  final synced = w.details?.extra['warn'];
  if (synced is List) {
    for (final t in synced) {
      if (t is String) scan(t, w.details!.sourceLabel);
    }
  }
  return out;
}
