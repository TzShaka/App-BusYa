// lib/trabajador/native_location_service.dart
// Este archivo REEMPLAZA a ubicacion_background_service.dart

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NativeLocationService {
  static const MethodChannel _channel = MethodChannel(
    'com.busya.app/location_service',
  );

  static const String _keyServiceRunning = 'native_service_running';

  /// Inicializar - Ya no hace nada, el servicio se configura en MainActivity.kt
  static Future<void> inicializar() async {
    // Ya no necesitamos inicializar nada aquí
    print('✅ Servicio nativo listo para usar');
  }

  /// Iniciar el servicio de ubicación nativo
  static Future<void> iniciar({
    String? trabajadorId,
    String? linea,
    String? codigo, // ✅ NUEVO: Parámetro para el código
  }) async {
    try {
      // Obtener datos de SharedPreferences si no se pasan
      final prefs = await SharedPreferences.getInstance();
      final id = trabajadorId ?? prefs.getString('user_id');
      final lineaTrabajador = linea ?? prefs.getString('linea');
      final codigoUnidad = codigo ?? prefs.getString('codigo'); // ✅ NUEVO

      if (id == null || lineaTrabajador == null) {
        print('❌ Faltan datos del trabajador');
        throw Exception('Faltan datos del trabajador');
      }

      print(
        '🚀 Iniciando servicio nativo para: $id, línea: $lineaTrabajador, código: $codigoUnidad',
      );

      // ✅ NUEVO: Incluir código en los parámetros
      final result = await _channel.invokeMethod('startLocationService', {
        'trabajadorId': id,
        'linea': lineaTrabajador,
        'codigo': codigoUnidad, // ✅ Pasar código al servicio nativo
      });

      if (result == true) {
        await prefs.setBool(_keyServiceRunning, true);
        print('✅ Servicio nativo iniciado exitosamente');
      } else {
        print('⚠️ El servicio no confirmó el inicio');
      }
    } on PlatformException catch (e) {
      print('❌ Error al iniciar servicio nativo: ${e.message}');
      throw Exception('Error al iniciar servicio: ${e.message}');
    }
  }

  /// Detener el servicio de ubicación nativo
  static Future<void> detener() async {
    try {
      print('🛑 Deteniendo servicio nativo...');

      final result = await _channel.invokeMethod('stopLocationService');

      if (result == true) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_keyServiceRunning, false);
        print('✅ Servicio nativo detenido exitosamente');
      }
    } on PlatformException catch (e) {
      print('❌ Error al detener servicio nativo: ${e.message}');
    }
  }

  /// Verificar si el servicio está corriendo
  static Future<bool> estaCorriendo() async {
    try {
      final result = await _channel.invokeMethod('isLocationServiceRunning');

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
