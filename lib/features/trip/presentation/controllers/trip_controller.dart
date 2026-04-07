import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sp_vacation_app/core/constants/api_constants.dart';
import 'package:sp_vacation_app/features/trip/data/trip_repository.dart';
import 'package:sp_vacation_app/features/trip/domain/models/day_plan.dart';

final selectedDayProvider = NotifierProvider<SelectedDayNotifier, String?>(
  SelectedDayNotifier.new,
);

class SelectedDayNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? day) => state = day;
}

final allPlansProvider = StreamProvider<List<DayPlan>>((ref) async* {
  final repository = ref.watch(tripRepositoryProvider);

  while (true) {
    final all = await repository.getAll();
    yield all;
    await Future<void>.delayed(ApiConstants.refreshInterval);
  }
});

final currentDayPlanProvider = Provider<AsyncValue<DayPlan?>>((ref) {
  final all = ref.watch(allPlansProvider);
  final selectedDay = ref.watch(selectedDayProvider);

  return all.whenData((items) {
    if (items.isEmpty) return null;
    final fallback = items.first;
    if (selectedDay == null) return fallback;
    return items
            .where((element) => element.day == selectedDay)
            .cast<DayPlan?>()
            .firstOrNull ??
        fallback;
  });
});

final tripActionsProvider = Provider<TripActions>((ref) {
  return TripActions(ref, ref.watch(tripRepositoryProvider));
});

class TripActions {
  TripActions(this._ref, this._repository);

  final Ref _ref;
  final TripRepository _repository;

  Future<void> createDay(String day) async {
    await _repository.createDay(day);
    _ref.invalidate(allPlansProvider);
  }

  Future<void> addActivity({
    required String day,
    required Map<String, String> fields,
  }) async {
    await _repository.addActivity(day: day, fields: fields);
    _ref.invalidate(allPlansProvider);
  }

  Future<void> updateMission({
    required String day,
    required String event,
    required String mission,
  }) async {
    await _repository.updateMission(day: day, event: event, mission: mission);
    _ref.invalidate(allPlansProvider);
  }

  Future<void> updateActivity({
    required String day,
    required String event,
    required Map<String, String> fields,
  }) async {
    await _repository.updateActivity(day: day, event: event, fields: fields);
    _ref.invalidate(allPlansProvider);
  }
}
