import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog.dart';
import 'models.dart';
import 'taste.dart';
import 'warnings.dart';
import 'weekly_notify.dart';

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

  /// "Dark, but not that": content groups to keep out entirely.
  Set<Avoid> avoid = {};

  /// Countries whose stories the user has opened in the Dark Atlas.
  Set<String> atlasVisited = {};
  bool triggersOn = true;
  bool hideMature = false;

  /// Prefer little-known, highly rated titles over the famous ones.
  bool gemsFirst = true;

  /// The gem deck has shown its swipe demo once.
  bool deckCoached = false;
  String? _pinHash;
  String? _pinSalt;

  /// True while the PIN screen must be shown.
  bool locked = false;

  // My List: work id -> status, in the order added.
  Map<String, ListStatus> list = {};

  // Taste: work id -> reaction. Phone only, no login.
  Map<String, Reaction> reactions = {};

  // Relevance
  /// Leave out titles you've seen or turned down.
  bool hideSeen = true;

  /// Rank titles on your services higher.
  bool servicesFirst = true;

  /// Only show TV & movies you can watch in your country.
  bool onlyAvailable = false;

  /// Send searches that find nothing (words only) so the catalogue grows.
  bool shareMisses = true;

  /// Monday-evening notification with the week's gems (opt-in).
  bool weeklyReminder = false;

  // Tonight's check-in (cleared each new day).
  Mood? checkInMood;
  String? checkInTime; // episode | movie | binge | read
  DateTime? checkInAt;

  /// Code of a Dark Night for Two this phone was invited to and hasn't
  /// answered yet. Saved, so it survives the age check and a restart.
  String? invite;

  int shuffleSeed = DateTime.now().day;

  bool get pinEnabled => _pinHash != null;

  /// Bars the user sets limits on in onboarding; the rest follow hide-mature.
  static const comfortBars = Bar.values;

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
    deckCoached = p.getBool('deckCoached') ?? false;
    avoid = {
      for (final id in p.getStringList('avoid') ?? const <String>[])
        ?Avoid.tryId(id),
    };
    atlasVisited = (p.getStringList('atlasVisited') ?? const []).toSet();
    _pinHash = p.getString('pinHash');
    _pinSalt = p.getString('pinSalt');
    locked = pinEnabled;
    hideSeen = p.getBool('hideSeen') ?? true;
    servicesFirst = p.getBool('servicesFirst') ?? true;
    onlyAvailable = p.getBool('onlyAvailable') ?? false;
    shareMisses = p.getBool('shareMisses') ?? true;
    weeklyReminder = p.getBool('weeklyReminder') ?? false;
    final rawReactions = p.getString('reactions');
    reactions = rawReactions == null
        ? {}
        : {
            for (final e
                in (jsonDecode(rawReactions) as Map<String, dynamic>).entries)
              e.key: ?Reaction.tryId(e.value as String?),
          };
    final at = p.getInt('checkInAt');
    checkInAt = at == null ? null : DateTime.fromMillisecondsSinceEpoch(at);
    checkInMood = Mood.tryId(p.getString('checkInMood') ?? '');
    checkInTime = p.getString('checkInTime');
    // Nights last a day, so an older invite leads nowhere.
    final invitedAt = p.getInt('inviteAt') ?? 0;
    final age = DateTime.now().millisecondsSinceEpoch - invitedAt;
    invite = age < const Duration(days: 1).inMilliseconds
        ? p.getString('invite')
        : null;
    _taste = null;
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
    if (onlyAvailable && w.world == World.tv && w.offersIn(country).isEmpty) {
      return false;
    }
    for (final b in Bar.values) {
      if (w.level(b) > (comfort[b] ?? 10)) return false;
    }
    if (avoid.isNotEmpty && avoidsIn(w).any(avoid.contains)) return false;
    return true;
  }

  /// The avoided groups [w] contains (for a "you asked to avoid" note when
  /// someone reaches it through a link).
  Set<Avoid> avoidedIn(Work w) =>
      avoid.isEmpty ? const {} : avoidsIn(w).intersection(avoid);

  Future<void> setAvoid(Avoid a, bool on) async {
    on ? avoid.add(a) : avoid.remove(a);
    await _prefs.setStringList('avoid', [for (final x in avoid) x.id]);
    notifyListeners();
  }

  Future<void> visitAtlas(String country) async {
    if (!atlasVisited.add(country)) return;
    await _prefs.setStringList('atlasVisited', atlasVisited.toList());
    notifyListeners();
  }

  /// Not yet reacted to (or loved, when seen titles are shown): what a
  /// recommendation may suggest.
  bool fresh(Work w) {
    final r = reactions[w.id];
    if (r == Reaction.nope) return false;
    if (hideSeen && (r == Reaction.seen || r == Reaction.loved)) return false;
    return true;
  }

  // ---- Ranking ------------------------------------------------------------

  TasteProfile? _taste;
  TasteProfile get taste =>
      _taste ??= TasteProfile.from(reactions, catalog.byId);

  /// Ranks for the current moods, or [moodsOverride] (the check-in mood).
  Recommender recommender({Set<Mood>? moodsOverride}) => Recommender(
    RankContext(
      moods: moodsOverride ?? moods,
      taste: taste,
      country: country,
      services: services,
      gemsFirst: gemsFirst,
      servicesFirst: servicesFirst,
      reactions: reactions,
      byId: catalog.byId,
    ),
  );

  String why(Work w, {Set<Mood>? moodsOverride}) =>
      recommender(moodsOverride: moodsOverride).why(w, comfort: comfort);

  /// [format]: 'Series' or 'Movie' to narrow TV & Movies; null for all.
  /// Browsing shows everything you're allowed to see, ranked for you.
  List<Work> worksIn(World world, {Mood? mood, String? format}) =>
      worksInAll([world], mood: mood, format: format);

  /// Several worlds at once (Read = books + manga), ranked the same way.
  List<Work> worksInAll(List<World> worlds, {Mood? mood, String? format}) =>
      recommender(moodsOverride: mood == null ? null : {mood}).rank(
        catalog.works.where(
          (w) =>
              worlds.contains(w.world) &&
              visible(w) &&
              reactions[w.id] != Reaction.nope &&
              (mood == null || w.moods.contains(mood)) &&
              (format == null || (format == 'Movie' ? w.isMovie : !w.isMovie)),
        ),
      );

  /// Tonight's pair: one to watch, one to read (book or manga).
  Map<World, Work> get tonight {
    final r = recommender();
    final out = <World, Work>{};
    for (final world in World.values) {
      final pick = r.pick(
        catalog.works.where((w) => w.world == world && visible(w) && fresh(w)),
        shuffleSeed + world.index,
      );
      if (pick != null) out[world] = pick;
    }
    return out;
  }

  // ---- Taste ----------------------------------------------------------------

  Reaction? reactionTo(Work w) => reactions[w.id];

  Future<void> react(Work w, Reaction? r) async {
    // Removed first so the map stays in the order people reacted: the DNA
    // screen compares lately with before.
    reactions.remove(w.id);
    if (r != null) reactions[w.id] = r;
    _taste = null;
    await _prefs.setString(
      'reactions',
      jsonEncode({for (final e in reactions.entries) e.key: e.value.id}),
    );
    notifyListeners();
  }

  Future<void> setHideSeen(bool v) async {
    hideSeen = v;
    await _prefs.setBool('hideSeen', v);
    notifyListeners();
  }

  Future<void> setServicesFirst(bool v) async {
    servicesFirst = v;
    await _prefs.setBool('servicesFirst', v);
    notifyListeners();
  }

  /// Turns the weekly reminder on (asking the system for permission) or off.
  /// Returns false when the phone refuses notifications.
  Future<bool> setWeeklyReminder(bool on) async {
    if (on && !await WeeklyNotifier.instance.requestPermission()) return false;
    weeklyReminder = on;
    await _prefs.setBool('weeklyReminder', on);
    await planWeeklyReminder();
    notifyListeners();
    return true;
  }

  /// (Re)plans next Monday's reminder with that week's titles.
  Future<void> planWeeklyReminder() async {
    if (!weeklyReminder) {
      await WeeklyNotifier.instance.cancel();
      return;
    }
    await WeeklyNotifier.instance.ensureReady();
    final monday = WeeklyNotifier.nextMondayEvening();
    final drop = weeklyDrop(
      now: DateTime(monday.year, monday.month, monday.day),
    );
    await WeeklyNotifier.instance.schedule([
      for (final w in drop.works) w.title,
    ]);
  }

  /// Monday-to-Sunday set of gems: 2 to watch, 2 to read. Same all week.
  ({DateTime monday, List<Work> works}) weeklyDrop({DateTime? now}) {
    final today = now ?? DateTime.now();
    final monday = DateTime(
      today.year,
      today.month,
      today.day,
    ).subtract(Duration(days: today.weekday - 1));
    final week = monday.difference(DateTime(2026)).inDays ~/ 7;
    List<Work> pick(Realm r) {
      final pool =
          catalog.works
              .where((w) => w.isGem && w.world.realm == r && visible(w))
              .toList()
            ..sort((a, b) => a.id.compareTo(b.id)); // stable before shuffling
      pool.shuffle(Random(week * 31 + r.index));
      return pool.take(2).toList();
    }

    return (
      monday: monday,
      works: [...pick(Realm.screen), ...pick(Realm.read)],
    );
  }

  Future<void> setShareMisses(bool v) async {
    shareMisses = v;
    await _prefs.setBool('shareMisses', v);
    notifyListeners();
  }

  Future<void> setOnlyAvailable(bool v) async {
    onlyAvailable = v;
    await _prefs.setBool('onlyAvailable', v);
    notifyListeners();
  }

  // ---- Check-in -------------------------------------------------------------

  /// Tonight's check-in, if there was one today (after 5am counts as a new night).
  bool get checkedInTonight {
    final at = checkInAt;
    if (at == null || checkInMood == null) return false;
    DateTime night(DateTime t) => DateTime(
      t.year,
      t.month,
      t.day,
    ).add(Duration(days: t.hour < 5 ? -1 : 0));
    return night(at) == night(DateTime.now());
  }

  Future<void> checkIn(Mood mood, String time) async {
    checkInMood = mood;
    checkInTime = time;
    checkInAt = DateTime.now();
    shuffleSeed = Random().nextInt(1 << 30);
    await _prefs.setString('checkInMood', mood.id);
    await _prefs.setString('checkInTime', time);
    await _prefs.setInt('checkInAt', checkInAt!.millisecondsSinceEpoch);
    notifyListeners();
  }

  Future<void> markDeckCoached() async {
    deckCoached = true;
    await _prefs.setBool('deckCoached', true);
  }

  Future<void> setGemsFirst(bool v) async {
    gemsFirst = v;
    await _prefs.setBool('gemsFirst', v);
    notifyListeners();
  }

  void shuffle() {
    shuffleSeed = Random().nextInt(1 << 30);
    notifyListeners();
  }

  // ---- Invites ------------------------------------------------------------

  Future<void> setInvite(String? code) async {
    invite = code;
    notifyListeners();
    if (code == null) {
      await _prefs.remove('invite');
      await _prefs.remove('inviteAt');
    } else {
      await _prefs.setString('invite', code);
      await _prefs.setInt('inviteAt', DateTime.now().millisecondsSinceEpoch);
    }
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
    // New country, new night: what's watchable changed, so re-deal the picks.
    shuffleSeed = Random().nextInt(1 << 30);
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
    _taste = null;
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
