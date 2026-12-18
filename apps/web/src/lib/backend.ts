import type { DataMode } from './types';
import { BackendError, DemoBackend, type BookingBackend } from './demoBackend';
import { SupabaseBackend, readSupabaseConfig } from './supabaseBackend';

export type { BookingBackend } from './demoBackend';
export { BackendError } from './demoBackend';

function resolveMode(): DataMode {
  const requested = (import.meta.env.VITE_DATA_MODE as string | undefined)?.trim().toLowerCase();
  const config = readSupabaseConfig();
  if (requested === 'demo') return 'demo';
  if (requested === 'supabase') {
    if (!config) {
      console.warn('[Lady\'s Spa] VITE_DATA_MODE=supabase pero faltan VITE_SUPABASE_URL / VITE_SUPABASE_ANON_KEY. Se usará modo demo.');
      return 'demo';
    }
    return 'supabase';
  }
  return config ? 'supabase' : 'demo';
}

function createBackend(): BookingBackend {
  const mode = resolveMode();
  if (mode === 'supabase') {
    const config = readSupabaseConfig();
    if (config) {
      try {
        return new SupabaseBackend(config);
      } catch (error) {
        console.error('[Lady\'s Spa] No se pudo inicializar Supabase; usando modo demo.', error);
      }
    }
  }
  return new DemoBackend();
}

export const backend: BookingBackend = createBackend();
export const DATA_MODE: DataMode = backend.mode;

export function errorMessage(error: unknown, fallback = 'Algo salió mal. Intenta de nuevo.'): string {
  if (error instanceof BackendError) return error.message;
  if (error instanceof Error && error.message) return error.message;
  return fallback;
}

export function isConflictError(error: unknown): boolean {
  return error instanceof BackendError && error.code === 'conflict';
}
