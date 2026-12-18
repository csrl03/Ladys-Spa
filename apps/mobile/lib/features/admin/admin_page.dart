import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/backend.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../data/format.dart' as fmt;
import '../../data/recommendation.dart';
import '../../data/schedule.dart';
import '../../data/services.dart';
import '../../data/site.dart';
import '../../widgets/common.dart';

const List<String> _startOptions = [
  '09:00', '09:30', '10:00', '10:30', '11:00', '11:30', '12:00', '12:30', '13:00', '13:30',
  '14:00', '14:30', '15:00', '15:30', '16:00', '16:30', '17:00', '17:30',
];

const List<String> _endOptions = [
  '09:30', '10:00', '10:30', '11:00', '11:30', '12:00', '12:30', '13:00', '13:30', '14:00',
  '14:30', '15:00', '15:30', '16:00', '16:30', '17:00', '17:30', '18:00',
];

class AdminPage extends StatefulWidget {
  const AdminPage({super.key, required this.backend});

  final BookingBackend backend;

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final TextEditingController _passcodeCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _blockReasonCtrl = TextEditingController();

  bool _checking = true;
  bool _signedIn = false;
  bool _loginLoading = false;
  String? _loginError;

  late String _weekAnchor;
  List<Appointment> _appointments = const [];
  List<ScheduleBlock> _blocks = const [];
  bool _loadingData = false;
  String? _dataError;
  String? _actionError;
  bool _updatedOnce = false;

  String _blockDate = '';
  String _blockStart = '09:00';
  String _blockEnd = '10:00';
  String? _blockError;
  bool _blockSaving = false;

  Timer? _realtimeDebounce;
  void Function()? _unsub;

  BookingBackend get _backend => widget.backend;

  @override
  void initState() {
    super.initState();
    final today = bogotaNow().date;
    _weekAnchor = today;
    _blockDate = fmt.addDaysISO(today, 1);
    _checkSession();
  }

  @override
  void dispose() {
    _unsub?.call();
    _realtimeDebounce?.cancel();
    _passcodeCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _blockReasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkSession() async {
    var has = false;
    try {
      has = await _backend.adminHasSession();
    } catch (_) {
      has = false;
    }
    if (!mounted) return;
    setState(() {
      _signedIn = has;
      _checking = false;
    });
    if (has) {
      _subscribe();
      _loadWeek();
    }
  }

  void _subscribe() {
    _unsub?.call();
    _unsub = _backend.adminSubscribe(() {
      _realtimeDebounce?.cancel();
      _realtimeDebounce = Timer(const Duration(milliseconds: 180), () {
        if (mounted && _signedIn) _loadWeek(silent: true);
      });
    });
  }

  Future<void> _signIn() async {
    if (_loginLoading) return;
    setState(() {
      _loginLoading = true;
      _loginError = null;
    });
    try {
      if (_backend.mode == 'demo') {
        await _backend.adminSignIn(AdminCredentials(passcode: _passcodeCtrl.text));
      } else {
        await _backend.adminSignIn(AdminCredentials(email: _emailCtrl.text, password: _passwordCtrl.text));
      }
      if (!mounted) return;
      setState(() {
        _signedIn = true;
        _loginLoading = false;
        _loginError = null;
        _passwordCtrl.clear();
        _updatedOnce = false;
      });
      _subscribe();
      _loadWeek();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _loginLoading = false;
        _loginError = errorMessage(err, 'No pudimos iniciar sesión. Intenta de nuevo.');
      });
    }
  }

  Future<void> _signOut() async {
    _unsub?.call();
    _unsub = null;
    try {
      await _backend.adminSignOut();
    } catch (_) {
      // Local UI still signs out.
    }
    if (!mounted) return;
    setState(() {
      _signedIn = false;
      _appointments = const [];
      _blocks = const [];
      _dataError = null;
      _actionError = null;
      _passcodeCtrl.clear();
      _passwordCtrl.clear();
      _emailCtrl.clear();
    });
  }

  Future<void> _loadWeek({bool silent = false}) async {
    final dates = weekDates(_weekAnchor);
    if (!silent) {
      setState(() {
        _loadingData = true;
        _dataError = null;
      });
    }
    try {
      final results = await Future.wait([
        _backend.adminListAppointments(dates.first, dates.last),
        _backend.adminListBlocks(dates.first, dates.last),
      ]);
      if (!mounted) return;
      setState(() {
        _appointments = results[0] as List<Appointment>;
        _blocks = results[1] as List<ScheduleBlock>;
        _loadingData = false;
        _dataError = null;
        _updatedOnce = true;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _loadingData = false;
        _dataError = errorMessage(err, 'No pudimos cargar la agenda de la semana. Intenta de nuevo.');
      });
    }
  }

  void _moveWeek(int deltaDays) {
    setState(() {
      _weekAnchor = fmt.addDaysISO(_weekAnchor, deltaDays);
      _updatedOnce = false;
    });
    _loadWeek();
  }

  Future<void> _updateStatus(Appointment appt, AppointmentStatus status) async {
    try {
      await _backend.adminUpdateStatus(appt.id, status);
      if (!mounted) return;
      showAppSnack(context, 'Cita de ${appt.customerName}: ${fmt.kStatusMeta[status]!.label.toLowerCase()}.');
      _loadWeek(silent: true);
    } catch (err) {
      if (!mounted) return;
      setState(() => _actionError = errorMessage(err, 'No pudimos actualizar el estado de la cita.'));
    }
  }

  Future<void> _addBlock() async {
    setState(() {
      _blockSaving = true;
      _blockError = null;
    });
    try {
      await _backend.adminAddBlock(NewBlockInput(
        date: _blockDate,
        startTime: _blockStart,
        endTime: _blockEnd,
        reason: _blockReasonCtrl.text,
      ));
      if (!mounted) return;
      _blockReasonCtrl.clear();
      setState(() => _blockSaving = false);
      showAppSnack(context, 'Bloqueo agregado. Ese horario ya no está disponible para reservas.');
      _loadWeek(silent: true);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _blockSaving = false;
        _blockError = errorMessage(err, 'No pudimos crear el bloqueo.');
      });
    }
  }

  Future<void> _deleteBlock(ScheduleBlock block) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Eliminar este bloqueo?'),
        content: Text(
          '${fmt.capitalize(fmt.dateLongEs(block.date))} · ${fmt.timeRange12(block.startTime, block.endTime)}\n${block.reason}\n\nEl horario volverá a estar disponible para reservas inmediatamente.',
          style: AppType.manrope(size: 14, color: AppColors.inkSoft, height: 1.55),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Cancelar', style: AppType.manrope(size: 14, weight: FontWeight.w700, color: AppColors.inkSoft)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(backgroundColor: const Color(0xFFFBE4E6), foregroundColor: const Color(0xFFB23A48)),
            child: Text('Sí, eliminar', style: AppType.manrope(size: 14, weight: FontWeight.w800, color: const Color(0xFFB23A48))),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _backend.adminDeleteBlock(block.id);
      if (!mounted) return;
      showAppSnack(context, 'Bloqueo eliminado. El horario quedó libre otra vez.');
      _loadWeek(silent: true);
    } catch (err) {
      if (!mounted) return;
      setState(() => _actionError = errorMessage(err, 'No pudimos eliminar el bloqueo.'));
    }
  }

  Future<void> _pickBlockDate() async {
    final today = bogotaNow().date;
    final now = fmt.parseISODate(_blockDate.isEmpty ? today : _blockDate);
    final first = fmt.parseISODate(today);
    final picked = await showDatePicker(
      context: context,
      initialDate: now.isBefore(first) ? first : now,
      firstDate: first,
      lastDate: fmt.parseISODate(fmt.addDaysISO(today, 120)),
      helpText: 'Fecha del bloqueo',
      cancelText: 'Cancelar',
      confirmText: 'Elegir',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _blockDate = fmt.toISODate(picked);
      _blockError = null;
    });
  }

  void _openDetail(Appointment appt) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _AdminDetailSheet(
        appt: appt,
        onClose: () => Navigator.of(sheetContext).pop(),
        onAction: (status) {
          Navigator.of(sheetContext).pop();
          _updateStatus(appt, status);
        },
      ),
    );
  }

  // -------------------------------------------------------------------- build
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: Column(
        children: [
          _buildTopBar(),
          Expanded(
            child: _checking
                ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                : (_signedIn ? _buildDashboard() : _buildLogin()),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    final topInset = MediaQuery.paddingOf(context).top;
    return Container(
      color: AppColors.ink,
      padding: EdgeInsets.fromLTRB(4, topInset + 6, 8, 10),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Volver',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 21),
          ),
          const LogoMedallion(size: 32, onDark: true),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Panel administrativo', style: AppType.manrope(size: 13.5, weight: FontWeight.w800, color: Colors.white, height: 1.2)),
                Text(
                  _backend.mode == 'demo' ? 'Modo demo' : 'Supabase · en la nube',
                  style: AppType.manrope(size: 10.5, weight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.55), height: 1.3),
                ),
              ],
            ),
          ),
          if (_signedIn) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(color: AppColors.neonCyan.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(999)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 6, height: 6, decoration: const BoxDecoration(color: AppColors.neonCyan, shape: BoxShape.circle)),
                  const SizedBox(width: 5),
                  Text('EN VIVO', style: AppType.manrope(size: 9.5, weight: FontWeight.w800, letterSpacing: 1.2, color: AppColors.neonCyan)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Cerrar sesión',
              onPressed: _signOut,
              icon: const Icon(Icons.logout_rounded, color: Colors.white, size: 20),
            ),
          ],
        ],
      ),
    );
  }

  // -------------------------------------------------------------------- login
  Widget _buildLogin() {
    final isDemo = _backend.mode == 'demo';
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 30),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: AppCard(
            padding: const EdgeInsets.all(24),
            radius: 28,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: LogoMedallion(size: 68)),
                const SizedBox(height: 14),
                const Center(child: Eyebrow('Acceso administrativo', line: false)),
                const SizedBox(height: 8),
                Text("Agenda Lady's", textAlign: TextAlign.center, style: AppType.display(size: 34, weight: FontWeight.w600, height: 1.0)),
                const SizedBox(height: 8),
                Text(
                  'Inicia sesión para gestionar citas, confirmar reservas y bloquear horarios.',
                  textAlign: TextAlign.center,
                  style: AppType.manrope(size: 13.5, color: AppColors.inkSoft, height: 1.6),
                ),
                const SizedBox(height: 18),
                if (isDemo) ...[
                  AlertBox(message: 'Modo demo · Código de acceso: ${Site.demoAdminPasscode}', kind: AlertKind.info),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Código de acceso',
                    controller: _passcodeCtrl,
                    hint: '••••••••',
                    obscureText: true,
                    errorText: _loginError,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _signIn(),
                    onChanged: (_) {
                      if (_loginError != null) setState(() => _loginError = null);
                    },
                  ),
                ] else ...[
                  AppTextField(
                    label: 'Correo electrónico',
                    controller: _emailCtrl,
                    hint: 'admin@ladysspa.co',
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) {
                      if (_loginError != null) setState(() => _loginError = null);
                    },
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Contraseña',
                    controller: _passwordCtrl,
                    hint: '••••••••',
                    obscureText: true,
                    errorText: _loginError,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _signIn(),
                    onChanged: (_) {
                      if (_loginError != null) setState(() => _loginError = null);
                    },
                  ),
                ],
                const SizedBox(height: 18),
                SpaButton(
                  label: 'Entrar al panel',
                  icon: Icons.lock_open_rounded,
                  size: SpaButtonSize.lg,
                  expanded: true,
                  loading: _loginLoading,
                  enabled: !_loginLoading,
                  onPressed: _signIn,
                ),
                const SizedBox(height: 12),
                Text(
                  'Los datos de la demo son ficticios y viven solo en este dispositivo.',
                  textAlign: TextAlign.center,
                  style: AppType.manrope(size: 11.5, color: AppColors.muted, height: 1.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- dashboard
  Widget _buildDashboard() {
    final dates = weekDates(_weekAnchor);
    final from = dates.first;
    final to = dates.last;
    final today = bogotaNow().date;
    final isCurrentWeek = dates.contains(today);

    var pending = 0;
    var estimatedIncome = 0;
    var busyMinutes = 0;
    for (final a in _appointments) {
      if (a.status == AppointmentStatus.pending) pending++;
      if (a.status == AppointmentStatus.pending || a.status == AppointmentStatus.confirmed || a.status == AppointmentStatus.completed) {
        estimatedIncome += a.servicePriceCop;
        busyMinutes += a.serviceDurationMin;
      }
    }
    var openMinutes = 0;
    for (final d in dates) {
      for (final h in kSeedBusinessHours) {
        if (h.weekday == fmt.weekdayOfISO(d)) openMinutes += fmt.timeToMinutes(h.endTime) - fmt.timeToMinutes(h.startTime);
      }
    }
    final occupancy = openMinutes == 0 ? 0 : ((busyMinutes / openMinutes) * 100).round().clamp(0, 100);

    final grouped = <String, List<Appointment>>{};
    for (final a in _appointments) {
      grouped.putIfAbsent(a.date, () => []).add(a);
    }
    final groupedDates = grouped.keys.toList()..sort();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 34),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Agenda inteligente'),
              const SizedBox(height: 8),
              Text('Hola, administradora.', style: AppType.display(size: 34, weight: FontWeight.w600, height: 1.0)),
              const SizedBox(height: 8),
              Text(
                'Así luce tu semana. Las citas nuevas aparecen aquí en tiempo real.',
                style: AppType.manrope(size: 13.5, color: AppColors.inkSoft, height: 1.6),
              ),
              const SizedBox(height: 16),
              // ------------------------------------------------ week navigation
              AppCard(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Semana anterior',
                      onPressed: () => _moveWeek(-7),
                      icon: const Icon(Icons.chevron_left_rounded, color: AppColors.ink),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            'Semana del ${fmt.dateShortEs(from)} al ${fmt.dateShortEs(to)}',
                            textAlign: TextAlign.center,
                            style: AppType.manrope(size: 13.5, weight: FontWeight.w800, color: AppColors.ink, height: 1.3),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${fmt.parseISODate(from).year}${isCurrentWeek ? ' · Semana actual' : ''}',
                            style: AppType.manrope(size: 11.5, color: AppColors.muted, weight: FontWeight.w600),
                          ),
                          if (!isCurrentWeek)
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _weekAnchor = today;
                                  _updatedOnce = false;
                                });
                                _loadWeek();
                              },
                              style: TextButton.styleFrom(minimumSize: const Size(44, 32), padding: const EdgeInsets.symmetric(horizontal: 10)),
                              child: Text('Volver a hoy', style: AppType.manrope(size: 12, weight: FontWeight.w800, color: AppColors.primary)),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Semana siguiente',
                      onPressed: () => _moveWeek(7),
                      icon: const Icon(Icons.chevron_right_rounded, color: AppColors.ink),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // ----------------------------------------------------------- KPIs
              LayoutBuilder(
                builder: (context, constraints) {
                  final w = (constraints.maxWidth - 10) / 2;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      SizedBox(width: w, child: _KpiCard(label: 'Citas de la semana', value: '${_appointments.length}', icon: Icons.event_note_outlined, tone: AppColors.primary)),
                      SizedBox(width: w, child: _KpiCard(label: 'Pendientes por confirmar', value: '$pending', icon: Icons.hourglass_bottom_rounded, tone: const Color(0xFFB7791F))),
                      SizedBox(width: w, child: _KpiCard(label: 'Ingresos estimados', value: fmt.formatCop(estimatedIncome), icon: Icons.payments_outlined, tone: AppColors.success, small: true)),
                      SizedBox(width: w, child: _KpiCard(label: 'Ocupación de la semana', value: '$occupancy%', icon: Icons.pie_chart_outline_rounded, tone: AppColors.gold)),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              if (_actionError != null) ...[
                AlertBox(message: _actionError!, kind: AlertKind.error, action: () => setState(() => _actionError = null), actionLabel: 'Cerrar'),
                const SizedBox(height: 10),
              ],
              if (_dataError != null) ...[
                AlertBox(message: _dataError!, kind: AlertKind.error, action: () => _loadWeek(), actionLabel: 'Reintentar'),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 8),
              // ------------------------------------------------ appointments list
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Eyebrow('Detalle de la semana', line: false),
                        const SizedBox(height: 4),
                        Text('Agenda de citas', style: AppType.display(size: 28, weight: FontWeight.w600, height: 1.05)),
                      ],
                    ),
                  ),
                  if (_loadingData)
                    const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.primary))
                  else
                    IconButton(
                      tooltip: 'Actualizar',
                      onPressed: () => _loadWeek(),
                      icon: const Icon(Icons.refresh_rounded, size: 21, color: AppColors.inkSoft),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (!_updatedOnce && _loadingData)
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(height: 86, decoration: BoxDecoration(color: AppColors.blush, borderRadius: BorderRadius.circular(22))),
                  )
              else if (groupedDates.isEmpty)
                AppCard(
                  color: AppColors.blush,
                  shadow: false,
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        child: const Icon(Icons.event_busy_outlined, size: 25, color: AppColors.primary),
                      ),
                      const SizedBox(height: 10),
                      Text('No hay citas para mostrar', style: AppType.manrope(size: 15.5, weight: FontWeight.w800, color: AppColors.ink)),
                      const SizedBox(height: 4),
                      Text(
                        'Cuando alguien reserve en la web o en la app, la cita aparecerá aquí en tiempo real.',
                        textAlign: TextAlign.center,
                        style: AppType.manrope(size: 13, color: AppColors.inkSoft, height: 1.55),
                      ),
                    ],
                  ),
                )
              else
                for (final date in groupedDates) ...[
                  _DayHeader(date: date, today: today, count: grouped[date]!.length),
                  const SizedBox(height: 8),
                  for (final appt in grouped[date]!) ...[
                    _AdminApptTile(appt: appt, onTap: () => _openDetail(appt)),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 6),
                ],
              const SizedBox(height: 14),
              // ---------------------------------------------------------- blocks
              const Eyebrow('Disponibilidad', line: false),
              const SizedBox(height: 4),
              Text('Bloqueos de la semana', style: AppType.display(size: 27, weight: FontWeight.w600, height: 1.05)),
              const SizedBox(height: 6),
              Text(
                'Los horarios bloqueados dejan de estar disponibles para las clientas en la web y la app.',
                style: AppType.manrope(size: 13, color: AppColors.inkSoft, height: 1.55),
              ),
              const SizedBox(height: 12),
              if (_blocks.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: AppColors.blush, borderRadius: BorderRadius.circular(16)),
                  child: Text(
                    'No hay bloqueos programados esta semana.',
                    style: AppType.manrope(size: 13, color: AppColors.inkSoft, weight: FontWeight.w600),
                  ),
                )
              else
                for (final block in _blocks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.rose)),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(color: const Color(0xFFE3D5E8).withValues(alpha: 0.6), shape: BoxShape.circle),
                            child: const Icon(Icons.block_rounded, size: 18, color: Color(0xFF6B4A7A)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${fmt.capitalize(fmt.dateLongEs(block.date))} · ${fmt.timeRange12(block.startTime, block.endTime)}',
                                  style: AppType.manrope(size: 13, weight: FontWeight.w800, color: AppColors.ink, height: 1.35),
                                ),
                                const SizedBox(height: 1),
                                Text(block.reason, style: AppType.manrope(size: 12, color: AppColors.inkSoft, height: 1.35)),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Eliminar bloqueo',
                            onPressed: () => _deleteBlock(block),
                            icon: const Icon(Icons.delete_outline_rounded, size: 20, color: Color(0xFFB23A48)),
                          ),
                        ],
                      ),
                    ),
                  ),
              const SizedBox(height: 12),
              _buildBlockForm(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBlockForm() {
    final today = bogotaNow().date;
    final displayDate = _blockDate.isEmpty ? 'Elige una fecha' : '${fmt.capitalize(fmt.dateLongEs(_blockDate))} ${_blockDate.substring(0, 4)}';
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
                child: const Icon(Icons.lock_clock_outlined, size: 19, color: AppColors.primary),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text('Bloquear horario', style: AppType.display(size: 25, weight: FontWeight.w600, height: 1.05))),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Crea un bloqueo para descansos, capacitaciones o citas internas. Se aplica a cualquier servicio que se cruce con ese rango.',
            style: AppType.manrope(size: 12.5, color: AppColors.inkSoft, height: 1.55),
          ),
          const SizedBox(height: 14),
          Text('Fecha', style: AppType.manrope(size: 13, weight: FontWeight.w700, color: AppColors.ink)),
          const SizedBox(height: 7),
          InkWell(
            onTap: _pickBlockDate,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: AppColors.blush, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.rose, width: 1.5)),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_outlined, size: 17, color: AppColors.primary),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      displayDate,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.manrope(size: 14, weight: FontWeight.w600, color: AppColors.ink),
                    ),
                  ),
                  const Icon(Icons.expand_more_rounded, size: 20, color: AppColors.muted),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Inicio', style: AppType.manrope(size: 13, weight: FontWeight.w700, color: AppColors.ink)),
                    const SizedBox(height: 7),
                    _TimeDropdown(
                      value: _blockStart,
                      options: _startOptions,
                      onChanged: (v) {
                        setState(() {
                          _blockStart = v;
                          if (fmt.timeToMinutes(_blockEnd) <= fmt.timeToMinutes(v)) {
                            _blockEnd = fmt.minutesToTime(fmt.timeToMinutes(v) + 60);
                          }
                          _blockError = null;
                        });
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Fin', style: AppType.manrope(size: 13, weight: FontWeight.w700, color: AppColors.ink)),
                    const SizedBox(height: 7),
                    _TimeDropdown(
                      value: _blockEnd,
                      options: _endOptions,
                      onChanged: (v) {
                        setState(() {
                          _blockEnd = v;
                          _blockError = null;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Motivo',
            optional: true,
            controller: _blockReasonCtrl,
            hint: 'Ej. Capacitación, descanso, cita médica…',
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) {
              if (_blockError != null) setState(() => _blockError = null);
            },
          ),
          if (_blockError != null) ...[
            const SizedBox(height: 8),
            AlertBox(message: _blockError!, kind: AlertKind.error),
          ],
          const SizedBox(height: 12),
          SpaButton(
            label: 'Agregar bloqueo',
            icon: Icons.block_rounded,
            expanded: true,
            loading: _blockSaving,
            enabled: !_blockSaving,
            onPressed: _addBlock,
          ),
          const SizedBox(height: 8),
          Text(
            'Los bloqueos se sincronizan en tiempo real con la agenda de las clientas.',
            style: AppType.manrope(size: 11.5, color: AppColors.muted, height: 1.45),
          ),
          // Referenced so the analyzer keeps today's helper meaningful for default dates.
          Offstage(child: Text(today.isEmpty ? '' : '')),
        ],
      ),
    );
  }
}

class _TimeDropdown extends StatelessWidget {
  const _TimeDropdown({required this.value, required this.options, required this.onChanged});

  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: AppColors.blush, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.rose, width: 1.5)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: options.contains(value) ? value : null,
          isExpanded: true,
          icon: const Icon(Icons.expand_more_rounded, size: 20, color: AppColors.muted),
          dropdownColor: AppColors.cream,
          borderRadius: BorderRadius.circular(16),
          style: AppType.manrope(size: 14, weight: FontWeight.w700, color: AppColors.ink),
          items: [
            for (final o in options)
              DropdownMenuItem<String>(value: o, child: Text('${fmt.time12(o)} · $o')),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.label, required this.value, required this.icon, required this.tone, this.small = false});

  final String label;
  final String value;
  final IconData icon;
  final Color tone;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: tone.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: Icon(icon, size: 16, color: tone),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: AppType.manrope(size: 11.5, weight: FontWeight.w700, color: AppColors.inkSoft, height: 1.3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppType.manrope(
                size: small ? 21 : 26,
                weight: FontWeight.w800,
                color: AppColors.ink,
                height: 1.15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.date, required this.today, required this.count});
  final String date;
  final String today;
  final int count;

  @override
  Widget build(BuildContext context) {
    final isToday = date == today;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isToday ? AppColors.primary : AppColors.blush,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            fmt.capitalize(fmt.formatRelativeDay(date, today)),
            style: AppType.manrope(size: 11.5, weight: FontWeight.w800, color: isToday ? Colors.white : AppColors.inkSoft),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            '${fmt.capitalize(fmt.dateLongEs(date))} · $count ${count == 1 ? 'cita' : 'citas'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.manrope(size: 12.5, weight: FontWeight.w700, color: AppColors.inkSoft),
          ),
        ),
      ],
    );
  }
}

class _AdminApptTile extends StatelessWidget {
  const _AdminApptTile({required this.appt, required this.onTap});
  final Appointment appt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final design = getDesignById(appt.recommendationKey);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      radius: 22,
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(fmt.time12(appt.startTime), style: AppType.manrope(size: 12, weight: FontWeight.w800, color: AppColors.ink, height: 1.25)),
                const SizedBox(height: 2),
                Text('hasta ${fmt.time12(appt.endTime)}', style: AppType.manrope(size: 10, weight: FontWeight.w600, color: AppColors.muted, height: 1.25)),
              ],
            ),
          ),
          Container(width: 1, height: 44, color: AppColors.rose, margin: const EdgeInsets.symmetric(horizontal: 10)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(appt.customerName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.manrope(size: 14, weight: FontWeight.w800, color: AppColors.ink, height: 1.3)),
                const SizedBox(height: 2),
                Text(
                  '${appt.serviceName}${design != null ? ' · ${design.name}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.manrope(size: 12, weight: FontWeight.w600, color: AppColors.inkSoft, height: 1.35),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Icon(Icons.phone_iphone_rounded, size: 12, color: AppColors.muted),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        fmt.formatPhone(appt.customerPhone),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.manrope(size: 11, weight: FontWeight.w600, color: AppColors.muted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StatusPill(status: appt.status, fontSize: 11),
              const SizedBox(height: 6),
              Text(fmt.formatCop(appt.servicePriceCop), style: AppType.manrope(size: 12.5, weight: FontWeight.w800, color: AppColors.primary)),
              const SizedBox(height: 2),
              const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.muted),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Admin detail sheet
// ---------------------------------------------------------------------------
class _AdminDetailSheet extends StatelessWidget {
  const _AdminDetailSheet({required this.appt, required this.onClose, required this.onAction});

  final Appointment appt;
  final VoidCallback onClose;
  final ValueChanged<AppointmentStatus> onAction;

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.sizeOf(context).height * 0.92;
    final design = getDesignById(appt.recommendationKey);
    final sourceLabel = switch (appt.source) {
      AppointmentSource.android => 'App Android',
      AppointmentSource.web => 'Web',
      AppointmentSource.admin => 'Panel administrativo',
    };
    final created = DateTime.tryParse(appt.createdAt)?.toUtc().subtract(const Duration(hours: 5));

    final primaryAction = switch (appt.status) {
      AppointmentStatus.pending => (AppointmentStatus.confirmed, 'Confirmar cita', Icons.check_circle_outline_rounded),
      AppointmentStatus.confirmed => (AppointmentStatus.completed, 'Marcar como atendida', Icons.task_alt_rounded),
      _ => null,
    };

    return Container(
      constraints: BoxConstraints(maxHeight: maxH),
      decoration: const BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.rose, borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  StatusPill(status: appt.status),
                  const SizedBox(width: 8),
                  Text('Cita #${fmt.shortCode(appt.id)}', style: AppType.manrope(size: 12, weight: FontWeight.w700, color: AppColors.muted, letterSpacing: 0.4)),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: onClose,
                    icon: const Icon(Icons.close_rounded, color: AppColors.inkSoft),
                  ),
                ],
              ),
              Text(appt.customerName, style: AppType.display(size: 31, weight: FontWeight.w600, height: 1.02)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Pill(label: fmt.formatPhone(appt.customerPhone), icon: Icons.phone_iphone_rounded, fontSize: 11.5, color: AppColors.ink, background: AppColors.blush),
                  if (appt.customerEmail.isNotEmpty)
                    Pill(label: appt.customerEmail, icon: Icons.mail_outline_rounded, fontSize: 11.5, color: AppColors.ink, background: AppColors.blush),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: AppColors.rose)),
                child: Column(
                  children: [
                    _DetailRow(label: 'Servicio', value: appt.serviceName),
                    _DetailRow(label: 'Fecha y hora', value: '${fmt.capitalize(fmt.dateLongEs(appt.date))} · ${fmt.timeRange12(appt.startTime, appt.endTime)}'),
                    _DetailRow(label: 'Duración', value: fmt.durationLabel(appt.serviceDurationMin)),
                    _DetailRow(label: 'Valor de referencia', value: fmt.formatCop(appt.servicePriceCop)),
                    _DetailRow(label: 'Origen', value: sourceLabel),
                    if (created != null) _DetailRow(label: 'Creada', value: '${created.day.toString().padLeft(2, '0')}/${created.month.toString().padLeft(2, '0')}/${created.year} · ${fmt.time12(fmt.minutesToTime(created.hour * 60 + created.minute))}'),
                    _DetailRow(label: 'Teléfono', value: fmt.formatPhone(appt.customerPhone), last: true),
                  ],
                ),
              ),
              if (appt.recommendationKey != null && appt.recommendationKey!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.blush, borderRadius: BorderRadius.circular(18)),
                  child: Row(
                    children: [
                      if (design != null) ...[
                        ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.asset(design.image, width: 46, height: 54, fit: BoxFit.cover)),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('LOOK DEL STYLE FINDER', style: AppType.eyebrow(color: AppColors.primary, size: 9.5)),
                            const SizedBox(height: 2),
                            Text(
                              design != null ? '${design.name} · ${design.subtitle}' : appt.recommendationKey!,
                              style: AppType.manrope(size: 13.5, weight: FontWeight.w800, color: AppColors.ink, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text('INDICACIONES DE LA CLIENTA', style: AppType.eyebrow(color: AppColors.muted, size: 10)),
              const SizedBox(height: 5),
              Text(
                appt.notes.isEmpty ? 'Sin indicaciones adicionales.' : appt.notes,
                style: AppType.manrope(size: 13.5, color: appt.notes.isEmpty ? AppColors.muted : AppColors.inkSoft, height: 1.6),
              ),
              const SizedBox(height: 14),
              Text('IMÁGENES DE REFERENCIA', style: AppType.eyebrow(color: AppColors.muted, size: 10)),
              const SizedBox(height: 7),
              if (appt.references.isEmpty)
                Text('La clienta no adjuntó imágenes.', style: AppType.manrope(size: 13, color: AppColors.muted))
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final ref in appt.references)
                      ReferenceThumb(
                        reference: ref,
                        size: 88,
                        radius: 14,
                        onTap: () => _showReference(context, ref),
                      ),
                  ],
                ),
              const SizedBox(height: 18),
              Text('CAMBIAR ESTADO', style: AppType.eyebrow(color: AppColors.muted, size: 10)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (primaryAction != null)
                    SpaButton(
                      label: primaryAction.$2,
                      icon: primaryAction.$3,
                      onPressed: () => onAction(primaryAction.$1),
                    ),
                  if (appt.status == AppointmentStatus.pending || appt.status == AppointmentStatus.confirmed) ...[
                    SpaButton(
                      label: 'Cancelar cita',
                      icon: Icons.close_rounded,
                      variant: SpaButtonVariant.dangerSoft,
                      size: SpaButtonSize.sm,
                      onPressed: () => onAction(AppointmentStatus.cancelled),
                    ),
                    SpaButton(
                      label: 'Marcar como no asistió',
                      icon: Icons.person_off_outlined,
                      variant: SpaButtonVariant.soft,
                      size: SpaButtonSize.sm,
                      onPressed: () => onAction(AppointmentStatus.noShow),
                    ),
                  ] else
                    SpaButton(
                      label: 'Reabrir como pendiente',
                      icon: Icons.replay_rounded,
                      variant: SpaButtonVariant.soft,
                      size: SpaButtonSize.sm,
                      onPressed: () => onAction(AppointmentStatus.pending),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showReference(BuildContext context, AppointmentReference ref) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Cerrar',
                onPressed: () => Navigator.of(dialogContext).pop(),
                style: IconButton.styleFrom(backgroundColor: Colors.white),
                icon: const Icon(Icons.close_rounded, color: AppColors.ink),
              ),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Container(
                color: AppColors.blush,
                constraints: const BoxConstraints(maxHeight: 460),
                width: double.infinity,
                child: ReferenceThumb(reference: ref, size: 320, radius: 24),
              ),
            ),
            const SizedBox(height: 10),
            Text(ref.name, textAlign: TextAlign.center, style: AppType.manrope(size: 13, weight: FontWeight.w700, color: Colors.white)),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value, this.last = false});
  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 122,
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
