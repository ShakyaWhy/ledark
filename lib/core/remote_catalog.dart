import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog.dart';
import 'config.dart';

/// Keeps the catalogue fresh without an app update.
///
/// Start-up uses the newest catalogue already on the phone (downloaded or
/// bundled), so the app opens instantly and works offline. A download then
/// runs in the background; a broken or empty answer is ignored, never shown.
class RemoteCatalog {
  RemoteCatalog(this._prefs);

  final SharedPreferences _prefs;

  static const _bodyKey = 'catalog2.body'; // bump when the format changes
  static const _fetchedKey = 'catalog2.fetchedAt';

  /// The best catalogue available offline.
  Catalog cachedOr(Catalog bundled) {
    final body = _prefs.getString(_bodyKey);
    if (body == null) return bundled;
    try {
      final cached = Catalog.parse(body);
      return cached.version >= bundled.version ? cached : bundled;
    } catch (_) {
      _prefs.remove(_bodyKey); // corrupt cache: drop it
      return bundled;
    }
  }

  bool get isStale {
    final at = _prefs.getInt(_fetchedKey);
    return at == null ||
        DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(at)) >
            Config.catalogMaxAge;
  }

  /// Downloads the catalogue. Returns it only when it is newer than [current].
  Future<Catalog?> fetch(Catalog current) async {
    debugPrint('Catalogue download: start');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.postUrl(
        Uri.parse('${Config.supabaseUrl}/rest/v1/rpc/catalog_json'),
      );
      req.headers
        ..set('apikey', Config.supabasePublishableKey)
        ..contentType = ContentType.json;
      req.write('{}');
      final res = await req.close().timeout(const Duration(seconds: 20));
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) {
        debugPrint('Catalogue download: HTTP ${res.statusCode}');
        return null;
      }
      debugPrint('Catalogue download: ${body.length} chars');
      final fresh = Catalog.parse(body); // throws on a broken or empty answer
      debugPrint(
        'Catalogue download: ${fresh.works.length} titles, version ${fresh.version} (have ${current.version})',
      );
      await _prefs.setInt(_fetchedKey, DateTime.now().millisecondsSinceEpoch);
      if (fresh.version <= current.version) return null;
      await _prefs.setString(_bodyKey, body);
      return fresh;
    } catch (e) {
      debugPrint('Catalogue download failed: $e');
      return null; // offline or backend down: keep what we have
    } finally {
      client.close();
    }
  }
}
