import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Idea 79: una sola notifica al giorno, all'ora scelta dal giocatore (o nessuna).
/// È locale: la programma il telefono, il server non sa nulla.
class Notifiche {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _pronto = false;
  static final bool _prova = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
  static const _chiave = 'affinity-notifica-ora';

  /// Ora scelta (0-23), o null se spenta.
  static int? ora(SharedPreferences p) => p.getInt(_chiave);

  static Future<void> _prepara() async {
    if (_pronto) return;
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Europe/Rome'));
    } catch (_) {}
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
    ));
    _pronto = true;
  }

  /// Imposta (o spegne con null) la notifica giornaliera. Restituisce false se il permesso è negato.
  static Future<bool> imposta(SharedPreferences p, int? ora) async {
    if (kIsWeb) return false;
    if (ora == null) {
      await p.remove(_chiave);
    } else {
      await p.setInt(_chiave, ora);
    }
    if (_prova) return true;
    try {
      await _prepara();
      await _plugin.cancel(1);
      if (ora == null) return true;
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      final okIos = await ios?.requestPermissions(alert: true, sound: true) ?? true;
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final okAndroid = await android?.requestNotificationsPermission() ?? true;
      if (!okIos || !okAndroid) return false;
      final ora0 = tz.TZDateTime.now(tz.local);
      var quando = tz.TZDateTime(tz.local, ora0.year, ora0.month, ora0.day, ora);
      if (!quando.isAfter(ora0)) quando = quando.add(const Duration(days: 1));
      await _plugin.zonedSchedule(
        1,
        'Allusive',
        'Il Daily di oggi ti aspetta: una parola nuova scelta da Surrexi.',
        quando,
        const NotificationDetails(
          android: AndroidNotificationDetails('daily', 'Daily', channelDescription: 'Una notifica al giorno per il Daily'),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
