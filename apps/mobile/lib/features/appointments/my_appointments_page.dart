import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../core/backend.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../data/format.dart' as fmt;
import '../../data/recommendation.dart';
import '../../data/schedule.dart';
import '../../data/site.dart';
import '../../widgets/common.dart';

class MyAppointmentsPage extends StatefulWidget {
  const MyAppointmentsPage({super.key, required this.coordinator});

  final AppCoordinator coordinator;

  @override
  State<MyAppointmentsPage> createState() => _MyAppointmentsPageState();
}

class _MyAppointmentsPageState extends State<MyAppointmentsPage> {
  final TextEditingController _phoneCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  List<Appointment> _results = const [];
  bool _searched = false;
  bool _loading = false;
  String? _lookupError;
  String? _actionError;
  String? _notice;
  String? _confirmCancelId;
  String? _cancellingId;
  String? _lastPhone;
  int _lastSeenLookupNonce = 0;
  Timer? _realtimeDebounce;
  void Function()? _unsub;

  BookingBackend get _backend => widget.coordinator.backend;

  @override
  void initState() {
    super.initState();
    _lastSeenLookupNonce = widget.coordinator.lookupNonce;
    widget.coordinator.addListener(_onCoordinator);
    _unsub = _backend.subscribeAvailability(_onAvailabilityEvent);
    final pending = widget.coordinator.pendingLookupPhone;
    if (pending != null && pending.isNotEmpty) {
      _phoneCtrl.text = pending;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runLookup(pending);
      });
    }
  }

  @override
  void dispose() {
    widget.coordinator.removeListener(_onCoordinator);
    _unsub?.call();
    _realtimeDebounce?.cancel();
    _phoneCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onCoordinator() {
    if (widget.coordinator.lookupNonce == _lastSeenLookupNonce) return;
    _lastSeenLookupNonce = widget.coordinator.lookupNonce;
    final phone = widget.coordinator.pendingLookupPhone;
    if (phone == null || phone.isEmpty) return;
    _phoneCtrl.text = phone;
    _runLookup(phone);
  }

  void _onAvailabilityEvent() {
    final phone = _lastPhone;
    if (phone == null || phone.isEmpty) return;
    _realtimeDebounce?.cancel();
    _realtimeDebounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) _runLookup(phone, silent: true);
    });
  }

  Future<void> _runLookup(String rawPhone, {bool silent = false}) async {
    final digits = fmt.normalizeCoPhone(rawPhone);
    if (!RegExp(r'^3\d{9}$').hasMatch(digits)) {
      if (!silent) {
        setState(() {
          _lookupError = 'Escribe el celular colombiano de 10 dígitos con el que agendaste.';
          _searched = false;
          _results = const [];
        });
      }
      return;
    }
    if (!silent) {
      setState(() {
        _lookupError = null;
        _actionError = null;
        _loading = true;
        _notice = null;
        _confirmCancelId = null;
      });
    }
    _lastPhone = digits;
    try {
      final list = await _backend.lookupAppointments(digits);
      if (!mounted) return;
      setState(() {
        _results = list;
        _searched = true;
        _loading = false;
        if (!silent) {
          _notice = null;
        }
      });
    } catch (err) {
      if (!mounted) return;
      if (!silent) {
        setState(() {
          _lookupError = errorMessage(err, 'No pudimos consultar tus citas. Intenta de nuevo.');
          _searched = false;
          _loading = false;
        });
      }
    }
  }

  Future<void> _handleCancel(Appointment appt) async {
    setState(() {
      _cancellingId = appt.id;
      _actionError = null;
      _notice = null;
    });
    try {
      final updated = await _backend.cancelAppointment(appt.id, fmt.normalizeCoPhone(_phoneCtrl.text));
      if (!mounted) return;
      setState(() {
        _results = _results
            .map((a) => a.id == appt.id ? a.copyWith(status: updated.status, canCancel: false) : a)
            .toList();
        _notice = 'Tu cita #${fmt.shortCode(appt.id)} fue cancelada. El horario quedó libre nuevamente.';
        _cancellingId = null;
        _confirmCancelId = null;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _actionError = errorMessage(err, 'No pudimos cancelar tu cita. Escríbenos por WhatsApp.');
        _cancellingId = null;
        _confirmCancelId = null;
      });
    }
  }

  void _useDemoPhone() {
    _phoneCtrl.text = Site.demoLookupPhone;
    _runLookup(Site.demoLookupPhone);
  }

  bool _isUpcoming(Appointment appt, String today, int minutes) {
    if (appt.status != AppointmentStatus.pending && appt.status != AppointmentStatus.confirmed) return false;
    if (appt.date.compareTo(today) > 0) return true;
    if (appt.date == today) return fmt.timeToMinutes(appt.startTime) >= minutes;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final now = bogotaNow();
    final upcoming = <Appointment>[];
    final history = <Appointment>[];
    for (final appt in _results) {
      if (_isUpcoming(appt, now.date, now.minutes)) {
        upcoming.add(appt);
      } else {
        history.add(appt);
      }
    }
    upcoming.sort((a, b) => '${a.date}${a.startTime}'.compareTo('${b.date}${b.startTime}'));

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
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 34),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Eyebrow('Mis citas'),
                    const SizedBox(height: 10),
                    Text.rich(
                      TextSpan(
                        style: AppType.display(size: 38, weight: FontWeight.w500, height: 0.98, letterSpacing: -0.6),
                        children: [
                          const TextSpan(text: 'Tus citas, '),
                          TextSpan(
                            text: 'a la mano',
                            style: AppType.display(size: 38, weight: FontWeight.w500, italic: true, color: AppColors.primary, height: 0.98, letterSpacing: -0.6),
                          ),
                          const TextSpan(text: '.'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Consulta el estado de tus reservas, revisa los detalles de tu diseño y cancela si tus planes cambian.',
                      style: AppType.manrope(size: 14.5, color: AppColors.inkSoft, height: 1.66),
                    ),
                    const SizedBox(height: 18),
                    _buildLookupCard(),
                    const SizedBox(height: 16),
                    _buildResults(upcoming, history),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLookupCard() {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Consulta segura', line: false),
          const SizedBox(height: 6),
          Text('Encuentra tus citas', style: AppType.display(size: 27, weight: FontWeight.w600, height: 1.05)),
          const SizedBox(height: 6),
          Text(
            'Escribe el mismo número de WhatsApp que usaste al agendar. No necesitas crear una cuenta.',
            style: AppType.manrope(size: 13.5, color: AppColors.inkSoft, height: 1.55),
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Tu número de WhatsApp',
            controller: _phoneCtrl,
            hint: 'Ej. 300 123 4567',
            prefixText: '+57 ',
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.search,
            autofillHints: const [AutofillHints.telephoneNumber],
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d\s+-]')), LengthLimitingTextInputFormatter(16)],
            onChanged: (_) {
              if (_lookupError != null) setState(() => _lookupError = null);
            },
            onFieldSubmitted: (_) => _runLookup(_phoneCtrl.text),
          ),
          const SizedBox(height: 10),
          SpaButton(
            label: 'Consultar',
            icon: Icons.search_rounded,
            expanded: true,
            loading: _loading,
            enabled: !_loading,
            onPressed: () => _runLookup(_phoneCtrl.text),
          ),
          if (_lookupError != null) ...[
            const SizedBox(height: 10),
            AlertBox(message: _lookupError!, kind: AlertKind.error),
          ],
          if (_backend.mode == 'demo') ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              decoration: BoxDecoration(color: AppColors.blush, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.rose)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Icon(Icons.info_outline_rounded, size: 17, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: AppType.manrope(size: 12.5, color: AppColors.inkSoft, height: 1.45),
                        children: const [
                          TextSpan(text: 'Modo demo: prueba con '),
                          TextSpan(text: Site.demoLookupPhone, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                          TextSpan(text: '.'),
                        ],
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _useDemoPhone,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(44, 40),
                    ),
                    child: Text('Usar', style: AppType.manrope(size: 12.5, weight: FontWeight.w800, color: AppColors.primary)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          const _LookupStep(num: '1', text: 'Consulta tus citas próximas e históricas al instante.'),
          const _LookupStep(num: '2', text: 'Si tu cita está pendiente o confirmada, puedes cancelarla hasta 2 horas antes.'),
          const _LookupStep(num: '3', text: '¿Necesitas moverla o resolver una duda? Escríbenos por WhatsApp.'),
          const SizedBox(height: 4),
          SpaButton(
            label: 'Escribir al spa',
            icon: Icons.chat_bubble_outline_rounded,
            variant: SpaButtonVariant.outline,
            expanded: true,
            onPressed: () => openWhatsAppPlaceholder(context, 'Hola Lady’s Spa, necesito ayuda con una de mis citas.'),
          ),
        ],
      ),
    );
  }

  Widget _buildResults(List<Appointment> upcoming, List<Appointment> history) {
    if (_loading) {
      return Column(
        children: [
          for (var i = 0; i < 2; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                height: 178,
                decoration: BoxDecoration(color: AppColors.blush, borderRadius: BorderRadius.circular(24)),
              ),
            ),
        ],
      );
    }
    if (!_searched) {
      if (_lookupError != null) return const SizedBox.shrink();
      return _EmptyState(
        icon: Icons.calendar_month_outlined,
        title: 'Tu espacio te espera',
        text: 'Ingresa tu número de WhatsApp para ver tus citas, el diseño que elegiste y tu código de reserva.',
        actionLabel: 'Agendar mi primera cita',
        onAction: () => widget.coordinator.openBooking(),
      );
    }
    if (_results.isEmpty) {
      final shownPhone = fmt.formatPhone(fmt.normalizeCoPhone(_phoneCtrl.text));
      return _EmptyState(
        icon: Icons.event_busy_outlined,
        title: 'No encontramos citas',
        text: 'No hay reservas registradas con el número $shownPhone. Revisa que sea el mismo con el que agendaste o anímate a reservar tu próximo look.',
        actionLabel: 'Agendar una cita',
        onAction: () => widget.coordinator.openBooking(),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_notice != null) ...[
          AlertBox(message: _notice!, kind: AlertKind.success),
          const SizedBox(height: 10),
        ],
        if (_actionError != null) ...[
          AlertBox(message: _actionError!, kind: AlertKind.error, action: () => setState(() => _actionError = null), actionLabel: 'Cerrar'),
          const SizedBox(height: 10),
        ],
        if (upcoming.isNotEmpty) ...[
          _GroupTitle(label: 'Próximas citas', count: upcoming.length),
          const SizedBox(height: 8),
          for (final appt in upcoming) _buildCard(appt, upcoming: true),
          const SizedBox(height: 8),
        ],
        if (history.isNotEmpty) ...[
          _GroupTitle(label: 'Historial', count: history.length),
          const SizedBox(height: 8),
          for (final appt in history) _buildCard(appt, upcoming: false),
        ],
      ],
    );
  }

  Widget _buildCard(Appointment appt, {required bool upcoming}) {
    final waMessage = 'Hola Lady’s Spa, soy ${appt.customerName}. Quiero consultar sobre mi cita #${fmt.shortCode(appt.id)} '
        'de ${appt.serviceName} el ${fmt.dateLongEs(appt.date)} a las ${fmt.timeRange12(appt.startTime, appt.endTime)}.';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _ApptCard(
        appt: appt,
        confirmOpen: _confirmCancelId == appt.id,
        cancelling: _cancellingId == appt.id,
        onAskCancel: () {
          setState(() {
            _actionError = null;
            _notice = null;
            _confirmCancelId = appt.id;
          });
        },
        onDismissCancel: () => setState(() => _confirmCancelId = null),
        onConfirmCancel: () => _handleCancel(appt),
        onWhatsApp: () => openWhatsAppPlaceholder(context, waMessage),
        onBookAgain: () => widget.coordinator.openBooking(
          serviceSlug: appt.serviceSlug.isNotEmpty ? appt.serviceSlug : null,
        ),
      ),
    );
  }
}

class _LookupStep extends StatelessWidget {
  const _LookupStep({required this.num, required this.text});
  final String num;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(num, style: AppType.manrope(size: 11, weight: FontWeight.w800, color: AppColors.primary)),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(text, style: AppType.manrope(size: 12.5, color: AppColors.inkSoft, height: 1.5)),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: AppColors.blush,
      shadow: false,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
      child: Column(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: Icon(icon, size: 28, color: AppColors.primary),
          ),
          const SizedBox(height: 12),
          Text(title, style: AppType.display(size: 26, weight: FontWeight.w600, height: 1.05)),
          const SizedBox(height: 6),
          Text(text, textAlign: TextAlign.center, style: AppType.manrope(size: 13.5, color: AppColors.inkSoft, height: 1.6)),
          const SizedBox(height: 14),
          SpaButton(label: actionLabel, icon: Icons.calendar_month_outlined, size: SpaButtonSize.sm, onPressed: onAction),
        ],
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle({required this.label, required this.count});
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label, style: AppType.manrope(size: 14, weight: FontWeight.w800, color: AppColors.ink, letterSpacing: 0.1)),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(99)),
          child: Text('$count', style: AppType.manrope(size: 11, weight: FontWeight.w800, color: AppColors.primary)),
        ),
        const SizedBox(width: 10),
        const Expanded(child: Divider(color: AppColors.rose)),
      ],
    );
  }
}

class _ApptCard extends StatelessWidget {
  const _ApptCard({
    required this.appt,
    required this.confirmOpen,
    required this.cancelling,
    required this.onAskCancel,
    required this.onDismissCancel,
    required this.onConfirmCancel,
    required this.onWhatsApp,
    required this.onBookAgain,
  });

  final Appointment appt;
  final bool confirmOpen;
  final bool cancelling;
  final VoidCallback onAskCancel;
  final VoidCallback onDismissCancel;
  final VoidCallback onConfirmCancel;
  final VoidCallback onWhatsApp;
  final VoidCallback onBookAgain;

  @override
  Widget build(BuildContext context) {
    final active = appt.isActive;
    final design = getDesignById(appt.recommendationKey);
    return AppCard(
      padding: const EdgeInsets.all(18),
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusPill(status: appt.status),
              const Spacer(),
              Text('Cita #${fmt.shortCode(appt.id)}', style: AppType.manrope(size: 11.5, weight: FontWeight.w700, color: AppColors.muted, letterSpacing: 0.4)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(appt.serviceName, style: AppType.display(size: 24, weight: FontWeight.w600, height: 1.08)),
                    const SizedBox(height: 6),
                    _MetaLine(icon: Icons.calendar_today_outlined, text: fmt.capitalize(fmt.dateLongEs(appt.date))),
                    const SizedBox(height: 4),
                    _MetaLine(icon: Icons.schedule_rounded, text: fmt.timeRange12(appt.startTime, appt.endTime)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Valor de referencia', style: AppType.manrope(size: 10.5, color: AppColors.muted, weight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(fmt.formatCop(appt.servicePriceCop), style: AppType.manrope(size: 16, weight: FontWeight.w800, color: AppColors.primary)),
                ],
              ),
            ],
          ),
          if (appt.recommendationKey != null && appt.recommendationKey!.isNotEmpty) ...[
            const SizedBox(height: 10),
            _NoteBox(
              label: 'Look del Style Finder: ',
              value: design != null ? '${design.name} · ${design.subtitle}' : appt.recommendationKey!,
              thumb: design?.image,
            ),
          ],
          if (appt.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            _NoteBox(label: 'Tus indicaciones: ', value: appt.notes),
          ],
          if (appt.references.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final ref in appt.references) ReferenceThumb(reference: ref, size: 54),
              ],
            ),
          ],
          const SizedBox(height: 12),
          if (confirmOpen)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(color: const Color(0xFFFBE4E6), borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '¿Seguro que quieres cancelar esta cita? El cupo quedará libre para otra clienta.',
                    style: AppType.manrope(size: 13, weight: FontWeight.w700, color: const Color(0xFF7A2432), height: 1.5),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SpaButton(
                        label: cancelling ? 'Cancelando…' : 'Sí, cancelar mi cita',
                        variant: SpaButtonVariant.dangerSoft,
                        size: SpaButtonSize.sm,
                        loading: cancelling,
                        enabled: !cancelling,
                        onPressed: onConfirmCancel,
                      ),
                      SpaButton(
                        label: 'No, mantenerla',
                        variant: SpaButtonVariant.outline,
                        size: SpaButtonSize.sm,
                        enabled: !cancelling,
                        onPressed: onDismissCancel,
                      ),
                    ],
                  ),
                ],
              ),
            )
          else ...[
            Text(
              'Agendada desde ${appt.source == AppointmentSource.android ? 'la app Android' : 'la web'}',
              style: AppType.manrope(size: 11, color: AppColors.muted, weight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (appt.canCancel)
                  SpaButton(
                    label: 'Cancelar cita',
                    variant: SpaButtonVariant.dangerSoft,
                    size: SpaButtonSize.sm,
                    onPressed: onAskCancel,
                  ),
                SpaButton(
                  label: active ? 'Hablar con el spa' : 'Escribir por WhatsApp',
                  icon: Icons.chat_bubble_outline_rounded,
                  variant: SpaButtonVariant.outline,
                  size: SpaButtonSize.sm,
                  onPressed: onWhatsApp,
                ),
                if (!active && appt.status != AppointmentStatus.cancelled)
                  SpaButton(
                    label: 'Agendar de nuevo',
                    variant: SpaButtonVariant.primary,
                    size: SpaButtonSize.sm,
                    onPressed: onBookAgain,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 14, color: AppColors.primary)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text, style: AppType.manrope(size: 12.5, weight: FontWeight.w600, color: AppColors.inkSoft, height: 1.4)),
        ),
      ],
    );
  }
}

class _NoteBox extends StatelessWidget {
  const _NoteBox({required this.label, required this.value, this.thumb});
  final String label;
  final String value;
  final String? thumb;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(color: AppColors.blush, borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (thumb != null) ...[
            ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset(thumb!, width: 34, height: 40, fit: BoxFit.cover)),
            const SizedBox(width: 9),
          ],
          Expanded(
            child: Text.rich(
              TextSpan(
                style: AppType.manrope(size: 12.5, color: AppColors.inkSoft, height: 1.5),
                children: [
                  TextSpan(text: label, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                  TextSpan(text: value),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
