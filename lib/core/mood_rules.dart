import 'models.dart';

/// The five newer moods are worked out from facts a title already has: our
/// hand-set tags and bars, plus genres and keywords from TMDB / AniList.
/// Nothing is guessed, and a mood set by hand in the catalogue always counts.
Set<Mood> ruleMoods({
  required Set<Mood> moods,
  required Set<String> tags,
  required List<String> genres,
  required Map<Bar, int> maturity,
}) {
  final genre = genres.map((g) => g.toLowerCase()).toSet();
  final violence = maturity[Bar.violence] ?? 1;
  final gore = maturity[Bar.gore] ?? 1;
  final sex = maturity[Bar.sex] ?? 1;
  final dark = violence > gore ? violence : gore;
  final funny =
      tags.contains('comedy') ||
      tags.contains('dark-comedy') ||
      genre.contains('comedy');
  final psychological = tags.contains('psychological');

  // Genres arrive with the first sync; until then the hand-set mood says it.
  final animated =
      genre.contains('animation') || moods.contains(Mood.raunchyAnimation);
  final raunchy = funny && tags.contains('raunchy');

  final crime =
      genre.contains('crime') ||
      genre.contains('mystery') ||
      moods.contains(Mood.slowCrime);
  final thriller =
      genre.any((g) => g.contains('thriller') || g.contains('suspense')) ||
      tags.contains('serial-killer') ||
      (psychological && crime);

  return {
    if (raunchy && !animated) Mood.raunchyComedy,
    if (animated && funny && (raunchy || sex >= 5)) Mood.raunchyAnimation,
    // A thriller about people: ghosts, monsters and slashers are Horror.
    if (thriller &&
        !funny &&
        dark >= 5 &&
        !tags.any(_monstrous.contains) &&
        !moods.contains(Mood.darkFantasy))
      Mood.darkThriller,
    if (tags.contains('twists') && (dark >= 7 || (dark >= 5 && psychological)))
      Mood.darkestTwist,
    // Nonsense Comedy is hand-set only: no source labels it reliably.
  };
}

const _monstrous = {
  'supernatural',
  'slasher',
  'creature',
  'zombie',
  'vampire',
  'body-horror',
  'cosmic',
  'folk-horror',
};
