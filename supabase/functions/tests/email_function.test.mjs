// Offline tests for supabase/functions/send-appointment-email/index.ts
// Bundles the Deno function with esbuild (already present in apps/web) and
// exercises template rendering, provider payloads and the HTTP handler with
// stubbed Supabase/Resend fetch calls.
//
// Run from repo root:  node supabase/functions/tests/email_function.test.mjs
import assert from 'node:assert/strict';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { build } from '../../../apps/web/node_modules/esbuild/lib/main.js';

const __dirname = dirname(fileURLToPath(import.meta.url));
const tmp = await mkdtemp(join(tmpdir(), 'ladysspa-fn-'));
const outfile = join(tmp, 'index.mjs');
await build({
  entryPoints: [resolve(__dirname, '../send-appointment-email/index.ts')],
  bundle: true,
  format: 'esm',
  platform: 'node',
  outfile,
  logLevel: 'silent',
});
const fn = await import(pathToFileURL(outfile).href);
await rm(tmp, { recursive: true, force: true });

let passed = 0;
const decodeHtml = (html) => html
  .replace(/&#39;/g, "'")
  .replace(/&quot;/g, '"')
  .replace(/&gt;/g, '>')
  .replace(/&lt;/g, '<')
  .replace(/&amp;/g, '&');
function check(condition, message) {
  assert.ok(condition, message);
  passed += 1;
}

const APPOINTMENT_ID = 'b38939aa-1111-4222-8333-444455556666';
const payload = {
  appointment_id: APPOINTMENT_ID,
  customer_name: 'Valentina Ríos',
  customer_email: 'valentina@example.com',
  customer_phone: '3001234567',
  service_name: 'Semipermanente + diseño',
  service_duration_min: 75,
  service_price_cop: 65000,
  appointment_date: '2026-12-19',
  start_time: '09:00:00',
  end_time: '10:15:00',
  notes: 'Diseño lila <3 con flores',
  source: 'web',
  cancelled_by: null,
};
const config = {
  appUrl: 'https://ladys-spa.vercel.app',
  whatsappNumber: '573001234567',
  from: "Lady's Spa <reservas@ladysspa.co>",
  replyTo: 'hola@ladysspa.co',
  contactEmail: 'hola@ladysspa.co',
  logoUrl: 'https://ladys-spa.vercel.app/images/logo-circle.png',
  provider: 'resend',
  apiKey: 're_test_key',
  apiUrl: 'https://api.resend.com/emails',
};
function makeEvent(eventType, overrides = {}) {
  return {
    id: '6f0e9c1a-1111-4222-8333-444455556666',
    appointment_id: APPOINTMENT_ID,
    event_type: eventType,
    recipient_email: 'valentina@example.com',
    status: 'pending',
    attempts: 0,
    provider_message_id: null,
    last_error: null,
    payload: { ...payload, event_type: eventType, ...overrides },
  };
}

// ---------------------------------------------------------------- formatting
check(fn.formatDateLong('2026-12-19') === 'sábado 19 de diciembre de 2026', 'date format');
check(fn.formatTime12('09:00') === '9:00 a. m.' && fn.formatTime12('14:30') === '2:30 p. m.', '12h time format');
check(fn.formatTime12('12:00') === '12:00 p. m.' && fn.formatTime12('00:05') === '12:05 a. m.', 'noon/midnight time format');
check(fn.formatTimeRange('09:00', '10:15') === '9:00 a. m. – 10:15 a. m.', 'time range');
check(fn.formatDuration(45) === '45 min' && fn.formatDuration(75) === '1 h 15 min' && fn.formatDuration(120) === '2 h', 'duration format');
check(fn.formatCop(65000).replace(/\s/g, ' ') === '$ 65.000', 'COP format: ' + fn.formatCop(65000));
check(fn.shortCode(APPOINTMENT_ID) === 'B38939', 'short code');
check(fn.normalizeEmail('  Avisos@Example.COM ') === 'avisos@example.com' && fn.normalizeEmail('malo') === '', 'email normalization');
check(JSON.stringify(fn.parseSender("Lady's Spa <reservas@ladysspa.co>")) === JSON.stringify({ name: "Lady's Spa", email: 'reservas@ladysspa.co' }), 'sender parse');
check(fn.parseSender('reservas@ladysspa.co').name === "Lady's Spa", 'sender fallback name');

// ------------------------------------------------------------------ 5 emails
const expected = {
  created: {
    subject: "Recibimos tu solicitud de cita · Lady's Spa",
    title: '¡Tu cita fue creada con éxito!',
    must: ["está a la espera de que Lady's Spa la confirme", 'https://ladys-spa.vercel.app/mis-citas?phone=3001234567'],
    cta: 'Ver mi cita',
  },
  confirmed: {
    subject: "¡Tu cita está confirmada! · Lady's Spa",
    title: '¡Tu cita está confirmada!',
    must: ["Lady's Spa confirmó tu cita", 'https://ladys-spa.vercel.app/mis-citas?phone=3001234567', 'https://wa.me/573001234567?text='],
    cta: 'Ver mi cita',
  },
  cancelled_by_admin: {
    subject: "Tu cita fue cancelada por Lady's Spa",
    title: "Tu cita fue cancelada por Lady's Spa",
    must: ["canceló tu cita", 'https://ladys-spa.vercel.app/agenda', 'https://wa.me/573001234567?text='],
    cta: 'Agendar de nuevo',
  },
  cancelled_by_customer: {
    subject: "Cancelaste tu cita · Lady's Spa",
    title: 'Cancelaste tu cita',
    must: ['confirmamos que cancelaste tu cita', 'https://ladys-spa.vercel.app/agenda'],
    cta: 'Agendar de nuevo',
  },
  no_show: {
    subject: "Registramos tu inasistencia a la cita · Lady's Spa",
    title: 'Registramos que no pudiste asistir',
    must: ['como no asistida', 'https://ladys-spa.vercel.app/agenda', 'https://wa.me/573001234567?text='],
    cta: 'Agendar de nuevo',
  },
};

for (const [eventType, exp] of Object.entries(expected)) {
  const email = fn.buildEmail(makeEvent(eventType), config);
  const decoded = decodeHtml(email.html);
  check(email.subject === exp.subject, `${eventType}: subject`);
  check(decoded.includes(exp.title), `${eventType}: title in html`);
  check(email.text.includes(exp.title), `${eventType}: title in text`);
  for (const fragment of exp.must) check(decoded.includes(fragment), `${eventType}: html contains ${fragment.slice(0, 48)}`);
  check(decoded.includes(exp.cta), `${eventType}: CTA label`);
  // Common details / brand / footer
  check(decoded.includes('Semipermanente + diseño'), `${eventType}: service name`);
  check(decoded.includes('Sábado 19 de diciembre de 2026'), `${eventType}: long date`);
  check(decoded.includes('9:00 a. m. – 10:15 a. m.'), `${eventType}: time range`);
  check(decoded.includes('1 h 15 min'), `${eventType}: duration`);
  check(email.html.replace(/\u00a0/g, ' ').includes('$ 65.000'), `${eventType}: price`);
  check(decoded.includes('#B38939'), `${eventType}: code`);
  check(email.html.includes('https://ladys-spa.vercel.app/images/logo-circle.png'), `${eventType}: logo`);
  check(email.text.includes('Valentina') && email.text.includes('Código de cita: #B38939'), `${eventType}: text details`);
  check(email.html.includes('Diseño lila &lt;3 con flores'), `${eventType}: notes escaped in html`);
  check(email.text.includes('Diseño lila <3 con flores'), `${eventType}: notes in plain text`);
}

// cancelled_by_admin should NOT use the customer manage link as its primary CTA.
{
  const email = fn.buildEmail(makeEvent('cancelled_by_admin'), config);
  check(!email.html.includes('https://ladys-spa.vercel.app/mis-citas?phone=3001234567'), 'admin cancel mail has no manage link');
  // no_show mentions no asistida, while created does not.
  check(!fn.buildEmail(makeEvent('created'), config).html.includes('no asistida'), 'created mail is not a no-show mail');
}

// HTML injection in every dynamic field
{
  const evil = makeEvent('created', {
    customer_name: '<script>alert(1)</script>',
    service_name: 'Cejas & <b>perfil</b>',
    notes: '<img src=x onerror=alert(1)>',
  });
  const email = fn.buildEmail(evil, config);
  check(!email.html.includes('<script>'), 'customer name escaped');
  check(email.html.includes('&lt;script&gt;'), 'escaped script visible as text');
  check(!email.html.includes('<b>perfil</b>') && email.html.includes('Cejas &amp; &lt;b&gt;perfil&lt;/b&gt;'), 'service escaped');
  check(!email.html.includes('<img src=x'), 'notes HTML escaped');
  check(email.html.includes('&lt;img src=x onerror=alert(1)&gt;'), 'notes escaped form present');
}

// ------------------------------------------------------------- providers
{
  const calls = [];
  const fakeFetch = async (url, init) => {
    calls.push({ url, init, body: JSON.parse(init.body) });
    return new Response(JSON.stringify({ id: 're_msg_123' }), { status: 200, headers: { 'Content-Type': 'application/json' } });
  };
  const email = fn.buildEmail(makeEvent('confirmed'), config);
  const sent = await fn.sendEmailViaProvider(config, 'valentina@example.com', email, fakeFetch);
  check(sent.id === 're_msg_123', 'resend: returns provider id');
  check(calls.length === 1 && calls[0].url === 'https://api.resend.com/emails', 'resend: endpoint');
  check(calls[0].init.headers.Authorization === 'Bearer re_test_key', 'resend: bearer key');
  check(calls[0].body.from === "Lady's Spa <reservas@ladysspa.co>", 'resend: from');
  check(JSON.stringify(calls[0].body.to) === JSON.stringify(['valentina@example.com']), 'resend: recipient array');
  check(calls[0].body.subject === expected.confirmed.subject, 'resend: subject');
  check(calls[0].body.html.includes('Tu cita está confirmada') && calls[0].body.text.includes('Tu cita está confirmada'), 'resend: html + text');
  check(calls[0].body.reply_to === 'hola@ladysspa.co', 'resend: reply_to');
}
{
  const calls = [];
  const fakeFetch = async (url, init) => {
    calls.push({ url, init, body: JSON.parse(init.body) });
    return new Response(JSON.stringify({ messageId: '<brevo_123@brevo>' }), { status: 201, headers: { 'Content-Type': 'application/json' } });
  };
  const brevoConfig = { ...config, provider: 'brevo', apiKey: 'xkeysib-test', apiUrl: 'https://api.brevo.com/v3/smtp/email' };
  const sent = await fn.sendEmailViaProvider(brevoConfig, 'valentina@example.com', fn.buildEmail(makeEvent('no_show'), config), fakeFetch);
  check(sent.id === '<brevo_123@brevo>', 'brevo: returns messageId');
  check(calls[0].url === 'https://api.brevo.com/v3/smtp/email', 'brevo: endpoint');
  check(calls[0].init.headers['api-key'] === 'xkeysib-test', 'brevo: api-key header');
  check(JSON.stringify(calls[0].body.sender) === JSON.stringify({ name: "Lady's Spa", email: 'reservas@ladysspa.co' }), 'brevo: sender parsed');
  check(JSON.stringify(calls[0].body.to) === JSON.stringify([{ email: 'valentina@example.com' }]), 'brevo: recipient');
  check(calls[0].body.htmlContent.includes('Registramos que no pudiste asistir') && calls[0].body.textContent.includes('Código de cita'), 'brevo: htmlContent + textContent');
  check(calls[0].body.replyTo.email === 'hola@ladysspa.co', 'brevo: replyTo');
}
{
  const noKey = { ...config, apiKey: '' };
  await assert.rejects(() => fn.sendEmailViaProvider(noKey, 'valentina@example.com', fn.buildEmail(makeEvent('created'), config), async () => new Response('{}')), /sin configurar/);
  passed += 1;
}
{
  const badFetch = async () => new Response(JSON.stringify({ message: 'Domain not verified' }), { status: 403 });
  await assert.rejects(() => fn.sendEmailViaProvider(config, 'valentina@example.com', fn.buildEmail(makeEvent('created'), config), badFetch), /Resend 403/);
  passed += 1;
}

// ------------------------------------------------------- HTTP handler tests
const envMap = {
  SUPABASE_URL: 'https://project.supabase.co',
  SUPABASE_SERVICE_ROLE_KEY: 'service-role-test-key',
  RESEND_API_KEY: 're_test_key',
  EMAIL_FROM: "Lady's Spa <reservas@ladysspa.co>",
  EMAIL_REPLY_TO: 'hola@ladysspa.co',
  EMAIL_WEBHOOK_SECRET: 'webhook-secret-test',
  APP_URL: 'https://ladys-spa.vercel.app',
  WHATSAPP_NUMBER: '573001234567',
};
globalThis.Deno = { env: { get: (k) => envMap[k] }, serve: undefined };
const realFetch = globalThis.fetch;
const realConsoleError = console.error;
console.error = () => {};

let state;
let requests;
function resetState(event, providerFailure = false) {
  state = { event, patches: [], providerCalls: [], providerFailure };
  requests = [];
}
globalThis.fetch = async (input, init = {}) => {
  const url = String(input);
  const method = (init.method || 'GET').toUpperCase();
  requests.push({ url, method });
  if (url.includes('/rest/v1/email_events') && method === 'GET') {
    return new Response(JSON.stringify(state.event ? [state.event] : []), { status: 200, headers: { 'Content-Type': 'application/json' } });
  }
  if (url.includes('/rest/v1/email_events') && method === 'PATCH') {
    const patch = JSON.parse(init.body);
    state.patches.push(patch);
    state.event = { ...state.event, ...patch };
    return new Response(null, { status: 204 });
  }
  if (url.includes('api.resend.com')) {
    state.providerCalls.push({ headers: init.headers, body: JSON.parse(init.body) });
    if (state.providerFailure) {
      return new Response(JSON.stringify({ message: 'boom' }), { status: 500 });
    }
    return new Response(JSON.stringify({ id: 're_live_1' }), { status: 200, headers: { 'Content-Type': 'application/json' } });
  }
  throw new Error('Unexpected fetch in test: ' + method + ' ' + url);
};

const makeRequest = (body, headers = {}) =>
  new Request('https://project.supabase.co/functions/v1/send-appointment-email', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'x-webhook-secret': 'webhook-secret-test', ...headers },
    body: JSON.stringify(body),
  });

// 1. Successful send + update patch
resetState(makeEvent('created'));
{
  const res = await fn.handleRequest(makeRequest({ event_id: state.event.id }));
  const data = await res.json();
  check(res.status === 200 && data.status === 'sent' && data.provider_message_id === 're_live_1', 'handler: pending event sent');
  check(state.providerCalls.length === 1 && state.providerCalls[0].body.subject === expected.created.subject, 'handler: provider called with rendered email');
  check(state.patches.length === 1 && state.patches[0].status === 'sent' && state.patches[0].attempts === 1, 'handler: event marked sent with attempts=1');
  check(state.patches[0].provider_message_id === 're_live_1' && typeof state.patches[0].sent_at === 'string' && state.patches[0].last_error === null, 'handler: provider id, sent_at and cleared error persisted');
  // Webhook-style payload { record: { id } } also works.
  resetState({ ...makeEvent('confirmed'), status: 'sent' });
  const res2 = await fn.handleRequest(makeRequest({ record: { id: state.event.id } }));
  const data2 = await res2.json();
  check(res2.status === 200 && data2.status === 'already_sent' && state.providerCalls.length === 0 && state.patches.length === 0, 'handler: already-sent event is idempotent');
}

// 2. Auth/secret, validation and health
resetState(makeEvent('created'));
{
  const res = await fn.handleRequest(makeRequest({ event_id: state.event.id }, { 'x-webhook-secret': 'wrong' }));
  check(res.status === 401 && state.providerCalls.length === 0 && state.patches.length === 0, 'handler: wrong webhook secret rejected');
  const res2 = await fn.handleRequest(makeRequest({ event_id: 'not-a-uuid' }));
  check(res2.status === 400 && state.providerCalls.length === 0, 'handler: invalid event id rejected');
  const res3 = await fn.handleRequest(new Request('https://project.supabase.co/functions/v1/send-appointment-email'));
  const health = await res3.json();
  check(res3.status === 200 && health.ok === true && health.configured === true && health.provider === 'resend', 'handler: GET health');
  resetState(null);
  const res4 = await fn.handleRequest(makeRequest({ event_id: '6f0e9c1a-1111-4222-8333-444455556666' }));
  check(res4.status === 404, 'handler: unknown event returns 404');
}

// 3. Provider failure -> failed + last_error, then retry succeeds
resetState(makeEvent('confirmed'), true);
{
  const res = await fn.handleRequest(makeRequest({ event_id: state.event.id }));
  const data = await res.json();
  check(res.status === 502 && data.status === 'failed', 'handler: provider error returns 502');
  check(state.patches.length === 1 && state.patches[0].status === 'failed' && state.patches[0].attempts === 1 && /Resend 500/.test(state.patches[0].last_error), 'handler: failure persisted with error + attempt');
  state.providerFailure = false;
  const res2 = await fn.handleRequest(makeRequest({ event_id: state.event.id }));
  const data2 = await res2.json();
  check(res2.status === 200 && data2.status === 'sent', 'handler: failed event can be retried');
  check(state.patches.length === 2 && state.patches[1].status === 'sent' && state.patches[1].attempts === 2 && state.patches[1].last_error === null, 'handler: retry increments attempts and clears error');
}

// 4. Missing provider key -> failed with clear error, not lost
{
  delete envMap.RESEND_API_KEY;
  resetState(makeEvent('no_show'));
  const res = await fn.handleRequest(makeRequest({ event_id: state.event.id }));
  const data = await res.json();
  check(res.status === 502 && data.status === 'failed' && state.providerCalls.length === 0, 'handler: missing API key fails cleanly');
  check(state.patches.length === 1 && state.patches[0].status === 'failed' && /sin configurar/.test(state.patches[0].last_error), 'handler: missing API key error persisted for retry');
  envMap.RESEND_API_KEY = 're_test_key';
}

// 5. Invalid recipient -> skipped
{
  resetState({ ...makeEvent('created'), recipient_email: 'no-es-correo', payload: { ...makeEvent('created').payload, customer_email: 'no-es-correo' } });
  const res = await fn.handleRequest(makeRequest({ event_id: state.event.id }));
  const data = await res.json();
  check(res.status === 200 && data.status === 'skipped' && state.providerCalls.length === 0, 'handler: invalid recipient skipped');
  check(state.patches.length === 1 && state.patches[0].status === 'skipped', 'handler: skipped status persisted');
}

globalThis.fetch = realFetch;
console.error = realConsoleError;
delete globalThis.Deno;

console.log(`PASS  ${passed} checks`);
console.log('RESULT: all email function tests passed');
