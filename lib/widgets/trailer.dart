import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../core/config.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'bits.dart';

/// A YouTube trailer as TMDB lists it: the video id and its upload resolution.
class Trailer {
  const Trailer(this.key, {this.size, this.name});
  final String key;

  /// Upload resolution in lines (1080, 2160...). From TMDB, not guessed.
  final int? size;
  final String? name;

  bool get isHd => (size ?? 0) >= 720;
  String get quality => switch (size ?? 0) {
    >= 2160 => '4K',
    >= 1080 => 'HD 1080p',
    >= 720 => 'HD 720p',
    _ => '',
  };

  String get watchUrl => 'https://www.youtube.com/watch?v=$key';

  /// YouTube's largest thumbnail; older uploads only have the smaller one.
  String get thumbnail => 'https://i.ytimg.com/vi/$key/maxresdefault.jpg';
  String get thumbnailFallback => 'https://i.ytimg.com/vi/$key/hqdefault.jpg';

  static Trailer? of(Work w) {
    final t = w.details?.extra['trailer'];
    if (t is Map && t['key'] is String) {
      return Trailer(
        t['key'] as String,
        size: (t['size'] as num?)?.toInt(),
        name: t['name'] as String?,
      );
    }
    // Older synced data: only the watch URL.
    final url = w.details?.trailer;
    final key = url == null ? null : Uri.tryParse(url)?.queryParameters['v'];
    return key == null ? null : Trailer(key);
  }
}

/// The official YouTube embed, in a web view. YouTube picks the stream
/// quality itself; we ask for HD and choose HD uploads, but cannot force it.
class YouTubePlayer extends StatefulWidget {
  const YouTubePlayer(
    this.trailer, {
    super.key,
    this.autoplay = true,
    this.muted = false,
  });
  final Trailer trailer;
  final bool autoplay;

  /// Muted autoplay, for the reveal: web views only autoplay silently.
  final bool muted;

  @override
  State<YouTubePlayer> createState() => _YouTubePlayerState();
}

class _YouTubePlayerState extends State<YouTubePlayer> {
  late final WebViewController _web;

  // The embed needs a page origin, else YouTube refuses to play (error 153).
  // We use our own backend address as that origin.
  static final _origin = Config.supabaseUrl;

  @override
  void initState() {
    super.initState();
    final params = WebViewPlatform.instance is WebKitWebViewPlatform
        ? WebKitWebViewControllerCreationParams(
            allowsInlineMediaPlayback: true,
            mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
          )
        : const PlatformWebViewControllerCreationParams();
    _web = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (r) {
            // Taps on the YouTube logo or title open the YouTube app instead
            // of replacing our player page.
            if (r.isMainFrame && !r.url.startsWith(_origin)) {
              openUrl(r.url);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
    final platform = _web.platform;
    if (platform is AndroidWebViewController) {
      platform.setMediaPlaybackRequiresUserGesture(false);
    }
    _web.loadHtmlString(_html(), baseUrl: '$_origin/');
  }

  String _html() {
    final k = Uri.encodeComponent(widget.trailer.key);
    final q =
        'autoplay=${widget.autoplay ? 1 : 0}&mute=${widget.muted ? 1 : 0}&playsinline=1&rel=0&modestbranding=1'
        '&fs=0&vq=hd1080&enablejsapi=1&origin=${Uri.encodeComponent(_origin)}';
    return '''<!DOCTYPE html><html><head>
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>html,body{margin:0;height:100%;background:#000;overflow:hidden}
iframe{position:absolute;top:0;left:0;width:100%;height:100%;border:0}</style>
</head><body>
<iframe src="https://www.youtube.com/embed/$k?$q"
  allow="autoplay; encrypted-media; picture-in-picture"
  referrerpolicy="strict-origin-when-cross-origin" allowfullscreen></iframe>
</body></html>''';
  }

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _web);
}

/// HD thumbnail with a play button. Falls back to the smaller thumbnail.
class TrailerThumb extends StatelessWidget {
  const TrailerThumb(this.trailer, {super.key, this.radius = 16});
  final Trailer trailer;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              trailer.thumbnail,
              fit: BoxFit.cover,
              // maxresdefault is a 120px grey placeholder when missing.
              frameBuilder: (_, child, frame, _) => frame == null
                  ? const ColoredBox(color: Palette.raised)
                  : child,
              errorBuilder: (_, _, _) => Image.network(
                trailer.thumbnailFallback,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const ColoredBox(color: Palette.raised),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x33000000), Color(0x99000000)],
                ),
              ),
            ),
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Palette.blood.withValues(alpha: 0.92),
                  shape: BoxShape.circle,
                  boxShadow: const [
                    BoxShadow(color: Color(0x66000000), blurRadius: 16),
                  ],
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  size: 40,
                  color: Colors.white,
                ),
              ),
            ),
            if (trailer.quality.isNotEmpty)
              Positioned(
                right: 10,
                top: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    trailer.quality,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen trailer page.
class TrailerPage extends StatelessWidget {
  const TrailerPage(this.work, this.trailer, {super.key});
  final Work work;
  final Trailer trailer;

  static Future<void> open(BuildContext context, Work w) async {
    final t = Trailer.of(w);
    if (t == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => TrailerPage(w, t),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        leading: const CloseButton(),
        title: Text(work.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            AspectRatio(aspectRatio: 16 / 9, child: YouTubePlayer(trailer)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  RatingBadge(work),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      [
                        trailer.name ?? 'Trailer',
                        if (trailer.quality.isNotEmpty) trailer.quality,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Palette.muted),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: OutlinedButton.icon(
                onPressed: () => openUrl(trailer.watchUrl),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Open in YouTube'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
