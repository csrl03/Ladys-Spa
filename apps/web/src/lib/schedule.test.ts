import { describe, expect, it } from 'vitest';
import {
  MAX_ADVANCE_DAYS,
  bogotaNow,
  bookableMonths,
  computeMonthAvailability,
  computeSlots,
  isDateSelectable,
  weekDates,
} from './schedule';
import type { Appointment, ScheduleBlock, Service } from './types';

const semi: Pick<Service, 'durationMin'> = { durationMin: 75 };
const combo: Pick<Service, 'durationMin'> = { durationMin: 150 };
const NOW = { date: '2026-12-17', time: '10:00', minutes: 600 }; // Thursday

function appt(partial: Partial<Appointment> & Pick<Appointment, 'date' | 'startTime' | 'endTime'>): Appointment {
  return {
    id: Math.random().toString(36),
    serviceId: 'semipermanente',
    serviceName: 'Semipermanente + diseño',
    servicePriceCop: 65000,
    serviceDurationMin: 75,
    customerName: 'Prueba',
    customerPhone: '3001234567',
    customerEmail: '',
    notes: '',
    status: 'confirmed',
    source: 'web',
    createdAt: '2026-12-01T00:00:00Z',
    references: [],
    ...partial,
  };
}

function block(date: string, startTime: string, endTime: string): ScheduleBlock {
  return { id: Math.random().toString(36), date, startTime, endTime, reason: 'Test' };
}

describe('bogotaNow', () => {
  it('returns the date/time in America/Bogota (UTC-5)', () => {
    const result = bogotaNow(new Date('2026-12-17T03:30:00.000Z'));
    expect(result).toEqual({ date: '2026-12-16', time: '22:30', minutes: 22 * 60 + 30 });
  });
});

describe('business-hours availability', () => {
  it('returns no slots on Sundays', () => {
    const slots = computeSlots({ date: '2026-12-20', service: semi, appointments: [], blocks: [], now: NOW });
    expect(slots).toEqual([]);
  });

  it('generates 30-min slots in both weekday blocks that fit the service', () => {
    const slots = computeSlots({ date: '2026-12-18', service: semi, appointments: [], blocks: [], now: NOW });
    expect(slots).toHaveLength(12);
    expect(slots[0]).toMatchObject({ time: '09:00', endTime: '10:15', available: true });
    expect(slots[5]).toMatchObject({ time: '11:30', endTime: '12:45' });
    expect(slots[6]).toMatchObject({ time: '14:00', endTime: '15:15' });
    expect(slots[11]).toMatchObject({ time: '16:30', endTime: '17:45', available: true });
    expect(slots.some((s) => s.time === '13:00' || s.time === '13:30' || s.time === '17:00')).toBe(false);
  });

  it('uses the Saturday 09:00-14:00 schedule', () => {
    const slots = computeSlots({ date: '2026-12-19', service: semi, appointments: [], blocks: [], now: NOW });
    expect(slots.map((s) => s.time)).toEqual(['09:00', '09:30', '10:00', '10:30', '11:00', '11:30', '12:00', '12:30']);
    expect(slots.every((s) => s.endTime <= '14:00')).toBe(true);
  });

  it('does not offer slots inside the 1-hour lead time for today', () => {
    // now 10:00 -> lead 11:00
    const slots = computeSlots({ date: '2026-12-17', service: semi, appointments: [], blocks: [], now: NOW });
    const byTime = Object.fromEntries(slots.map((s) => [s.time, s]));
    expect(byTime['09:00'].reason).toBe('past');
    expect(byTime['10:00'].reason).toBe('past');
    expect(byTime['10:30'].reason).toBe('past');
    expect(byTime['11:00'].reason).toBe('available');
    expect(byTime['14:00'].reason).toBe('available');
  });

  it('marks every slot as past for earlier dates', () => {
    const slots = computeSlots({ date: '2026-12-16', service: semi, appointments: [], blocks: [], now: NOW });
    expect(slots.length).toBeGreaterThan(0);
    expect(slots.every((s) => s.reason === 'past' && !s.available)).toBe(true);
  });

  it('marks slots beyond the 60-day horizon', () => {
    const slots = computeSlots({ date: '2027-02-16', service: semi, appointments: [], blocks: [], now: NOW });
    expect(slots.length).toBeGreaterThan(0);
    expect(slots.every((s) => s.reason === 'horizon')).toBe(true);
    expect(MAX_ADVANCE_DAYS).toBe(60);
  });

  it('marks slots overlapping active appointments as booked (half-open intervals)', () => {
    const appointments = [appt({ date: '2026-12-18', startTime: '10:00', endTime: '11:15' })];
    const slots = computeSlots({ date: '2026-12-18', service: semi, appointments, blocks: [], now: NOW });
    const byTime = Object.fromEntries(slots.map((s) => [s.time, s.reason]));
    expect(byTime['09:00']).toBe('booked'); // 09:00-10:15 overlaps 10:00-11:15
    expect(byTime['09:30']).toBe('booked');
    expect(byTime['10:00']).toBe('booked');
    expect(byTime['10:30']).toBe('booked');
    expect(byTime['11:00']).toBe('booked'); // 11:00-12:15 overlaps until 11:15
    expect(byTime['11:30']).toBe('available'); // starts exactly at 11:15 -> no overlap
    expect(byTime['14:00']).toBe('available');
  });

  it('ignores cancelled, completed and no-show appointments', () => {
    const appointments = [
      appt({ date: '2026-12-18', startTime: '09:00', endTime: '13:00', status: 'cancelled' }),
      appt({ date: '2026-12-18', startTime: '09:00', endTime: '13:00', status: 'completed' }),
      appt({ date: '2026-12-18', startTime: '09:00', endTime: '13:00', status: 'no_show' }),
    ];
    const slots = computeSlots({ date: '2026-12-18', service: semi, appointments, blocks: [], now: NOW });
    expect(slots.filter((s) => s.available)).toHaveLength(12);
  });

  it('marks slots overlapping schedule blocks as blocked', () => {
    const blocks = [block('2026-12-18', '14:00', '15:00')];
    const slots = computeSlots({ date: '2026-12-18', service: semi, appointments: [], blocks, now: NOW });
    const byTime = Object.fromEntries(slots.map((s) => [s.time, s.reason]));
    expect(byTime['14:00']).toBe('blocked');
    expect(byTime['14:30']).toBe('blocked');
    expect(byTime['15:00']).toBe('available'); // starts exactly at block end
    expect(byTime['09:00']).toBe('available');
  });

  it('reflects the documented combo example: a 150-min service can be fully occupied by a few bookings', () => {
    const appointments = [
      appt({ date: '2026-12-18', startTime: '10:00', endTime: '11:15' }),
      appt({ date: '2026-12-18', startTime: '15:00', endTime: '15:45', serviceDurationMin: 45 }),
    ];
    const slots = computeSlots({ date: '2026-12-18', service: combo, appointments, blocks: [], now: NOW });
    expect(slots).toHaveLength(8);
    expect(slots.filter((s) => s.available)).toHaveLength(0);
  });

  it('builds month summaries consistent with daily availability', () => {
    const summary = computeMonthAvailability('2026-12-01', semi, [], [], { now: NOW });
    expect(summary).toHaveLength(31);
    const byDate = Object.fromEntries(summary.map((d) => [d.date, d.availableCount]));
    expect(byDate['2026-12-01']).toBe(0); // past
    expect(byDate['2026-12-17']).toBe(8); // today: 09:00-10:30 past -> 8 left
    expect(byDate['2026-12-18']).toBe(12);
    expect(byDate['2026-12-19']).toBe(8); // Saturday
    expect(byDate['2026-12-20']).toBe(0); // Sunday
    expect(byDate['2026-12-24']).toBe(12);
  });

  it('exposes week and month navigation helpers', () => {
    expect(weekDates('2026-12-17')).toEqual([
      '2026-12-14',
      '2026-12-15',
      '2026-12-16',
      '2026-12-17',
      '2026-12-18',
      '2026-12-19',
      '2026-12-20',
    ]);
    expect(weekDates('2026-12-20')[0]).toBe('2026-12-14');
    expect(bookableMonths('2026-12-17')).toEqual(['2026-12-01', '2027-01-01', '2027-02-01']);
    expect(isDateSelectable('2026-12-17', '2026-12-17')).toBe(true);
    expect(isDateSelectable('2026-12-16', '2026-12-17')).toBe(false);
    expect(isDateSelectable('2027-02-15', '2026-12-17')).toBe(true); // +60 days
    expect(isDateSelectable('2027-02-16', '2026-12-17')).toBe(false);
  });
});
