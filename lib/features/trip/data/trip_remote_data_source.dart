import 'package:dio/dio.dart';
import 'package:sp_vacation_app/features/trip/domain/models/day_plan.dart';
import 'package:sp_vacation_app/features/trip/domain/models/day_tab.dart';

class TripRemoteDataSource {
  const TripRemoteDataSource(this._dio);

  final Dio _dio;

  Future<List<DayTab>> getDays() async {
    final response = await _dio.get('', queryParameters: {'action': 'days'});
    final data = _extractDataList(response.data);
    return data
        .whereType<Map>()
        .map((e) => DayTab.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => e.name.toLowerCase() != 'página1' && e.name != 'Página1')
        .toList();
  }

  Future<DayPlan> getActivitiesByDay(String day) async {
    final response = await _dio.get(
      '',
      queryParameters: {'action': 'activities', 'day': day},
    );
    final data = _extractDataMap(response.data);
    return DayPlan.fromJson(data);
  }

  Future<List<DayPlan>> getAll() async {
    final response = await _dio.get('', queryParameters: {'action': 'all'});
    final data = _extractDataList(response.data);
    return data
        .whereType<Map>()
        .map((e) => DayPlan.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => e.day.toLowerCase() != 'página1' && e.day != 'Página1')
        .toList();
  }

  Future<void> addActivity({
    required String day,
    required Map<String, String> fields,
  }) async {
    final payload = {'action': 'addActivity', 'day': day, ...fields};
    await _dio.post('', data: payload);
  }

  Future<void> createDay(String day) async {
    await _dio.post('', data: {'action': 'createDay', 'day': day});
  }

  Future<void> updateMission({
    required String day,
    required String event,
    required String mission,
  }) async {
    await _dio.post(
      '',
      data: {
        'action': 'updateMission',
        'day': day,
        'event': event,
        'mission': mission,
      },
    );
  }

  Future<void> updateActivity({
    required String day,
    required String event,
    required Map<String, String> fields,
  }) async {
    final payloadFields = Map<String, String>.from(fields);
    final nextEvent = payloadFields.remove('event') ?? event;
    final payload = {
      'action': 'updateActivity',
      'day': day,
      'event': event,
      'newEvent': nextEvent,
      ...payloadFields,
    };
    await _dio.post('', data: payload);
  }

  List<dynamic> _extractDataList(dynamic body) {
    final map = Map<String, dynamic>.from(body as Map);
    if (map['success'] != true) {
      throw Exception(map['message']?.toString() ?? 'Falha na API');
    }
    return (map['data'] as List?) ?? const [];
  }

  Map<String, dynamic> _extractDataMap(dynamic body) {
    final map = Map<String, dynamic>.from(body as Map);
    if (map['success'] != true) {
      throw Exception(map['message']?.toString() ?? 'Falha na API');
    }
    return Map<String, dynamic>.from(map['data'] as Map);
  }
}
