import type { AppointmentStatus } from './types';

export const COP = new Intl.NumberFormat('es-CO', {
  style: 'currency',
  currency: 'COP',
  maximumFractionDigits: 0,
});

export function formatCop(value: number): string {
  return COP.format(value).replace(/\u00a0/g, ' ');
}

const MONTHS = [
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

const MONTHS_SHORT = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
const WEEKDAYS = ['domingo', 'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado'];
const WEEKDAYS_SHORT = ['Dom', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb'];

export function parseISODate(iso: string): Date {
  const [y, m, d] = iso.slice(0, 10).split('-').map(Number);
  return new Date(y, (m || 1) - 1, d || 1, 12, 0, 0, 0);
}

export function toISODate(date: Date): string {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, '0');
  const d = String(date.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

export function addDaysISO(iso: string, days: number): string {
  const d = parseISODate(iso);
  d.setDate(d.getDate() + days);
  return toISODate(d);
}

export function weekdayOfISO(iso: string): number {
  return parseISODate(iso).getDay();
}

export function monthKeyOf(iso: string): string {
  return iso.slice(0, 7);
}

export function firstDayOfMonth(iso: string): string {
  return `${iso.slice(0, 7)}-01`;
}

export function addMonthsISO(iso: string, months: number): string {
  const d = parseISODate(firstDayOfMonth(iso));
  d.setMonth(d.getMonth() + months);
  return toISODate(d);
}

export function daysInMonth(iso: string): number {
  const [y, m] = iso.split('-').map(Number);
  return new Date(y, m, 0, 12).getDate();
}

export function dateLongEs(iso: string): string {
  const d = parseISODate(iso);
  return `${WEEKDAYS[d.getDay()]} ${d.getDate()} de ${MONTHS[d.getMonth()]}`;
}

export function dateMediumEs(iso: string): string {
  const d = parseISODate(iso);
  return `${d.getDate()} de ${MONTHS_SHORT[d.getMonth()]} ${d.getFullYear()}`;
}

export function dateShortEs(iso: string): string {
  const d = parseISODate(iso);
  return `${d.getDate()} ${MONTHS_SHORT[d.getMonth()]}`;
}

export function monthNameEs(iso: string): string {
  const d = parseISODate(iso);
  return `${MONTHS[d.getMonth()]} ${d.getFullYear()}`;
}

export function monthShortEs(iso: string): string {
  const d = parseISODate(iso);
  return MONTHS_SHORT[d.getMonth()];
}

export function weekdayShortEs(iso: string): string {
  return WEEKDAYS_SHORT[parseISODate(iso).getDay()];
}

export function weekdayLongEs(iso: string): string {
  return WEEKDAYS[parseISODate(iso).getDay()];
}

export function capitalize(text: string): string {
  return text.charAt(0).toUpperCase() + text.slice(1);
}

export function timeToMinutes(time: string): number {
  const [h, m] = time.slice(0, 5).split(':').map(Number);
  return h * 60 + m;
}

export function minutesToTime(total: number): string {
  const h = Math.floor(total / 60) % 24;
  const m = total % 60;
  return `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}`;
}

export function time12(time: string): string {
  const minutes = timeToMinutes(time);
  const h24 = Math.floor(minutes / 60);
  const m = minutes % 60;
  const suffix = h24 >= 12 ? 'p. m.' : 'a. m.';
  const h12 = h24 % 12 === 0 ? 12 : h24 % 12;
  return `${h12}:${String(m).padStart(2, '0')} ${suffix}`;
}

export function timeRange12(start: string, end: string): string {
  return `${time12(start)} – ${time12(end)}`;
}

export function durationLabel(minutes: number): string {
  if (minutes < 60) return `${minutes} min`;
  const h = Math.floor(minutes / 60);
  const m = minutes % 60;
  return m === 0 ? `${h} h` : `${h} h ${m} min`;
}

export function normalizePhone(raw: string): string {
  return raw.replace(/\D/g, '');
}

export function formatPhone(phone: string): string {
  const digits = normalizePhone(phone);
  if (digits.length !== 10) return phone;
  return `${digits.slice(0, 3)} ${digits.slice(3, 6)} ${digits.slice(6)}`;
}

export function formatRelativeDay(iso: string, todayISO: string): string {
  if (iso === todayISO) return 'Hoy';
  if (iso === addDaysISO(todayISO, 1)) return 'Mañana';
  if (iso === addDaysISO(todayISO, -1)) return 'Ayer';
  return capitalize(dateLongEs(iso));
}

export function shortCode(id: string): string {
  return id.replace(/-/g, '').slice(0, 6).toUpperCase();
}

export const STATUS_META: Record<AppointmentStatus, { label: string; tone: string }> = {
  pending: { label: 'Pendiente', tone: 'warning' },
  confirmed: { label: 'Confirmada', tone: 'success' },
  completed: { label: 'Atendida', tone: 'neutral' },
  cancelled: { label: 'Cancelada', tone: 'danger' },
  no_show: { label: 'No asistió', tone: 'muted' },
};
