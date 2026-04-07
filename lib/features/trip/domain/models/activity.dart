class ActivityItem {
  const ActivityItem({required this.id, required this.fields});

  final int id;
  final Map<String, String> fields;

  factory ActivityItem.fromJson(Map<String, dynamic> json) {
    final map = <String, String>{};
    for (final entry in json.entries) {
      if (entry.key == 'id') continue;
      map[entry.key] = entry.value?.toString() ?? '';
    }
    return ActivityItem(id: (json['id'] as num?)?.toInt() ?? 0, fields: map);
  }
}
