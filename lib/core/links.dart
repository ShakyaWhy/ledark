import 'package:url_launcher/url_launcher.dart';

import 'models.dart';

/// Builds an outbound link for a provider. LeDark never hosts video or
/// chapters: it sends people to the legal source and lets them search there.
Uri providerLink(
  String provider,
  Work w,
  Country c, {
  Map<String, dynamic> config = const {},
}) {
  final q = Uri.encodeQueryComponent(w.title);
  final raw = switch (provider) {
    'Netflix' => 'https://www.netflix.com/search?q=$q',
    'Prime Video' =>
      'https://www.primevideo.com/search/ref=atv_nb_sug?phrase=$q',
    'Apple TV' || 'Apple TV+' => 'https://tv.apple.com/search?term=$q',
    'YouTube' => 'https://www.youtube.com/results?search_query=$q',
    'Google Play' => 'https://play.google.com/store/search?q=$q&c=movies',
    'HBO Max' => 'https://play.hbomax.com/search?q=$q',
    'Disney+' => 'https://www.disneyplus.com/search?q=$q',
    'Hulu' => 'https://www.hulu.com/search?q=$q',
    'Paramount+' ||
    'Paramount Plus Premium' => 'https://www.paramountplus.com/search/?q=$q',
    'Peacock' => 'https://www.peacocktv.com/search?q=$q',
    'JioHotstar' => 'https://www.hotstar.com/in/explore?searchQuery=$q',
    'Zee5' => 'https://www.zee5.com/search?q=$q',
    'Shudder' => 'https://www.shudder.com/search?q=$q',
    'MUBI' => 'https://mubi.com/en/search/films?query=$q',
    'Tubi' || 'Tubi TV' => 'https://tubitv.com/search/$q',
    'Plex' => 'https://watch.plex.tv/search?q=$q',
    'Pluto TV' => 'https://pluto.tv/search/details?query=$q',
    'Crunchyroll' => 'https://www.crunchyroll.com/search?q=$q',
    'Rakuten Viki' => 'https://www.viki.com/search?q=$q',
    'BBC iPlayer' => 'https://www.bbc.co.uk/iplayer/search?q=$q',
    'Channel 4' => 'https://www.channel4.com/search?q=$q',
    'BritBox' => 'https://www.britbox.com/search?q=$q',
    'Criterion Channel' => 'https://www.criterionchannel.com/search?q=$q',
    'Fandango At Home' =>
      'https://athome.fandango.com/content/browse/search?searchString=$q',
    'NOW' => 'https://www.nowtv.com/watch/search?q=$q',
    'Sky' => 'https://www.sky.com/watch/search?term=$q',
    'Crave' => 'https://www.crave.ca/en/search?q=$q',
    'OSN+' => 'https://osnplus.com/en-ae/search?q=$q',
    'Kindle' =>
      'https://www.${c.amazonDomain}/s?k=$q&i=digital-text${_amazonTag(config, c)}',
    'Audible' => 'https://www.audible.com/search?keywords=$q',
    'Apple Books' =>
      'https://www.google.com/search?q=$q+site%3Abooks.apple.com',
    'VIZ Manga' => 'https://www.viz.com/search?search=$q',
    'K MANGA' => 'https://kmanga.kodansha.com/search?keyword=$q',
    'WEBTOON' => 'https://www.webtoons.com/en/search?keyword=$q',
    'Tapas' => 'https://tapas.io/search?t=COMICS&q=$q',
    'BookWalker' => 'https://global.bookwalker.jp/search/?word=$q',
    'Dark Horse Digital' => 'https://digital.darkhorse.com/search/?q=$q',
    'Steam' => 'https://store.steampowered.com/search/?term=$q',
    'PlayStation Store' => 'https://store.playstation.com/search/$q',
    'Xbox' => 'https://www.xbox.com/en-US/Search/Results?q=$q',
    'GOG' => 'https://www.gog.com/en/games?query=$q',
    'Epic Games Store' => 'https://store.epicgames.com/browse?q=$q',
    _ =>
      'https://www.google.com/search?q=$q+${Uri.encodeQueryComponent(provider)}',
  };
  return Uri.parse(raw);
}

/// Opens the provider's own app when it is installed, else its website.
/// Uses the source's link when it goes straight to the provider (e.g.
/// AniList's reading links), else a search for the title on the provider.
Future<bool> openOffer(
  Offer o,
  Work w,
  Country c, {
  Map<String, dynamic> config = const {},
}) async {
  final direct = o.url == null ? null : Uri.tryParse(o.url!);
  final web =
      direct != null && direct.scheme == 'https' && !_isAggregator(direct)
      ? direct
      : providerLink(o.provider, w, c, config: config);
  final app = direct == null ? _appLink(o.provider, w) ?? web : web;
  try {
    // Only succeeds when a non-browser app (Netflix, Prime Video,
    // JioHotstar…) claims the link, so there is no "open with" prompt.
    if (await launchUrl(app, mode: LaunchMode.externalNonBrowserApplication)) {
      return true;
    }
  } catch (_) {
    // No app for it: fall through to the browser.
  }
  return launchUrl(web, mode: LaunchMode.externalApplication);
}

/// Links some apps claim where their website's search link is not.
Uri? _appLink(String provider, Work w) {
  final q = Uri.encodeQueryComponent(w.title);
  return switch (provider) {
    'Prime Video' => Uri.parse('https://app.primevideo.com/search?phrase=$q'),
    _ => null,
  };
}

/// TMDB's watch page only forwards to JustWatch; people want the service.
bool _isAggregator(Uri u) =>
    u.host.endsWith('themoviedb.org') || u.host.endsWith('justwatch.com');

Future<bool> openUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') return Future.value(false);
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Amazon Associates tag for [c], set in the backend's app_config
/// ("amazon_tags": {"IN": "...", "US": "..."}). Empty until you have one.
String _amazonTag(Map<String, dynamic> config, Country c) {
  final tags = config['amazon_tags'];
  final tag = tags is Map ? tags[c.code] : null;
  return tag is String && tag.isNotEmpty
      ? '&tag=${Uri.encodeQueryComponent(tag)}'
      : '';
}

/// A free-trial link for [provider] in [c], if one is configured
/// ("trials": {"Prime Video": {"IN": "https://..."}}).
String? trialLink(Map<String, dynamic> config, String provider, Country c) {
  final trials = config['trials'];
  final byCountry = trials is Map ? trials[provider] : null;
  final url = byCountry is Map ? byCountry[c.code] : null;
  return url is String && url.startsWith('https://') ? url : null;
}
