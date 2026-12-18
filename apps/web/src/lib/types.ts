export type ServiceCategory = 'manos' | 'pies' | 'combo' | 'cejas';

export interface Service {
  id: string;
  slug: string;
  name: string;
  description: string;
  category: ServiceCategory;
  durationMin: number;
  priceCop: number;
  icon: string;
  sortOrder: number;
  isActive?: boolean;
}

export interface BusinessHour {
  weekday: number; // 0 = Sunday ... 6 = Saturday
  startTime: string; // HH:MM
  endTime: string; // HH:MM
}

export type SlotReason = 'available' | 'booked' | 'blocked' | 'past' | 'horizon';

export interface Slot {
  time: string;
  endTime: string;
  available: boolean;
  reason: SlotReason;
}

export interface DayAvailability {
  date: string;
  availableCount: number;
}

export type AppointmentStatus = 'pending' | 'confirmed' | 'completed' | 'cancelled' | 'no_show';
export type AppointmentSource = 'web' | 'android' | 'admin';

export interface AppointmentReference {
  id: string;
  name: string;
  path?: string;
  url?: string;
  mimeType?: string;
  sizeBytes?: number;
}

export interface Appointment {
  id: string;
  serviceId: string;
  serviceSlug?: string;
  serviceName: string;
  servicePriceCop: number;
  serviceDurationMin: number;
  date: string;
  startTime: string;
  endTime: string;
  customerName: string;
  customerPhone: string;
  customerEmail: string;
  notes: string;
  status: AppointmentStatus;
  source: AppointmentSource;
  recommendationKey?: string | null;
  createdAt: string;
  references: AppointmentReference[];
  canCancel?: boolean;
}

export interface ScheduleBlock {
  id: string;
  date: string;
  startTime: string;
  endTime: string;
  reason: string;
}

export interface CreateAppointmentInput {
  serviceId: string;
  date: string;
  startTime: string;
  customerName: string;
  customerPhone: string;
  customerEmail: string;
  notes: string;
  recommendationKey?: string | null;
  source?: AppointmentSource;
  referenceFiles: File[];
}

export interface NewBlockInput {
  date: string;
  startTime: string;
  endTime: string;
  reason: string;
}

export interface AdminCredentials {
  passcode?: string;
  email?: string;
  password?: string;
}

// ---------------------------------------------------------------------------
// Style Finder
// ---------------------------------------------------------------------------
export type ServiceTypeAnswer = 'hands' | 'feet' | 'both';
export type OccasionKey = 'daily' | 'date' | 'bride' | 'vacation';
export type LengthKey = 'short' | 'medium' | 'long';
export type ShapeKey = 'almond' | 'coffin' | 'square' | 'oval';
export type PaletteKey = 'aurora' | 'berry' | 'nude' | 'tropics' | 'noir';
export type FinishKey = 'gloss' | 'chrome' | 'glitter' | 'french';
export type DetailKey = 'minimal' | 'delicate' | 'maximal';

export interface QuizAnswers {
  type: ServiceTypeAnswer;
  occasion: OccasionKey;
  length: LengthKey;
  shape: ShapeKey;
  palette: PaletteKey;
  finish: FinishKey;
  detail: DetailKey;
}

export type QuizQuestionKey = keyof QuizAnswers;

export interface Design {
  id: string;
  name: string;
  subtitle: string;
  description: string;
  type: 'hands' | 'feet';
  palettes: PaletteKey[];
  finishes: FinishKey[];
  occasions: OccasionKey[];
  lengths: LengthKey[];
  shapes: ShapeKey[];
  detail: 1 | 2 | 3;
  suggestedService: string;
  colors: string[];
  image: string;
  tag: string;
}

export interface Recommendation {
  design: Design;
  score: number;
  reasons: string[];
}

export type DataMode = 'demo' | 'supabase';
