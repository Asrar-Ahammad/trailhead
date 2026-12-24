import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../domain/training_plan.dart';

class PlanStore {
  const PlanStore();
  static const storage = FlutterSecureStorage(), key = 'trailhead.plan.v1';
  Future<List<TrainingPlan>> read() async {
    final raw = await storage.read(key: key);
    return raw == null
        ? []
        : (jsonDecode(raw) as List)
              .map((e) => TrainingPlan.fromJson(e))
              .toList();
  }

  Future<void> write(List<TrainingPlan> plans) => plans.isEmpty
      ? storage.delete(key: key)
      : storage.write(key: key, value: jsonEncode(plans.take(8).toList()));
}
