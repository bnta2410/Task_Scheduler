class Shift {
  String shiftName;
  double start;
  double end;
  int neededStaff;
  List<String> assignedStaff = [];

  Shift({
    required this.shiftName,
    required this.start,
    required this.end,
    required this.neededStaff,
  });
}