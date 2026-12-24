import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../notifications/data/notifications_service_streak_nudge.dart';
import '../domain/activity_evidence.dart';
import '../domain/milestone.dart';

class MilestoneCubit extends Cubit<bool> {
  MilestoneCubit(this.prefs, this.notifications)
    : super(prefs.getBool(key) ?? false);
  static const key = 'ai_distanceAlerts';
  final SharedPreferences prefs;
  final NotificationsStreakNudgeService notifications;
  Future<bool> configure(bool value) async {
    try {
      if (value && !(await Permission.notification.request()).isGranted) {
        return false;
      }
      if (!await prefs.setBool(key, value)) return false;
      emit(value);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> check(ActivityEvidence data, bool Function() allowed) async {
    final message = distanceMilestone(data);
    final now = DateTime.now();
    if (!state || message == null || now.hour < 8 || now.hour >= 21) return;
    final date = now.toIso8601String().split('T').first;
    if (prefs.getString('ai_lastMilestone') == date) return;
    await notifications.initialize();
    if (!state || !allowed()) return;
    await notifications.milestone(message);
    await prefs.setString('ai_lastMilestone', date);
  }
}
