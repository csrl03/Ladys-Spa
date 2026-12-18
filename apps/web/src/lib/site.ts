// Contact, location and social placeholders. Replace before launch.
export const SITE = {
  name: "Lady's Spa",
  tagline: 'Nail atelier & beauty spa',
  city: 'Colombia',
  address: 'Dirección por confirmar · Colombia',
  whatsappNumber: '573001234567',
  whatsappDisplay: '+57 300 123 4567',
  email: 'hola@ladysspa.co',
  instagram: '@ladysspa',
  instagramUrl: 'https://instagram.com/ladysspa',
  demoAdminPasscode: 'lady2026',
  demoLookupPhone: '300 123 4567',
} as const;

export function whatsappUrl(message: string): string {
  return `https://wa.me/${SITE.whatsappNumber}?text=${encodeURIComponent(message)}`;
}
