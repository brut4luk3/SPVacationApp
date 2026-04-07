import 'package:sp_vacation_app/features/trip/domain/models/activity.dart';

class DayPlan {
  const DayPlan({
    required this.day,
    required this.headers,
    required this.activities,
  });

  final String day;
  final List<String> headers;
  final List<ActivityItem> activities;

  factory DayPlan.fromJson(Map<String, dynamic> json) {
    return DayPlan(
      day: json['day']?.toString() ?? '',
      headers: ((json['headers'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      activities: ((json['activities'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => ActivityItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}
