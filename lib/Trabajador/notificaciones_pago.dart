import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';

// IMPORTANTE: Agregar esta dependencia en pubspec.yaml:
// dependencies:
//   http: ^1.1.0

class NotificacionesPago {
  static const String _oneSignalAppId = '5b4c3eee-6156-4308-b0aa-1a413469e43f';
  static const String _oneSignalApiKey =
      'os_v2_app_lngd53tbkzbqrmfkdjati2peh5s4iplo4wsuz6myxuty4smxbb65oo7xoe6ny67cmnkitrgaookptidnkrzr7hssubgehuoazwwfvri';
  static const String _oneSignalUrl = 'https://api.onesignal.com/notifications';

  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Envía notificación al trabajador cuando recibe un pago
  static Future<bool> enviarNotificacionPagoRecibido({
    required String trabajadorId,
    required double monto,
    required String nombrePagador,
  }) async {
    try {
      // 1. Obtener el Player ID del trabajador desde Firestore
      final trabajadorDoc = await _firestore
          .collection('usuarios')
          .doc(trabajadorId)
          .get();

      if (!trabajadorDoc.exists) {
        print('❌ Trabajador no encontrado en Firestore');
        return false;
      }

      final playerId = trabajadorDoc.data()?['playerId'] as String?;

      if (playerId == null || playerId.isEmpty) {
        print('❌ El trabajador no tiene Player ID registrado');
        return false;
      }

      // 2. Obtener fecha y hora actual en formato legible
      final ahora = DateTime.now();
      final fecha =
          '${ahora.day.toString().padLeft(2, '0')}/${ahora.month.toString().padLeft(2, '0')}/${ahora.year}';
      final hora =
          '${ahora.hour.toString().padLeft(2, '0')}:${ahora.minute.toString().padLeft(2, '0')}';

      // 3. Preparar el contenido de la notificación
      final titulo = '💰 ¡Pago Recibido!';
      final mensaje =
          'Has recibido S/ ${monto.toStringAsFixed(2)} de $nombrePagador\n📅 $fecha a las $hora';

      print('📤 Preparando notificación para trabajador:');
      print('   Título: $titulo');
      print('   Mensaje: $mensaje');
      print('   Player ID: $playerId');

      // 4. Enviar la notificación (SIN android_channel_id personalizado)
      final response = await http.post(
        Uri.parse(_oneSignalUrl),
        headers: {
          'Content-Type': 'application/json; charset=utf-8',
          'Authorization': 'Key $_oneSignalApiKey',
        },
        body: jsonEncode({
          'app_id': _oneSignalAppId,
          'include_player_ids': [playerId],
          'headings': {'en': titulo},
          'contents': {'en': mensaje},
          'data': {
            'tipo': 'pago_recibido',
            'monto': monto,
            'trabajadorId': trabajadorId,
            'nombrePagador': nombrePagador,
            'fecha': fecha,
            'hora': hora,
            'timestamp': ahora.toIso8601String(),
          },
          'priority': 10,
        }),
      );

      if (response.statusCode == 200) {
        print('✅ Notificación enviada correctamente al trabajador');
        print('📊 Respuesta: ${response.body}');
        return true;
      } else {
        print('❌ Error al enviar notificación: ${response.statusCode}');
        print('📊 Respuesta: ${response.body}');
        return false;
      }
    } catch (e) {
      print('❌ Error en enviarNotificacionPagoRecibido: $e');
      return false;
    }
  }

  /// Envía notificación de confirmación al usuario que realizó el pago
  static Future<bool> enviarNotificacionPagoConfirmado({
    required String usuarioId,
    required double monto,
    required String nombreTrabajador,
    required String metodoPago,
  }) async {
    try {
      final usuarioDoc = await _firestore
          .collection('usuarios')
          .doc(usuarioId)
          .get();

      if (!usuarioDoc.exists) {
        print('❌ Usuario no encontrado en Firestore');
        return false;
      }

      final playerId = usuarioDoc.data()?['playerId'] as String?;

      if (playerId == null || playerId.isEmpty) {
        print('❌ El usuario no tiene Player ID registrado');
        return false;
      }

      // Obtener fecha y hora actual
      final ahora = DateTime.now();
      final fecha =
          '${ahora.day.toString().padLeft(2, '0')}/${ahora.month.toString().padLeft(2, '0')}/${ahora.year}';
      final hora =
          '${ahora.hour.toString().padLeft(2, '0')}:${ahora.minute.toString().padLeft(2, '0')}';

      String emoji;
      switch (metodoPago.toLowerCase()) {
        case 'tarjeta':
          emoji = '💳';
          break;
        case 'agente':
          emoji = '🏦';
          break;
        case 'yape':
          emoji = '📱';
          break;
        case 'qr':
          emoji = '📲';
          break;
        default:
          emoji = '✅';
      }

      final titulo = '✅ Pago Exitoso';
      final mensaje =
          '$emoji Pagaste S/ ${monto.toStringAsFixed(2)} a $nombreTrabajador\n📅 $fecha a las $hora';

      print('📤 Preparando notificación para usuario:');
      print('   Título: $titulo');
      print('   Mensaje: $mensaje');
      print('   Player ID: $playerId');

      final response = await http.post(
        Uri.parse(_oneSignalUrl),
        headers: {
          'Content-Type': 'application/json; charset=utf-8',
          'Authorization': 'Key $_oneSignalApiKey',
        },
        body: jsonEncode({
          'app_id': _oneSignalAppId,
          'include_player_ids': [playerId],
          'headings': {'en': titulo},
          'contents': {'en': mensaje},
          'data': {
            'tipo': 'pago_confirmado',
            'monto': monto,
            'metodoPago': metodoPago,
            'nombreTrabajador': nombreTrabajador,
            'fecha': fecha,
            'hora': hora,
            'timestamp': ahora.toIso8601String(),
          },
          'priority': 8,
        }),
      );

      if (response.statusCode == 200) {
        print('✅ Notificación de confirmación enviada al usuario');
        print('📊 Respuesta: ${response.body}');
        return true;
      } else {
        print(
          '❌ Error al enviar notificación al usuario: ${response.statusCode}',
        );
        print('📊 Respuesta: ${response.body}');
        return false;
      }
    } catch (e) {
      print('❌ Error en enviarNotificacionPagoConfirmado: $e');
      return false;
    }
  }

  /// Envía notificación cuando se completa una recarga de saldo
  static Future<bool> enviarNotificacionRecargaCompletada({
    required String usuarioId,
    required double monto,
    required String metodoPago,
  }) async {
    try {
      final usuarioDoc = await _firestore
          .collection('usuarios')
          .doc(usuarioId)
          .get();

      if (!usuarioDoc.exists) return false;

      final playerId = usuarioDoc.data()?['playerId'] as String?;
      if (playerId == null || playerId.isEmpty) return false;

      String emoji;
      String metodoPagoTexto;

      switch (metodoPago.toLowerCase()) {
        case 'tarjeta':
          emoji = '💳';
          metodoPagoTexto = 'tarjeta';
          break;
        case 'agente':
          emoji = '🏦';
          metodoPagoTexto = 'agente autorizado';
          break;
        case 'yape':
          emoji = '📱';
          metodoPagoTexto = 'Yape';
          break;
        default:
          emoji = '💰';
          metodoPagoTexto = metodoPago;
      }

      final titulo = '✅ Recarga Exitosa';
      final mensaje =
          '$emoji Se agregaron S/ ${monto.toStringAsFixed(2)} a tu saldo vía $metodoPagoTexto';

      final response = await http.post(
        Uri.parse(_oneSignalUrl),
        headers: {
          'Content-Type': 'application/json; charset=utf-8',
          'Authorization': 'Key $_oneSignalApiKey',
        },
        body: jsonEncode({
          'app_id': _oneSignalAppId,
          'include_player_ids': [playerId],
          'headings': {'en': titulo},
          'contents': {'en': mensaje},
          'data': {
            'tipo': 'recarga_completada',
            'monto': monto,
            'metodoPago': metodoPago,
            'timestamp': DateTime.now().toIso8601String(),
          },
          'priority': 8,
        }),
      );

      if (response.statusCode == 200) {
        print('✅ Notificación de recarga enviada');
        return true;
      } else {
        print('❌ Error al enviar notificación: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      print('❌ Error en enviarNotificacionRecargaCompletada: $e');
      return false;
    }
  }

  /// Método auxiliar para verificar si un usuario tiene Player ID
  static Future<bool> tienePlayerIdRegistrado(String userId) async {
    try {
      final doc = await _firestore.collection('usuarios').doc(userId).get();
      if (!doc.exists) return false;

      final playerId = doc.data()?['playerId'] as String?;
      return playerId != null && playerId.isNotEmpty;
    } catch (e) {
      print('❌ Error verificando Player ID: $e');
      return false;
    }
  }

  /// Método de prueba para enviar notificación de testing
  static Future<bool> enviarNotificacionPrueba(String playerId) async {
    try {
      final response = await http.post(
        Uri.parse(_oneSignalUrl),
        headers: {
          'Content-Type': 'application/json; charset=utf-8',
          'Authorization': 'Key $_oneSignalApiKey',
        },
        body: jsonEncode({
          'app_id': _oneSignalAppId,
          'include_player_ids': [playerId],
          'headings': {'en': '🧪 Notificación de Prueba'},
          'contents': {
            'en': 'Si ves esto, las notificaciones funcionan correctamente ✅',
          },
          'data': {'tipo': 'prueba'},
        }),
      );

      return response.statusCode == 200;
    } catch (e) {
      print('❌ Error en notificación de prueba: $e');
      return false;
    }
  }
}
