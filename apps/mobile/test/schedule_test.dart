import 'package:flutter_test/flutter_test.dart';
import 'package:ladysspa_app/core/models.dart';
import 'package:ladysspa_app/data/format.dart' as fmt;
import 'package:ladysspa_app/data/schedule.dart';

const BogotaNow _now = BogotaNow(date: '2026-12-17', time: '10:00', minutes: 600); // Thursday

Appointment _appt({
  required String date,
  required String startTime,
  required String endTime,
  AppointmentStatus status = AppointmentStatus.confirmed,
  String serviceId = 'semipermanente',
}) =>
    Appointment(
      id: 'test-${DateTime.now().microsecondsSinceEpoch}',
      serviceId: serviceId,
      serviceName: 'Semipermanente + diseño',
      servicePriceCop: 65000,
      serviceDurationMin: 75,
      date: date,
      startTime: startTime,
      endTime: endTime,
      customerName: 'Prueba',
      customerPhone: '3001234567',
      customerEmail: '',
      notes: '',
      status: status,
      source: AppointmentSource.web,
      createdAt: '2026-12-01T00:00:00Z',
    );

ScheduleBlock _block(String date, String startTime, String endTime) =>
    ScheduleBlock(id: 'b-${DateTime.now().microsecondsSinceEpoch}', date: date, startTime: startTime, endTime: endTime, reason: 'Test');

void main() {
  group('bogotaNow', () {
    test('returns the date/time in America/Bogota (UTC-5)', () {
      final result = bogotaNow(DateTime.utc(2026, 12, 17, 3, 30));
      expect(result.date, '2026-12-16');
      expect(result.time, '22:30');
      expect(result.minutes, 22 * 60 + 30);
    });

    test('handles Bogotá month rollover', () {
      final result = bogotaNow(DateTime.utc(2027, 1, 1, 2, 15));
      expect(result.date, '2026-12-31');
      expect(result.time, '21:15');
    });
  });

  group('business-hours availability', () {
    test('returns no slots on Sundays', () {
      final slots = computeSlots(
        date: '2026-12-20',
        serviceDurationMin: 75,
        appointments: const [],
        blocks: const [],
        now: _now,
      );
      expect(slots, isEmpty);
    });

    test('generates 30-min slots in both weekday blocks that fit a 75-min service', () {
      final slots = computeSlots(
        date: '2026-12-18',
        serviceDurationMin: 75,
        appointments: const [],
        blocks: const [],
        now: _now,
      );
      expect(slots, hasLength(12));
      expect(slots[0].time, '09:00');
      expect(slots[0].endTime, '10:15');
      expect(slots[0].available, isTrue);
      expect(slots[5].time, '11:30');
      expect(slots[5].endTime, '12:45');
      expect(slots[6].time, '14:00');
      expect(slots[6].endTime, '15:15');
      expect(slots[11].time, '16:30');
      expect(slots[11].endTime, '17:45');
      expect(slots[11].available, isTrue);
      expect(slots.any((s) => s.time == '13:00' || s.time == '13:30' || s.time == '17:00'), isFalse);
    });

    test('uses the Saturday 09:00-14:00 schedule', () {
      final slots = computeSlots(
        date: '2026-12-19',
        serviceDurationMin: 75,
        appointments: const [],
        blocks: const [],
        now: _now,
      );
      expect(slots.map((s) => s.time).toList(), ['09:00', '09:30', '10:00', '10:30', '11:00', '11:30', '12:00', '12:30']);
      expect(slots.every((s) => s.endTime.compareTo('14:00') <= 0), isTrue);
    });

    test('does not offer slots inside the 1-hour lead time for today', () {
      // now 10:00 → lead 11:00
      final slots = computeSlots(
        date: '2026-12-17',
        serviceDurationMin: 75,
        appointments: const [],
        blocks: const [],
        now: _now,
      );
      final byTime = {for (final s in slots) s.time: s};
      expect(byTime['09:00']!.reason, SlotReason.past);
      expect(byTime['10:00']!.reason, SlotReason.past);
      expect(byTime['10:30']!.reason, SlotReason.past);
      expect(byTime['11:00']!.reason, SlotReason.available);
      expect(byTime['11:00']!.available, isTrue);
      expect(byTime['14:00']!.reason, SlotReason.available);
    });

    test('marks every slot as past for earlier dates', () {
      final slots = computeSlots(
        date: '2026-12-16',
        serviceDurationMin: 75,
        appointments: const [],
        blocks: const [],
        now: _now,
      );
      expect(slots, isNotEmpty);
      expect(slots.every((s) => s.reason == SlotReason.past && !s.available), isTrue);
    });

    test('marks slots beyond the 60-day horizon', () {
      final slots = computeSlots(
        date: '2027-02-16',
        serviceDurationMin: 75,
        appointments: const [],
        blocks: const [],
        now: _now,
      );
      expect(slots, isNotEmpty);
      expect(slots.every((s) => s.reason == SlotReason.horizon && !s.available), isTrue);
      expect(kMaxAdvanceDays, 60);
      // +60 days is still bookable (2026-12-17 + 60 = 2027-02-15, a Monday).
      final lastDay = computeSlots(
        date: '2027-02-15',
        serviceDurationMin: 75,
        appointments: const [],
        blocks: const [],
        now: _now,
      );
      expect(lastDay.any((s) => s.available), isTrue);
    });

    test('marks slots overlapping active appointments as booked (half-open intervals)', () {
      final appointments = [_appt(date: '2026-12-18', startTime: '10:00', endTime: '11:15')];
      final slots = computeSlots(
        date: '2026-12-18',
        serviceDurationMin: 75,
        appointments: appointments,
        blocks: const [],
        now: _now,
      );
      final byTime = {for (final s in slots) s.time: s.reason};
      expect(byTime['09:00'], SlotReason.booked); // 09:00-10:15 overlaps 10:00-11:15
      expect(byTime['09:30'], SlotReason.booked);
      expect(byTime['10:00'], SlotReason.booked);
      expect(byTime['10:30'], SlotReason.booked);
      expect(byTime['11:00'], SlotReason.booked); // 11:00-12:15 overlaps until 11:15
      expect(byTime['11:30'], SlotReason.available); // starts exactly at 11:15 → no overlap
      expect(byTime['14:00'], SlotReason.available);
    });

    test('pending appointments also occupy; cancelled, completed and no-show do not', () {
      final pending = [_appt(date: '2026-12-18', startTime: '09:00', endTime: '10:15', status: AppointmentStatus.pending)];
      final pendingSlots = computeSlots(
        date: '2026-12-18',
        serviceDurationMin: 75,
        appointments: pending,
        blocks: const [],
        now: _now,
      );
      expect(pendingSlots.firstWhere((s) => s.time == '09:00').reason, SlotReason.booked);

      final ignored = [
        _appt(date: '2026-12-18', startTime: '09:00', endTime: '13:00', status: AppointmentStatus.cancelled),
        _appt(date: '2026-12-18', startTime: '09:00', endTime: '13:00', status: AppointmentStatus.completed),
        _appt(date: '2026-12-18', startTime: '09:00', endTime: '13:00', status: AppointmentStatus.noShow),
      ];
      final slots = computeSlots(
        date: '2026-12-18',
        serviceDurationMin: 75,
        appointments: ignored,
        blocks: const [],
        now: _now,
      );
      expect(slots.where((s) => s.available), hasLength(12));
    });

    test('marks slots overlapping schedule blocks as blocked', () {
      final blocks = [_block('2026-12-18', '14:00', '15:00')];
      final slots = computeSlots(
        date: '2026-12-18',
        serviceDurationMin: 75,
        appointments: const [],
        blocks: blocks,
        now: _now,
      );
      final byTime = {for (final s in slots) s.time: s.reason};
      expect(byTime['14:00'], SlotReason.blocked);
      expect(byTime['14:30'], SlotReason.blocked);
      expect(byTime['15:00'], SlotReason.available); // starts exactly at block end
      expect(byTime['09:00'], SlotReason.available);
    });

    test('reflects the documented combo example: a 150-min service can be fully occupied by a few bookings', () {
      final appointments = [
        _appt(date: '2026-12-18', startTime: '10:00', endTime: '11:15'),
        _appt(date: '2026-12-18', startTime: '15:00', endTime: '15:45', serviceId: 'manicura-spa'),
      ];
      final slots = computeSlots(
        date: '2026-12-18',
        serviceDurationMin: 150,
        appointments: appointments,
        blocks: const [],
        now: _now,
      );
      expect(slots, hasLength(8));
      expect(slots.where((s) => s.available), isEmpty);
    });

    test('applies the documented reason priority: past → horizon → booked → blocked', () {
      // A past slot that is also covered by a booking stays "past".
      final appointments = [_appt(date: '2026-12-17', startTime: '09:00', endTime: '10:15')];
      final blocks = [_block('2026-12-17', '09:00', '13:00')];
      final slots = computeSlots(
        date: '2026-12-17',
        serviceDurationMin: 75,
        appointments: appointments,
        blocks: blocks,
        now: _now,
      );
      final byTime = {for (final s in slots) s.time: s.reason};
      expect(byTime['09:00'], SlotReason.past);
      expect(byTime['11:00'], SlotReason.blocked);
    });

    test('uses custom business hours when provided', () {
      final slots = computeSlots(
        date: '2026-12-18',
        serviceDurationMin: 60,
        appointments: const [],
        blocks: const [],
        hours: const [BusinessHour(5, '10:00', '12:00')],
        now: _now,
      );
      expect(slots.map((s) => s.time).toList(), ['10:00', '10:30', '11:00']);
    });
  });

  group('month summaries and helpers', () {
    test('builds month summaries consistent with daily availability', () {
      final summary = computeMonthAvailability(
        '2026-12-01',
        serviceDurationMin: 75,
        appointments: const [],
        blocks: const [],
        now: _now,
      );
      expect(summary, hasLength(31));
      final byDate = {for (final d in summary) d.date: d.availableCount};
      expect(byDate['2026-12-01'], 0); // past
      expect(byDate['2026-12-17'], 8); // today: 09:00-10:30 past → 8 left
      expect(byDate['2026-12-18'], 12);
      expect(byDate['2026-12-19'], 8); // Saturday
      expect(byDate['2026-12-20'], 0); // Sunday
      expect(byDate['2026-12-24'], 12);
      // Days beyond the 60-day horizon (2027-02-15 is the last bookable day) count 0.
      expect(byDate['2026-12-31'], 12);
    });

    test('month summary respects appointments and blocks', () {
      final appointments = [_appt(date: '2026-12-18', startTime: '10:00', endTime: '11:15')];
      final blocks = [_block('2026-12-18', '14:00', '15:00')];
      final summary = computeMonthAvailability(
        '2026-12-01',
        serviceDurationMin: 75,
        appointments: appointments,
        blocks: blocks,
        now: _now,
      );
      final byDate = {for (final d in summary) d.date: d.availableCount};
      // 5 booked candidates (09:00..11:00) + 2 blocked (14:00, 14:30) → 12 - 7 = 5.
      expect(byDate['2026-12-18'], 5);
    });

    test('exposes week and month navigation helpers', () {
      expect(weekDates('2026-12-17'), [
        '2026-12-14',
        '2026-12-15',
        '2026-12-16',
        '2026-12-17',
        '2026-12-18',
        '2026-12-19',
        '2026-12-20',
      ]);
      expect(weekDates('2026-12-20').first, '2026-12-14');
      expect(bookableMonths('2026-12-17'), ['2026-12-01', '2027-01-01', '2027-02-01']);
      expect(isDateSelectable('2026-12-17', '2026-12-17'), isTrue);
      expect(isDateSelectable('2026-12-16', '2026-12-17'), isFalse);
      expect(isDateSelectable('2027-02-15', '2026-12-17'), isTrue); // +60 days
      expect(isDateSelectable('2027-02-16', '2026-12-17'), isFalse);
      expect(currentMonthISO('2026-12-17'), '2026-12-01');
      expect(monthHasBookableDays('2027-02-01', '2026-12-17'), isTrue);
      expect(monthHasBookableDays('2027-03-01', '2026-12-17'), isFalse);
    });
  });

  group('format helpers', () {
    test('formats COP, dates, times, phone and short code', () {
      expect(fmt.formatCop(65000), '\$ 65.000');
      expect(fmt.formatCop(110000), '\$ 110.000');
      expect(fmt.dateLongEs('2026-12-18'), 'viernes 18 de diciembre');
      expect(fmt.capitalize(fmt.dateLongEs('2026-12-18')), 'Viernes 18 de diciembre');
      expect(fmt.dateMediumEs('2026-12-18'), '18 de dic 2026');
      expect(fmt.monthNameEs('2026-12-18'), 'diciembre 2026');
      expect(fmt.time12('09:00'), '9:00 a. m.');
      expect(fmt.time12('13:30'), '1:30 p. m.');
      expect(fmt.time12('14:00'), '2:00 p. m.');
      expect(fmt.timeRange12('10:00', '11:15'), '10:00 a. m. – 11:15 a. m.');
      expect(fmt.durationLabel(45), '45 min');
      expect(fmt.durationLabel(150), '2 h 30 min');
      expect(fmt.durationLabel(120), '2 h');
      expect(fmt.normalizeCoPhone('+57 300 123 4567'), '3001234567');
      expect(fmt.formatPhone('3001234567'), '300 123 4567');
      expect(fmt.shortCode('a1b2c3d4-e5f6-7890-abcd-ef1234567890'), 'A1B2C3');
      expect(fmt.shortCode('seed-1-20261218'), 'SEED120'.substring(0, 6));
      expect(fmt.weekdayOfISO('2026-12-20'), 0); // Sunday
      expect(fmt.weekdayOfISO('2026-12-19'), 6); // Saturday
      expect(fmt.addDaysISO('2026-12-31', 1), '2027-01-01');
      expect(fmt.addMonthsISO('2026-12-01', 2), '2027-02-01');
      expect(fmt.daysInMonth('2028-02-01'), 29);
    });
  });
}
