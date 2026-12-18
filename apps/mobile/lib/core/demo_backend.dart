import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/format.dart';
import '../data/schedule.dart';
import '../data/services.dart';
import '../data/site.dart';
import 'backend.dart';
import 'models.dart';

/// SharedPreferences key required by the project brief.
const String kDemoStorageKey = 'ladysspa_demo_flutter_v1';
const int kDemoStateVersion = 1;

class _DemoState {
  _DemoState({
    required this.seededOn,
    required this.appointments,
    required this.blocks,
    required this.quizSubmissions,
  });

  final String seededOn;
  final List<Appointment> appointments;
  final List<ScheduleBlock> blocks;
  final List<Map<String, dynamic>> quizSubmissions;

  _DemoState copyWith({
    List<Appointment>? appointments,
    List<ScheduleBlock>? blocks,
    List<Map<String, dynamic>>? quizSubmissions,
  }) =>
      _DemoState(
        seededOn: seededOn,
        appointments: appointments ?? this.appointments,
        blocks: blocks ?? this.blocks,
        quizSubmissions: quizSubmissions ?? this.quizSubmissions,
      );

  factory _DemoState.fromJson(Map<String, dynamic> json) => _DemoState(
        seededOn: '${json['seededOn'] ?? ''}',
        appointments: ((json['appointments'] as List?) ?? const [])
            .map((e) => Appointment.fromJson(e as Map<String, dynamic>))
            .toList(),
        blocks: ((json['blocks'] as List?) ?? const [])
            .map((e) => ScheduleBlock.fromJson(e as Map<String, dynamic>))
            .toList(),
        quizSubmissions: ((json['quizSubmissions'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'version': kDemoStateVersion,
        'seededOn': seededOn,
        'appointments': appointments.map((a) => a.toJson()).toList(),
        'blocks': blocks.map((b) => b.toJson()).toList(),
        'quizSubmissions': quizSubmissions,
      };
}

/// Seeds the same fictional demo data as `apps/web/src/lib/demoBackend.ts`.
_DemoState _seedState() {
  final now = bogotaNow();
  final blocks = <ScheduleBlock>[];
  final appointments = <Appointment>[];

  Service svc(String slug) {
    final s = findSeedService(slug);
    if (s == null) throw StateError('Seed service $slug missing');
    return s;
  }

  AppointmentReference makeRef(int i) => AppointmentReference(id: 'seed-ref-$i', name: 'referencia-$i.jpg');

  void addUpcoming({
    required String slug,
    required int startOffset,
    required String preferredTime,
    required String name,
    required String phone,
    required String email,
    required AppointmentStatus status,
    required String notes,
    required String? recommendationKey,
    required int refCount,
    AppointmentSource source = AppointmentSource.web,
  }) {
    final service = svc(slug);
    String? chosenDate;
    Slot? chosenSlot;
    for (var offset = startOffset; offset < startOffset + 14 && chosenSlot == null; offset++) {
      final date = addDaysISO(now.date, offset);
      final slots = computeSlots(
        date: date,
        serviceDurationMin: service.durationMin,
        appointments: appointments,
        blocks: blocks,
        hours: kSeedBusinessHours,
        now: now,
      );
      final free = slots.where((s) => s.available).toList();
      if (free.isEmpty) continue;
      chosenSlot = free.firstWhere((s) => s.time == preferredTime, orElse: () => free[free.length ~/ 2]);
      chosenDate = date;
    }
    if (chosenSlot == null || chosenDate == null) return;
    final refs = List.generate(refCount, (i) => makeRef(appointments.length * 3 + i + 1));
    appointments.add(Appointment(
      id: 'seed-${appointments.length + 1}-${chosenDate.replaceAll('-', '')}',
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
      notes: notes,
      status: status,
      source: source,
      recommendationKey: recommendationKey,
      createdAt: DateTime.now()
          .toUtc()
          .subtract(Duration(hours: 10 - appointments.length))
          .toIso8601String(),
      references: refs,
    ));
  }

  addUpcoming(
    slug: 'semipermanente',
    startOffset: 1,
    preferredTime: '10:00',
    name: 'Valentina Ríos',
    phone: '3001234567',
    email: 'valentina@example.com',
    status: AppointmentStatus.confirmed,
    notes: 'Look glazed con french blanco, por favor.',
    recommendationKey: 'glazed-muse',
    refCount: 1,
  );
  addUpcoming(
    slug: 'acrilicas',
    startOffset: 2,
    preferredTime: '14:00',
    name: 'Laura Gómez',
    phone: '3105550199',
    email: 'laura@example.com',
    status: AppointmentStatus.pending,
    notes: 'Quiere largo medio y forma almendra.',
    recommendationKey: 'aurora-bloom',
    refCount: 2,
    source: AppointmentSource.android,
  );
  addUpcoming(
    slug: 'pedicura-semi',
    startOffset: 3,
    preferredTime: '09:30',
    name: 'Mariana Torres',
    phone: '3154447788',
    email: 'mariana@example.com',
    status: AppointmentStatus.confirmed,
    notes: 'Diseño coral con flores blancas.',
    recommendationKey: 'solar-coral',
    refCount: 0,
  );
  addUpcoming(
    slug: 'manicura-spa',
    startOffset: 1,
    preferredTime: '15:00',
    name: 'Daniela Pérez',
    phone: '3126667788',
    email: 'daniela@example.com',
    status: AppointmentStatus.pending,
    notes: '',
    recommendationKey: null,
    refCount: 0,
  );

  // One completed example in the past.
  final pastDate = addDaysISO(now.date, -6);
  final manicure = svc('manicura-spa');
  appointments.add(Appointment(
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
    status: AppointmentStatus.completed,
    source: AppointmentSource.web,
    recommendationKey: null,
    createdAt: DateTime.now().toUtc().subtract(const Duration(days: 8)).toIso8601String(),
    references: const [],
  ));

  // One demo block to showcase admin blocking (next open day, 16:00–17:00).
  for (var offset = 4; offset < 12; offset++) {
    final date = addDaysISO(now.date, offset);
    final wd = weekdayOfISO(date);
    if (wd >= 1 && wd <= 5) {
      blocks.add(ScheduleBlock(
        id: 'seed-block-1',
        date: date,
        startTime: '16:00',
        endTime: '17:00',
        reason: 'Capacitación del equipo',
      ));
      break;
    }
  }

  return _DemoState(
    seededOn: now.date,
    appointments: appointments,
    blocks: blocks,
    quizSubmissions: const [],
  );
}

/// Offline demo backend: SharedPreferences JSON, same rules and seed data as web.
class DemoBackend implements BookingBackend {
  DemoBackend();

  @override
  String get mode => 'demo';

  _DemoState? _memoryState;
  final Set<void Function()> _listeners = {};
  bool _adminFlag = false;

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<_DemoState> _readState({bool forceSeedIfMissing = true}) async {
    try {
      final prefs = await _prefs;
      final raw = prefs.getString(kDemoStorageKey);
      if (raw != null) {
        final parsed = jsonDecode(raw);
        if (parsed is Map<String, dynamic> &&
            parsed['version'] == kDemoStateVersion &&
            parsed['appointments'] is List) {
          final state = _DemoState.fromJson(parsed);
          final seededOn = state.seededOn;
          // Re-seed if the stored demo data is older than 14 days, so dates never look stale.
          if (seededOn.isNotEmpty && addDaysISO(seededOn, 14).compareTo(bogotaNow().date) >= 0) {
            _memoryState = state;
            return state;
          }
        }
      }
    } catch (_) {
      // Corrupted storage: fall through and reseed.
    }
    if (_memoryState != null && forceSeedIfMissing == false) return _memoryState!;
    final seeded = _seedState();
    await _writeState(seeded, notify: false);
    return seeded;
  }

  Future<void> _writeState(_DemoState state, {bool notify = true}) async {
    _memoryState = state;
    try {
      final prefs = await _prefs;
      await prefs.setString(kDemoStorageKey, jsonEncode(state.toJson()));
    } catch (_) {
      // Storage full/unavailable: state still lives in memory for this session.
    }
    if (notify) _emit();
  }

  void _emit() {
    for (final cb in _listeners.toList()) {
      try {
        cb();
      } catch (_) {
        // listener errors must not break the notifier loop
      }
    }
  }

  void Function() _addListener(void Function() cb) {
    _listeners.add(cb);
    return () => _listeners.remove(cb);
  }

  @override
  Future<List<Service>> listServices() async {
    final list = kSeedServices.where((s) => s.isActive).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return list;
  }

  @override
  Future<List<Slot>> getAvailability(String date, String serviceId) async {
    final service = findSeedService(serviceId);
    if (service == null) return const [];
    final state = await _readState();
    return computeSlots(
      date: date,
      serviceDurationMin: service.durationMin,
      appointments: state.appointments,
      blocks: state.blocks,
      hours: kSeedBusinessHours,
    );
  }

  @override
  Future<List<DayAvailability>> getMonthAvailability(String month, String serviceId) async {
    final service = findSeedService(serviceId);
    if (service == null) return const [];
    final state = await _readState();
    return computeMonthAvailability(
      month,
      serviceDurationMin: service.durationMin,
      appointments: state.appointments,
      blocks: state.blocks,
      hours: kSeedBusinessHours,
    );
  }

  @override
  Future<Appointment> createAppointment(CreateAppointmentInput input) async {
    final state = await _readState();
    final service = findSeedService(input.serviceId);
    if (service == null) throw BackendError('El servicio seleccionado no está disponible.');

    final name = input.customerName.trim();
    final phone = normalizeCoPhone(input.customerPhone);
    final email = input.customerEmail.trim().toLowerCase();
    final notes = input.notes.trim();

    if (name.length < 3 || name.length > 80) {
      throw BackendError('Escribe tu nombre completo (entre 3 y 80 caracteres).');
    }
    if (!RegExp(r'^3\d{9}$').hasMatch(phone)) {
      throw BackendError('Ingresa un número de WhatsApp colombiano de 10 dígitos (empieza por 3).');
    }
    if (email.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      throw BackendError('El correo electrónico no es válido.');
    }
    if (notes.length > 500) throw BackendError('Las notas no pueden superar 500 caracteres.');
    if (input.referenceFiles.length > maxReferenceFiles) {
      throw BackendError('Puedes adjuntar hasta 3 imágenes de referencia.');
    }

    final now = bogotaNow();
    if (input.date.isEmpty || input.date.compareTo(now.date) < 0) {
      throw BackendError('No es posible agendar en una fecha pasada.');
    }
    if (input.date.compareTo(addDaysISO(now.date, kMaxAdvanceDays)) > 0) {
      throw BackendError('Solo puedes agendar con hasta 60 días de anticipación.');
    }

    final slots = computeSlots(
      date: input.date,
      serviceDurationMin: service.durationMin,
      appointments: state.appointments,
      blocks: state.blocks,
      hours: kSeedBusinessHours,
      now: now,
    );
    Slot? slot;
    for (final s in slots) {
      if (s.time == input.startTime) {
        slot = s;
        break;
      }
    }
    if (slot == null) throw BackendError('El horario seleccionado no es válido para este servicio.');
    if (!slot.available) {
      if (slot.reason == SlotReason.booked || slot.reason == SlotReason.blocked) {
        throw BackendError(
          'Ese horario acaba de ocuparse. Actualizamos la disponibilidad para que elijas otro.',
          'conflict',
        );
      }
      if (slot.reason == SlotReason.past) {
        throw BackendError('El horario elegido ya pasó o requiere al menos 1 hora de anticipación.');
      }
      throw BackendError('El horario seleccionado no está disponible.');
    }
    final leadMin = now.minutes + kLeadTimeMin;
    if (input.date == now.date && timeToMinutes(slot.time) < leadMin) {
      throw BackendError('El horario elegido requiere al menos 1 hora de anticipación.');
    }

    // Validate & collect references before writing.
    final refs = <AppointmentReference>[];
    for (final file in input.referenceFiles) {
      final validation = await validateReferenceFile(file);
      if (validation != null) throw BackendError(validation);
      final mime = resolveReferenceMime(file.name, file.mimeType) ?? 'image/jpeg';
      int size = 0;
      try {
        size = await file.length();
      } catch (_) {
        size = 0;
      }
      refs.add(AppointmentReference(
        id: uuidV4(),
        name: file.name,
        path: file.path,
        mimeType: mime,
        sizeBytes: size,
      ));
    }

    // Re-read state after async validation to avoid races with other submissions.
    final fresh = await _readState();
    final freshSlots = computeSlots(
      date: input.date,
      serviceDurationMin: service.durationMin,
      appointments: fresh.appointments,
      blocks: fresh.blocks,
      hours: kSeedBusinessHours,
      now: now,
    );
    Slot? freshSlot;
    for (final s in freshSlots) {
      if (s.time == input.startTime) {
        freshSlot = s;
        break;
      }
    }
    if (freshSlot == null || !freshSlot.available) {
      throw BackendError(
        'Ese horario acaba de ocuparse. Actualizamos la disponibilidad para que elijas otro.',
        'conflict',
      );
    }

    final appointment = Appointment(
      id: uuidV4(),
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
      notes: notes,
      status: AppointmentStatus.pending,
      source: input.source,
      recommendationKey: input.recommendationKey,
      createdAt: DateTime.now().toUtc().toIso8601String(),
      references: refs,
    );
    await _writeState(fresh.copyWith(appointments: [...fresh.appointments, appointment]));
    return appointment;
  }

  Appointment _withCancelFlag(Appointment appointment, [BogotaNow? current]) {
    final now = current ?? bogotaNow();
    final active = appointment.status == AppointmentStatus.pending || appointment.status == AppointmentStatus.confirmed;
    var canCancel = false;
    if (active) {
      if (appointment.date.compareTo(now.date) > 0) {
        canCancel = true;
      } else if (appointment.date == now.date) {
        canCancel = timeToMinutes(appointment.startTime) >= now.minutes + kCancelWindowMin;
      }
    }
    return appointment.copyWith(canCancel: canCancel);
  }

  @override
  Future<List<Appointment>> lookupAppointments(String phone) async {
    final digits = normalizeCoPhone(phone);
    if (!RegExp(r'^3\d{9}$').hasMatch(digits)) return const [];
    final state = await _readState();
    final now = bogotaNow();
    final list = state.appointments.where((a) => a.customerPhone == digits).map((a) => _withCancelFlag(a, now)).toList()
      ..sort((a, b) => '${b.date}${b.startTime}'.compareTo('${a.date}${a.startTime}'));
    return list;
  }

  @override
  Future<Appointment> cancelAppointment(String id, String phone) async {
    final digits = normalizeCoPhone(phone);
    final state = await _readState();
    final index = state.appointments.indexWhere((a) => a.id == id && a.customerPhone == digits);
    if (index < 0) throw BackendError('No encontramos una cita con esos datos.');
    final current = _withCancelFlag(state.appointments[index]);
    if (current.status != AppointmentStatus.pending && current.status != AppointmentStatus.confirmed) {
      throw BackendError('Esta cita ya no se puede cancelar.');
    }
    if (!current.canCancel) {
      throw BackendError(
        'Solo puedes cancelar con al menos 2 horas de anticipación. Escríbenos por WhatsApp.',
      );
    }
    final updated = current.copyWith(status: AppointmentStatus.cancelled, canCancel: false);
    final appointments = [...state.appointments];
    appointments[index] = updated;
    await _writeState(state.copyWith(appointments: appointments));
    return updated;
  }

  @override
  Future<void> saveQuizSubmission(
    Map<String, String> answers,
    List<String> resultKeys,
    String topKey,
    String source,
  ) async {
    final state = await _readState();
    final submissions = [
      ...state.quizSubmissions,
      {
        'id': uuidV4(),
        'answers': answers,
        'resultKeys': resultKeys,
        'topKey': topKey,
        'source': source,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      },
    ];
    final trimmed = submissions.length > 30 ? submissions.sublist(submissions.length - 30) : submissions;
    await _writeState(state.copyWith(quizSubmissions: trimmed), notify: false);
  }

  @override
  void Function() subscribeAvailability(void Function() callback) => _addListener(callback);

  @override
  void Function() adminSubscribe(void Function() callback) => _addListener(callback);

  @override
  Future<void> adminSignIn(AdminCredentials credentials) async {
    if ((credentials.passcode ?? '').trim() != Site.demoAdminPasscode) {
      throw BackendError('Código de acceso incorrecto. En modo demo usa: ${Site.demoAdminPasscode}');
    }
    _adminFlag = true;
  }

  @override
  Future<void> adminSignOut() async {
    _adminFlag = false;
  }

  @override
  Future<bool> adminHasSession() async => _adminFlag;

  @override
  Future<List<Appointment>> adminListAppointments(String from, String to) async {
    final state = await _readState();
    final list = state.appointments.where((a) => a.date.compareTo(from) >= 0 && a.date.compareTo(to) <= 0).toList()
      ..sort((a, b) => '${a.date}${a.startTime}'.compareTo('${b.date}${b.startTime}'));
    return list
        .map((a) => a.copyWith(references: a.references.map((r) => AppointmentReference.fromJson(r.toJson())).toList()))
        .toList();
  }

  @override
  Future<Appointment> adminUpdateStatus(String id, AppointmentStatus status) async {
    final state = await _readState();
    final index = state.appointments.indexWhere((a) => a.id == id);
    if (index < 0) throw BackendError('La cita ya no existe.');
    final updated = state.appointments[index].copyWith(status: status);
    final appointments = [...state.appointments];
    appointments[index] = updated;
    await _writeState(state.copyWith(appointments: appointments));
    return updated;
  }

  @override
  Future<List<ScheduleBlock>> adminListBlocks(String from, String to) async {
    final state = await _readState();
    return state.blocks.where((b) => b.date.compareTo(from) >= 0 && b.date.compareTo(to) <= 0).toList()
      ..sort((a, b) => '${a.date}${a.startTime}'.compareTo('${b.date}${b.startTime}'));
  }

  @override
  Future<ScheduleBlock> adminAddBlock(NewBlockInput input) async {
    final date = input.date;
    final startTime = input.startTime.length >= 5 ? input.startTime.substring(0, 5) : input.startTime;
    final endTime = input.endTime.length >= 5 ? input.endTime.substring(0, 5) : input.endTime;
    final trimmedReason = input.reason.trim();
    final reason = trimmedReason.isEmpty ? 'Bloqueo manual' : trimmedReason;
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) throw BackendError('Selecciona una fecha válida.');
    if (!RegExp(r'^\d{2}:\d{2}$').hasMatch(startTime) || !RegExp(r'^\d{2}:\d{2}$').hasMatch(endTime)) {
      throw BackendError('Selecciona hora de inicio y fin.');
    }
    if (timeToMinutes(endTime) <= timeToMinutes(startTime)) {
      throw BackendError('La hora de fin debe ser mayor que la hora de inicio.');
    }
    if (reason.length > 120) throw BackendError('El motivo no puede superar 120 caracteres.');
    final block = ScheduleBlock(id: uuidV4(), date: date, startTime: startTime, endTime: endTime, reason: reason);
    final state = await _readState();
    await _writeState(state.copyWith(blocks: [...state.blocks, block]));
    return block;
  }

  @override
  Future<void> adminDeleteBlock(String id) async {
    final state = await _readState();
    final blocks = state.blocks.where((b) => b.id != id).toList();
    if (blocks.length == state.blocks.length) return;
    await _writeState(state.copyWith(blocks: blocks));
  }
}
