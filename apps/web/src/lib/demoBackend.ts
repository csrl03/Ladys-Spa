import { addDaysISO, timeToMinutes } from './format';
import type {
  AdminCredentials,
  Appointment,
  AppointmentReference,
  AppointmentStatus,
  BusinessHour,
  CreateAppointmentInput,
  DataMode,
  DayAvailability,
  NewBlockInput,
  ScheduleBlock,
  Service,
  Slot,
} from './types';
import { SEED_BUSINESS_HOURS, SEED_SERVICES } from './services';
import {
  CANCEL_WINDOW_MIN,
  LEAD_TIME_MIN,
  MAX_ADVANCE_DAYS,
  bogotaNow,
  computeMonthAvailability,
  computeSlots,
} from './schedule';
import { SITE } from './site';

export class BackendError extends Error {
  code?: string;
  constructor(message: string, code?: string) {
    super(message);
    this.name = 'BackendError';
    this.code = code;
  }
}

export const MAX_REFERENCE_FILES = 3;
export const MAX_REFERENCE_BYTES = 5 * 1024 * 1024;
export const ACCEPTED_IMAGE_TYPES = ['image/jpeg', 'image/png', 'image/webp'];

export function validateReferenceFile(file: File): string | null {
  if (!ACCEPTED_IMAGE_TYPES.includes(file.type)) {
    return `${file.name}: usa una imagen JPG, PNG o WebP.`;
  }
  if (file.size > MAX_REFERENCE_BYTES) {
    return `${file.name}: supera el límite de 5 MB.`;
  }
  return null;
}

export async function compressImageToDataUrl(file: File, maxDim = 1000, quality = 0.78): Promise<string> {
  const dataUrl = await new Promise<string>((resolve, reject) => {
    const reader = new FileReader();
    reader.onerror = () => reject(new Error('No se pudo leer la imagen.'));
    reader.onload = () => resolve(String(reader.result));
    reader.readAsDataURL(file);
  });

  try {
    const img = await new Promise<HTMLImageElement>((resolve, reject) => {
      const image = new Image();
      image.onload = () => resolve(image);
      image.onerror = () => reject(new Error('No se pudo procesar la imagen.'));
      image.src = dataUrl;
    });
    const scale = Math.min(1, maxDim / Math.max(img.width, img.height));
    const w = Math.max(1, Math.round(img.width * scale));
    const h = Math.max(1, Math.round(img.height * scale));
    const canvas = document.createElement('canvas');
    canvas.width = w;
    canvas.height = h;
    const ctx = canvas.getContext('2d');
    if (!ctx) return dataUrl;
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(0, 0, w, h);
    ctx.drawImage(img, 0, 0, w, h);
    return canvas.toDataURL('image/jpeg', quality);
  } catch {
    return dataUrl;
  }
}

// ---------------------------------------------------------------------------
// Backend contract
// ---------------------------------------------------------------------------
export interface BookingBackend {
  mode: DataMode;
  listServices(): Promise<Service[]>;
  getAvailability(date: string, serviceId: string): Promise<Slot[]>;
  getMonthAvailability(month: string, serviceId: string): Promise<DayAvailability[]>;
  createAppointment(input: CreateAppointmentInput): Promise<Appointment>;
  lookupAppointments(phone: string): Promise<Appointment[]>;
  cancelAppointment(id: string, phone: string): Promise<Appointment>;
  saveQuizSubmission(answers: Record<string, string>, resultKeys: string[], topKey: string, source: string): Promise<void>;
  subscribeAvailability(cb: () => void): () => void;
  adminSignIn(credentials: AdminCredentials): Promise<void>;
  adminSignOut(): Promise<void>;
  adminHasSession(): Promise<boolean>;
  adminListAppointments(from: string, to: string): Promise<Appointment[]>;
  adminUpdateStatus(id: string, status: AppointmentStatus): Promise<Appointment>;
  adminListBlocks(from: string, to: string): Promise<ScheduleBlock[]>;
  adminAddBlock(input: NewBlockInput): Promise<ScheduleBlock>;
  adminDeleteBlock(id: string): Promise<void>;
  adminSubscribe(cb: () => void): () => void;
}

export interface RuleInputs {
  services: Service[];
  hours: BusinessHour[];
}

// ---------------------------------------------------------------------------
// Demo backend (localStorage + BroadcastChannel)
// ---------------------------------------------------------------------------
const DEMO_KEY = 'ladysspa_demo_v1';
const DEMO_ADMIN_KEY = 'ladysspa_demo_admin_v1';
const CHANNEL_NAME = 'ladysspa_demo_sync_v1';

interface DemoState {
  version: 1;
  seededOn: string;
  appointments: Appointment[];
  blocks: ScheduleBlock[];
  quizSubmissions: { id: string; answers: Record<string, string>; resultKeys: string[]; topKey: string; source: string; createdAt: string }[];
}

function seedState(): DemoState {
  const now = bogotaNow();
  const hours = SEED_BUSINESS_HOURS;
  const blocks: ScheduleBlock[] = [];
  const appointments: Appointment[] = [];

  const svc = (slug: string): Service => {
    const s = SEED_SERVICES.find((x) => x.slug === slug);
    if (!s) throw new Error(`Seed service ${slug} missing`);
    return s;
  };
  const makeRef = (i: number): AppointmentReference => ({ id: `seed-ref-${i}`, name: `referencia-${i}.jpg` });

  const addUpcoming = (
    slug: string,
    startOffset: number,
    preferredTime: string,
    name: string,
    phone: string,
    email: string,
    status: AppointmentStatus,
    notes: string,
    recommendationKey: string | null,
    refCount: number,
    source: Appointment['source'] = 'web',
  ) => {
    const service = svc(slug);
    let chosenDate = '';
    let chosenSlot: Slot | undefined;
    for (let offset = startOffset; offset < startOffset + 14 && !chosenSlot; offset++) {
      const date = addDaysISO(now.date, offset);
      const slots = computeSlots({ date, service, appointments, blocks, hours, now });
      const free = slots.filter((s) => s.available);
      if (free.length === 0) continue;
      chosenSlot = free.find((s) => s.time === preferredTime) ?? free[Math.floor(free.length / 2)];
      chosenDate = date;
    }
    if (!chosenSlot) return;
    const refs = Array.from({ length: refCount }, (_, i) => makeRef(appointments.length * 3 + i + 1));
    appointments.push({
      id: `seed-${appointments.length + 1}-${chosenDate.replace(/-/g, '')}`,
      serviceId: service.id,
      serviceSlug: service.slug,
      serviceName: service.name,
      servicePriceCop: service.priceCop,
      serviceDurationMin: service.durationMin,
      date: chosenDate,
      startTime: chosenSlot.time,
      endTime: chosenSlot.endTime,
      customerName: name,
      customerPhone: phone,
      customerEmail: email,
      notes,
      status,
      source,
      recommendationKey,
      createdAt: new Date(Date.now() - (10 - appointments.length) * 36e5).toISOString(),
      references: refs,
    });
  };

  addUpcoming('semipermanente', 1, '10:00', 'Valentina Ríos', '3001234567', 'valentina@example.com', 'confirmed', 'Look glazed con french blanco, por favor.', 'glazed-muse', 1);
  addUpcoming('acrilicas', 2, '14:00', 'Laura Gómez', '3105550199', 'laura@example.com', 'pending', 'Quiere largo medio y forma almendra.', 'aurora-bloom', 2, 'android');
  addUpcoming('pedicura-semi', 3, '09:30', 'Mariana Torres', '3154447788', 'mariana@example.com', 'confirmed', 'Diseño coral con flores blancas.', 'solar-coral', 0);
  addUpcoming('manicura-spa', 1, '15:00', 'Daniela Pérez', '3126667788', 'daniela@example.com', 'pending', '', null, 0);

  // A completed example in the past
  const pastDate = addDaysISO(now.date, now.date > addDaysISO(now.date, -6) ? -6 : -5);
  if (pastDate < now.date) {
    const manicure = svc('manicura-spa');
    appointments.push({
      id: 'seed-past-1',
      serviceId: manicure.id,
      serviceSlug: manicure.slug,
      serviceName: manicure.name,
      servicePriceCop: manicure.priceCop,
      serviceDurationMin: manicure.durationMin,
      date: pastDate,
      startTime: '11:00',
      endTime: '11:45',
      customerName: 'Sofía Martínez',
      customerPhone: '3012223344',
      customerEmail: 'sofia@example.com',
      notes: '',
      status: 'completed',
      source: 'web',
      recommendationKey: null,
      createdAt: new Date(Date.now() - 8 * 864e5).toISOString(),
      references: [],
    });
  }

  // One demo block to showcase admin blocking (next open day, 16:00–17:00).
  for (let offset = 4; offset < 12; offset++) {
    const date = addDaysISO(now.date, offset);
    const wd = new Date(`${date}T12:00:00`).getDay();
    if (wd >= 1 && wd <= 5) {
      blocks.push({
        id: 'seed-block-1',
        date,
        startTime: '16:00',
        endTime: '17:00',
        reason: 'Capacitación del equipo',
      });
      break;
    }
  }

  return {
    version: 1,
    seededOn: now.date,
    appointments,
    blocks,
    quizSubmissions: [],
  };
}

export class DemoBackend implements BookingBackend {
  readonly mode = 'demo' as const;
  private memoryState: DemoState | null = null;
  private listeners = new Set<() => void>();
  private channel: BroadcastChannel | null = null;
  private adminFlag = false;
  private storageHandler: ((e: StorageEvent) => void) | null = null;

  constructor() {
    if (typeof window !== 'undefined') {
      try {
        this.channel = new BroadcastChannel(CHANNEL_NAME);
        this.channel.onmessage = () => this.emitLocal();
      } catch {
        this.channel = null;
      }
      this.storageHandler = (e: StorageEvent) => {
        if (e.key === DEMO_KEY) this.emitLocal();
      };
      window.addEventListener('storage', this.storageHandler);
    }
  }

  private readState(): DemoState {
    if (typeof window === 'undefined') return this.memoryState ?? (this.memoryState = seedState());
    try {
      const raw = window.localStorage.getItem(DEMO_KEY);
      if (raw) {
        const parsed = JSON.parse(raw) as DemoState;
        if (parsed && parsed.version === 1 && Array.isArray(parsed.appointments)) {
          // Re-seed if the stored demo data is older than 14 days, so dates never look stale.
          if (parsed.seededOn && addDaysISO(parsed.seededOn, 14) >= bogotaNow().date) {
            return parsed;
          }
        }
      }
    } catch {
      // corrupted storage: fall through and reseed
    }
    const seeded = seedState();
    this.writeState(seeded, false);
    return seeded;
  }

  private writeState(state: DemoState, notify = true): void {
    this.memoryState = state;
    if (typeof window !== 'undefined') {
      try {
        window.localStorage.setItem(DEMO_KEY, JSON.stringify(state));
      } catch {
        // Storage full: state still lives in memory for this tab.
      }
    }
    if (notify) {
      this.emitLocal();
      this.channel?.postMessage({ type: 'changed' });
    }
  }

  private emitLocal(): void {
    for (const cb of this.listeners) {
      try {
        cb();
      } catch {
        // listener errors must not break the notifier loop
      }
    }
  }

  private addListener(cb: () => void): () => void {
    this.listeners.add(cb);
    return () => this.listeners.delete(cb);
  }

  async listServices(): Promise<Service[]> {
    return SEED_SERVICES.slice().sort((a, b) => a.sortOrder - b.sortOrder);
  }

  async getAvailability(date: string, serviceId: string): Promise<Slot[]> {
    const service = SEED_SERVICES.find((s) => s.id === serviceId || s.slug === serviceId);
    if (!service) return [];
    const state = this.readState();
    return computeSlots({
      date,
      service,
      appointments: state.appointments,
      blocks: state.blocks,
      hours: SEED_BUSINESS_HOURS,
    });
  }

  async getMonthAvailability(month: string, serviceId: string): Promise<DayAvailability[]> {
    const service = SEED_SERVICES.find((s) => s.id === serviceId || s.slug === serviceId);
    if (!service) return [];
    const state = this.readState();
    return computeMonthAvailability(month, service, state.appointments, state.blocks);
  }

  async createAppointment(input: CreateAppointmentInput): Promise<Appointment> {
    const state = this.readState();
    const service = SEED_SERVICES.find((s) => s.id === input.serviceId || s.slug === input.serviceId);
    if (!service) throw new BackendError('El servicio seleccionado no está disponible.');

    const name = input.customerName.trim();
    const phone = input.customerPhone.replace(/\D/g, '');
    const email = input.customerEmail.trim().toLowerCase();
    const notes = input.notes.trim();

    if (name.length < 3 || name.length > 80) throw new BackendError('Escribe tu nombre completo (entre 3 y 80 caracteres).');
    if (!/^3\d{9}$/.test(phone)) throw new BackendError('Ingresa un número de WhatsApp colombiano de 10 dígitos (empieza por 3).');
    if (email && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) throw new BackendError('El correo electrónico no es válido.');
    if (notes.length > 500) throw new BackendError('Las notas no pueden superar 500 caracteres.');
    if (input.referenceFiles.length > MAX_REFERENCE_FILES) throw new BackendError('Puedes adjuntar hasta 3 imágenes de referencia.');

    const now = bogotaNow();
    if (!input.date || input.date < now.date) throw new BackendError('No es posible agendar en una fecha pasada.');
    if (input.date > addDaysISO(now.date, MAX_ADVANCE_DAYS)) {
      throw new BackendError('Solo puedes agendar con hasta 60 días de anticipación.');
    }
    const slots = computeSlots({
      date: input.date,
      service,
      appointments: state.appointments,
      blocks: state.blocks,
      hours: SEED_BUSINESS_HOURS,
      now,
    });
    const slot = slots.find((s) => s.time === input.startTime);
    if (!slot) throw new BackendError('El horario seleccionado no es válido para este servicio.');
    if (!slot.available) {
      if (slot.reason === 'booked' || slot.reason === 'blocked') {
        throw new BackendError('Ese horario acaba de ocuparse. Actualizamos la disponibilidad para que elijas otro.', 'conflict');
      }
      if (slot.reason === 'past') throw new BackendError('El horario elegido ya pasó o requiere al menos 1 hora de anticipación.');
      throw new BackendError('El horario seleccionado no está disponible.');
    }
    const leadMin = now.minutes + LEAD_TIME_MIN;
    if (input.date === now.date && timeToMinutes(slot.time) < leadMin) {
      throw new BackendError('El horario elegido requiere al menos 1 hora de anticipación.');
    }

    const refs: AppointmentReference[] = [];
    for (const file of input.referenceFiles) {
      const validation = validateReferenceFile(file);
      if (validation) throw new BackendError(validation);
      const dataUrl = await compressImageToDataUrl(file);
      refs.push({
        id: crypto.randomUUID(),
        name: file.name,
        url: dataUrl,
        mimeType: 'image/jpeg',
        sizeBytes: Math.round((dataUrl.length * 3) / 4),
      });
    }

    // Re-read state after async compression to avoid races with other tabs.
    const fresh = this.readState();
    const freshSlots = computeSlots({
      date: input.date,
      service,
      appointments: fresh.appointments,
      blocks: fresh.blocks,
      hours: SEED_BUSINESS_HOURS,
      now,
    });
    const freshSlot = freshSlots.find((s) => s.time === input.startTime);
    if (!freshSlot?.available) {
      throw new BackendError('Ese horario acaba de ocuparse. Actualizamos la disponibilidad para que elijas otro.', 'conflict');
    }

    const appointment: Appointment = {
      id: crypto.randomUUID(),
      serviceId: service.id,
      serviceSlug: service.slug,
      serviceName: service.name,
      servicePriceCop: service.priceCop,
      serviceDurationMin: service.durationMin,
      date: input.date,
      startTime: freshSlot.time,
      endTime: freshSlot.endTime,
      customerName: name,
      customerPhone: phone,
      customerEmail: email,
      notes,
      status: 'pending',
      source: input.source ?? 'web',
      recommendationKey: input.recommendationKey ?? null,
      createdAt: new Date().toISOString(),
      references: refs,
    };
    this.writeState({ ...fresh, appointments: [...fresh.appointments, appointment] });
    return appointment;
  }

  private withCancelFlag(appointment: Appointment, now = bogotaNow()): Appointment {
    const active = appointment.status === 'pending' || appointment.status === 'confirmed';
    let canCancel = false;
    if (active) {
      if (appointment.date > now.date) canCancel = true;
      else if (appointment.date === now.date) {
        canCancel = timeToMinutes(appointment.startTime) >= now.minutes + CANCEL_WINDOW_MIN;
      }
    }
    return { ...appointment, canCancel };
  }

  async lookupAppointments(phone: string): Promise<Appointment[]> {
    const digits = phone.replace(/\D/g, '');
    if (!/^3\d{9}$/.test(digits)) return [];
    const state = this.readState();
    const now = bogotaNow();
    return state.appointments
      .filter((a) => a.customerPhone === digits)
      .sort((a, b) => (a.date + a.startTime < b.date + b.startTime ? 1 : -1))
      .map((a) => this.withCancelFlag(a, now));
  }

  async cancelAppointment(id: string, phone: string): Promise<Appointment> {
    const digits = phone.replace(/\D/g, '');
    const state = this.readState();
    const index = state.appointments.findIndex((a) => a.id === id && a.customerPhone === digits);
    if (index < 0) throw new BackendError('No encontramos una cita con esos datos.');
    const current = this.withCancelFlag(state.appointments[index]);
    if (current.status !== 'pending' && current.status !== 'confirmed') {
      throw new BackendError('Esta cita ya no se puede cancelar.');
    }
    if (!current.canCancel) {
      throw new BackendError('Solo puedes cancelar con al menos 2 horas de anticipación. Escríbenos por WhatsApp.');
    }
    const updated: Appointment = { ...state.appointments[index], status: 'cancelled', canCancel: false };
    const appointments = state.appointments.slice();
    appointments[index] = updated;
    this.writeState({ ...state, appointments });
    return updated;
  }

  async saveQuizSubmission(
    answers: Record<string, string>,
    resultKeys: string[],
    topKey: string,
    source: string,
  ): Promise<void> {
    const state = this.readState();
    const quizSubmissions = [
      ...state.quizSubmissions,
      {
        id: crypto.randomUUID(),
        answers,
        resultKeys,
        topKey,
        source,
        createdAt: new Date().toISOString(),
      },
    ].slice(-30);
    this.writeState({ ...state, quizSubmissions }, false);
  }

  subscribeAvailability(cb: () => void): () => void {
    return this.addListener(cb);
  }

  adminSubscribe(cb: () => void): () => void {
    return this.addListener(cb);
  }

  async adminSignIn(credentials: AdminCredentials): Promise<void> {
    if ((credentials.passcode ?? '').trim() !== SITE.demoAdminPasscode) {
      throw new BackendError('Código de acceso incorrecto. En modo demo usa: ' + SITE.demoAdminPasscode);
    }
    this.adminFlag = true;
    try {
      sessionStorage.setItem(DEMO_ADMIN_KEY, '1');
    } catch {
      // ignore storage restrictions
    }
  }

  async adminSignOut(): Promise<void> {
    this.adminFlag = false;
    try {
      sessionStorage.removeItem(DEMO_ADMIN_KEY);
    } catch {
      // ignore
    }
  }

  async adminHasSession(): Promise<boolean> {
    if (this.adminFlag) return true;
    try {
      return sessionStorage.getItem(DEMO_ADMIN_KEY) === '1';
    } catch {
      return false;
    }
  }

  async adminListAppointments(from: string, to: string): Promise<Appointment[]> {
    const state = this.readState();
    return state.appointments
      .filter((a) => a.date >= from && a.date <= to)
      .sort((a, b) => (a.date + a.startTime > b.date + b.startTime ? 1 : -1))
      .map((a) => ({ ...a, references: a.references.map((r) => ({ ...r })) }));
  }

  async adminUpdateStatus(id: string, status: AppointmentStatus): Promise<Appointment> {
    const state = this.readState();
    const index = state.appointments.findIndex((a) => a.id === id);
    if (index < 0) throw new BackendError('La cita ya no existe.');
    const updated = { ...state.appointments[index], status };
    const appointments = state.appointments.slice();
    appointments[index] = updated;
    this.writeState({ ...state, appointments });
    return updated;
  }

  async adminListBlocks(from: string, to: string): Promise<ScheduleBlock[]> {
    const state = this.readState();
    return state.blocks
      .filter((b) => b.date >= from && b.date <= to)
      .sort((a, b) => (a.date + a.startTime > b.date + b.startTime ? 1 : -1));
  }

  async adminAddBlock(input: NewBlockInput): Promise<ScheduleBlock> {
    const date = input.date;
    const startTime = input.startTime.slice(0, 5);
    const endTime = input.endTime.slice(0, 5);
    const reason = input.reason.trim() || 'Bloqueo manual';
    if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) throw new BackendError('Selecciona una fecha válida.');
    if (!/^\d{2}:\d{2}$/.test(startTime) || !/^\d{2}:\d{2}$/.test(endTime)) {
      throw new BackendError('Selecciona hora de inicio y fin.');
    }
    if (timeToMinutes(endTime) <= timeToMinutes(startTime)) {
      throw new BackendError('La hora de fin debe ser mayor que la hora de inicio.');
    }
    if (reason.length > 120) throw new BackendError('El motivo no puede superar 120 caracteres.');
    const block: ScheduleBlock = { id: crypto.randomUUID(), date, startTime, endTime, reason };
    const state = this.readState();
    this.writeState({ ...state, blocks: [...state.blocks, block] });
    return block;
  }

  async adminDeleteBlock(id: string): Promise<void> {
    const state = this.readState();
    const blocks = state.blocks.filter((b) => b.id !== id);
    if (blocks.length === state.blocks.length) return;
    this.writeState({ ...state, blocks });
  }
}
