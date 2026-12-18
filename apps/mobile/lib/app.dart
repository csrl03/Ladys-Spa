import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/backend.dart';
import 'core/theme.dart';
import 'features/agenda/agenda_page.dart';
import 'features/appointments/my_appointments_page.dart';
import 'features/home/home_page.dart';
import 'features/quiz/quiz_page.dart';

/// Lightweight navigation intent hub shared by the four tabs and pushed routes.
/// Keeps the backend injectable and lets one tab hand off params to another.
class AppCoordinator extends ChangeNotifier {
  AppCoordinator(this.backend);

  final BookingBackend backend;

  int tab = 0;

  // Booking hand-off (Style Finder result / home design sheet / service card).
  String? pendingServiceSlug;
  String? pendingLookId;
  int bookingNonce = 0;

  // Lookup hand-off (confirmation → "Ver mis citas").
  String? pendingLookupPhone;
  int lookupNonce = 0;

  void goToTab(int index) {
    if (index < 0 || index > 3) return;
    if (tab == index) return;
    tab = index;
    notifyListeners();
  }

  void openFinder() => goToTab(1);

  void openBooking({String? serviceSlug, String? lookId}) {
    pendingServiceSlug = serviceSlug;
    pendingLookId = lookId;
    bookingNonce++;
    tab = 2;
    notifyListeners();
  }

  void openLookup(String phone) {
    pendingLookupPhone = phone;
    lookupNonce++;
    tab = 3;
    notifyListeners();
  }
}

class LadysSpaApp extends StatefulWidget {
  const LadysSpaApp({super.key, required this.backend});

  final BookingBackend backend;

  @override
  State<LadysSpaApp> createState() => _LadysSpaAppState();
}

class _LadysSpaAppState extends State<LadysSpaApp> {
  late AppCoordinator _coordinator;

  @override
  void initState() {
    super.initState();
    _coordinator = AppCoordinator(widget.backend);
  }

  @override
  void didUpdateWidget(covariant LadysSpaApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.backend != widget.backend) {
      _coordinator.dispose();
      _coordinator = AppCoordinator(widget.backend);
    }
  }

  @override
  void dispose() {
    _coordinator.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Lady's Spa",
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: const Locale('es', 'CO'),
      supportedLocales: const [Locale('es', 'CO'), Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: AppShell(coordinator: _coordinator),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.coordinator});

  final AppCoordinator coordinator;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int _index;
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _index = widget.coordinator.tab;
    _pages = [
      HomePage(coordinator: widget.coordinator),
      QuizPage(coordinator: widget.coordinator),
      AgendaPage(coordinator: widget.coordinator),
      MyAppointmentsPage(coordinator: widget.coordinator),
    ];
    widget.coordinator.addListener(_onCoordinator);
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.coordinator != widget.coordinator) {
      oldWidget.coordinator.removeListener(_onCoordinator);
      widget.coordinator.addListener(_onCoordinator);
    }
  }

  void _onCoordinator() {
    if (!mounted) return;
    final next = widget.coordinator.tab;
    if (next != _index) setState(() => _index = next);
  }

  @override
  void dispose() {
    widget.coordinator.removeListener(_onCoordinator);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: _BottomNav(
        index: _index,
        onSelect: (i) => widget.coordinator.goToTab(i),
      ),
    );
  }
}

class _NavDestination {
  const _NavDestination(this.label, this.icon, this.activeIcon);
  final String label;
  final IconData icon;
  final IconData activeIcon;
}

const List<_NavDestination> _destinations = [
  _NavDestination('Inicio', Icons.home_outlined, Icons.home_rounded),
  _NavDestination('Style Finder', Icons.auto_awesome_outlined, Icons.auto_awesome),
  _NavDestination('Agenda', Icons.calendar_month_outlined, Icons.calendar_month),
  _NavDestination('Mis citas', Icons.event_note_outlined, Icons.event_available),
];

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.rose, width: 1)),
        boxShadow: [BoxShadow(color: Color(0x16C92A63), blurRadius: 26, offset: Offset(0, -8))],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Row(
                children: [
                  for (var i = 0; i < _destinations.length; i++)
                    Expanded(
                      child: _NavItem(
                        destination: _destinations[i],
                        selected: i == index,
                        onTap: () => onSelect(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.destination, required this.selected, required this.onTap});

  final _NavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.primary : AppColors.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: selected ? AppColors.primarySoft : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Icon(selected ? destination.activeIcon : destination.icon, size: 22, color: fg),
            ),
            const SizedBox(height: 3),
            Text(
              destination.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.manrope(
                size: 11,
                weight: selected ? FontWeight.w800 : FontWeight.w600,
                color: fg,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
