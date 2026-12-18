import '../core/models.dart';
import 'format.dart';
import 'services.dart';

const String kTimezone = 'America/Bogota';
const int kSlotStepMin = 30;
const int kLeadTimeMin = 60;
const int kMaxAdvanceDays = 60;
const int kCancelWindowMin = 120;

/// Colombia has no DST: America/Bogota is always UTC-5.
class BogotaNow {
  const BogotaNow({required this.date, required this.time, required this.minutes});
  final String date;
  final String time;
  final int minutes;
}

/// Current date/time in Bogotá regardless of the device timezone.
BogotaNow bogotaNow([DateTime? now]) {
  final utc = (now ?? DateTime.now()).toUtc();
  final bogota = utc.subtract(const Duration(hours: 5));
  final date = '${bogota.year.toString().padLeft(4, '0')}-${bogota.month.toString().padLeft(2, '0')}-${bogota.day.toString().padLeft(2, '0')}';
  final hour = bogota.hour % 24;
  final minute = bogota.minute;
  return BogotaNow(
    date: date,
    time: '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
    minutes: hour * 60 + minute,
  );
}

bool _overlaps(int aStart, int aEnd, int bStart, int bEnd) => aStart < bEnd && bStart < aEnd;

class SlotComputationInput {
  const SlotComputationInput({
    required this.date,
    required this.serviceDurationMin,
    required this.appointments,
    required this.blocks,
    this.hours,
    this.now,
  });

  final String date;
  final int serviceDurationMin;
  final List<Appointment> appointments;
  final List<ScheduleBlock> blocks;
  final List<BusinessHour>? hours;
  final BogotaNow? now;
}

/// Generates every candidate slot (30-min grid inside each open block where the
/// service fits) and labels it. Mirrors `public.get_availability()` in SQL.
List<Slot> computeSlots({
  required String date,
  required int serviceDurationMin,
  required List<Appointment> appointments,
  required List<ScheduleBlock> blocks,
  List<BusinessHour>? hours,
  BogotaNow? now,
}) {
  if (date.isEmpty || serviceDurationMin <= 0) return const [];
  final current = now ?? bogotaNow();
  final dayHours = (hours ?? kSeedBusinessHours).where((h) => h.weekday == weekdayOfISO(date)).toList()
    ..sort((a, b) => timeToMinutes(a.startTime).compareTo(timeToMinutes(b.startTime)));

  final activeAppointments = appointments
      .where((a) => a.date == date && (a.status == AppointmentStatus.pending || a.status == AppointmentStatus.confirmed))
      .toList();
  final dayBlocks = blocks.where((b) => b.date == date).toList();
  final horizon = addDaysISO(current.date, kMaxAdvanceDays);
  final leadMinutes = current.minutes + kLeadTimeMin;

  final slots = <Slot>[];
  for (final block in dayHours) {
    final blockStart = timeToMinutes(block.startTime);
    final blockEnd = timeToMinutes(block.endTime);
    for (var start = blockStart; start + serviceDurationMin <= blockEnd; start += kSlotStepMin) {
      final end = start + serviceDurationMin;
      SlotReason reason;
      if (date.compareTo(current.date) < 0 || (date == current.date && start < leadMinutes)) {
        reason = SlotReason.past;
      } else if (date.compareTo(horizon) > 0) {
        reason = SlotReason.horizon;
      } else if (activeAppointments.any(
        (a) => _overlaps(start, end, timeToMinutes(a.startTime), timeToMinutes(a.endTime)),
      )) {
        reason = SlotReason.booked;
      } else if (dayBlocks.any((b) => _overlaps(start, end, timeToMinutes(b.startTime), timeToMinutes(b.endTime)))) {
        reason = SlotReason.blocked;
      } else {
        reason = SlotReason.available;
      }
      slots.add(Slot(
        time: minutesToTime(start),
        endTime: minutesToTime(end),
        available: reason == SlotReason.available,
        reason: reason,
      ));
    }
  }
  return slots;
}

/// Month summary used to paint the booking calendar.
/// Mirrors `get_month_availability()`.
List<DayAvailability> computeMonthAvailability(
  String monthISO, {
  required int serviceDurationMin,
  required List<Appointment> appointments,
  required List<ScheduleBlock> blocks,
  List<BusinessHour>? hours,
  BogotaNow? now,
}) {
  final current = now ?? bogotaNow();
  final first = firstDayOfMonth(monthISO);
  final total = daysInMonth(first);
  final horizon = addDaysISO(current.date, kMaxAdvanceDays);
  final result = <DayAvailability>[];
  for (var d = 1; d <= total; d++) {
    final date = addDaysISO(first, d - 1);
    if (date.compareTo(current.date) < 0 || date.compareTo(horizon) > 0) {
      result.add(DayAvailability(date: date, availableCount: 0));
      continue;
    }
    final slots = computeSlots(
      date: date,
      serviceDurationMin: serviceDurationMin,
      appointments: appointments,
      blocks: blocks,
      hours: hours,
      now: current,
    );
    result.add(DayAvailability(date: date, availableCount: slots.where((s) => s.available).length));
  }
  return result;
}

/// Monday-based week containing anchorISO.
List<String> weekDates(String anchorISO) {
  final weekday = weekdayOfISO(anchorISO);
  final offsetToMonday = weekday == 0 ? -6 : 1 - weekday;
  final monday = addDaysISO(anchorISO, offsetToMonday);
  return List.generate(7, (i) => addDaysISO(monday, i));
}

/// Allowed booking months: current month and the next two (bounded by horizon).
List<String> bookableMonths(String nowISO) {
  final first = firstDayOfMonth(nowISO);
  return [first, addMonthsISO(first, 1), addMonthsISO(first, 2)];
}

bool monthHasBookableDays(String monthISO, String nowISO) {
  final first = firstDayOfMonth(monthISO);
  final last = addDaysISO(first, daysInMonth(first) - 1);
  final horizon = addDaysISO(nowISO, kMaxAdvanceDays);
  return last.compareTo(nowISO) >= 0 && first.compareTo(horizon) <= 0;
}

bool isDateSelectable(String dateISO, String nowISO) =>
    dateISO.compareTo(nowISO) >= 0 && dateISO.compareTo(addDaysISO(nowISO, kMaxAdvanceDays)) <= 0;

String currentMonthISO(String nowISO) => firstDayOfMonth(nowISO);
