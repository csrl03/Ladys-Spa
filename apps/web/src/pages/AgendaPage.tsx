import {
  useCallback,
  useEffect,
  useMemo,
  useRef,
  useState,
  type ChangeEvent,
  type DragEvent,
} from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import {
  ArrowLeft,
  ArrowRight,
  Calendar as CalendarIcon,
  Check,
  CheckCircle2,
  ChevronLeft,
  ChevronRight,
  Clock,
  Eye,
  Flower2,
  Gem,
  Heart,
  ImagePlus,
  Info,
  Mail,
  Palette,
  ShieldCheck,
  Sparkles,
  Sun,
  Sunset,
  Upload,
  X,
} from 'lucide-react';
import { backend, errorMessage, isConflictError } from '../lib/backend';
import { MAX_REFERENCE_FILES, validateReferenceFile } from '../lib/demoBackend';
import {
  addDaysISO,
  addMonthsISO,
  capitalize,
  dateLongEs,
  daysInMonth,
  durationLabel,
  formatCop,
  formatPhone,
  monthNameEs,
  parseISODate,
  shortCode,
  time12,
  timeRange12,
  timeToMinutes,
  toISODate,
} from '../lib/format';
import {
  MAX_ADVANCE_DAYS,
  bogotaNow,
  bookableMonths,
  currentMonthISO,
  isDateSelectable,
} from '../lib/schedule';
import { SEED_SERVICES } from '../lib/services';
import { getDesignById } from '../lib/recommendation';
import type { Appointment, DayAvailability, Service, Slot } from '../lib/types';

const SERVICE_ICONS: Record<string, typeof Sparkles> = {
  hand: Sparkles,
  sparkles: Sparkles,
  gem: Gem,
  flower: Flower2,
  palette: Palette,
  heart: Heart,
  eye: Eye,
};

type Step = 1 | 2 | 3;

function normalizeCoPhone(raw: string): string {
  let digits = raw.replace(/\D/g, '');
  if (digits.length === 12 && digits.startsWith('57')) digits = digits.slice(2);
  return digits;
}

function coPhoneError(digits: string): string | null {
  if (!digits) return 'Ingresa tu número de WhatsApp.';
  if (!/^3\d{9}$/.test(digits)) return 'Escribe un celular colombiano de 10 dígitos (empieza por 3).';
  return null;
}

function emailError(email: string): string | null {
  const value = email.trim();
  if (!value) return null;
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(value)) return 'Revisa tu correo electrónico (ejemplo: nombre@correo.com).';
  return null;
}

export default function AgendaPage() {
  const [searchParams] = useSearchParams();
  const lookId = searchParams.get('look');
  const lookDesign = getDesignById(lookId);
  const queryService = searchParams.get('service');
  const flowRef = useRef<HTMLDivElement | null>(null);
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const previewUrls = useRef<string[]>([]);

  const initialNow = useMemo(() => bogotaNow(), []);
  const [now, setNow] = useState(initialNow);

  const [services, setServices] = useState<Service[]>([]);
  const [servicesLoading, setServicesLoading] = useState(true);
  const [serviceId, setServiceId] = useState('');
  const [step, setStep] = useState<Step>(1);

  const [monthISO, setMonthISO] = useState(() => currentMonthISO(initialNow.date));
  const [monthSummary, setMonthSummary] = useState<DayAvailability[]>([]);
  const [summaryLoading, setSummaryLoading] = useState(false);
  const [summaryError, setSummaryError] = useState<string | null>(null);
  const [selectedDate, setSelectedDate] = useState('');
  const [slots, setSlots] = useState<Slot[]>([]);
  const [slotsLoading, setSlotsLoading] = useState(false);
  const [slotsError, setSlotsError] = useState<string | null>(null);
  const [selectedTime, setSelectedTime] = useState('');
  const [refreshTick, setRefreshTick] = useState(0);

  const [name, setName] = useState('');
  const [phone, setPhone] = useState('');
  const [email, setEmail] = useState('');
  const [notes, setNotes] = useState(() =>
    lookDesign ? `Me encanta el look ${lookDesign.name} (${lookDesign.subtitle}). ` : '',
  );
  const [consent, setConsent] = useState(false);
  const [references, setReferences] = useState<{ file: File; url: string }[]>([]);
  const [fileError, setFileError] = useState<string | null>(null);
  const [fieldErrors, setFieldErrors] = useState<Record<string, string>>({});
  const [submitError, setSubmitError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);
  const [appointment, setAppointment] = useState<Appointment | null>(null);

  const selectedService = services.find((s) => s.id === serviceId) ?? null;
  const today = now.date;

  // Minute ticker so "past" slots and today's date stay accurate.
  useEffect(() => {
    const id = window.setInterval(() => setNow(bogotaNow()), 30_000);
    return () => window.clearInterval(id);
  }, []);

  // Cleanup object URLs.
  useEffect(
    () => () => {
      previewUrls.current.forEach((url) => URL.revokeObjectURL(url));
    },
    [],
  );

  // Load services once and pick the initial one.
  useEffect(() => {
    let cancelled = false;
    backend
      .listServices()
      .then((list) => {
        if (cancelled) return;
        const usable = list.length ? list : SEED_SERVICES;
        setServices(usable);
        setServicesLoading(false);
        const q = (queryService ?? '').trim();
        const fromQuery = usable.find((s) => s.slug === q || s.id === q);
        const fromLook = lookDesign ? usable.find((s) => s.slug === lookDesign.suggestedService) : undefined;
        const fallback = usable.find((s) => s.slug === 'semipermanente') ?? usable[0];
        const chosen = fromQuery ?? fromLook ?? fallback;
        if (chosen) setServiceId(chosen.id);
      })
      .catch(() => {
        if (cancelled) return;
        setServices(SEED_SERVICES);
        setServicesLoading(false);
        const q = (queryService ?? '').trim();
        const fromQuery = SEED_SERVICES.find((s) => s.slug === q || s.id === q);
        const fromLook = lookDesign ? SEED_SERVICES.find((s) => s.slug === lookDesign.suggestedService) : undefined;
        setServiceId((fromQuery ?? fromLook ?? SEED_SERVICES[1]).id);
      });
    return () => {
      cancelled = true;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  // Refetch month summary when service, month or refresh tick changes.
  useEffect(() => {
    if (!serviceId || !selectedService) return;
    let cancelled = false;
    setSummaryLoading(true);
    setSummaryError(null);
    backend
      .getMonthAvailability(monthISO, serviceId)
      .then((data) => {
        if (!cancelled) setMonthSummary(data);
      })
      .catch((err) => {
        if (!cancelled) setSummaryError(errorMessage(err, 'No pudimos cargar el calendario. Intenta de nuevo.'));
      })
      .finally(() => {
        if (!cancelled) setSummaryLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [serviceId, selectedService, monthISO, refreshTick, today]);

  // Refetch slots for the selected day.
  useEffect(() => {
    if (!selectedDate || !serviceId) {
      setSlots([]);
      return;
    }
    let cancelled = false;
    setSlotsLoading(true);
    setSlotsError(null);
    backend
      .getAvailability(selectedDate, serviceId)
      .then((data) => {
        if (!cancelled) setSlots(data);
      })
      .catch((err) => {
        if (!cancelled) setSlotsError(errorMessage(err, 'No pudimos cargar los horarios. Intenta de nuevo.'));
      })
      .finally(() => {
        if (!cancelled) setSlotsLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [selectedDate, serviceId, refreshTick]);

  // Realtime: another client booked, a block changed, or admin updated something.
  useEffect(() => {
    let timer: number | undefined;
    const unsubscribe = backend.subscribeAvailability(() => {
      if (timer) window.clearTimeout(timer);
      timer = window.setTimeout(() => setRefreshTick((t) => t + 1), 140);
    });
    return () => {
      if (timer) window.clearTimeout(timer);
      unsubscribe();
    };
  }, []);

  // If a selected slot disappears after a refresh, unselect it.
  useEffect(() => {
    if (!selectedTime || slotsLoading) return;
    const stillThere = slots.find((s) => s.time === selectedTime && s.available);
    if (!stillThere && slots.length > 0) setSelectedTime('');
  }, [slots, slotsLoading, selectedTime]);

  const goToStep = useCallback(
    (next: Step) => {
      setStep(next);
      if (next > 1) {
        window.setTimeout(() => flowRef.current?.scrollIntoView({ behavior: 'smooth', block: 'start' }), 40);
      }
    },
    [],
  );

  const handleServicePick = (id: string) => {
    if (id === serviceId) return;
    setServiceId(id);
    setSelectedTime('');
    setSelectedDate('');
    setSubmitError(null);
  };

  const changeMonth = (delta: number) => {
    const next = addMonthsISO(monthISO, delta);
    if (!bookableMonths(today).includes(next)) return;
    setMonthISO(next);
    setSelectedDate('');
    setSelectedTime('');
  };

  const monthMap = useMemo(() => {
    const map = new Map<string, number>();
    monthSummary.forEach((d) => map.set(d.date, d.availableCount));
    return map;
  }, [monthSummary]);

  const canGoPrevMonth = bookableMonths(today).includes(addMonthsISO(monthISO, -1));
  const canGoNextMonth = bookableMonths(today).includes(addMonthsISO(monthISO, 1));
  const horizon = addDaysISO(today, MAX_ADVANCE_DAYS);

  const calendarCells = useMemo(() => {
    const first = parseISODate(monthISO);
    const offset = (first.getDay() + 6) % 7; // Monday first
    const total = daysInMonth(monthISO);
    const cells: (string | null)[] = Array.from({ length: offset }, () => null);
    for (let d = 1; d <= total; d++) cells.push(toISODate(new Date(first.getFullYear(), first.getMonth(), d, 12)));
    while (cells.length % 7 !== 0) cells.push(null);
    return cells;
  }, [monthISO]);

  const loadDemoMonthFallback = () => {
    // Used only if backend month call fails in demo mode: derive from seeded state via a retry.
    setRefreshTick((t) => t + 1);
  };

  const morningSlots = slots.filter((s) => timeToMinutes(s.time) < 13 * 60);
  const afternoonSlots = slots.filter((s) => timeToMinutes(s.time) >= 14 * 60);
  const selectedSlot = slots.find((s) => s.time === selectedTime) ?? null;

  // Reference uploads ---------------------------------------------------------
  const addFiles = (fileList: FileList | File[]) => {
    setFileError(null);
    const incoming = Array.from(fileList);
    if (incoming.length === 0) return;
    const errors: string[] = [];
    const accepted: { file: File; url: string }[] = [];
    let count = references.length;
    for (const file of incoming) {
      if (count >= MAX_REFERENCE_FILES) {
        errors.push(`Solo puedes adjuntar ${MAX_REFERENCE_FILES} imágenes de referencia.`);
        break;
      }
      const invalid = validateReferenceFile(file);
      if (invalid) {
        errors.push(invalid);
        continue;
      }
      const duplicate = references.some((r) => r.file.name === file.name && r.file.size === file.size);
      if (duplicate) continue;
      const url = URL.createObjectURL(file);
      previewUrls.current.push(url);
      accepted.push({ file, url });
      count += 1;
    }
    if (accepted.length) setReferences((prev) => [...prev, ...accepted].slice(0, MAX_REFERENCE_FILES));
    if (errors.length) setFileError(errors[0]);
    if (fileInputRef.current) fileInputRef.current.value = '';
  };

  const removeReference = (url: string) => {
    setReferences((prev) => {
      const target = prev.find((r) => r.url === url);
      if (target) URL.revokeObjectURL(target.url);
      return prev.filter((r) => r.url !== url);
    });
    setFileError(null);
  };

  const onFileChange = (event: ChangeEvent<HTMLInputElement>) => {
    if (event.target.files) addFiles(event.target.files);
  };

  const onDrop = (event: DragEvent<HTMLLabelElement>) => {
    event.preventDefault();
    if (event.dataTransfer.files) addFiles(event.dataTransfer.files);
  };

  // Submit -------------------------------------------------------------------
  const validateForm = (): boolean => {
    const errors: Record<string, string> = {};
    const cleanName = name.trim();
    const digits = normalizeCoPhone(phone);
    if (cleanName.length < 3) errors.name = 'Escribe tu nombre completo.';
    else if (cleanName.length > 80) errors.name = 'El nombre no puede superar 80 caracteres.';
    const phoneErr = coPhoneError(digits);
    if (phoneErr) errors.phone = phoneErr;
    const emailErr = emailError(email);
    if (emailErr) errors.email = emailErr;
    if (notes.trim().length > 500) errors.notes = 'Las notas no pueden superar 500 caracteres.';
    if (!consent) errors.consent = 'Necesitamos tu autorización para tratar tus datos y gestionar la cita.';
    setFieldErrors(errors);
    return Object.keys(errors).length === 0;
  };

  const handleSubmit = async (event: React.FormEvent) => {
    event.preventDefault();
    setSubmitError(null);
    if (!validateForm()) return;
    if (!selectedService || !selectedDate || !selectedTime) {
      setSubmitError('Tu selección de servicio, fecha u hora está incompleta. Vuelve al paso anterior.');
      return;
    }
    setSubmitting(true);
    try {
      const created = await backend.createAppointment({
        serviceId: selectedService.id,
        date: selectedDate,
        startTime: selectedTime,
        customerName: name.trim(),
        customerPhone: normalizeCoPhone(phone),
        customerEmail: email.trim(),
        notes: notes.trim(),
        recommendationKey: lookDesign?.id ?? null,
        source: 'web',
        referenceFiles: references.map((r) => r.file),
      });
      setAppointment(created);
      setRefreshTick((t) => t + 1);
      window.scrollTo({ top: 0, behavior: 'smooth' });
    } catch (err) {
      const msg = errorMessage(err, 'No pudimos crear tu cita. Intenta de nuevo.');
      setSubmitError(msg);
      if (isConflictError(err)) {
        setSelectedTime('');
        setRefreshTick((t) => t + 1);
        setStep(2);
        window.setTimeout(() => flowRef.current?.scrollIntoView({ behavior: 'smooth', block: 'start' }), 60);
      }
    } finally {
      setSubmitting(false);
    }
  };

  const resetBooking = () => {
    references.forEach((r) => URL.revokeObjectURL(r.url));
    setReferences([]);
    setAppointment(null);
    setStep(1);
    setSelectedDate('');
    setSelectedTime('');
    setSelectedTime('');
    setName('');
    setPhone('');
    setEmail('');
    setNotes('');
    setConsent(false);
    setFieldErrors({});
    setSubmitError(null);
    setFileError(null);
    setNow(bogotaNow());
    setMonthISO(currentMonthISO(bogotaNow().date));
    setRefreshTick((t) => t + 1);
    if (lookDesign) setServiceId(selectedService?.id ?? serviceId);
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };

  // ---------------------------------------------------------------- CONFIRMED
  if (appointment) {
    const firstName = appointment.customerName.split(' ')[0];
    return (
      <div className="agenda-page">
        <section className="agenda-hero agenda-hero--small">
          <div className="container">
            <span className="eyebrow">Agenda inteligente</span>
            <h1>
              Tu momento <em>está reservado</em>.
            </h1>
          </div>
        </section>
        <section className="booking booking--confirm">
          <div className="container">
            <div className="confirm-card">
              <div className="confirm-card__check" aria-hidden="true">
                <span />
                <Check size={38} strokeWidth={2.4} />
              </div>
              <span className="pill pill--warning">Pendiente de confirmación</span>
              <h2>¡Listo, {firstName}!</h2>
              <p className="confirm-card__lead">
                Recibimos tu solicitud de cita. El equipo de Lady&apos;s Spa te contactará por WhatsApp para confirmar
                los detalles de tu diseño.
              </p>

              {backend.mode === 'supabase' && appointment.customerEmail && (
                <p className="confirm-email-note">
                  <Mail size={15} />
                  <span>
                    También enviaremos avisos a <strong>{appointment.customerEmail}</strong> cuando Lady&apos;s Spa
                    confirme o cancele tu cita.
                  </span>
                </p>
              )}

              <div className="confirm-code">
                <span>Código de tu cita</span>
                <strong>#{shortCode(appointment.id)}</strong>
              </div>

              <dl className="confirm-details">
                <div>
                  <dt>Servicio</dt>
                  <dd>{appointment.serviceName}</dd>
                </div>
                <div>
                  <dt>Fecha</dt>
                  <dd>{capitalize(dateLongEs(appointment.date))}</dd>
                </div>
                <div>
                  <dt>Hora</dt>
                  <dd>{timeRange12(appointment.startTime, appointment.endTime)}</dd>
                </div>
                <div>
                  <dt>Duración</dt>
                  <dd>{durationLabel(appointment.serviceDurationMin)}</dd>
                </div>
                <div>
                  <dt>Valor de referencia</dt>
                  <dd>{formatCop(appointment.servicePriceCop)}</dd>
                </div>
                <div>
                  <dt>WhatsApp</dt>
                  <dd>{formatPhone(appointment.customerPhone)}</dd>
                </div>
              </dl>

              {lookDesign && (
                <div className="confirm-look">
                  <img src={lookDesign.image} alt={lookDesign.name} />
                  <div>
                    <small>Look recomendado para ti</small>
                    <strong>{lookDesign.name}</strong>
                    <span>{lookDesign.subtitle}</span>
                  </div>
                </div>
              )}

              {appointment.notes && (
                <div className="confirm-notes">
                  <strong>Tus indicaciones</strong>
                  <p>{appointment.notes}</p>
                </div>
              )}

              {appointment.references.length > 0 && (
                <div className="confirm-refs">
                  <strong>Imágenes de referencia ({appointment.references.length})</strong>
                  <div>
                    {appointment.references.map((ref, index) => {
                      // Cloud mode returns only storage paths; reuse the local preview the client selected.
                      const previewUrl = ref.url ?? references[index]?.url;
                      return (
                        <span key={ref.id}>
                          {previewUrl ? <img src={previewUrl} alt={`Referencia: ${ref.name}`} /> : <ImagePlus size={18} />}
                        </span>
                      );
                    })}
                  </div>
                </div>
              )}

              <div className="confirm-next">
                <h3>¿Qué sigue?</h3>
                <ol>
                  <li><span>1</span> Te escribimos por WhatsApp para confirmar tu cita y ultimar detalles.</li>
                  <li><span>2</span> Llega 5 minutos antes; si tienes más referencias, tráelas en tu celular.</li>
                  <li><span>3</span> Si necesitas cancelar, hazlo desde &ldquo;Mis citas&rdquo; hasta 2 horas antes.</li>
                </ol>
              </div>

              <div className="confirm-actions">
                <Link to={`/mis-citas?phone=${appointment.customerPhone}`} className="btn btn--primary">
                  <CalendarIcon size={17} />
                  Ver mis citas
                </Link>
                <button type="button" className="btn btn--outline" onClick={resetBooking}>
                  Agendar otra cita
                </button>
                <Link to="/" className="btn btn--outline">
                  Volver al inicio
                </Link>
              </div>
              {backend.mode === 'demo' && (
                <p className="agenda-demo-note">
                  <Info size={14} /> Modo demo: esta cita se guardó en este navegador y ya ocupa el horario en la agenda.
                </p>
              )}
            </div>
          </div>
        </section>
      </div>
    );
  }

  // ------------------------------------------------------------------ BOOKING
  return (
    <div className="agenda-page">
      <section className="agenda-hero">
        <div className="agenda-hero__bg" aria-hidden="true" />
        <div className="container agenda-hero__row">
          <div className="agenda-hero__copy">
            <span className="eyebrow">Agenda inteligente</span>
            <h1>
              Reserva tu momento <em>Lady&apos;s</em>.
            </h1>
            <p>
              Elige tu servicio, mira los cupos reales y guarda tu cita en menos de un minuto. Sin llamadas, sin
              esperas y con tu diseño favorito desde el primer clic.
            </p>
          </div>
          <div className="agenda-hero__trust">
            <span className="pill pill--live">Disponibilidad en vivo</span>
            <ul>
              <li><Check size={14} /> Agenda actualizada al instante</li>
              <li><Check size={14} /> Confirmación inmediata de tu cupo</li>
              <li><Check size={14} /> Adjunta fotos de referencia</li>
            </ul>
          </div>
        </div>
      </section>

      <section className="booking">
        <div className="container booking__grid">
          <div className="booking__main" ref={flowRef}>
            <ol className="stepper" aria-label="Pasos para agendar">
              {(
                [
                  [1, 'Servicio', 'Elige tu ritual'],
                  [2, 'Fecha y hora', 'Cupos en vivo'],
                  [3, 'Tus datos', 'Confirma tu cita'],
                ] as const
              ).map(([n, label, hint], index) => {
                const state = step === n ? 'current' : step > n ? 'done' : 'upcoming';
                return (
                  <li key={n} className={`stepper__item is-${state}`}>
                    <button
                      type="button"
                      onClick={() => {
                        if (n < step) goToStep(n as Step);
                      }}
                      disabled={n >= step}
                      aria-current={step === n ? 'step' : undefined}
                    >
                      <span className="stepper__num">{state === 'done' ? <Check size={15} strokeWidth={3} /> : n}</span>
                      <span className="stepper__text">
                        <strong>{label}</strong>
                        <small>{hint}</small>
                      </span>
                    </button>
                    {index < 2 && <span className="stepper__line" aria-hidden="true" />}
                  </li>
                );
              })}
            </ol>

            {/* ---------------------------------------------------- STEP 1 */}
            {step === 1 && (
              <div className="booking-card">
                <div className="booking-card__head">
                  <span className="eyebrow">Paso 1 · Servicio</span>
                  <h2>¿Qué te vas a consentir hoy?</h2>
                  <p>Elige el servicio que quieres agendar. La duración define los horarios disponibles.</p>
                </div>

                {lookDesign && (
                  <div className="look-banner">
                    <img src={lookDesign.image} alt={lookDesign.name} />
                    <div className="look-banner__copy">
                      <span className="pill pill--blush"><Sparkles size={12} /> Look recomendado</span>
                      <strong>{lookDesign.name}</strong>
                      <span>{lookDesign.subtitle} · lo preseleccionamos según tu Style Finder</span>
                    </div>
                    <div className="look-banner__colors" aria-hidden="true">
                      {lookDesign.colors.map((color) => (
                        <i key={color} style={{ background: color }} />
                      ))}
                    </div>
                  </div>
                )}

                {servicesLoading ? (
                  <div className="pick-services">
                    {[1, 2, 3, 4].map((i) => (
                      <div key={i} className="skeleton pick-service-skeleton" />
                    ))}
                  </div>
                ) : (
                  <div className="pick-services" role="radiogroup" aria-label="Servicios">
                    {services.map((service) => {
                      const Icon = SERVICE_ICONS[service.icon] ?? Sparkles;
                      const selected = service.id === serviceId;
                      return (
                        <button
                          key={service.id}
                          type="button"
                          role="radio"
                          aria-checked={selected}
                          className={`pick-service ${selected ? 'is-selected' : ''}`}
                          onClick={() => handleServicePick(service.id)}
                        >
                          <span className="pick-service__icon">
                            <Icon size={20} strokeWidth={1.6} />
                          </span>
                          <span className="pick-service__body">
                            <strong>{service.name}</strong>
                            <small>{service.description}</small>
                            <span className="pick-service__meta">
                              <i><Clock size={13} /> {durationLabel(service.durationMin)}</i>
                              <b>{formatCop(service.priceCop)}</b>
                            </span>
                          </span>
                          <span className="pick-service__radio" aria-hidden="true">
                            {selected && <Check size={13} strokeWidth={3} />}
                          </span>
                        </button>
                      );
                    })}
                  </div>
                )}

                <div className="booking-card__foot">
                  <span className="booking-card__hint">
                    <Info size={14} /> Los precios son de referencia; tu diseño final se cotiza antes de empezar.
                  </span>
                  <button
                    type="button"
                    className="btn btn--primary btn--lg"
                    disabled={!serviceId || !selectedService}
                    onClick={() => goToStep(2)}
                  >
                    Ver fechas y horas
                    <ArrowRight size={17} className="icon-arrow" />
                  </button>
                </div>
              </div>
            )}

            {/* ---------------------------------------------------- STEP 2 */}
            {step === 2 && selectedService && (
              <div className="booking-card">
                <div className="booking-card__head">
                  <span className="eyebrow">Paso 2 · Fecha y hora</span>
                  <h2>Elige el día perfecto.</h2>
                  <p>
                    Estás agendando <strong>{selectedService.name}</strong> ({durationLabel(selectedService.durationMin)}).
                    Los cupos ocupados se actualizan en tiempo real.
                  </p>
                </div>

                {submitError && (
                  <div className="alert alert--error" role="alert" style={{ marginBottom: 16 }}>
                    <Info size={18} />
                    <span>{submitError}</span>
                  </div>
                )}

                <div className="scheduler">
                  <div className="calendar-panel">
                    <div className="calendar-panel__top">
                      <button
                        type="button"
                        className="cal-nav"
                        onClick={() => changeMonth(-1)}
                        disabled={!canGoPrevMonth}
                        aria-label="Mes anterior"
                      >
                        <ChevronLeft size={18} />
                      </button>
                      <strong>{capitalize(monthNameEs(monthISO))}</strong>
                      <button
                        type="button"
                        className="cal-nav"
                        onClick={() => changeMonth(1)}
                        disabled={!canGoNextMonth}
                        aria-label="Mes siguiente"
                      >
                        <ChevronRight size={18} />
                      </button>
                    </div>

                    <div className="calendar-weekdays" aria-hidden="true">
                      {['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'].map((d) => (
                        <span key={d}>{d}</span>
                      ))}
                    </div>

                    <div className={`calendar-grid ${summaryLoading ? 'is-loading' : ''}`}>
                      {calendarCells.map((date, index) => {
                        if (!date) return <span key={`empty-${index}`} className="cal-cell cal-cell--empty" />;
                        const count = monthMap.get(date) ?? 0;
                        const inRange = isDateSelectable(date, today) && date <= horizon;
                        const isSunday = new Date(`${date}T12:00:00`).getDay() === 0;
                        const disabled = !inRange || count <= 0 || isSunday;
                        const selected = date === selectedDate;
                        const isToday = date === today;
                        return (
                          <button
                            key={date}
                            type="button"
                            className={`cal-cell ${selected ? 'is-selected' : ''} ${isToday ? 'is-today' : ''} ${disabled ? 'is-disabled' : ''}`}
                            disabled={disabled || summaryLoading}
                            onClick={() => {
                              setSelectedDate(date);
                              setSelectedTime('');
                              setSubmitError(null);
                            }}
                            aria-label={`${dateLongEs(date)}: ${count > 0 ? `${count} horarios disponibles` : 'sin disponibilidad'}`}
                            aria-pressed={selected}
                          >
                            <span className="cal-daynum">{Number(date.slice(8, 10))}</span>
                            {!disabled ? (
                              <span className="cal-count">{count} {count === 1 ? 'cupo' : 'cupos'}</span>
                            ) : (
                              <span className="cal-count cal-count--muted">{isSunday ? 'cerrado' : '—'}</span>
                            )}
                          </button>
                        );
                      })}
                    </div>

                    {summaryError && (
                      <div className="alert alert--error" style={{ marginTop: 14 }}>
                        <Info size={18} />
                        <span>
                          {summaryError}{' '}
                          <button type="button" className="link-inline" onClick={loadDemoMonthFallback}>
                            Reintentar
                          </button>
                        </span>
                      </div>
                    )}

                    <div className="calendar-legend">
                      <span><i className="legend-dot legend-dot--free" /> Con cupos</span>
                      <span><i className="legend-dot legend-dot--off" /> Sin cupos / cerrado</span>
                      <span><i className="legend-dot legend-dot--today" /> Hoy</span>
                    </div>
                    <p className="calendar-note">
                      <Clock size={13} /> Lun–Vie 9:00 a. m. – 1:00 p. m. y 2:00 – 6:00 p. m. · Sáb 9:00 a. m. – 2:00 p. m.
                      Reserva con al menos 1 hora de anticipación.
                    </p>
                  </div>

                  <div className="slots-panel">
                    {!selectedDate ? (
                      <div className="slots-empty">
                        <span className="slots-empty__icon">
                          <CalendarIcon size={26} strokeWidth={1.4} />
                        </span>
                        <h3>Elige un día en el calendario</h3>
                        <p>Verás aquí los horarios libres y ocupados para tu servicio.</p>
                        <div className="slots-legend">
                          <span><i className="slot-swatch slot-swatch--free" /> Disponible</span>
                          <span><i className="slot-swatch slot-swatch--busy" /> Ocupado</span>
                          <span><i className="slot-swatch slot-swatch--blocked" /> No disponible</span>
                        </div>
                      </div>
                    ) : (
                      <>
                        <div className="slots-head">
                          <div>
                            <span className="eyebrow eyebrow--no-line">Horarios disponibles</span>
                            <h3>{capitalize(dateLongEs(selectedDate))}</h3>
                          </div>
                          <span className="pill pill--live">En vivo</span>
                        </div>

                        {slotsError && (
                          <div className="alert alert--error">
                            <Info size={18} />
                            <span>
                              {slotsError}{' '}
                              <button type="button" className="link-inline" onClick={() => setRefreshTick((t) => t + 1)}>
                                Reintentar
                              </button>
                            </span>
                          </div>
                        )}

                        {slotsLoading ? (
                          <div className="slots-loading">
                            {[1, 2, 3, 4, 5, 6, 7, 8].map((i) => (
                              <div key={i} className="skeleton slot-skeleton" />
                            ))}
                          </div>
                        ) : slots.length === 0 ? (
                          <div className="slots-empty slots-empty--inline">
                            <h3>No hay atención este día</h3>
                            <p>Elige otra fecha marcada con cupos disponibles en el calendario.</p>
                          </div>
                        ) : (
                          <>
                            <div className="slots-scroll">
                              {morningSlots.length > 0 && (
                                <div className="slot-group">
                                  <span className="slot-group__label"><Sun size={15} /> Mañana</span>
                                  <div className="slot-grid">
                                    {morningSlots.map((slot) => (
                                      <SlotButton
                                        key={slot.time}
                                        slot={slot}
                                        selected={selectedTime === slot.time}
                                        onSelect={() => {
                                          setSelectedTime(slot.time);
                                          setSubmitError(null);
                                        }}
                                      />
                                    ))}
                                  </div>
                                </div>
                              )}
                              {afternoonSlots.length > 0 && (
                                <div className="slot-group">
                                  <span className="slot-group__label"><Sunset size={15} /> Tarde</span>
                                  <div className="slot-grid">
                                    {afternoonSlots.map((slot) => (
                                      <SlotButton
                                        key={slot.time}
                                        slot={slot}
                                        selected={selectedTime === slot.time}
                                        onSelect={() => {
                                          setSelectedTime(slot.time);
                                          setSubmitError(null);
                                        }}
                                      />
                                    ))}
                                  </div>
                                </div>
                              )}
                            </div>
                            <div className="slots-legend slots-legend--bottom">
                              <span><i className="slot-swatch slot-swatch--free" /> Disponible</span>
                              <span><i className="slot-swatch slot-swatch--busy" /> Ocupado</span>
                              <span><i className="slot-swatch slot-swatch--blocked" /> Bloqueado</span>
                              <span><i className="slot-swatch slot-swatch--past" /> No disponible</span>
                            </div>
                          </>
                        )}
                      </>
                    )}
                  </div>
                </div>

                <div className="booking-card__foot booking-card__foot--split">
                  <button type="button" className="btn btn--outline" onClick={() => goToStep(1)}>
                    <ArrowLeft size={16} />
                    Cambiar servicio
                  </button>
                  <div className="booking-card__foot-right">
                    {selectedSlot && selectedDate && (
                      <span className="chosen-slot">
                        <CheckCircle2 size={16} />
                        {capitalize(dateLongEs(selectedDate))} · {timeRange12(selectedSlot.time, selectedSlot.endTime)}
                      </span>
                    )}
                    <button
                      type="button"
                      className="btn btn--primary btn--lg"
                      disabled={!selectedTime || !selectedSlot}
                      onClick={() => goToStep(3)}
                    >
                      Continuar con mis datos
                      <ArrowRight size={17} className="icon-arrow" />
                    </button>
                  </div>
                </div>
              </div>
            )}

            {/* ---------------------------------------------------- STEP 3 */}
            {step === 3 && selectedService && selectedDate && selectedSlot && (
              <form className="booking-card booking-form" onSubmit={handleSubmit} noValidate>
                <div className="booking-card__head">
                  <span className="eyebrow">Paso 3 · Tus datos</span>
                  <h2>Ya casi es tuyo.</h2>
                  <p>Cuéntanos cómo te llamamos y, si quieres, adjunta fotos del diseño que imaginas.</p>
                </div>

                {backend.mode === 'demo' && (
                  <div className="alert alert--info">
                    <Info size={18} />
                    <span>
                      Estás en <strong>modo demo</strong>: tu cita se guardará en este navegador y podrás verla en el
                      panel administrativo con el código <strong>lady2026</strong>.
                    </span>
                  </div>
                )}

                <div className="form-grid">
                  <div className={`field ${fieldErrors.name ? 'has-error' : ''}`}>
                    <label htmlFor="booking-name">Nombre completo *</label>
                    <input
                      id="booking-name"
                      name="name"
                      type="text"
                      autoComplete="name"
                      placeholder="Ej. Valentina Ríos"
                      value={name}
                      onChange={(e) => {
                        setName(e.target.value);
                        if (fieldErrors.name) setFieldErrors((p) => ({ ...p, name: '' }));
                      }}
                      aria-invalid={Boolean(fieldErrors.name)}
                      aria-describedby={fieldErrors.name ? 'err-name' : undefined}
                      maxLength={80}
                    />
                    {fieldErrors.name && <small id="err-name" className="field__error">{fieldErrors.name}</small>}
                  </div>

                  <div className={`field ${fieldErrors.phone ? 'has-error' : ''}`}>
                    <label htmlFor="booking-phone">WhatsApp *</label>
                    <input
                      id="booking-phone"
                      name="phone"
                      type="tel"
                      inputMode="tel"
                      autoComplete="tel"
                      placeholder="Ej. 300 123 4567"
                      value={phone}
                      onChange={(e) => {
                        setPhone(e.target.value);
                        if (fieldErrors.phone) setFieldErrors((p) => ({ ...p, phone: '' }));
                      }}
                      aria-invalid={Boolean(fieldErrors.phone)}
                      aria-describedby={fieldErrors.phone ? 'err-phone' : 'hint-phone'}
                    />
                    {fieldErrors.phone ? (
                      <small id="err-phone" className="field__error">{fieldErrors.phone}</small>
                    ) : (
                      <small id="hint-phone" className="field__hint">Celular colombiano de 10 dígitos. Te escribiremos aquí.</small>
                    )}
                  </div>

                  <div className={`field field--full ${fieldErrors.email ? 'has-error' : ''}`}>
                    <label htmlFor="booking-email">Correo electrónico <span>(opcional)</span></label>
                    <input
                      id="booking-email"
                      name="email"
                      type="email"
                      autoComplete="email"
                      placeholder="tucorreo@ejemplo.com"
                      value={email}
                      onChange={(e) => {
                        setEmail(e.target.value);
                        if (fieldErrors.email) setFieldErrors((p) => ({ ...p, email: '' }));
                      }}
                      aria-invalid={Boolean(fieldErrors.email)}
                      aria-describedby={fieldErrors.email ? 'err-email' : undefined}
                      maxLength={120}
                    />
                    {fieldErrors.email && <small id="err-email" className="field__error">{fieldErrors.email}</small>}
                  </div>

                  <div className={`field field--full ${fieldErrors.notes ? 'has-error' : ''}`}>
                    <label htmlFor="booking-notes">
                      Cuéntanos sobre tu diseño <span>(opcional)</span>
                    </label>
                    <textarea
                      id="booking-notes"
                      name="notes"
                      rows={3}
                      placeholder="Colores, largo, forma, ocasión o cualquier detalle que debamos saber…"
                      value={notes}
                      onChange={(e) => {
                        setNotes(e.target.value);
                        if (fieldErrors.notes) setFieldErrors((p) => ({ ...p, notes: '' }));
                      }}
                      maxLength={500}
                      aria-invalid={Boolean(fieldErrors.notes)}
                    />
                    <div className="field__row">
                      {fieldErrors.notes ? <small className="field__error">{fieldErrors.notes}</small> : <span />}
                      <small className="field__hint">{notes.length}/500</small>
                    </div>
                  </div>

                  <div className="field field--full">
                    <span className="field__label">Fotos de referencia <span>(opcional · hasta 3)</span></span>
                    <label
                      className={`dropzone ${references.length >= MAX_REFERENCE_FILES ? 'is-full' : ''}`}
                      onDragOver={(e) => e.preventDefault()}
                      onDrop={onDrop}
                      htmlFor="booking-files"
                    >
                      <input
                        ref={fileInputRef}
                        id="booking-files"
                        type="file"
                        accept="image/jpeg,image/png,image/webp"
                        multiple
                        className="sr-only"
                        onChange={onFileChange}
                        disabled={references.length >= MAX_REFERENCE_FILES}
                      />
                      <span className="dropzone__icon"><Upload size={20} /></span>
                      <span className="dropzone__text">
                        <strong>{references.length >= MAX_REFERENCE_FILES ? 'Ya adjuntaste 3 imágenes' : 'Toca para subir o arrastra tus fotos aquí'}</strong>
                        <small>JPG, PNG o WebP · máximo 5 MB por imagen</small>
                      </span>
                    </label>
                    {fileError && (
                      <div className="alert alert--error" style={{ marginTop: 10 }}>
                        <Info size={17} />
                        <span>{fileError}</span>
                      </div>
                    )}
                    {references.length > 0 && (
                      <div className="ref-previews">
                        {references.map((ref) => (
                          <div key={ref.url} className="ref-preview">
                            <img src={ref.url} alt={`Referencia: ${ref.file.name}`} />
                            <button
                              type="button"
                              onClick={() => removeReference(ref.url)}
                              aria-label={`Quitar ${ref.file.name}`}
                            >
                              <X size={14} />
                            </button>
                            <span>{ref.file.name}</span>
                          </div>
                        ))}
                      </div>
                    )}
                  </div>
                </div>

                <label className={`consent ${fieldErrors.consent ? 'has-error' : ''}`}>
                  <input
                    type="checkbox"
                    checked={consent}
                    onChange={(e) => {
                      setConsent(e.target.checked);
                      if (fieldErrors.consent) setFieldErrors((p) => ({ ...p, consent: '' }));
                    }}
                  />
                  <span className="consent__box" aria-hidden="true"><Check size={13} strokeWidth={3} /></span>
                  <span className="consent__text">
                    Autorizo a Lady&apos;s Spa a tratar mis datos personales para gestionar mi cita, conforme a la Ley
                    1581 de 2012. *
                  </span>
                </label>
                {fieldErrors.consent && <small className="field__error">{fieldErrors.consent}</small>}

                {submitError && (
                  <div className="alert alert--error" role="alert" style={{ marginTop: 16 }}>
                    <Info size={18} />
                    <span>{submitError}</span>
                  </div>
                )}

                <div className="booking-card__foot booking-card__foot--split">
                  <button type="button" className="btn btn--outline" onClick={() => goToStep(2)} disabled={submitting}>
                    <ArrowLeft size={16} />
                    Cambiar horario
                  </button>
                  <button type="submit" className="btn btn--primary btn--lg" disabled={submitting}>
                    {submitting ? (
                      <>
                        <span className="spinner" /> Guardando tu cita…
                      </>
                    ) : (
                      <>
                        <CalendarIcon size={17} />
                        Confirmar mi cita
                        <ArrowRight size={17} className="icon-arrow" />
                      </>
                    )}
                  </button>
                </div>
              </form>
            )}
          </div>

          {/* ------------------------------------------------------ SUMMARY */}
          <aside className="booking__summary" aria-label="Resumen de tu cita">
            <div className="summary-card">
              <div className="summary-card__head">
                <span className="eyebrow eyebrow--no-line">Tu cita</span>
                <span className="pill pill--live">En vivo</span>
              </div>

              <div className="summary-service">
                <span className="summary-service__icon">
                  {selectedService ? (
                    (() => {
                      const Icon = SERVICE_ICONS[selectedService.icon] ?? Sparkles;
                      return <Icon size={22} strokeWidth={1.6} />;
                    })()
                  ) : (
                    <Sparkles size={22} strokeWidth={1.6} />
                  )}
                </span>
                <div>
                  <small>Servicio</small>
                  <strong>{selectedService ? selectedService.name : 'Elige tu servicio'}</strong>
                  {selectedService && (
                    <span>
                      {durationLabel(selectedService.durationMin)} · {formatCop(selectedService.priceCop)}
                    </span>
                  )}
                </div>
              </div>

              <dl className="summary-lines">
                <div>
                  <dt><CalendarIcon size={15} /> Fecha</dt>
                  <dd className={selectedDate ? '' : 'is-empty'}>
                    {selectedDate ? capitalize(dateLongEs(selectedDate)) : 'Por elegir'}
                  </dd>
                </div>
                <div>
                  <dt><Clock size={15} /> Hora</dt>
                  <dd className={selectedTime ? '' : 'is-empty'}>
                    {selectedTime && selectedSlot
                      ? timeRange12(selectedSlot.time, selectedSlot.endTime)
                      : 'Por elegir'}
                  </dd>
                </div>
              </dl>

              {lookDesign && (
                <div className="summary-look">
                  <img src={lookDesign.image} alt="" />
                  <div>
                    <small>Look del Style Finder</small>
                    <strong>{lookDesign.name}</strong>
                    <span>{lookDesign.subtitle}</span>
                  </div>
                </div>
              )}

              <div className="summary-total">
                <span>Total de referencia</span>
                <strong>{selectedService ? formatCop(selectedService.priceCop) : '—'}</strong>
              </div>

              <p className="summary-note">
                <ShieldCheck size={15} />
                Sin pagos en línea. Tu cupo se bloquea al confirmar y el spa te contacta por WhatsApp.
              </p>

              <ul className="summary-perks">
                <li><Check size={14} /> Confirmación inmediata del cupo</li>
                <li><Check size={14} /> Cancela hasta 2 horas antes</li>
                <li><Check size={14} /> Tus fotos llegan al equipo del spa</li>
              </ul>

              {backend.mode === 'demo' && (
                <p className="agenda-demo-note agenda-demo-note--box">
                  <Info size={14} /> Modo demo activo: los datos viven en este navegador.
                </p>
              )}
            </div>
          </aside>
        </div>
      </section>
    </div>
  );
}

function SlotButton({
  slot,
  selected,
  onSelect,
}: {
  slot: Slot;
  selected: boolean;
  onSelect: () => void;
}) {
  const disabled = !slot.available;
  const reasonLabel: Record<Slot['reason'], string> = {
    available: 'Disponible',
    booked: 'Ocupado',
    blocked: 'Bloqueado',
    past: 'No disponible',
    horizon: 'No disponible',
  };
  return (
    <button
      type="button"
      className={`slot slot--${slot.reason} ${selected ? 'is-selected' : ''}`}
      disabled={disabled}
      onClick={onSelect}
      aria-pressed={selected}
      title={disabled ? reasonLabel[slot.reason] : `Reservar a las ${time12(slot.time)}`}
    >
      <span>{time12(slot.time)}</span>
      <small>{disabled ? reasonLabel[slot.reason] : selected ? 'Seleccionado' : 'Disponible'}</small>
    </button>
  );
}
