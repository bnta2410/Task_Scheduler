class TimeRange {
  final double start;
  final double end;
  final int weekday; // 1 (Thứ 2) đến 7 (CN)

  TimeRange({required this.start, required this.end, required this.weekday});

  Map<String, dynamic> toJson() => {'start': start, 'end': end, 'weekday': weekday};
  factory TimeRange.fromJson(Map<String, dynamic> json) =>
      TimeRange(start: json['start'], end: json['end'], weekday: json['weekday']);
}

class Staff {
  String name;
  // Key là tên thứ (Thứ 2, Thứ 3...), Value là danh sách khung giờ rảnh
  Map<String, List<TimeRange>> weeklyAvailability;
  double totalHours = 0;

  Staff({required this.name, required this.weeklyAvailability});
}