import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import { addDaysISO, timeToMinutes } from './format';
import type {
  AdminCredentials,
  Appointment,
  AppointmentReference,
  AppointmentStatus,
  CreateAppointmentInput,
  DayAvailability,
  NewBlockInput,
  ScheduleBlock,
  Service,
  Slot,
} from './types';
import {
  BackendError,
  MAX_REFERENCE_FILES,
  validateReferenceFile,
  type BookingBackend,
} from './demoBackend';
import { bogotaNow } from './schedule';

const BUCKET = 'appointment-references';
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export interface SupabaseConfig {
  url: string;
  anonKey: string;
}

export function readSupabaseConfig(): SupabaseConfig | null {
  const url = (import.meta.env.VITE_SUPABASE_URL as string | undefined)?.trim();
  const anonKey = (import.meta.env.VITE_SUPABASE_ANON_KEY as string | undefined)?.trim();
  if (!url || !anonKey) return null;
  try {
    // Accepts Supabase Cloud (https://xxx.supabase.co), custom domains and local CLI (http://127.0.0.1:54321).
    const parsed = new URL(url);
    if (parsed.protocol !== 'https:' && parsed.protocol !== 'http:') return null;
  } catch {
    return null;
  }
  return { url: url.replace(/\/$/, ''), anonKey };
}

function sbError(error: unknown, fallback = 'No pudimos completar la operación. Intenta de nuevo.'): BackendError {
  const e = error as { message?: string; code?: string; details?: string; hint?: string } | null;
  const raw = `${e?.message ?? ''} ${e?.details ?? ''}`.trim();
  if (e?.code === '23P01' || /reservado|bloqueo|ocupad/i.test(raw)) {
    return new BackendError('Ese horario acaba de ocuparse. Actualizamos la disponibilidad para que elijas otro.', 'conflict');
  }
  if (e?.code === '42501' || /row-level security|permission denied|permiso/i.test(raw)) {
    return new BackendError('No tienes permisos para realizar esta acción.', 'forbidden');
  }
  // RPC validation errors are raised with Spanish messages and SQLSTATE 22023/P0001.
  if ((e?.code === '22023' || e?.code === 'P0001') && raw) {
    return new BackendError(raw, 'validation');
  }
  if (/failed to fetch|network|fetch/i.test(raw)) {
    return new BackendError('No hay conexión con el servidor. Revisa tu internet e intenta de nuevo.', 'network');
  }
  return new BackendError(raw && raw.length < 180 ? raw : fallback, e?.code);
}

interface RpcService {
  id: string;
  slug: string;
  name: string;
  category: string;
  duration_min: number;
  price_cop: number;
  icon: string;
}

interface RpcReference {
  id: string;
  storage_path: string;
  file_name: string;
  mime_type?: string | null;
  size_bytes?: number | null;
}

interface RpcAppointment {
  id: string;
  service_id: string;
  appointment_date: string;
  start_time: string;
  end_time: string;
  status: AppointmentStatus;
  customer_name: string;
  customer_phone: string;
  customer_email: string | null;
  notes: string | null;
  source: Appointment['source'];
  recommendation_key: string | null;
  created_at: string;
  can_cancel?: boolean;
  service: RpcService;
  references?: RpcReference[];
}

function mapRpcService(raw: RpcService | null | undefined) {
  return {
    serviceSlug: raw?.slug ?? '',
    serviceName: raw?.name ?? 'Servicio',
    servicePriceCop: raw?.price_cop ?? 0,
    serviceDurationMin: raw?.duration_min ?? 60,
  };
}

function mapRpcAppointment(raw: RpcAppointment): Appointment {
  return {
    id: raw.id,
    serviceId: raw.service_id,
    ...mapRpcService(raw.service),
    date: raw.appointment_date,
    startTime: (raw.start_time ?? '').slice(0, 5),
    endTime: (raw.end_time ?? '').slice(0, 5),
    customerName: raw.customer_name,
    customerPhone: raw.customer_phone,
    customerEmail: raw.customer_email ?? '',
    notes: raw.notes ?? '',
    status: raw.status,
    source: raw.source,
    recommendationKey: raw.recommendation_key,
    createdAt: raw.created_at,
    canCancel: raw.can_cancel,
    references: (raw.references ?? []).map((r) => ({
      id: r.id,
      name: r.file_name,
      path: r.storage_path,
      mimeType: r.mime_type ?? undefined,
      sizeBytes: r.size_bytes ?? undefined,
    })),
  };
}

function mapServiceRow(row: Record<string, unknown>): Service {
  return {
    id: String(row.id),
    slug: String(row.slug),
    name: String(row.name),
    description: String(row.description ?? ''),
    category: row.category as Service['category'],
    durationMin: Number(row.duration_min),
    priceCop: Number(row.price_cop),
    icon: String(row.icon ?? 'sparkles'),
    sortOrder: Number(row.sort_order ?? 0),
    isActive: Boolean(row.is_active ?? true),
  };
}

export class SupabaseBackend implements BookingBackend {
  readonly mode = 'supabase' as const;
  private client: SupabaseClient;

  constructor(config: SupabaseConfig) {
    this.client = createClient(config.url, config.anonKey, {
      auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: false },
    });
  }

  async listServices(): Promise<Service[]> {
    const { data, error } = await this.client
      .from('services')
      .select('*')
      .eq('is_active', true)
      .order('sort_order', { ascending: true });
    if (error) throw sbError(error);
    return (data ?? []).map((row) => mapServiceRow(row as Record<string, unknown>));
  }

  async getAvailability(date: string, serviceId: string): Promise<Slot[]> {
    if (!UUID_RE.test(serviceId)) return [];
    const { data, error } = await this.client.rpc('get_availability', {
      p_date: date,
      p_service_id: serviceId,
    });
    if (error) throw sbError(error);
    return ((data ?? []) as { slot_time: string; end_time: string; available: boolean; reason: Slot['reason'] }[]).map(
      (row) => ({
        time: row.slot_time.slice(0, 5),
        endTime: row.end_time.slice(0, 5),
        available: row.available,
        reason: row.reason,
      }),
    );
  }

  async getMonthAvailability(month: string, serviceId: string): Promise<DayAvailability[]> {
    if (!UUID_RE.test(serviceId)) return [];
    const { data, error } = await this.client.rpc('get_month_availability', {
      p_month: month,
      p_service_id: serviceId,
    });
    if (error) throw sbError(error);
    return ((data ?? []) as { day: string; available_count: number }[]).map((row) => ({
      date: row.day,
      availableCount: Number(row.available_count ?? 0),
    }));
  }

  private async uploadReference(file: File): Promise<string> {
    const validation = validateReferenceFile(file);
    if (validation) throw new BackendError(validation);
    const ext = file.type === 'image/png' ? 'png' : file.type === 'image/webp' ? 'webp' : 'jpg';
    const path = `references/${bogotaNow().date}/${crypto.randomUUID()}.${ext}`;
    const { error } = await this.client.storage.from(BUCKET).upload(path, file, {
      contentType: file.type,
      upsert: false,
    });
    if (error) throw sbError(error, 'No pudimos subir una de las imágenes de referencia. Intenta de nuevo.');
    return path;
  }

  async createAppointment(input: CreateAppointmentInput): Promise<Appointment> {
    const name = input.customerName.trim();
    const phone = input.customerPhone.replace(/\D/g, '');
    const email = input.customerEmail.trim().toLowerCase();
    const notes = input.notes.trim();
    const now = bogotaNow();

    if (name.length < 3 || name.length > 80) throw new BackendError('Escribe tu nombre completo (entre 3 y 80 caracteres).');
    if (!/^3\d{9}$/.test(phone)) throw new BackendError('Ingresa un número de WhatsApp colombiano de 10 dígitos (empieza por 3).');
    if (email && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) throw new BackendError('El correo electrónico no es válido.');
    if (notes.length > 500) throw new BackendError('Las notas no pueden superar 500 caracteres.');
    if (input.referenceFiles.length > MAX_REFERENCE_FILES) throw new BackendError('Puedes adjuntar hasta 3 imágenes de referencia.');
    if (!input.date || input.date < now.date) throw new BackendError('No es posible agendar en una fecha pasada.');
    if (input.date > addDaysISO(now.date, 60)) throw new BackendError('Solo puedes agendar con hasta 60 días de anticipación.');
    if (!UUID_RE.test(input.serviceId)) throw new BackendError('El servicio seleccionado no está disponible.');
    if (input.date === now.date && timeToMinutes(input.startTime) < now.minutes + 60) {
      throw new BackendError('El horario elegido requiere al menos 1 hora de anticipación.');
    }

    const paths: string[] = [];
    for (const file of input.referenceFiles) {
      paths.push(await this.uploadReference(file));
    }

    const { data, error } = await this.client.rpc('create_appointment', {
      p_service_id: input.serviceId,
      p_date: input.date,
      p_start_time: input.startTime,
      p_customer_name: name,
      p_customer_phone: phone,
      p_customer_email: email || null,
      p_notes: notes,
      p_reference_paths: paths,
      p_source: 'web',
      p_recommendation_key: input.recommendationKey ?? null,
    });
    if (error) throw sbError(error);
    return mapRpcAppointment(data as RpcAppointment);
  }

  async lookupAppointments(phone: string): Promise<Appointment[]> {
    const digits = phone.replace(/\D/g, '');
    if (!/^3\d{9}$/.test(digits)) return [];
    const { data, error } = await this.client.rpc('lookup_appointments', { p_phone: digits });
    if (error) throw sbError(error);
    return ((data ?? []) as RpcAppointment[]).map(mapRpcAppointment);
  }

  async cancelAppointment(id: string, phone: string): Promise<Appointment> {
    const digits = phone.replace(/\D/g, '');
    const { data, error } = await this.client.rpc('cancel_appointment', {
      p_id: id,
      p_phone: digits,
    });
    if (error) throw sbError(error);
    return mapRpcAppointment(data as RpcAppointment);
  }

  async saveQuizSubmission(
    answers: Record<string, string>,
    resultKeys: string[],
    topKey: string,
    source: string,
  ): Promise<void> {
    const { error } = await this.client.rpc('save_quiz_submission', {
      p_answers: answers,
      p_result_keys: resultKeys,
      p_top_key: topKey,
      p_source: source === 'android' ? 'android' : 'web',
    });
    if (error) throw sbError(error);
  }

  subscribeAvailability(cb: () => void): () => void {
    const channel = this.client
      .channel(`ladysspa-availability-${Math.random().toString(36).slice(2, 9)}`)
      .on('postgres_changes', { event: '*', schema: 'public', table: 'calendar_occupancy' }, () => cb())
      .on('postgres_changes', { event: '*', schema: 'public', table: 'schedule_blocks' }, () => cb())
      .subscribe();
    return () => {
      void this.client.removeChannel(channel);
    };
  }

  adminSubscribe(cb: () => void): () => void {
    return this.subscribeAvailability(cb);
  }

  async adminSignIn(credentials: AdminCredentials): Promise<void> {
    const email = (credentials.email ?? '').trim();
    const password = credentials.password ?? '';
    if (!email || !password) throw new BackendError('Ingresa tu correo y contraseña.');
    const { data, error } = await this.client.auth.signInWithPassword({ email, password });
    if (error) {
      if (/invalid login credentials/i.test(error.message)) {
        throw new BackendError('Correo o contraseña incorrectos.');
      }
      throw sbError(error, 'No pudimos iniciar sesión. Intenta de nuevo.');
    }
    const userId = data.user?.id;
    if (!userId) throw new BackendError('No pudimos validar tu sesión.');
    const { data: profile, error: profileError } = await this.client
      .from('profiles')
      .select('role')
      .eq('id', userId)
      .maybeSingle();
    if (profileError || profile?.role !== 'admin') {
      await this.client.auth.signOut();
      throw new BackendError('Esta cuenta no tiene permisos de administradora.');
    }
  }

  async adminSignOut(): Promise<void> {
    await this.client.auth.signOut();
  }

  async adminHasSession(): Promise<boolean> {
    try {
      const { data } = await this.client.auth.getSession();
      const userId = data.session?.user.id;
      if (!userId) return false;
      const { data: profile, error } = await this.client
        .from('profiles')
        .select('role')
        .eq('id', userId)
        .maybeSingle();
      return !error && profile?.role === 'admin';
    } catch {
      return false;
    }
  }

  private async signReferenceUrls(references: AppointmentReference[]): Promise<AppointmentReference[]> {
    const paths = references.map((r) => r.path).filter((p): p is string => Boolean(p));
    if (paths.length === 0) return references;
    try {
      const { data, error } = await this.client.storage.from(BUCKET).createSignedUrls(paths, 3600);
      if (error || !data) return references;
      const map = new Map(data.filter((d) => d.signedUrl).map((d) => [d.path, d.signedUrl]));
      return references.map((r) => ({ ...r, url: (r.path && map.get(r.path)) || r.url }));
    } catch {
      return references;
    }
  }

  private mapAdminRow(row: Record<string, unknown>): Appointment {
    const svc = row.service as Record<string, unknown> | null;
    const refs = (row.references as Record<string, unknown>[] | null) ?? [];
    return {
      id: String(row.id),
      serviceId: String(row.service_id),
      serviceSlug: String(svc?.slug ?? ''),
      serviceName: String(svc?.name ?? 'Servicio'),
      servicePriceCop: Number(svc?.price_cop ?? 0),
      serviceDurationMin: Number(svc?.duration_min ?? 60),
      date: String(row.appointment_date),
      startTime: String(row.start_time ?? '').slice(0, 5),
      endTime: String(row.end_time ?? '').slice(0, 5),
      customerName: String(row.customer_name ?? ''),
      customerPhone: String(row.customer_phone ?? ''),
      customerEmail: String(row.customer_email ?? ''),
      notes: String(row.notes ?? ''),
      status: row.status as AppointmentStatus,
      source: row.source as Appointment['source'],
      recommendationKey: (row.recommendation_key as string | null) ?? null,
      createdAt: String(row.created_at ?? ''),
      references: refs.map((r) => ({
        id: String(r.id),
        name: String(r.file_name ?? 'referencia'),
        path: String(r.storage_path ?? ''),
        mimeType: (r.mime_type as string | null) ?? undefined,
        sizeBytes: (r.size_bytes as number | null) ?? undefined,
      })),
    };
  }

  async adminListAppointments(from: string, to: string): Promise<Appointment[]> {
    const { data, error } = await this.client
      .from('appointments')
      .select(
        'id, service_id, appointment_date, start_time, end_time, status, customer_name, customer_phone, customer_email, notes, source, recommendation_key, created_at, ' +
          'service:services(id, slug, name, category, duration_min, price_cop, icon), ' +
          'references:appointment_references(id, storage_path, file_name, mime_type, size_bytes)',
      )
      .gte('appointment_date', from)
      .lte('appointment_date', to)
      .order('appointment_date', { ascending: true })
      .order('start_time', { ascending: true });
    if (error) throw sbError(error);

    const mapped = ((data ?? []) as unknown as Record<string, unknown>[]).map((row) => this.mapAdminRow(row));
    const allRefs = mapped.flatMap((a) => a.references);
    const signed = await this.signReferenceUrls(allRefs);
    const urlById = new Map(signed.map((r) => [r.id, r.url]));
    return mapped.map((a) => ({
      ...a,
      references: a.references.map((r) => ({ ...r, url: urlById.get(r.id) ?? r.url })),
    }));
  }

  async adminUpdateStatus(id: string, status: AppointmentStatus): Promise<Appointment> {
    const { data, error } = await this.client
      .from('appointments')
      .update({ status, cancelled_by: status === 'cancelled' ? 'admin' : null })
      .eq('id', id)
      .select(
        'id, service_id, appointment_date, start_time, end_time, status, customer_name, customer_phone, customer_email, notes, source, recommendation_key, created_at, ' +
          'service:services(id, slug, name, category, duration_min, price_cop, icon), ' +
          'references:appointment_references(id, storage_path, file_name, mime_type, size_bytes)',
      )
      .single();
    if (error) throw sbError(error, 'No pudimos actualizar el estado de la cita.');
    return this.mapAdminRow(data as unknown as Record<string, unknown>);
  }

  async adminListBlocks(from: string, to: string): Promise<ScheduleBlock[]> {
    const { data, error } = await this.client
      .from('schedule_blocks')
      .select('id, block_date, start_time, end_time, reason')
      .gte('block_date', from)
      .lte('block_date', to)
      .order('block_date', { ascending: true })
      .order('start_time', { ascending: true });
    if (error) throw sbError(error);
    return ((data ?? []) as Record<string, unknown>[]).map((row) => ({
      id: String(row.id),
      date: String(row.block_date),
      startTime: String(row.start_time).slice(0, 5),
      endTime: String(row.end_time).slice(0, 5),
      reason: String(row.reason ?? 'Bloqueo manual'),
    }));
  }

  async adminAddBlock(input: NewBlockInput): Promise<ScheduleBlock> {
    const startTime = input.startTime.slice(0, 5);
    const endTime = input.endTime.slice(0, 5);
    const reason = input.reason.trim() || 'Bloqueo manual';
    if (!/^\d{4}-\d{2}-\d{2}$/.test(input.date)) throw new BackendError('Selecciona una fecha válida.');
    if (!/^\d{2}:\d{2}$/.test(startTime) || !/^\d{2}:\d{2}$/.test(endTime)) {
      throw new BackendError('Selecciona hora de inicio y fin.');
    }
    if (timeToMinutes(endTime) <= timeToMinutes(startTime)) {
      throw new BackendError('La hora de fin debe ser mayor que la hora de inicio.');
    }
    if (reason.length > 120) throw new BackendError('El motivo no puede superar 120 caracteres.');
    const { data: userData } = await this.client.auth.getUser();
    const { data, error } = await this.client
      .from('schedule_blocks')
      .insert({
        block_date: input.date,
        start_time: startTime,
        end_time: endTime,
        reason,
        created_by: userData.user?.id ?? null,
      })
      .select('id, block_date, start_time, end_time, reason')
      .single();
    if (error) throw sbError(error, 'No pudimos crear el bloqueo.');
    const row = data as Record<string, unknown>;
    return {
      id: String(row.id),
      date: String(row.block_date),
      startTime: String(row.start_time).slice(0, 5),
      endTime: String(row.end_time).slice(0, 5),
      reason: String(row.reason ?? reason),
    };
  }

  async adminDeleteBlock(id: string): Promise<void> {
    const { error } = await this.client.from('schedule_blocks').delete().eq('id', id);
    if (error) throw sbError(error, 'No pudimos eliminar el bloqueo.');
  }
}
