import { Link } from 'react-router-dom';
import { Clock, Instagram, LockKeyhole, Mail, MapPin, MessageCircle } from 'lucide-react';
import Logo from './Logo';
import { SITE, whatsappUrl } from '../lib/site';

export default function Footer() {
  return (
    <footer className="site-footer">
      <div className="container">
        <div className="site-footer__grid">
          <div className="site-footer__about">
            <Logo variant="dark" />
            <p>
              Manos y pies que enamoran. Diseño a tu medida, agenda inteligente y un recomiendador de estilo hecho para
              consentirte.
            </p>
            <div className="site-footer__social">
              <a href={SITE.instagramUrl} target="_blank" rel="noreferrer" aria-label="Instagram de Lady's Spa">
                <Instagram size={17} />
              </a>
              <a href={whatsappUrl('Hola Lady’s Spa, quiero información sobre sus servicios.')} target="_blank" rel="noreferrer" aria-label="WhatsApp de Lady's Spa">
                <MessageCircle size={17} />
              </a>
              <a href={`mailto:${SITE.email}`} aria-label="Correo electrónico de Lady's Spa">
                <Mail size={17} />
              </a>
            </div>
          </div>

          <div className="site-footer__col">
            <h4>Explora</h4>
            <ul>
              <li><Link to="/">Inicio</Link></li>
              <li><Link to="/#servicios">Servicios</Link></li>
              <li><Link to="/recomendador">Style Finder</Link></li>
              <li><Link to="/#galeria">Galería de looks</Link></li>
            </ul>
          </div>

          <div className="site-footer__col">
            <h4>Tu cita</h4>
            <ul>
              <li><Link to="/agenda">Agendar cita</Link></li>
              <li><Link to="/mis-citas">Consultar mis citas</Link></li>
              <li><Link to="#contacto">Horarios y ubicación</Link></li>
              <li><Link to="/admin">Acceso administrativo</Link></li>
            </ul>
          </div>

          <div className="site-footer__col">
            <h4>Visítanos</h4>
            <ul>
              <li style={{ display: 'flex', gap: 10 }}>
                <MapPin size={16} style={{ flex: 'none', marginTop: 4, color: '#f7a7c4' }} />
                <span>{SITE.address}</span>
              </li>
              <li style={{ display: 'flex', gap: 10 }}>
                <Clock size={16} style={{ flex: 'none', marginTop: 4, color: '#f7a7c4' }} />
                <span>Lun–Vie 9:00 a. m. – 6:00 p. m.<br />Sáb 9:00 a. m. – 2:00 p. m.</span>
              </li>
              <li style={{ display: 'flex', gap: 10 }}>
                <MessageCircle size={16} style={{ flex: 'none', marginTop: 4, color: '#f7a7c4' }} />
                <a href={whatsappUrl('Hola Lady’s Spa, quiero agendar una cita.')} target="_blank" rel="noreferrer">
                  {SITE.whatsappDisplay}
                </a>
              </li>
            </ul>
          </div>
        </div>

        <div className="site-footer__bottom">
          <span>© 2026 Lady&apos;s Spa · Proyecto universitario. Todos los derechos reservados.</span>
          <span style={{ display: 'inline-flex', alignItems: 'center', gap: 14 }}>
            <span>Hecho con brillo en {SITE.city}</span>
            <Link to="/admin" aria-label="Acceso administrativo">
              <LockKeyhole size={15} />
            </Link>
          </span>
        </div>
      </div>
    </footer>
  );
}
