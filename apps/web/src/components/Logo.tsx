import { Link } from 'react-router-dom';

interface LogoProps {
  variant?: 'light' | 'dark';
  compact?: boolean;
  to?: string;
  sealOnly?: boolean;
  className?: string;
}

export default function Logo({ variant = 'light', compact = false, to = '/', sealOnly = false, className = '' }: LogoProps) {
  const content = (
    <>
      <span className="brand__seal">
        <img src="/images/logo-circle.png" alt="Logo circular de Lady's Spa" width={52} height={52} />
      </span>
      {!sealOnly && (
        <span className="brand__text">
          <span className="brand__name">Lady&apos;s Spa</span>
          {!compact && <span className="brand__sub">Nail atelier &amp; beauty</span>}
        </span>
      )}
    </>
  );
  const cls = `brand brand--${variant} ${compact ? 'brand--compact' : ''} ${className}`;
  if (to === '#') return <span className={cls}>{content}</span>;
  return (
    <Link to={to} className={cls}>
      {content}
      <span className="sr-only">— inicio</span>
    </Link>
  );
}
