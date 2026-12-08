import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog.dart';
import 'models.dart';

/// Everything the user chooses, kept on the device only.
class AppState extends ChangeNotifier {
  AppState(this._prefs, this.catalog) {
    _read();
  }

  final SharedPreferences _prefs;
  Catalog catalog;

  // Onboarding and safety
  bool ageVerified = false;
  bool ageBlocked = false;
  bool onboarded = false;
  Country country = Country.us;
  Set<String> services = {};
  Set<Mood> moods = {};
  Map<Bar, int> comfort = {for (final b in Bar.values) b: 10};
  bool triggersOn = true;
  bool hideMature = false;

  /// Prefer little-known, highly rated titles over the famous ones.
  bool gemsFirst = true;
  String? _pinHash;
  String? _pinSalt;

  /// True while the PIN screen must be shown.
  bool locked = false;

  // My List: work id -> status, in the order added.
  Map<String, ListStatus> list = {};

  int shuffleSeed = DateTime.now().day;

  bool get pinEnabled => _pinHash != null;

  /// Bars the user sets limits on in onboarding; the rest follow hide-mature.
  static const comfortBars = [Bar.violence, Bar.gore, Bar.spice];

  /// Any bar at or above this counts as mature when "Hide mature" is on.
  static const matureThreshold = 8;

  void _read() {
    final p = _prefs;
    ageVerified = p.getBool('ageVerified') ?? false;
    ageBlocked = p.getBool('ageBlocked') ?? false;
    onboarded = p.getBool('onboarded') ?? false;
    country = Country.fromCode(p.getString('country') ?? 'US');
    services = (p.getStringList('services') ?? const []).toSet();
    moods = {
      for (final id in p.getStringList('moods') ?? const <String>[])
        ?Mood.tryId(id),
    };
    for (final b in Bar.values) {
      comfort[b] = p.getInt('comfort_${b.key}') ?? 10;
    }
    triggersOn = p.getBool('triggersOn') ?? true;
    hideMature = p.getBool('hideMature') ?? false;
    gemsFirst = p.getBool('gemsFirst') ?? true;
    _pinHash = p.getString('pinHash');
    _pinSalt = p.getString('pinSalt');
    locked = pinEnabled;
    final rawList = p.getString('myList');
    if (rawList != null) {
      final m = jsonDecode(rawList) as Map<String, dynamic>;
      list = {
        for (final e in m.entries)
          if (catalog.byId(e.key) != null)
            e.key: ListStatus.fromId(e.value as String),
      };
    }
  }

  // ---- Visibility -------------------------------------------------------

  /// Whether a work passes the user's comfort limits and the mature toggle.
  bool visible(Work w) {
    if (hideMature && w.peak >= matureThreshold) return false;
    for (final b in Bar.values) {
      if (w.level(b) > (comfort[b] ?? 10)) return false;
    }
    return true;
  }

  /// [format]: 'Series' or 'Movie' to narrow TV & Movies; null for all.
  List<Work> worksIn(World world, {Mood? mood, String? format}) =>
      catalog.works
          .where(
            (w) =>
                w.world == world &&
                visible(w) &&
                (mood == null || w.moods.contains(mood)) &&
                (format == null ||
                    (format == 'Movie' ? w.isMovie : !w.isMovie)),
          )
          .toList()
        ..sort((a, b) {
          if (gemsFirst && a.isGem != b.isGem) return a.isGem ? -1 : 1;
          return (b.details?.score ?? b.score10).compareTo(
            a.details?.score ?? a.score10,
          );
        });

  Map<World, Work> get tonight =>
      catalog.picks(moods, visible, shuffleSeed, gemsFirst: gemsFirst);

  Future<void> setGemsFirst(bool v) async {
    gemsFirst = v;
    await _prefs.setBool('gemsFirst', v);
    notifyListeners();
  }

  void shuffle() {
    shuffleSeed = Random().nextInt(1 << 30);
    notifyListeners();
  }

  // ---- Age gate -----------------------------------------------------------

  /// Returns true when the user is 18 or older. Only the outcome is stored,
  /// never the date of birth.
  Future<bool> submitBirthDate(DateTime dob, {DateTime? now}) async {
    final today = now ?? DateTime.now();
    var age = today.year - dob.year;
    if (today.month < dob.month ||
        (today.month == dob.month && today.day < dob.day)) {
      age--;
    }
    if (age >= 18) {
      ageVerified = true;
      await _prefs.setBool('ageVerified', true);
    } else {
      ageBlocked = true;
      await _prefs.setBool('ageBlocked', true);
    }
    notifyListeners();
    return age >= 18;
  }

  // ---- Preferences ------------------------------------------------------

  Future<void> setCountry(Country c, {bool applyStrictDefault = false}) async {
    country = c;
    await _prefs.setString('country', c.code);
    if (applyStrictDefault) await setHideMature(c.strict);
    notifyListeners();
  }

  Future<void> toggleService(String s) async {
    services.contains(s) ? services.remove(s) : services.add(s);
    await _prefs.setStringList('services', services.toList());
    notifyListeners();
  }

  /// Keeps at most three moods; picking a fourth drops the oldest.
  Future<void> toggleMood(Mood m) async {
    if (moods.contains(m)) {
      moods.remove(m);
    } else {
      if (moods.length >= 3) moods.remove(moods.first);
      moods.add(m);
    }
    await _prefs.setStringList('moods', [for (final m in moods) m.id]);
    notifyListeners();
  }

  Future<void> setComfort(Bar b, int v) async {
    comfort[b] = v;
    await _prefs.setInt('comfort_${b.key}', v);
    notifyListeners();
  }

  Future<void> setTriggersOn(bool v) async {
    triggersOn = v;
    await _prefs.setBool('triggersOn', v);
    notifyListeners();
  }

  Future<void> setHideMature(bool v) async {
    hideMature = v;
    await _prefs.setBool('hideMature', v);
    notifyListeners();
  }

  Future<void> finishOnboarding() async {
    onboarded = true;
    await _prefs.setBool('onboarded', true);
    notifyListeners();
  }

  // ---- PIN --------------------------------------------------------------

  String _hash(String pin, String salt) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();

  Future<void> setPin(String pin) async {
    final rnd = Random.secure();
    _pinSalt = base64Url.encode(List.generate(16, (_) => rnd.nextInt(256)));
    _pinHash = _hash(pin, _pinSalt!);
    await _prefs.setString('pinSalt', _pinSalt!);
    await _prefs.setString('pinHash', _pinHash!);
    notifyListeners();
  }

  bool checkPin(String pin) => pinEnabled && _hash(pin, _pinSalt!) == _pinHash;

  Future<void> removePin() async {
    _pinHash = null;
    _pinSalt = null;
    await _prefs.remove('pinHash');
    await _prefs.remove('pinSalt');
    notifyListeners();
  }

  void unlock() {
    locked = false;
    notifyListeners();
  }

  void lock() {
    if (!pinEnabled || locked) return;
    locked = true;
    notifyListeners();
  }

  // ---- My List ----------------------------------------------------------

  ListStatus? statusOf(Work w) => list[w.id];

  Future<void> setStatus(Work w, ListStatus? s) async {
    if (s == null) {
      list.remove(w.id);
    } else {
      list[w.id] = s;
    }
    await _prefs.setString(
      'myList',
      jsonEncode({for (final e in list.entries) e.key: e.value.id}),
    );
    notifyListeners();
  }

  // ---- Catalogue ------------------------------------------------------

  /// Swaps in a newer catalogue downloaded in the background.
  void replaceCatalog(Catalog fresh) {
    catalog = fresh;
    // Drop list entries for titles that were unpublished.
    list.removeWhere((id, _) => fresh.byId(id) == null);
    notifyListeners();
  }

  // ---- Reset ------------------------------------------------------------

  /// Clears everything except the age check result.
  Future<void> reset() async {
    final verified = ageVerified;
    await _prefs.clear();
    if (verified) await _prefs.setBool('ageVerified', true);
    services = {};
    moods = {};
    list = {};
    _read();
    notifyListeners();
  }
}

/// Makes [AppState] available below it and rebuilds dependents on change.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
