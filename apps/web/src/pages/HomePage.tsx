import { useEffect, useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import {
  ArrowRight,
  ArrowUpRight,
  Calendar,
  CalendarCheck,
  Check,
  Clock,
  Eye,
  Flower2,
  Gem,
  Heart,
  ImagePlus,
  Instagram,
  Mail,
  MapPin,
  Palette,
  Plus,
  Quote,
  Sparkles,
  Star,
  Wand2,
  X,
  type LucideIcon,
} from 'lucide-react';
import Reveal from '../components/Reveal';
import { backend } from '../lib/backend';
import { CATEGORY_LABELS, SEED_SERVICES } from '../lib/services';
import { DESIGN_LIBRARY, PALETTE_META } from '../lib/recommendation';
import { formatCop, durationLabel, capitalize } from '../lib/format';
import { SITE, whatsappUrl } from '../lib/site';
import type { Design, Service } from '../lib/types';

const SERVICE_ICONS: Record<string, LucideIcon> = {
  hand: Sparkles,
  sparkles: Sparkles,
  gem: Gem,
  flower: Flower2,
  palette: Palette,
  heart: Heart,
  eye: Eye,
};

const EXPERIENCE = [
  {
    icon: Wand2,
    title: 'Diseño con intención',
    text: 'Nada de copiar por copiar. Escuchamos tu estilo, tu ocasión y tu personalidad para crear unas uñas que se sientan tuyas.',
  },
  {
    icon: CalendarCheck,
    title: 'Agenda sin esperas',
    text: 'Consulta los horarios libres en tiempo real y reserva en segundos. Tu cupo queda bloqueado al instante, sin idas y vueltas.',
  },
  {
    icon: Sparkles,
    title: 'Style Finder',
    text: 'Siete preguntas y una experiencia visual te revelan tres looks afines a tu paleta, forma y acabado favoritos.',
  },
  {
    icon: ImagePlus,
    title: 'Tu idea, nuestra guía',
    text: 'Adjunta hasta tres imágenes de referencia al agendar para que el diseño que imaginas llegue intacto a tu cita.',
  },
];

const TESTIMONIALS = [
  {
    quote:
      'Llegué sin saber qué pedir y el Style Finder me salvó. El diseño que me recomendó quedó igualito a lo que soñaba, ¡y la atención fue divina!',
    name: 'Valentina R.',
    detail: 'Semipermanente · Glazed Muse',
    initials: 'VR',
    tone: 'rose',
  },
  {
    quote:
      'Agendar fue demasiado fácil: elegí hora, subí la foto de referencia y listo. Cero esperas, cero cruces de horarios. Ya soy clienta fija.',
    name: 'Camila M.',
    detail: 'Acrílicas · Aurora Bloom',
    initials: 'CM',
    tone: 'lilac',
  },
  {
    quote:
      'El combo de manos y pies quedó espectacular. Me encantó poder ver los cupos reales antes de reservar y recibir recordatorio de mi cita.',
    name: 'Isabella G.',
    detail: 'Combo · Jardín Secreto',
    initials: 'IG',
    tone: 'gold',
  },
];

export default function HomePage() {
  const [services, setServices] = useState<Service[]>(SEED_SERVICES);
  const [filter, setFilter] = useState<'all' | 'hands' | 'feet'>('all');
  const [activeDesign, setActiveDesign] = useState<Design | null>(null);

  useEffect(() => {
    let cancelled = false;
    backend
      .listServices()
      .then((data) => {
        if (!cancelled && data.length > 0) setServices(data);
      })
      .catch(() => {
        /* keep seed services as fallback */
      });
    return () => {
      cancelled = true;
    };
  }, []);

  useEffect(() => {
    if (!activeDesign) return;
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') setActiveDesign(null);
    };
    document.addEventListener('keydown', onKey);
    document.body.style.overflow = 'hidden';
    return () => {
      document.removeEventListener('keydown', onKey);
      document.body.style.overflow = '';
    };
  }, [activeDesign]);

  const visibleDesigns = useMemo(
    () => DESIGN_LIBRARY.filter((d) => filter === 'all' || d.type === filter),
    [filter],
  );

  const openFinderCta = activeDesign
    ? `/agenda?look=${activeDesign.id}&service=${activeDesign.suggestedService}`
    : '/agenda';

  return (
    <>
      {/* ============================================================= HERO */}
      <section className="hero">
        <div className="hero__bg" aria-hidden="true">
          <span className="hero__blob hero__blob--one" />
          <span className="hero__blob hero__blob--two" />
          <span className="hero__dots" />
          <span className="hero__ring" />
        </div>
        <div className="container hero__grid">
          <div className="hero__copy">
            <span className="eyebrow hero__eyebrow">Nail atelier &amp; beauty spa · {SITE.city}</span>
            <h1>
              El arte de <em>brillar</em> empieza en tus manos.
            </h1>
            <p className="hero__lead">
              Manicura, pedicura y diseño de cejas con un toque de alta beauté. Agenda en segundos y descubre el
              diseño que habla por ti.
            </p>
            <div className="hero__cta">
              <Link to="/agenda" className="btn btn--primary btn--lg">
                <Calendar size={18} />
                Agendar mi cita
                <ArrowUpRight size={17} />
              </Link>
              <Link to="/recomendador" className="btn btn--outline btn--lg hero__cta-finder">
                <Sparkles size={18} />
                Descubrir mi diseño
              </Link>
            </div>
            <ul className="hero__perks" aria-label="Beneficios">
              <li>
                <span><Check size={13} /></span> Agenda en tiempo real
              </li>
              <li>
                <span><Check size={13} /></span> Diseño personalizado
              </li>
              <li>
                <span><Check size={13} /></span> Reserva sin registro
              </li>
            </ul>
          </div>

          <div className="hero__visual">
            <span className="hero__visual-backdrop" aria-hidden="true" />
            <figure className="hero__arch">
              <img
                src="/images/hero-hand-petals.jpg"
                alt="Manos con manicura francesa y pétalos de rosa"
                width={1024}
                height={683}
              />
              <figcaption className="hero__arch-caption">
                <Sparkles size={14} />
                Nuevos diseños cada temporada
              </figcaption>
            </figure>

            <Link to="/" className="hero__seal" aria-label="Lady's Spa">
              <img src="/images/logo-circle.png" alt="" width={132} height={132} />
            </Link>

            <div className="hero__float hero__float--looks">
              <div className="hero__float-looks-head">
                <span className="hero__float-kicker">Style Finder</span>
                <strong>Tu look, en 1 minuto</strong>
              </div>
              <div className="hero__look-thumbs">
                {['aurora-bloom', 'berry-chrome', 'glazed-muse'].map((id) => (
                  <img key={id} src={`/images/designs/${id}.webp`} alt="" width={46} height={58} loading="lazy" />
                ))}
                <span className="hero__look-more">
                  <Sparkles size={15} />
                </span>
              </div>
            </div>

            <div className="hero__float hero__float--live">
              <span className="hero__live-dot" aria-hidden="true" />
              <div>
                <strong>Agenda en vivo</strong>
                <span>Elige tu día y hora disponible</span>
              </div>
              <Link to="/agenda" aria-label="Ir a la agenda">
                <ArrowUpRight size={17} />
              </Link>
            </div>

            <span className="hero__spark hero__spark--a" aria-hidden="true">✦</span>
            <span className="hero__spark hero__spark--b" aria-hidden="true">✦</span>
          </div>
        </div>

        <div className="container">
          <div className="hero__stats">
            <div>
              <strong>+12</strong>
              <span>looks curados para inspirarte</span>
            </div>
            <div>
              <strong>8 h</strong>
              <span>de agenda diaria de lunes a viernes</span>
            </div>
            <div>
              <strong>3 pasos</strong>
              <span>para reservar tu cita ideal</span>
            </div>
            <div>
              <strong>100%</strong>
              <span>diseño hecho a tu medida</span>
            </div>
          </div>
        </div>
      </section>

      {/* ======================================================= EXPERIENCE */}
      <section className="section experience" id="experiencia">
        <div className="container experience__grid">
          <Reveal className="experience__intro">
            <span className="eyebrow">La experiencia Lady&apos;s</span>
            <h2>
              Más que unas uñas: <em>un ritual</em> para ti.
            </h2>
            <p>
              Creemos que consentirte es mucho más que un esmalte bonito. Es ese rato en el que el mundo espera, tus
              manos son las protagonistas y todo se diseña alrededor de tu estilo.
            </p>
            <blockquote className="experience__quote">
              <Quote size={22} />
              <p>
                “Cada cita empieza escuchándote y termina con una sonrisa frente al espejo. Ese es nuestro pequeño
                lujo.”
              </p>
              <Cite>— Equipo Lady&apos;s Spa</Cite>
            </blockquote>
            <Link to="/agenda" className="link-arrow">
              Vive la experiencia <ArrowRight size={15} />
            </Link>
          </Reveal>

          <div className="experience__cards">
            {EXPERIENCE.map((item, index) => {
              const Icon = item.icon;
              return (
                <Reveal as="article" className="exp-card" key={item.title} delay={index * 90}>
                  <div className="exp-card__top">
                    <span className="exp-card__icon">
                      <Icon size={22} strokeWidth={1.6} />
                    </span>
                    <span className="exp-card__num">0{index + 1}</span>
                  </div>
                  <h3>{item.title}</h3>
                  <p>{item.text}</p>
                </Reveal>
              );
            })}
          </div>
        </div>
      </section>

      {/* ========================================================= SERVICES */}
      <section className="section section--blush services" id="servicios">
        <div className="container">
          <div className="section-head">
            <div>
              <span className="eyebrow">Servicios</span>
              <h2>
                Para consentirte <em>de pies a cabeza</em>.
              </h2>
            </div>
            <div className="section-head__aside">
              <p>
                Elige tu ritual favorito. Cada servicio incluye asesoría de estilo, materiales de primera y ese
                acabado impecable que nos caracteriza.
              </p>
              <Link to="/agenda" className="link-arrow">
                Ver disponibilidad <ArrowRight size={15} />
              </Link>
            </div>
          </div>

          <div className="services__grid">
            {services.map((service, index) => {
              const Icon = SERVICE_ICONS[service.icon] ?? Sparkles;
              const featured = index === 1;
              return (
                <Reveal
                  as="article"
                  key={service.id}
                  delay={(index % 3) * 80}
                  className={`service-card ${featured ? 'service-card--featured' : ''}`}
                >
                  <div className="service-card__top">
                    <span className="service-card__icon">
                      <Icon size={21} strokeWidth={1.6} />
                    </span>
                    <span className="service-card__tag">{CATEGORY_LABELS[service.category] ?? service.category}</span>
                  </div>
                  <h3>{service.name}</h3>
                  <p>{service.description}</p>
                  <div className="service-card__meta">
                    <span>
                      <Clock size={14} />
                      {durationLabel(service.durationMin)}
                    </span>
                    <strong>{formatCop(service.priceCop)}</strong>
                  </div>
                  <Link to={`/agenda?service=${service.slug}`} className="service-card__link">
                    Reservar este servicio
                    <ArrowRight size={15} />
                  </Link>
                  {featured && <span className="service-card__ribbon">El más pedido</span>}
                </Reveal>
              );
            })}

            <Reveal as="article" className="service-card service-card--quiz" delay={80}>
              <span className="service-card__quiz-glow" aria-hidden="true" />
              <span className="service-card__tag service-card__tag--dark">Style Finder</span>
              <h3>¿No sabes cuál elegir?</h3>
              <p>Responde 7 preguntas visuales y te decimos qué look y servicio van perfecto contigo.</p>
              <Link to="/recomendador" className="btn btn--neon btn--sm">
                <Sparkles size={15} />
                Hacer el test
              </Link>
            </Reveal>
          </div>
          <p className="services__note">
            Precios de referencia en COP. Diseños especiales o largo extra se cotizan contigo antes de tu cita.
          </p>
        </div>
      </section>

      {/* ====================================================== STYLE FINDER */}
      <section className="finder-promo" id="style-finder">
        <div className="container">
          <Reveal className="finder-promo__panel">
            <div className="finder-promo__bg" aria-hidden="true">
              <span className="finder-promo__glow finder-promo__glow--pink" />
              <span className="finder-promo__glow finder-promo__glow--cyan" />
            </div>
            <div className="finder-promo__copy">
              <span className="eyebrow eyebrow--light eyebrow--no-line">
                <Sparkles size={14} />
                Style Finder · Experiencia interactiva
              </span>
              <h2>
                ¿No sabes qué pedir? <em>Tu estilo te lo dice.</em>
              </h2>
              <p>
                Sumérgete en una experiencia visual con luz, color y movimiento. Cuéntanos tu ocasión, tu paleta y tu
                forma favorita; nosotros cruzamos tus respuestas con nuestra colección de diseños y te mostramos tus
                tres looks más afines.
              </p>
              <div className="finder-promo__chips">
                <span><strong>01</strong> Tu ocasión</span>
                <span><strong>02</strong> Tu paleta</span>
                <span><strong>03</strong> Tu look ideal</span>
              </div>
              <div className="finder-promo__actions">
                <Link to="/recomendador" className="btn btn--neon btn--lg">
                  <Wand2 size={18} />
                  Encontrar mi diseño
                  <ArrowRight size={17} className="icon-arrow" />
                </Link>
                <span className="finder-promo__meta">7 preguntas · 1 minuto · 12 looks curados</span>
              </div>
            </div>

            <div className="finder-promo__visual" aria-hidden="true">
              <div className="finder-promo__card finder-promo__card--back" style={{ ['--rot' as string]: '-13deg' }}>
                <img src="/images/designs/candy-pop.webp" alt="" loading="lazy" />
              </div>
              <div className="finder-promo__card finder-promo__card--mid" style={{ ['--rot' as string]: '10deg' }}>
                <img src="/images/designs/aurora-bloom.webp" alt="" loading="lazy" />
              </div>
              <div className="finder-promo__card finder-promo__card--front">
                <img src="/images/designs/berry-chrome.webp" alt="" loading="lazy" />
              </div>
              <div className="finder-promo__match">
                <span>96%</span>
                <small>match contigo</small>
              </div>
              <div className="finder-promo__tag finder-promo__tag--one">Tu paleta ideal</div>
              <div className="finder-promo__tag finder-promo__tag--two">3 looks para ti</div>
            </div>
          </Reveal>
        </div>
      </section>

      {/* ========================================================== GALLERY */}
      <section className="section gallery" id="galeria">
        <div className="container">
          <div className="section-head">
            <div>
              <span className="eyebrow">Galería de estilos</span>
              <h2>
                Looks que <em>enamoran</em>.
              </h2>
            </div>
            <div className="section-head__aside">
              <p>Una curaduría de nuestros diseños favoritos. Toca cualquiera para ver sus detalles y reservarlo.</p>
              <div className="gallery__filters" role="tablist" aria-label="Filtrar galería">
                {(
                  [
                    ['all', 'Todos'],
                    ['hands', 'Manos'],
                    ['feet', 'Pies'],
                  ] as const
                ).map(([key, label]) => (
                  <button
                    key={key}
                    type="button"
                    role="tab"
                    aria-selected={filter === key}
                    className={`chip ${filter === key ? 'is-active' : ''}`}
                    onClick={() => setFilter(key)}
                  >
                    {label}
                  </button>
                ))}
              </div>
            </div>
          </div>

          <div className="gallery__grid">
            {visibleDesigns.map((design, index) => (
              <Reveal key={design.id} delay={(index % 4) * 70}>
                <button
                  type="button"
                  className="gallery__item"
                  onClick={() => setActiveDesign(design)}
                  aria-label={`Ver detalles de ${design.name}`}
                >
                  <img src={design.image} alt={`Diseño de uñas ${design.name}: ${design.subtitle}`} loading="lazy" />
                  <span className="gallery__shade" aria-hidden="true" />
                  <span className="gallery__type">{design.type === 'hands' ? 'Manos' : 'Pies'}</span>
                  <span className="gallery__view" aria-hidden="true">
                    <Plus size={15} />
                    Ver detalle
                  </span>
                </button>
              </Reveal>
            ))}
          </div>

          <div className="gallery__footer">
            <p>
              <Sparkles size={15} />
              ¿Te gusta alguno? Haz el Style Finder y descubre cuáles van mejor contigo.
            </p>
            <Link to="/recomendador" className="btn btn--outline">
              <Wand2 size={16} />
              Encontrar mi look
            </Link>
          </div>
        </div>
      </section>

      {/* ===================================================== TESTIMONIALS */}
      <section className="section section--blush testimonials">
        <div className="container">
          <div className="section-head section-head--center">
            <div>
              <span className="eyebrow eyebrow--center">Ellas ya brillan</span>
              <h2>
                Historias que nos <em>enamoran</em>.
              </h2>
            </div>
          </div>
          <div className="testimonials__grid">
            {TESTIMONIALS.map((item, index) => (
              <Reveal as="article" key={item.name} delay={index * 100} className="testimonial">
                <div className="testimonial__stars" role="img" aria-label="5 de 5 estrellas">
                  {Array.from({ length: 5 }).map((_, i) => (
                    <Star key={i} size={15} fill="currentColor" />
                  ))}
                </div>
                <p className="testimonial__quote">“{item.quote}”</p>
                <div className="testimonial__author">
                  <span className={`testimonial__avatar testimonial__avatar--${item.tone}`}>{item.initials}</span>
                  <div>
                    <strong>{item.name}</strong>
                    <span>{item.detail}</span>
                  </div>
                </div>
              </Reveal>
            ))}
          </div>
        </div>
      </section>

      {/* ========================================================== CONTACT */}
      <section className="section contact" id="contacto">
        <div className="container contact__grid">
          <Reveal className="contact__copy">
            <span className="eyebrow">Tu momento empieza aquí</span>
            <h2>
              Regálate un rato para <em>brillar</em>.
            </h2>
            <p>
              Reserva tu cita en línea, cuéntanos cómo imaginas tus uñas y déjanos hacer el resto. Si prefieres
              hablar con nosotras, escríbenos por WhatsApp y te ayudamos a elegir.
            </p>
            <div className="contact__actions">
              <Link to="/agenda" className="btn btn--primary btn--lg">
                <Calendar size={18} />
                Agendar mi cita
              </Link>
              <a
                href={whatsappUrl('Hola Lady’s Spa, quiero agendar una cita. ¿Me ayudan con la disponibilidad?')}
                target="_blank"
                rel="noreferrer"
                className="btn btn--outline btn--lg"
              >
                Escríbenos por WhatsApp
              </a>
            </div>
            <div className="contact__channels">
              <a href={whatsappUrl('Hola Lady’s Spa, quiero información.')} target="_blank" rel="noreferrer">
                <span><MapPin size={16} /></span>
                <div>
                  <small>WhatsApp</small>
                  <strong>{SITE.whatsappDisplay}</strong>
                </div>
              </a>
              <a href={SITE.instagramUrl} target="_blank" rel="noreferrer">
                <span><Instagram size={16} /></span>
                <div>
                  <small>Instagram</small>
                  <strong>{SITE.instagram}</strong>
                </div>
              </a>
              <a href={`mailto:${SITE.email}`}>
                <span><Mail size={16} /></span>
                <div>
                  <small>Correo</small>
                  <strong>{SITE.email}</strong>
                </div>
              </a>
            </div>
          </Reveal>

          <Reveal className="contact__card" delay={120}>
            <div className="contact__card-head">
              <span className="contact__card-icon">
                <Clock size={20} strokeWidth={1.6} />
              </span>
              <div>
                <span className="eyebrow eyebrow--no-line">Horario Lady&apos;s</span>
                <h3>Te esperamos con cita</h3>
              </div>
            </div>
            <ul className="contact__hours">
              <li>
                <span>Lunes a viernes</span>
                <strong>9:00 a. m. – 1:00 p. m. · 2:00 p. m. – 6:00 p. m.</strong>
              </li>
              <li>
                <span>Sábado</span>
                <strong>9:00 a. m. – 2:00 p. m.</strong>
              </li>
              <li>
                <span>Domingo</span>
                <strong className="is-closed">Cerrado</strong>
              </li>
            </ul>
            <div className="contact__card-note">
              <Sparkles size={16} />
              <p>
                <strong>8 horas de atención diaria</strong> de lunes a viernes y jornada ajustada el sábado. Cada cita
                se agenda según la duración de tu servicio.
              </p>
            </div>
            <div className="contact__location">
              <MapPin size={17} />
              <div>
                <strong>{SITE.address}</strong>
                <span>Agenda tu cita y te compartimos la ubicación exacta por WhatsApp.</span>
              </div>
            </div>
          </Reveal>
        </div>
      </section>

      {/* ==================================================== DESIGN MODAL */}
      {activeDesign && (
        <div
          className="design-modal"
          role="dialog"
          aria-modal="true"
          aria-label={`Detalles de ${activeDesign.name}`}
          onClick={(event) => {
            if (event.target === event.currentTarget) setActiveDesign(null);
          }}
        >
          <div className="design-modal__panel">
            <button type="button" className="design-modal__close" onClick={() => setActiveDesign(null)} aria-label="Cerrar">
              <X size={20} />
            </button>
            <div className="design-modal__image">
              <img src={`/images/designs/${activeDesign.id}.png`} alt={`Diseño ${activeDesign.name}`} />
            </div>
            <div className="design-modal__body">
              <span className="pill pill--blush">{activeDesign.type === 'hands' ? 'Manos' : 'Pies'} · {activeDesign.tag}</span>
              <h2>{activeDesign.name}</h2>
              <p className="design-modal__sub">{activeDesign.subtitle}</p>
              <p>{activeDesign.description}</p>

              <div className="design-modal__palette">
                <small>Paleta del look</small>
                <div>
                  {activeDesign.colors.map((color) => (
                    <span key={color} style={{ background: color }} title={color} />
                  ))}
                </div>
              </div>

              <dl className="design-modal__specs">
                <div>
                  <dt>Largo</dt>
                  <dd>{activeDesign.lengths.map((l) => capitalize(l)).join(' · ')}</dd>
                </div>
                <div>
                  <dt>Forma</dt>
                  <dd>{activeDesign.shapes.map((s) => capitalize(s)).join(' · ')}</dd>
                </div>
                <div>
                  <dt>Acabado</dt>
                  <dd>{activeDesign.finishes.map((f) => capitalize(f)).join(' · ')}</dd>
                </div>
                <div>
                  <dt>Nivel de arte</dt>
                  <dd>{['Minimalista', 'Detalles delicados', 'Maximalista'][activeDesign.detail - 1]}</dd>
                </div>
              </dl>

              <div className="design-modal__palette-note">
                Inspirado en la paleta {PALETTE_META[activeDesign.palettes[0]].name.toLowerCase()}.
              </div>

              <div className="design-modal__actions">
                <Link to={openFinderCta} className="btn btn--primary btn--block">
                  <Calendar size={17} />
                  Agendar este look
                </Link>
                <Link to="/recomendador" className="btn btn--outline btn--block" onClick={() => setActiveDesign(null)}>
                  <Wand2 size={16} />
                  Hacer el Style Finder
                </Link>
              </div>
            </div>
          </div>
        </div>
      )}
    </>
  );
}

function Cite({ children }: { children: React.ReactNode }) {
  return <cite>{children}</cite>;
}
