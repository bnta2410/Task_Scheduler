import '../model/staff_model.dart';
import '../model/shift_model.dart';

class SchedulerLogic {
  static void assignShifts(List<Staff> allStaff, List<Shift> allShifts, String dayOfWeek) {
    for (var s in allShifts) s.assignedStaff = [];
    for (var st in allStaff) st.totalHours = 0;

    // Sắp xếp nhân viên theo tổng giờ làm để công bằng
    allStaff.sort((a, b) => a.totalHours.compareTo(b.totalHours));
    for (var staff in allStaff) {
      var freeRanges = staff.weeklyAvailability[dayOfWeek] ?? [];

      for (var shift in allShifts) {
        if (shift.assignedStaff.length >= shift.neededStaff) continue;

        // Kiểm tra nếu nhân viên này đã làm ca nào chưa
        // Nếu muốn "Duy nhất gộp ca liên tục", ta kiểm tra tính liên tục ở đây
        bool isFree = freeRanges.any((range) => range.start <= shift.start && range.end >= shift.end);

        if (isFree) {
          shift.assignedStaff.add(staff.name);
          // Tính toán số giờ làm để công bằng
        }
      }
    }
    for (var shift in allShifts) {
      for (var staff in allStaff) {
        if (shift.assignedStaff.length >= shift.neededStaff) break;

        // Lấy danh sách giờ rảnh của nhân viên trong ngày đang xét
        var dayFreeTimes = staff.weeklyAvailability[dayOfWeek] ?? [];

        bool isFree = dayFreeTimes.any((range) =>
        range.start <= shift.start && range.end >= shift.end);

        if (isFree) {
          // Kiểm tra xem nhân viên này đã làm ca nào trước đó chưa (tránh trùng lịch trừ khi gộp)
          // Ở đây logic mặc định: 1 người làm 1 block thời gian liên tục.
          shift.assignedStaff.add(staff.name);
          double duration = shift.end > shift.start ? (shift.end - shift.start) : (24 - shift.start + shift.end);
          staff.totalHours += duration;
        }
      }
    }
  }
}