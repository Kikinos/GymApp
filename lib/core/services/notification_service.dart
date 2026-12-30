import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Local notification service for rest timer and reminders.
class NotificationService {
  factory NotificationService() => instance;
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const restChannelId = 'rest_timer';
  static const reminderChannelId = 'training_reminder';

  /// Původní kanál připomínky s výchozí důležitostí — zobrazil jen ikonku
  /// v liště, bez banneru. Důležitost existujícího kanálu nejde změnit,
  /// proto vznikl nový a starý se maže.
  static const _legacyReminderChannelId = 'morning_reminder';

  bool _initialized = false;

  /// Notifikace na této platformě fungují (ne web, ne Windows).
  bool get isAvailable => _initialized;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;

    tz_data.initializeTimeZones();
    tz.setLocalLocation(_resolveLocalLocation());

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    // O svolení se žádá až v kontextu (první trénink, ranní připomínka),
    // ne hned při spuštění aplikace.
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
    );

    const restChannel = AndroidNotificationChannel(
      restChannelId,
      'Odpočinek',
      description: 'Notifikace po uplynutí pauzy mezi sériemi',
      importance: Importance.high,
    );

    const reminderChannel = AndroidNotificationChannel(
      reminderChannelId,
      'Připomínka',
      description: 'Připomínka na trénink',
      importance: Importance.high,
    );

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(restChannel);
    await android?.createNotificationChannel(reminderChannel);
    await android?.deleteNotificationChannel(_legacyReminderChannelId);

    _initialized = true;
  }

  /// Najde časovou zónu zařízení.
  ///
  /// Balíček `timezone` sám zónu systému nezná — bez tohoto kroku zůstane
  /// `tz.local` nastavené na UTC a ranní připomínka by v Česku zazvonila
  /// o jednu až dvě hodiny později. Zónu odvozujeme z aktuálního posunu;
  /// Praha má přednost, protože je aplikace česká.
  tz.Location _resolveLocalLocation() {
    final now = DateTime.now();
    final offset = now.timeZoneOffset;
    final prague = tz.getLocation('Europe/Prague');

    if (tz.TZDateTime.from(now, prague).timeZoneOffset == offset) {
      return prague;
    }
    for (final location in tz.timeZoneDatabase.locations.values) {
      if (tz.TZDateTime.from(now, location).timeZoneOffset == offset) {
        return location;
      }
    }
    return prague;
  }

  /// Požádá systém o povolení notifikací a vrátí, jestli je uživatel dal.
  ///
  /// Neptá se hned po spuštění aplikace, ale až když notifikace dávají
  /// smysl (začátek tréninku, zapnutí připomínky). Dřív se výsledek
  /// ignoroval (`granted ?? true`) a aplikace tvrdila, že notifikace
  /// fungují, i když je uživatel zakázal.
  Future<bool> requestPermissions() async {
    if (kIsWeb || !_initialized) return false;
    try {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        return await ios.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        // Před Androidem 13 se o povolení nežádá — vrací null.
        await android.requestNotificationsPermission();
        return await android.areNotificationsEnabled() ?? false;
      }
      // Desktop (Linux) povolení nezná.
      return true;
    } catch (e, st) {
      developer.log('notification permission failed', error: e, stackTrace: st);
      return false;
    }
  }

  static const _restDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      restChannelId,
      'Odpočinek',
      channelDescription: 'Notifikace po uplynutí pauzy',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  static const _restNotificationId = 1;
  static const _reminderNotificationId = 2;
  static const _restTitle = 'Pauza skončila!';
  static const _restBody = 'Je čas na další sérii.';

  /// Okamžitá notifikace o konci pauzy (když ji nešlo naplánovat).
  Future<void> showRestTimerComplete() async {
    if (kIsWeb || !_initialized) return;
    try {
      await _plugin.show(
        _restNotificationId,
        _restTitle,
        _restBody,
        _restDetails,
      );
    } catch (e, st) {
      developer.log('rest notification failed', error: e, stackTrace: st);
    }
  }

  /// Naplánování a zrušení notifikace pauzy běží po sobě. Jinak by
  /// zrušení odeslané během naplánování mohlo doběhnout dřív a notifikace
  /// by přišla, i když pauza už skončila.
  Future<void> _restQueue = Future<void>.value();

  Future<T> _enqueueRest<T>(Future<T> Function() op) {
    final result = _restQueue.then((_) => op());
    _restQueue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// Naplánuje notifikaci o konci pauzy na čas [at].
  ///
  /// Doručí ji systém, takže přijde i ve chvíli, kdy je aplikace na pozadí
  /// nebo telefon zamčený — časovač v aplikaci systém v pozadí uspí.
  /// Vrací false, když plánování platforma neumí (Linux); aplikace pak
  /// notifikaci ukáže sama, pokud je v popředí.
  Future<bool> scheduleRestEnd(DateTime at) {
    if (kIsWeb || !_initialized) return Future.value(false);
    return _enqueueRest(() => _scheduleRestEnd(at));
  }

  Future<bool> _scheduleRestEnd(DateTime at) async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      // Přesné buzení vyžaduje na Androidu 12+ svolení (od Androidu 14 ho
      // nové instalace nemají). Bez něj systém notifikaci odloží podle
      // svého — může přijít i o desítky sekund později; v aplikaci samotné
      // odpočet běží přesně.
      final exact = await android?.canScheduleExactNotifications() ?? true;
      await _plugin.zonedSchedule(
        _restNotificationId,
        _restTitle,
        _restBody,
        tz.TZDateTime.from(at, tz.local),
        _restDetails,
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
      return true;
    } catch (e, st) {
      developer.log('scheduling rest end failed', error: e, stackTrace: st);
      return false;
    }
  }

  /// Zruší naplánovanou (i zobrazenou) notifikaci o konci pauzy.
  Future<void> cancelRestEnd() {
    if (kIsWeb || !_initialized) return Future.value();
    return _enqueueRest(_cancelRestEnd);
  }

  Future<void> _cancelRestEnd() async {
    try {
      await _plugin.cancel(_restNotificationId);
    } catch (e, st) {
      developer.log(
        'cancel rest notification failed',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Umí systém doručit upozornění přesně na čas? Na Androidu 12+ k tomu
  /// aplikace potřebuje svolení „Budíky a připomenutí“ (od Androidu 14 ho
  /// nové instalace nemají), jinde přesnost nevyžaduje svolení.
  Future<bool> canScheduleExact() async {
    if (kIsWeb || !_initialized) return false;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.canScheduleExactNotifications() ?? true;
  }

  /// Když přesné načasování chybí, otevře systémové nastavení, kde ho
  /// uživatel může povolit. Vrací, jestli je po návratu povolené.
  Future<bool> requestExactScheduling() async {
    if (await canScheduleExact()) return true;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestExactAlarmsPermission();
    } catch (e, st) {
      developer.log('exact alarm request failed', error: e, stackTrace: st);
    }
    return canScheduleExact();
  }

  /// Naplánuje denní připomínku na [time] (HH:mm), nebo ji zruší.
  ///
  /// Připomínku drží systém (AlarmManager), aplikace kvůli ní nemusí běžet
  /// na pozadí. S [keepPending] (při každém spuštění aplikace) se nepřesná
  /// připomínka se stejným nastavením nechá být: systém ji smí odložit až
  /// o hodinu, a kdyby se plánovala znovu od teď, spuštění v té hodině by
  /// ji posunulo na zítřek. Přesná se plánuje vždy znovu — přesný budík
  /// už v danou minutu zazvonil, a obnoví se tak i po vynuceném ukončení
  /// aplikace, které systémové budíky smaže.
  Future<void> scheduleMorningReminder({
    required String time,
    required bool enabled,
    bool keepPending = false,
  }) async {
    if (kIsWeb || !_initialized) return;
    final exact = await canScheduleExact();
    // Podpis nastavení: změna času, kanálu nebo přesnosti vynutí nové
    // naplánování i u nepřesné připomínky.
    final mode = exact ? 'exact' : 'inexact';
    final signature = '$reminderChannelId|$time|$mode';
    if (enabled && keepPending && !exact) {
      final pending = await _plugin.pendingNotificationRequests();
      final kept = pending.any(
        (r) => r.id == _reminderNotificationId && r.payload == signature,
      );
      if (kept) return;
    }
    await _plugin.cancel(_reminderNotificationId);
    if (!enabled) return;

    final parts = time.split(':');
    final hour = int.tryParse(parts[0]) ?? 7;
    final minute = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;

    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        reminderChannelId,
        'Připomínka',
        channelDescription: 'Připomínka na trénink',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    // Nepřesné upozornění smí systém odložit až o hodinu.
    await _plugin.zonedSchedule(
      _reminderNotificationId,
      'Čas na trénink!',
      'Naplánuj si dnešní trénink v PRogressu.',
      scheduled,
      details,
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: signature,
    );
  }
}
