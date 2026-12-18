import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ladysspa_app/app.dart';
import 'package:ladysspa_app/core/demo_backend.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpApp(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(LadysSpaApp(backend: DemoBackend()));
    await tester.pumpAndSettle();
  }

  testWidgets('Home renders brand headline, bottom tabs and backend services', (tester) async {
    await pumpApp(tester);

    expect(find.textContaining('El arte de brillar empieza en tus manos.'), findsOneWidget);
    expect(find.textContaining('Más que unas uñas'), findsOneWidget);

    // 4-tab custom bottom navigation.
    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Style Finder'), findsWidgets);
    expect(find.text('Agenda'), findsOneWidget);
    expect(find.text('Mis citas'), findsOneWidget);

    // Services loaded from the (demo) backend.
    expect(find.text('Manicura Spa'), findsWidgets);
    expect(find.text('Semipermanente + diseño'), findsOneWidget);
    expect(find.text('Acrílicas esculpidas'), findsOneWidget);
    expect(find.text('Combo Manos + Pies'), findsOneWidget);
    expect(find.text('Diseño de cejas'), findsOneWidget);

    // 4 differentiators + gallery designs + hours.
    expect(find.text('Diseño con intención'), findsOneWidget);
    expect(find.text('Agenda sin esperas'), findsOneWidget);
    expect(find.text('Tu idea, nuestra guía'), findsOneWidget);
    expect(find.text('Aurora Bloom'), findsWidgets);
    expect(find.textContaining('Lunes a viernes'), findsOneWidget);
    expect(find.textContaining('Domingo'), findsOneWidget);

    // Dispose the tree so the agenda minute-ticker is cancelled.
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Style Finder runs all 7 questions and hands the look to Agenda', (tester) async {
    await pumpApp(tester);

    // Go to the Style Finder tab (starts the halftone ticker → use explicit pumps).
    // The last match is the bottom-nav label (Home also has a differentiator titled "Style Finder").
    await tester.tap(find.text('Style Finder').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.textContaining('Encuentra el diseño que ya es tuyo.'), findsOneWidget);
    expect(find.text('Comenzar el test'), findsOneWidget);

    await tester.tap(find.text('Comenzar el test'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Pregunta 1 de 7'), findsOneWidget);
    expect(find.textContaining('¿Qué vamos a consentir hoy?'), findsOneWidget);

    // Answer the 7 questions (tap → 420 ms auto-advance).
    const picks = ['Manos', 'Día a día', 'Cortitas', 'Almendra', 'Rosa aurora', 'Glossy espejo', 'Minimalista'];
    for (var i = 0; i < picks.length; i++) {
      final option = find.text(picks[i]);
      expect(option, findsOneWidget, reason: 'option ${picks[i]} should be visible on step ${i + 1}');
      await tester.tap(option);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 480));
    }

    // Analyzing stage (~2.45 s) → results.
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.textContaining('Creando tu moodboard'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 1000));

    expect(find.text('Resultado listo'), findsOneWidget);
    expect(find.textContaining('Tu look es Glazed Muse.'), findsOneWidget);
    expect(find.text('¿Por qué es tuyo?'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.textContaining('ALTERNATIVA #2'), findsOneWidget);

    // Primary CTA pre-selects the look + suggested service in Agenda.
    final cta = find.text('Agendar este look');
    await tester.ensureVisible(cta);
    await tester.pump();
    await tester.tap(cta);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.textContaining('¿Qué te vas a consentir hoy?'), findsOneWidget);
    expect(find.text('LOOK RECOMENDADO PARA TI'), findsOneWidget);
    expect(find.text('Glazed Muse'), findsOneWidget);
    expect(find.text('Semipermanente + diseño'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Mis citas demo lookup finds seeded appointments', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Mis citas'));
    await tester.pumpAndSettle();
    expect(find.text('Encuentra tus citas'), findsOneWidget);
    expect(find.textContaining('Modo demo: prueba con'), findsOneWidget);

    await tester.tap(find.text('Usar'));
    await tester.pumpAndSettle();

    expect(find.text('Próximas citas'), findsOneWidget);
    expect(find.text('Historial'), findsNothing, reason: 'phone 3001234567 only has Valentina\'s upcoming appointment');
    expect(find.text('Semipermanente + diseño'), findsWidgets);
    expect(find.textContaining('Cita #'), findsWidgets);
    expect(find.text('Confirmada'), findsWidgets);
    expect(find.text('Cancelar cita'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Home lock opens Admin, demo passcode signs in to the dashboard', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byTooltip('Acceso administrativo'));
    await tester.pumpAndSettle();
    expect(find.text("Agenda Lady's"), findsOneWidget);
    expect(find.textContaining('Modo demo · Código de acceso: lady2026'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'lady2026');
    await tester.tap(find.text('Entrar al panel'));
    await tester.pumpAndSettle();

    expect(find.text('Hola, administradora.'), findsOneWidget);
    expect(find.text('Citas de la semana'), findsOneWidget);
    expect(find.text('Pendientes por confirmar'), findsOneWidget);
    expect(find.text('Ingresos estimados'), findsOneWidget);
    expect(find.text('Bloquear horario'), findsOneWidget);
    expect(find.text('Agenda de citas'), findsOneWidget);
    expect(find.text('No hay citas para mostrar'), findsNothing);

    // Back to Home.
    await tester.tap(find.byTooltip('Volver'));
    await tester.pumpAndSettle();
    expect(find.textContaining('El arte de brillar empieza en tus manos.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
