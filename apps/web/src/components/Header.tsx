import { useEffect, useState } from 'react';
import { Link, useLocation } from 'react-router-dom';
import { Calendar, LockKeyhole, Menu, Sparkles, X } from 'lucide-react';
import Logo from './Logo';

const NAV = [
  { label: 'Inicio', to: '/' },
  { label: 'Servicios', to: '/#servicios' },
  { label: 'Style Finder', to: '/#style-finder' },
  { label: 'Galería', to: '/#galeria' },
  { label: 'Contacto', to: '/#contacto' },
];

export default function Header() {
  const [open, setOpen] = useState(false);
  const [scrolled, setScrolled] = useState(false);
  const location = useLocation();

  useEffect(() => {
    const onScroll = () => setScrolled(window.scrollY > 12);
    onScroll();
    window.addEventListener('scroll', onScroll, { passive: true });
    return () => window.removeEventListener('scroll', onScroll);
  }, []);

  useEffect(() => {
    setOpen(false);
  }, [location.pathname, location.hash]);

  useEffect(() => {
    document.body.style.overflow = open ? 'hidden' : '';
    return () => {
      document.body.style.overflow = '';
    };
  }, [open]);

  return (
    <>
      <div className="announce">
        <div className="container announce__inner">
          <span className="pill pill--live">Agenda abierta</span>
          <span>
            <strong>Lun a Vie</strong> 9:00 a. m. – 6:00 p. m.
          </span>
          <span className="announce__dot" aria-hidden="true" />
          <span className="announce__extra">
            <strong>Sáb</strong> 9:00 a. m. – 2:00 p. m.
          </span>
          <span className="announce__dot announce__extra" aria-hidden="true" />
          <span className="announce__extra">Reserva en línea en menos de 1 minuto</span>
        </div>
      </div>

      <header className={`site-header ${scrolled ? 'is-scrolled' : ''}`}>
        <div className="container site-header__inner">
          <Logo />
          <nav className="site-nav" aria-label="Navegación principal">
            {NAV.map((item) => (
              <Link key={item.to} to={item.to}>
                {item.label}
              </Link>
            ))}
          </nav>
          <div className="site-header__actions">
            <Link to="/admin" className="icon-btn" aria-label="Acceso administrativo" title="Acceso administrativo">
              <LockKeyhole size={17} />
            </Link>
            <Link to="/agenda" className="btn btn--primary">
              <Calendar size={17} />
              Agendar cita
            </Link>
            <button
              type="button"
              className="icon-btn menu-toggle"
              onClick={() => setOpen(true)}
              aria-label="Abrir menú"
              aria-expanded={open}
            >
              <Menu size={20} />
            </button>
          </div>
        </div>
      </header>

      {open && (
        <div className="mobile-menu" role="dialog" aria-modal="true" aria-label="Menú de navegación">
          <div className="mobile-menu__top">
            <Logo compact />
            <button type="button" className="icon-btn" onClick={() => setOpen(false)} aria-label="Cerrar menú">
              <X size={20} />
            </button>
          </div>
          <nav className="mobile-menu__links" aria-label="Navegación móvil">
            {NAV.map((item, index) => (
              <Link key={item.to} to={item.to} onClick={() => setOpen(false)}>
                <span>0{index + 1}</span>
                {item.label}
              </Link>
            ))}
            <Link to="/mis-citas" onClick={() => setOpen(false)}>
              <span>06</span>
              Mis citas
            </Link>
          </nav>
          <div className="mobile-menu__footer">
            <Link to="/recomendador" className="btn btn--outline btn--block" onClick={() => setOpen(false)}>
              <Sparkles size={17} />
              Descubrir mi diseño
            </Link>
            <Link to="/agenda" className="btn btn--primary btn--block" onClick={() => setOpen(false)}>
              <Calendar size={17} />
              Agendar mi cita
            </Link>
          </div>
        </div>
      )}
    </>
  );
}
