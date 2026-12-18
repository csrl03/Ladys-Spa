import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import {
  ArrowRight,
  Calendar,
  CalendarX2,
  CheckCircle2,
  Clock,
  ImagePlus,
  Info,
  MessageCircle,
  Search,
} from 'lucide-react';
import { backend, errorMessage } from '../lib/backend';
import {
  STATUS_META,
  capitalize,
  dateLongEs,
  formatCop,
  formatPhone,
  shortCode,
  timeRange12,
  timeToMinutes,
} from '../lib/format';
import { getDesignById } from '../lib/recommendation';
import { bogotaNow } from '../lib/schedule';
import { SITE, whatsappUrl } from '../lib/site';
import type { Appointment } from '../lib/types';

function normalizeCoPhone(raw: string): string {
  let digits = raw.replace(/\D/g, '');
  if (digits.length === 12 && digits.startsWith('57')) digits = digits.slice(2);
  return digits;
}

function isUpcoming(appt: Appointment, today: string, minutes: number): boolean {
  if (appt.status !== 'pending' && appt.status !== 'confirmed') return false;
  if (appt.date > today) return true;
  if (appt.date === today) return timeToMinutes(appt.startTime) >= minutes;
  return false;
}

export default function MyAppointmentsPage() {
  const [searchParams, setSearchParams] = useSearchParams();
  const initialPhone = searchParams.get('phone') ?? '';
  const [phone, setPhone] = useState(initialPhone);
  const [results, setResults] = useState<Appointment[]>([]);
  const [searched, setSearched] = useState(false);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [confirmCancelId, setConfirmCancelId] = useState<string | null>(null);
  const [cancellingId, setCancellingId] = useState<string | null>(null);
  const lastPhone = useRef('');
  const now = bogotaNow();

  const runLookup = useCallback(async (rawPhone: string, silent = false) => {
    const digits = normalizeCoPhone(rawPhone);
    if (!/^3\d{9}$/.test(digits)) {
      if (!silent) {
        setError('Escribe el celular colombiano de 10 dígitos con el que agendaste.');
        setSearched(false);
        setResults([]);
      }
      return;
    }
    setError(null);
    if (!silent) {
      setLoading(true);
      setNotice(null);
      setConfirmCancelId(null);
    }
    lastPhone.current = digits;
    try {
      const list = await backend.lookupAppointments(digits);
      setResults(list);
      setSearched(true);
      if (!silent) setSearchParams({ phone: digits }, { replace: true });
    } catch (err) {
      if (!silent) {
        setError(errorMessage(err, 'No pudimos consultar tus citas. Intenta de nuevo.'));
        setSearched(false);
      }
    } finally {
      if (!silent) setLoading(false);
    }
  }, [setSearchParams]);

  // Initial query param lookup (?phone=3001234567 from the confirmation view).
  useEffect(() => {
    if (initialPhone) void runLookup(initialPhone);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  // Refresh silently when the agenda changes in real time.
  useEffect(() => {
    let timer: number | undefined;
    const unsubscribe = backend.subscribeAvailability(() => {
      if (!lastPhone.current) return;
      if (timer) window.clearTimeout(timer);
      timer = window.setTimeout(() => void runLookup(lastPhone.current, true), 250);
    });
    return () => {
      if (timer) window.clearTimeout(timer);
      unsubscribe();
    };
  }, [runLookup]);

  const { upcoming, history } = useMemo(() => {
    const up: Appointment[] = [];
    const past: Appointment[] = [];
    for (const appt of results) {
      if (isUpcoming(appt, now.date, now.minutes)) up.push(appt);
      else past.push(appt);
    }
    up.sort((a, b) => (a.date + a.startTime > b.date + b.startTime ? 1 : -1));
    return { upcoming: up, history: past };
  }, [results, now.date, now.minutes]);

  const onSubmit = (event: React.FormEvent) => {
    event.preventDefault();
    void runLookup(phone);
  };

  const handleCancel = async (appt: Appointment) => {
    setCancellingId(appt.id);
    setError(null);
    try {
      const updated = await backend.cancelAppointment(appt.id, normalizeCoPhone(phone));
      setResults((prev) => prev.map((a) => (a.id === appt.id ? { ...a, ...updated, canCancel: false } : a)));
      setNotice(`Tu cita #${shortCode(appt.id)} fue cancelada. El horario quedó libre nuevamente.`);
    } catch (err) {
      setError(errorMessage(err, 'No pudimos cancelar tu cita. Escríbenos por WhatsApp.'));
    } finally {
      setCancellingId(null);
      setConfirmCancelId(null);
    }
  };

  const renderCards = (list: Appointment[]) =>
    list.map((appt) => {
      const meta = STATUS_META[appt.status];
      const active = appt.status === 'pending' || appt.status === 'confirmed';
      const waMessage = `Hola Lady’s Spa, soy ${appt.customerName}. Quiero consultar sobre mi cita #${shortCode(appt.id)} de ${appt.serviceName} el ${dateLongEs(appt.date)} a las ${timeRange12(appt.startTime, appt.endTime)}.`;
      return (
        <article key={appt.id} className={`appt-card ${appt.status === 'cancelled' ? 'is-cancelled' : ''}`}>
          <div className="appt-card__head">
            <span className={`pill pill--${meta.tone}`}>{meta.label}</span>
            <span className="appt-card__code">Cita #{shortCode(appt.id)}</span>
          </div>

          <div className="appt-card__main">
            <div>
              <h3>{appt.serviceName}</h3>
              <div className="appt-card__when">
                <span>
                  <Calendar size={14} />
                  {capitalize(dateLongEs(appt.date))}
                </span>
                <span>
                  <Clock size={14} />
                  {timeRange12(appt.startTime, appt.endTime)}
                </span>
              </div>
            </div>
            <div className="appt-card__price">
              <small>Valor de referencia</small>
              <strong>{formatCop(appt.servicePriceCop)}</strong>
            </div>
          </div>

          {appt.recommendationKey && (
            <div className="appt-card__notes">
              <strong>Look del Style Finder:</strong>{' '}
              {(() => {
                const look = getDesignById(appt.recommendationKey);
                return look ? `${look.name} · ${look.subtitle}` : appt.recommendationKey;
              })()}
            </div>
          )}

          {appt.notes && (
            <div className="appt-card__notes">
              <strong>Tus indicaciones:</strong> {appt.notes}
            </div>
          )}

          {appt.references.length > 0 && (
            <div className="appt-card__refs" aria-label="Imágenes de referencia">
              {appt.references.map((ref) => (
                <span key={ref.id} title={ref.name}>
                  {ref.url ? <img src={ref.url} alt={`Referencia ${ref.name}`} /> : <ImagePlus size={18} />}
                </span>
              ))}
            </div>
          )}

          {confirmCancelId === appt.id ? (
            <div className="cancel-confirm" role="alertdialog" aria-label="Confirmar cancelación">
              <p>¿Seguro que quieres cancelar esta cita? El cupo quedará libre para otra clienta.</p>
              <div>
                <button
                  type="button"
                  className="btn btn--danger-soft btn--sm"
                  onClick={() => void handleCancel(appt)}
                  disabled={cancellingId === appt.id}
                >
                  {cancellingId === appt.id ? 'Cancelando…' : 'Sí, cancelar mi cita'}
                </button>
                <button
                  type="button"
                  className="btn btn--outline btn--sm"
                  onClick={() => setConfirmCancelId(null)}
                  disabled={cancellingId === appt.id}
                >
                  No, mantenerla
                </button>
              </div>
            </div>
          ) : (
            <div className="appt-card__foot">
              <span>Agendada desde {appt.source === 'android' ? 'la app Android' : 'la web'}</span>
              <div className="appt-card__actions">
                {appt.canCancel && (
                  <button
                    type="button"
                    className="btn btn--danger-soft btn--sm"
                    onClick={() => {
                      setNotice(null);
                      setConfirmCancelId(appt.id);
                    }}
                  >
                    Cancelar cita
                  </button>
                )}
                <a href={whatsappUrl(waMessage)} target="_blank" rel="noreferrer" className="btn btn--outline btn--sm">
                  <MessageCircle size={14} />
                  {active ? 'Hablar con el spa' : 'Escribir por WhatsApp'}
                </a>
                {!active && appt.status !== 'cancelled' && (
                  <Link to="/agenda" className="btn btn--primary btn--sm">
                    Agendar de nuevo
                  </Link>
                )}
              </div>
            </div>
          )}
        </article>
      );
    });

  return (
    <div className="myappts">
      <section className="agenda-hero agenda-hero--small">
        <div className="container">
          <span className="eyebrow">Mis citas</span>
          <h1>
            Tus citas, <em>a la mano</em>.
          </h1>
          <p className="myappts__lead">
            Consulta el estado de tus reservas, revisa los detalles de tu diseño y cancela si tus planes cambian.
          </p>
        </div>
      </section>

      <div className="container myappts__grid">
        <div className="lookup-card">
          <span className="eyebrow eyebrow--no-line">Consulta segura</span>
          <h2>Encuentra tus citas</h2>
          <p>Escribe el mismo número de WhatsApp que usaste al agendar. No necesitas crear una cuenta.</p>

          <form className="lookup-form" onSubmit={onSubmit} noValidate>
            <label htmlFor="lookup-phone">Tu número de WhatsApp</label>
            <div className="lookup-form__row">
              <input
                id="lookup-phone"
                type="tel"
                inputMode="tel"
                autoComplete="tel"
                placeholder="Ej. 300 123 4567"
                value={phone}
                onChange={(e) => setPhone(e.target.value)}
                aria-invalid={Boolean(error)}
              />
              <button type="submit" className="btn btn--primary" disabled={loading}>
                {loading ? <span className="spinner" /> : <Search size={16} />}
                Consultar
              </button>
            </div>
          </form>

          {error && (
            <div className="alert alert--error" role="alert" style={{ marginTop: 12 }}>
              <Info size={17} />
              <span>{error}</span>
            </div>
          )}

          {backend.mode === 'demo' && (
            <div className="lookup-hint">
              <Info size={15} />
              <span>
                Modo demo: prueba con <strong>{SITE.demoLookupPhone}</strong>.{' '}
                <button
                  type="button"
                  className="link-inline"
                  onClick={() => {
                    setPhone(SITE.demoLookupPhone);
                    void runLookup(SITE.demoLookupPhone);
                  }}
                >
                  Usar este número
                </button>
              </span>
            </div>
          )}

          <ul className="lookup-steps">
            <li><span>1</span> Consulta tus citas próximas e históricas al instante.</li>
            <li><span>2</span> Si tu cita está pendiente o confirmada, puedes cancelarla hasta 2 horas antes.</li>
            <li><span>3</span> ¿Necesitas moverla o resolver una duda? Escríbenos por WhatsApp.</li>
          </ul>
          <a
            href={whatsappUrl('Hola Lady’s Spa, necesito ayuda con una de mis citas.')}
            target="_blank"
            rel="noreferrer"
            className="btn btn--outline btn--block"
            style={{ marginTop: 14 }}
          >
            <MessageCircle size={16} />
            Escribir al spa
          </a>
        </div>

        <div className="myappts__results" aria-live="polite">
          {notice && (
            <div className="alert alert--success" style={{ marginBottom: 14 }}>
              <CheckCircle2 size={18} />
              <span>{notice}</span>
            </div>
          )}

          {loading && (
            <div className="appt-list">
              {[1, 2].map((i) => (
                <div key={i} className="skeleton" style={{ height: 172, borderRadius: 24 }} />
              ))}
            </div>
          )}

          {!loading && !searched && (
            <div className="appt-empty">
              <span className="appt-empty__icon">
                <Calendar size={28} strokeWidth={1.4} />
              </span>
              <h3>Tu espacio te espera</h3>
              <p>
                Ingresa tu número de WhatsApp para ver tus citas, el diseño que elegiste y tu código de reserva.
              </p>
              <Link to="/agenda" className="btn btn--primary btn--sm" style={{ marginTop: 8 }}>
                <Calendar size={15} />
                Agendar mi primera cita
              </Link>
            </div>
          )}

          {!loading && searched && results.length === 0 && (
            <div className="appt-empty">
              <span className="appt-empty__icon">
                <CalendarX2 size={28} strokeWidth={1.4} />
              </span>
              <h3>No encontramos citas</h3>
              <p>
                No hay reservas registradas con el número {formatPhone(normalizeCoPhone(phone))}. Revisa que sea el
                mismo con el que agendaste o anímate a reservar tu próximo look.
              </p>
              <Link to="/agenda" className="btn btn--primary btn--sm" style={{ marginTop: 8 }}>
                <Calendar size={15} />
                Agendar una cita
                <ArrowRight size={15} />
              </Link>
            </div>
          )}

          {!loading && searched && results.length > 0 && (
            <div className="appt-list">
              {upcoming.length > 0 && (
                <>
                  <div className="appt-list__title">Próximas citas</div>
                  {renderCards(upcoming)}
                </>
              )}
              {history.length > 0 && (
                <>
                  <div className="appt-list__title">Historial</div>
                  {renderCards(history)}
                </>
              )}
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
