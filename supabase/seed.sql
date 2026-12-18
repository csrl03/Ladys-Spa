-- ============================================================================
-- Lady's Spa — seed data (services & business hours)
-- Run after 20261217000100_init.sql. Idempotent.
-- ============================================================================

insert into public.services (slug, name, description, category, duration_min, price_cop, icon, sort_order, is_active)
values
  ('manicura-spa', 'Manicura Spa', 'Limpieza profunda, cutícula impecable, exfoliación e hidratación con aceites nutritivos. Tus manos, renovadas desde la base.', 'manos', 45, 35000, 'hand', 1, true),
  ('semipermanente', 'Semipermanente + diseño', 'Esmaltado de larga duración con brillo espejo, color a elección y un detalle de arte para llevar tu estilo al siguiente nivel.', 'manos', 75, 65000, 'sparkles', 2, true),
  ('acrilicas', 'Acrílicas esculpidas', 'Extensión a medida con la forma y el largo que sueñas. Incluye diseño personalizado y acabado de alta duración.', 'manos', 120, 95000, 'gem', 3, true),
  ('pedicura-spa', 'Pedicura Spa', 'Un ritual completo para tus pies: baño de sales, exfoliación, cutícula, masaje y esmaltado clásico.', 'pies', 60, 50000, 'flower', 4, true),
  ('pedicura-semi', 'Pedicura Semipermanente', 'Pedicura spa con esmaltado semipermanente y arte decorativo para pies que brillan con cada paso.', 'pies', 75, 65000, 'palette', 5, true),
  ('combo-manos-pies', 'Combo Manos + Pies', 'Manicura y pedicura semipermanente en una sola cita, con diseño a juego para tu look completo.', 'combo', 150, 110000, 'heart', 6, true),
  ('cejas', 'Diseño de cejas', 'Visagismo, limpieza, definición y nutrición para enmarcar tu mirada con un efecto natural y prolijo.', 'cejas', 30, 25000, 'eye', 7, true)
on conflict (slug) do update
  set name = excluded.name,
      description = excluded.description,
      category = excluded.category,
      duration_min = excluded.duration_min,
      price_cop = excluded.price_cop,
      icon = excluded.icon,
      sort_order = excluded.sort_order,
      is_active = true;

-- Horario: lunes a viernes 8 h (9-13 y 14-18), sábado 9-14, domingo cerrado.
insert into public.business_hours (weekday, start_time, end_time)
values
  (1, '09:00', '13:00'), (1, '14:00', '18:00'),
  (2, '09:00', '13:00'), (2, '14:00', '18:00'),
  (3, '09:00', '13:00'), (3, '14:00', '18:00'),
  (4, '09:00', '13:00'), (4, '14:00', '18:00'),
  (5, '09:00', '13:00'), (5, '14:00', '18:00'),
  (6, '09:00', '14:00')
on conflict (weekday, start_time) do update
  set end_time = excluded.end_time;

-- Remove any weekday rows not present in the official schedule (safe on re-run).
delete from public.business_hours
where not (
  (weekday between 1 and 5 and start_time in ('09:00'::time, '14:00'::time)) or
  (weekday = 6 and start_time = '09:00'::time)
);
