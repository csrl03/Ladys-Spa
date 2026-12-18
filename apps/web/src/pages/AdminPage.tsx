import { useEffect, useMemo, useState, type FormEvent } from 'react';
import { Link } from 'react-router-dom';
import {
  AlertTriangle,
  Calendar,
  CalendarOff,
  Check,
  ChevronLeft,
  ChevronRight,
  Clock,
  ExternalLink,
  Info,
  Lock,
  LogOut,
  Mail,
  MessageCircle,
  Phone,
  RefreshCw,
  ShieldCheck,
  Sparkles,
  Trash2,
  X,
} from 'lucide-react';
import Logo from '../components/Logo';
import { backend, errorMessage } from '../lib/backend';
import {
  STATUS_META,
  addDaysISO,
  capitalize,
  dateLongEs,
  dateShortEs,
  durationLabel,
  formatCop,
  formatPhone,
  shortCode,
  time12,
  timeRange12,
  timeToMinutes,
} from '../lib/format';
import { SEED_BUSINESS_HOURS } from '../lib/services';
import { getDesignById } from '../lib/recommendation';
import { bogotaNow, weekDates } from '../lib/schedule';
import { SITE } from '../lib/site';
import type { Appointment, AppointmentStatus, ScheduleBlock } from '../lib/types';

const BOARD_START = 9 * 60;
const BOARD_END = 18 * 60;
const BOARD_HEIGHT = 558;
const PX_PER_MIN = BOARD_HEIGHT / (BOARD_END - BOARD_START);
const HOUR_LABELS = Array.from({ length: 10 }, (_, i) => 9 + i);
const WEEK_WORKING_MIN = SEED_BUSINESS_HOURS.reduce(
  (sum, h) => sum + (timeToMinutes(h.endTime) - timeToMinutes(h.startTime)),
  0,
);

const START_OPTIONS = Array.from({ length: 18 }, (_, i) => {
  const m = 9 * 60 + i * 30;
  return `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;
});
const END_OPTIONS = Array.from({ length: 18 }, (_, i) => {
  const m = 9 * 60 + 30 + i * 30;
  return `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;
});

const STATUS_FILTERS: { id: 'all' | AppointmentStatus; label: string }[] = [
  { id: 'all', label: 'Todas' },
  { id: 'pending', label: 'Pendientes' },
  { id: 'confirmed', label: 'Confirmadas' },
  { id: 'completed', label: 'Atendidas' },
  { id: 'cancelled', label: 'Canceladas' },
  { id: 'no_show', label: 'No asistió' },
];

const STATUS_ACTIONS: Record<AppointmentStatus, { primary?: AppointmentStatus; secondary: AppointmentStatus[] }> = {
  pending: { primary: 'confirmed', secondary: ['cancelled', 'no_show'] },
  confirmed: { primary: 'completed', secondary: ['cancelled', 'no_show'] },
  completed: { secondary: ['pending'] },
  cancelled: { secondary: ['pending'] },
  no_show: { secondary: ['pending'] },
};

const ACTION_LABEL: Record<AppointmentStatus, string> = {
  pending: 'Reabrir como pendiente',
  confirmed: 'Confirmar cita',
  completed: 'Marcar como atendida',
  cancelled: 'Cancelar cita',
  no_show: 'Marcar como no asistió',
};

function normalizeCoPhone(raw: string): string {
  let digits = raw.replace(/\D/g, '');
  if (digits.length === 12 && digits.startsWith('57')) digits = digits.slice(2);
  return digits;
}

function initials(name: string): string {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return '?';
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0]}${parts[parts.length - 1][0]}`.toUpperCase();
}

function offIntervals(weekday: number): { start: number; end: number; label?: string }[] {
  const blocks = SEED_BUSINESS_HOURS.filter((h) => h.weekday === weekday)
    .map((h) => ({ start: timeToMinutes(h.startTime), end: timeToMinutes(h.endTime) }))
    .sort((a, b) => a.start - b.start);
  if (blocks.length === 0) return [{ start: BOARD_START, end: BOARD_END, label: 'Cerrado' }];
  const gaps: { start: number; end: number; label?: string }[] = [];
  let cursor = BOARD_START;
  for (const b of blocks) {
    if (b.start > cursor) gaps.push({ start: cursor, end: Math.min(b.start, BOARD_END) });
    cursor = Math.max(cursor, b.end);
  }
  if (cursor < BOARD_END) gaps.push({ start: cursor, end: BOARD_END, label: weekday === 6 ? 'Cerrado' : undefined });
  return gaps;
}

function weekdayOfISO(iso: string): number {
  return new Date(`${iso}T12:00:00`).getDay();
}

export default function AdminPage() {
  const [sessionChecked, setSessionChecked] = useState(false);
  const [authenticated, setAuthenticated] = useState(false);
  const [loginError, setLoginError] = useState<string | null>(null);
  const [loggingIn, setLoggingIn] = useState(false);
  const [passcode, setPasscode] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');

  const [anchorDate, setAnchorDate] = useState(() => bogotaNow().date);
  const [appointments, setAppointments] = useState<Appointment[]>([]);
  const [blocks, setBlocks] = useState<ScheduleBlock[]>([]);
  const [loading, setLoading] = useState(false);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [refreshTick, setRefreshTick] = useState(0);
  const [statusFilter, setStatusFilter] = useState<'all' | AppointmentStatus>('all');
  const [selected, setSelected] = useState<Appointment | null>(null);
  const [statusBusy, setStatusBusy] = useState<AppointmentStatus | null>(null);
  const [detailError, setDetailError] = useState<string | null>(null);
  const [toast, setToast] = useState<string | null>(null);

  const [blockModalOpen, setBlockModalOpen] = useState(false);
  const [blockForm, setBlockForm] = useState({ date: '', startTime: '14:00', endTime: '15:00', reason: '' });
  const [blockError, setBlockError] = useState<string | null>(null);
  const [blockSaving, setBlockSaving] = useState(false);
  const [blockDeleteTarget, setBlockDeleteTarget] = useState<ScheduleBlock | null>(null);
  const [blockDeleting, setBlockDeleting] = useState(false);

  const now = bogotaNow();
  const today = now.date;
  const week = useMemo(() => weekDates(anchorDate), [anchorDate]);
  const weekStart = week[0];
  const weekEnd = week[6];

  // Session check
  useEffect(() => {
    let cancelled = false;
    backend
      .adminHasSession()
      .then((ok) => {
        if (!cancelled) setAuthenticated(ok);
      })
      .catch(() => {
        if (!cancelled) setAuthenticated(false);
      })
      .finally(() => {
        if (!cancelled) setSessionChecked(true);
      });
    return () => {
      cancelled = true;
    };
  }, []);

  // Data loading
  useEffect(() => {
    if (!authenticated) return;
    let cancelled = false;
    setLoading(true);
    setLoadError(null);
    Promise.all([backend.adminListAppointments(weekStart, weekEnd), backend.adminListBlocks(weekStart, weekEnd)])
      .then(([appts, blockList]) => {
        if (cancelled) return;
        setAppointments(appts);
        setBlocks(blockList);
        setSelected((prev) => (prev ? appts.find((a) => a.id === prev.id) ?? prev : null));
      })
      .catch((err) => {
        if (!cancelled) setLoadError(errorMessage(err, 'No pudimos cargar la agenda. Intenta de nuevo.'));
      })
      .finally(() => {
        if (!cancelled) setLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [authenticated, weekStart, weekEnd, refreshTick]);

  // Realtime updates + refresh on window focus
  useEffect(() => {
    if (!authenticated) return;
    let timer: number | undefined;
    const scheduleRefresh = () => {
      if (timer) window.clearTimeout(timer);
      timer = window.setTimeout(() => setRefreshTick((t) => t + 1), 260);
    };
    const unsubscribe = backend.adminSubscribe(scheduleRefresh);
    const onFocus = () => scheduleRefresh();
    window.addEventListener('focus', onFocus);
    return () => {
      if (timer) window.clearTimeout(timer);
      unsubscribe();
      window.removeEventListener('focus', onFocus);
    };
  }, [authenticated]);

  // Auto-dismiss toast
  useEffect(() => {
    if (!toast) return;
    const id = window.setTimeout(() => setToast(null), 3400);
    return () => window.clearTimeout(id);
  }, [toast]);

  const handleLogin = async (event: FormEvent) => {
    event.preventDefault();
    setLoginError(null);
    setLoggingIn(true);
    try {
      await backend.adminSignIn({ passcode, email, password });
      setAuthenticated(true);
      setPasscode('');
      setPassword('');
      setAnchorDate(bogotaNow().date);
      setRefreshTick((t) => t + 1);
    } catch (err) {
      setLoginError(errorMessage(err, 'No pudimos iniciar sesión. Intenta de nuevo.'));
    } finally {
      setLoggingIn(false);
    }
  };

  const handleLogout = async () => {
    try {
      await backend.adminSignOut();
    } finally {
      setAuthenticated(false);
      setAppointments([]);
      setBlocks([]);
      setSelected(null);
      setStatusFilter('all');
      setToast(null);
    }
  };

  const updateStatus = async (id: string, status: AppointmentStatus) => {
    setStatusBusy(status);
    setDetailError(null);
    try {
      const updated = await backend.adminUpdateStatus(id, status);
      setAppointments((prev) => prev.map((a) => (a.id === id ? { ...a, status } : a)));
      setSelected((prev) => (prev && prev.id === id ? { ...prev, ...updated, references: prev.references } : prev));
      setToast(`Cita #${shortCode(id)} actualizada: ${STATUS_META[status].label.toLowerCase()}.`);
      setRefreshTick((t) => t + 1);
    } catch (err) {
      setDetailError(errorMessage(err, 'No pudimos actualizar la cita. Intenta de nuevo.'));
    } finally {
      setStatusBusy(null);
    }
  };

  const openBlockModal = (presetDate?: string) => {
    const base = presetDate ?? (today >= weekStart && today <= weekEnd ? today : weekStart);
    setBlockForm({ date: base, startTime: '14:00', endTime: '15:00', reason: '' });
    setBlockError(null);
    setBlockModalOpen(true);
  };

  const submitBlock = async (event: FormEvent) => {
    event.preventDefault();
    setBlockError(null);
    if (!blockForm.date) {
      setBlockError('Selecciona la fecha que quieres bloquear.');
      return;
    }
    if (timeToMinutes(blockForm.endTime) <= timeToMinutes(blockForm.startTime)) {
      setBlockError('La hora de fin debe ser mayor que la hora de inicio.');
      return;
    }
    setBlockSaving(true);
    try {
      const created = await backend.adminAddBlock({
        date: blockForm.date,
        startTime: blockForm.startTime,
        endTime: blockForm.endTime,
        reason: blockForm.reason.trim() || 'Bloqueo manual',
      });
      setBlockModalOpen(false);
      setToast(`Horario bloqueado: ${capitalize(dateLongEs(created.date))}, ${timeRange12(created.startTime, created.endTime)}`);
      setRefreshTick((t) => t + 1);
    } catch (err) {
      setBlockError(errorMessage(err, 'No pudimos crear el bloqueo. Intenta de nuevo.'));
    } finally {
      setBlockSaving(false);
    }
  };

  const confirmDeleteBlock = async () => {
    if (!blockDeleteTarget) return;
    setBlockDeleting(true);
    setBlockError(null);
    try {
      await backend.adminDeleteBlock(blockDeleteTarget.id);
      setToast('Bloqueo eliminado. El horario vuelve a estar disponible.');
      setBlockDeleteTarget(null);
      setRefreshTick((t) => t + 1);
    } catch (err) {
      setBlockError(errorMessage(err, 'No pudimos eliminar el bloqueo. Intenta de nuevo.'));
    } finally {
      setBlockDeleting(false);
    }
  };

  // Derived metrics ---------------------------------------------------------
  const filteredAppointments = useMemo(
    () => (statusFilter === 'all' ? appointments : appointments.filter((a) => a.status === statusFilter)),
    [appointments, statusFilter],
  );

  const apptsByDate = useMemo(() => {
    const map = new Map<string, Appointment[]>();
    for (const appt of filteredAppointments) {
      const list = map.get(appt.date) ?? [];
      list.push(appt);
      map.set(appt.date, list);
    }
    return map;
  }, [filteredAppointments]);

  const blocksByDate = useMemo(() => {
    const map = new Map<string, ScheduleBlock[]>();
    for (const block of blocks) {
      const list = map.get(block.date) ?? [];
      list.push(block);
      map.set(block.date, list);
    }
    return map;
  }, [blocks]);

  const kpis = useMemo(() => {
    const active = appointments.filter((a) => a.status !== 'cancelled');
    const pending = appointments.filter((a) => a.status === 'pending');
    const revenue = appointments
      .filter((a) => a.status === 'pending' || a.status === 'confirmed' || a.status === 'completed')
      .reduce((sum, a) => sum + a.servicePriceCop, 0);
    const occupiedMin = appointments
      .filter((a) => a.status === 'pending' || a.status === 'confirmed' || a.status === 'completed')
      .reduce((sum, a) => sum + a.serviceDurationMin, 0);
    const todayCount = active.filter((a) => a.date === today).length;
    const pct = Math.min(100, Math.round((occupiedMin / WEEK_WORKING_MIN) * 100));
    return { activeCount: active.length, pendingCount: pending.length, revenue, occupiedHours: occupiedMin / 60, pct, todayCount };
  }, [appointments, today]);

  const weekLabel = `${dateShortEs(weekStart)} – ${dateShortEs(weekEnd)} de ${weekEnd.slice(0, 4)}`;

  const openDetail = (appt: Appointment) => {
    setDetailError(null);
    setSelected(appt);
  };

  // ---------------------------------------------------------------- SESSION
  if (!sessionChecked) {
    return (
      <div className="admin-loading">
        <span className="spinner spinner--dark" />
        <p>Verificando sesión…</p>
      </div>
    );
  }

  // ------------------------------------------------------------------ LOGIN
  if (!authenticated) {
    return (
      <div className="admin-login">
        <div className="admin-login__bg" aria-hidden="true" />
        <Link to="/" className="admin-login__back">
          <ChevronLeft size={16} />
          Volver al sitio
        </Link>
        <div className="admin-login__card">
          <div className="admin-login__seal">
            <img src="/images/logo-circle.png" alt="Lady's Spa" width={86} height={86} />
          </div>
          <span className="eyebrow eyebrow--center eyebrow--no-line">Acceso administrativo</span>
          <h1>Agenda Lady&apos;s</h1>
          <p>Inicia sesión para gestionar citas, confirmar reservas y bloquear horarios.</p>

          <form className="admin-login__form" onSubmit={handleLogin} noValidate>
            {backend.mode === 'demo' ? (
              <div className="field">
                <label htmlFor="admin-passcode">Código de acceso</label>
                <input
                  id="admin-passcode"
                  type="password"
                  placeholder="••••••••"
                  autoComplete="current-password"
                  value={passcode}
                  onChange={(e) => setPasscode(e.target.value)}
                  aria-invalid={Boolean(loginError)}
                  autoFocus
                />
                <small className="field__hint">
                  Modo demo · código: <strong>{SITE.demoAdminPasscode}</strong>{' '}
                  <button type="button" className="link-inline" onClick={() => setPasscode(SITE.demoAdminPasscode)}>
                    Completar
                  </button>
                </small>
              </div>
            ) : (
              <>
                <div className="field">
                  <label htmlFor="admin-email">Correo electrónico</label>
                  <input
                    id="admin-email"
                    type="email"
                    placeholder="admin@ladysspa.co"
                    autoComplete="email"
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    aria-invalid={Boolean(loginError)}
                    autoFocus
                  />
                </div>
                <div className="field">
                  <label htmlFor="admin-password">Contraseña</label>
                  <input
                    id="admin-password"
                    type="password"
                    placeholder="••••••••"
                    autoComplete="current-password"
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    aria-invalid={Boolean(loginError)}
                  />
                </div>
              </>
            )}

            {loginError && (
              <div className="alert alert--error" role="alert">
                <Info size={17} />
                <span>{loginError}</span>
              </div>
            )}

            <button type="submit" className="btn btn--primary btn--block btn--lg" disabled={loggingIn}>
              {loggingIn ? (
                <>
                  <span className="spinner" /> Ingresando…
                </>
              ) : (
                <>
                  <Lock size={16} />
                  Entrar al panel
                </>
              )}
            </button>
          </form>

          <p className="admin-login__note">
            <ShieldCheck size={14} />
            {backend.mode === 'demo'
              ? 'Modo demo local: la sesión vive en esta pestaña y las citas en este navegador.'
              : 'Acceso protegido con Supabase Auth. Solo cuentas con rol administrador.'}
          </p>
        </div>
      </div>
    );
  }

  // -------------------------------------------------------------- DASHBOARD
  return (
    <div className="admin">
      <header className="admin-top">
        <div className="admin-top__inner">
          <div className="admin-top__brand">
            <Logo variant="dark" compact to="/admin" />
            <span className="admin-top__divider" aria-hidden="true" />
            <span className="admin-top__label">Panel administrativo</span>
          </div>
          <div className="admin-top__actions">
            <span className="pill pill--live">En vivo</span>
            {backend.mode === 'demo' && <span className="admin-top__mode">Modo demo</span>}
            <Link to="/" className="admin-top__link">
              <ExternalLink size={15} />
              Ver sitio
            </Link>
            <button type="button" className="admin-top__logout" onClick={() => void handleLogout()}>
              <LogOut size={15} />
              Salir
            </button>
          </div>
        </div>
      </header>

      <main className="admin-main">
        <div className="container">
          <div className="admin-head">
            <div>
              <span className="eyebrow">Agenda inteligente</span>
              <h1>Hola, administradora.</h1>
              <p>Así luce tu semana. Las citas nuevas aparecen aquí en tiempo real.</p>
            </div>
            <div className="admin-head__actions">
              <button type="button" className="btn btn--outline" onClick={() => setRefreshTick((t) => t + 1)} disabled={loading}>
                <RefreshCw size={16} className={loading ? 'is-spinning' : ''} />
                Actualizar
              </button>
              <button type="button" className="btn btn--primary" onClick={() => openBlockModal()}>
                <CalendarOff size={16} />
                Bloquear horario
              </button>
            </div>
          </div>

          <section className="admin-kpis" aria-label="Indicadores de la semana">
            <div className="kpi">
              <span className="kpi__icon kpi__icon--rose"><Calendar size={19} /></span>
              <div>
                <small>Citas de la semana</small>
                <strong>{kpis.activeCount}</strong>
                <span>{today >= weekStart && today <= weekEnd ? `${kpis.todayCount} hoy` : 'Sin incluir canceladas'}</span>
              </div>
            </div>
            <div className="kpi">
              <span className="kpi__icon kpi__icon--gold"><Clock size={19} /></span>
              <div>
                <small>Pendientes por confirmar</small>
                <strong>{kpis.pendingCount}</strong>
                <span>{kpis.pendingCount === 0 ? 'Todo al día' : 'Requieren tu confirmación'}</span>
              </div>
            </div>
            <div className="kpi">
              <span className="kpi__icon kpi__icon--lilac"><Sparkles size={19} /></span>
              <div>
                <small>Ingresos estimados</small>
                <strong className="kpi__money">{formatCop(kpis.revenue)}</strong>
                <span>Citas activas y atendidas</span>
              </div>
            </div>
            <div className="kpi">
              <span className="kpi__icon kpi__icon--mint"><CalendarOff size={19} /></span>
              <div>
                <small>Ocupación de la semana</small>
                <strong>{kpis.pct}%</strong>
                <span>{kpis.occupiedHours.toFixed(1)} h de {Math.round(WEEK_WORKING_MIN / 60)} h disponibles</span>
              </div>
            </div>
          </section>

          {loadError && (
            <div className="alert alert--error" role="alert" style={{ marginBottom: 16 }}>
              <Info size={18} />
              <span>
                {loadError}{' '}
                <button type="button" className="link-inline" onClick={() => setRefreshTick((t) => t + 1)}>
                  Reintentar
                </button>
              </span>
            </div>
          )}

          <section className="admin-board-card">
            <div className="admin-board-card__head">
              <div className="admin-week-nav">
                <button type="button" className="cal-nav" onClick={() => setAnchorDate(addDaysISO(anchorDate, -7))} aria-label="Semana anterior">
                  <ChevronLeft size={18} />
                </button>
                <div>
                  <span className="eyebrow eyebrow--no-line">Semana</span>
                  <h2>{weekLabel}</h2>
                </div>
                <button type="button" className="cal-nav" onClick={() => setAnchorDate(addDaysISO(anchorDate, 7))} aria-label="Semana siguiente">
                  <ChevronRight size={18} />
                </button>
                <button type="button" className="admin-today-btn" onClick={() => setAnchorDate(bogotaNow().date)}>
                  Hoy
                </button>
              </div>
              <div className="admin-board-card__tools">
                <label className="admin-filter">
                  <span>Estado</span>
                  <select value={statusFilter} onChange={(e) => setStatusFilter(e.target.value as 'all' | AppointmentStatus)}>
                    {STATUS_FILTERS.map((f) => (
                      <option key={f.id} value={f.id}>{f.label}</option>
                    ))}
                  </select>
                </label>
              </div>
            </div>

            <div className={`board-wrap ${loading ? 'is-loading' : ''}`}>
              <div className="board" role="grid" aria-label={`Calendario semanal del ${weekStart} al ${weekEnd}`}>
                <div className="board__corner">
                  <span>Hora</span>
                </div>
                {week.map((date) => {
                  const isToday = date === today;
                  const count = (apptsByDate.get(date) ?? []).length;
                  const isSunday = weekdayOfISO(date) === 0;
                  return (
                    <div key={`head-${date}`} className={`board__dayhead ${isToday ? 'is-today' : ''} ${isSunday ? 'is-closed' : ''}`}>
                      <span className="board__dow">{capitalize(dateLongEs(date).split(' ')[0])}</span>
                      <strong className="board__dom">{Number(date.slice(8, 10))}</strong>
                      <span className="board__month">{dateShortEs(date).split(' ')[1]}</span>
                      {isToday ? <em>Hoy</em> : count > 0 ? <em className="is-count">{count} {count === 1 ? 'cita' : 'citas'}</em> : null}
                    </div>
                  );
                })}

                <div className="board__axis" style={{ height: BOARD_HEIGHT }}>
                  {HOUR_LABELS.map((hour) => (
                    <span key={hour} style={{ top: (hour * 60 - BOARD_START) * PX_PER_MIN }}>
                      {String(hour).padStart(2, '0')}:00
                    </span>
                  ))}
                </div>

                {week.map((date) => {
                  const dayAppts = apptsByDate.get(date) ?? [];
                  const dayBlocks = blocksByDate.get(date) ?? [];
                  const gaps = offIntervals(weekdayOfISO(date));
                  const isClosed = gaps.length === 1 && gaps[0].label === 'Cerrado';
                  return (
                    <div key={`col-${date}`} className={`board__day ${date === today ? 'is-today' : ''}`} style={{ height: BOARD_HEIGHT }}>
                      {gaps.map((gap) => {
                        const top = (gap.start - BOARD_START) * PX_PER_MIN;
                        const height = (gap.end - gap.start) * PX_PER_MIN;
                        const label = isClosed ? 'Cerrado' : height > 45 ? 'Almuerzo' : '';
                        return (
                          <div key={`${date}-${gap.start}`} className="board__off" style={{ top, height }}>
                            {label && <span>{label}</span>}
                          </div>
                        );
                      })}

                      {dayBlocks.map((block) => {
                        const start = Math.max(BOARD_START, timeToMinutes(block.startTime));
                        const end = Math.min(BOARD_END, timeToMinutes(block.endTime));
                        if (end <= start) return null;
                        const top = (start - BOARD_START) * PX_PER_MIN;
                        const height = Math.max(24, (end - start) * PX_PER_MIN - 2);
                        return (
                          <button
                            key={block.id}
                            type="button"
                            className="board-block"
                            style={{ top, height }}
                            onClick={() => {
                              setBlockError(null);
                              setBlockDeleteTarget(block);
                            }}
                            title={`${block.reason} · ${timeRange12(block.startTime, block.endTime)}`}
                          >
                            <span><Lock size={11} /> Bloqueado</span>
                            {height > 38 && <small>{time12(block.startTime)}</small>}
                          </button>
                        );
                      })}

                      {dayAppts.map((appt) => {
                        const start = Math.max(BOARD_START, timeToMinutes(appt.startTime));
                        const end = Math.min(BOARD_END, timeToMinutes(appt.endTime));
                        if (end <= start) return null;
                        const top = (start - BOARD_START) * PX_PER_MIN;
                        const height = Math.max(30, (end - start) * PX_PER_MIN - 2);
                        return (
                          <button
                            key={appt.id}
                            type="button"
                            className={`board-appt board-appt--${appt.status}`}
                            style={{ top, height }}
                            onClick={() => openDetail(appt)}
                            title={`${appt.customerName} · ${appt.serviceName} · ${timeRange12(appt.startTime, appt.endTime)}`}
                          >
                            <span className="board-appt__time">{time12(appt.startTime)}</span>
                            <strong>{appt.customerName.split(' ')[0]}</strong>
                            {height > 48 && <small>{appt.serviceName}</small>}
                          </button>
                        );
                      })}
                    </div>
                  );
                })}
              </div>
            </div>

            <div className="board-legend">
              <span><i className="bl-dot bl-dot--pending" /> Pendiente</span>
              <span><i className="bl-dot bl-dot--confirmed" /> Confirmada</span>
              <span><i className="bl-dot bl-dot--completed" /> Atendida</span>
              <span><i className="bl-dot bl-dot--cancelled" /> Cancelada / no asistió</span>
              <span><i className="bl-dot bl-dot--blocked" /> Bloqueo</span>
              <em>Los bloques y las citas se sincronizan en tiempo real.</em>
            </div>
          </section>

          <section className="admin-list-card">
            <div className="admin-list-card__head">
              <div>
                <span className="eyebrow eyebrow--no-line">Detalle de la semana</span>
                <h2>Agenda de citas</h2>
              </div>
              <span className="pill pill--blush">{filteredAppointments.length} {filteredAppointments.length === 1 ? 'cita' : 'citas'}</span>
            </div>

            {filteredAppointments.length === 0 ? (
              <div className="admin-empty">
                <span><Calendar size={26} strokeWidth={1.4} /></span>
                <h3>No hay citas para mostrar</h3>
                <p>
                  {statusFilter === 'all'
                    ? 'Esta semana todavía está libre. Cuando una clienta reserve desde la web o la app, aparecerá aquí automáticamente.'
                    : 'No hay citas con este estado en la semana seleccionada. Prueba con otro filtro.'}
                </p>
              </div>
            ) : (
              <div className="admin-rows">
                {filteredAppointments
                  .slice()
                  .sort((a, b) => (a.date + a.startTime > b.date + b.startTime ? 1 : -1))
                  .map((appt) => {
                    const meta = STATUS_META[appt.status];
                    return (
                      <button key={appt.id} type="button" className={`admin-row admin-row--${appt.status}`} onClick={() => openDetail(appt)}>
                        <span className="admin-row__when">
                          <strong>{dateShortEs(appt.date)}</strong>
                          <small>{time12(appt.startTime)} – {time12(appt.endTime)}</small>
                        </span>
                        <span className="admin-row__client">
                          <span className="admin-avatar">{initials(appt.customerName)}</span>
                          <span>
                            <strong>{appt.customerName}</strong>
                            <small>{formatPhone(appt.customerPhone)} · {appt.serviceName}</small>
                          </span>
                        </span>
                        <span className="admin-row__price">{formatCop(appt.servicePriceCop)}</span>
                        <span className={`pill pill--${meta.tone}`}>{meta.label}</span>
                        <span className="admin-row__go">Ver detalle <ChevronRight size={15} /></span>
                      </button>
                    );
                  })}
              </div>
            )}
          </section>

          <p className="admin-footnote">
            <Info size={14} />
            {backend.mode === 'demo'
              ? 'Modo demo local: abre otra pestaña en /agenda para ver cómo una reserva aparece aquí en vivo.'
              : 'Los cambios se guardan en Supabase y se reflejan al instante en la web y la app Android.'}
          </p>
        </div>
      </main>

      {toast && (
        <div className="admin-toast" role="status">
          <Check size={16} />
          {toast}
        </div>
      )}

      {/* ------------------------------------------------ APPOINTMENT DETAIL */}
      {selected && (
        <div
          className="admin-modal"
          role="dialog"
          aria-modal="true"
          aria-label={`Detalle de la cita de ${selected.customerName}`}
          onClick={(e) => {
            if (e.target === e.currentTarget) setSelected(null);
          }}
        >
          <div className="admin-modal__panel admin-detail">
            <button type="button" className="admin-modal__close" onClick={() => setSelected(null)} aria-label="Cerrar">
              <X size={19} />
            </button>

            <div className="admin-detail__head">
              <span className="admin-avatar admin-avatar--lg">{initials(selected.customerName)}</span>
              <div>
                <span className={`pill pill--${STATUS_META[selected.status].tone}`}>{STATUS_META[selected.status].label}</span>
                <h2>{selected.customerName}</h2>
                <p>Cita #{shortCode(selected.id)} · Agendada desde {selected.source === 'android' ? 'la app Android' : selected.source === 'admin' ? 'el panel' : 'la web'}</p>
              </div>
            </div>

            <div className="admin-detail__grid">
              <div className="admin-detail__item">
                <small>Servicio</small>
                <strong>{selected.serviceName}</strong>
                <span>{durationLabel(selected.serviceDurationMin)} · {formatCop(selected.servicePriceCop)}</span>
              </div>
              <div className="admin-detail__item">
                <small>Fecha y hora</small>
                <strong>{capitalize(dateLongEs(selected.date))}</strong>
                <span>{timeRange12(selected.startTime, selected.endTime)}</span>
              </div>
            </div>

            <div className="admin-detail__contact">
              <a href={`tel:+57${selected.customerPhone}`}>
                <Phone size={15} />
                {formatPhone(selected.customerPhone)}
              </a>
              {selected.customerEmail && (
                <a href={`mailto:${selected.customerEmail}`}>
                  <Mail size={15} />
                  {selected.customerEmail}
                </a>
              )}
              <a
                href={`https://wa.me/57${normalizeCoPhone(selected.customerPhone)}?text=${encodeURIComponent(
                  `Hola ${selected.customerName.split(' ')[0]}, te escribimos de Lady’s Spa por tu cita #${shortCode(selected.id)} de ${selected.serviceName} el ${dateLongEs(selected.date)} a las ${time12(selected.startTime)}.`,
                )}`}
                target="_blank"
                rel="noreferrer"
                className="admin-detail__wa"
              >
                <MessageCircle size={15} />
                Escribir por WhatsApp
              </a>
            </div>

            {selected.recommendationKey && (
              <div className="admin-detail__note">
                <Sparkles size={15} />
                <span>
                  <strong>Look del Style Finder:</strong>{' '}
                  {(() => {
                    const look = getDesignById(selected.recommendationKey);
                    return look ? `${look.name} · ${look.subtitle}` : selected.recommendationKey;
                  })()}
                </span>
              </div>
            )}

            <div className="admin-detail__block">
              <small>Indicaciones de la clienta</small>
              <p>{selected.notes ? selected.notes : 'Sin indicaciones adicionales.'}</p>
            </div>

            <div className="admin-detail__block">
              <small>Imágenes de referencia ({selected.references.length})</small>
              {selected.references.length === 0 ? (
                <p>La clienta no adjuntó imágenes.</p>
              ) : (
                <div className="admin-detail__refs">
                  {selected.references.map((ref) => (
                    <a
                      key={ref.id}
                      href={ref.url}
                      target="_blank"
                      rel="noreferrer"
                      title={ref.url ? `Abrir ${ref.name}` : ref.name}
                      onClick={(e) => {
                        if (!ref.url) e.preventDefault();
                      }}
                    >
                      {ref.url ? <img src={ref.url} alt={`Referencia ${ref.name}`} /> : <span><Lock size={15} /> {ref.name}</span>}
                    </a>
                  ))}
                </div>
              )}
            </div>

            {detailError && (
              <div className="alert alert--error" role="alert" style={{ marginTop: 14 }}>
                <Info size={17} />
                <span>{detailError}</span>
              </div>
            )}

            <div className="admin-detail__actions">
              {STATUS_ACTIONS[selected.status].primary && (
                <button
                  type="button"
                  className="btn btn--primary"
                  disabled={statusBusy !== null}
                  onClick={() => void updateStatus(selected.id, STATUS_ACTIONS[selected.status].primary as AppointmentStatus)}
                >
                  {statusBusy === STATUS_ACTIONS[selected.status].primary ? (
                    <span className="spinner" />
                  ) : (
                    <Check size={16} />
                  )}
                  {ACTION_LABEL[STATUS_ACTIONS[selected.status].primary as AppointmentStatus]}
                </button>
              )}
              {STATUS_ACTIONS[selected.status].secondary.map((next) => (
                <button
                  key={next}
                  type="button"
                  className={`btn ${next === 'cancelled' || next === 'no_show' ? 'btn--danger-soft' : 'btn--outline'}`}
                  disabled={statusBusy !== null}
                  onClick={() => void updateStatus(selected.id, next)}
                >
                  {statusBusy === next ? <span className="spinner spinner--dark" /> : null}
                  {ACTION_LABEL[next]}
                </button>
              ))}
            </div>
          </div>
        </div>
      )}

      {/* ----------------------------------------------------- BLOCK MODAL */}
      {blockModalOpen && (
        <div
          className="admin-modal"
          role="dialog"
          aria-modal="true"
          aria-label="Bloquear horario"
          onClick={(e) => {
            if (e.target === e.currentTarget && !blockSaving) setBlockModalOpen(false);
          }}
        >
          <div className="admin-modal__panel admin-blockmodal">
            <button
              type="button"
              className="admin-modal__close"
              onClick={() => setBlockModalOpen(false)}
              aria-label="Cerrar"
              disabled={blockSaving}
            >
              <X size={19} />
            </button>
            <span className="eyebrow eyebrow--no-line">Agenda</span>
            <h2>Bloquear horario</h2>
            <p>Los horarios bloqueados dejan de estar disponibles para las clientas en la web y la app.</p>

            <form onSubmit={submitBlock} className="admin-blockform" noValidate>
              <div className="field">
                <label htmlFor="block-date">Fecha</label>
                <input
                  id="block-date"
                  type="date"
                  value={blockForm.date}
                  onChange={(e) => setBlockForm((f) => ({ ...f, date: e.target.value }))}
                />
              </div>
              <div className="admin-blockform__row">
                <div className="field">
                  <label htmlFor="block-start">Desde</label>
                  <select
                    id="block-start"
                    value={blockForm.startTime}
                    onChange={(e) => {
                      const startTime = e.target.value;
                      setBlockForm((f) => ({
                        ...f,
                        startTime,
                        endTime: timeToMinutes(f.endTime) <= timeToMinutes(startTime) ? (timeToMinutes(startTime) + 60 <= 18 * 60 ? `${String(Math.floor((timeToMinutes(startTime) + 60) / 60)).padStart(2, '0')}:${String((timeToMinutes(startTime) + 60) % 60).padStart(2, '0')}` : '18:00') : f.endTime,
                      }));
                    }}
                  >
                    {START_OPTIONS.map((t) => (
                      <option key={t} value={t}>{time12(t)}</option>
                    ))}
                  </select>
                </div>
                <div className="field">
                  <label htmlFor="block-end">Hasta</label>
                  <select
                    id="block-end"
                    value={blockForm.endTime}
                    onChange={(e) => setBlockForm((f) => ({ ...f, endTime: e.target.value }))}
                  >
                    {END_OPTIONS.filter((t) => timeToMinutes(t) > timeToMinutes(blockForm.startTime)).map((t) => (
                      <option key={t} value={t}>{time12(t)}</option>
                    ))}
                  </select>
                </div>
              </div>
              <div className="field">
                <label htmlFor="block-reason">Motivo <span>(opcional)</span></label>
                <input
                  id="block-reason"
                  type="text"
                  placeholder="Ej. Capacitación, descanso, cita médica…"
                  value={blockForm.reason}
                  onChange={(e) => setBlockForm((f) => ({ ...f, reason: e.target.value }))}
                  maxLength={120}
                />
              </div>

              {blockError && (
                <div className="alert alert--error" role="alert">
                  <Info size={17} />
                  <span>{blockError}</span>
                </div>
              )}

              <div className="admin-blockform__actions">
                <button type="button" className="btn btn--outline" onClick={() => setBlockModalOpen(false)} disabled={blockSaving}>
                  Cancelar
                </button>
                <button type="submit" className="btn btn--primary" disabled={blockSaving}>
                  {blockSaving ? <span className="spinner" /> : <Lock size={15} />}
                  {blockSaving ? 'Bloqueando…' : 'Bloquear horario'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* ------------------------------------------------ DELETE BLOCK MODAL */}
      {blockDeleteTarget && (
        <div
          className="admin-modal"
          role="dialog"
          aria-modal="true"
          aria-label="Eliminar bloqueo"
          onClick={(e) => {
            if (e.target === e.currentTarget && !blockDeleting) setBlockDeleteTarget(null);
          }}
        >
          <div className="admin-modal__panel admin-confirm">
            <span className="admin-confirm__icon"><AlertTriangle size={24} /></span>
            <h2>¿Eliminar este bloqueo?</h2>
            <p>
              <strong>{capitalize(dateLongEs(blockDeleteTarget.date))}</strong>
              <br />
              {timeRange12(blockDeleteTarget.startTime, blockDeleteTarget.endTime)} · {blockDeleteTarget.reason}
            </p>
            <p className="admin-confirm__note">El horario volverá a estar disponible para reservas inmediatamente.</p>
            {blockError && (
              <div className="alert alert--error" role="alert">
                <Info size={17} />
                <span>{blockError}</span>
              </div>
            )}
            <div className="admin-confirm__actions">
              <button type="button" className="btn btn--outline" onClick={() => setBlockDeleteTarget(null)} disabled={blockDeleting}>
                Mantener bloqueo
              </button>
              <button type="button" className="btn btn--danger-soft" onClick={() => void confirmDeleteBlock()} disabled={blockDeleting}>
                {blockDeleting ? <span className="spinner spinner--dark" /> : <Trash2 size={15} />}
                {blockDeleting ? 'Eliminando…' : 'Sí, eliminar bloqueo'}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
