import 'dart:convert';
import 'dart:io';

import 'config.dart';

/// Sends a search that found nothing to the backend: just the words, no
/// account, no device id. Used to decide what to add to the catalogue next.
class MissReporter {
  final _sent = <String>{};

  Future<void> report(String query) async {
    final q = query.trim().toLowerCase();
    if (q.length < 3 || q.length > 100 || !_sent.add(q)) return;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.postUrl(
        Uri.parse('${Config.supabaseUrl}/rest/v1/search_misses'),
      );
      req.headers
        ..set('apikey', Config.supabasePublishableKey)
        ..set('Prefer', 'return=minimal')
        ..contentType = ContentType.json;
      req.write(jsonEncode({'query': q}));
      await (await req.close()).drain<void>();
    } catch (_) {
      // Offline: not worth retrying.
    } finally {
      client.close();
    }
  }
}
