import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

void main() {
  runApp(MaterialApp(
    theme: ThemeData(primarySwatch: Colors.blue, useMaterial3: true),
    home: SchedulerApp(),
    debugShowCheckedModeBanner: false,
  ));
}

// --- MODELS ---
class TimeRange {
  final double start;
  final double end;
  TimeRange({required this.start, required this.end});

  Map<String, dynamic> toJson() => {'start': start, 'end': end};
  factory TimeRange.fromJson(Map<String, dynamic> json) =>
      TimeRange(start: json['start'].toDouble(), end: json['end'].toDouble());
}

class Staff {
  String name;
  Map<String, List<TimeRange>> weeklyAvailability;

  Staff({required this.name, required this.weeklyAvailability});

  Map<String, dynamic> toJson() => {
    'name': name,
    'availability': weeklyAvailability.map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList())),
  };

  factory Staff.fromJson(Map<String, dynamic> json) {
    var availabilityRaw = json['availability'] as Map<String, dynamic>;
    return Staff(
      name: json['name'],
      weeklyAvailability: availabilityRaw.map((k, v) =>
          MapEntry(k, (v as List).map((e) => TimeRange.fromJson(e)).toList())),
    );
  }

  double calculateWeeklyHours(List<Shift> shifts) {
    double total = 0;
    for (var shift in shifts) {
      shift.weeklyAssignments.forEach((day, assignedStaffs) {
        if (assignedStaffs.contains(name)) {
          total += (shift.end - shift.start);
        }
      });
    }
    return total;
  }
}

class Shift {
  final String shiftName; // Tên ca dùng để định danh
  final String displayTime; // Chuỗi hiển thị (ví dụ: 9h30-18h)
  final double start;
  final double end;
  final int neededStaff;
  final Color color;
  Map<String, List<String>> weeklyAssignments = {};

  Shift({
    required this.shiftName,
    required this.displayTime,
    required this.start,
    required this.end,
    required this.neededStaff,
    required this.color
  }) {
    for (var day in ["Thứ 2", "Thứ 3", "Thứ 4", "Thứ 5", "Thứ 6", "Thứ 7", "Chủ Nhật"]) {
      weeklyAssignments[day] = [];
    }
  }
}

// --- UI & LOGIC ---
class SchedulerApp extends StatefulWidget {
  @override
  _SchedulerAppState createState() => _SchedulerAppState();
}

class _SchedulerAppState extends State<SchedulerApp> {
  List<Staff> staffList = [];
  final List<String> weekDays = ["Thứ 2", "Thứ 3", "Thứ 4", "Thứ 5", "Thứ 6", "Thứ 7", "Chủ Nhật"];
  final TextEditingController _nameController = TextEditingController();

  // DANH SÁCH CA LÀM ĐÃ ĐỔI HIỂN THỊ THÀNH GIỜ
  final List<Shift> shiftList = [
    Shift(shiftName: "Ca Sáng", displayTime: "9h30-18h", start: 9.5, end: 18.0, neededStaff: 2, color: Colors.blue.shade100),
    Shift(shiftName: "Ca Chiều", displayTime: "18h-23h", start: 18.0, end: 23.0, neededStaff: 2, color: Colors.green.shade100),
    Shift(shiftName: "Ca Khuya", displayTime: "23h-6h", start: 23.0, end: 30.0, neededStaff: 2, color: Colors.purple.shade100),
    Shift(shiftName: "Ca 1", displayTime: "9h30-14h30", start: 9.5, end: 14.5, neededStaff: 1, color: Colors.orange.shade100),
    Shift(shiftName: "Ca 2", displayTime: "14h-18h", start: 14.0, end: 18.0, neededStaff: 2, color: Colors.teal.shade100),
    Shift(shiftName: "Ca 3", displayTime: "22h-3h30", start: 22.0, end: 27.5, neededStaff: 2, color: Colors.red.shade100),
  ];

  @override
  void initState() { super.initState(); _loadData(); }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('staff_storage', jsonEncode(staffList.map((s) => s.toJson()).toList()));
    Map<String, dynamic> result = {};
    for (var s in shiftList) { result[s.shiftName] = s.weeklyAssignments; }
    await prefs.setString('shift_assignments', jsonEncode(result));
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    String? staffEncoded = prefs.getString('staff_storage');
    if (staffEncoded != null) {
      Iterable l = jsonDecode(staffEncoded);
      setState(() { staffList = List<Staff>.from(l.map((model) => Staff.fromJson(model))); });
    }
    String? shiftEncoded = prefs.getString('shift_assignments');
    if (shiftEncoded != null) {
      Map<String, dynamic> savedResult = jsonDecode(shiftEncoded);
      setState(() {
        for (var shift in shiftList) {
          if (savedResult.containsKey(shift.shiftName)) {
            Map<String, dynamic> days = savedResult[shift.shiftName];
            shift.weeklyAssignments = days.map((k, v) => MapEntry(k, List<String>.from(v)));
          }
        }
      });
    }
  }

  void _resetSchedule() {
    setState(() { for (var s in shiftList) { s.weeklyAssignments.forEach((k, v) => v.clear()); } });
    _saveData();
  }

  void _runWeeklyScheduler() {
    setState(() {
      // 1. Xóa lịch cũ
      for (var s in shiftList) { s.weeklyAssignments.forEach((k, v) => v.clear()); }

      for (String day in weekDays) {
        // TẠO THỨ TỰ ƯU TIÊN CA ĐỂ TỐI ƯU GIỜ
        // Ngày thường: Ưu tiên các ca ngắn (Ca 1, Ca 2) trước để tránh tốn giờ ca dài
        List<Shift> optimizedShifts = List.from(shiftList);
        if (day != "Chủ Nhật") {
          optimizedShifts.sort((a, b) => (a.end - a.start).compareTo(b.end - b.start));
        }

        for (var shift in optimizedShifts) {
          // --- LOGIC TỐI ƯU NHÂN SỰ ---
          int currentNeeded = shift.neededStaff;

          if (day == "Chủ Nhật") {
            // Chủ Nhật doanh thu cao -> Giữ nguyên hoặc tăng cường
            if (shift.shiftName == "Ca Sáng" || shift.shiftName == "Ca 1") currentNeeded = 2;
          } else {
            // NGÀY THƯỜNG: TỐI ƯU GIẢM GIỜ
            if (shift.shiftName == "Ca Sáng" || shift.shiftName == "Ca 1") {
              currentNeeded = 1; // Chỉ 1 người mở cửa
            }

            // Nếu là Ca 3 hoặc Ca Khuya ngày thường, có thể cân nhắc giảm 1 người nếu doanh thu thấp
            // (Hiện tại tôi vẫn để 2 để đảm bảo an ninh, bạn có thể sửa thành 1 ở đây)
          }

          // Sắp xếp nhân viên theo tổng giờ (công bằng)
          staffList.sort((a, b) => a.calculateWeeklyHours(shiftList).compareTo(b.calculateWeeklyHours(shiftList)));

          for (var staff in staffList) {
            if (shift.weeklyAssignments[day]!.length >= currentNeeded) break;

            var freeTimes = staff.weeklyAvailability[day] ?? [];
            bool isFree = freeTimes.any((range) => range.start <= shift.start && range.end >= shift.end);

            // CHẶN TRÙNG GIỜ (Tối ưu nhất):
            // Không cho phép nhân viên làm 2 ca nếu các ca đó bị chồng lấn thời gian
            bool timeConflict = shiftList.any((s) {
              if (!s.weeklyAssignments[day]!.contains(staff.name)) return false;
              // Kiểm tra xem ca đã nhận có bị dính giờ với ca đang xét không
              return (shift.start < s.end && shift.end > s.start);
            });

            if (isFree && !timeConflict) {
              shift.weeklyAssignments[day]!.add(staff.name);
            }
          }
        }
      }
    });
    _saveData();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text("Lịch đã tối ưu: Ưu tiên ca ngắn ngày thường để giảm quỹ giờ!"),
      backgroundColor: Colors.green,
    ));
  }

  void _showShiftSelectionDialog(String day, String staffName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Chọn giờ làm cho $staffName ($day)"),
        content: Container(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: Text("OFF (Nghỉ)", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                onTap: () {
                  setState(() { for (var s in shiftList) { s.weeklyAssignments[day]!.remove(staffName); } });
                  _saveData(); Navigator.pop(context);
                },
              ),
              ...shiftList.map((shift) => ListTile(
                tileColor: shift.color,
                title: Text(shift.displayTime),
                subtitle: Text(shift.shiftName, style: TextStyle(fontSize: 10)),
                onTap: () {
                  setState(() {
                    for (var s in shiftList) { s.weeklyAssignments[day]!.remove(staffName); }
                    shift.weeklyAssignments[day]!.add(staffName);
                  });
                  _saveData(); Navigator.pop(context);
                },
              )).toList(),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    double totalStoreHours = 0;
    for (var s in staffList) { totalStoreHours += s.calculateWeeklyHours(shiftList); }

    return Scaffold(
      appBar: AppBar(
        title: Text("Quản Lý Giờ Làm"),
        backgroundColor: Colors.blue.shade200,
        actions: [
          IconButton(icon: Icon(Icons.delete_sweep, color: Colors.red), onPressed: _resetSchedule),
          ElevatedButton(onPressed: _runWeeklyScheduler, child: Text("Xếp Lịch Tự Động")),
          SizedBox(width: 10),
        ],
      ),
      body: Column(
        children: [
          _buildInputSection(),
          _buildStaffChips(),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columnSpacing: 8,
                  dataRowMinHeight: 55,
                  dataRowMaxHeight: 65,
                  border: TableBorder.all(color: Colors.grey.shade300),
                  columns: [
                    DataColumn(label: Text("Tên NV")),
                    ...weekDays.map((day) => DataColumn(label: Text(day))),
                    DataColumn(label: Text("Tổng Giờ")),
                  ],
                  rows: staffList.map((staff) {
                    double pTotal = staff.calculateWeeklyHours(shiftList);
                    return DataRow(cells: [
                      DataCell(Text(staff.name, style: TextStyle(fontWeight: FontWeight.bold))),
                      ...weekDays.map((day) {
                        Shift? assigned;
                        for (var s in shiftList) { if (s.weeklyAssignments[day]!.contains(staff.name)) { assigned = s; break; } }
                        return DataCell(
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _showShiftSelectionDialog(day, staff.name),
                            child: Container(
                              width: 85,
                              height: double.infinity,
                              alignment: Alignment.center,
                              color: assigned?.color ?? Colors.transparent,
                              child: Text(
                                assigned == null ? "OFF" : assigned.displayTime,
                                style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: assigned == null ? FontWeight.normal : FontWeight.bold,
                                    color: assigned == null ? Colors.grey : Colors.black
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                      DataCell(Text("${pTotal}h", style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold))),
                    ]);
                  }).toList(),
                ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(12),
            color: Colors.blue.shade50,
            child: Text("Tổng quỹ giờ tuần: ${totalStoreHours}h", textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold)),
          )
        ],
      ),
    );
  }

  Widget _buildInputSection() {
    return Padding(
      padding: EdgeInsets.all(8.0),
      child: Row(
        children: [
          Expanded(child: TextField(controller: _nameController, decoration: InputDecoration(hintText: "Thêm tên nhân viên...", border: OutlineInputBorder(), isDense: true))),
          IconButton(icon: Icon(Icons.add_circle, color: Colors.blue, size: 30), onPressed: () {
            if (_nameController.text.isEmpty) return;
            setState(() => staffList.add(Staff(name: _nameController.text, weeklyAvailability: {})));
            _nameController.clear(); _saveData();
          }),
        ],
      ),
    );
  }

  Widget _buildStaffChips() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8),
      width: double.infinity,
      child: Wrap(
        spacing: 6,
        children: staffList.map((s) => InputChip(
          label: Text(s.name),
          onPressed: () => _showAvailabilityPicker(s),
          onDeleted: () { setState(() => staffList.remove(s)); _saveData(); },
        )).toList(),
      ),
    );
  }

  void _showAvailabilityPicker(Staff staff) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text("Cài đặt giờ rảnh cho ${staff.name}", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ),
          ...weekDays.map((day) => ListTile(
            leading: Icon(Icons.access_time, color: Colors.blue),
            title: Text(day),
            subtitle: Text(staff.weeklyAvailability.containsKey(day) ? "Đã cài" : "Chưa cài"),
            trailing: staff.weeklyAvailability.containsKey(day) ? Icon(Icons.check_circle, color: Colors.green) : null,
            onTap: () async {
              Navigator.pop(ctx);
              TimeOfDay? s = await showTimePicker(context: context, initialTime: TimeOfDay(hour: 9, minute: 30));
              if (s == null) return;
              TimeOfDay? e = await showTimePicker(context: context, initialTime: TimeOfDay(hour: 23, minute: 0));
              if (e != null) {
                setState(() {
                  double start = s.hour + s.minute/60;
                  double end = e.hour + e.minute/60;
                  if (end < start) end += 24;
                  staff.weeklyAvailability[day] = [TimeRange(start: start, end: end)];
                });
                _saveData();
              }
            },
          )).toList(),
        ],
      ),
    );
  }
}