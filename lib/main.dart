import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart'; // ✅ AGREGAR IMPORT
import 'prefs_helper.dart';
import 'login.dart';
import 'admin/admin.dart';
import 'trabajador/trabajador.dart';
import 'usuario/interfaz/ver_ruta_screen.dart';
import 'usuario/logica/notificaciones_acercamiento.dart';
import 'trabajador/native_location_service.dart';
import 'app_localizations.dart';
import 'language_provider.dart';
import 'fallback_localization_delegate.dart';
import '/ventana_principal.dart';
import 'admin/sistema_deteccion_llegadas.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializar Firebase
  await Firebase.initializeApp();

  // ✅ INICIALIZAR ONESIGNAL PRIMERO (con listeners)
  await _inicializarOneSignal();

  // Inicializar sesión guardada
  await PrefsHelper.initialize();

  // Inicializar servicio de ubicación
  await NativeLocationService.inicializar();

  // ❌ ELIMINAR ESTA LÍNEA (ya no es necesaria)
  // await NotificacionesAcercamiento().inicializar();
  final deteccion = SistemaDeteccionLlegadas();
  await deteccion.iniciar();

  runApp(
    ChangeNotifierProvider(
      create: (_) => LanguageProvider(),
      child: const MyApp(),
    ),
  );
}

// ✅ NUEVO: Configurar OneSignal con listeners ANTES de todo
Future<void> _inicializarOneSignal() async {
  try {
    debugPrint('🔔 Inicializando OneSignal en main.dart...');

    OneSignal.Debug.setLogLevel(OSLogLevel.verbose);
    OneSignal.initialize("5b4c3eee-6156-4308-b0aa-1a413469e43f");

    // ✅ CRÍTICO: Listener para notificaciones en PRIMER PLANO
    OneSignal.Notifications.addForegroundWillDisplayListener((event) {
      debugPrint('🔥 ¡NOTIFICACIÓN RECIBIDA EN PRIMER PLANO!');
      debugPrint('   📱 Título: ${event.notification.title}');
      debugPrint('   💬 Mensaje: ${event.notification.body}');

      // ✅ MOSTRAR la notificación
      event.notification.display();

      debugPrint('✅ Notificación MOSTRADA en pantalla');
    });

    // ✅ Listener para cuando el usuario hace click
    OneSignal.Notifications.addClickListener((event) {
      debugPrint('👆 Usuario clickeó la notificación');
      debugPrint('   Título: ${event.notification.title}');

      final data = event.notification.additionalData;
      if (data != null) {
        debugPrint('📦 Datos adicionales: $data');
        // TODO: Implementar navegación según los datos
      }
    });

    // ✅ Solicitar permisos
    final hasPermission = await OneSignal.Notifications.requestPermission(true);
    debugPrint('📱 Permiso de notificaciones: $hasPermission');

    if (!hasPermission) {
      debugPrint('❌ Usuario no otorgó permisos de notificación');
      return;
    }

    // ✅ Esperar a obtener Player ID
    String? playerId;
    int intentos = 0;
    const maxIntentos = 10;

    while (playerId == null && intentos < maxIntentos) {
      await Future.delayed(const Duration(seconds: 1));
      playerId = OneSignal.User.pushSubscription.id;
      intentos++;

      if (playerId != null) {
        debugPrint('📱 Player ID obtenido: $playerId');
        break;
      } else {
        debugPrint('⏳ Esperando Player ID... (intento $intentos/$maxIntentos)');
      }
    }

    if (playerId == null) {
      debugPrint('❌ No se pudo obtener Player ID');
      return;
    }

    debugPrint(
      '✅ OneSignal inicializado correctamente con Player ID: $playerId',
    );
  } catch (e) {
    debugPrint('❌ Error al inicializar OneSignal: $e');
  }
}

// ❌ ELIMINAR esta función (ya no es necesaria)
// Future<void> _configurarCanalNotificaciones() async { ... }

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);

    return MaterialApp(
      title: 'Busya',
      debugShowCheckedModeBanner: false,
      locale: languageProvider.locale,
      supportedLocales: const [
        Locale('es'), // Español
        Locale('qu'), // Quechua
        Locale('ay'), // Aimara
      ],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        FallbackMaterialLocalizationsDelegate(),
        FallbackCupertinoLocalizationsDelegate(),
        GlobalWidgetsLocalizations.delegate,
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    await Future.delayed(const Duration(milliseconds: 500));

    if (!mounted) return;

    if (PrefsHelper.isLoggedIn) {
      final userData = await PrefsHelper.getUserData();
      final rol = userData?['rol'] as String?;

      print('Sesión detectada - Rol: $rol');

      Widget destino;
      if (rol == 'admin') {
        print('Cargando AdminScreen');
        destino = const AdminScreen();
      } else if (rol == 'trabajador') {
        print('Cargando TrabajadorScreen');
        destino = const TrabajadorScreen();

        final servicioActivo = await NativeLocationService.estaCorriendo();
        print(
          'Estado del servicio de ubicación: ${servicioActivo ? "Activo" : "Inactivo"}',
        );
      } else {
        print('Cargando VentanaPrincipal');
        destino = const VentanaPrincipal();
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => destino),
      );
    } else {
      print('No hay sesión activa');
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.account_circle,
              size: 100,
              color: Theme.of(context).primaryColor,
            ),
            const SizedBox(height: 20),
            Text(
              'Busya',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).primaryColor,
              ),
            ),
            const SizedBox(height: 20),
            const CircularProgressIndicator(),
            const SizedBox(height: 20),
            Text(
              'Inicializando servicios...',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }
}
