/// Contact, location and demo placeholders (mirrors `apps/web/src/lib/site.ts`).
class Site {
  const Site._();

  static const String name = "Lady's Spa";
  static const String tagline = 'Nail atelier & beauty spa';
  static const String city = 'Colombia';
  static const String address = 'Dirección por confirmar · Colombia';
  static const String whatsappNumber = '573001234567';
  static const String whatsappDisplay = '+57 300 123 4567';
  static const String email = 'hola@ladysspa.co';
  static const String instagram = '@ladysspa';
  static const String instagramUrl = 'https://instagram.com/ladysspa';
  static const String demoAdminPasscode = 'lady2026';
  static const String demoLookupPhone = '300 123 4567';
}

String whatsappUrl(String message) =>
    'https://wa.me/${Site.whatsappNumber}?text=${Uri.encodeComponent(message)}';
