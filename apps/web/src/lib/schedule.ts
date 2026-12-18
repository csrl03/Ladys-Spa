import {
  addDaysISO,
  addMonthsISO,
  daysInMonth,
  firstDayOfMonth,
  minutesToTime,
  timeToMinutes,
  toISODate,
  weekdayOfISO,
} from './format';
import { SEED_BUSINESS_HOURS } from './services';
import type { Appointment, BusinessHour, DayAvailability, ScheduleBlock, Service, Slot, SlotReason } from './types';

export const TIMEZONE = 'America/Bogota';
export const SLOT_STEP_MIN = 30;
export const LEAD_TIME_MIN = 60;
export const MAX_ADVANCE_DAYS = 60;
export const CANCEL_WINDOW_MIN = 120;

export interface BogotaNow {
  date: string;
  time: string;
  minutes: number;
}

const bogotaFormatter = new Intl.DateTimeFormat('en-CA', {
  timeZone: TIMEZONE,
  year: 'numeric',
  month: '2-digit',
  day: '2-digit',
  hour: '2-digit',
  minute: '2-digit',
  hourCycle: 'h23',
});

/** Current date/time in Bogotá regardless of the device timezone. */
export function bogotaNow(now: Date = new Date()): BogotaNow {
  const parts = bogotaFormatter.formatToParts(now);
  const get = (type: string) => parts.find((p) => p.type === type)?.value ?? '00';
  const date = `${get('year')}-${get('month')}-${get('day')}`;
  const hour = Number(get('hour')) % 24;
  const minute = Number(get('minute'));
  return {
    date,
    time: `${String(hour).padStart(2, '0')}:${String(minute).padStart(2, '0')}`,
    minutes: hour * 60 + minute,
  };
}

function overlaps(aStart: number, aEnd: number, bStart: number, bEnd: number): boolean {
  return aStart < bEnd && bStart < aEnd;
}

export interface SlotComputationInput {
  date: string;
  service: Pick<Service, 'durationMin'>;
  appointments: Pick<Appointment, 'date' | 'startTime' | 'endTime' | 'status'>[];
  blocks: Pick<ScheduleBlock, 'date' | 'startTime' | 'endTime'>[];
  hours?: BusinessHour[];
  now?: BogotaNow;
}

/**
 * Generates every candidate slot (30-min grid inside each open block where the
 * service fits) and labels it. Mirrors public.get_availability() in SQL.
 */
export function computeSlots({
  date,
  service,
  appointments,
  blocks,
  hours = SEED_BUSINESS_HOURS,
  now = bogotaNow(),
}: SlotComputationInput): Slot[] {
  if (!date || !service || service.durationMin <= 0) return [];

  const weekday = weekdayOfISO(date);
  const dayBlocks = hours
    .filter((h) => h.weekday === weekday)
    .slice()
    .sort((a, b) => timeToMinutes(a.startTime) - timeToMinutes(b.startTime));

  const activeAppointments = appointments.filter(
    (a) => a.date === date && (a.status === 'pending' || a.status === 'confirmed'),
  );
  const dayBlocksAdmin = blocks.filter((b) => b.date === date);
  const horizon = addDaysISO(now.date, MAX_ADVANCE_DAYS);
  const leadMinutes = now.minutes + LEAD_TIME_MIN;

  const slots: Slot[] = [];
  for (const block of dayBlocks) {
    const blockStart = timeToMinutes(block.startTime);
    const blockEnd = timeToMinutes(block.endTime);
    for (let start = blockStart; start + service.durationMin <= blockEnd; start += SLOT_STEP_MIN) {
      const end = start + service.durationMin;
      let reason: SlotReason;

      if (date < now.date || (date === now.date && start < leadMinutes)) {
        reason = 'past';
      } else if (date > horizon) {
        reason = 'horizon';
      } else if (
        activeAppointments.some((a) =>
          overlaps(start, end, timeToMinutes(a.startTime), timeToMinutes(a.endTime)),
        )
      ) {
        reason = 'booked';
      } else if (
        dayBlocksAdmin.some((b) =>
          overlaps(start, end, timeToMinutes(b.startTime), timeToMinutes(b.endTime)),
        )
      ) {
        reason = 'blocked';
      } else {
        reason = 'available';
      }

      slots.push({
        time: minutesToTime(start),
        endTime: minutesToTime(end),
        available: reason === 'available',
        reason,
      });
    }
  }
  return slots;
}

/** Month summary used to paint the booking calendar. Mirrors get_month_availability(). */
export function computeMonthAvailability(
  monthISO: string,
  service: Pick<Service, 'durationMin'>,
  appointments: SlotComputationInput['appointments'],
  blocks: SlotComputationInput['blocks'],
  opts: { hours?: BusinessHour[]; now?: BogotaNow } = {},
): DayAvailability[] {
  const hours = opts.hours ?? SEED_BUSINESS_HOURS;
  const now = opts.now ?? bogotaNow();
  const first = firstDayOfMonth(monthISO);
  const total = daysInMonth(first);
  const result: DayAvailability[] = [];
  for (let d = 1; d <= total; d++) {
    const date = addDaysISO(first, d - 1);
    if (date < now.date || date > addDaysISO(now.date, MAX_ADVANCE_DAYS)) {
      result.push({ date, availableCount: 0 });
      continue;
    }
    const slots = computeSlots({ date, service, appointments, blocks, hours, now });
    result.push({ date, availableCount: slots.filter((s) => s.available).length });
  }
  return result;
}

/** Monday-based week containing anchorISO. */
export function weekDates(anchorISO: string): string[] {
  const weekday = weekdayOfISO(anchorISO); // 0 Sun .. 6 Sat
  const offsetToMonday = weekday === 0 ? -6 : 1 - weekday;
  const monday = addDaysISO(anchorISO, offsetToMonday);
  return Array.from({ length: 7 }, (_, i) => addDaysISO(monday, i));
}

/** Allowed booking months: current month and the next two (bounded by horizon). */
export function bookableMonths(nowISO: string): string[] {
  const first = firstDayOfMonth(nowISO);
  return [first, addMonthsISO(first, 1), addMonthsISO(first, 2)];
}

export function monthHasBookableDays(monthISO: string, nowISO: string): boolean {
  const first = firstDayOfMonth(monthISO);
  const last = addDaysISO(first, daysInMonth(first) - 1);
  const horizon = addDaysISO(nowISO, MAX_ADVANCE_DAYS);
  return last >= nowISO && first <= horizon;
}

export function isDateSelectable(dateISO: string, nowISO: string): boolean {
  return dateISO >= nowISO && dateISO <= addDaysISO(nowISO, MAX_ADVANCE_DAYS);
}

export function currentMonthISO(nowISO: string): string {
  return firstDayOfMonth(nowISO);
}

export function isoFromLocalDate(date: Date): string {
  return toISODate(date);
}
