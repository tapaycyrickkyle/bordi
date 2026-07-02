import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';
import '../database/database_helper.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    await flutterLocalNotificationsPlugin.initialize(initSettings);

    if (task == "checkOverduePayments") {
      final db = DatabaseHelper.instance;
      final overdue = await db.getOverduePayments();
      if (overdue.isNotEmpty) {
        final androidDetails = AndroidNotificationDetails('overdue_channel', 'Overdue Payments', importance: Importance.high, priority: Priority.high);
        const iosDetails = DarwinNotificationDetails();
        final generalDetails = NotificationDetails(android: androidDetails, iOS: iosDetails);
        await flutterLocalNotificationsPlugin.show(
          0,
          'Overdue Rent Alert',
          '${overdue.length} boarder(s) have unpaid rent.',
          generalDetails,
        );
      }
    }
    return Future.value(true);
  });
}

class NotificationService {
  static Future<void> init() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    await flutterLocalNotificationsPlugin.initialize(initSettings);
    
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerPeriodicTask(
      "overdueCheck",
      "checkOverduePayments",
      frequency: Duration(hours: 24),
      initialDelay: Duration(hours: 1),
      constraints: Constraints(networkType: NetworkType.notRequired),
    );
  }
}
