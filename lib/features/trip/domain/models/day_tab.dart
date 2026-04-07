class DayTab {
  const DayTab({required this.name});

  final String name;

  factory DayTab.fromJson(Map<String, dynamic> json) {
    return DayTab(name: json['name']?.toString() ?? '');
  }
}
