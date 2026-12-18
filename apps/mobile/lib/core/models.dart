import 'package:image_picker/image_picker.dart';

// ---------------------------------------------------------------------------
// Catalog
// ---------------------------------------------------------------------------
class Service {
  const Service({
    required this.id,
    required this.slug,
    required this.name,
    required this.description,
    required this.category,
    required this.durationMin,
    required this.priceCop,
    required this.icon,
    required this.sortOrder,
    this.isActive = true,
  });

  final String id;
  final String slug;
  final String name;
  final String description;
  final String category; // manos | pies | combo | cejas
  final int durationMin;
  final int priceCop;
  final String icon;
  final int sortOrder;
  final bool isActive;

  factory Service.fromJson(Map<String, dynamic> json) => Service(
        id: '${json['id']}',
        slug: '${json['slug']}',
        name: '${json['name']}',
        description: '${json['description'] ?? ''}',
        category: '${json['category'] ?? 'manos'}',
        durationMin: (json['duration_min'] ?? json['durationMin'] ?? 60) as int,
        priceCop: (json['price_cop'] ?? json['priceCop'] ?? 0) as int,
        icon: '${json['icon'] ?? 'sparkles'}',
        sortOrder: (json['sort_order'] ?? json['sortOrder'] ?? 0) as int,
        isActive: (json['is_active'] ?? json['isActive'] ?? true) as bool,
      );
}

class BusinessHour {
  const BusinessHour(this.weekday, this.startTime, this.endTime);
  final int weekday; // 0 = Sunday ... 6 = Saturday
  final String startTime; // HH:MM
  final String endTime; // HH:MM
}

// ---------------------------------------------------------------------------
// Availability
// ---------------------------------------------------------------------------
enum SlotReason { available, booked, blocked, past, horizon }

class Slot {
  const Slot({required this.time, required this.endTime, required this.available, required this.reason});
  final String time;
  final String endTime;
  final bool available;
  final SlotReason reason;
}

class DayAvailability {
  const DayAvailability({required this.date, required this.availableCount});
  final String date;
  final int availableCount;
}

// ---------------------------------------------------------------------------
// Appointments
// ---------------------------------------------------------------------------
enum AppointmentStatus { pending, confirmed, completed, cancelled, noShow }

extension AppointmentStatusX on AppointmentStatus {
  String get wire => this == AppointmentStatus.noShow ? 'no_show' : name;

  static AppointmentStatus fromWire(String? value) {
    switch (value) {
      case 'confirmed':
        return AppointmentStatus.confirmed;
      case 'completed':
        return AppointmentStatus.completed;
      case 'cancelled':
        return AppointmentStatus.cancelled;
      case 'no_show':
        return AppointmentStatus.noShow;
      case 'pending':
      default:
        return AppointmentStatus.pending;
    }
  }
}

enum AppointmentSource { web, android, admin }

extension AppointmentSourceX on AppointmentSource {
  static AppointmentSource fromWire(String? value) {
    switch (value) {
      case 'android':
        return AppointmentSource.android;
      case 'admin':
        return AppointmentSource.admin;
      case 'web':
      default:
        return AppointmentSource.web;
    }
  }
}

class AppointmentReference {
  const AppointmentReference({
    required this.id,
    required this.name,
    this.path,
    this.url,
    this.mimeType,
    this.sizeBytes,
  });

  final String id;
  final String name;

  /// Storage path (Supabase) or local file path (demo / image_picker).
  final String? path;

  /// Signed URL (Supabase admin) when available.
  final String? url;
  final String? mimeType;
  final int? sizeBytes;

  factory AppointmentReference.fromJson(Map<String, dynamic> json) => AppointmentReference(
        id: '${json['id']}',
        name: '${json['name'] ?? 'referencia'}',
        path: json['path'] as String?,
        url: json['url'] as String?,
        mimeType: json['mimeType'] as String?,
        sizeBytes: json['sizeBytes'] as int?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (path != null) 'path': path,
        if (url != null) 'url': url,
        if (mimeType != null) 'mimeType': mimeType,
        if (sizeBytes != null) 'sizeBytes': sizeBytes,
      };

  AppointmentReference copyWith({String? url}) => AppointmentReference(
        id: id,
        name: name,
        path: path,
        url: url ?? this.url,
        mimeType: mimeType,
        sizeBytes: sizeBytes,
      );
}

class Appointment {
  const Appointment({
    required this.id,
    required this.serviceId,
    this.serviceSlug = '',
    required this.serviceName,
    required this.servicePriceCop,
    required this.serviceDurationMin,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.customerName,
    required this.customerPhone,
    required this.customerEmail,
    required this.notes,
    required this.status,
    required this.source,
    this.recommendationKey,
    required this.createdAt,
    this.references = const [],
    this.canCancel = false,
  });

  final String id;
  final String serviceId;
  final String serviceSlug;
  final String serviceName;
  final int servicePriceCop;
  final int serviceDurationMin;
  final String date;
  final String startTime;
  final String endTime;
  final String customerName;
  final String customerPhone;
  final String customerEmail;
  final String notes;
  final AppointmentStatus status;
  final AppointmentSource source;
  final String? recommendationKey;
  final String createdAt;
  final List<AppointmentReference> references;
  final bool canCancel;

  bool get isActive => status == AppointmentStatus.pending || status == AppointmentStatus.confirmed;

  Appointment copyWith({
    AppointmentStatus? status,
    bool? canCancel,
    List<AppointmentReference>? references,
  }) =>
      Appointment(
        id: id,
        serviceId: serviceId,
        serviceSlug: serviceSlug,
        serviceName: serviceName,
        servicePriceCop: servicePriceCop,
        serviceDurationMin: serviceDurationMin,
        date: date,
        startTime: startTime,
        endTime: endTime,
        customerName: customerName,
        customerPhone: customerPhone,
        customerEmail: customerEmail,
        notes: notes,
        status: status ?? this.status,
        source: source,
        recommendationKey: recommendationKey,
        createdAt: createdAt,
        references: references ?? this.references,
        canCancel: canCancel ?? this.canCancel,
      );

  factory Appointment.fromJson(Map<String, dynamic> json) => Appointment(
        id: '${json['id']}',
        serviceId: '${json['serviceId']}',
        serviceSlug: '${json['serviceSlug'] ?? ''}',
        serviceName: '${json['serviceName']}',
        servicePriceCop: (json['servicePriceCop'] ?? 0) as int,
        serviceDurationMin: (json['serviceDurationMin'] ?? 60) as int,
        date: '${json['date']}',
        startTime: '${json['startTime']}',
        endTime: '${json['endTime']}',
        customerName: '${json['customerName']}',
        customerPhone: '${json['customerPhone']}',
        customerEmail: '${json['customerEmail'] ?? ''}',
        notes: '${json['notes'] ?? ''}',
        status: AppointmentStatusX.fromWire(json['status'] as String?),
        source: AppointmentSourceX.fromWire(json['source'] as String?),
        recommendationKey: json['recommendationKey'] as String?,
        createdAt: '${json['createdAt']}',
        references: ((json['references'] as List?) ?? const [])
            .map((e) => AppointmentReference.fromJson(e as Map<String, dynamic>))
            .toList(),
        canCancel: (json['canCancel'] ?? false) as bool,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'serviceId': serviceId,
        'serviceSlug': serviceSlug,
        'serviceName': serviceName,
        'servicePriceCop': servicePriceCop,
        'serviceDurationMin': serviceDurationMin,
        'date': date,
        'startTime': startTime,
        'endTime': endTime,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'customerEmail': customerEmail,
        'notes': notes,
        'status': status.wire,
        'source': source.name,
        'recommendationKey': recommendationKey,
        'createdAt': createdAt,
        'references': references.map((r) => r.toJson()).toList(),
        'canCancel': canCancel,
      };
}

class ScheduleBlock {
  const ScheduleBlock({
    required this.id,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.reason,
  });

  final String id;
  final String date;
  final String startTime;
  final String endTime;
  final String reason;

  factory ScheduleBlock.fromJson(Map<String, dynamic> json) => ScheduleBlock(
        id: '${json['id']}',
        date: '${json['date']}',
        startTime: '${json['startTime']}',
        endTime: '${json['endTime']}',
        reason: '${json['reason'] ?? 'Bloqueo manual'}',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'startTime': startTime,
        'endTime': endTime,
        'reason': reason,
      };
}

class NewBlockInput {
  const NewBlockInput({required this.date, required this.startTime, required this.endTime, required this.reason});
  final String date;
  final String startTime;
  final String endTime;
  final String reason;
}

class CreateAppointmentInput {
  const CreateAppointmentInput({
    required this.serviceId,
    required this.date,
    required this.startTime,
    required this.customerName,
    required this.customerPhone,
    required this.customerEmail,
    required this.notes,
    this.recommendationKey,
    this.source = AppointmentSource.android,
    this.referenceFiles = const <XFile>[],
  });

  final String serviceId;
  final String date;
  final String startTime;
  final String customerName;
  final String customerPhone;
  final String customerEmail;
  final String notes;
  final String? recommendationKey;
  final AppointmentSource source;
  final List<XFile> referenceFiles;
}

class AdminCredentials {
  const AdminCredentials({this.passcode, this.email, this.password});
  final String? passcode;
  final String? email;
  final String? password;
}
