import 'dart:convert';
import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/format.dart';
import '../data/schedule.dart';
import 'backend.dart';
import 'models.dart';

const String _bucket = 'appointment-references';
final RegExp _uuidRe = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', caseSensitive: false);

const String _adminSelect = 'id, service_id, appointment_date, start_time, end_time, status, customer_name, '
    'customer_phone, customer_email, notes, source, recommendation_key, created_at, '
    'service:services(id, slug, name, category, duration_min, price_cop, icon), '
    'references:appointment_references(id, storage_path, file_name, mime_type, size_bytes)';

Map<String, dynamic> _asMap(dynamic value) => Map<String, dynamic>.from(value as Map);

List<Map<String, dynamic>> _asList(dynamic value) =>
    ((value as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

String _hhmm(dynamic raw) {
  final s = '${raw ?? ''}';
  return s.length >= 5 ? s.substring(0, 5) : s;
}

/// Maps Postgrest / Auth / Storage / network errors to friendly Spanish
/// [BackendError]s, mirroring the web `sbError` helper.
BackendError sbError(Object error, [String fallback = 'No pudimos completar la operación. Intenta de nuevo.']) {
  String? code;
  var raw = '';
  if (error is PostgrestException) {
    code = error.code;
    raw = '${error.message} ${error.details ?? ''} ${error.hint ?? ''}'.trim();
  } else if (error is AuthException) {
    raw = '${error.message} ${error.code ?? ''}'.trim();
  } else if (error is StorageException) {
    raw = '${error.message} ${error.error ?? ''}'.trim();
  } else if (error is BackendError) {
    return error;
  } else {
    raw = error.toString();
  }

  if (code == '23P01' || RegExp(r'reservado|bloqueo|ocupad|conflicting key|exclusion', caseSensitive: false).hasMatch(raw)) {
    return BackendError(
      'Ese horario acaba de ocuparse. Actualizamos la disponibilidad para que elijas otro.',
      'conflict',
    );
  }
  if (code == '42501' || RegExp(r'row-level security|permission denied|permiso|jwt|not authorized', caseSensitive: false).hasMatch(raw)) {
    return BackendError('No tienes permisos para realizar esta acción.', 'forbidden');
  }
  if ((code == '22023' || code == 'P0001') && raw.isNotEmpty) {
    return BackendError(raw, 'validation');
  }
  if (RegExp(r'failed to fetch|network|socket|connection|host lookup|clientexception|timed out|errno', caseSensitive: false)
      .hasMatch(raw)) {
    return BackendError('No hay conexión con el servidor. Revisa tu internet e intenta de nuevo.', 'network');
  }
  if (error is StorageException) {
    return BackendError(
      raw.length < 180 && raw.isNotEmpty ? raw : 'No pudimos subir una de las imágenes de referencia. Intenta de nuevo.',
      'storage',
    );
  }
  return BackendError(raw.isNotEmpty && raw.length < 180 ? raw : fallback, code);
}

/// Cloud backend: Supabase RPCs, Storage, Auth and Realtime, mirroring
/// `apps/web/src/lib/supabaseBackend.ts` and `docs/API_CONTRACT.md`.
class SupabaseBackend implements BookingBackend {
  SupabaseBackend(this.client);

  final SupabaseClient client;

  @override
  String get mode => 'supabase';

  // ---------------------------------------------------------------- catalog
  @override
  Future<List<Service>> listServices() async {
    try {
      final data = await client.from('services').select('*').eq('is_active', true).order('sort_order', ascending: true);
      return _asList(data).map(Service.fromJson).toList();
    } catch (error) {
      throw sbError(error);
    }
  }

  // ----------------------------------------------------------- availability
  @override
  Future<List<Slot>> getAvailability(String date, String serviceId) async {
    if (!_uuidRe.hasMatch(serviceId)) return const [];
    try {
      final data = await client.rpc('get_availability', params: {'p_date': date, 'p_service_id': serviceId});
      return _asList(data).map((row) {
        final reasonName = '${row['reason'] ?? 'available'}';
        return Slot(
          time: _hhmm(row['slot_time']),
          endTime: _hhmm(row['end_time']),
          available: row['available'] == true,
          reason: SlotReason.values.firstWhere((r) => r.name == reasonName, orElse: () => SlotReason.available),
        );
      }).toList();
    } catch (error) {
      throw sbError(error);
    }
  }

  @override
  Future<List<DayAvailability>> getMonthAvailability(String month, String serviceId) async {
    if (!_uuidRe.hasMatch(serviceId)) return const [];
    try {
      final data = await client.rpc('get_month_availability', params: {'p_month': month, 'p_service_id': serviceId});
      return _asList(data)
          .map((row) => DayAvailability(date: '${row['day']}', availableCount: (row['available_count'] ?? 0) as int))
          .toList();
    } catch (error) {
      throw sbError(error);
    }
  }

  // ---------------------------------------------------------------- booking
  Future<String> _uploadReference(XFile file) async {
    final validation = await validateReferenceFile(file);
    if (validation != null) throw BackendError(validation);
    final mime = resolveReferenceMime(file.name, file.mimeType) ?? 'image/jpeg';
    final ext = mime == 'image/png' ? 'png' : (mime == 'image/webp' ? 'webp' : 'jpg');
    final path = 'references/${bogotaNow().date}/${uuidV4()}.$ext';
    try {
      await client.storage.from(_bucket).upload(
            path,
            File(file.path),
            fileOptions: FileOptions(contentType: mime, upsert: false),
          );
      return path;
    } catch (error) {
      throw sbError(error, 'No pudimos subir una de las imágenes de referencia. Intenta de nuevo.');
    }
  }

  @override
  Future<Appointment> createAppointment(CreateAppointmentInput input) async {
    final name = input.customerName.trim();
    final phone = normalizeCoPhone(input.customerPhone);
    final email = input.customerEmail.trim().toLowerCase();
    final notes = input.notes.trim();
    final now = bogotaNow();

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
    if (input.date.isEmpty || input.date.compareTo(now.date) < 0) {
      throw BackendError('No es posible agendar en una fecha pasada.');
    }
    if (input.date.compareTo(addDaysISO(now.date, kMaxAdvanceDays)) > 0) {
      throw BackendError('Solo puedes agendar con hasta 60 días de anticipación.');
    }
    if (!_uuidRe.hasMatch(input.serviceId)) throw BackendError('El servicio seleccionado no está disponible.');
    if (input.date == now.date && timeToMinutes(input.startTime) < now.minutes + kLeadTimeMin) {
      throw BackendError('El horario elegido requiere al menos 1 hora de anticipación.');
    }

    final paths = <String>[];
    for (final file in input.referenceFiles) {
      paths.add(await _uploadReference(file));
    }

    try {
      final data = await client.rpc('create_appointment', params: {
        'p_service_id': input.serviceId,
        'p_date': input.date,
        'p_start_time': input.startTime,
        'p_customer_name': name,
        'p_customer_phone': phone,
        'p_customer_email': email.isEmpty ? null : email,
        'p_notes': notes,
        'p_reference_paths': paths,
        'p_source': 'android',
        'p_recommendation_key': input.recommendationKey,
      });
      return _mapRpcAppointment(_normalizeJson(data));
    } catch (error) {
      throw sbError(error);
    }
  }

  dynamic _normalizeJson(dynamic data) {
    if (data is String) {
      try {
        return jsonDecode(data);
      } catch (_) {
        return data;
      }
    }
    return data;
  }

  Map<String, dynamic> _serviceInfo(dynamic raw) {
    if (raw is! Map) {
      return {'serviceSlug': '', 'serviceName': 'Servicio', 'servicePriceCop': 0, 'serviceDurationMin': 60};
    }
    final m = _asMap(raw);
    return {
      'serviceSlug': '${m['slug'] ?? ''}',
      'serviceName': '${m['name'] ?? 'Servicio'}',
      'servicePriceCop': (m['price_cop'] ?? 0) as int,
      'serviceDurationMin': (m['duration_min'] ?? 60) as int,
    };
  }

  Appointment _mapRpcAppointment(dynamic rawData) {
    final raw = _asMap(rawData);
    final svc = _serviceInfo(raw['service']);
    final refs = _asList(raw['references']).map((r) {
      return AppointmentReference(
        id: '${r['id']}',
        name: '${r['file_name'] ?? 'referencia'}',
        path: r['storage_path'] as String?,
        mimeType: r['mime_type'] as String?,
        sizeBytes: r['size_bytes'] as int?,
      );
    }).toList();
    return Appointment(
      id: '${raw['id']}',
      serviceId: '${raw['service_id']}',
      serviceSlug: svc['serviceSlug'] as String,
      serviceName: svc['serviceName'] as String,
      servicePriceCop: svc['servicePriceCop'] as int,
      serviceDurationMin: svc['serviceDurationMin'] as int,
      date: '${raw['appointment_date']}',
      startTime: _hhmm(raw['start_time']),
      endTime: _hhmm(raw['end_time']),
      customerName: '${raw['customer_name'] ?? ''}',
      customerPhone: '${raw['customer_phone'] ?? ''}',
      customerEmail: '${raw['customer_email'] ?? ''}',
      notes: '${raw['notes'] ?? ''}',
      status: AppointmentStatusX.fromWire(raw['status'] as String?),
      source: AppointmentSourceX.fromWire(raw['source'] as String?),
      recommendationKey: raw['recommendation_key'] as String?,
      createdAt: '${raw['created_at'] ?? ''}',
      references: refs,
      canCancel: raw['can_cancel'] == true,
    );
  }

  @override
  Future<List<Appointment>> lookupAppointments(String phone) async {
    final digits = normalizeCoPhone(phone);
    if (!RegExp(r'^3\d{9}$').hasMatch(digits)) return const [];
    try {
      final data = await client.rpc('lookup_appointments', params: {'p_phone': digits});
      return _asList(_normalizeJson(data)).map(_mapRpcAppointment).toList();
    } catch (error) {
      throw sbError(error);
    }
  }

  @override
  Future<Appointment> cancelAppointment(String id, String phone) async {
    final digits = normalizeCoPhone(phone);
    try {
      final data = await client.rpc('cancel_appointment', params: {'p_id': id, 'p_phone': digits});
      return _mapRpcAppointment(_normalizeJson(data));
    } catch (error) {
      throw sbError(error);
    }
  }

  @override
  Future<void> saveQuizSubmission(
    Map<String, String> answers,
    List<String> resultKeys,
    String topKey,
    String source,
  ) async {
    try {
      await client.rpc('save_quiz_submission', params: {
        'p_answers': answers,
        'p_result_keys': resultKeys,
        'p_top_key': topKey,
        'p_source': source == 'android' ? 'android' : 'web',
      });
    } catch (error) {
      throw sbError(error);
    }
  }

  // --------------------------------------------------------------- realtime
  @override
  void Function() subscribeAvailability(void Function() callback) {
    final channel = client
        .channel('ladysspa-availability-${uuidV4().substring(0, 8)}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'calendar_occupancy',
          callback: (_) => callback(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'schedule_blocks',
          callback: (_) => callback(),
        )
        .subscribe();
    return () {
      client.removeChannel(channel);
    };
  }

  @override
  void Function() adminSubscribe(void Function() callback) => subscribeAvailability(callback);

  // ------------------------------------------------------------------ admin
  @override
  Future<void> adminSignIn(AdminCredentials credentials) async {
    final email = (credentials.email ?? '').trim();
    final password = credentials.password ?? '';
    if (email.isEmpty || password.isEmpty) throw BackendError('Ingresa tu correo y contraseña.');
    final AuthResponse res;
    try {
      res = await client.auth.signInWithPassword(email: email, password: password);
    } catch (error) {
      final msg = error is AuthException ? error.message : error.toString();
      if (RegExp(r'invalid login credentials', caseSensitive: false).hasMatch(msg)) {
        throw BackendError('Correo o contraseña incorrectos.');
      }
      throw sbError(error, 'No pudimos iniciar sesión. Intenta de nuevo.');
    }
    final userId = res.user?.id;
    if (userId == null) throw BackendError('No pudimos validar tu sesión.');
    try {
      final profile = await client.from('profiles').select('role').eq('id', userId).maybeSingle();
      if (profile == null || profile['role'] != 'admin') {
        await client.auth.signOut();
        throw BackendError('Esta cuenta no tiene permisos de administradora.');
      }
    } catch (error) {
      if (error is BackendError) rethrow;
      await client.auth.signOut();
      throw BackendError('No pudimos validar tu sesión.');
    }
  }

  @override
  Future<void> adminSignOut() async {
    try {
      await client.auth.signOut();
    } catch (error) {
      throw sbError(error, 'No pudimos cerrar la sesión.');
    }
  }

  @override
  Future<bool> adminHasSession() async {
    try {
      final session = client.auth.currentSession;
      final userId = session?.user.id;
      if (userId == null) return false;
      final profile = await client.from('profiles').select('role').eq('id', userId).maybeSingle();
      return profile != null && profile['role'] == 'admin';
    } catch (_) {
      return false;
    }
  }

  Appointment _mapAdminRow(Map<String, dynamic> row) {
    final svc = _serviceInfo(row['service']);
    final refs = _asList(row['references']).map((r) {
      return AppointmentReference(
        id: '${r['id']}',
        name: '${r['file_name'] ?? 'referencia'}',
        path: '${r['storage_path'] ?? ''}',
        mimeType: r['mime_type'] as String?,
        sizeBytes: r['size_bytes'] as int?,
      );
    }).toList();
    return Appointment(
      id: '${row['id']}',
      serviceId: '${row['service_id']}',
      serviceSlug: svc['serviceSlug'] as String,
      serviceName: svc['serviceName'] as String,
      servicePriceCop: svc['servicePriceCop'] as int,
      serviceDurationMin: svc['serviceDurationMin'] as int,
      date: '${row['appointment_date']}',
      startTime: _hhmm(row['start_time']),
      endTime: _hhmm(row['end_time']),
      customerName: '${row['customer_name'] ?? ''}',
      customerPhone: '${row['customer_phone'] ?? ''}',
      customerEmail: '${row['customer_email'] ?? ''}',
      notes: '${row['notes'] ?? ''}',
      status: AppointmentStatusX.fromWire(row['status'] as String?),
      source: AppointmentSourceX.fromWire(row['source'] as String?),
      recommendationKey: row['recommendation_key'] as String?,
      createdAt: '${row['created_at'] ?? ''}',
      references: refs,
    );
  }

  Future<Map<String, String>> _signReferences(List<AppointmentReference> references) async {
    final paths = references.map((r) => r.path).whereType<String>().where((p) => p.isNotEmpty).toSet().toList();
    if (paths.isEmpty) return const {};
    try {
      final results = await client.storage.from(_bucket).createSignedUrlsResult(paths, 3600);
      final map = <String, String>{};
      for (final r in results) {
        if (r is SignedUrlSuccess) map[r.path] = r.signedUrl;
      }
      return map;
    } catch (_) {
      return const {};
    }
  }

  @override
  Future<List<Appointment>> adminListAppointments(String from, String to) async {
    try {
      final data = await client
          .from('appointments')
          .select(_adminSelect)
          .gte('appointment_date', from)
          .lte('appointment_date', to)
          .order('appointment_date', ascending: true)
          .order('start_time', ascending: true);
      final mapped = _asList(data).map(_mapAdminRow).toList();
      final allRefs = mapped.expand((a) => a.references).toList();
      final urls = await _signReferences(allRefs);
      return mapped
          .map((a) => a.copyWith(
                references: a.references
                    .map((r) => r.path != null && urls[r.path] != null ? r.copyWith(url: urls[r.path]) : r)
                    .toList(),
              ))
          .toList();
    } catch (error) {
      throw sbError(error);
    }
  }

  @override
  Future<Appointment> adminUpdateStatus(String id, AppointmentStatus status) async {
    try {
      final data = await client
          .from('appointments')
          .update({
            'status': status.wire,
            // Lets the DB enqueue trigger choose "cancelada por la manicurista"
            // vs "cancelada por el cliente"; cleared for any other status.
            'cancelled_by': status == AppointmentStatus.cancelled ? 'admin' : null,
          })
          .eq('id', id)
          .select(_adminSelect)
          .single();
      return _mapAdminRow(_asMap(data));
    } catch (error) {
      throw sbError(error, 'No pudimos actualizar el estado de la cita.');
    }
  }

  @override
  Future<List<ScheduleBlock>> adminListBlocks(String from, String to) async {
    try {
      final data = await client
          .from('schedule_blocks')
          .select('id, block_date, start_time, end_time, reason')
          .gte('block_date', from)
          .lte('block_date', to)
          .order('block_date', ascending: true)
          .order('start_time', ascending: true);
      return _asList(data)
          .map((row) => ScheduleBlock(
                id: '${row['id']}',
                date: '${row['block_date']}',
                startTime: _hhmm(row['start_time']),
                endTime: _hhmm(row['end_time']),
                reason: '${row['reason'] ?? 'Bloqueo manual'}',
              ))
          .toList();
    } catch (error) {
      throw sbError(error);
    }
  }

  @override
  Future<ScheduleBlock> adminAddBlock(NewBlockInput input) async {
    final startTime = _hhmm(input.startTime);
    final endTime = _hhmm(input.endTime);
    final trimmed = input.reason.trim();
    final reason = trimmed.isEmpty ? 'Bloqueo manual' : trimmed;
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(input.date)) throw BackendError('Selecciona una fecha válida.');
    if (!RegExp(r'^\d{2}:\d{2}$').hasMatch(startTime) || !RegExp(r'^\d{2}:\d{2}$').hasMatch(endTime)) {
      throw BackendError('Selecciona hora de inicio y fin.');
    }
    if (timeToMinutes(endTime) <= timeToMinutes(startTime)) {
      throw BackendError('La hora de fin debe ser mayor que la hora de inicio.');
    }
    if (reason.length > 120) throw BackendError('El motivo no puede superar 120 caracteres.');
    try {
      final data = await client
          .from('schedule_blocks')
          .insert({
            'block_date': input.date,
            'start_time': startTime,
            'end_time': endTime,
            'reason': reason,
            'created_by': client.auth.currentUser?.id,
          })
          .select('id, block_date, start_time, end_time, reason')
          .single();
      final row = _asMap(data);
      return ScheduleBlock(
        id: '${row['id']}',
        date: '${row['block_date']}',
        startTime: _hhmm(row['start_time']),
        endTime: _hhmm(row['end_time']),
        reason: '${row['reason'] ?? reason}',
      );
    } catch (error) {
      throw sbError(error, 'No pudimos crear el bloqueo.');
    }
  }

  @override
  Future<void> adminDeleteBlock(String id) async {
    try {
      await client.from('schedule_blocks').delete().eq('id', id);
    } catch (error) {
      throw sbError(error, 'No pudimos eliminar el bloqueo.');
    }
  }
}
