import 'package:url_launcher/url_launcher.dart';

import 'models.dart';

/// Builds an outbound link for a provider. LeDark never hosts video or
/// chapters: it sends people to the legal source and lets them search there.
Uri providerLink(String provider, Work w, Country c) {
  final q = Uri.encodeQueryComponent(w.title);
  final raw = switch (provider) {
    'Netflix' => 'https://www.netflix.com/search?q=$q',
    'Prime Video' =>
      'https://www.primevideo.com/search/ref=atv_nb_sug?phrase=$q',
    'HBO Max' => 'https://www.hbomax.com/search?q=$q',
    'JioHotstar' => 'https://www.hotstar.com/in/explore?searchQuery=$q',
    'NOW' => 'https://www.nowtv.com/watch/search?q=$q',
    'Sky' => 'https://www.sky.com/watch/search?term=$q',
    'Crave' => 'https://www.crave.ca/en/search?q=$q',
    'OSN+' => 'https://osnplus.com/en-ae/search?q=$q',
    'Kindle' => 'https://www.${c.amazonDomain}/s?k=$q&i=digital-text',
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

/// Opens the source's own link when it has one, else a search on the provider.
Future<bool> openOffer(Offer o, Work w, Country c) {
  final direct = o.url == null ? null : Uri.tryParse(o.url!);
  final uri = direct != null && direct.scheme == 'https'
      ? direct
      : providerLink(o.provider, w, c);
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

Future<bool> openUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') return Future.value(false);
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}
