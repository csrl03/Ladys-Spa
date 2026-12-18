import '../core/models.dart';

/// Formats an integer amount as Colombian pesos: `$ 65.000`.
String formatCop(num value) {
  final n = value.round();
  final negative = n < 0;
  final digits = n.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return '${negative ? '-' : ''}\$ ${buf.toString()}';
}

const List<String> _months = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

const List<String> _monthsShort = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
const List<String> _weekdays = ['domingo', 'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado'];
const List<String> _weekdaysShort = ['Dom', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb'];

DateTime parseISODate(String iso) {
  final parts = iso.substring(0, 10).split('-');
  final y = int.tryParse(parts[0]) ?? 2000;
  final m = int.tryParse(parts.length > 1 ? parts[1] : '1') ?? 1;
  final d = int.tryParse(parts.length > 2 ? parts[2] : '1') ?? 1;
  return DateTime(y, m, d, 12);
}

String toISODate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String addDaysISO(String iso, int days) {
  final d = parseISODate(iso);
  return toISODate(DateTime(d.year, d.month, d.day + days, 12));
}

int weekdayOfISO(String iso) => parseISODate(iso).weekday % 7; // 0 = Sunday ... 6 = Saturday

String firstDayOfMonth(String iso) => '${iso.substring(0, 7)}-01';

String addMonthsISO(String iso, int months) {
  final d = parseISODate(firstDayOfMonth(iso));
  return toISODate(DateTime(d.year, d.month + months, 1, 12));
}

int daysInMonth(String iso) {
  final parts = iso.split('-');
  final y = int.tryParse(parts[0]) ?? 2000;
  final m = int.tryParse(parts.length > 1 ? parts[1] : '1') ?? 1;
  return DateTime(y, m + 1, 0, 12).day;
}

String dateLongEs(String iso) {
  final d = parseISODate(iso);
  return '${_weekdays[d.weekday % 7]} ${d.day} de ${_months[d.month - 1]}';
}

String dateMediumEs(String iso) {
  final d = parseISODate(iso);
  return '${d.day} de ${_monthsShort[d.month - 1]} ${d.year}';
}

String dateShortEs(String iso) {
  final d = parseISODate(iso);
  return '${d.day} ${_monthsShort[d.month - 1]}';
}

String monthNameEs(String iso) {
  final d = parseISODate(iso);
  return '${_months[d.month - 1]} ${d.year}';
}

String monthShortEs(String iso) => _monthsShort[parseISODate(iso).month - 1];

String weekdayShortEs(String iso) => _weekdaysShort[parseISODate(iso).weekday % 7];

String weekdayLongEs(String iso) => _weekdays[parseISODate(iso).weekday % 7];

String capitalize(String text) => text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

int timeToMinutes(String time) {
  final parts = time.substring(0, 5).split(':');
  final h = int.tryParse(parts[0]) ?? 0;
  final m = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
  return h * 60 + m;
}

String minutesToTime(int total) {
  final h = (total ~/ 60) % 24;
  final m = total % 60;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}

String time12(String time) {
  final minutes = timeToMinutes(time);
  final h24 = minutes ~/ 60;
  final m = minutes % 60;
  final suffix = h24 >= 12 ? 'p. m.' : 'a. m.';
  final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
  return '$h12:${m.toString().padLeft(2, '0')} $suffix';
}

String timeRange12(String start, String end) => '${time12(start)} – ${time12(end)}';

String durationLabel(int minutes) {
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}

String normalizePhone(String raw) => raw.replaceAll(RegExp(r'\D'), '');

/// Normalizes a Colombian mobile number, stripping the +57 / 57 prefix.
String normalizeCoPhone(String raw) {
  var digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 12 && digits.startsWith('57')) digits = digits.substring(2);
  return digits;
}

String formatPhone(String phone) {
  final digits = normalizePhone(phone);
  if (digits.length != 10) return phone;
  return '${digits.substring(0, 3)} ${digits.substring(3, 6)} ${digits.substring(6)}';
}

String formatRelativeDay(String iso, String todayISO) {
  if (iso == todayISO) return 'Hoy';
  if (iso == addDaysISO(todayISO, 1)) return 'Mañana';
  if (iso == addDaysISO(todayISO, -1)) return 'Ayer';
  return capitalize(dateLongEs(iso));
}

/// First 6 characters of the appointment id (hyphens ignored), uppercase.
String shortCode(String id) {
  final clean = id.replaceAll('-', '');
  return (clean.length >= 6 ? clean.substring(0, 6) : clean).toUpperCase();
}

class StatusMeta {
  const StatusMeta(this.label, this.fg, this.bg);
  final String label;
  final int fg;
  final int bg;
}

const Map<AppointmentStatus, StatusMeta> kStatusMeta = {
  AppointmentStatus.pending: StatusMeta('Pendiente', 0xFFB7791F, 0xFFFFF4DD),
  AppointmentStatus.confirmed: StatusMeta('Confirmada', 0xFF1F7A5C, 0xFFDFF5EC),
  AppointmentStatus.completed: StatusMeta('Atendida', 0xFF4A5568, 0xFFEDF0F4),
  AppointmentStatus.cancelled: StatusMeta('Cancelada', 0xFFB23A48, 0xFFFBE4E6),
  AppointmentStatus.noShow: StatusMeta('No asistió', 0xFF7A4B12, 0xFFF3E7D2),
};
