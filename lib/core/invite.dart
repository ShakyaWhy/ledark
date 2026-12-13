import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';

/// Invite links for Dark Night for Two.
abstract final class Invite {
  static const _channel = MethodChannel('ledark/invite');
  static const _checkedKey = 'inviteClipboardChecked';

  /// The same letters the backend makes codes from (no 0, O, 1, I or L).
  static final _code = RegExp(r'^[A-HJKMNP-Z2-9]{6}$');
  static final _link = RegExp(r'(?:https|ledark)://\S+');

  static String link(String code) => '${Config.inviteBase}?c=$code';

  static String message(String code) =>
      'Pick something dark to watch with me tonight. '
      'Tap to join my night on LeDark (18+): ${link(code)}';

  /// The code in an invite link, alone or inside a message. Any other text,
  /// and any other site's link, gives null.
  static String? codeIn(String? text) {
    final base = Uri.parse(Config.inviteBase);
    for (final m in _link.allMatches(text ?? '')) {
      final u = Uri.tryParse(m[0]!);
      if (u == null) continue;
      final ours = u.scheme == 'ledark'
          ? u.host == 'night'
          : u.host == base.host && u.path == base.path;
      if (!ours) continue;
      final String code;
      try {
        code = (u.queryParameters['c'] ?? '').toUpperCase();
      } on FormatException {
        continue;
      } on ArgumentError {
        continue;
      }
      if (_code.hasMatch(code)) return code;
    }
    return null;
  }

  static Future<void> share(String code) async {
    try {
      await _channel.invokeMethod<void>('share', message(code));
    } on MissingPluginException {
      await Clipboard.setData(ClipboardData(text: message(code)));
    }
  }

  /// Calls [onCode] for the link that opened the app and any that follow.
  static Future<void> listen(void Function(String code) onCode) async {
    Future<void> take() async {
      final code = codeIn(await _channel.invokeMethod<String>('takeLink'));
      if (code != null) onCode(code);
    }

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'linkReady') await take();
    });
    try {
      await take();
    } on MissingPluginException {
      // Only Android opens invite links for now.
    }
  }

  /// The invite page copies its link when you tap Download, because a freshly
  /// installed app can't see which page it came from. Read once, on the very
  /// first run only; anything that isn't one of our links is ignored.
  static Future<String?> fromFirstRunClipboard() async {
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_checkedKey) ?? false) return null;
    // Android only lets the app in front read the clipboard.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    await p.setBool(_checkedKey, true);
    try {
      return codeIn((await Clipboard.getData(Clipboard.kTextPlain))?.text);
    } on PlatformException {
      return null;
    }
  }
}
