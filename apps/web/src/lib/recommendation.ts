import type {
  Design,
  DetailKey,
  FinishKey,
  LengthKey,
  OccasionKey,
  PaletteKey,
  QuizAnswers,
  QuizQuestionKey,
  Recommendation,
  ShapeKey,
  ServiceTypeAnswer,
} from './types';

export interface OptionMeta {
  id: string;
  label: string;
  hint: string;
}

export const TYPE_OPTIONS: (OptionMeta & { id: ServiceTypeAnswer })[] = [
  { id: 'hands', label: 'Manos', hint: 'Manicura y arte para tus manos' },
  { id: 'feet', label: 'Pies', hint: 'Pedicura y diseño para tus pies' },
  { id: 'both', label: 'Manos y pies', hint: 'Un look completo a juego' },
];

export const OCCASION_META: Record<OccasionKey, { name: string; hint: string }> = {
  daily: { name: 'Día a día', hint: 'Prolijo, fresco y versátil' },
  date: { name: 'Cita especial', hint: 'Un detalle que enamora' },
  bride: { name: 'Novia o evento', hint: 'Elegancia para recordar' },
  vacation: { name: 'Vacaciones', hint: 'Color, sol y buena energía' },
};

export const LENGTH_META: Record<LengthKey, { name: string; hint: string }> = {
  short: { name: 'Cortitas', hint: 'Pulidas y prácticas' },
  medium: { name: 'Medio', hint: 'El balance perfecto' },
  long: { name: 'Largo', hint: 'Protagonistas y dramáticas' },
};

export const SHAPE_META: Record<ShapeKey, { name: string; hint: string }> = {
  almond: { name: 'Almendra', hint: 'Estiliza y suaviza' },
  coffin: { name: 'Coffin', hint: 'Moderna y editorial' },
  square: { name: 'Cuadrada suave', hint: 'Clásica y prolija' },
  oval: { name: 'Ovalada', hint: 'Femenina y natural' },
};

export const PALETTE_META: Record<PaletteKey, { name: string; hint: string; colors: string[] }> = {
  aurora: {
    name: 'Rosa aurora',
    hint: 'Lila, rosa chrome y blanco perla',
    colors: ['#C9B8FF', '#FF9CCB', '#FFF3FA', '#8B5CF6'],
  },
  berry: {
    name: 'Berry intenso',
    hint: 'Ciruela, magenta y destellos chispeantes',
    colors: ['#5B1647', '#C0267A', '#FF5FA8', '#FFD1E8'],
  },
  nude: {
    name: 'Nude luminoso',
    hint: 'Leche, arena y oro suave',
    colors: ['#F6D7C8', '#E7B98F', '#FFF7F0', '#E6C27A'],
  },
  tropics: {
    name: 'Trópico vibrante',
    hint: 'Coral, mango y turquesa',
    colors: ['#FF6B57', '#FFB347', '#2ED3C6', '#FF8FB1'],
  },
  noir: {
    name: 'Noir & oro',
    hint: 'Negro espejo, ciruela y oro',
    colors: ['#17121B', '#3B2540', '#E9C46A', '#F6E7CE'],
  },
};

export const FINISH_META: Record<FinishKey, { name: string; hint: string }> = {
  gloss: { name: 'Glossy espejo', hint: 'Brillo limpio y jugoso' },
  chrome: { name: 'Chrome / ojo de gato', hint: 'Efecto metálico hipnótico' },
  glitter: { name: 'Glitter & azúcar', hint: 'Destellos que enamoran' },
  french: { name: 'Francés delicado', hint: 'Borde fino y elegante' },
};

export const DETAIL_META: Record<DetailKey, { name: string; hint: string; level: 1 | 2 | 3 }> = {
  minimal: { name: 'Minimalista', hint: 'Pocos elementos, mucho estilo', level: 1 },
  delicate: { name: 'Detalles delicados', hint: 'Un acento especial', level: 2 },
  maximal: { name: 'Maximalista', hint: 'Arte protagonista en cada uña', level: 3 },
};

export const QUIZ_ORDER: QuizQuestionKey[] = [
  'type',
  'occasion',
  'length',
  'shape',
  'palette',
  'finish',
  'detail',
];

export const DESIGN_LIBRARY: Design[] = [
  {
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
    image: '/images/designs/aurora-bloom.webp',
    tag: 'Más deseado',
  },
  {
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
    image: '/images/designs/glazed-muse.webp',
    tag: 'Favorito diario',
  },
  {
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
    image: '/images/designs/berry-chrome.webp',
    tag: 'Noche especial',
  },
  {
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
    image: '/images/designs/mariposa-lila.webp',
    tag: 'Modo novia',
  },
  {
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
    image: '/images/designs/cafe-tortuga.webp',
    tag: 'Trend tortuga',
  },
  {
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
    image: '/images/designs/blanc-de-lune.webp',
    tag: 'Novia',
  },
  {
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
    image: '/images/designs/solar-coral.webp',
    tag: 'Verano',
  },
  {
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
    image: '/images/designs/jardin-secreto.webp',
    tag: 'Arte en pies',
  },
  {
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
    image: '/images/designs/noir-or.webp',
    tag: 'Editorial',
  },
  {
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
    image: '/images/designs/brisa-nude.webp',
    tag: 'Clean girl',
  },
  {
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
    image: '/images/designs/candy-pop.webp',
    tag: 'Max color',
  },
  {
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
    image: '/images/designs/luna-berry.webp',
    tag: 'Noche mágica',
  },
];

export function getDesignById(id: string | null | undefined): Design | undefined {
  return DESIGN_LIBRARY.find((d) => d.id === id);
}

/**
 * Weighted, explainable scoring (max 100):
 * type 26 · palette 20 · finish 16 · occasion 14 · detail 10 · length 8 · shape 6.
 */
export function recommend(answers: QuizAnswers): Recommendation[] {
  const detailLevel = DETAIL_META[answers.detail].level;

  const scored = DESIGN_LIBRARY.map((design) => {
    let score = 0;
    const reasons: string[] = [];

    const paletteHit = design.palettes.includes(answers.palette);
    const finishHit = design.finishes.includes(answers.finish);
    const occasionHit = design.occasions.includes(answers.occasion);
    const typeHit = answers.type === 'both' || design.type === answers.type;
    const lengthHit = design.lengths.includes(answers.length);
    const shapeHit = design.shapes.includes(answers.shape);
    const detailGap = Math.abs(design.detail - detailLevel);
    const detailScore = Math.max(0, 10 - 3 * detailGap);

    if (typeHit) score += 26;
    if (paletteHit) score += 20;
    if (finishHit) score += 16;
    if (occasionHit) score += 14;
    score += detailScore;
    if (lengthHit) score += 8;
    if (shapeHit) score += 6;

    if (paletteHit) {
      reasons.push(`Tu paleta ${PALETTE_META[answers.palette].name} es la protagonista de este look.`);
    }
    if (finishHit) {
      reasons.push(`El acabado ${FINISH_META[answers.finish].name.toLowerCase()} le da exactamente el brillo que buscas.`);
    }
    if (occasionHit) {
      reasons.push(`Pensado para ${OCCASION_META[answers.occasion].name.toLowerCase()}: se siente especial sin esfuerzo.`);
    }
    if (typeHit) {
      reasons.push(
        answers.type === 'both'
          ? 'Funciona increíble en manos y pies para un look completo.'
          : `Diseñado para realzar tus ${answers.type === 'hands' ? 'manos' : 'pies'}.`,
      );
    }
    if (detailScore === 10) {
      reasons.push(`Nivel de arte ${DETAIL_META[answers.detail].name.toLowerCase()}, tal como lo pediste.`);
    }
    if (lengthHit) reasons.push(`El largo ${LENGTH_META[answers.length].name.toLowerCase()} y la forma ${SHAPE_META[answers.shape].name.toLowerCase()} le sientan perfecto.`);

    if (reasons.length === 0) {
      reasons.push('Un comodín que eleva cualquier estilo y se adapta a tu cita.');
    }

    return { design, score, reasons: reasons.slice(0, 4) };
  });

  return scored
    .map((item, index) => ({ item, index }))
    .sort((a, b) => b.item.score - a.item.score || a.index - b.index)
    .slice(0, 3)
    .map(({ item }) => item);
}

/** Suggested service slug for the booking CTA. */
export function suggestedServiceFor(answers: QuizAnswers, top: Design): string {
  if (answers.type === 'both') return 'combo-manos-pies';
  return top.suggestedService;
}

export function matchLabel(score: number): string {
  if (score >= 95) return 'Match casi perfecto';
  if (score >= 85) return 'Match increíble';
  if (score >= 70) return 'Match ideal';
  return 'También te puede encantar';
}
