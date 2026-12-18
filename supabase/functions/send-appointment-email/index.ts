// ============================================================================
// Lady's Spa — send-appointment-email (Supabase Edge Function, Deno)
// ============================================================================
// Triggered by the database dispatch trigger on public.email_events.
// Input: { "event_id": "<uuid>" } (from pg_net) or a Database Webhook payload
//        { "record": { "id": "<uuid>" } } / direct invoke { "event_id": ... }.
//
// Behaviour:
//   1. Reads the queued event with the service role (admin-only table).
//   2. Renders one of five Spanish lifecycle emails from the event snapshot.
//   3. Sends it with Resend or Brevo (configured through function secrets).
//   4. Marks the row sent/failed/skipped and is idempotent (already sent rows
//      are never re-sent; failed rows can be retried by invoking again).
//
// Required secrets:
//   RESEND_API_KEY  or  BREVO_API_KEY   (or generic EMAIL_API_KEY)
//   EMAIL_FROM="Lady's Spa <reservas@tu-dominio-verificado>"
// Optional:
//   EMAIL_PROVIDER=resend|brevo  (auto-detected from the key name)
//   EMAIL_REPLY_TO=tu-correo@dominio.com
//   APP_URL=https://ladys-spa.vercel.app
//   WHATSAPP_NUMBER=573001234567
//   EMAIL_WEBHOOK_SECRET=<optional shared secret checked in x-webhook-secret>
//   EMAIL_API_URL=<override provider endpoint for tests/proxy>
// Auto-provided by Supabase Edge Functions:
//   SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY
// ============================================================================

declare const Deno: {
  env: { get(key: string): string | undefined };
  serve: (handler: (req: Request) => Response | Promise<Response>) => void;
};

export type EventType = 'created' | 'confirmed' | 'cancelled_by_admin' | 'cancelled_by_customer' | 'no_show';
export type ProviderName = 'resend' | 'brevo';

export interface AppointmentPayload {
  event_type?: EventType;
  appointment_id?: string;
  customer_name?: string;
  customer_email?: string;
  customer_phone?: string;
  service_name?: string;
  service_duration_min?: number;
  service_price_cop?: number;
  appointment_date?: string;
  start_time?: string;
  end_time?: string;
  notes?: string;
  recommendation_key?: string | null;
  source?: string;
  status?: string;
  cancelled_by?: string | null;
}

export interface EmailEvent {
  id: string;
  appointment_id: string;
  event_type: EventType;
  recipient_email: string;
  status: 'pending' | 'sent' | 'failed' | 'skipped';
  attempts: number;
  provider_message_id?: string | null;
  last_error?: string | null;
  payload: AppointmentPayload;
  created_at?: string;
  sent_at?: string | null;
}

export interface EmailConfig {
  appUrl: string;
  whatsappNumber: string;
  from: string;
  replyTo: string;
  contactEmail: string;
  logoUrl: string;
  provider: ProviderName;
  apiKey: string;
  apiUrl: string;
}

export interface RenderedEmail {
  eventType: EventType;
  subject: string;
  preheader: string;
  html: string;
  text: string;
}

interface EmailCopy {
  badge: string;
  badgeBg: string;
  badgeColor: string;
  subject: string;
  preheader: string;
  title: string;
  intro: string;
  highlight: string;
  ctaLabel: string;
  ctaUrl: string;
  secondaryLabel?: string;
  secondaryUrl?: string;
  footerReason: string;
}

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const EMAIL_RE = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;
const JSON_HEADERS = { 'Content-Type': 'application/json; charset=utf-8' };

function jsonResponse(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), { status, headers: JSON_HEADERS });
}

function env(name: string, fallback = ''): string {
  try {
    return (Deno.env.get(name) ?? fallback).trim();
  } catch {
    return fallback;
  }
}

export function normalizeEmail(value: unknown): string {
  const email = String(value ?? '').trim().toLowerCase();
  if (email.length > 254 || !EMAIL_RE.test(email)) return '';
  return email;
}

export function parseSender(from: string): { name: string; email: string } {
  const raw = from.trim();
  const match = raw.match(/^\s*(.*?)\s*<([^>]+)>\s*$/);
  if (match) {
    return {
      name: match[1].replace(/^["']|["']$/g, '').trim() || "Lady's Spa",
      email: match[2].trim(),
    };
  }
  return { name: "Lady's Spa", email: raw };
}

export function getEmailConfig(): EmailConfig {
  const appUrl = (env('APP_URL', 'https://ladys-spa.vercel.app') || 'https://ladys-spa.vercel.app').replace(/\/+$/, '');
  const from = env('EMAIL_FROM', "Lady's Spa <onboarding@resend.dev>");
  const sender = parseSender(from);
  const requested = env('EMAIL_PROVIDER').toLowerCase();
  const hasBrevo = Boolean(env('BREVO_API_KEY'));
  const hasResend = Boolean(env('RESEND_API_KEY'));
  const provider: ProviderName =
    requested === 'brevo' || requested === 'resend' ? requested : hasBrevo && !hasResend ? 'brevo' : 'resend';
  const apiKey = provider === 'brevo' ? env('BREVO_API_KEY') || env('EMAIL_API_KEY') : env('RESEND_API_KEY') || env('EMAIL_API_KEY');
  const apiUrl =
    env('EMAIL_API_URL') ||
    (provider === 'brevo' ? 'https://api.brevo.com/v3/smtp/email' : 'https://api.resend.com/emails');
  const replyTo = env('EMAIL_REPLY_TO') || sender.email;
  return {
    appUrl,
    whatsappNumber: env('WHATSAPP_NUMBER', '573001234567').replace(/\D/g, ''),
    from,
    replyTo,
    contactEmail: replyTo,
    logoUrl: `${appUrl}/images/logo-circle.png`,
    provider,
    apiKey,
    apiUrl,
  };
}

// ---------------------------------------------------------------------------
// Formatting helpers (es-CO, America/Bogota date values are stored naive)
// ---------------------------------------------------------------------------
export function escapeHtml(value: unknown): string {
  return String(value ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function capitalize(value: string): string {
  return value.charAt(0).toUpperCase() + value.slice(1);
}

function firstName(name: string): string {
  const clean = String(name ?? '').trim().replace(/\s+/g, ' ');
  return clean ? capitalize(clean.split(' ')[0]) : 'hola';
}

function hhmm(raw: unknown): string {
  const value = String(raw ?? '');
  return value.length >= 5 ? value.slice(0, 5) : value;
}

export function formatTime12(raw: unknown): string {
  const time = hhmm(raw);
  const match = time.match(/^(\d{1,2}):(\d{2})$/);
  if (!match) return time;
  const h24 = Number(match[1]) % 24;
  const suffix = h24 >= 12 ? 'p. m.' : 'a. m.';
  const h12 = h24 % 12 === 0 ? 12 : h24 % 12;
  return `${h12}:${match[2]} ${suffix}`;
}

export function formatTimeRange(startRaw: unknown, endRaw: unknown): string {
  return `${formatTime12(startRaw)} – ${formatTime12(endRaw)}`;
}

export function formatDateLong(iso: unknown): string {
  const raw = String(iso ?? '').slice(0, 10);
  const match = raw.match(/^(\d{4})-(\d{2})-(\d{2})$/);
  if (!match) return raw;
  const year = Number(match[1]);
  const month = Number(match[2]) - 1;
  const day = Number(match[3]);
  const weekdays = ['domingo', 'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado'];
  const months = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
  const date = new Date(Date.UTC(year, month, day));
  return `${weekdays[date.getUTCDay()]} ${day} de ${months[month]} de ${year}`;
}

export function formatCop(value: unknown): string {
  const number = Number(value ?? 0);
  if (!Number.isFinite(number)) return '$ 0';
  try {
    return new Intl.NumberFormat('es-CO', { style: 'currency', currency: 'COP', maximumFractionDigits: 0 })
      .format(number)
      .replace(/\u00a0/g, ' ');
  } catch {
    return `$ ${Math.round(number).toLocaleString('es-CO')}`;
  }
}

export function formatDuration(minutesRaw: unknown): string {
  const minutes = Math.max(0, Math.round(Number(minutesRaw ?? 0)));
  if (minutes < 60) return `${minutes} min`;
  const h = Math.floor(minutes / 60);
  const m = minutes % 60;
  return m === 0 ? `${h} h` : `${h} h ${m} min`;
}

export function shortCode(id: unknown): string {
  return String(id ?? '').replace(/-/g, '').slice(0, 6).toUpperCase();
}

function manageUrl(payload: AppointmentPayload, config: EmailConfig): string {
  const phone = String(payload.customer_phone ?? '').replace(/\D/g, '');
  return `${config.appUrl}/mis-citas${phone ? `?phone=${encodeURIComponent(phone)}` : ''}`;
}

function whatsappUrl(message: string, config: EmailConfig): string {
  return `https://wa.me/${config.whatsappNumber}?text=${encodeURIComponent(message)}`;
}

// ---------------------------------------------------------------------------
// Email content
// ---------------------------------------------------------------------------
function copyFor(event: EmailEvent, config: EmailConfig): EmailCopy {
  const payload = event.payload ?? {};
  const name = firstName(payload.customer_name ?? '');
  const service = payload.service_name || 'tu servicio';
  const date = formatDateLong(payload.appointment_date);
  const time = formatTimeRange(payload.start_time, payload.end_time);
  const start = formatTime12(payload.start_time);
  const manage = manageUrl(payload, config);
  const rebook = `${config.appUrl}/agenda`;
  const wa = whatsappUrl(
    `Hola Lady’s Spa, soy ${payload.customer_name || 'una clienta'}. Quiero consultar sobre mi cita de ${service} del ${date} a las ${start}.`,
    config,
  );
  const footerReason =
    'Recibes este correo porque registraste tu dirección de correo al agendar una cita en Lady’s Spa.';

  switch (event.event_type) {
    case 'created':
      return {
        badge: 'Solicitud recibida',
        badgeBg: '#FFF3D9',
        badgeColor: '#8A5A12',
        subject: "Recibimos tu solicitud de cita · Lady's Spa",
        preheader: "Tu cita fue creada y está a la espera de confirmación por Lady's Spa.",
        title: '¡Tu cita fue creada con éxito!',
        intro: `Hola ${name}, recibimos tu solicitud para ${service}. Tu cita fue creada y está a la espera de que Lady's Spa la confirme.`,
        highlight: "Te enviaremos otro correo en cuanto Lady's Spa confirme tu cita. También puedes consultar el estado cuando quieras.",
        ctaLabel: 'Ver mi cita',
        ctaUrl: manage,
        footerReason,
      };
    case 'confirmed':
      return {
        badge: 'Cita confirmada',
        badgeBg: '#DFF5EC',
        badgeColor: '#17694A',
        subject: "¡Tu cita está confirmada! · Lady's Spa",
        preheader: "Lady's Spa confirmó tu cita. Te esperamos.",
        title: '¡Tu cita está confirmada!',
        intro: `Hola ${name}, Lady's Spa confirmó tu cita para ${service} el ${date} a las ${start}. ¡Te esperamos!`,
        highlight: 'Llega 5 minutos antes de tu cita. Si necesitas cancelar o cambiar algo, puedes hacerlo desde “Mis citas” o escribirnos por WhatsApp.',
        ctaLabel: 'Ver mi cita',
        ctaUrl: manage,
        secondaryLabel: "Hablar con Lady's Spa por WhatsApp",
        secondaryUrl: wa,
        footerReason,
      };
    case 'cancelled_by_admin':
      return {
        badge: 'Cita cancelada',
        badgeBg: '#FBE4E6',
        badgeColor: '#9B2433',
        subject: "Tu cita fue cancelada por Lady's Spa",
        preheader: "Lady's Spa canceló tu cita. Puedes reagendar cuando quieras.",
        title: "Tu cita fue cancelada por Lady's Spa",
        intro: `Hola ${name}, te informamos que Lady's Spa canceló tu cita para ${service} el ${date} a las ${start}. Lamentamos mucho el inconveniente.`,
        highlight: 'El horario quedó libre. Puedes reagendar cuando quieras o escribirnos por WhatsApp para ayudarte a encontrar otro momento.',
        ctaLabel: 'Agendar de nuevo',
        ctaUrl: rebook,
        secondaryLabel: 'Escribir por WhatsApp',
        secondaryUrl: wa,
        footerReason,
      };
    case 'cancelled_by_customer':
      return {
        badge: 'Cancelación confirmada',
        badgeBg: '#FBE4E6',
        badgeColor: '#9B2433',
        subject: "Cancelaste tu cita · Lady's Spa",
        preheader: 'Confirmamos la cancelación de tu cita. El horario quedó libre.',
        title: 'Cancelaste tu cita',
        intro: `Hola ${name}, confirmamos que cancelaste tu cita para ${service} el ${date} a las ${start}. El horario quedó libre nuevamente.`,
        highlight: 'Cuando quieras reservar otro momento, aquí estamos. Puedes agendar de nuevo en línea en menos de un minuto.',
        ctaLabel: 'Agendar de nuevo',
        ctaUrl: rebook,
        secondaryLabel: "Hablar con Lady's Spa por WhatsApp",
        secondaryUrl: wa,
        footerReason,
      };
    case 'no_show':
      return {
        badge: 'Inasistencia registrada',
        badgeBg: '#F3E7D2',
        badgeColor: '#7A4B12',
        subject: "Registramos tu inasistencia a la cita · Lady's Spa",
        preheader: 'No pudiste asistir a tu cita. Escríbenos si quieres reagendar.',
        title: 'Registramos que no pudiste asistir',
        intro: `Hola ${name}, Lady's Spa marcó tu cita para ${service} el ${date} a las ${start} como no asistida.`,
        highlight: 'Si fue un error o quieres reagendar, escríbenos por WhatsApp y con gusto te ayudamos a encontrar un nuevo horario.',
        ctaLabel: 'Agendar de nuevo',
        ctaUrl: rebook,
        secondaryLabel: 'Escribir por WhatsApp',
        secondaryUrl: wa,
        footerReason,
      };
    default:
      throw new Error(`Tipo de evento no soportado: ${String(event.event_type)}`);
  }
}

function detailRows(payload: AppointmentPayload): { label: string; value: string }[] {
  return [
    { label: 'Servicio', value: payload.service_name || 'Servicio Lady’s Spa' },
    { label: 'Fecha', value: capitalize(formatDateLong(payload.appointment_date)) },
    { label: 'Hora', value: formatTimeRange(payload.start_time, payload.end_time) },
    { label: 'Duración', value: formatDuration(payload.service_duration_min) },
    { label: 'Valor de referencia', value: formatCop(payload.service_price_cop) },
    { label: 'Código de cita', value: `#${shortCode(payload.appointment_id)}` },
  ];
}

export function buildEmail(event: EmailEvent, config: EmailConfig): RenderedEmail {
  const payload = event.payload ?? {};
  const copy = copyFor(event, config);
  const recipient = normalizeEmail(event.recipient_email || payload.customer_email);
  const rows = detailRows(payload);
  const notes = String(payload.notes ?? '').trim();

  const textLines = [
    "LADY'S SPA",
    copy.badge.toUpperCase(),
    '',
    copy.title,
    '',
    copy.intro,
    '',
    ...rows.map((row) => `${row.label}: ${row.value}`),
    ...(notes ? ['', 'Tus indicaciones:', notes] : []),
    '',
    copy.highlight,
    '',
    `${copy.ctaLabel}: ${copy.ctaUrl}`,
    ...(copy.secondaryLabel && copy.secondaryUrl ? [`${copy.secondaryLabel}: ${copy.secondaryUrl}`] : []),
    '',
    copy.footerReason,
    "Lady's Spa · Manicura, pedicura y diseño de cejas",
    config.appUrl,
  ];

  const rowsHtml = rows
    .map((row, index) => {
      const border = index === 0 ? '' : 'border-top:1px solid #F5D5DE;';
      return `<tr>
        <td style="padding:10px 14px;${border}font-family:Arial,Helvetica,sans-serif;font-size:12.5px;line-height:1.4;color:#7D6872;">${escapeHtml(row.label)}</td>
        <td align="right" style="padding:10px 14px;${border}font-family:Arial,Helvetica,sans-serif;font-size:12.5px;line-height:1.4;font-weight:700;color:#2A1720;">${escapeHtml(row.value)}</td>
      </tr>`;
    })
    .join('');

  const notesHtml = notes
    ? `<tr><td style="padding:16px 32px 0 32px;">
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#FFFDFD;border:1px solid #F5D5DE;border-radius:14px;">
          <tr><td style="padding:12px 14px;">
            <div style="font-family:Arial,Helvetica,sans-serif;font-size:10px;font-weight:700;letter-spacing:1.2px;text-transform:uppercase;color:#907B84;padding-bottom:4px;">Tus indicaciones</div>
            <div style="font-family:Arial,Helvetica,sans-serif;font-size:13px;line-height:1.6;color:#5D4852;white-space:pre-wrap;">${escapeHtml(notes)}</div>
          </td></tr>
        </table>
      </td></tr>`
    : '';

  const secondaryHtml =
    copy.secondaryLabel && copy.secondaryUrl
      ? `<tr><td style="padding:8px 32px 0 32px;">
          <a href="${escapeHtml(copy.secondaryUrl)}" style="font-family:Arial,Helvetica,sans-serif;font-size:12.5px;font-weight:700;color:#C92A63;text-decoration:underline;">${escapeHtml(copy.secondaryLabel)}</a>
        </td></tr>`
      : '';

  const html = `<!doctype html>
<html lang="es">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="color-scheme" content="light only">
  <title>${escapeHtml(copy.subject)}</title>
</head>
<body style="margin:0;padding:0;background-color:#FBEEF1;color:#2A1720;-webkit-text-size-adjust:100%;">
  <div style="display:none;max-height:0;overflow:hidden;opacity:0;color:#FBEEF1;font-size:1px;line-height:1px;">${escapeHtml(copy.preheader)}</div>
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#FBEEF1;">
    <tr>
      <td align="center" style="padding:28px 14px;">
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="max-width:600px;background-color:#FFFFFF;border:1px solid #F5D5DE;border-radius:24px;overflow:hidden;">
          <tr><td style="height:6px;background-color:#C92A63;font-size:0;line-height:0;">&nbsp;</td></tr>
          <tr>
            <td style="padding:26px 32px 4px 32px;">
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">
                <tr>
                  <td width="60" valign="middle">
                    <img src="${escapeHtml(config.logoUrl)}" width="56" height="56" alt="Lady's Spa" style="display:block;border:0;border-radius:50%;outline:none;text-decoration:none;">
                  </td>
                  <td valign="middle" style="padding-left:12px;">
                    <div style="font-family:Georgia,'Times New Roman',serif;font-size:25px;font-weight:600;line-height:1;color:#2A1720;">Lady&apos;s Spa</div>
                    <div style="padding-top:5px;font-family:Arial,Helvetica,sans-serif;font-size:9px;font-weight:700;letter-spacing:2px;text-transform:uppercase;color:#C92A63;">Nail atelier &amp; beauty spa</div>
                  </td>
                </tr>
              </table>
            </td>
          </tr>
          <tr>
            <td style="padding:20px 32px 4px 32px;">
              <span style="display:inline-block;padding:6px 12px;border-radius:999px;background-color:${copy.badgeBg};color:${copy.badgeColor};font-family:Arial,Helvetica,sans-serif;font-size:10.5px;font-weight:700;letter-spacing:1px;text-transform:uppercase;line-height:1.2;">${escapeHtml(copy.badge)}</span>
              <h1 style="margin:16px 0 12px 0;font-family:Georgia,'Times New Roman',serif;font-size:34px;font-weight:400;line-height:1.08;letter-spacing:-0.4px;color:#2A1720;">${escapeHtml(copy.title)}</h1>
              <p style="margin:0 0 18px 0;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.65;color:#5D4852;">${escapeHtml(copy.intro)}</p>
            </td>
          </tr>
          <tr>
            <td style="padding:0 32px;">
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#FDF5F7;border:1px solid #F5D5DE;border-radius:16px;border-collapse:separate;">
                ${rowsHtml}
              </table>
            </td>
          </tr>
          ${notesHtml}
          <tr>
            <td style="padding:16px 32px 0 32px;">
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#FBEFF2;border-left:3px solid #C92A63;border-radius:0 12px 12px 0;">
                <tr><td style="padding:12px 14px;font-family:Arial,Helvetica,sans-serif;font-size:13px;line-height:1.6;color:#5D4852;">${escapeHtml(copy.highlight)}</td></tr>
              </table>
            </td>
          </tr>
          <tr>
            <td style="padding:20px 32px 0 32px;">
              <a href="${escapeHtml(copy.ctaUrl)}" style="display:inline-block;padding:14px 26px;border-radius:999px;background-color:#C92A63;color:#FFFFFF;font-family:Arial,Helvetica,sans-serif;font-size:13px;font-weight:700;letter-spacing:0.2px;text-decoration:none;">${escapeHtml(copy.ctaLabel)}</a>
            </td>
          </tr>
          ${secondaryHtml}
          <tr>
            <td style="padding:22px 32px 28px 32px;">
              <hr style="border:none;border-top:1px solid #F5D5DE;margin:0 0 14px 0;">
              <p style="margin:0 0 8px 0;font-family:Arial,Helvetica,sans-serif;font-size:11.5px;line-height:1.6;color:#8A737C;">${escapeHtml(copy.footerReason)}</p>
              <p style="margin:0;font-family:Arial,Helvetica,sans-serif;font-size:11.5px;line-height:1.7;color:#8A737C;">
                Lady&apos;s Spa · Manicura, pedicura y diseño de cejas<br>
                <a href="${escapeHtml(config.appUrl)}" style="color:#C92A63;text-decoration:underline;">${escapeHtml(config.appUrl.replace(/^https?:\/\//, ''))}</a>
                · <a href="mailto:${escapeHtml(config.contactEmail)}" style="color:#C92A63;text-decoration:underline;">${escapeHtml(config.contactEmail)}</a>
              </p>
            </td>
          </tr>
        </table>
        <p style="margin:14px auto 0 auto;max-width:560px;font-family:Arial,Helvetica,sans-serif;font-size:10.5px;line-height:1.6;color:#8A737C;text-align:center;">
          Este correo fue enviado a ${escapeHtml(recipient)} porque lo registraste al agendar tu cita en Lady&apos;s Spa.
        </p>
      </td>
    </tr>
  </table>
</body>
</html>`;

  return {
    eventType: event.event_type,
    subject: copy.subject,
    preheader: copy.preheader,
    html,
    text: textLines.join('\n'),
  };
}

// ---------------------------------------------------------------------------
// Providers (Resend / Brevo)
// ---------------------------------------------------------------------------
export async function sendEmailViaProvider(
  config: EmailConfig,
  recipient: string,
  email: RenderedEmail,
  fetchImpl: typeof fetch = fetch,
): Promise<{ id: string }> {
  if (!config.apiKey) {
    throw new Error('Proveedor de correo sin configurar: falta RESEND_API_KEY o BREVO_API_KEY.');
  }
  if (!config.from || !parseSender(config.from).email) {
    throw new Error('Falta configurar EMAIL_FROM con un remitente válido.');
  }

  if (config.provider === 'brevo') {
    const sender = parseSender(config.from);
    const payload = {
      sender,
      to: [{ email: recipient }],
      subject: email.subject,
      htmlContent: email.html,
      textContent: email.text,
      ...(config.replyTo ? { replyTo: { email: config.replyTo } } : {}),
    };
    const res = await fetchImpl(config.apiUrl, {
      method: 'POST',
      headers: { 'api-key': config.apiKey, 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify(payload),
    });
    const raw = await res.text();
    if (!res.ok) throw new Error(`Brevo ${res.status}: ${raw.slice(0, 300)}`);
    let data: { messageId?: string } = {};
    try {
      data = JSON.parse(raw);
    } catch {
      // Some Brevo responses are 201 with an empty or non-JSON body.
    }
    return { id: data.messageId ?? '' };
  }

  const payload = {
    from: config.from,
    to: [recipient],
    subject: email.subject,
    html: email.html,
    text: email.text,
    ...(config.replyTo ? { reply_to: config.replyTo } : {}),
  };
  const res = await fetchImpl(config.apiUrl, {
    method: 'POST',
    headers: { Authorization: `Bearer ${config.apiKey}`, 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
  });
  const raw = await res.text();
  if (!res.ok) throw new Error(`Resend ${res.status}: ${raw.slice(0, 300)}`);
  let data: { id?: string } = {};
  try {
    data = JSON.parse(raw);
  } catch {
    // Resend normally returns JSON { id }.
  }
  return { id: data.id ?? '' };
}

// ---------------------------------------------------------------------------
// Database access (service role)
// ---------------------------------------------------------------------------
function supabaseConfig(): { url: string; serviceKey: string } {
  const url = env('SUPABASE_URL').replace(/\/+$/, '');
  const serviceKey = env('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !serviceKey) throw new Error('Faltan SUPABASE_URL o SUPABASE_SERVICE_ROLE_KEY en la función.');
  return { url, serviceKey };
}

async function fetchEvent(url: string, serviceKey: string, eventId: string): Promise<EmailEvent | null> {
  const res = await fetch(`${url}/rest/v1/email_events?id=eq.${encodeURIComponent(eventId)}&select=*`, {
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}`, Accept: 'application/json' },
  });
  if (!res.ok) throw new Error(`No se pudo leer email_events (${res.status}).`);
  const rows = (await res.json()) as EmailEvent[];
  return Array.isArray(rows) && rows.length > 0 ? rows[0] : null;
}

async function updateEvent(url: string, serviceKey: string, eventId: string, patch: Record<string, unknown>): Promise<void> {
  const res = await fetch(`${url}/rest/v1/email_events?id=eq.${encodeURIComponent(eventId)}`, {
    method: 'PATCH',
    headers: {
      apikey: serviceKey,
      Authorization: `Bearer ${serviceKey}`,
      'Content-Type': 'application/json',
      Prefer: 'return=minimal',
    },
    body: JSON.stringify(patch),
  });
  if (!res.ok) throw new Error(`No se pudo actualizar email_events (${res.status}).`);
}

// ---------------------------------------------------------------------------
// HTTP handler
// ---------------------------------------------------------------------------
export async function handleRequest(req: Request): Promise<Response> {
  if (req.method === 'GET') {
    const config = getEmailConfig();
    return jsonResponse({ ok: true, service: 'send-appointment-email', provider: config.provider, configured: Boolean(config.apiKey) });
  }
  if (req.method !== 'POST') {
    return jsonResponse({ error: 'method_not_allowed' }, 405);
  }

  const webhookSecret = env('EMAIL_WEBHOOK_SECRET');
  if (webhookSecret && req.headers.get('x-webhook-secret') !== webhookSecret) {
    return jsonResponse({ error: 'unauthorized' }, 401);
  }

  let body: { event_id?: unknown; record?: { id?: unknown } };
  try {
    body = await req.json();
  } catch {
    return jsonResponse({ error: 'invalid_json' }, 400);
  }

  const rawEventId = body?.event_id ?? body?.record?.id;
  const eventId = typeof rawEventId === 'string' ? rawEventId.trim() : '';
  if (!UUID_RE.test(eventId)) {
    return jsonResponse({ error: 'invalid_event_id' }, 400);
  }

  try {
    const { url, serviceKey } = supabaseConfig();
    const event = await fetchEvent(url, serviceKey, eventId);
    if (!event) return jsonResponse({ error: 'event_not_found' }, 404);
    if (event.status === 'sent') {
      return jsonResponse({ ok: true, status: 'already_sent', event_id: event.id });
    }

    const recipient = normalizeEmail(event.recipient_email || event.payload?.customer_email);
    if (!recipient) {
      await updateEvent(url, serviceKey, event.id, { status: 'skipped', last_error: 'Correo destinatario inválido.' });
      return jsonResponse({ ok: true, status: 'skipped', event_id: event.id });
    }

    const attempts = Number(event.attempts ?? 0) + 1;
    const config = getEmailConfig();
    try {
      const rendered = buildEmail({ ...event, recipient_email: recipient }, config);
      const sent = await sendEmailViaProvider(config, recipient, rendered);
      await updateEvent(url, serviceKey, event.id, {
        status: 'sent',
        attempts,
        provider_message_id: sent.id || null,
        last_error: null,
        sent_at: new Date().toISOString(),
      });
      return jsonResponse({ ok: true, status: 'sent', event_id: event.id, provider_message_id: sent.id || null });
    } catch (sendError) {
      const message = sendError instanceof Error ? sendError.message : String(sendError);
      try {
        await updateEvent(url, serviceKey, event.id, {
          status: 'failed',
          attempts,
          last_error: message.slice(0, 500),
        });
      } catch (updateError) {
        console.error('email event update failed', {
          event_id: event.id,
          error: updateError instanceof Error ? updateError.message : String(updateError),
        });
      }
      console.error('email send failed', { event_id: event.id, attempts, error: message.slice(0, 200) });
      return jsonResponse({ ok: false, status: 'failed', event_id: event.id }, 502);
    }
  } catch (error) {
    console.error('send-appointment-email internal error', {
      event_id: eventId,
      error: error instanceof Error ? error.message : String(error),
    });
    return jsonResponse({ error: 'internal_error' }, 500);
  }
}

if (typeof Deno !== 'undefined' && typeof Deno.serve === 'function') {
  Deno.serve(handleRequest);
}
