import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/backend.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../data/format.dart' as fmt;
import '../../data/recommendation.dart';
import '../../data/services.dart';
import '../../data/site.dart';
import '../../widgets/common.dart';
import '../admin/admin_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.coordinator});

  final AppCoordinator coordinator;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Service> _services = kSeedServices;
  bool _loading = true;
  String? _error;
  String _filter = 'all';

  BookingBackend get _backend => widget.coordinator.backend;

  @override
  void initState() {
    super.initState();
    _loadServices();
  }

  Future<void> _loadServices() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _backend.listServices();
      if (!mounted) return;
      setState(() {
        _services = list.isEmpty ? kSeedServices : list;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = errorMessage(error, 'No pudimos cargar los servicios. Intenta de nuevo.');
        _loading = false;
      });
    }
  }

  void _openAdmin() {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AdminPage(backend: _backend)));
  }

  void _openDesign(Design design) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _DesignSheet(
        design: design,
        onBook: () {
          Navigator.of(sheetContext).pop();
          widget.coordinator.openBooking(serviceSlug: design.suggestedService, lookId: design.id);
        },
        onFinder: () {
          Navigator.of(sheetContext).pop();
          widget.coordinator.openFinder();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleDesigns = kDesignLibrary.where((d) => _filter == 'all' || d.type == _filter).toList();
    return ColoredBox(
      color: AppColors.cream,
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          child: Column(
            children: [
              _TopBar(onAdmin: _openAdmin),
              _HeroSection(
                onBook: () => widget.coordinator.openBooking(),
                onFinder: () => widget.coordinator.openFinder(),
              ),
              const _Section(
                padding: EdgeInsets.fromLTRB(20, 22, 20, 8),
                child: _StatsStrip(),
              ),
              _Section(
                padding: const EdgeInsets.fromLTRB(20, 46, 20, 8),
                child: _ExperienceSection(onBook: () => widget.coordinator.openBooking()),
              ),
              _ServicesSection(
                services: _services,
                loading: _loading,
                error: _error,
                onRetry: _loadServices,
                onBook: (slug) => widget.coordinator.openBooking(serviceSlug: slug),
                onFinder: () => widget.coordinator.openFinder(),
              ),
              _Section(
                padding: const EdgeInsets.fromLTRB(20, 40, 20, 8),
                child: _FinderPromo(onStart: () => widget.coordinator.openFinder()),
              ),
              _Section(
                padding: const EdgeInsets.fromLTRB(20, 44, 20, 8),
                child: _GallerySection(
                  designs: visibleDesigns,
                  filter: _filter,
                  onFilter: (f) => setState(() => _filter = f),
                  onOpen: _openDesign,
                  onFinder: () => widget.coordinator.openFinder(),
                ),
              ),
              _Section(
                padding: const EdgeInsets.fromLTRB(20, 44, 20, 12),
                child: _ContactSection(onBook: () => widget.coordinator.openBooking()),
              ),
              const _Footer(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Top bar
// ---------------------------------------------------------------------------
class _TopBar extends StatelessWidget {
  const _TopBar({required this.onAdmin});
  final VoidCallback onAdmin;

  @override
  Widget build(BuildContext context) {
    return _Section(
      padding: const EdgeInsets.fromLTRB(20, 10, 14, 6),
      child: Row(
        children: [
          const BrandLockup(),
          const Spacer(),
          Tooltip(
            message: 'Acceso administrativo',
            child: Material(
              color: AppColors.white,
              shape: const CircleBorder(side: BorderSide(color: AppColors.rose)),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onAdmin,
                child: const SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(Icons.lock_outline_rounded, size: 19, color: AppColors.inkSoft, semanticLabel: 'Acceso administrativo'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Hero
// ---------------------------------------------------------------------------
class _HeroSection extends StatelessWidget {
  const _HeroSection({required this.onBook, required this.onFinder});
  final VoidCallback onBook;
  final VoidCallback onFinder;

  @override
  Widget build(BuildContext context) {
    return _Section(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Nail atelier & beauty spa · Colombia'),
          const SizedBox(height: 16),
          Text.rich(
            TextSpan(
              style: AppType.display(size: 43, weight: FontWeight.w500, height: 0.98, letterSpacing: -0.9),
              children: [
                const TextSpan(text: 'El arte de '),
                TextSpan(text: 'brillar', style: AppType.display(size: 43, weight: FontWeight.w500, italic: true, color: AppColors.primary, height: 0.98)),
                const TextSpan(text: ' empieza en tus manos.'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Manicura, pedicura y diseño de cejas con un toque de alta beauté. Agenda en segundos y descubre el diseño que habla por ti.',
            style: AppType.manrope(size: 15.5, color: AppColors.inkSoft, height: 1.68),
          ),
          const SizedBox(height: 22),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 520;
              final primary = SpaButton(
                label: 'Agendar mi cita',
                icon: Icons.calendar_month_outlined,
                trailingIcon: Icons.north_east_rounded,
                size: SpaButtonSize.lg,
                onPressed: onBook,
                expanded: !wide,
              );
              final secondary = SpaButton(
                label: 'Descubrir mi diseño',
                icon: Icons.auto_awesome_outlined,
                variant: SpaButtonVariant.outline,
                size: SpaButtonSize.lg,
                onPressed: onFinder,
                expanded: !wide,
              );
              if (wide) {
                return Row(children: [primary, const SizedBox(width: 12), secondary]);
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [primary, const SizedBox(height: 10), secondary],
              );
            },
          ),
          const SizedBox(height: 18),
          const Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _Perk('Agenda en tiempo real'),
              _Perk('Diseño personalizado'),
              _Perk('Reserva sin registro'),
            ],
          ),
          const SizedBox(height: 26),
          _HeroVisual(onFinder: onFinder),
        ],
      ),
    );
  }
}

class _Perk extends StatelessWidget {
  const _Perk(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
          child: const Icon(Icons.check_rounded, size: 12, color: AppColors.primary),
        ),
        const SizedBox(width: 6),
        Text(label, style: AppType.manrope(size: 12.5, weight: FontWeight.w600, color: AppColors.inkSoft)),
      ],
    );
  }
}

class _HeroVisual extends StatelessWidget {
  const _HeroVisual({required this.onFinder});
  final VoidCallback onFinder;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 416,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Tilted blush backdrop
          Positioned(
            left: 18,
            right: 0,
            top: 14,
            height: 366,
            child: Transform.rotate(
              angle: 0.05,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.rose, AppColors.primarySoft],
                  ),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(220), bottom: Radius.circular(34)),
                  border: Border.all(color: AppColors.petal.withValues(alpha: 0.35)),
                ),
              ),
            ),
          ),
          // Arched photo
          Positioned(
            left: 0,
            right: 16,
            top: 0,
            height: 352,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(200), bottom: Radius.circular(30)),
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: kSoftShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/images/hero-hand-petals.jpg',
                    fit: BoxFit.cover,
                    semanticLabel: 'Manos con manicura francesa y pétalos de rosa',
                    errorBuilder: (_, __, ___) => const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [AppColors.rose, AppColors.blush]),
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0x662A1720)],
                        stops: [0.55, 1.0],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 16,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.auto_awesome, size: 13, color: AppColors.primary),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Nuevos diseños cada temporada',
                                style: AppType.manrope(size: 11.5, weight: FontWeight.w700, color: AppColors.ink, height: 1.2),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Circular seal
          Positioned(
            right: 0,
            top: 46,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: AppColors.primary.withValues(alpha: 0.28), blurRadius: 30, spreadRadius: 2),
                ],
              ),
              child: const LogoMedallion(size: 82, glow: false),
            ),
          ),
          // Floating Style Finder mini card
          Positioned(
            left: 0,
            top: 300,
            child: _LookMiniCard(onTap: onFinder),
          ),
          // Sparkles
          const Positioned(
            left: 2,
            top: 28,
            child: Icon(Icons.auto_awesome, size: 20, color: AppColors.gold),
          ),
          Positioned(
            right: 12,
            top: 284,
            child: Icon(Icons.auto_awesome, size: 16, color: AppColors.petal.withValues(alpha: 0.9)),
          ),
        ],
      ),
    );
  }
}

class _LookMiniCard extends StatelessWidget {
  const _LookMiniCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const ids = ['aurora-bloom', 'berry-chrome', 'glazed-muse'];
    return Material(
      color: Colors.white.withValues(alpha: 0.96),
      borderRadius: BorderRadius.circular(20),
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.rose),
            boxShadow: kCardShadow,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'STYLE FINDER',
                    style: AppType.manrope(size: 9, weight: FontWeight.w800, letterSpacing: 1.6, color: AppColors.primary, height: 1.2),
                  ),
                  const SizedBox(height: 2),
                  Text('Tu look, en 1 minuto', style: AppType.manrope(size: 12.5, weight: FontWeight.w700, color: AppColors.ink, height: 1.3)),
                ],
              ),
              const SizedBox(width: 10),
              for (final id in ids)
                Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset('assets/designs/$id.png', width: 32, height: 40, fit: BoxFit.cover),
                  ),
                ),
              Container(
                width: 30,
                height: 30,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: [AppColors.neonPink, AppColors.neonViolet]),
                ),
                child: const Icon(Icons.auto_awesome, size: 14, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Real value stats
// ---------------------------------------------------------------------------
class _StatsStrip extends StatelessWidget {
  const _StatsStrip();

  @override
  Widget build(BuildContext context) {
    const items = [
      ('+12', 'looks curados para inspirarte'),
      ('8 h', 'de agenda diaria de lunes a viernes'),
      ('3 pasos', 'para reservar tu cita ideal'),
      ('100%', 'diseño hecho a tu medida'),
    ];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Colors.white, AppColors.blush]),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.rose),
        boxShadow: kCardShadow,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cellW = (constraints.maxWidth - 14) / 2;
          return Wrap(
            spacing: 14,
            runSpacing: 16,
            children: [
              for (final item in items)
                SizedBox(
                  width: cellW,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.$1,
                        style: AppType.display(size: 27, weight: FontWeight.w600, color: AppColors.primary, height: 1.05),
                      ),
                      const SizedBox(height: 2),
                      Text(item.$2, style: AppType.manrope(size: 12, color: AppColors.inkSoft, height: 1.4)),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Experience / differentiators
// ---------------------------------------------------------------------------
class _ExperienceSection extends StatelessWidget {
  const _ExperienceSection({required this.onBook});
  final VoidCallback onBook;

  static const _items = [
    (
      Icons.design_services_outlined,
      'Diseño con intención',
      'Nada de copiar por copiar. Escuchamos tu estilo, tu ocasión y tu personalidad para crear unas uñas que se sientan tuyas.',
    ),
    (
      Icons.event_available_outlined,
      'Agenda sin esperas',
      'Consulta los horarios libres en tiempo real y reserva en segundos. Tu cupo queda bloqueado al instante, sin idas y vueltas.',
    ),
    (
      Icons.auto_awesome_outlined,
      'Style Finder',
      'Siete preguntas y una experiencia visual te revelan tres looks afines a tu paleta, forma y acabado favoritos.',
    ),
    (
      Icons.add_photo_alternate_outlined,
      'Tu idea, nuestra guía',
      'Adjunta hasta tres imágenes de referencia al agendar para que el diseño que imaginas llegue intacto a tu cita.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Eyebrow("La experiencia Lady's"),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            style: AppType.display(size: 35, weight: FontWeight.w500, height: 1.0, letterSpacing: -0.6),
            children: [
              const TextSpan(text: 'Más que unas uñas: '),
              TextSpan(text: 'un ritual', style: AppType.display(size: 35, weight: FontWeight.w500, italic: true, color: AppColors.primary, height: 1.0)),
              const TextSpan(text: ' para ti.'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Creemos que consentirte es mucho más que un esmalte bonito. Es ese rato en el que el mundo espera, tus manos son las protagonistas y todo se diseña alrededor de tu estilo.',
          style: AppType.manrope(size: 14.5, color: AppColors.inkSoft, height: 1.68),
        ),
        const SizedBox(height: 16),
        AppCard(
          color: AppColors.blush,
          borderColor: AppColors.rose,
          shadow: false,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.format_quote_rounded, size: 24, color: AppColors.primary),
              const SizedBox(height: 4),
              Text(
                '“Cada cita empieza escuchándote y termina con una sonrisa frente al espejo. Ese es nuestro pequeño lujo.”',
                style: AppType.display(size: 20, weight: FontWeight.w500, italic: true, height: 1.28, color: AppColors.ink),
              ),
              const SizedBox(height: 8),
              Text('— Equipo Lady\'s Spa', style: AppType.manrope(size: 12, weight: FontWeight.w700, color: AppColors.muted)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < _items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              padding: const EdgeInsets.all(18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
                    child: Icon(_items[i].$1, size: 22, color: AppColors.primary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _items[i].$2,
                                style: AppType.manrope(size: 16, weight: FontWeight.w800, color: AppColors.ink, height: 1.3),
                              ),
                            ),
                            Text('0${i + 1}', style: AppType.manrope(size: 11, weight: FontWeight.w700, color: AppColors.muted, letterSpacing: 1)),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(_items[i].$3, style: AppType.manrope(size: 13.5, color: AppColors.inkSoft, height: 1.58)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 2),
        SpaButton(
          label: 'Vive la experiencia',
          trailingIcon: Icons.arrow_forward_rounded,
          variant: SpaButtonVariant.ghostDark,
          size: SpaButtonSize.sm,
          onPressed: onBook,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Services
// ---------------------------------------------------------------------------
class _ServicesSection extends StatelessWidget {
  const _ServicesSection({
    required this.services,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.onBook,
    required this.onFinder,
  });

  final List<Service> services;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;
  final ValueChanged<String> onBook;
  final VoidCallback onFinder;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.blush,
      padding: const EdgeInsets.symmetric(vertical: 44),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('Servicios'),
                const SizedBox(height: 12),
                Text.rich(
                  TextSpan(
                    style: AppType.display(size: 35, weight: FontWeight.w500, height: 1.0, letterSpacing: -0.6),
                    children: [
                      const TextSpan(text: 'Para consentirte '),
                      TextSpan(text: 'de pies a cabeza', style: AppType.display(size: 35, weight: FontWeight.w500, italic: true, color: AppColors.primary, height: 1.0)),
                      const TextSpan(text: '.'),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Elige tu ritual favorito. Cada servicio incluye asesoría de estilo, materiales de primera y ese acabado impecable que nos caracteriza.',
                  style: AppType.manrope(size: 14.5, color: AppColors.inkSoft, height: 1.66),
                ),
                const SizedBox(height: 20),
                if (error != null) ...[
                  AlertBox(message: error!, kind: AlertKind.error, action: onRetry, actionLabel: 'Reintentar'),
                  const SizedBox(height: 14),
                ],
                if (loading)
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Container(
                        height: 168,
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(24)),
                      ),
                    )
                else
                  for (var i = 0; i < services.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _ServiceCard(service: services[i], featured: i == 1, onBook: () => onBook(services[i].slug)),
                    ),
                const SizedBox(height: 2),
                _FinderServiceCard(onTap: onFinder),
                const SizedBox(height: 16),
                Text(
                  'Precios de referencia en COP. Diseños especiales o largo extra se cotizan contigo antes de tu cita.',
                  style: AppType.manrope(size: 12, color: AppColors.muted, height: 1.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

IconData _serviceIcon(String icon) {
  switch (icon) {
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

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service, required this.featured, required this.onBook});

  final Service service;
  final bool featured;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onBook,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
                child: Icon(_serviceIcon(service.icon), size: 20, color: AppColors.primary),
              ),
              const SizedBox(width: 10),
              Pill(label: kCategoryLabels[service.category] ?? service.category, fontSize: 11),
              const Spacer(),
              if (featured)
                const Pill(
                  label: 'El más pedido',
                  color: Color(0xFF7A4B12),
                  background: Color(0xFFFFF0D2),
                  fontSize: 11,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(service.name, style: AppType.display(size: 25, weight: FontWeight.w600, height: 1.05, color: AppColors.ink)),
          const SizedBox(height: 7),
          Text(service.description, style: AppType.manrope(size: 13.5, color: AppColors.inkSoft, height: 1.6)),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: AppColors.blush, borderRadius: BorderRadius.circular(999)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.schedule_rounded, size: 14, color: AppColors.inkSoft),
                    const SizedBox(width: 5),
                    Text(fmt.durationLabel(service.durationMin), style: AppType.manrope(size: 12.5, weight: FontWeight.w700, color: AppColors.inkSoft)),
                  ],
                ),
              ),
              const Spacer(),
              Text(fmt.formatCop(service.priceCop), style: AppType.manrope(size: 17, weight: FontWeight.w800, color: AppColors.primary)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text('Reservar este servicio', style: AppType.manrope(size: 13.5, weight: FontWeight.w800, color: AppColors.primary)),
              const SizedBox(width: 6),
              const Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.primary),
            ],
          ),
        ],
      ),
    );
  }
}

class _FinderServiceCard extends StatelessWidget {
  const _FinderServiceCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A0B26), AppColors.night, Color(0xFF12081C)],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [BoxShadow(color: AppColors.neonPink.withValues(alpha: 0.22), blurRadius: 34, offset: const Offset(0, 14))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(999)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.auto_awesome, size: 12, color: AppColors.neonPink),
                const SizedBox(width: 5),
                Text('STYLE FINDER', style: AppType.manrope(size: 10.5, weight: FontWeight.w800, letterSpacing: 1.6, color: AppColors.neonPink)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text('¿No sabes cuál elegir?', style: AppType.display(size: 27, weight: FontWeight.w600, color: Colors.white, height: 1.05)),
          const SizedBox(height: 6),
          Text(
            'Responde 7 preguntas visuales y te decimos qué look y servicio van perfecto contigo.',
            style: AppType.manrope(size: 13.5, color: Colors.white.withValues(alpha: 0.72), height: 1.6),
          ),
          const SizedBox(height: 14),
          SpaButton(
            label: 'Hacer el test',
            icon: Icons.auto_awesome,
            variant: SpaButtonVariant.neon,
            size: SpaButtonSize.sm,
            onPressed: onTap,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Style Finder promo (night panel)
// ---------------------------------------------------------------------------
class _FinderPromo extends StatelessWidget {
  const _FinderPromo({required this.onStart});
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1D0C2B), AppColors.night2, AppColors.night],
          ),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
          boxShadow: [BoxShadow(color: AppColors.neonViolet.withValues(alpha: 0.24), blurRadius: 40, offset: const Offset(0, 16))],
        ),
        child: Stack(
          children: [
            Positioned(
              left: -60,
              top: -70,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [AppColors.neonPink.withValues(alpha: 0.34), AppColors.neonPink.withValues(alpha: 0)]),
                ),
              ),
            ),
            Positioned(
              right: -70,
              bottom: -60,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [AppColors.neonCyan.withValues(alpha: 0.22), AppColors.neonCyan.withValues(alpha: 0)]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(999)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.auto_awesome, size: 12, color: AppColors.neonPink),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'STYLE FINDER · EXPERIENCIA INTERACTIVA',
                            style: AppType.manrope(size: 9.5, weight: FontWeight.w800, letterSpacing: 1.5, color: Colors.white.withValues(alpha: 0.9)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text.rich(
                    TextSpan(
                      style: AppType.display(size: 36, weight: FontWeight.w500, color: Colors.white, height: 0.99, letterSpacing: -0.6),
                      children: [
                        const TextSpan(text: '¿No sabes qué pedir? '),
                        TextSpan(
                          text: 'Tu estilo te lo dice.',
                          style: AppType.display(size: 36, weight: FontWeight.w500, italic: true, color: AppColors.neonPink, height: 0.99, letterSpacing: -0.6),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Sumérgete en una experiencia visual con luz, color y movimiento. Cuéntanos tu ocasión, tu paleta y tu forma favorita; nosotros cruzamos tus respuestas con nuestra colección de diseños y te mostramos tus tres looks más afines.',
                    style: AppType.manrope(size: 14, color: Colors.white.withValues(alpha: 0.72), height: 1.68),
                  ),
                  const SizedBox(height: 16),
                  const Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _PromoChip('01', 'Tu ocasión'),
                      _PromoChip('02', 'Tu paleta'),
                      _PromoChip('03', 'Tu look ideal'),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SpaButton(
                    label: 'Encontrar mi diseño',
                    icon: Icons.auto_awesome,
                    trailingIcon: Icons.arrow_forward_rounded,
                    variant: SpaButtonVariant.neon,
                    size: SpaButtonSize.lg,
                    expanded: true,
                    onPressed: onStart,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '7 preguntas · 1 minuto · 12 looks curados',
                    style: AppType.manrope(size: 12, color: Colors.white.withValues(alpha: 0.55)),
                  ),
                  const SizedBox(height: 20),
                  const _FinderPromoVisual(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PromoChip extends StatelessWidget {
  const _PromoChip(this.num, this.label);
  final String num;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(num, style: AppType.manrope(size: 11, weight: FontWeight.w800, color: AppColors.neonPink)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(label, style: AppType.manrope(size: 12, weight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.86))),
          ),
        ],
      ),
    );
  }
}

class _FinderPromoVisual extends StatelessWidget {
  const _FinderPromoVisual();

  Widget _card(String id, {required double angle, double width = 116, double height = 144, double opacity = 1}) {
    return Transform.rotate(
      angle: angle,
      child: Opacity(
        opacity: opacity,
        child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 1.4),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 22, offset: const Offset(0, 12))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.asset('assets/designs/$id.png', fit: BoxFit.cover),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 206,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(left: 22, child: _card('candy-pop', angle: -0.22, opacity: 0.9)),
          Positioned(right: 22, child: _card('glazed-muse', angle: 0.19, opacity: 0.9)),
          Positioned(child: _card('berry-chrome', angle: 0.015, width: 124, height: 158)),
          Positioned(
            left: 4,
            top: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(999),
                boxShadow: kCardShadow,
              ),
              child: Text('Tu paleta ideal', style: AppType.manrope(size: 11, weight: FontWeight.w700, color: AppColors.ink)),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppColors.neonPink, AppColors.neonViolet]),
                borderRadius: BorderRadius.circular(999),
                boxShadow: [BoxShadow(color: AppColors.neonPink.withValues(alpha: 0.45), blurRadius: 20, offset: const Offset(0, 8))],
              ),
              child: Text('96% match contigo', style: AppType.manrope(size: 11, weight: FontWeight.w800, color: Colors.white)),
            ),
          ),
          Positioned(
            right: 14,
            top: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.night2,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
              ),
              child: Text('3 looks para ti', style: AppType.manrope(size: 11, weight: FontWeight.w700, color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Gallery
// ---------------------------------------------------------------------------
class _GallerySection extends StatelessWidget {
  const _GallerySection({
    required this.designs,
    required this.filter,
    required this.onFilter,
    required this.onOpen,
    required this.onFinder,
  });

  final List<Design> designs;
  final String filter;
  final ValueChanged<String> onFilter;
  final ValueChanged<Design> onOpen;
  final VoidCallback onFinder;

  @override
  Widget build(BuildContext context) {
    const filters = [('all', 'Todos'), ('hands', 'Manos'), ('feet', 'Pies')];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Eyebrow('Galería de estilos'),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            style: AppType.display(size: 35, weight: FontWeight.w500, height: 1.0, letterSpacing: -0.6),
            children: [
              const TextSpan(text: 'Looks que '),
              TextSpan(text: 'enamoran', style: AppType.display(size: 35, weight: FontWeight.w500, italic: true, color: AppColors.primary, height: 1.0)),
              const TextSpan(text: '.'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Una curaduría de nuestros diseños favoritos. Toca cualquiera para ver sus detalles y reservarlo.',
          style: AppType.manrope(size: 14.5, color: AppColors.inkSoft, height: 1.66),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          children: [
            for (final f in filters)
              Semantics(
                button: true,
                selected: filter == f.$1,
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => onFilter(f.$1),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    decoration: BoxDecoration(
                      color: filter == f.$1 ? AppColors.ink : AppColors.blush,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: filter == f.$1 ? AppColors.ink : AppColors.rose),
                    ),
                    child: Text(
                      f.$2,
                      style: AppType.manrope(
                        size: 12.5,
                        weight: FontWeight.w700,
                        color: filter == f.$1 ? AppColors.cream : AppColors.inkSoft,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 246,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: const EdgeInsets.only(right: 4),
            itemCount: designs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final design = designs[index];
              return _DesignCard(design: design, onTap: () => onOpen(design));
            },
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          color: AppColors.blush,
          shadow: false,
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome, size: 17, color: AppColors.primary),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  '¿Te gusta alguno? Haz el Style Finder y descubre cuáles van mejor contigo.',
                  style: AppType.manrope(size: 12.5, weight: FontWeight.w600, color: AppColors.inkSoft, height: 1.45),
                ),
              ),
              const SizedBox(width: 8),
              SpaButton(
                label: 'Mi look',
                icon: Icons.auto_awesome_outlined,
                variant: SpaButtonVariant.outline,
                size: SpaButtonSize.sm,
                onPressed: onFinder,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DesignCard extends StatelessWidget {
  const _DesignCard({required this.design, required this.onTap});
  final Design design;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Ver detalles de ${design.name}',
      child: PressableScale(
        onTap: onTap,
        child: SizedBox(
          width: 166,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(design.image, fit: BoxFit.cover, semanticLabel: 'Diseño de uñas ${design.name}: ${design.subtitle}'),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x11000000), Color(0x00000000), Color(0xB32A1720)],
                      stops: [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
                Positioned(
                  left: 10,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(color: const Color(0x992A1720), borderRadius: BorderRadius.circular(999)),
                    child: Text(
                      design.type == 'hands' ? 'Manos' : 'Pies',
                      style: AppType.manrope(size: 10.5, weight: FontWeight.w700, color: Colors.white),
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 10,
                  bottom: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(design.name, style: AppType.display(size: 21, weight: FontWeight.w600, color: Colors.white, height: 1.05)),
                      const SizedBox(height: 2),
                      Text(
                        design.tag,
                        style: AppType.manrope(size: 11, weight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.82)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Design detail bottom sheet
// ---------------------------------------------------------------------------
class _DesignSheet extends StatelessWidget {
  const _DesignSheet({required this.design, required this.onBook, required this.onFinder});

  final Design design;
  final VoidCallback onBook;
  final VoidCallback onFinder;

  String _list(List<String> ids, Map<String, String> names) => ids.map((id) => fmt.capitalize(names[id] ?? id)).join(' · ');

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.sizeOf(context).height * 0.92;
    const detailLabels = ['Minimalista', 'Detalles delicados', 'Maximalista'];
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
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: AppColors.inkSoft),
                ),
              ),
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.asset(
                    design.image,
                    height: 310,
                    fit: BoxFit.cover,
                    semanticLabel: 'Diseño ${design.name}',
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Pill(
                label: '${design.type == 'hands' ? 'Manos' : 'Pies'} · ${design.tag}',
                color: AppColors.primaryDark,
                background: AppColors.primarySoft,
              ),
              const SizedBox(height: 10),
              Text(design.name, style: AppType.display(size: 34, weight: FontWeight.w600, height: 1.0)),
              const SizedBox(height: 4),
              Text(
                design.subtitle,
                style: AppType.display(size: 21, weight: FontWeight.w500, italic: true, color: AppColors.primary, height: 1.2),
              ),
              const SizedBox(height: 10),
              Text(design.description, style: AppType.manrope(size: 14.5, color: AppColors.inkSoft, height: 1.68)),
              const SizedBox(height: 18),
              Text('PALETA DEL LOOK', style: AppType.eyebrow(color: AppColors.muted, size: 10.5)),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final c in design.colors)
                    Container(
                      width: 30,
                      height: 30,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: hexColor(c),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 6, offset: Offset(0, 2))],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: AppColors.blush, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.rose)),
                child: Column(
                  children: [
                    _SpecRow('Largo', _list(design.lengths, {for (final e in kLengthMeta.entries) e.key: e.value.name})),
                    _SpecRow('Forma', _list(design.shapes, {for (final e in kShapeMeta.entries) e.key: e.value.name})),
                    _SpecRow('Acabado', _list(design.finishes, {for (final e in kFinishMeta.entries) e.key: e.value.name})),
                    _SpecRow('Nivel de arte', detailLabels[(design.detail - 1).clamp(0, 2)], last: true),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Inspirado en la paleta ${kPaletteMeta[design.palettes.first]!.name.toLowerCase()}.',
                style: AppType.manrope(size: 12.5, color: AppColors.muted, height: 1.5),
              ),
              const SizedBox(height: 16),
              SpaButton(
                label: 'Agendar este look',
                icon: Icons.calendar_month_outlined,
                size: SpaButtonSize.lg,
                expanded: true,
                onPressed: onBook,
              ),
              const SizedBox(height: 10),
              SpaButton(
                label: 'Hacer el Style Finder',
                icon: Icons.auto_awesome_outlined,
                variant: SpaButtonVariant.outline,
                expanded: true,
                onPressed: onFinder,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow(this.label, this.value, {this.last = false});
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
            width: 104,
            child: Text(label, style: AppType.manrope(size: 12.5, color: AppColors.muted, weight: FontWeight.w600)),
          ),
          Expanded(
            child: Text(value, style: AppType.manrope(size: 13, color: AppColors.ink, weight: FontWeight.w700, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Contact & hours
// ---------------------------------------------------------------------------
class _ContactSection extends StatelessWidget {
  const _ContactSection({required this.onBook});
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Eyebrow('Tu momento empieza aquí'),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            style: AppType.display(size: 35, weight: FontWeight.w500, height: 1.0, letterSpacing: -0.6),
            children: [
              const TextSpan(text: 'Regálate un rato para '),
              TextSpan(text: 'brillar', style: AppType.display(size: 35, weight: FontWeight.w500, italic: true, color: AppColors.primary, height: 1.0)),
              const TextSpan(text: '.'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Reserva tu cita en línea, cuéntanos cómo imaginas tus uñas y déjanos hacer el resto. Si prefieres hablar con nosotras, escríbenos por WhatsApp y te ayudamos a elegir.',
          style: AppType.manrope(size: 14.5, color: AppColors.inkSoft, height: 1.68),
        ),
        const SizedBox(height: 18),
        SpaButton(
          label: 'Agendar mi cita',
          icon: Icons.calendar_month_outlined,
          size: SpaButtonSize.lg,
          expanded: true,
          onPressed: onBook,
        ),
        const SizedBox(height: 10),
        SpaButton(
          label: 'Escríbenos por WhatsApp',
          icon: Icons.chat_bubble_outline_rounded,
          variant: SpaButtonVariant.outline,
          size: SpaButtonSize.lg,
          expanded: true,
          onPressed: () => openWhatsAppPlaceholder(
            context,
            'Hola Lady’s Spa, quiero agendar una cita. ¿Me ayudan con la disponibilidad?',
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              _ChannelRow(
                icon: Icons.chat_bubble_outline_rounded,
                small: 'WhatsApp',
                strong: Site.whatsappDisplay,
                onTap: () => openWhatsAppPlaceholder(context, 'Hola Lady’s Spa, quiero información.'),
              ),
              const Divider(height: 1),
              _ChannelRow(
                icon: Icons.camera_alt_outlined,
                small: 'Instagram',
                strong: Site.instagram,
                onTap: () => openWhatsAppPlaceholder(context, 'Hola Lady’s Spa, vi su Instagram ${Site.instagram} y quiero información.'),
              ),
              const Divider(height: 1),
              _ChannelRow(
                icon: Icons.mail_outline_rounded,
                small: 'Correo',
                strong: Site.email,
                onTap: () async {
                  showAppSnack(context, 'Escríbenos a ${Site.email}');
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
                    child: const Icon(Icons.schedule_rounded, size: 21, color: AppColors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('HORARIO LADY\'S', style: AppType.eyebrow(color: AppColors.primary, size: 10.5)),
                        const SizedBox(height: 2),
                        Text('Te esperamos con cita', style: AppType.display(size: 25, weight: FontWeight.w600, height: 1.05)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const _HoursRow('Lunes a viernes', '9:00 a. m. – 1:00 p. m. · 2:00 p. m. – 6:00 p. m.'),
              const Divider(height: 22),
              const _HoursRow('Sábado', '9:00 a. m. – 2:00 p. m.'),
              const Divider(height: 22),
              const _HoursRow('Domingo', 'Cerrado', closed: true),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(color: AppColors.blush, borderRadius: BorderRadius.circular(16)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.auto_awesome, size: 16, color: AppColors.primary),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          style: AppType.manrope(size: 12.5, color: AppColors.inkSoft, height: 1.55),
                          children: const [
                            TextSpan(text: '8 horas de atención diaria', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                            TextSpan(
                              text: ' de lunes a viernes y jornada ajustada el sábado. Cada cita se agenda según la duración de tu servicio.',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(Icons.location_on_outlined, size: 19, color: AppColors.primary),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(Site.address, style: AppType.manrope(size: 13.5, weight: FontWeight.w700, color: AppColors.ink, height: 1.4)),
                        const SizedBox(height: 2),
                        Text(
                          'Agenda tu cita y te compartimos la ubicación exacta por WhatsApp.',
                          style: AppType.manrope(size: 12.5, color: AppColors.muted, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChannelRow extends StatelessWidget {
  const _ChannelRow({required this.icon, required this.small, required this.strong, this.onTap});
  final IconData icon;
  final String small;
  final String strong;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(color: AppColors.blush, shape: BoxShape.circle),
              child: Icon(icon, size: 18, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(small, style: AppType.manrope(size: 11, color: AppColors.muted, weight: FontWeight.w600)),
                  Text(strong, style: AppType.manrope(size: 14, color: AppColors.ink, weight: FontWeight.w700, height: 1.3)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

class _HoursRow extends StatelessWidget {
  const _HoursRow(this.day, this.hours, {this.closed = false});
  final String day;
  final String hours;
  final bool closed;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
          child: Text(day, style: AppType.manrope(size: 13, weight: FontWeight.w700, color: AppColors.ink, height: 1.4)),
        ),
        Expanded(
          child: Text(
            hours,
            style: AppType.manrope(
              size: 13,
              weight: FontWeight.w700,
              color: closed ? AppColors.danger : AppColors.inkSoft,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Footer
// ---------------------------------------------------------------------------
class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.ink,
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 26),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BrandLockup(onDark: true, logoSize: 42),
              const SizedBox(height: 12),
              Text(
                "Nail atelier & beauty spa · Colombia. Manos, pies y mirada con diseño hecho a tu medida.",
                style: AppType.manrope(size: 12.5, color: Colors.white.withValues(alpha: 0.62), height: 1.6),
              ),
              const SizedBox(height: 14),
              Divider(color: Colors.white.withValues(alpha: 0.12)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      "© 2026 Lady's Spa",
                      style: AppType.manrope(size: 11.5, color: Colors.white.withValues(alpha: 0.55)),
                    ),
                  ),
                  Text(
                    'Demo académica · datos ficticios',
                    style: AppType.manrope(size: 11.5, color: Colors.white.withValues(alpha: 0.55)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
