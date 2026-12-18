import { Outlet, useLocation } from 'react-router-dom';
import { MessageCircle } from 'lucide-react';
import Header from './Header';
import Footer from './Footer';
import { whatsappUrl } from '../lib/site';

export default function SiteLayout() {
  const { pathname } = useLocation();
  const showFloat = pathname === '/';
  return (
    <>
      <Header />
      <main id="contenido">
        <Outlet />
      </main>
      <Footer />
      {showFloat && (
        <a
          className="wa-float"
          href={whatsappUrl('Hola Lady’s Spa, quiero información y agendar una cita.')}
          target="_blank"
          rel="noreferrer"
          aria-label="Escríbenos por WhatsApp"
        >
          <MessageCircle size={19} />
          <span>Escríbenos</span>
        </a>
      )}
    </>
  );
}
