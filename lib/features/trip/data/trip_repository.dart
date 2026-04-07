import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sp_vacation_app/core/network/api_client.dart';
import 'package:sp_vacation_app/features/trip/data/trip_remote_data_source.dart';
import 'package:sp_vacation_app/features/trip/domain/models/day_plan.dart';
import 'package:sp_vacation_app/features/trip/domain/models/day_tab.dart';

final tripRepositoryProvider = Provider<TripRepository>((ref) {
  return TripRepository(TripRemoteDataSource(ref.watch(dioProvider)));
});

class TripRepository {
  const TripRepository(this._remote);

  final TripRemoteDataSource _remote;

  Future<List<DayTab>> getDays() => _remote.getDays();
  Future<List<DayPlan>> getAll() => _remote.getAll();
  Future<DayPlan> getActivitiesByDay(String day) =>
      _remote.getActivitiesByDay(day);
  Future<void> addActivity({
    required String day,
    required Map<String, String> fields,
  }) => _remote.addActivity(day: day, fields: fields);
  Future<void> createDay(String day) => _remote.createDay(day);
  Future<void> updateMission({
    required String day,
    required String event,
    required String mission,
  }) => _remote.updateMission(day: day, event: event, mission: mission);
  Future<void> updateActivity({
    required String day,
    required String event,
    required Map<String, String> fields,
  }) => _remote.updateActivity(day: day, event: event, fields: fields);
}
