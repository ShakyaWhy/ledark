import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// "This week in the dark": one local notification on Monday at 7pm with that
/// week's gems. Opt-in; scheduled on the phone, nothing goes to a server.
/// Re-planned on every app start, so it always names the coming week's titles.
class WeeklyNotifier {
  WeeklyNotifier._();
  static final instance = WeeklyNotifier._();

  static const _id = 7;
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones(); // full set, including old names
    tz.setLocalLocation(await _localLocation());
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _ready = true;
  }

  /// Old zone names some phones still report.
  static const _aliases = {
    'Asia/Calcutta': 'Asia/Kolkata',
    'Asia/Katmandu': 'Asia/Kathmandu',
    'Asia/Saigon': 'Asia/Ho_Chi_Minh',
    'America/Buenos_Aires': 'America/Argentina/Buenos_Aires',
  };

  /// The phone's time zone. If its name is unknown, a zone with the phone's
  /// current UTC offset, so 7pm is still 7pm where you are.
  static Future<tz.Location> _localLocation() async {
    try {
      final name = (await FlutterTimezone.getLocalTimezone()).identifier;
      for (final n in [name, ?_aliases[name]]) {
        try {
          return tz.getLocation(n);
        } catch (_) {}
      }
    } catch (_) {}
    final offset = DateTime.now().timeZoneOffset;
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final loc in tz.timeZoneDatabase.locations.values) {
      if (loc.timeZone(now).offset == offset) return loc;
    }
    return tz.UTC;
  }

  /// Loads time zones and the plugin; call before [nextMondayEvening].
  Future<void> ensureReady() => _init();

  /// Asks the system for permission (Android 13+, iOS). True if allowed.
  Future<bool> requestPermission() async {
    await _init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      return await ios.requestPermissions(alert: true, sound: true) ?? false;
    }
    return false;
  }

  /// The coming Monday at 19:00 local time (today, if it's Monday before 7pm).
  static tz.TZDateTime nextMondayEvening([tz.TZDateTime? from]) {
    final now = from ?? tz.TZDateTime.now(tz.local);
    var t = tz.TZDateTime(tz.local, now.year, now.month, now.day, 19);
    while (t.weekday != DateTime.monday || !t.isAfter(now)) {
      t = t.add(const Duration(days: 1));
    }
    return t;
  }

  /// Replaces any pending reminder with one for next Monday naming [titles].
  Future<void> schedule(List<String> titles) async {
    await _init();
    await _plugin.cancel(id: _id);
    if (titles.isEmpty) return;
    final shown = titles.take(2).join(' and ');
    final more = titles.length > 2 ? ', plus ${titles.length - 2} more' : '';
    await _plugin.zonedSchedule(
      id: _id,
      scheduledDate: nextMondayEvening(),
      title: 'This week in the dark',
      body: '$shown$more. Four new hidden gems are waiting.',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'weekly_gems',
          'Weekly hidden gems',
          channelDescription:
              'One reminder on Monday evening with the week\'s new gems',
        ),
        iOS: DarwinNotificationDetails(),
      ),
      // Inexact: no exact-alarm permission needed; Android may shift it a little.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  Future<void> cancel() async {
    await _init();
    await _plugin.cancel(id: _id);
  }
}
