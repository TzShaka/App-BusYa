// lib/usuario/native_passenger_location_service.dart

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NativePassengerLocationService {
  static const MethodChannel _channel = MethodChannel(
    'com.busya.app/passenger_location_service',
  );

  static const String _keyServiceRunning = 'passenger_service_running';

  /// Inicializar servicio
  static Future<void> inicializar() async {
    print('✅ Servicio de pasajero nativo listo para usar');
  }

  /// Iniciar el servicio de ubicación para pasajeros
  static Future<void> iniciar({String? usuarioId}) async {
    try {
      // Obtener ID de usuario si no se pasa
      final prefs = await SharedPreferences.getInstance();
      final id = usuarioId ?? prefs.getString('user_id');

      if (id == null) {
        print('❌ Falta ID del usuario');
        throw Exception('Falta ID del usuario');
      }

      print('🚀 Iniciando servicio de pasajero para: $id');

      final result = await _channel.invokeMethod(
        'startPassengerLocationService',
        {'usuarioId': id},
      );

      if (result == true) {
        await prefs.setBool(_keyServiceRunning, true);
        print('✅ Servicio de pasajero iniciado exitosamente');
      } else {
        print('⚠️ El servicio no confirmó el inicio');
      }
    } on PlatformException catch (e) {
      print('❌ Error al iniciar servicio de pasajero: ${e.message}');
      throw Exception('Error al iniciar servicio: ${e.message}');
    }
  }

  /// Detener el servicio de ubicación de pasajeros
  static Future<void> detener() async {
    try {
      print('🛑 Deteniendo servicio de pasajero...');

      final result = await _channel.invokeMethod(
        'stopPassengerLocationService',
      );

      if (result == true) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_keyServiceRunning, false);
        print('✅ Servicio de pasajero detenido exitosamente');
      }
    } on PlatformException catch (e) {
      print('❌ Error al detener servicio de pasajero: ${e.message}');
    }
  }

  /// Verificar si el servicio está corriendo
  static Future<bool> estaCorriendo() async {
    try {
      final result = await _channel.invokeMethod(
        'isPassengerLocationServiceRunning',
      );

      // Sincronizar con SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final isRunning = result == true;
      await prefs.setBool(_keyServiceRunning, isRunning);

      return isRunning;
    } on PlatformException catch (e) {
      print('❌ Error al verificar estado: ${e.message}');

      // Fallback a SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyServiceRunning) ?? false;
    }
  }
}
