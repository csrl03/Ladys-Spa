import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../app.dart';
import '../../core/backend.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../data/format.dart' as fmt;
import '../../data/recommendation.dart';
import '../../data/schedule.dart';
import '../../data/services.dart';
import '../../widgets/common.dart';

class _PickedRef {
  const _PickedRef(this.file);
  final XFile file;
}

class AgendaPage extends StatefulWidget {
  const AgendaPage({super.key, required this.coordinator});

  final AppCoordinator coordinator;

  @override
  State<AgendaPage> createState() => _AgendaPageState();
}

class _AgendaPageState extends State<AgendaPage> {
  final ScrollController _scrollCtrl = ScrollController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  BookingBackend get _backend => widget.coordinator.backend;

  late BogotaNow _now;
  Timer? _clock;
  Timer? _realtimeDebounce;
  void Function()? _unsubAvailability;

  List<Service> _services = kSeedServices;
  bool _servicesLoading = true;
  String? _servicesError;
  String _serviceId = '';
  String? _lookId;
  Design? _lookDesign;
  int _step = 1;

  late String _monthISO;
  List<DayAvailability> _monthSummary = const [];
  bool _summaryLoading = false;
  String? _summaryError;
  int _summaryReq = 0;
  String _selectedDate = '';
  List<Slot> _slots = const [];
  bool _slotsLoading = false;
  String? _slotsError;
  int _slotsReq = 0;
  String _selectedTime = '';
  String? _conflictNotice;

  bool _consent = false;
  List<_PickedRef> _references = const [];
  String? _fileError;
  Map<String, String> _fieldErrors = const {};
  String? _submitError;
  bool _submitting = false;
  Appointment? _appointment;

  int _lastSeenBookingNonce = 0;
  String? _pendingServiceSlug;

  Service? get _selectedService {
    for (final s in _services) {
      if (s.id == _serviceId) return s;
    }
    return null;
  }

  Slot? get _selectedSlot {
    for (final s in _slots) {
      if (s.time == _selectedTime) return s;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _now = bogotaNow();
    _monthISO = currentMonthISO(_now.date);
    _lastSeenBookingNonce = widget.coordinator.bookingNonce;
    _pendingServiceSlug = widget.coordinator.pendingServiceSlug;
    _lookId = widget.coordinator.pendingLookId;
    _lookDesign = getDesignById(_lookId);
    _applyLookNotes();
    widget.coordinator.addListener(_onCoordinator);
    _unsubAvailability = _backend.subscribeAvailability(_onAvailabilityEvent);
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      final next = bogotaNow();
      if (next.date != _now.date || next.minutes != _now.minutes) {
        setState(() => _now = next);
        _loadMonth(silent: true);
        if (_selectedDate.isNotEmpty) _loadSlots(silent: true);
      }
    });
    _initServices();
  }

  @override
  void dispose() {
    widget.coordinator.removeListener(_onCoordinator);
    _unsubAvailability?.call();
    _clock?.cancel();
    _realtimeDebounce?.cancel();
    _scrollCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _applyLookNotes() {
    final look = _lookDesign;
    if (look != null) {
      _notesCtrl.text = 'Me encanta el look ${look.name} (${look.subtitle}). ';
    }
  }

  // ------------------------------------------------------------------ intents
  void _onCoordinator() {
    if (widget.coordinator.bookingNonce == _lastSeenBookingNonce) return;
    _lastSeenBookingNonce = widget.coordinator.bookingNonce;
    _pendingServiceSlug = widget.coordinator.pendingServiceSlug;
    _lookId = widget.coordinator.pendingLookId;
    _lookDesign = getDesignById(_lookId);
    _resetBooking(keepLook: true);
  }

  void _onAvailabilityEvent() {
    _realtimeDebounce?.cancel();
    _realtimeDebounce = Timer(const Duration(milliseconds: 140), () {
      if (mounted) _refreshAfterChange();
    });
  }

  void _refreshAfterChange() {
    if (!mounted) return;
    _loadMonth(silent: true);
    if (_selectedDate.isNotEmpty) _loadSlots(silent: true);
  }

  // ------------------------------------------------------------------ loading
  Future<void> _initServices() async {
    setState(() {
      _servicesLoading = true;
      _servicesError = null;
    });
    var list = kSeedServices;
    String? error;
    try {
      final fetched = await _backend.listServices();
      if (fetched.isNotEmpty) list = fetched;
    } catch (e) {
      error = errorMessage(e, 'No pudimos cargar los servicios. Intenta de nuevo.');
    }
    if (!mounted) return;
    final service = _chooseService(list, _pendingServiceSlug, _lookDesign);
    setState(() {
      _services = list;
      _servicesError = error;
      _servicesLoading = false;
      _serviceId = service?.id ?? '';
    });
    _loadMonth();
  }

  Service? _chooseService(List<Service> list, String? querySlug, Design? look) {
    final q = (querySlug ?? '').trim();
    if (q.isNotEmpty) {
      for (final s in list) {
        if (s.slug == q || s.id == q) return s;
      }
    }
    if (look != null) {
      for (final s in list) {
        if (s.slug == look.suggestedService) return s;
      }
    }
    for (final s in list) {
      if (s.slug == 'semipermanente') return s;
    }
    return list.isEmpty ? null : list.first;
  }

  Future<void> _loadMonth({bool silent = false}) async {
    final service = _selectedService;
    if (service == null) return;
    final req = ++_summaryReq;
    final month = _monthISO;
    if (!silent) {
      setState(() {
        _summaryLoading = true;
        _summaryError = null;
      });
    }
    try {
      final data = await _backend.getMonthAvailability(month, service.id);
      if (!mounted || req != _summaryReq) return;
      setState(() {
        _monthSummary = data;
        _summaryLoading = false;
        _summaryError = null;
      });
    } catch (e) {
      if (!mounted || req != _summaryReq) return;
      final msg = errorMessage(e, 'No pudimos cargar el calendario. Intenta de nuevo.');
      setState(() {
        _summaryLoading = false;
        _summaryError = msg;
      });
    }
  }

  Future<void> _loadSlots({bool silent = false}) async {
    final service = _selectedService;
    final date = _selectedDate;
    if (service == null || date.isEmpty) {
      setState(() => _slots = const []);
      return;
    }
    final req = ++_slotsReq;
    if (!silent) {
      setState(() {
        _slotsLoading = true;
        _slotsError = null;
      });
    }
    try {
      final data = await _backend.getAvailability(date, service.id);
      if (!mounted || req != _slotsReq) return;
      setState(() {
        _slots = data;
        _slotsLoading = false;
        _slotsError = null;
        if (_selectedTime.isNotEmpty) {
          var stillFree = false;
          for (final s in data) {
            if (s.time == _selectedTime && s.available) stillFree = true;
          }
          if (!stillFree) _selectedTime = '';
        }
      });
    } catch (e) {
      if (!mounted || req != _slotsReq) return;
      setState(() {
        _slotsLoading = false;
        _slotsError = errorMessage(e, 'No pudimos cargar los horarios. Intenta de nuevo.');
      });
    }
  }

  // --------------------------------------------------------------- navigation
  void _goToStep(int step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _step = step;
      if (step < 3) _submitError = null;
    });
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(0, duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
    }
  }

  void _pickService(Service service) {
    if (service.id == _serviceId) return;
    setState(() {
      _serviceId = service.id;
      _selectedDate = '';
      _selectedTime = '';
      _slots = const [];
      _conflictNotice = null;
      _summaryError = null;
    });
    _loadMonth();
  }

  void _changeMonth(int delta) {
    final next = fmt.addMonthsISO(_monthISO, delta);
    if (!bookableMonths(_now.date).contains(next)) return;
    setState(() {
      _monthISO = next;
      _selectedDate = '';
      _selectedTime = '';
      _slots = const [];
      _conflictNotice = null;
    });
    _loadMonth();
  }

  void _selectDay(String date) {
    if (_selectedDate == date) return;
    setState(() {
      _selectedDate = date;
      _selectedTime = '';
      _slots = const [];
      _slotsError = null;
    });
    _loadSlots();
  }

  void _clearFieldError(String key) {
    if (!_fieldErrors.containsKey(key)) return;
    setState(() => _fieldErrors = Map<String, String>.from(_fieldErrors)..remove(key));
  }

  // -------------------------------------------------------------- references
  Future<void> _pickReferences() async {
    setState(() => _fileError = null);
    if (_references.length >= maxReferenceFiles) {
      setState(() => _fileError = 'Solo puedes adjuntar $maxReferenceFiles imágenes de referencia.');
      return;
    }
    List<XFile> picked;
    try {
      picked = await _picker.pickMultiImage();
    } catch (_) {
      if (mounted) setState(() => _fileError = 'No pudimos abrir la galería. Intenta de nuevo.');
      return;
    }
    if (picked.isEmpty || !mounted) return;
    final errors = <String>[];
    final next = List<_PickedRef>.from(_references);
    for (final file in picked) {
      if (next.length >= maxReferenceFiles) {
        errors.add('Solo puedes adjuntar $maxReferenceFiles imágenes de referencia.');
        break;
      }
      final validation = await validateReferenceFile(file);
      if (validation != null) {
        errors.add(validation);
        continue;
      }
      final dup = next.any((r) => r.file.name == file.name && r.file.path == file.path);
      if (dup) continue;
      next.add(_PickedRef(file));
    }
    if (!mounted) return;
    setState(() {
      _references = next;
      _fileError = errors.isEmpty ? null : errors.first;
    });
  }

  void _removeReference(int index) {
    setState(() {
      final next = List<_PickedRef>.from(_references)..removeAt(index);
      _references = next;
      _fileError = null;
    });
  }

  // ------------------------------------------------------------------ submit
  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final name = _nameCtrl.text.trim();
    final digits = fmt.normalizeCoPhone(_phoneCtrl.text);
    final email = _emailCtrl.text.trim();
    final notes = _notesCtrl.text.trim();
    final errors = <String, String>{};
    if (name.length < 3) {
      errors['name'] = 'Escribe tu nombre completo.';
    } else if (name.length > 80) {
      errors['name'] = 'El nombre no puede superar 80 caracteres.';
    }
    final phoneErr = coPhoneError(_phoneCtrl.text);
    if (phoneErr != null) errors['phone'] = phoneErr;
    final emailErr = emailError(email);
    if (emailErr != null) errors['email'] = emailErr;
    if (notes.length > 500) errors['notes'] = 'Las notas no pueden superar 500 caracteres.';
    if (!_consent) errors['consent'] = 'Necesitamos tu autorización para tratar tus datos y gestionar la cita.';
    final service = _selectedService;
    if (service == null || _selectedDate.isEmpty || _selectedTime.isEmpty) {
      errors['slot'] = 'Tu selección de servicio, fecha u hora está incompleta. Vuelve al paso anterior.';
    }
    setState(() {
      _fieldErrors = errors;
      _submitError = errors.isEmpty ? null : _submitError;
    });
    if (errors.isNotEmpty || service == null) return;

    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      final created = await _backend.createAppointment(CreateAppointmentInput(
        serviceId: service.id,
        date: _selectedDate,
        startTime: _selectedTime,
        customerName: name,
        customerPhone: digits,
        customerEmail: email,
        notes: notes,
        recommendationKey: _lookDesign?.id,
        source: AppointmentSource.android,
        referenceFiles: _references.map((r) => r.file).toList(),
      ));
      if (!mounted) return;
      setState(() {
        _appointment = created;
        _submitting = false;
        _fieldErrors = const {};
      });
      _refreshAfterChange();
      if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
    } catch (err) {
      if (!mounted) return;
      final msg = errorMessage(err, 'No pudimos crear tu cita. Intenta de nuevo.');
      if (isConflictError(err)) {
        setState(() {
          _submitting = false;
          _submitError = null;
          _selectedTime = '';
          _step = 2;
          _conflictNotice = msg;
        });
        _refreshAfterChange();
        if (_scrollCtrl.hasClients) _scrollCtrl.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      } else {
        setState(() {
          _submitting = false;
          _submitError = msg;
        });
      }
    }
  }

  void _resetBooking({bool keepLook = false}) {
    setState(() {
      _appointment = null;
      _step = 1;
      _monthISO = currentMonthISO(_now.date);
      _monthSummary = const [];
      _selectedDate = '';
      _selectedTime = '';
      _slots = const [];
      _conflictNotice = null;
      _summaryError = null;
      _slotsError = null;
      _consent = false;
      _references = const [];
      _fileError = null;
      _fieldErrors = const {};
      _submitError = null;
      _submitting = false;
      _nameCtrl.clear();
      _phoneCtrl.clear();
      _emailCtrl.clear();
      _notesCtrl.clear();
      if (!keepLook) {
        _lookId = null;
        _lookDesign = null;
        _pendingServiceSlug = null;
      }
      _applyLookNotes();
      final service = _chooseService(_services, _pendingServiceSlug, _lookDesign);
      _serviceId = service?.id ?? '';
    });
    _loadMonth();
  }

  void _goToMyAppointments(Appointment appt) {
    widget.coordinator.openLookup(appt.customerPhone);
  }

  // -------------------------------------------------------------------- build
  @override
  Widget build(BuildContext context) {
    final appt = _appointment;
    return ColoredBox(
      color: AppColors.cream,
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          controller: _scrollCtrl,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
                child: appt != null ? _buildConfirmation(appt) : _buildFlow(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFlow() {
    switch (_step) {
      case 2:
        return _buildStep2();
      case 3:
        return _buildStep3();
      case 1:
      default:
        return _buildStep1();
    }
  }

  // -------------------------------------------------------------------- header
  Widget _header({required String eyebrow, required String titleBefore, required String titleAccent, required String titleAfter, String? lead}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(eyebrow),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            style: AppType.display(size: 37, weight: FontWeight.w500, height: 0.99, letterSpacing: -0.6),
            children: [
              TextSpan(text: titleBefore),
              TextSpan(text: titleAccent, style: AppType.display(size: 37, weight: FontWeight.w500, italic: true, color: AppColors.primary, height: 0.99, letterSpacing: -0.6)),
              TextSpan(text: titleAfter),
            ],
          ),
        ),
        if (lead != null) ...[
          const SizedBox(height: 10),
          Text(lead, style: AppType.manrope(size: 14, color: AppColors.inkSoft, height: 1.65)),
        ],
      ],
    );
  }

  Widget _stepProgress() {
    const labels = ['Servicio', 'Fecha y hora', 'Tus datos'];
    return Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 1.6,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                color: i < _step ? AppColors.primary : AppColors.rose,
              ),
            ),
          Semantics(
            label: 'Paso ${i + 1} de 3: ${labels[i]}${i + 1 == _step ? ', actual' : ''}',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i + 1 < _step ? AppColors.success : (i + 1 == _step ? AppColors.primary : AppColors.blush),
                    border: Border.all(color: i + 1 <= _step ? Colors.transparent : AppColors.rose),
                  ),
                  alignment: Alignment.center,
                  child: i + 1 < _step
                      ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                      : Text(
                          '${i + 1}',
                          style: AppType.manrope(size: 12, weight: FontWeight.w800, color: i + 1 == _step ? Colors.white : AppColors.muted),
                        ),
                ),
                if (i + 1 == _step) ...[
                  const SizedBox(width: 7),
                  Text(labels[i], style: AppType.manrope(size: 12.5, weight: FontWeight.w800, color: AppColors.primary)),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  // -------------------------------------------------------------------- step 1
  Widget _buildStep1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(
          eyebrow: 'Agenda inteligente',
          titleBefore: 'Reserva tu momento ',
          titleAccent: "Lady's",
          titleAfter: '.',
          lead: 'Elige tu servicio, tu día y tu hora. La disponibilidad se actualiza en tiempo real y tu cupo queda reservado al instante.',
        ),
        const SizedBox(height: 14),
        const Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Pill(label: 'Disponibilidad en vivo', icon: Icons.sensors_rounded, fontSize: 11.5),
            _CheckChip('Agenda actualizada al instante'),
            _CheckChip('Confirmación inmediata de tu cupo'),
            _CheckChip('Adjunta fotos de referencia'),
          ],
        ),
        const SizedBox(height: 20),
        _stepProgress(),
        const SizedBox(height: 20),
        if (_lookDesign != null) ...[
          _LookBanner(design: _lookDesign!),
          const SizedBox(height: 14),
        ],
        if (_servicesError != null) ...[
          AlertBox(message: '$_servicesError Mostrando el catálogo de referencia.', kind: AlertKind.warning, action: _initServices, actionLabel: 'Reintentar'),
          const SizedBox(height: 12),
        ],
        const Eyebrow('Paso 1 · Servicio', line: false),
        const SizedBox(height: 6),
        Text('¿Qué te vas a consentir hoy?', style: AppType.display(size: 28, weight: FontWeight.w600, height: 1.05)),
        const SizedBox(height: 6),
        Text(
          'Elige el servicio que quieres agendar. La duración define los horarios disponibles.',
          style: AppType.manrope(size: 13.5, color: AppColors.inkSoft, height: 1.55),
        ),
        const SizedBox(height: 14),
        if (_servicesLoading)
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                height: 112,
                decoration: BoxDecoration(color: AppColors.blush, borderRadius: BorderRadius.circular(22)),
              ),
            )
        else
          for (final service in _services)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ServicePickCard(
                service: service,
                selected: service.id == _serviceId,
                onTap: () => _pickService(service),
              ),
            ),
        const SizedBox(height: 8),
        SpaButton(
          label: 'Ver horarios disponibles',
          icon: Icons.calendar_month_outlined,
          trailingIcon: Icons.arrow_forward_rounded,
          size: SpaButtonSize.lg,
          expanded: true,
          enabled: _selectedService != null,
          onPressed: () => _goToStep(2),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------- step 2
  Widget _buildStep2() {
    final service = _selectedService;
    final today = _now.date;
    final horizon = fmt.addDaysISO(today, kMaxAdvanceDays);
    final months = bookableMonths(today);
    final canPrev = months.contains(fmt.addMonthsISO(_monthISO, -1));
    final canNext = months.contains(fmt.addMonthsISO(_monthISO, 1));
    final countByDate = <String, int>{for (final d in _monthSummary) d.date: d.availableCount};

    final first = fmt.parseISODate(_monthISO);
    final offset = (fmt.weekdayOfISO(_monthISO) + 6) % 7; // Monday first
    final total = fmt.daysInMonth(_monthISO);
    final cells = <String?>[
      for (var i = 0; i < offset; i++) null,
      for (var d = 1; d <= total; d++) fmt.toISODate(DateTime(first.year, first.month, d, 12)),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    final morning = _slots.where((s) => fmt.timeToMinutes(s.time) < 13 * 60).toList();
    final afternoon = _slots.where((s) => fmt.timeToMinutes(s.time) >= 14 * 60).toList();
    final selectedSlot = _selectedSlot;
    final dateLong = _selectedDate.isEmpty ? '' : fmt.capitalize(fmt.dateLongEs(_selectedDate));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepProgress(),
        const SizedBox(height: 20),
        const Eyebrow('Paso 2 · Fecha y hora', line: false),
        const SizedBox(height: 6),
        Text('Elige el día perfecto.', style: AppType.display(size: 30, weight: FontWeight.w600, height: 1.05)),
        const SizedBox(height: 10),
        if (service != null)
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
            decoration: BoxDecoration(color: AppColors.blush, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.rose)),
            child: Row(
              children: [
                const Icon(Icons.spa_outlined, size: 18, color: AppColors.primary),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    '${service.name} · ${fmt.durationLabel(service.durationMin)} · ${fmt.formatCop(service.priceCop)}',
                    style: AppType.manrope(size: 12.5, weight: FontWeight.w700, color: AppColors.ink, height: 1.4),
                  ),
                ),
                TextButton(
                  onPressed: () => _goToStep(1),
                  style: TextButton.styleFrom(minimumSize: const Size(44, 40), padding: const EdgeInsets.symmetric(horizontal: 8)),
                  child: Text('Cambiar', style: AppType.manrope(size: 12.5, weight: FontWeight.w800, color: AppColors.primary)),
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        if (_conflictNotice != null) ...[
          AlertBox(
            message: _conflictNotice!,
            kind: AlertKind.error,
            action: () => setState(() => _conflictNotice = null),
            actionLabel: 'Entendido',
          ),
          const SizedBox(height: 12),
        ],
        // ------------------------------------------------------------ calendar
        AppCard(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Mes anterior',
                    onPressed: canPrev ? () => _changeMonth(-1) : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                    color: AppColors.ink,
                    disabledColor: AppColors.rose,
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          fmt.capitalize(fmt.monthNameEs(_monthISO)),
                          style: AppType.display(size: 24, weight: FontWeight.w600, height: 1.1),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'Agenda hasta el ${fmt.dateMediumEs(horizon)}',
                          style: AppType.manrope(size: 10.5, color: AppColors.muted, weight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Mes siguiente',
                    onPressed: canNext ? () => _changeMonth(1) : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                    color: AppColors.ink,
                    disabledColor: AppColors.rose,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  for (final w in const ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'])
                    Expanded(
                      child: Center(
                        child: Text(w, style: AppType.manrope(size: 10.5, weight: FontWeight.w800, color: AppColors.muted, letterSpacing: 0.3)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                itemCount: cells.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 5,
                  childAspectRatio: 0.86,
                ),
                itemBuilder: (context, index) {
                  final date = cells[index];
                  if (date == null) return const SizedBox.shrink();
                  final count = countByDate[date] ?? 0;
                  final selectable = isDateSelectable(date, today) && count > 0 && !_summaryLoading;
                  return _DayCell(
                    date: date,
                    day: fmt.parseISODate(date).day,
                    count: count,
                    selectable: selectable,
                    selected: date == _selectedDate,
                    isToday: date == today,
                    onTap: () => _selectDay(date),
                  );
                },
              ),
              const SizedBox(height: 10),
              if (_summaryError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AlertBox(message: _summaryError!, kind: AlertKind.error, action: () => _loadMonth(), actionLabel: 'Reintentar'),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _LegendDot(color: AppColors.primary, label: 'Con cupos'),
                  const SizedBox(width: 16),
                  _LegendDot(color: AppColors.rose, label: 'Sin cupos / cerrado'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // --------------------------------------------------------------- slots
        if (_selectedDate.isEmpty)
          AppCard(
            color: AppColors.blush,
            shadow: false,
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: const Icon(Icons.calendar_today_outlined, size: 23, color: AppColors.primary),
                ),
                const SizedBox(height: 10),
                Text('Elige un día en el calendario', style: AppType.manrope(size: 15.5, weight: FontWeight.w800, color: AppColors.ink)),
                const SizedBox(height: 4),
                Text(
                  'Verás aquí los horarios libres y ocupados para tu servicio.',
                  textAlign: TextAlign.center,
                  style: AppType.manrope(size: 13, color: AppColors.inkSoft, height: 1.5),
                ),
                const SizedBox(height: 12),
                const Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    _SlotLegend(color: Color(0xFFBFE8D8), label: 'Disponible'),
                    _SlotLegend(color: Color(0xFFF5D5DE), label: 'Ocupado'),
                    _SlotLegend(color: Color(0xFFE3D5E8), label: 'No disponible'),
                  ],
                ),
              ],
            ),
          )
        else
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('HORARIOS DISPONIBLES', style: AppType.eyebrow(color: AppColors.muted, size: 10)),
                          const SizedBox(height: 3),
                          Text(dateLong, style: AppType.display(size: 24, weight: FontWeight.w600, height: 1.08)),
                        ],
                      ),
                    ),
                    const Pill(label: 'En vivo', icon: Icons.sensors_rounded, fontSize: 11, color: Color(0xFF1F7A5C), background: Color(0xFFDFF5EC)),
                  ],
                ),
                const SizedBox(height: 12),
                if (_slotsLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 22),
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2.6, color: AppColors.primary)),
                  )
                else if (_slotsError != null)
                  AlertBox(message: _slotsError!, kind: AlertKind.error, action: () => _loadSlots(), actionLabel: 'Reintentar')
                else if (_slots.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('No hay atención este día', style: AppType.manrope(size: 15, weight: FontWeight.w800, color: AppColors.ink)),
                        const SizedBox(height: 4),
                        Text(
                          'Elige otra fecha marcada con cupos disponibles en el calendario.',
                          style: AppType.manrope(size: 13, color: AppColors.inkSoft, height: 1.5),
                        ),
                      ],
                    ),
                  )
                else ...[
                  if (morning.isNotEmpty) ...[
                    _SlotGroup(
                      title: 'Mañana',
                      icon: Icons.wb_sunny_outlined,
                      slots: morning,
                      selectedTime: _selectedTime,
                      onPick: (t) => setState(() => _selectedTime = t),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (afternoon.isNotEmpty) ...[
                    _SlotGroup(
                      title: 'Tarde',
                      icon: Icons.wb_twilight_outlined,
                      slots: afternoon,
                      selectedTime: _selectedTime,
                      onPick: (t) => setState(() => _selectedTime = t),
                    ),
                    const SizedBox(height: 14),
                  ],
                  const Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      _SlotLegend(color: Color(0xFFBFE8D8), label: 'Disponible'),
                      _SlotLegend(color: Color(0xFFF5D9E2), label: 'Ocupado'),
                      _SlotLegend(color: Color(0xFFE3D5E8), label: 'Bloqueado'),
                      _SlotLegend(color: Color(0xFFE9E3E6), label: 'No disponible'),
                    ],
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 14),
        // ------------------------------------------------------------- summary
        if (service != null)
          AppCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('TU CITA', style: AppType.eyebrow(color: AppColors.primary, size: 10.5)),
                    const Spacer(),
                    const Pill(label: 'En vivo', icon: Icons.sensors_rounded, fontSize: 10.5, color: Color(0xFF1F7A5C), background: Color(0xFFDFF5EC)),
                  ],
                ),
                const SizedBox(height: 10),
                _SummaryRow(label: 'Servicio', value: service.name),
                _SummaryRow(label: 'Fecha', value: _selectedDate.isEmpty ? 'Elige un día' : dateLong),
                _SummaryRow(label: 'Hora', value: selectedSlot == null ? 'Elige un horario' : fmt.timeRange12(selectedSlot.time, selectedSlot.endTime)),
                _SummaryRow(label: 'Duración', value: fmt.durationLabel(service.durationMin)),
                if (_lookDesign != null) _SummaryRow(label: 'Look del Style Finder', value: _lookDesign!.name),
                const Divider(height: 20),
                Row(
                  children: [
                    Text('Total de referencia', style: AppType.manrope(size: 13.5, weight: FontWeight.w700, color: AppColors.inkSoft)),
                    const Spacer(),
                    Text(fmt.formatCop(service.priceCop), style: AppType.manrope(size: 19, weight: FontWeight.w800, color: AppColors.primary)),
                  ],
                ),
                const SizedBox(height: 14),
                SpaButton(
                  label: 'Continuar con mis datos',
                  trailingIcon: Icons.arrow_forward_rounded,
                  size: SpaButtonSize.lg,
                  expanded: true,
                  enabled: selectedSlot != null && selectedSlot.available,
                  onPressed: () => _goToStep(3),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_rounded, size: 13, color: AppColors.success),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Cancelación gratuita hasta 2 horas antes',
                        style: AppType.manrope(size: 11.5, color: AppColors.muted, weight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        SpaButton(
          label: 'Volver al servicio',
          icon: Icons.arrow_back_rounded,
          variant: SpaButtonVariant.ghostDark,
          size: SpaButtonSize.sm,
          onPressed: () => _goToStep(1),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------- step 3
  Widget _buildStep3() {
    final service = _selectedService;
    final slot = _selectedSlot;
    final dateLong = _selectedDate.isEmpty ? '' : fmt.capitalize(fmt.dateLongEs(_selectedDate));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepProgress(),
        const SizedBox(height: 20),
        const Eyebrow('Paso 3 · Tus datos', line: false),
        const SizedBox(height: 6),
        Text('Ya casi es tuyo.', style: AppType.display(size: 30, weight: FontWeight.w600, height: 1.05)),
        const SizedBox(height: 8),
        Text(
          'Cuéntanos cómo te llamamos y, si quieres, adjunta fotos del diseño que imaginas.',
          style: AppType.manrope(size: 13.5, color: AppColors.inkSoft, height: 1.6),
        ),
        const SizedBox(height: 14),
        if (service != null && slot != null)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.blush, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.rose)),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: const Icon(Icons.event_available_rounded, size: 20, color: AppColors.primary),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${service.name}${_lookDesign != null ? ' · Look ${_lookDesign!.name}' : ''}', style: AppType.manrope(size: 13.5, weight: FontWeight.w800, color: AppColors.ink, height: 1.35)),
                      const SizedBox(height: 2),
                      Text('$dateLong · ${fmt.timeRange12(slot.time, slot.endTime)}', style: AppType.manrope(size: 12.5, color: AppColors.inkSoft, weight: FontWeight.w600, height: 1.4)),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => _goToStep(2),
                  style: TextButton.styleFrom(minimumSize: const Size(44, 40), padding: const EdgeInsets.symmetric(horizontal: 8)),
                  child: Text('Cambiar', style: AppType.manrope(size: 12.5, weight: FontWeight.w800, color: AppColors.primary)),
                ),
              ],
            ),
          ),
        if (_fieldErrors['slot'] != null) ...[
          const SizedBox(height: 10),
          AlertBox(message: _fieldErrors['slot']!, kind: AlertKind.warning),
        ],
        const SizedBox(height: 16),
        if (_submitError != null) ...[
          AlertBox(message: _submitError!, kind: AlertKind.error),
          const SizedBox(height: 12),
        ],
        AppTextField(
          label: 'Nombre completo',
          required: true,
          controller: _nameCtrl,
          hint: 'Ej. Valentina Ríos',
          errorText: _fieldErrors['name'],
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.name],
          inputFormatters: [LengthLimitingTextInputFormatter(80)],
          onChanged: (_) => _clearFieldError('name'),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'WhatsApp',
          required: true,
          controller: _phoneCtrl,
          hint: '300 123 4567',
          prefixText: '+57 ',
          keyboardType: TextInputType.phone,
          errorText: _fieldErrors['phone'],
          helperText: 'Celular colombiano de 10 dígitos. Te escribiremos aquí.',
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.telephoneNumber],
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d\s]')), LengthLimitingTextInputFormatter(12)],
          onChanged: (_) => _clearFieldError('phone'),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Correo electrónico',
          optional: true,
          controller: _emailCtrl,
          hint: 'tucorreo@ejemplo.com',
          keyboardType: TextInputType.emailAddress,
          errorText: _fieldErrors['email'],
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          inputFormatters: [LengthLimitingTextInputFormatter(120)],
          onChanged: (_) => _clearFieldError('email'),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Notas para tu diseño',
          optional: true,
          controller: _notesCtrl,
          hint: 'Colores, largo, forma, ocasión o cualquier detalle que debamos saber…',
          maxLines: 4,
          maxLength: 500,
          keyboardType: TextInputType.multiline,
          errorText: _fieldErrors['notes'],
          onChanged: (_) => _clearFieldError('notes'),
        ),
        const SizedBox(height: 6),
        Text(
          'Fotos de referencia  (opcional · hasta 3)',
          style: AppType.manrope(size: 13, weight: FontWeight.w700, color: AppColors.ink, height: 1.3),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var i = 0; i < _references.length; i++) _RefPreview(file: _references[i].file, onRemove: () => _removeReference(i)),
            if (_references.length < maxReferenceFiles) _AddRefTile(onTap: _pickReferences),
          ],
        ),
        const SizedBox(height: 7),
        Text('JPG, PNG o WebP · máximo 5 MB por imagen', style: AppType.manrope(size: 12, color: AppColors.muted)),
        if (_fileError != null) ...[
          const SizedBox(height: 8),
          AlertBox(message: _fileError!, kind: AlertKind.error),
        ],
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 30,
              height: 30,
              child: Checkbox(
                value: _consent,
                onChanged: (v) {
                  setState(() => _consent = v ?? false);
                  _clearFieldError('consent');
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  setState(() => _consent = !_consent);
                  _clearFieldError('consent');
                },
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text.rich(
                    TextSpan(
                      style: AppType.manrope(size: 12.5, color: AppColors.inkSoft, height: 1.55),
                      children: const [
                        TextSpan(text: 'Autorizo el tratamiento de mis datos personales para gestionar esta cita y recibir mensajes por WhatsApp. '),
                        TextSpan(text: '*', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_fieldErrors['consent'] != null)
          Padding(
            padding: const EdgeInsets.only(top: 5, left: 2),
            child: Text(
              _fieldErrors['consent']!,
              style: AppType.manrope(size: 12.5, color: AppColors.danger, height: 1.4, weight: FontWeight.w600),
            ),
          ),
        const SizedBox(height: 16),
        SpaButton(
          label: 'Confirmar mi cita',
          icon: Icons.event_available_rounded,
          size: SpaButtonSize.lg,
          expanded: true,
          loading: _submitting,
          enabled: !_submitting,
          onPressed: _submit,
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            'Tu cupo queda reservado al instante en estado pendiente de confirmación.',
            textAlign: TextAlign.center,
            style: AppType.manrope(size: 12, color: AppColors.muted, height: 1.5),
          ),
        ),
        const SizedBox(height: 2),
        SpaButton(
          label: 'Volver a fecha y hora',
          icon: Icons.arrow_back_rounded,
          variant: SpaButtonVariant.ghostDark,
          size: SpaButtonSize.sm,
          enabled: !_submitting,
          onPressed: () => _goToStep(2),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ confirmation
  Widget _buildConfirmation(Appointment appt) {
    final code = fmt.shortCode(appt.id);
    final design = getDesignById(appt.recommendationKey) ?? _lookDesign;
    final dateLong = fmt.capitalize(fmt.dateLongEs(appt.date));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        _SuccessCheck(),
        const SizedBox(height: 18),
        Center(child: Eyebrow('Reserva recibida', line: false)),
        const SizedBox(height: 8),
        Text.rich(
          textAlign: TextAlign.center,
          TextSpan(
            style: AppType.display(size: 36, weight: FontWeight.w500, height: 1.0, letterSpacing: -0.5),
            children: [
              const TextSpan(text: 'Tu cita quedó '),
              TextSpan(text: 'reservada', style: AppType.display(size: 36, weight: FontWeight.w500, italic: true, color: AppColors.primary, height: 1.0)),
              const TextSpan(text: '.'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 12, 8, 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [AppColors.primarySoft, AppColors.blush]),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.rose),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('CÓDIGO DE TU CITA', style: AppType.eyebrow(color: AppColors.primary, size: 9.5)),
                    const SizedBox(height: 2),
                    Text(code, style: AppType.display(size: 32, weight: FontWeight.w700, letterSpacing: 3.5, height: 1.05)),
                  ],
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Copiar código',
                  onPressed: () async {
                    try {
                      await Clipboard.setData(ClipboardData(text: code));
                    } catch (_) {}
                    if (mounted) showAppSnack(context, 'Código $code copiado.');
                  },
                  icon: const Icon(Icons.copy_rounded, size: 19, color: AppColors.primary),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Center(child: StatusPill(status: AppointmentStatus.pending)),
        if (_backend.mode == 'supabase' && appt.customerEmail.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF7F1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFC7E8D8)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(Icons.mark_email_read_outlined, size: 17, color: AppColors.success),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'También enviaremos avisos a ${appt.customerEmail} cuando Lady\'s Spa confirme o cancele tu cita.',
                    style: AppType.manrope(size: 12, weight: FontWeight.w600, color: const Color(0xFF1D5C45), height: 1.5),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(appt.serviceName, style: AppType.display(size: 25, weight: FontWeight.w600, height: 1.08))),
                  const SizedBox(width: 8),
                  Text(fmt.formatCop(appt.servicePriceCop), style: AppType.manrope(size: 17, weight: FontWeight.w800, color: AppColors.primary)),
                ],
              ),
              const SizedBox(height: 12),
              _InfoRow(icon: Icons.calendar_today_outlined, text: dateLong),
              _InfoRow(icon: Icons.schedule_rounded, text: '${fmt.timeRange12(appt.startTime, appt.endTime)} (${fmt.durationLabel(appt.serviceDurationMin)})'),
              _InfoRow(icon: Icons.person_outline_rounded, text: '${appt.customerName} · ${fmt.formatPhone(appt.customerPhone)}'),
              if (appt.customerEmail.isNotEmpty) _InfoRow(icon: Icons.mail_outline_rounded, text: appt.customerEmail),
              _InfoRow(icon: Icons.payments_outlined, text: 'Valor de referencia: ${fmt.formatCop(appt.servicePriceCop)}', last: true),
              if (design != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.blush, borderRadius: BorderRadius.circular(16)),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(design.image, width: 46, height: 54, fit: BoxFit.cover),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('LOOK RECOMENDADO PARA TI', style: AppType.eyebrow(color: AppColors.primary, size: 9.5)),
                            const SizedBox(height: 2),
                            Text(design.name, style: AppType.manrope(size: 14, weight: FontWeight.w800, color: AppColors.ink)),
                            Text(design.subtitle, style: AppType.manrope(size: 12, color: AppColors.inkSoft, height: 1.35)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (appt.notes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('TUS INDICACIONES', style: AppType.eyebrow(color: AppColors.muted, size: 10)),
                const SizedBox(height: 4),
                Text(appt.notes, style: AppType.manrope(size: 13.5, color: AppColors.inkSoft, height: 1.6)),
              ],
              if (appt.references.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('TUS FOTOS DE REFERENCIA', style: AppType.eyebrow(color: AppColors.muted, size: 10)),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final ref in appt.references) ReferenceThumb(reference: ref, size: 62)],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          color: AppColors.blush,
          shadow: false,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('¿Qué sigue?', style: AppType.manrope(size: 15.5, weight: FontWeight.w800, color: AppColors.ink)),
              const SizedBox(height: 10),
              const _NextStep(num: '1', text: 'Te escribimos por WhatsApp para confirmar tu cita y ultimar detalles.'),
              const _NextStep(num: '2', text: 'Llega 5 minutos antes; si tienes más referencias, tráelas en tu celular.'),
              const _NextStep(num: '3', text: 'Si necesitas cancelar, hazlo desde “Mis citas” hasta 2 horas antes.'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SpaButton(
          label: 'Ver mis citas',
          icon: Icons.event_note_outlined,
          trailingIcon: Icons.arrow_forward_rounded,
          size: SpaButtonSize.lg,
          expanded: true,
          onPressed: () => _goToMyAppointments(appt),
        ),
        const SizedBox(height: 10),
        SpaButton(
          label: 'Agendar otra cita',
          icon: Icons.add_rounded,
          variant: SpaButtonVariant.outline,
          expanded: true,
          onPressed: () => _resetBooking(),
        ),
        const SizedBox(height: 10),
        Center(
          child: TextButton.icon(
            onPressed: () => openWhatsAppPlaceholder(context, 'Hola Lady’s Spa, acabo de reservar la cita #$code y quiero confirmar detalles.'),
            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 15, color: AppColors.inkSoft),
            label: Text('¿Dudas? Escríbenos por WhatsApp', style: AppType.manrope(size: 12.5, weight: FontWeight.w600, color: AppColors.inkSoft)),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Small widgets
// ---------------------------------------------------------------------------
class _CheckChip extends StatelessWidget {
  const _CheckChip(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: AppColors.rose)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_rounded, size: 13, color: AppColors.primary),
          const SizedBox(width: 5),
          Flexible(
            child: Text(label, style: AppType.manrope(size: 11.5, weight: FontWeight.w600, color: AppColors.inkSoft)),
          ),
        ],
      ),
    );
  }
}

class _LookBanner extends StatelessWidget {
  const _LookBanner({required this.design});
  final Design design;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [AppColors.primarySoft, Colors.white]),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.rose),
        boxShadow: kCardShadow,
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(design.image, width: 58, height: 70, fit: BoxFit.cover),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('LOOK RECOMENDADO PARA TI', style: AppType.eyebrow(color: AppColors.primary, size: 9.5)),
                const SizedBox(height: 3),
                Text(design.name, style: AppType.display(size: 24, weight: FontWeight.w600, height: 1.05)),
                const SizedBox(height: 1),
                Text(design.subtitle, style: AppType.manrope(size: 12, color: AppColors.inkSoft, height: 1.4, weight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text('Elegimos por ti el servicio ideal para este look.', style: AppType.manrope(size: 11.5, color: AppColors.muted, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ServicePickCard extends StatelessWidget {
  const _ServicePickCard({required this.service, required this.selected, required this.onTap});

  final Service service;
  final bool selected;
  final VoidCallback onTap;

  IconData _icon() {
    switch (service.icon) {
      case 'hand':
        return Icons.back_hand_outlined;
      case 'gem':
        return Icons.diamond_outlined;
      case 'flower':
        return Icons.local_florist_outlined;
      case 'palette':
        return Icons.palette_outlined;
      case 'heart':
        return Icons.favorite_outline_rounded;
      case 'eye':
        return Icons.visibility_outlined;
      case 'sparkles':
      default:
        return Icons.auto_awesome_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${service.name}, ${fmt.durationLabel(service.durationMin)}, ${fmt.formatCop(service.priceCop)}',
      child: PressableScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.white.withValues(alpha: 0.62),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: selected ? AppColors.primary : AppColors.rose, width: selected ? 1.9 : 1),
            boxShadow: selected
                ? [BoxShadow(color: AppColors.primary.withValues(alpha: 0.18), blurRadius: 26, offset: const Offset(0, 10))]
                : kCardShadow,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : AppColors.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(_icon(), size: 21, color: selected ? Colors.white : AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            service.name,
                            style: AppType.manrope(size: 15.5, weight: FontWeight.w800, color: AppColors.ink, height: 1.3),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                          size: 21,
                          color: selected ? AppColors.primary : AppColors.muted,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(service.description, style: AppType.manrope(size: 12.5, color: AppColors.inkSoft, height: 1.55)),
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Icon(Icons.schedule_rounded, size: 14, color: AppColors.muted.withValues(alpha: 0.9)),
                        const SizedBox(width: 4),
                        Text(fmt.durationLabel(service.durationMin), style: AppType.manrope(size: 12.5, weight: FontWeight.w700, color: AppColors.inkSoft)),
                        const Spacer(),
                        Text(fmt.formatCop(service.priceCop), style: AppType.manrope(size: 15.5, weight: FontWeight.w800, color: AppColors.primary)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.day,
    required this.count,
    required this.selectable,
    required this.selected,
    required this.isToday,
    required this.onTap,
  });

  final String date;
  final int day;
  final int count;
  final bool selectable;
  final bool selected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : (selectable ? AppColors.ink : AppColors.muted.withValues(alpha: 0.55));
    return Semantics(
      button: true,
      enabled: selectable,
      selected: selected,
      label: selectable ? '$day de ${fmt.monthNameEs(date)}, $count cupos disponibles' : '$day de ${fmt.monthNameEs(date)}, sin cupos',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: selectable ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : (selectable ? Colors.white : AppColors.blush.withValues(alpha: 0.55)),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? AppColors.primary
                  : (isToday && selectable ? AppColors.primary : (selectable ? AppColors.rose : AppColors.rose.withValues(alpha: 0.45))),
              width: isToday && !selected ? 1.5 : 1,
            ),
            boxShadow: selected
                ? [BoxShadow(color: AppColors.primary.withValues(alpha: 0.32), blurRadius: 14, offset: const Offset(0, 5))]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$day',
                style: AppType.manrope(
                  size: 14,
                  weight: selected || isToday ? FontWeight.w800 : FontWeight.w700,
                  color: fg,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              if (selectable)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: selected ? Colors.white.withValues(alpha: 0.22) : AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '$count',
                    style: AppType.manrope(
                      size: 9.5,
                      weight: FontWeight.w800,
                      color: selected ? Colors.white : AppColors.primary,
                      height: 1.15,
                    ),
                  ),
                )
              else
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.muted.withValues(alpha: 0.35), shape: BoxShape.circle),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(label, style: AppType.manrope(size: 11, color: AppColors.muted, weight: FontWeight.w600)),
      ],
    );
  }
}

class _SlotLegend extends StatelessWidget {
  const _SlotLegend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 11, height: 11, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
        const SizedBox(width: 5),
        Flexible(child: Text(label, style: AppType.manrope(size: 11, color: AppColors.muted, weight: FontWeight.w600))),
      ],
    );
  }
}

class _SlotGroup extends StatelessWidget {
  const _SlotGroup({required this.title, required this.icon, required this.slots, required this.selectedTime, required this.onPick});

  final String title;
  final IconData icon;
  final List<Slot> slots;
  final String selectedTime;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: AppColors.primary),
            const SizedBox(width: 6),
            Text(title, style: AppType.manrope(size: 13.5, weight: FontWeight.w800, color: AppColors.ink)),
            const SizedBox(width: 6),
            Text('(${slots.length})', style: AppType.manrope(size: 12, color: AppColors.muted, weight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            const spacing = 8.0;
            final cols = constraints.maxWidth >= 520 ? 4 : 3;
            final w = (constraints.maxWidth - spacing * (cols - 1)) / cols;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final slot in slots)
                  SizedBox(
                    width: w,
                    child: _SlotPill(slot: slot, selected: slot.time == selectedTime, onTap: () => onPick(slot.time)),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SlotPill extends StatelessWidget {
  const _SlotPill({required this.slot, required this.selected, required this.onTap});

  final Slot slot;
  final bool selected;
  final VoidCallback onTap;

  String get _reasonLabel {
    switch (slot.reason) {
      case SlotReason.booked:
        return 'Ocupado';
      case SlotReason.blocked:
        return 'Bloqueado';
      case SlotReason.past:
      case SlotReason.horizon:
      case SlotReason.available:
        return 'No disponible';
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = slot.available;
    final fg = selected ? Colors.white : (enabled ? AppColors.ink : AppColors.muted);
    final bg = selected
        ? AppColors.primary
        : (enabled ? Colors.white : (slot.reason == SlotReason.blocked ? const Color(0xFFE3D5E8).withValues(alpha: 0.55) : const Color(0xFFE9E3E6).withValues(alpha: 0.7)));
    final border = selected
        ? AppColors.primary
        : (enabled ? AppColors.rose : (slot.reason == SlotReason.blocked ? const Color(0xFFD9C5E2) : AppColors.rose.withValues(alpha: 0.4)));
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: '${fmt.time12(slot.time)}, ${enabled ? 'disponible' : _reasonLabel.toLowerCase()}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: selected ? 1.6 : 1),
            boxShadow: selected ? [BoxShadow(color: AppColors.primary.withValues(alpha: 0.3), blurRadius: 14, offset: const Offset(0, 5))] : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (selected) ...[
                    const Icon(Icons.check_rounded, size: 13, color: Colors.white),
                    const SizedBox(width: 2),
                  ],
                  Flexible(
                    child: Text(
                      fmt.time12(slot.time),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.manrope(size: 12.5, weight: FontWeight.w800, color: fg, height: 1.15),
                    ),
                  ),
                ],
              ),
              if (!enabled && slot.reason != SlotReason.past && slot.reason != SlotReason.horizon) ...[
                const SizedBox(height: 1),
                Text(
                  _reasonLabel,
                  maxLines: 1,
                  style: AppType.manrope(size: 9.5, weight: FontWeight.w700, color: AppColors.muted, height: 1.15),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(label, style: AppType.manrope(size: 12.5, color: AppColors.muted, weight: FontWeight.w600, height: 1.4)),
          ),
          Expanded(
            child: Text(value, style: AppType.manrope(size: 13.5, color: AppColors.ink, weight: FontWeight.w700, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

class _RefPreview extends StatelessWidget {
  const _RefPreview({required this.file, required this.onRemove});
  final XFile file;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 86,
      height: 86,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.file(
              File(file.path),
              width: 86,
              height: 86,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: 86,
                height: 86,
                color: AppColors.blush,
                alignment: Alignment.center,
                child: const Icon(Icons.image_outlined, size: 26, color: AppColors.muted),
              ),
            ),
          ),
          Positioned(
            right: -6,
            top: -6,
            child: Semantics(
              button: true,
              label: 'Quitar imagen ${file.name}',
              child: Material(
                color: AppColors.ink,
                shape: const CircleBorder(side: BorderSide(color: Colors.white, width: 2)),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onRemove,
                  child: const SizedBox(
                    width: 28,
                    height: 28,
                    child: Icon(Icons.close_rounded, size: 15, color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddRefTile extends StatelessWidget {
  const _AddRefTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Agregar foto de referencia',
      child: Material(
        color: AppColors.blush,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: 86,
            height: 86,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.rose, width: 1.4),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.add_a_photo_outlined, size: 22, color: AppColors.primary),
                const SizedBox(height: 4),
                Text('Agregar', style: AppType.manrope(size: 11, weight: FontWeight.w700, color: AppColors.inkSoft)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text, this.last = false});
  final IconData icon;
  final String text;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 16, color: AppColors.primary),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(text, style: AppType.manrope(size: 13.5, color: AppColors.ink, weight: FontWeight.w600, height: 1.45)),
          ),
        ],
      ),
    );
  }
}

class _NextStep extends StatelessWidget {
  const _NextStep({required this.num, required this.text});
  final String num;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(num, style: AppType.manrope(size: 11, weight: FontWeight.w800, color: AppColors.primary)),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(text, style: AppType.manrope(size: 13, color: AppColors.inkSoft, height: 1.55, weight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class _SuccessCheck extends StatefulWidget {
  @override
  State<_SuccessCheck> createState() => _SuccessCheckState();
}

class _SuccessCheckState extends State<_SuccessCheck> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (_controller.value == 0 && !_controller.isAnimating) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = Curves.easeOutBack.transform(Curves.easeOut.transform(_controller.value).clamp(0.0, 1.0));
          final ring = Curves.easeOut.transform(_controller.value);
          return SizedBox(
            width: 132,
            height: 132,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 100 + ring * 30,
                  height: 100 + ring * 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.success.withValues(alpha: 0.34 * (1 - ring * 0.6)), width: 1.6),
                  ),
                ),
                Transform.scale(
                  scale: 0.6 + 0.4 * t.clamp(0.0, 1.2),
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF3CAE84), AppColors.success, Color(0xFF1F7A5C)],
                      ),
                      boxShadow: [
                        BoxShadow(color: AppColors.success.withValues(alpha: 0.42), blurRadius: 30, spreadRadius: 2, offset: const Offset(0, 10)),
                      ],
                    ),
                    child: const Icon(Icons.check_rounded, size: 46, color: Colors.white),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
