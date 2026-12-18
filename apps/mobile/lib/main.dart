import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/backend.dart';
import 'core/config.dart';
import 'core/demo_backend.dart';
import 'core/supabase_backend.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));

  BookingBackend backend;
  if (AppConfig.useSupabase) {
    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl.trim(),
        publishableKey: AppConfig.supabaseAnonKey.trim(),
      );
      backend = SupabaseBackend(Supabase.instance.client);
      debugPrint("[Lady's Spa] DATA_MODE=supabase → SupabaseBackend activo.");
    } catch (error) {
      // Never crash on startup: fall back to the offline demo backend.
      debugPrint("[Lady's Spa] No se pudo iniciar Supabase ($error). Usando modo demo.");
      backend = DemoBackend();
    }
  } else {
    if (AppConfig.wantsSupabase && !AppConfig.hasSupabaseCredentials) {
      debugPrint("[Lady's Spa] DATA_MODE=supabase sin SUPABASE_URL/SUPABASE_ANON_KEY → usando modo demo.");
    }
    backend = DemoBackend();
  }

  runApp(LadysSpaApp(backend: backend));
}
