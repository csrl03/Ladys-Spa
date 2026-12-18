import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../core/theme.dart';
import '../../data/recommendation.dart';
import '../../widgets/common.dart';
import 'quiz_art.dart';
import 'quiz_background.dart';

// ---------------------------------------------------------------------------
// Quiz configuration (mirrors apps/web/src/pages/QuizPage.tsx)
// ---------------------------------------------------------------------------
class _StepConfig {
  const _StepConfig({
    required this.key,
    required this.kicker,
    required this.titleBefore,
    required this.titleAccent,
    required this.titleAfter,
    required this.subtitle,
    required this.options,
  });

  final String key;
  final String kicker;
  final String titleBefore;
  final String titleAccent;
  final String titleAfter;
  final String subtitle;
  final List<QuizOption> options;
}

Color _paletteColor(int index, int slot) => Color(kQuizPalettes[index][slot]);

final List<_StepConfig> _steps = [
  _StepConfig(
    key: 'type',
    kicker: 'Manos, pies o ambos',
    titleBefore: '¿Qué vamos a consentir ',
    titleAccent: 'hoy',
    titleAfter: '?',
    subtitle: 'Elige lo que quieres consentir; adaptaremos largo, color y arte.',
    options: [
      for (final o in kTypeOptions)
        () {
          final bg = o.id == 'hands' ? 4 : (o.id == 'feet' ? 3 : 0);
          return QuizOption(id: o.id, label: o.label, hint: o.hint, bgPalette: bg, glow: _paletteColor(bg, 1));
        }(),
    ],
  ),
  _StepConfig(
    key: 'occasion',
    kicker: 'La ocasión',
    titleBefore: '¿Para qué ',
    titleAccent: 'ocasión',
    titleAfter: ' es?',
    subtitle: 'El momento define la actitud de tu diseño.',
    options: [
      QuizOption(id: 'daily', label: kOccasionMeta['daily']!.name, hint: kOccasionMeta['daily']!.hint, icon: 'coffee', bgPalette: 1, glow: const Color(0xFFFF9E7A)),
      QuizOption(id: 'date', label: kOccasionMeta['date']!.name, hint: kOccasionMeta['date']!.hint, icon: 'heart', bgPalette: 0, glow: const Color(0xFFFF5FA2)),
      QuizOption(id: 'bride', label: kOccasionMeta['bride']!.name, hint: kOccasionMeta['bride']!.hint, icon: 'crown', bgPalette: 4, glow: const Color(0xFFB78CFF)),
      QuizOption(id: 'vacation', label: kOccasionMeta['vacation']!.name, hint: kOccasionMeta['vacation']!.hint, icon: 'sun', bgPalette: 3, glow: const Color(0xFF37E0FF)),
    ],
  ),
  _StepConfig(
    key: 'length',
    kicker: 'El largo',
    titleBefore: '¿Qué ',
    titleAccent: 'largo',
    titleAfter: ' te enamora?',
    subtitle: 'Piensa en el largo con el que te sientes más tú.',
    options: [
      QuizOption(id: 'short', label: kLengthMeta['short']!.name, hint: kLengthMeta['short']!.hint, bgPalette: 1, glow: const Color(0xFFFF9E7A)),
      QuizOption(id: 'medium', label: kLengthMeta['medium']!.name, hint: kLengthMeta['medium']!.hint, bgPalette: 4, glow: const Color(0xFFFF7FBF)),
      QuizOption(id: 'long', label: kLengthMeta['long']!.name, hint: kLengthMeta['long']!.hint, bgPalette: 5, glow: const Color(0xFFFFD36E)),
    ],
  ),
  _StepConfig(
    key: 'shape',
    kicker: 'La forma',
    titleBefore: '¿Qué ',
    titleAccent: 'forma',
    titleAfter: ' le sienta mejor a tus uñas?',
    subtitle: 'Cada forma tiene su propia personalidad.',
    options: [
      QuizOption(id: 'almond', label: kShapeMeta['almond']!.name, hint: kShapeMeta['almond']!.hint, bgPalette: 4, glow: const Color(0xFFB78CFF)),
      QuizOption(id: 'coffin', label: kShapeMeta['coffin']!.name, hint: kShapeMeta['coffin']!.hint, bgPalette: 0, glow: const Color(0xFFFF3EA5)),
      QuizOption(id: 'square', label: kShapeMeta['square']!.name, hint: kShapeMeta['square']!.hint, bgPalette: 1, glow: const Color(0xFFFFD36E)),
      QuizOption(id: 'oval', label: kShapeMeta['oval']!.name, hint: kShapeMeta['oval']!.hint, bgPalette: 3, glow: const Color(0xFF37E0FF)),
    ],
  ),
  _StepConfig(
    key: 'palette',
    kicker: 'La paleta',
    titleBefore: '¿Cuál es ',
    titleAccent: 'tu paleta',
    titleAfter: '?',
    subtitle: 'Elige la gama de colores con la que te sentirías más tú.',
    options: [
      for (final entry in kPaletteMeta.entries)
        () {
          const bgMap = {'aurora': 4, 'berry': 2, 'nude': 1, 'tropics': 3, 'noir': 0};
          final bg = bgMap[entry.key] ?? 0;
          return QuizOption(
            id: entry.key,
            label: entry.value.name,
            hint: entry.value.hint,
            colors: entry.value.colors,
            bgPalette: bg,
            glow: hexColor(entry.value.colors[1]),
          );
        }(),
    ],
  ),
  _StepConfig(
    key: 'finish',
    kicker: 'El acabado',
    titleBefore: '¿Qué ',
    titleAccent: 'brillo',
    titleAfter: ' te hace suspirar?',
    subtitle: 'Textura, reflejo y personalidad en cada detalle.',
    options: [
      QuizOption(id: 'gloss', label: kFinishMeta['gloss']!.name, hint: kFinishMeta['gloss']!.hint, bgPalette: 1, glow: const Color(0xFFFF8FB8)),
      QuizOption(id: 'chrome', label: kFinishMeta['chrome']!.name, hint: kFinishMeta['chrome']!.hint, bgPalette: 0, glow: const Color(0xFFC09CFF)),
      QuizOption(id: 'glitter', label: kFinishMeta['glitter']!.name, hint: kFinishMeta['glitter']!.hint, bgPalette: 5, glow: const Color(0xFFFFD36E)),
      QuizOption(id: 'french', label: kFinishMeta['french']!.name, hint: kFinishMeta['french']!.hint, bgPalette: 4, glow: const Color(0xFFFFE5EF)),
    ],
  ),
  _StepConfig(
    key: 'detail',
    kicker: 'El nivel de arte',
    titleBefore: '¿Cuánto ',
    titleAccent: 'arte',
    titleAfter: ' quieres lucir?',
    subtitle: 'Tú pones la intensidad; nosotras el pincel.',
    options: [
      QuizOption(id: 'minimal', label: kDetailMeta['minimal']!.name, hint: kDetailMeta['minimal']!.hint, bgPalette: 1, glow: const Color(0xFFFFD36E)),
      QuizOption(id: 'delicate', label: kDetailMeta['delicate']!.name, hint: kDetailMeta['delicate']!.hint, bgPalette: 4, glow: const Color(0xFFFF7FBF)),
      QuizOption(id: 'maximal', label: kDetailMeta['maximal']!.name, hint: kDetailMeta['maximal']!.hint, bgPalette: 5, glow: const Color(0xFFFF3EA5)),
    ],
  ),
];

const List<String> _analysisMessages = [
  'Leyendo tu paleta y tu ocasión…',
  'Cruzando forma, largo y acabado…',
  'Iluminando tu moodboard personal…',
];

const List<double> _analysisProgress = [0.26, 0.58, 0.86, 1.0];

// ---------------------------------------------------------------------------
// Page
// ---------------------------------------------------------------------------
class QuizPage extends StatefulWidget {
  const QuizPage({super.key, required this.coordinator});

  final AppCoordinator coordinator;

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> with TickerProviderStateMixin {
  final GlobalKey<QuizBackgroundState> _bgKey = GlobalKey<QuizBackgroundState>();
  final List<Timer> _timers = [];

  String _stage = 'intro'; // intro | question | analyzing | results
  int _step = 0;
  Map<String, String> _answers = {};
  int _paletteIndex = 0;
  bool _locked = false;
  int _analysisStep = 0;
  List<Recommendation>? _result;
  bool _copied = false;

  Offset? _tapGlobal;
  int _tapAtMs = 0;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _visible = widget.coordinator.tab == 1;
    widget.coordinator.addListener(_onCoordinatorChanged);
  }

  @override
  void dispose() {
    widget.coordinator.removeListener(_onCoordinatorChanged);
    _clearTimers();
    super.dispose();
  }

  void _onCoordinatorChanged() {
    final visible = widget.coordinator.tab == 1;
    if (visible != _visible && mounted) {
      setState(() => _visible = visible);
    }
  }

  void _clearTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  void _later(Duration delay, VoidCallback fn) {
    _timers.add(Timer(delay, () {
      if (mounted) fn();
    }));
  }

  void _onTapDown(Offset global) {
    _tapGlobal = global;
    _tapAtMs = DateTime.now().millisecondsSinceEpoch;
  }

  Offset _pulsePosition() {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_tapGlobal != null && now - _tapAtMs < 900) return _tapGlobal!;
    final size = MediaQuery.sizeOf(context);
    return Offset(size.width / 2, size.height * 0.42);
  }

  // ------------------------------------------------------------- navigation
  void _start() {
    _clearTimers();
    setState(() {
      _stage = 'question';
      _step = 0;
      _locked = false;
      _paletteIndex = 0;
    });
  }

  void _handleBack() {
    if (_locked || _stage != 'question') return;
    _clearTimers();
    HapticFeedback.selectionClick();
    setState(() {
      if (_step == 0) {
        _stage = 'intro';
      } else {
        _step -= 1;
      }
    });
  }

  void _exit() {
    widget.coordinator.goToTab(0);
  }

  void _restart() {
    _clearTimers();
    setState(() {
      _answers = {};
      _result = null;
      _step = 0;
      _stage = 'intro';
      _locked = false;
      _analysisStep = 0;
      _paletteIndex = 0;
      _copied = false;
      _tapGlobal = null;
    });
  }

  // --------------------------------------------------------------- answering
  void _select(QuizOption option) {
    if (_locked) return;
    final step = _steps[_step];
    _bgKey.currentState?.pulseAt(_pulsePosition(), option.glow);
    HapticFeedback.selectionClick();
    final next = Map<String, String>.from(_answers)..[step.key] = option.id;
    setState(() {
      _paletteIndex = option.bgPalette;
      _answers = next;
    });

    if (_step == _steps.length - 1) {
      _finishQuiz(next);
      return;
    }
    setState(() => _locked = true);
    _later(const Duration(milliseconds: 420), () {
      if (!mounted) return;
      setState(() {
        _step = math.min(_steps.length - 1, _step + 1);
        _locked = false;
      });
    });
  }

  void _finishQuiz(Map<String, String> answers) {
    final recs = recommend(answers);
    _clearTimers();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    setState(() {
      _result = recs;
      _stage = 'analyzing';
      _analysisStep = 0;
      _paletteIndex = 4;
      _locked = true;
    });

    // Fire-and-forget analytics: failures must never block results.
    widget.coordinator.backend
        .saveQuizSubmission(
          Map<String, String>.from(answers),
          recs.map((r) => r.design.id).toList(),
          recs.first.design.id,
          'android',
        )
        .catchError((Object _) {});

    if (reduceMotion) {
      setState(() {
        _stage = 'results';
        _analysisStep = 3;
        _locked = false;
      });
      return;
    }
    _later(const Duration(milliseconds: 780), () {
      if (mounted) setState(() => _analysisStep = 1);
    });
    _later(const Duration(milliseconds: 1580), () {
      if (mounted) setState(() => _analysisStep = 2);
    });
    _later(const Duration(milliseconds: 2450), () {
      if (mounted) {
        setState(() {
          _stage = 'results';
          _analysisStep = 3;
          _locked = false;
        });
      }
    });
  }

  // ------------------------------------------------------------------ booking
  void _book(Design design) {
    final slug = suggestedServiceFor(_answers, design);
    widget.coordinator.openBooking(serviceSlug: slug, lookId: design.id);
  }

  Future<void> _shareResult() async {
    final result = _result;
    if (result == null || result.isEmpty) return;
    final top = result.first;
    final code = encodeAnswers(_answers);
    final text = "✨ Mi look ideal en Lady's Spa es ${top.design.name} (${top.score}% de match). "
        'Mi código de estilo: $code · ¿Cuál es el tuyo?';
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      // Clipboard may be unavailable on some platforms; still show feedback.
    }
    if (!mounted) return;
    setState(() => _copied = true);
    showAppSnack(context, '¡Enlace copiado! Comparte tu resultado con quien quieras.');
    _later(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  String get _topBarLabel {
    switch (_stage) {
      case 'question':
        return 'Pregunta ${_step + 1} de ${_steps.length}';
      case 'analyzing':
        return 'Analizando tu estilo';
      case 'results':
        return 'Resultado listo';
      default:
        return 'Experiencia interactiva';
    }
  }

  // -------------------------------------------------------------------- build
  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return ColoredBox(
      color: AppColors.night,
      child: Stack(
        fit: StackFit.expand,
        children: [
          QuizBackground(key: _bgKey, paletteIndex: _paletteIndex, active: _visible),
          QuizPointerRegion(
            backgroundKey: _bgKey,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const QuizScrim(),
                SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      _QuizTopBar(
                        label: _topBarLabel,
                        stage: _stage,
                        step: _step,
                        onExit: _exit,
                      ),
                      Expanded(child: _buildStage(reduceMotion)),
                      const _QuizFooter(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStage(bool reduceMotion) {
    switch (_stage) {
      case 'question':
        return _buildQuestion(reduceMotion);
      case 'analyzing':
        return _AnalyzingView(analysisStep: _analysisStep, active: !reduceMotion);
      case 'results':
        final result = _result;
        if (result != null) {
          return _ResultsView(
            result: result,
            answers: _answers,
            copied: _copied,
            onBook: _book,
            onShare: _shareResult,
            onRestart: _restart,
            onOtherService: () => widget.coordinator.openBooking(),
          );
        }
        return _buildIntro();
      case 'intro':
      default:
        return _buildIntro();
    }
  }

  // -------------------------------------------------------------------- intro
  Widget _buildIntro() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _DarkBadge(label: 'Style Finder · 7 preguntas'),
              const SizedBox(height: 16),
              Text.rich(
                TextSpan(
                  style: AppType.display(size: 44, weight: FontWeight.w500, color: Colors.white, height: 0.97, letterSpacing: -0.8),
                  children: [
                    const TextSpan(text: 'Encuentra el diseño que '),
                    TextSpan(
                      text: 'ya es tuyo',
                      style: AppType.display(size: 44, weight: FontWeight.w500, italic: true, color: AppColors.neonPink, height: 0.97, letterSpacing: -0.8),
                    ),
                    const TextSpan(text: '.'),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Un cuestionario visual que se ilumina con cada respuesta. Cuéntanos tu ocasión, tu paleta y tu forma favorita; nuestro sistema cruza tus gustos con 12 looks curados y te revela tus tres matches perfectos.',
                style: AppType.manrope(size: 14.5, color: Colors.white.withValues(alpha: 0.72), height: 1.68),
              ),
              const SizedBox(height: 20),
              SpaButton(
                label: 'Comenzar el test',
                icon: Icons.auto_awesome,
                trailingIcon: Icons.arrow_forward_rounded,
                variant: SpaButtonVariant.neon,
                size: SpaButtonSize.lg,
                expanded: true,
                onPressed: _start,
              ),
              const SizedBox(height: 10),
              Center(
                child: Text(
                  '1 minuto · Sin registro · Resultado inmediato',
                  style: AppType.manrope(size: 12, color: Colors.white.withValues(alpha: 0.55)),
                ),
              ),
              const SizedBox(height: 14),
              const _IntroVisual(),
            ],
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------------- question
  Widget _buildQuestion(bool reduceMotion) {
    final step = _steps[_step];
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 740),
                child: AnimatedSwitcher(
                  duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(begin: const Offset(0.035, 0), end: Offset.zero).animate(animation),
                      child: child,
                    ),
                  ),
                  child: Column(
                    key: ValueKey('step-$_step'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: AppColors.neonPink,
                              shape: BoxShape.circle,
                              boxShadow: [BoxShadow(color: AppColors.neonPink.withValues(alpha: 0.8), blurRadius: 10, spreadRadius: 1)],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              step.kicker.toUpperCase(),
                              style: AppType.manrope(size: 11, weight: FontWeight.w800, letterSpacing: 1.9, color: AppColors.neonPink, height: 1.3),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text.rich(
                        TextSpan(
                          style: AppType.display(size: 36, weight: FontWeight.w500, color: Colors.white, height: 0.99, letterSpacing: -0.5),
                          children: [
                            TextSpan(text: step.titleBefore),
                            TextSpan(
                              text: step.titleAccent,
                              style: AppType.display(size: 36, weight: FontWeight.w500, italic: true, color: AppColors.neonPink, height: 0.99, letterSpacing: -0.5),
                            ),
                            TextSpan(text: step.titleAfter),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        step.subtitle,
                        style: AppType.manrope(size: 13.5, color: Colors.white.withValues(alpha: 0.66), height: 1.55),
                      ),
                      const SizedBox(height: 18),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 640;
                          final cols = switch (step.key) {
                            'type' || 'detail' => 3,
                            'length' => 3,
                            'palette' => wide ? 5 : 2,
                            _ => wide ? 4 : 2,
                          };
                          const spacing = 10.0;
                          final cardW = (constraints.maxWidth - spacing * (cols - 1)) / cols;
                          final artH = cols >= 3 ? 72.0 : 86.0;
                          final wrap = Wrap(
                            spacing: spacing,
                            runSpacing: spacing,
                            alignment: step.key == 'palette' && cols == 2 ? WrapAlignment.center : WrapAlignment.start,
                            children: [
                              for (final option in step.options)
                                SizedBox(
                                  width: cardW,
                                  child: _OptionCard(
                                    step: step.key,
                                    option: option,
                                    selected: _answers[step.key] == option.id,
                                    artHeight: artH,
                                    enabled: !_locked,
                                    onTapDown: _onTapDown,
                                    onTap: () => _select(option),
                                  ),
                                ),
                            ],
                          );
                          return wrap;
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 18, 8),
          child: Row(
            children: [
              TextButton.icon(
                onPressed: _locked ? null : _handleBack,
                icon: const Icon(Icons.arrow_back_rounded, size: 17, color: Colors.white),
                label: Text(
                  _step == 0 ? 'Volver al inicio' : 'Pregunta anterior',
                  style: AppType.manrope(size: 13, weight: FontWeight.w700, color: Colors.white),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  minimumSize: const Size(44, 44),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Toca una opción para continuar · tu elección ilumina el fondo',
                  textAlign: TextAlign.right,
                  style: AppType.manrope(size: 10.5, color: Colors.white.withValues(alpha: 0.45), height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Shared dark widgets
// ---------------------------------------------------------------------------
class _QuizTopBar extends StatelessWidget {
  const _QuizTopBar({required this.label, required this.stage, required this.step, required this.onExit});

  final String label;
  final String stage;
  final int step;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
      child: Row(
        children: [
          Flexible(
            flex: 5,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: const BrandLockup(compact: true, onDark: true, logoSize: 30),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: AppType.manrope(size: 11.5, weight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.78), height: 1.3),
                  ),
                ),
                if (stage == 'question') ...[
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < _steps.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: i == step ? 16 : 6,
                            height: 6,
                            margin: const EdgeInsets.only(left: 4),
                            decoration: BoxDecoration(
                              color: i <= step ? AppColors.neonPink : Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(99),
                              boxShadow: i == step
                                  ? [BoxShadow(color: AppColors.neonPink.withValues(alpha: 0.6), blurRadius: 10)]
                                  : null,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 4),
          TextButton.icon(
            onPressed: onExit,
            icon: const Icon(Icons.close_rounded, size: 16, color: Colors.white),
            label: Text('Salir', style: AppType.manrope(size: 12.5, weight: FontWeight.w700, color: Colors.white)),
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(44, 44),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuizFooter extends StatelessWidget {
  const _QuizFooter();

  @override
  Widget build(BuildContext context) {
    final style = AppType.manrope(size: 10.5, color: Colors.white.withValues(alpha: 0.36), weight: FontWeight.w600);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 2,
          children: [
            Text("Lady's Spa · Style Finder", style: style),
            Text('Hecho para enamorarte de tus manos', style: style),
            Text('12 looks · 7 preguntas', style: style),
          ],
        ),
      ),
    );
  }
}

class _DarkBadge extends StatelessWidget {
  const _DarkBadge({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.auto_awesome, size: 13, color: AppColors.neonPink),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              label.toUpperCase(),
              style: AppType.manrope(size: 10.5, weight: FontWeight.w800, letterSpacing: 1.6, color: Colors.white.withValues(alpha: 0.9), height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Intro visual: ring, three tilted look cards, bubbles
// ---------------------------------------------------------------------------
class _IntroVisual extends StatelessWidget {
  const _IntroVisual();

  Widget _tilted(String id, double angle) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        width: 132,
        height: 176,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1.4),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 26, offset: const Offset(0, 14))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.asset('assets/designs/$id.png', fit: BoxFit.cover),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 318,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.10), width: 1.4),
              gradient: RadialGradient(
                colors: [AppColors.neonViolet.withValues(alpha: 0.18), Colors.transparent],
              ),
            ),
          ),
          Positioned(left: 4, top: 40, child: _tilted('glazed-muse', 0.07)),
          Positioned(right: 4, top: 54, child: _tilted('berry-chrome', -0.09)),
          Positioned(top: 22, child: _tilted('aurora-bloom', -0.015)),
          Positioned(
            left: 8,
            top: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(999),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.auto_awesome, size: 12, color: AppColors.primary),
                  const SizedBox(width: 5),
                  Text('12 looks curados', style: AppType.manrope(size: 11.5, weight: FontWeight.w700, color: AppColors.ink)),
                ],
              ),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 18,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.night2,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                boxShadow: [BoxShadow(color: AppColors.neonCyan.withValues(alpha: 0.2), blurRadius: 18)],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.neonCyan,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: AppColors.neonCyan.withValues(alpha: 0.8), blurRadius: 8)],
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text('Tu match en segundos', style: AppType.manrope(size: 11.5, weight: FontWeight.w700, color: Colors.white)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Option card
// ---------------------------------------------------------------------------
class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.step,
    required this.option,
    required this.selected,
    required this.artHeight,
    required this.enabled,
    required this.onTapDown,
    required this.onTap,
  });

  final String step;
  final QuizOption option;
  final bool selected;
  final double artHeight;
  final bool enabled;
  final ValueChanged<Offset> onTapDown;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(22);
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: '${option.label}. ${option.hint}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (d) => onTapDown(d.globalPosition) : null,
        onTap: enabled ? onTap : null,
        child: AnimatedScale(
          scale: selected ? 1.025 : 1,
          duration: const Duration(milliseconds: 170),
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 170),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: selected
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [option.glow, AppColors.neonPink, AppColors.neonViolet, AppColors.neonCyan],
                    )
                  : null,
              color: selected ? null : Colors.white.withValues(alpha: 0.06),
              border: selected ? null : Border.all(color: Colors.white.withValues(alpha: 0.14), width: 1),
              boxShadow: selected
                  ? [
                      BoxShadow(color: option.glow.withValues(alpha: 0.5), blurRadius: 30, spreadRadius: -4),
                      BoxShadow(color: AppColors.neonViolet.withValues(alpha: 0.3), blurRadius: 18, offset: const Offset(0, 8)),
                    ]
                  : null,
            ),
            padding: const EdgeInsets.all(1.7),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xE6140A1F),
                borderRadius: BorderRadius.circular(20.3),
              ),
              padding: const EdgeInsets.fromLTRB(6, 13, 6, 12),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OptionArt(step: step, option: option, height: artHeight),
                      const SizedBox(height: 7),
                      Text(
                        option.label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.manrope(size: 13.5, weight: FontWeight.w800, color: Colors.white, height: 1.22),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        option.hint,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.manrope(size: 11, weight: FontWeight.w500, color: Colors.white.withValues(alpha: 0.64), height: 1.36),
                      ),
                    ],
                  ),
                  Positioned(
                    top: -6,
                    right: -4,
                    child: IgnorePointer(
                      child: AnimatedScale(
                        scale: selected ? 1 : 0.4,
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutBack,
                        child: AnimatedOpacity(
                          opacity: selected ? 1 : 0,
                          duration: const Duration(milliseconds: 150),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(colors: [AppColors.neonPink, AppColors.neonViolet]),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.4),
                              boxShadow: [BoxShadow(color: AppColors.neonPink.withValues(alpha: 0.6), blurRadius: 12)],
                            ),
                            child: const Icon(Icons.check_rounded, size: 14, color: Colors.white),
                          ),
                        ),
                      ),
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

// ---------------------------------------------------------------------------
// Analyzing view
// ---------------------------------------------------------------------------
class _AnalyzingView extends StatefulWidget {
  const _AnalyzingView({required this.analysisStep, required this.active});
  final int analysisStep;
  final bool active;

  @override
  State<_AnalyzingView> createState() => _AnalyzingViewState();
}

class _AnalyzingViewState extends State<_AnalyzingView> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
    if (widget.active) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant _AnalyzingView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = _analysisMessages[math.min(widget.analysisStep, 2)];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Orb(controller: _controller, active: widget.active),
              const SizedBox(height: 24),
              Text.rich(
                textAlign: TextAlign.center,
                TextSpan(
                  style: AppType.display(size: 35, weight: FontWeight.w500, color: Colors.white, height: 1.0),
                  children: [
                    const TextSpan(text: 'Creando tu '),
                    TextSpan(
                      text: 'moodboard',
                      style: AppType.display(size: 35, weight: FontWeight.w500, italic: true, color: AppColors.neonPink, height: 1.0),
                    ),
                    const TextSpan(text: '…'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                child: Text(
                  status,
                  key: ValueKey(status),
                  textAlign: TextAlign.center,
                  style: AppType.manrope(size: 14.5, color: Colors.white.withValues(alpha: 0.76), height: 1.5, weight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 22),
              LayoutBuilder(
                builder: (context, constraints) {
                  final target = _analysisProgress[math.min(widget.analysisStep, 3)];
                  return Container(
                    height: 8,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(99)),
                    alignment: Alignment.centerLeft,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: target),
                      duration: const Duration(milliseconds: 620),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) => Container(
                        width: constraints.maxWidth * value,
                        height: 8,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(99),
                          gradient: const LinearGradient(colors: [AppColors.neonPink, AppColors.neonViolet, AppColors.neonCyan]),
                          boxShadow: [BoxShadow(color: AppColors.neonPink.withValues(alpha: 0.5), blurRadius: 14)],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 22),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: const [
                  _GlassChip('7 respuestas'),
                  _GlassChip('12 looks'),
                  _GlassChip('1 match perfecto'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassChip extends StatelessWidget {
  const _GlassChip(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Text(label, style: AppType.manrope(size: 12, weight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.82))),
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb({required this.controller, required this.active});
  final AnimationController controller;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final t = active ? controller : null;
    return SizedBox(
      width: 210,
      height: 210,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final v = t == null ? 0.25 : controller.value;
          final pulseA = 0.5 + 0.5 * math.sin(v * math.pi * 2 * 3);
          final pulseB = 0.5 + 0.5 * math.sin(v * math.pi * 2 * 2 + 1.6);
          final pulseC = 0.5 + 0.5 * math.sin(v * math.pi * 2 * 4 + 0.7);
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 180 + pulseA * 26,
                height: 180 + pulseA * 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.neonPink.withValues(alpha: 0.18 + 0.28 * (1 - pulseA)), width: 1.6),
                ),
              ),
              Container(
                width: 142 + pulseB * 22,
                height: 142 + pulseB * 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.neonViolet.withValues(alpha: 0.25 + 0.35 * (1 - pulseB)), width: 1.8),
                ),
              ),
              Container(
                width: 106 + pulseC * 16,
                height: 106 + pulseC * 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.neonCyan.withValues(alpha: 0.22 + 0.38 * pulseC), width: 1.8),
                  boxShadow: [BoxShadow(color: AppColors.neonCyan.withValues(alpha: 0.14 * pulseC), blurRadius: 26, spreadRadius: 4)],
                ),
              ),
              // Scanning tick marks around the outer ring
              Transform.rotate(
                angle: v * math.pi * 2 * 2,
                child: CustomPaint(size: const Size(198, 198), painter: _OrbTicksPainter()),
              ),
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.neonPink, AppColors.neonViolet],
                  ),
                  boxShadow: [
                    BoxShadow(color: AppColors.neonPink.withValues(alpha: 0.55), blurRadius: 34, spreadRadius: 2),
                    BoxShadow(color: AppColors.neonViolet.withValues(alpha: 0.45), blurRadius: 18, offset: const Offset(0, 8)),
                  ],
                ),
                child: Transform.rotate(
                  angle: math.sin(v * math.pi * 2) * 0.25,
                  child: const Icon(Icons.auto_awesome, size: 34, color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _OrbTicksPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 4;
    final paint = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 36; i++) {
      final a = i * math.pi * 2 / 36;
      final isMajor = i % 3 == 0;
      paint.color = (isMajor ? AppColors.neonCyan : Colors.white).withValues(alpha: isMajor ? 0.7 : 0.18);
      final p1 = c + Offset(math.cos(a), math.sin(a)) * (r - (isMajor ? 7 : 4));
      final p2 = c + Offset(math.cos(a), math.sin(a)) * r;
      canvas.drawLine(p1, p2, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _OrbTicksPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// Results view
// ---------------------------------------------------------------------------
class _ResultsView extends StatelessWidget {
  const _ResultsView({
    required this.result,
    required this.answers,
    required this.copied,
    required this.onBook,
    required this.onShare,
    required this.onRestart,
    required this.onOtherService,
  });

  final List<Recommendation> result;
  final Map<String, String> answers;
  final bool copied;
  final ValueChanged<Design> onBook;
  final VoidCallback onShare;
  final VoidCallback onRestart;
  final VoidCallback onOtherService;

  @override
  Widget build(BuildContext context) {
    final top = result.first;
    final paletteName = kPaletteMeta[answers['palette']]?.name ?? '';
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 26),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _DarkBadge(label: 'Tu estilo descifrado'),
              const SizedBox(height: 12),
              Text.rich(
                TextSpan(
                  style: AppType.display(size: 38, weight: FontWeight.w500, color: Colors.white, height: 0.98, letterSpacing: -0.6),
                  children: [
                    const TextSpan(text: 'Tu look es '),
                    TextSpan(
                      text: '${top.design.name}.',
                      style: AppType.display(size: 38, weight: FontWeight.w500, italic: true, color: AppColors.neonPink, height: 0.98, letterSpacing: -0.6),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${matchLabel(top.score)}: analizamos tus 7 respuestas entre 12 diseños y estos son los tres que más se parecen a ti.',
                style: AppType.manrope(size: 14, color: Colors.white.withValues(alpha: 0.72), height: 1.62),
              ),
              const SizedBox(height: 18),
              // ------------------------------------------------ hero look card
              GlassCard(
                radius: 28,
                padding: const EdgeInsets.all(14),
                glowColor: AppColors.neonPink,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: AspectRatio(
                        aspectRatio: 1.02,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              top.design.image,
                              fit: BoxFit.cover,
                              semanticLabel: 'Diseño ${top.design.name}: ${top.design.subtitle}',
                            ),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Color(0x00000000), Color(0x00000000), Color(0x992A1720)],
                                  stops: [0.0, 0.6, 1.0],
                                ),
                              ),
                            ),
                            Positioned(
                              left: 12,
                              bottom: 12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                                decoration: BoxDecoration(
                                  color: const Color(0xB32A1720),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.auto_awesome, size: 12, color: Colors.white),
                                    const SizedBox(width: 5),
                                    Text(
                                      'Look #1 · ${top.design.type == 'hands' ? 'Manos' : 'Pies'}',
                                      style: AppType.manrope(size: 11.5, weight: FontWeight.w700, color: Colors.white),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _ScoreRing(score: top.score),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  top.design.tag.toUpperCase(),
                                  style: AppType.manrope(size: 10.5, weight: FontWeight.w800, letterSpacing: 1.6, color: AppColors.neonCyan, height: 1.3),
                                ),
                                const SizedBox(height: 3),
                                Text(top.design.name, style: AppType.display(size: 30, weight: FontWeight.w600, color: Colors.white, height: 1.0)),
                                const SizedBox(height: 2),
                                Text(
                                  top.design.subtitle,
                                  style: AppType.display(size: 19, weight: FontWeight.w500, italic: true, color: AppColors.neonPink, height: 1.15),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        top.design.description,
                        style: AppType.manrope(size: 14, color: Colors.white.withValues(alpha: 0.8), height: 1.66),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TU PALETA EN ESTE LOOK',
                            style: AppType.manrope(size: 10, weight: FontWeight.w800, letterSpacing: 1.5, color: Colors.white.withValues(alpha: 0.5), height: 1.3),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              for (final c in top.design.colors)
                                Container(
                                  width: 26,
                                  height: 26,
                                  margin: const EdgeInsets.only(right: 7),
                                  decoration: BoxDecoration(
                                    color: hexColor(c),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 1.4),
                                  ),
                                ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  paletteName,
                                  style: AppType.manrope(size: 12.5, weight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.86)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.045),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '¿Por qué es tuyo?',
                            style: AppType.manrope(size: 14.5, weight: FontWeight.w800, color: Colors.white, height: 1.3),
                          ),
                          const SizedBox(height: 9),
                          for (final reason in top.reasons)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 2),
                                    child: Icon(Icons.check_circle_outline_rounded, size: 17, color: AppColors.neonCyan),
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      reason,
                                      style: AppType.manrope(size: 13.5, color: Colors.white.withValues(alpha: 0.86), height: 1.5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    SpaButton(
                      label: 'Agendar este look',
                      icon: Icons.calendar_month_outlined,
                      trailingIcon: Icons.arrow_forward_rounded,
                      variant: SpaButtonVariant.neon,
                      size: SpaButtonSize.lg,
                      expanded: true,
                      onPressed: () => onBook(top.design),
                    ),
                    const SizedBox(height: 9),
                    SpaButton(
                      label: copied ? '¡Enlace copiado!' : 'Compartir resultado',
                      icon: copied ? Icons.check_rounded : Icons.share_outlined,
                      variant: SpaButtonVariant.ghostLight,
                      expanded: true,
                      onPressed: onShare,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // ------------------------------------------- secondary matches
              for (var i = 1; i < result.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _AltCard(
                    rec: result[i],
                    index: i,
                    onBook: () => onBook(result[i].design),
                  ),
                ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    child: SpaButton(
                      label: 'Volver a hacer el test',
                      icon: Icons.refresh_rounded,
                      variant: SpaButtonVariant.ghostLight,
                      size: SpaButtonSize.sm,
                      onPressed: onRestart,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Center(
                child: TextButton(
                  onPressed: onOtherService,
                  style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          'Prefiero elegir otro servicio',
                          textAlign: TextAlign.center,
                          style: AppType.manrope(
                            size: 12.5,
                            weight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.72),
                            decoration: TextDecoration.underline,
                            decorationColor: Colors.white54,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.arrow_forward_rounded, size: 14, color: Colors.white.withValues(alpha: 0.72)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScoreRing extends StatelessWidget {
  const _ScoreRing({required this.score});
  final int score;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 68,
      height: 68,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: score / 100),
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => CustomPaint(
          painter: _ScoreRingPainter(progress: value),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$score%', style: AppType.manrope(size: 17, weight: FontWeight.w800, color: Colors.white, height: 1.1)),
                Text('match', style: AppType.manrope(size: 9, weight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.62), height: 1.2)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreRingPainter extends CustomPainter {
  const _ScoreRingPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 4;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = Colors.white.withValues(alpha: 0.14);
    canvas.drawCircle(center, radius, bg);
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.4
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 3 / 2,
        colors: [AppColors.neonPink, AppColors.neonViolet, AppColors.neonCyan, AppColors.neonPink],
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress.clamp(0.0, 1.0), false, fg);
  }

  @override
  bool shouldRepaint(covariant _ScoreRingPainter oldDelegate) => oldDelegate.progress != progress;
}

class _AltCard extends StatelessWidget {
  const _AltCard({required this.rec, required this.index, required this.onBook});

  final Recommendation rec;
  final int index;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final design = rec.design;
    return GlassCard(
      radius: 26,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 172,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(design.image, fit: BoxFit.cover, semanticLabel: 'Diseño ${design.name}: ${design.subtitle}'),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xCC140A1F),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                      ),
                      child: Text('${rec.score}% match', style: AppType.manrope(size: 11.5, weight: FontWeight.w800, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ALTERNATIVA #${index + 1} · ${design.tag}'.toUpperCase(),
                  style: AppType.manrope(size: 10.5, weight: FontWeight.w800, letterSpacing: 1.5, color: AppColors.neonCyan, height: 1.3),
                ),
                const SizedBox(height: 4),
                Text(design.name, style: AppType.display(size: 27, weight: FontWeight.w600, color: Colors.white, height: 1.0)),
                const SizedBox(height: 2),
                Text(design.subtitle, style: AppType.display(size: 18, weight: FontWeight.w500, italic: true, color: Colors.white.withValues(alpha: 0.82), height: 1.2)),
                const SizedBox(height: 8),
                Text(design.description, style: AppType.manrope(size: 13, color: Colors.white.withValues(alpha: 0.7), height: 1.62)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final c in design.colors)
                      Container(
                        width: 16,
                        height: 16,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: hexColor(c),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                SpaButton(
                  label: 'Elegir este look',
                  trailingIcon: Icons.arrow_forward_rounded,
                  variant: SpaButtonVariant.ghostLight,
                  size: SpaButtonSize.sm,
                  expanded: true,
                  onPressed: onBook,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
