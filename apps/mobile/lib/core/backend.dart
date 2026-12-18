import 'dart:math';

import 'package:image_picker/image_picker.dart';

import '../data/format.dart';
import '../data/site.dart';
import 'models.dart';

/// Error with a friendly Spanish message. [code] mirrors the web backend
/// (`conflict`, `forbidden`, `network`, `validation`, ...).
class BackendError implements Exception {
  BackendError(this.message, [this.code]);
  final String message;
  final String? code;

  bool get isConflict => code == 'conflict';

  @override
  String toString() => message;
}

String errorMessage(Object error, [String fallback = 'No pudimos completar la operación. Intenta de nuevo.']) {
  if (error is BackendError) return error.message;
  return fallback;
}

bool isConflictError(Object error) => error is BackendError && error.code == 'conflict';

const int maxReferenceFiles = 3;
const int maxReferenceBytes = 5 * 1024 * 1024;
const List<String> acceptedImageTypes = ['image/jpeg', 'image/png', 'image/webp'];

/// Resolves a supported MIME type from metadata + file extension, or null.
String? resolveReferenceMime(String name, String? mimeType) {
  final mime = (mimeType ?? '').trim().toLowerCase();
  if (mime.isNotEmpty) {
    return acceptedImageTypes.contains(mime) ? mime : null;
  }
  final lower = name.toLowerCase();
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  return null;
}

/// Pure validation matching `validateReferenceFile` on the web.
String? validateReferenceMeta({required String name, String? mimeType, required int sizeBytes}) {
  final mime = resolveReferenceMime(name, mimeType);
  if (mime == null) return '$name: usa una imagen JPG, PNG o WebP.';
  if (sizeBytes > maxReferenceBytes) return '$name: supera el límite de 5 MB.';
  return null;
}

Future<String?> validateReferenceFile(XFile file) async {
  int size;
  try {
    size = await file.length();
  } catch (_) {
    return '${file.name}: no pudimos leer la imagen.';
  }
  return validateReferenceMeta(name: file.name, mimeType: file.mimeType, sizeBytes: size);
}

final Random _rng = _makeRng();

Random _makeRng() {
  try {
    return Random.secure();
  } catch (_) {
    return Random();
  }
}

/// Lightweight v4 UUID generator (no extra packages).
String uuidV4() {
  final bytes = List<int>.generate(16, (_) => _rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String hex(int b) => b.toRadixString(16).padLeft(2, '0');
  final h = bytes.map(hex).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// Contract shared by DemoBackend (local) and SupabaseBackend (cloud).
/// Mirrors `docs/API_CONTRACT.md` §7 and `apps/web/src/lib/backend.ts`.
abstract class BookingBackend {
  String get mode; // 'demo' | 'supabase'

  Future<List<Service>> listServices();
  Future<List<Slot>> getAvailability(String date, String serviceId);
  Future<List<DayAvailability>> getMonthAvailability(String month, String serviceId);
  Future<Appointment> createAppointment(CreateAppointmentInput input);
  Future<List<Appointment>> lookupAppointments(String phone);
  Future<Appointment> cancelAppointment(String id, String phone);
  Future<void> saveQuizSubmission(
    Map<String, String> answers,
    List<String> resultKeys,
    String topKey,
    String source,
  );

  /// Returns an unsubscribe callback.
  void Function() subscribeAvailability(void Function() callback);

  Future<void> adminSignIn(AdminCredentials credentials);
  Future<void> adminSignOut();
  Future<bool> adminHasSession();
  Future<List<Appointment>> adminListAppointments(String from, String to);
  Future<Appointment> adminUpdateStatus(String id, AppointmentStatus status);
  Future<List<ScheduleBlock>> adminListBlocks(String from, String to);
  Future<ScheduleBlock> adminAddBlock(NewBlockInput input);
  Future<void> adminDeleteBlock(String id);
  void Function() adminSubscribe(void Function() callback);
}

/// Shared input validators used by both backends and the booking form.
String? coPhoneError(String raw) {
  final digits = normalizeCoPhone(raw);
  if (digits.isEmpty) return 'Ingresa tu número de WhatsApp.';
  if (!RegExp(r'^3\d{9}$').hasMatch(digits)) {
    return 'Escribe un celular colombiano de 10 dígitos (empieza por 3).';
  }
  return null;
}

String? emailError(String email) {
  final value = email.trim();
  if (value.isEmpty) return null;
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
    return 'Revisa tu correo electrónico (ejemplo: nombre@correo.com).';
  }
  return null;
}

/// Demo mode hint shown in the UI (fictional data).
const String kDemoAdminPasscode = Site.demoAdminPasscode;
const String kDemoLookupPhone = Site.demoLookupPhone;
