// Style Finder — deterministic recommendation engine.
// Port of `apps/web/src/lib/recommendation.ts` (identical weights, library,
// copy, ordering and reasons). Source of truth: docs/RECOMMENDATION_ENGINE.md.

class OptionMeta {
  const OptionMeta(this.id, this.label, this.hint);
  final String id;
  final String label;
  final String hint;
}

class NamedHint {
  const NamedHint(this.name, this.hint);
  final String name;
  final String hint;
}

class PaletteMeta {
  const PaletteMeta(this.name, this.hint, this.colors);
  final String name;
  final String hint;
  final List<String> colors;
}

class DetailMeta {
  const DetailMeta(this.name, this.hint, this.level);
  final String name;
  final String hint;
  final int level;
}

const List<OptionMeta> kTypeOptions = [
  OptionMeta('hands', 'Manos', 'Manicura y arte para tus manos'),
  OptionMeta('feet', 'Pies', 'Pedicura y diseño para tus pies'),
  OptionMeta('both', 'Manos y pies', 'Un look completo a juego'),
];

const Map<String, NamedHint> kOccasionMeta = {
  'daily': NamedHint('Día a día', 'Prolijo, fresco y versátil'),
  'date': NamedHint('Cita especial', 'Un detalle que enamora'),
  'bride': NamedHint('Novia o evento', 'Elegancia para recordar'),
  'vacation': NamedHint('Vacaciones', 'Color, sol y buena energía'),
};

const Map<String, NamedHint> kLengthMeta = {
  'short': NamedHint('Cortitas', 'Pulidas y prácticas'),
  'medium': NamedHint('Medio', 'El balance perfecto'),
  'long': NamedHint('Largo', 'Protagonistas y dramáticas'),
};

const Map<String, NamedHint> kShapeMeta = {
  'almond': NamedHint('Almendra', 'Estiliza y suaviza'),
  'coffin': NamedHint('Coffin', 'Moderna y editorial'),
  'square': NamedHint('Cuadrada suave', 'Clásica y prolija'),
  'oval': NamedHint('Ovalada', 'Femenina y natural'),
};

const Map<String, PaletteMeta> kPaletteMeta = {
  'aurora': PaletteMeta('Rosa aurora', 'Lila, rosa chrome y blanco perla', ['#C9B8FF', '#FF9CCB', '#FFF3FA', '#8B5CF6']),
  'berry': PaletteMeta('Berry intenso', 'Ciruela, magenta y destellos chispeantes', ['#5B1647', '#C0267A', '#FF5FA8', '#FFD1E8']),
  'nude': PaletteMeta('Nude luminoso', 'Leche, arena y oro suave', ['#F6D7C8', '#E7B98F', '#FFF7F0', '#E6C27A']),
  'tropics': PaletteMeta('Trópico vibrante', 'Coral, mango y turquesa', ['#FF6B57', '#FFB347', '#2ED3C6', '#FF8FB1']),
  'noir': PaletteMeta('Noir & oro', 'Negro espejo, ciruela y oro', ['#17121B', '#3B2540', '#E9C46A', '#F6E7CE']),
};

const Map<String, NamedHint> kFinishMeta = {
  'gloss': NamedHint('Glossy espejo', 'Brillo limpio y jugoso'),
  'chrome': NamedHint('Chrome / ojo de gato', 'Efecto metálico hipnótico'),
  'glitter': NamedHint('Glitter & azúcar', 'Destellos que enamoran'),
  'french': NamedHint('Francés delicado', 'Borde fino y elegante'),
};

const Map<String, DetailMeta> kDetailMeta = {
  'minimal': DetailMeta('Minimalista', 'Pocos elementos, mucho estilo', 1),
  'delicate': DetailMeta('Detalles delicados', 'Un acento especial', 2),
  'maximal': DetailMeta('Maximalista', 'Arte protagonista en cada uña', 3),
};

const List<String> kQuizOrder = ['type', 'occasion', 'length', 'shape', 'palette', 'finish', 'detail'];

class Design {
  const Design({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.description,
    required this.type,
    required this.palettes,
    required this.finishes,
    required this.occasions,
    required this.lengths,
    required this.shapes,
    required this.detail,
    required this.suggestedService,
    required this.colors,
    required this.tag,
  });

  final String id;
  final String name;
  final String subtitle;
  final String description;
  final String type; // hands | feet
  final List<String> palettes;
  final List<String> finishes;
  final List<String> occasions;
  final List<String> lengths;
  final List<String> shapes;
  final int detail; // 1..3
  final String suggestedService;
  final List<String> colors;
  final String tag;

  /// Bundled asset path (`assets/designs/<id>.png`).
  String get image => 'assets/designs/$id.png';
}

const List<Design> kDesignLibrary = [
  Design(
    id: 'aurora-bloom',
    name: 'Aurora Bloom',
    subtitle: 'Orquídea lila & chrome',
    description:
        'Almendra lila con chrome perlado, orquídeas pintadas a mano y destellos dorados. Un diseño que florece con la luz y roba miradas.',
    type: 'hands',
    palettes: ['aurora'],
    finishes: ['chrome', 'gloss'],
    occasions: ['date', 'bride'],
    lengths: ['medium', 'long'],
    shapes: ['almond', 'coffin'],
    detail: 3,
    suggestedService: 'acrilicas',
    colors: ['#C7A6FF', '#F79AC8', '#FFF3FB', '#8C5CF6'],
    tag: 'Más deseado',
  ),
  Design(
    id: 'glazed-muse',
    name: 'Glazed Muse',
    subtitle: 'Glaseado lechoso & french sutil',
    description:
        'Uñas ovaladas con efecto glazed donut, french blanco finísimo y un velo de perla. La elegancia silenciosa que combina con todo.',
    type: 'hands',
    palettes: ['nude', 'aurora'],
    finishes: ['gloss', 'french'],
    occasions: ['daily', 'bride'],
    lengths: ['short', 'medium'],
    shapes: ['oval', 'almond'],
    detail: 1,
    suggestedService: 'semipermanente',
    colors: ['#FFE2E4', '#F6B4C4', '#FFFFFF', '#EBC8B8'],
    tag: 'Favorito diario',
  ),
  Design(
    id: 'berry-chrome',
    name: 'Berry Chrome',
    subtitle: 'Ojo de gato magenta',
    description:
        'Coffin en tonos berry con banda de ojo de gato magenta y una uña de azúcar glitter. Intenso, magnético y perfecto para una noche especial.',
    type: 'hands',
    palettes: ['berry', 'noir'],
    finishes: ['chrome', 'glitter'],
    occasions: ['date', 'daily'],
    lengths: ['medium', 'long'],
    shapes: ['coffin', 'almond'],
    detail: 2,
    suggestedService: 'acrilicas',
    colors: ['#7A1B55', '#FF3EA5', '#B23AFF', '#2B0A24'],
    tag: 'Noche especial',
  ),
  Design(
    id: 'mariposa-lila',
    name: 'Mariposa Lila',
    subtitle: 'Mariposas & cristales',
    description:
        'Base lila nacarado con mariposas delicadas en violeta y oro, más cristales diminutos que atrapan la luz. Soñador y sofisticado.',
    type: 'hands',
    palettes: ['aurora'],
    finishes: ['gloss', 'glitter'],
    occasions: ['bride', 'date'],
    lengths: ['medium', 'long'],
    shapes: ['almond', 'coffin'],
    detail: 3,
    suggestedService: 'acrilicas',
    colors: ['#D8C4FF', '#FF9AC8', '#FFD36E', '#FFF6FB'],
    tag: 'Modo novia',
  ),
  Design(
    id: 'cafe-tortuga',
    name: 'Café Tortuga',
    subtitle: 'Tortuga & acento oro',
    description:
        'Cuadrada suave en tonos café y caramelo con manchas tortuga, brillo espejo y una uña en oro chrome. Cálido, moderno y muy chic.',
    type: 'hands',
    palettes: ['nude', 'noir'],
    finishes: ['gloss', 'chrome'],
    occasions: ['daily', 'date'],
    lengths: ['short', 'medium'],
    shapes: ['square', 'oval'],
    detail: 2,
    suggestedService: 'semipermanente',
    colors: ['#4B2A1E', '#B9784A', '#E4B98C', '#E9C46A'],
    tag: 'Trend tortuga',
  ),
  Design(
    id: 'blanc-de-lune',
    name: 'Blanc de Lune',
    subtitle: 'Novia perla & cristal',
    description:
        'Almendra en leche de perla con french blanco, filo dorado y cristales diminutos. Un look nupcial luminoso que nunca pasa de moda.',
    type: 'hands',
    palettes: ['nude', 'aurora'],
    finishes: ['french', 'gloss', 'glitter'],
    occasions: ['bride', 'date'],
    lengths: ['medium', 'long'],
    shapes: ['almond', 'oval'],
    detail: 2,
    suggestedService: 'acrilicas',
    colors: ['#FFF8F3', '#F2D7D9', '#E8D9FF', '#E8C27A'],
    tag: 'Novia',
  ),
  Design(
    id: 'solar-coral',
    name: 'Solar Coral',
    subtitle: 'Coral & flor de mango',
    description:
        'Pies con esmaltado coral luminoso, flores blancas de centro mango y un toque de glitter dorado. Energía de sol en cada paso.',
    type: 'feet',
    palettes: ['tropics'],
    finishes: ['gloss', 'glitter'],
    occasions: ['vacation', 'daily'],
    lengths: ['short', 'medium'],
    shapes: ['square', 'oval'],
    detail: 2,
    suggestedService: 'pedicura-semi',
    colors: ['#FF6B57', '#FFB347', '#FFE3A3', '#FF9FB2'],
    tag: 'Verano',
  ),
  Design(
    id: 'jardin-secreto',
    name: 'Jardín Secreto',
    subtitle: 'Hojas tropicales & lila',
    description:
        'Pies en lila soñador con hojas tropicales verde menta y flores rosadas. Un jardín miniaturizado para llevar a todas partes.',
    type: 'feet',
    palettes: ['aurora', 'tropics'],
    finishes: ['gloss', 'glitter'],
    occasions: ['vacation', 'date'],
    lengths: ['short', 'medium'],
    shapes: ['oval', 'square'],
    detail: 3,
    suggestedService: 'pedicura-semi',
    colors: ['#B78CFF', '#FF74B7', '#37C9A8', '#F9E8FF'],
    tag: 'Arte en pies',
  ),
  Design(
    id: 'noir-or',
    name: 'Noir & Or',
    subtitle: 'Brillo espejo & línea dorada',
    description:
        'Coffin negro espejo con french dorado, líneas gráficas y escarcha dorada sutil. Minimal, editorial y absolutamente elegante.',
    type: 'hands',
    palettes: ['noir'],
    finishes: ['chrome', 'gloss'],
    occasions: ['date', 'daily'],
    lengths: ['short', 'medium', 'long'],
    shapes: ['coffin', 'almond'],
    detail: 2,
    suggestedService: 'semipermanente',
    colors: ['#17121B', '#3A2B40', '#E9C46A', '#FFF1CC'],
    tag: 'Editorial',
  ),
  Design(
    id: 'brisa-nude',
    name: 'Brisa Nude',
    subtitle: 'French cremoso de pies',
    description:
        'Ovaladas en nude cremoso con french blanco finísimo y un punto dorado. Limpio, fresco y perfecto para cualquier plan.',
    type: 'feet',
    palettes: ['nude'],
    finishes: ['french', 'gloss'],
    occasions: ['daily', 'bride'],
    lengths: ['short', 'medium'],
    shapes: ['square', 'oval'],
    detail: 1,
    suggestedService: 'pedicura-spa',
    colors: ['#F3D4C4', '#FFEDE3', '#FFFFFF', '#E7B79C'],
    tag: 'Clean girl',
  ),
  Design(
    id: 'candy-pop',
    name: 'Candy Pop',
    subtitle: 'Mármol vibrante & glitter',
    description:
        'Coffin con remolinos de mármol rosa, turquesa y amarillo, más glitter finísimo. Divertido, atrevido y lleno de personalidad.',
    type: 'hands',
    palettes: ['tropics'],
    finishes: ['glitter', 'gloss'],
    occasions: ['vacation', 'daily'],
    lengths: ['medium', 'long'],
    shapes: ['coffin', 'square'],
    detail: 3,
    suggestedService: 'acrilicas',
    colors: ['#FF5FA2', '#3DD6D0', '#FFD447', '#8B5CF6'],
    tag: 'Max color',
  ),
  Design(
    id: 'luna-berry',
    name: 'Luna Berry',
    subtitle: 'Berry estrellado & oro',
    description:
        'Pies ovalados en berry profundo con luna creciente dorada y estrellas brillantes. Un cielo nocturno en miniatura para tus pies.',
    type: 'feet',
    palettes: ['berry', 'noir'],
    finishes: ['chrome', 'glitter'],
    occasions: ['date', 'vacation'],
    lengths: ['short', 'medium'],
    shapes: ['oval', 'square'],
    detail: 2,
    suggestedService: 'pedicura-semi',
    colors: ['#5B1647', '#C0267A', '#FF86C8', '#F6D27A'],
    tag: 'Noche mágica',
  ),
];

Design? getDesignById(String? id) {
  if (id == null) return null;
  for (final d in kDesignLibrary) {
    if (d.id == id) return d;
  }
  return null;
}

class Recommendation {
  const Recommendation({required this.design, required this.score, required this.reasons});
  final Design design;
  final int score;
  final List<String> reasons;
}

/// Weighted, explainable scoring (max 100):
/// type 26 · palette 20 · finish 16 · occasion 14 · detail 10 · length 8 · shape 6.
List<Recommendation> recommend(Map<String, String> answers) {
  final detailLevel = kDetailMeta[answers['detail']]!.level;
  final paletteKey = answers['palette']!;
  final finishKey = answers['finish']!;
  final occasionKey = answers['occasion']!;
  final typeKey = answers['type']!;
  final lengthKey = answers['length']!;
  final shapeKey = answers['shape']!;
  final detailKey = answers['detail']!;

  final scored = <({Design design, int score, List<String> reasons, int index})>[];
  for (var i = 0; i < kDesignLibrary.length; i++) {
    final design = kDesignLibrary[i];
    var score = 0;
    final reasons = <String>[];

    final paletteHit = design.palettes.contains(paletteKey);
    final finishHit = design.finishes.contains(finishKey);
    final occasionHit = design.occasions.contains(occasionKey);
    final typeHit = typeKey == 'both' || design.type == typeKey;
    final lengthHit = design.lengths.contains(lengthKey);
    final shapeHit = design.shapes.contains(shapeKey);
    final detailGap = (design.detail - detailLevel).abs();
    final detailScore = (10 - 3 * detailGap) < 0 ? 0 : 10 - 3 * detailGap;

    if (typeHit) score += 26;
    if (paletteHit) score += 20;
    if (finishHit) score += 16;
    if (occasionHit) score += 14;
    score += detailScore;
    if (lengthHit) score += 8;
    if (shapeHit) score += 6;

    if (paletteHit) {
      reasons.add('Tu paleta ${kPaletteMeta[paletteKey]!.name} es la protagonista de este look.');
    }
    if (finishHit) {
      reasons.add('El acabado ${kFinishMeta[finishKey]!.name.toLowerCase()} le da exactamente el brillo que buscas.');
    }
    if (occasionHit) {
      reasons.add(
        'Pensado para ${kOccasionMeta[occasionKey]!.name.toLowerCase()}: se siente especial sin esfuerzo.',
      );
    }
    if (typeHit) {
      reasons.add(
        typeKey == 'both'
            ? 'Funciona increíble en manos y pies para un look completo.'
            : 'Diseñado para realzar tus ${typeKey == 'hands' ? 'manos' : 'pies'}.',
      );
    }
    if (detailScore == 10) {
      reasons.add('Nivel de arte ${kDetailMeta[detailKey]!.name.toLowerCase()}, tal como lo pediste.');
    }
    if (lengthHit) {
      reasons.add(
        'El largo ${kLengthMeta[lengthKey]!.name.toLowerCase()} y la forma ${kShapeMeta[shapeKey]!.name.toLowerCase()} le sientan perfecto.',
      );
    }
    if (reasons.isEmpty) {
      reasons.add('Un comodín que eleva cualquier estilo y se adapta a tu cita.');
    }

    scored.add((
      design: design,
      score: score,
      reasons: reasons.length > 4 ? reasons.sublist(0, 4) : reasons,
      index: i,
    ));
  }

  scored.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    return byScore != 0 ? byScore : a.index.compareTo(b.index);
  });

  return scored
      .take(3)
      .map((item) => Recommendation(design: item.design, score: item.score, reasons: item.reasons))
      .toList();
}

/// Suggested service slug for the booking CTA.
String suggestedServiceFor(Map<String, String> answers, Design top) {
  if (answers['type'] == 'both') return 'combo-manos-pies';
  return top.suggestedService;
}

String matchLabel(int score) {
  if (score >= 95) return 'Match casi perfecto';
  if (score >= 85) return 'Match increíble';
  if (score >= 70) return 'Match ideal';
  return 'También te puede encantar';
}

String encodeAnswers(Map<String, String> answers) => kQuizOrder.map((k) => answers[k] ?? '').join('.');

/// Parses a share code (`hands.bride.long.almond.aurora.chrome.maximal`).
Map<String, String>? parseAnswerCode(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  final parts = raw.split('.');
  if (parts.length != kQuizOrder.length) return null;
  const valueSets = {
    'type': ['hands', 'feet', 'both'],
    'occasion': ['daily', 'date', 'bride', 'vacation'],
    'length': ['short', 'medium', 'long'],
    'shape': ['almond', 'coffin', 'square', 'oval'],
    'palette': ['aurora', 'berry', 'nude', 'tropics', 'noir'],
    'finish': ['gloss', 'chrome', 'glitter', 'french'],
    'detail': ['minimal', 'delicate', 'maximal'],
  };
  final result = <String, String>{};
  for (var i = 0; i < kQuizOrder.length; i++) {
    final key = kQuizOrder[i];
    if (!valueSets[key]!.contains(parts[i])) return null;
    result[key] = parts[i];
  }
  return result;
}
