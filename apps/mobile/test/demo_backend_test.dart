import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ladysspa_app/core/backend.dart';
import 'package:ladysspa_app/core/demo_backend.dart';
import 'package:ladysspa_app/core/models.dart';
import 'package:ladysspa_app/data/format.dart' as fmt;
import 'package:ladysspa_app/data/schedule.dart';
import 'package:ladysspa_app/data/services.dart';
import 'package:ladysspa_app/data/site.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _nextWeekday(String fromISO, int minOffset, {int maxOffset = 40}) {
  for (var offset = minOffset; offset <= maxOffset; offset++) {
    final date = fmt.addDaysISO(fromISO, offset);
    final wd = fmt.weekdayOfISO(date);
    if (wd >= 1 && wd <= 5) return date;
  }
  throw StateError('No weekday found in range');
}

CreateAppointmentInput _input({
  required String serviceId,
  required String date,
  required String startTime,
  String name = 'Camila Prueba',
  String phone = '3201112233',
  String email = 'camila@example.com',
  String notes = 'Diseño suave con brillo',
  String? look,
  AppointmentSource source = AppointmentSource.android,
}) =>
    CreateAppointmentInput(
      serviceId: serviceId,
      date: date,
      startTime: startTime,
      customerName: name,
      customerPhone: phone,
      customerEmail: email,
      notes: notes,
      recommendationKey: look,
      source: source,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DemoBackend backend;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = DemoBackend();
  });

  group('DemoBackend catalog & seed', () {
    test('lists the 7 services in sort order with web-identical data', () async {
      final services = await backend.listServices();
      expect(services, hasLength(7));
      expect(services.map((s) => s.slug).toList(), [
        'manicura-spa',
        'semipermanente',
        'acrilicas',
        'pedicura-spa',
        'pedicura-semi',
        'combo-manos-pies',
        'cejas',
      ]);
      expect(services.map((s) => s.durationMin).toList(), [45, 75, 120, 60, 75, 150, 30]);
      expect(services.map((s) => s.priceCop).toList(), [35000, 65000, 95000, 50000, 65000, 110000, 25000]);
      expect(services[1].name, 'Semipermanente + diseño');
      expect(services[5].name, 'Combo Manos + Pies');
      expect(services[0].description, contains('Limpieza profunda'));
    });

    test('seeds the same relative-day demo appointments as the web', () async {
      final today = bogotaNow().date;
      // Valentina: confirmed semipermanente, upcoming, +1 open day.
      final valentina = await backend.lookupAppointments('300 123 4567');
      expect(valentina, hasLength(1));
      expect(valentina.first.customerName, 'Valentina Ríos');
      expect(valentina.first.status, AppointmentStatus.confirmed);
      expect(valentina.first.serviceSlug, 'semipermanente');
      expect(valentina.first.recommendationKey, 'glazed-muse');
      expect(valentina.first.date.compareTo(today), greaterThan(0));
      expect(valentina.first.canCancel, isTrue);
      expect(valentina.first.references, hasLength(1));

      // Accepts +57 prefix as well.
      expect((await backend.lookupAppointments('+57 300 123 4567')).first.id, valentina.first.id);

      // Laura: pending acrilicas (android source), 2 references.
      final laura = await backend.lookupAppointments('3105550199');
      expect(laura.first.customerName, 'Laura Gómez');
      expect(laura.first.status, AppointmentStatus.pending);
      expect(laura.first.source, AppointmentSource.android);
      expect(laura.first.serviceSlug, 'acrilicas');
      expect(laura.first.servicePriceCop, 95000);
      expect(laura.first.references, hasLength(2));
      // Seeded relative to the first open day with room from today + 2, so the
      // exact day shifts when that lands on a Sunday/closed day.
      expect(laura.first.date.compareTo(fmt.addDaysISO(today, 2)), greaterThanOrEqualTo(0));
      expect(laura.first.date.compareTo(fmt.addDaysISO(today, 16)), lessThanOrEqualTo(0));
      expect(fmt.weekdayOfISO(laura.first.date), isNot(0));

      // Mariana: confirmed pedicura-semi.
      final mariana = await backend.lookupAppointments('3154447788');
      expect(mariana.first.customerName, 'Mariana Torres');
      expect(mariana.first.status, AppointmentStatus.confirmed);
      expect(mariana.first.recommendationKey, 'solar-coral');

      // Daniela: pending manicura-spa. The preferred 15:00 slot is used on
      // weekdays; when the next open day is Saturday the seed falls back to a
      // valid middle slot inside 09:00–14:00, so only validate the grid.
      final daniela = await backend.lookupAppointments('3126667788');
      expect(daniela.first.customerName, 'Daniela Pérez');
      expect(daniela.first.status, AppointmentStatus.pending);
      expect(daniela.first.startTime, matches(RegExp(r'^(0[9]|1[0-7]):[0-3]0$')));
      expect(daniela.first.date.compareTo(today), greaterThan(0));
      expect(daniela.first.canCancel, isTrue);

      // Sofía: completed example in the past (history).
      final sofia = await backend.lookupAppointments('3012223344');
      expect(sofia, hasLength(1));
      expect(sofia.first.customerName, 'Sofía Martínez');
      expect(sofia.first.status, AppointmentStatus.completed);
      expect(sofia.first.date, fmt.addDaysISO(today, -6));
      expect(sofia.first.canCancel, isFalse);

      // Unknown / invalid phones.
      expect(await backend.lookupAppointments('3009999999'), isEmpty);
      expect(await backend.lookupAppointments('12345'), isEmpty);
      expect(await backend.lookupAppointments(''), isEmpty);
    });

    test('seeds a demo admin block and a completed past appointment', () async {
      final today = bogotaNow().date;
      final blocks = await backend.adminListBlocks(today, fmt.addDaysISO(today, 14));
      expect(blocks.where((b) => b.id == 'seed-block-1'), hasLength(1));
      final block = blocks.firstWhere((b) => b.id == 'seed-block-1');
      expect(block.reason, 'Capacitación del equipo');
      expect(block.startTime, '16:00');
      expect(block.endTime, '17:00');
      expect(fmt.weekdayOfISO(block.date), inInclusiveRange(1, 5));

      // Blocked range is not bookable for a 45-min service.
      final slots = await backend.getAvailability(block.date, 'manicura-spa');
      final byTime = {for (final s in slots) s.time: s.reason};
      expect(byTime['16:00'], SlotReason.blocked);
      expect(byTime['16:30'], SlotReason.blocked);
      expect(byTime['17:00'], SlotReason.available);

      // Seeds scan forward to the next open day, so all four upcoming ones land within +14 days.
      final upcoming = await backend.adminListAppointments(today, fmt.addDaysISO(today, 14));
      expect(upcoming, hasLength(4));
      expect(upcoming.every((a) => a.isActive), isTrue);
      // The completed example lives in the past window.
      final history = await backend.adminListAppointments(fmt.addDaysISO(today, -7), fmt.addDaysISO(today, -1));
      expect(history.any((a) => a.customerName == 'Sofía Martínez' && a.status == AppointmentStatus.completed), isTrue);
    });

    test('re-seeds when stored demo data is older than 14 days', () async {
      final stale = jsonEncode({
        'version': 1,
        'seededOn': '2020-01-01',
        'appointments': <dynamic>[],
        'blocks': <dynamic>[],
        'quizSubmissions': <dynamic>[],
      });
      SharedPreferences.setMockInitialValues({kDemoStorageKey: stale});
      final fresh = DemoBackend();
      final today = bogotaNow().date;
      final list = await fresh.adminListAppointments(today, fmt.addDaysISO(today, 60));
      expect(list, isNotEmpty);
      final prefs = await SharedPreferences.getInstance();
      final stored = jsonDecode(prefs.getString(kDemoStorageKey)!) as Map<String, dynamic>;
      expect(stored['seededOn'], today);
      expect((stored['appointments'] as List), isNotEmpty);
    });

    test('keeps valid stored state (persists across backend instances)', () async {
      final today = bogotaNow().date;
      final date = _nextWeekday(today, 10);
      final slots = await backend.getAvailability(date, 'cejas');
      final slot = slots.firstWhere((s) => s.available);
      final created = await backend.createAppointment(_input(
        serviceId: 'cejas',
        date: date,
        startTime: slot.time,
        phone: '3207778899',
      ));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(kDemoStorageKey), isNotNull);

      // A second instance reads the same SharedPreferences store.
      final second = DemoBackend();
      final found = await second.lookupAppointments('3207778899');
      expect(found.map((a) => a.id), contains(created.id));
    });
  });

  group('DemoBackend booking rules', () {
    test('generates weekday and Saturday availability matching schedule rules', () async {
      final today = bogotaNow().date;
      final weekday = _nextWeekday(today, 10);
      final weekdaySlots = await backend.getAvailability(weekday, 'manicura-spa'); // 45 min
      expect(weekdaySlots.where((s) => s.available), hasLength(14));

      final semiSlots = await backend.getAvailability(weekday, 'semipermanente'); // 75 min
      expect(semiSlots.where((s) => s.available), hasLength(12));

      // Next Saturday within the horizon.
      String? saturday;
      for (var o = 1; o <= 14; o++) {
        final d = fmt.addDaysISO(today, o);
        if (fmt.weekdayOfISO(d) == 6) {
          saturday = d;
          break;
        }
      }
      final satSlots = await backend.getAvailability(saturday!, 'semipermanente');
      expect(satSlots.map((s) => s.time).toList(), ['09:00', '09:30', '10:00', '10:30', '11:00', '11:30', '12:00', '12:30']);

      // Next Sunday has no slots.
      String? sunday;
      for (var o = 1; o <= 14; o++) {
        final d = fmt.addDaysISO(today, o);
        if (fmt.weekdayOfISO(d) == 0) {
          sunday = d;
          break;
        }
      }
      expect(await backend.getAvailability(sunday!, 'semipermanente'), isEmpty);
      expect(await backend.getMonthAvailability(fmt.firstDayOfMonth(weekday), 'manicura-spa'), hasLength(fmt.daysInMonth(weekday)));
    });

    test('creates a pending appointment, occupies the slot, and rejects a conflicting booking', () async {
      final today = bogotaNow().date;
      final date = _nextWeekday(today, 10);
      final slots = await backend.getAvailability(date, 'manicura-spa');
      final chosen = slots.where((s) => s.available).toList()[1];

      var notified = 0;
      final unsubscribe = backend.subscribeAvailability(() => notified++);

      final created = await backend.createAppointment(_input(
        serviceId: 'manicura-spa',
        date: date,
        startTime: chosen.time,
        look: 'glazed-muse',
      ));
      expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(created.id), isTrue);
      expect(created.status, AppointmentStatus.pending);
      expect(created.source, AppointmentSource.android);
      expect(created.startTime, chosen.time);
      expect(created.endTime, chosen.endTime);
      expect(created.serviceName, 'Manicura Spa');
      expect(created.servicePriceCop, 35000);
      expect(created.serviceDurationMin, 45);
      expect(created.customerPhone, '3201112233');
      expect(created.recommendationKey, 'glazed-muse');
      expect(created.createdAt, isNotEmpty);
      expect(notified, 1);
      expect(fmt.shortCode(created.id), hasLength(6));

      final found = await backend.lookupAppointments('3201112233');
      expect(found, hasLength(1));
      expect(found.first.id, created.id);
      expect(found.first.canCancel, isTrue);

      final afterSlots = await backend.getAvailability(date, 'manicura-spa');
      expect(afterSlots.firstWhere((s) => s.time == chosen.time).reason, SlotReason.booked);

      // Another client trying the same slot gets a conflict (code 'conflict').
      Object? conflict;
      try {
        await backend.createAppointment(_input(
          serviceId: 'manicura-spa',
          date: date,
          startTime: chosen.time,
          name: 'Otra Clienta',
          phone: '3209998877',
        ));
      } catch (error) {
        conflict = error;
      }
      expect(conflict, isA<BackendError>());
      expect(isConflictError(conflict!), isTrue);
      expect((conflict as BackendError).message, contains('acaba de ocuparse'));
      expect(notified, 1, reason: 'failed booking must not notify or persist');

      // Overlapping (not identical) start inside the same occupied range is also rejected.
      // For a 120-min service on the same date, earlier starts overlap the new booking.
      final acrilicas = await backend.getAvailability(date, 'acrilicas');
      final overlapping = acrilicas.where((s) => s.reason == SlotReason.booked).toList();
      expect(overlapping, isNotEmpty);
      await expectLater(
        backend.createAppointment(_input(serviceId: 'acrilicas', date: date, startTime: overlapping.first.time, phone: '3209998877')),
        throwsA(isA<BackendError>()),
      );

      unsubscribe();
      await backend.createAppointment(_input(
        serviceId: 'cejas',
        date: date,
        startTime: slots.firstWhere((s) => s.available && s.time != chosen.time).time,
        phone: '3202223344',
      ));
      expect(notified, 1, reason: 'unsubscribed listener must not be called again');
    });

    test('client cancellation validates ownership and status', () async {
      final today = bogotaNow().date;
      final date = _nextWeekday(today, 11);
      final slots = await backend.getAvailability(date, 'cejas');
      final free = slots.where((s) => s.available).toList();

      final created = await backend.createAppointment(_input(
        serviceId: 'cejas',
        date: date,
        startTime: free[0].time,
        phone: '3203334455',
      ));

      // Wrong phone cannot cancel.
      await expectLater(
        backend.cancelAppointment(created.id, '3200000000'),
        throwsA(predicate((e) => e is BackendError && e.message.contains('No encontramos'))),
      );

      var notified = 0;
      final unsubscribe = backend.subscribeAvailability(() => notified++);
      final cancelled = await backend.cancelAppointment(created.id, '+57 320 333 4455');
      expect(cancelled.status, AppointmentStatus.cancelled);
      expect(cancelled.canCancel, isFalse);
      expect(notified, 1);
      unsubscribe();

      // Slot is free again.
      final after = await backend.getAvailability(date, 'cejas');
      expect(after.firstWhere((s) => s.time == free[0].time).available, isTrue);

      // Already cancelled → error.
      await expectLater(
        backend.cancelAppointment(created.id, '3203334455'),
        throwsA(predicate((e) => e is BackendError && e.message.contains('ya no se puede cancelar'))),
      );

      // Lookup reflects cancelled and cannot cancel again.
      final lookup = await backend.lookupAppointments('3203334455');
      expect(lookup.first.status, AppointmentStatus.cancelled);
      expect(lookup.first.canCancel, isFalse);
    });

    test('validates input with Spanish error messages', () async {
      final today = bogotaNow().date;
      final date = _nextWeekday(today, 10);
      final slot = (await backend.getAvailability(date, 'manicura-spa')).firstWhere((s) => s.available).time;

      Future<void> expectMessage(CreateAppointmentInput input, String fragment) async {
        await expectLater(
          backend.createAppointment(input),
          throwsA(predicate((e) => e is BackendError && e.message.contains(fragment))),
        );
      }

      await expectMessage(_input(serviceId: 'no-existe', date: date, startTime: slot), 'no está disponible');
      await expectMessage(_input(serviceId: 'manicura-spa', date: date, startTime: slot, name: 'Al'), 'nombre completo');
      await expectMessage(_input(serviceId: 'manicura-spa', date: date, startTime: slot, phone: '1234567890'), '10 dígitos');
      await expectMessage(_input(serviceId: 'manicura-spa', date: date, startTime: slot, email: 'correo-mal'), 'correo electrónico');
      await expectMessage(_input(serviceId: 'manicura-spa', date: date, startTime: slot, notes: 'x' * 501), 'notas');
      await expectMessage(_input(serviceId: 'manicura-spa', date: fmt.addDaysISO(today, -1), startTime: slot), 'fecha pasada');
      await expectMessage(_input(serviceId: 'manicura-spa', date: fmt.addDaysISO(today, 61), startTime: slot), '60 días');
      await expectMessage(_input(serviceId: 'manicura-spa', date: date, startTime: '09:15'), 'no es válido para este servicio');
      await expectMessage(_input(serviceId: 'manicura-spa', date: date, startTime: '13:00'), 'no es válido para este servicio');

      // Empty name/phone/email are rejected as well.
      await expectMessage(_input(serviceId: 'manicura-spa', date: date, startTime: slot, name: '  '), 'nombre completo');
      await expectMessage(_input(serviceId: 'manicura-spa', date: date, startTime: slot, phone: ''), '10 dígitos');
      // Empty email is allowed and stored as ''.
      final ok = await backend.createAppointment(_input(serviceId: 'manicura-spa', date: date, startTime: slot, email: '  '));
      expect(ok.customerEmail, '');
    });

    test('rejects today slots inside the 1-hour lead window when they exist', () async {
      final today = bogotaNow().date;
      final now = bogotaNow();
      final todaySlots = await backend.getAvailability(today, 'manicura-spa');
      final pastDueToLead = todaySlots.where((s) => s.reason == SlotReason.past).toList();
      if (pastDueToLead.isNotEmpty && now.minutes + kLeadTimeMin > fmt.timeToMinutes('09:00')) {
        await expectLater(
          backend.createAppointment(_input(serviceId: 'manicura-spa', date: today, startTime: pastDueToLead.first.time)),
          throwsA(predicate((e) => e is BackendError && (e.message.contains('anticipación') || e.message.contains('no es válido')))),
        );
      }
      // A slot on today's candidate list that is still available can be booked.
      final freeToday = todaySlots.where((s) => s.available).toList();
      if (freeToday.isNotEmpty) {
        final created = await backend.createAppointment(_input(serviceId: 'manicura-spa', date: today, startTime: freeToday.first.time, phone: '3205556677'));
        expect(created.date, today);
        expect(created.startTime, freeToday.first.time);
      }
    });
  });

  group('DemoBackend admin', () {
    test('demo passcode authentication', () async {
      expect(await backend.adminHasSession(), isFalse);
      await expectLater(
        backend.adminSignIn(const AdminCredentials(passcode: 'incorrecto')),
        throwsA(predicate((e) => e is BackendError && e.message.contains('Código de acceso incorrecto') && e.message.contains(Site.demoAdminPasscode))),
      );
      expect(await backend.adminHasSession(), isFalse);
      await backend.adminSignIn(const AdminCredentials(passcode: ' lady2026 '));
      expect(await backend.adminHasSession(), isTrue);
      await backend.adminSignOut();
      expect(await backend.adminHasSession(), isFalse);
    });

    test('admin status transitions keep or free the slot and notify listeners', () async {
      final today = bogotaNow().date;
      final date = _nextWeekday(today, 12);
      final slot = (await backend.getAvailability(date, 'cejas')).firstWhere((s) => s.available).time;
      final created = await backend.createAppointment(_input(serviceId: 'cejas', date: date, startTime: slot, phone: '3206667788'));

      var notified = 0;
      final unsubscribe = backend.adminSubscribe(() => notified++);

      final confirmed = await backend.adminUpdateStatus(created.id, AppointmentStatus.confirmed);
      expect(confirmed.status, AppointmentStatus.confirmed);
      expect(notified, 1);
      // Still occupies the slot.
      expect((await backend.getAvailability(date, 'cejas')).firstWhere((s) => s.time == slot).reason, SlotReason.booked);

      final noShow = await backend.adminUpdateStatus(created.id, AppointmentStatus.noShow);
      expect(noShow.status, AppointmentStatus.noShow);
      // No longer occupies the slot.
      expect((await backend.getAvailability(date, 'cejas')).firstWhere((s) => s.time == slot).available, isTrue);

      final reopened = await backend.adminUpdateStatus(created.id, AppointmentStatus.pending);
      expect(reopened.status, AppointmentStatus.pending);
      final completed = await backend.adminUpdateStatus(created.id, AppointmentStatus.completed);
      expect(completed.status, AppointmentStatus.completed);
      expect(notified, 4);
      unsubscribe();

      await expectLater(
        backend.adminUpdateStatus('no-existe', AppointmentStatus.cancelled),
        throwsA(predicate((e) => e is BackendError && e.message.contains('ya no existe'))),
      );
    });

    test('admin blocks add/remove with validation and free/block availability', () async {
      final today = bogotaNow().date;
      final date = _nextWeekday(today, 12);
      final before = await backend.getAvailability(date, 'manicura-spa');
      expect(before.firstWhere((s) => s.time == '14:00').available, isTrue);

      var notified = 0;
      final unsubscribe = backend.adminSubscribe(() => notified++);

      final block = await backend.adminAddBlock(NewBlockInput(date: date, startTime: '14:00', endTime: '15:00', reason: '  Descanso  '));
      expect(block.reason, 'Descanso');
      expect(block.startTime, '14:00');
      expect(block.endTime, '15:00');
      expect(notified, 1);

      final during = await backend.getAvailability(date, 'manicura-spa');
      final byTime = {for (final s in during) s.time: s.reason};
      expect(byTime['14:00'], SlotReason.blocked);
      expect(byTime['14:30'], SlotReason.blocked);
      expect(byTime['15:00'], SlotReason.available);
      expect((await backend.getMonthAvailability(fmt.firstDayOfMonth(date), 'semipermanente')).firstWhere((d) => d.date == date).availableCount, 10);

      // Booking inside the block is rejected.
      await expectLater(
        backend.createAppointment(_input(serviceId: 'manicura-spa', date: date, startTime: '14:00')),
        throwsA(predicate((e) => e is BackendError && isConflictError(e))),
      );

      final list = await backend.adminListBlocks(date, date);
      expect(list.map((b) => b.id), contains(block.id));

      await backend.adminDeleteBlock(block.id);
      expect(notified, 2);
      final after = await backend.getAvailability(date, 'manicura-spa');
      expect(after.firstWhere((s) => s.time == '14:00').available, isTrue);
      expect((await backend.adminListBlocks(date, date)).map((b) => b.id), isNot(contains(block.id)));

      // Deleting a non-existent block is a silent no-op (no notification).
      await backend.adminDeleteBlock('no-existe');
      expect(notified, 2);

      // Validation.
      await expectLater(
        backend.adminAddBlock(NewBlockInput(date: date, startTime: '15:00', endTime: '15:00', reason: '')),
        throwsA(predicate((e) => e is BackendError && e.message.contains('mayor que la hora de inicio'))),
      );
      await expectLater(
        backend.adminAddBlock(const NewBlockInput(date: '2026-13-9', startTime: '15:00', endTime: '16:00', reason: '')),
        throwsA(predicate((e) => e is BackendError && e.message.contains('fecha válida'))),
      );
      await expectLater(
        backend.adminAddBlock(NewBlockInput(date: date, startTime: '09:00', endTime: '10:00', reason: 'x' * 121)),
        throwsA(predicate((e) => e is BackendError && e.message.contains('120 caracteres'))),
      );
      // Empty reason defaults to "Bloqueo manual".
      final defaultReason = await backend.adminAddBlock(NewBlockInput(date: date, startTime: '09:00', endTime: '09:30', reason: '  '));
      expect(defaultReason.reason, 'Bloqueo manual');
      unsubscribe();
    });

    test('admin lists appointments sorted ascending within the date range', () async {
      final today = bogotaNow().date;
      final date = _nextWeekday(today, 13);
      final free = (await backend.getAvailability(date, 'cejas')).where((s) => s.available).toList();
      final later = await backend.createAppointment(_input(serviceId: 'cejas', date: date, startTime: free[2].time, phone: '3208889900'));
      final earlier = await backend.createAppointment(_input(serviceId: 'cejas', date: date, startTime: free[0].time, phone: '3208889901'));
      final list = await backend.adminListAppointments(date, date);
      expect(list.map((a) => a.id).toList(), [earlier.id, later.id]);
    });
  });

  group('DemoBackend quiz analytics', () {
    test('saveQuizSubmission persists and keeps the last 30 submissions', () async {
      final answers = {
        'type': 'hands',
        'occasion': 'date',
        'length': 'medium',
        'shape': 'coffin',
        'palette': 'berry',
        'finish': 'chrome',
        'detail': 'delicate',
      };
      for (var i = 0; i < 32; i++) {
        await backend.saveQuizSubmission(answers, ['berry-chrome', 'aurora-bloom', 'mariposa-lila'], 'berry-chrome', 'android');
      }
      final prefs = await SharedPreferences.getInstance();
      final stored = jsonDecode(prefs.getString(kDemoStorageKey)!) as Map<String, dynamic>;
      final submissions = stored['quizSubmissions'] as List;
      expect(submissions, hasLength(30));
      final last = submissions.last as Map<String, dynamic>;
      expect(last['topKey'], 'berry-chrome');
      expect(last['source'], 'android');
      expect((last['answers'] as Map)['palette'], 'berry');
    });
  });

  group('reference validation & input helpers', () {
    test('resolves accepted MIME types and enforces 5 MB limit', () {
      expect(resolveReferenceMime('foto.JPG', null), 'image/jpeg');
      expect(resolveReferenceMime('foto.jpeg', ''), 'image/jpeg');
      expect(resolveReferenceMime('foto.png', null), 'image/png');
      expect(resolveReferenceMime('foto.webp', null), 'image/webp');
      expect(resolveReferenceMime('foto.gif', null), isNull);
      expect(resolveReferenceMime('foto.jpg', 'image/gif'), isNull, reason: 'explicit unsupported MIME wins');
      expect(resolveReferenceMime('sin-extension', 'image/png'), 'image/png');

      expect(validateReferenceMeta(name: 'foto.jpg', mimeType: null, sizeBytes: 1024), isNull);
      expect(validateReferenceMeta(name: 'foto.png', mimeType: null, sizeBytes: maxReferenceBytes), isNull);
      expect(validateReferenceMeta(name: 'foto.png', mimeType: null, sizeBytes: maxReferenceBytes + 1), contains('5 MB'));
      expect(validateReferenceMeta(name: 'foto.gif', mimeType: null, sizeBytes: 10), contains('JPG, PNG o WebP'));
      expect(validateReferenceMeta(name: 'doc.pdf', mimeType: 'application/pdf', sizeBytes: 10), contains('JPG, PNG o WebP'));
    });

    test('Colombian phone and email validators', () {
      expect(coPhoneError(''), 'Ingresa tu número de WhatsApp.');
      expect(coPhoneError('300 123 4567'), isNull);
      expect(coPhoneError('+57 300 123 4567'), isNull);
      expect(coPhoneError('573001234567'), isNull);
      expect(coPhoneError('2001234567'), contains('10 dígitos'));
      expect(coPhoneError('30012345'), contains('10 dígitos'));
      expect(emailError(''), isNull);
      expect(emailError('  '), isNull);
      expect(emailError('valentina@example.com'), isNull);
      expect(emailError('correo-malo'), contains('correo electrónico'));
      expect(emailError('a@b'), contains('correo electrónico'));
    });

    test('uuidV4 produces well-formed unique ids', () {
      final ids = {for (var i = 0; i < 50; i++) uuidV4()};
      expect(ids, hasLength(50));
      for (final id in ids) {
        expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(id), isTrue);
      }
    });

    test('seed services data matches web copy', () {
      expect(kSeedServices, hasLength(7));
      expect(kSeedBusinessHours, hasLength(11));
      expect(kCategoryLabels['combo'], 'Manos + Pies');
    });
  });
}
