import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';

/// Dark Night for Two: a short-lived shared deck between two phones.
/// No accounts: each phone holds a random secret token for its seat; the
/// backend stores only its hash, and sessions expire after a day.
class DuoSession {
  DuoSession({
    required this.code,
    required this.token,
    required this.seat,
    required this.country,
    required this.deck,
  });

  final String code;
  final String token;
  final int seat;
  final String country;
  final List<String> deck;

  Map<String, dynamic> toJson() => {
    'code': code,
    'token': token,
    'seat': seat,
    'country': country,
    'deck': deck,
  };

  static DuoSession? fromJson(Map<String, dynamic>? j) => j == null
      ? null
      : DuoSession(
          code: j['code'] as String,
          token: j['token'] as String,
          seat: j['seat'] as int,
          country: j['country'] as String,
          deck: [for (final x in j['deck'] as List) x as String],
        );
}

class DuoMember {
  const DuoMember(this.seat, this.name, this.services, this.voted);
  final int seat;
  final String name;
  final Set<String> services;
  final int voted;
}

class DuoState {
  const DuoState(this.members, this.matches);
  final List<DuoMember> members;
  final List<String> matches;
}

class DuoException implements Exception {
  const DuoException(this.message);
  final String message;
  @override
  String toString() => message;
}

class Duo {
  static const _key = 'duo.session';
  static const _nameKey = 'duo.name';

  /// The first name used last time, so an invite is one tap to accept.
  static Future<String> savedName() async =>
      (await SharedPreferences.getInstance()).getString(_nameKey) ?? '';

  static Future<void> saveName(String name) async =>
      (await SharedPreferences.getInstance()).setString(_nameKey, name);

  static String newToken() {
    final r = Random.secure();
    return [
      for (var i = 0; i < 32; i++)
        r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }

  static Future<DuoSession?> saved() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null) return null;
    try {
      return DuoSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(DuoSession? s) async {
    final p = await SharedPreferences.getInstance();
    s == null
        ? await p.remove(_key)
        : await p.setString(_key, jsonEncode(s.toJson()));
  }

  static Future<DuoSession> create({
    required String name,
    required String country,
    required List<String> deck,
    required Set<String> services,
  }) async {
    final token = newToken();
    final code = await _rpc('duo_create', {
      'p_token': token,
      'p_name': name,
      'p_country': country,
      'p_deck': deck,
      'p_services': services.toList(),
    });
    final s = DuoSession(
      code: code as String,
      token: token,
      seat: 1,
      country: country,
      deck: deck,
    );
    await save(s);
    return s;
  }

  static Future<DuoSession> join({
    required String code,
    required String name,
    required Set<String> services,
  }) async {
    final token = newToken();
    final r = await _rpc('duo_join', {
      'p_code': code.trim().toUpperCase(),
      'p_token': token,
      'p_name': name,
      'p_services': services.toList(),
    }) as Map<String, dynamic>;
    final s = DuoSession(
      code: r['code'] as String,
      token: token,
      seat: (r['seat'] as num).toInt(),
      country: r['country'] as String,
      deck: [for (final x in r['deck'] as List) x as String],
    );
    await save(s);
    return s;
  }

  static Future<void> vote(DuoSession s, String work, bool keep) => _rpc(
    'duo_vote',
    {'p_code': s.code, 'p_token': s.token, 'p_work': work, 'p_keep': keep},
  );

  static Future<DuoState> state(DuoSession s) async {
    final r = await _rpc('duo_state', {
      'p_code': s.code,
      'p_token': s.token,
    }) as Map<String, dynamic>;
    return DuoState(
      [
        for (final m in r['members'] as List)
          DuoMember((m['seat'] as num).toInt(), m['name'] as String, {
            for (final x in m['services'] as List? ?? const []) x as String,
          }, (m['voted'] as num).toInt()),
      ],
      [for (final x in r['matches'] as List) x as String],
    );
  }

  static Future<Object?> _rpc(String fn, Map<String, Object?> body) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.postUrl(
        Uri.parse('${Config.supabaseUrl}/rest/v1/rpc/$fn'),
      );
      req.headers
        ..set('apikey', Config.supabasePublishableKey)
        ..contentType = ContentType.json;
      req.write(jsonEncode(body));
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode >= 300) {
        final msg = (jsonDecode(text) as Map?)?['message'] as String? ?? '';
        throw DuoException(switch (msg) {
          'no such session' =>
            'No night with that code. Check it, or it may have expired.',
          'session full' => 'That night already has two people.',
          'not a member' => 'This night has ended.',
          _ => 'Something went wrong. Try again.',
        });
      }
      return text.isEmpty ? null : jsonDecode(text);
    } on SocketException {
      throw const DuoException('You’re offline. Connect and try again.');
    } finally {
      client.close();
    }
  }
}
