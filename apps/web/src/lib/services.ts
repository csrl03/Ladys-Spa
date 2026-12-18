import type { BusinessHour, Service } from './types';

export const SEED_SERVICES: Service[] = [
  {
    id: 'manicura-spa',
    slug: 'manicura-spa',
    name: 'Manicura Spa',
    description:
      'Limpieza profunda, cutícula impecable, exfoliación e hidratación con aceites nutritivos. Tus manos, renovadas desde la base.',
    category: 'manos',
    durationMin: 45,
    priceCop: 35000,
    icon: 'hand',
    sortOrder: 1,
  },
  {
    id: 'semipermanente',
    slug: 'semipermanente',
    name: 'Semipermanente + diseño',
    description:
      'Esmaltado de larga duración con brillo espejo, color a elección y un detalle de arte para llevar tu estilo al siguiente nivel.',
    category: 'manos',
    durationMin: 75,
    priceCop: 65000,
    icon: 'sparkles',
    sortOrder: 2,
  },
  {
    id: 'acrilicas',
    slug: 'acrilicas',
    name: 'Acrílicas esculpidas',
    description:
      'Extensión a medida con la forma y el largo que sueñas. Incluye diseño personalizado y acabado de alta duración.',
    category: 'manos',
    durationMin: 120,
    priceCop: 95000,
    icon: 'gem',
    sortOrder: 3,
  },
  {
    id: 'pedicura-spa',
    slug: 'pedicura-spa',
    name: 'Pedicura Spa',
    description:
      'Un ritual completo para tus pies: baño de sales, exfoliación, cutícula, masaje y esmaltado clásico.',
    category: 'pies',
    durationMin: 60,
    priceCop: 50000,
    icon: 'flower',
    sortOrder: 4,
  },
  {
    id: 'pedicura-semi',
    slug: 'pedicura-semi',
    name: 'Pedicura Semipermanente',
    description:
      'Pedicura spa con esmaltado semipermanente y arte decorativo para pies que brillan con cada paso.',
    category: 'pies',
    durationMin: 75,
    priceCop: 65000,
    icon: 'palette',
    sortOrder: 5,
  },
  {
    id: 'combo-manos-pies',
    slug: 'combo-manos-pies',
    name: 'Combo Manos + Pies',
    description:
      'Manicura y pedicura semipermanente en una sola cita, con diseño a juego para tu look completo.',
    category: 'combo',
    durationMin: 150,
    priceCop: 110000,
    icon: 'heart',
    sortOrder: 6,
  },
  {
    id: 'cejas',
    slug: 'cejas',
    name: 'Diseño de cejas',
    description:
      'Visagismo, limpieza, definición y nutrición para enmarcar tu mirada con un efecto natural y prolijo.',
    category: 'cejas',
    durationMin: 30,
    priceCop: 25000,
    icon: 'eye',
    sortOrder: 7,
  },
];

// Mon–Fri: 09:00–13:00 + 14:00–18:00 (8 working hours). Sat: 09:00–14:00. Sun: closed.
export const SEED_BUSINESS_HOURS: BusinessHour[] = [
  ...[1, 2, 3, 4, 5].flatMap((weekday) => [
    { weekday, startTime: '09:00', endTime: '13:00' },
    { weekday, startTime: '14:00', endTime: '18:00' },
  ]),
  { weekday: 6, startTime: '09:00', endTime: '14:00' },
];

export const CATEGORY_LABELS: Record<string, string> = {
  manos: 'Manos',
  pies: 'Pies',
  combo: 'Manos + Pies',
  cejas: 'Cejas',
};
