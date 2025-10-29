import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class NotificacionesAcercamiento {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Singleton
  static final NotificacionesAcercamiento _instance =
      NotificacionesAcercamiento._internal();
  factory NotificacionesAcercamiento() => _instance;
  NotificacionesAcercamiento._internal();

  // Configuración OneSignal
  static const String _oneSignalAppId = '5b4c3eee-6156-4308-b0aa-1a413469e43f';
  static const String _oneSignalApiKey =
      'os_v2_app_lngd53tbkzbqrmfkdjati2peh5s4iplo4wsuz6myxuty4smxbb65oo7xoe6ny67cmnkitrgaookptidnkrzr7hssubgehuoazwwfvri';

  // Estado - Notificaciones de acercamiento
  bool _inicializado = false;
  bool _monitoreando = false;
  String? _playerId;
  String? _rutaIdMonitoreada;
  String? _lineaMonitoreada;
  LatLng? _ubicacionUsuario;

  // Streams
  StreamSubscription<QuerySnapshot>? _unidadesStream;
  StreamSubscription<Position>? _posicionStream;
  Timer? _checkTimer;

  // Control de notificaciones de acercamiento
  final Map<String, DateTime> _notificacionesEnviadas = {};

  // ✅ NUEVO: Notificaciones automáticas de horario nocturno
  Timer? _timerHorariosAutomaticos;
  final Set<String> _notificacionesHorarioEnviadas = {};

  // ✅ Horarios predefinidos para notificaciones automáticas (8PM-9PM)
  static const List<String> _horariosNocturnos = [
    '20:00', // 8:00 PM
    '20:30', // 8:30 PM
    '21:00', // 9:00 PM
  ];

  // Configuración de acercamiento
  static const double _velocidadPromedioKmh = 30.0;
  static const double _tiempoAvisoMinutos = 2.0;
  static const double _distanciaAvisoMetros =
      (_velocidadPromedioKmh * 1000 / 60) * _tiempoAvisoMinutos;
  static const Duration _cooldownNotificaciones = Duration(minutes: 5);
  static const int _tiempoValidezUbicacionMinutos = 10;

  bool get estaInicializado => _inicializado;
  bool get estaMonitoreando => _monitoreando;
  String? get playerId => _playerId;

  /// Inicializar OneSignal y obtener Player ID
  Future<void> inicializar() async {
    if (_inicializado) {
      debugPrint('⚠️ NotificacionesAcercamiento ya está inicializado');
      return;
    }

    try {
      debugPrint('🔔 Inicializando NotificacionesAcercamiento...');

      String? playerId;
      int intentos = 0;
      const maxIntentos = 15;

      while (playerId == null && intentos < maxIntentos) {
        await Future.delayed(const Duration(seconds: 1));
        playerId = OneSignal.User.pushSubscription.id;
        intentos++;

        if (playerId != null) {
          _playerId = playerId;
          debugPrint(
            '✅ Player ID obtenido en NotificacionesAcercamiento: $playerId',
          );
          break;
        } else {
          debugPrint(
            '⏳ Esperando Player ID... (intento $intentos/$maxIntentos)',
          );
        }
      }

      if (_playerId == null) {
        debugPrint(
          '❌ No se pudo obtener Player ID después de $maxIntentos intentos',
        );
        return;
      }

      _inicializado = true;

      // ✅ NUEVO: Iniciar monitoreo automático de horarios nocturnos
      _iniciarMonitoreoHorariosAutomaticos();

      debugPrint('✅ NotificacionesAcercamiento inicializado correctamente');
      debugPrint('🌙 Monitoreo de horarios nocturnos activado automáticamente');
    } catch (e) {
      debugPrint('❌ Error al inicializar NotificacionesAcercamiento: $e');
    }
  }

  /// ========== NOTIFICACIONES DE ACERCAMIENTO (ORIGINAL) ==========

  /// Iniciar monitoreo de buses cercanos
  Future<void> iniciarMonitoreo({
    required String rutaId,
    required String linea,
  }) async {
    if (!_inicializado) {
      debugPrint('⚠️ Intenta inicializar primero');
      await inicializar();
      if (!_inicializado) {
        debugPrint('❌ No se pudo inicializar. Abortando monitoreo');
        return;
      }
    }

    if (_monitoreando) {
      debugPrint('⚠️ Ya hay un monitoreo activo');
      detenerMonitoreo();
    }

    _rutaIdMonitoreada = rutaId;
    _lineaMonitoreada = linea;
    _monitoreando = true;
    _notificacionesEnviadas.clear();

    debugPrint('🚀 Iniciando monitoreo de línea: $linea');
    debugPrint('   Ruta ID: $rutaId');
    debugPrint(
      '   Distancia de aviso: ${_distanciaAvisoMetros.toStringAsFixed(0)} metros (~$_tiempoAvisoMinutos minutos)',
    );
    debugPrint('   Player ID: $_playerId');

    await _obtenerUbicacionInicial();
    await _enviarNotificacionPrueba();
    _iniciarSeguimientoUbicacion();
    _escucharUnidades();

    _checkTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _verificarBusesCercanos();
    });

    debugPrint('✅ Monitoreo iniciado correctamente');
  }

  Future<void> _obtenerUbicacionInicial() async {
    try {
      debugPrint('📍 Obteniendo ubicación inicial del usuario...');

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 5),
      );

      _ubicacionUsuario = LatLng(position.latitude, position.longitude);
      debugPrint(
        '✅ Ubicación inicial obtenida: ${position.latitude}, ${position.longitude}',
      );
    } catch (e) {
      debugPrint('⚠️ No se pudo obtener ubicación inicial: $e');
    }
  }

  Future<void> _enviarNotificacionPrueba() async {
    debugPrint('🧪 Enviando notificación de prueba...');

    final exito = await _enviarNotificacionOneSignal(
      titulo: '✅ Notificaciones de acercamiento activadas',
      mensaje:
          'Te avisaremos cuando un bus de línea $_lineaMonitoreada esté cerca (a 1000m o menos)',
      datos: {'tipo': 'prueba', 'linea': _lineaMonitoreada ?? ''},
    );

    if (exito) {
      debugPrint('✅ Notificación de prueba enviada correctamente');
    } else {
      debugPrint('❌ No se pudo enviar notificación de prueba');
    }
  }

  void _iniciarSeguimientoUbicacion() {
    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 50,
    );

    _posicionStream =
        Geolocator.getPositionStream(locationSettings: locationSettings).listen(
          (Position position) {
            final ubicacionAnterior = _ubicacionUsuario;
            _ubicacionUsuario = LatLng(position.latitude, position.longitude);

            if (ubicacionAnterior == null) {
              debugPrint(
                '📍 Primera ubicación usuario obtenida: ${position.latitude}, ${position.longitude}',
              );
              _verificarBusesCercanos();
            } else {
              debugPrint(
                '📍 Ubicación usuario actualizada: ${position.latitude}, ${position.longitude}',
              );
            }
          },
          onError: (error) {
            debugPrint('❌ Error en stream de ubicación usuario: $error');
          },
        );
  }

  void _escucharUnidades() {
    _unidadesStream = _firestore
        .collection('ubicaciones_trabajadores')
        .where('linea', isEqualTo: _lineaMonitoreada)
        .snapshots()
        .listen(
          (snapshot) {
            if (_ubicacionUsuario == null) {
              debugPrint(
                '⏳ Esperando ubicación del usuario... (${snapshot.docs.length} unidades detectadas)',
              );
              return;
            }

            debugPrint(
              '🚌 Recibida actualización de ${snapshot.docs.length} unidades de línea $_lineaMonitoreada',
            );

            for (var doc in snapshot.docs) {
              final data = doc.data();
              _procesarUnidad(doc.id, data);
            }
          },
          onError: (error) {
            debugPrint('❌ Error al escuchar unidades: $error');
          },
        );
  }

  void _procesarUnidad(String unidadId, Map<String, dynamic> data) {
    try {
      if (_ubicacionUsuario == null) {
        return;
      }

      if (data['lat'] == null || data['lng'] == null) {
        return;
      }

      final ultimaActualizacion = data['ultimaActualizacion'];
      if (ultimaActualizacion != null) {
        DateTime fechaActualizacion;
        if (ultimaActualizacion is Timestamp) {
          fechaActualizacion = ultimaActualizacion.toDate();
        } else if (ultimaActualizacion is String) {
          fechaActualizacion = DateTime.parse(ultimaActualizacion);
        } else {
          return;
        }

        final diferencia = DateTime.now().difference(fechaActualizacion);
        if (diferencia.inMinutes >= _tiempoValidezUbicacionMinutos) {
          debugPrint(
            '⏰ Unidad $unidadId: Ubicación antigua (${diferencia.inMinutes} min)',
          );
          return;
        }

        debugPrint(
          '⏱️ Unidad $unidadId: Ubicación de hace ${diferencia.inMinutes} min ${diferencia.inSeconds % 60} seg',
        );
      }

      final ubicacionBus = LatLng(data['lat'], data['lng']);
      const distance = Distance();
      final distanciaMetros = distance.as(
        LengthUnit.Meter,
        _ubicacionUsuario!,
        ubicacionBus,
      );

      debugPrint(
        '🚌 Unidad $unidadId: ${distanciaMetros.toStringAsFixed(0)}m de distancia',
      );

      if (distanciaMetros <= _distanciaAvisoMetros) {
        debugPrint(
          '⚠️ ¡Bus CERCA! ($unidadId a ${distanciaMetros.toStringAsFixed(0)}m)',
        );
        _enviarNotificacionSiCorresponde(unidadId, data, distanciaMetros);
      }
    } catch (e) {
      debugPrint('❌ Error al procesar unidad $unidadId: $e');
    }
  }

  Future<void> _enviarNotificacionSiCorresponde(
    String unidadId,
    Map<String, dynamic> data,
    double distanciaMetros,
  ) async {
    if (_notificacionesEnviadas.containsKey(unidadId)) {
      final ultimaNotif = _notificacionesEnviadas[unidadId]!;
      final tiempoTranscurrido = DateTime.now().difference(ultimaNotif);

      if (tiempoTranscurrido < _cooldownNotificaciones) {
        debugPrint(
          '⏳ Cooldown activo para unidad $unidadId (${tiempoTranscurrido.inMinutes} min)',
        );
        return;
      }
    }

    final tiempoEstimadoMinutos =
        (distanciaMetros / 1000) / _velocidadPromedioKmh * 60;

    debugPrint('🔔 Enviando notificación para unidad $unidadId');
    debugPrint('   Distancia: ${distanciaMetros.toStringAsFixed(0)}m');
    debugPrint(
      '   Tiempo estimado: ${tiempoEstimadoMinutos.toStringAsFixed(1)} minutos',
    );

    final exito = await _enviarNotificacionOneSignal(
      titulo: '🚌 Bus de línea $_lineaMonitoreada cerca',
      mensaje:
          'Un bus está a ${distanciaMetros.toStringAsFixed(0)}m de ti (aprox. ${tiempoEstimadoMinutos.toStringAsFixed(0)} minutos)',
      datos: {
        'tipo': 'bus_cercano',
        'linea': _lineaMonitoreada ?? '',
        'distancia': distanciaMetros.toString(),
        'tiempoEstimado': tiempoEstimadoMinutos.toString(),
        'unidadId': unidadId,
      },
    );

    if (exito) {
      _notificacionesEnviadas[unidadId] = DateTime.now();
      debugPrint('✅ Notificación registrada para $unidadId');
    }
  }

  Future<void> _verificarBusesCercanos() async {
    if (!_monitoreando ||
        _ubicacionUsuario == null ||
        _lineaMonitoreada == null) {
      if (_monitoreando && _ubicacionUsuario == null) {
        debugPrint(
          '⏳ Verificación periódica: Esperando ubicación del usuario...',
        );
      }
      return;
    }

    try {
      debugPrint('🔍 Verificación periódica de buses cercanos...');

      final snapshot = await _firestore
          .collection('ubicaciones_trabajadores')
          .where('linea', isEqualTo: _lineaMonitoreada)
          .get();

      debugPrint('   Encontradas ${snapshot.docs.length} unidades');

      for (var doc in snapshot.docs) {
        _procesarUnidad(doc.id, doc.data());
      }
    } catch (e) {
      debugPrint('❌ Error en verificación periódica: $e');
    }
  }

  void detenerMonitoreo() {
    if (!_monitoreando) {
      debugPrint('⚠️ No hay monitoreo activo');
      return;
    }

    debugPrint('🛑 Deteniendo monitoreo de línea $_lineaMonitoreada');

    _unidadesStream?.cancel();
    _unidadesStream = null;

    _posicionStream?.cancel();
    _posicionStream = null;

    _checkTimer?.cancel();
    _checkTimer = null;

    _monitoreando = false;
    _rutaIdMonitoreada = null;
    _lineaMonitoreada = null;
    _ubicacionUsuario = null;
    _notificacionesEnviadas.clear();

    debugPrint('✅ Monitoreo detenido');
  }

  /// ========== NOTIFICACIONES AUTOMÁTICAS DE HORARIO NOCTURNO ==========

  /// ✅ NUEVO: Iniciar monitoreo automático de horarios nocturnos
  void _iniciarMonitoreoHorariosAutomaticos() {
    // Limpiar notificaciones del día anterior a medianoche
    _programarLimpiezaDiaria();

    // Timer que verifica cada minuto si es momento de enviar notificación
    _timerHorariosAutomaticos = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _verificarHorarioNocturno(),
    );

    debugPrint('🌙 Monitoreo de horarios nocturnos iniciado');
    debugPrint('   Horarios automáticos: ${_horariosNocturnos.join(", ")}');
  }

  /// ✅ Programar limpieza de notificaciones enviadas a medianoche
  void _programarLimpiezaDiaria() {
    final ahora = DateTime.now();
    final proximaMedianoche = DateTime(ahora.year, ahora.month, ahora.day + 1);
    final duracionHastaMedianoche = proximaMedianoche.difference(ahora);

    Timer(duracionHastaMedianoche, () {
      _notificacionesHorarioEnviadas.clear();
      debugPrint('🔄 Limpieza diaria: Notificaciones de horario reseteadas');

      // Programar siguiente limpieza
      _programarLimpiezaDiaria();
    });

    debugPrint('⏰ Limpieza programada para: $proximaMedianoche');
  }

  /// ✅ NUEVO: Verificar si es momento de enviar notificación nocturna automática
  Future<void> _verificarHorarioNocturno() async {
    if (!_inicializado) return;

    final ahora = DateTime.now();
    final horaActual =
        '${ahora.hour.toString().padLeft(2, '0')}:${ahora.minute.toString().padLeft(2, '0')}';

    // Verificar si es uno de los horarios nocturnos
    if (_horariosNocturnos.contains(horaActual)) {
      final keyNotificacion =
          '${DateTime.now().toString().split(' ')[0]}_$horaActual';

      // Verificar si ya se envió notificación para este horario hoy
      if (_notificacionesHorarioEnviadas.contains(keyNotificacion)) {
        return;
      }

      debugPrint('🌙 ¡Hora de notificación nocturna! Horario: $horaActual');

      // Enviar notificación para TODAS las líneas activas
      await _enviarNotificacionesDisponibilidadTodasLineas();

      _notificacionesHorarioEnviadas.add(keyNotificacion);
    }
  }

  /// ✅ NUEVO: Enviar notificaciones de disponibilidad para todas las líneas
  Future<void> _enviarNotificacionesDisponibilidadTodasLineas() async {
    try {
      debugPrint('📊 Consultando disponibilidad de todas las líneas...');

      // Obtener todas las unidades activas
      final snapshot = await _firestore
          .collection('ubicaciones_trabajadores')
          .get();

      // Agrupar por línea y contar unidades activas
      final Map<String, int> unidadesPorLinea = {};

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final linea = data['linea'] as String?;

        if (linea == null) continue;

        // Verificar si la ubicación es reciente
        final ultimaActualizacion = data['ultimaActualizacion'];
        if (ultimaActualizacion != null) {
          DateTime fechaActualizacion;
          if (ultimaActualizacion is Timestamp) {
            fechaActualizacion = ultimaActualizacion.toDate();
          } else if (ultimaActualizacion is String) {
            fechaActualizacion = DateTime.parse(ultimaActualizacion);
          } else {
            continue;
          }

          final diferencia = DateTime.now().difference(fechaActualizacion);
          if (diferencia.inMinutes < _tiempoValidezUbicacionMinutos) {
            unidadesPorLinea[linea] = (unidadesPorLinea[linea] ?? 0) + 1;
          }
        }
      }

      debugPrint('📊 Unidades por línea: $unidadesPorLinea');

      // ✅ NUEVO: Verificar si hay líneas con SOLO 1 unidad (ALERTA CRÍTICA)
      final lineasConUnaUnidad = unidadesPorLinea.entries
          .where((e) => e.value == 1)
          .toList();

      final lineasConVariasUnidades = unidadesPorLinea.entries
          .where((e) => e.value > 1)
          .toList();

      // ✅ PRIORIDAD 1: Alertas críticas de última unidad
      if (lineasConUnaUnidad.isNotEmpty) {
        for (var linea in lineasConUnaUnidad) {
          await _enviarAlertaUltimaUnidad(linea.key);
          // Pequeña pausa entre notificaciones para no saturar
          await Future.delayed(const Duration(seconds: 2));
        }
      }

      // ✅ PRIORIDAD 2: Estado normal si hay múltiples unidades
      if (lineasConVariasUnidades.isNotEmpty || unidadesPorLinea.isEmpty) {
        await _enviarEstadoNormalNocturno(
          unidadesPorLinea,
          lineasConVariasUnidades,
        );
      }

      debugPrint('✅ Notificaciones nocturnas enviadas');
      if (lineasConUnaUnidad.isNotEmpty) {
        debugPrint(
          '   ⚠️ Alertas críticas: ${lineasConUnaUnidad.length} líneas con 1 unidad',
        );
      }
      if (lineasConVariasUnidades.isNotEmpty) {
        debugPrint(
          '   ✅ Estado normal: ${lineasConVariasUnidades.length} líneas con múltiples unidades',
        );
      }
    } catch (e) {
      debugPrint('❌ Error al enviar notificación nocturna: $e');
    }
  }

  /// ✅ NUEVO: Enviar alerta crítica de última unidad
  Future<void> _enviarAlertaUltimaUnidad(String linea) async {
    try {
      debugPrint('🚨 Enviando alerta de última unidad para línea $linea');

      // Obtener la ubicación de esa única unidad
      final unidadSnapshot = await _firestore
          .collection('ubicaciones_trabajadores')
          .where('linea', isEqualTo: linea)
          .get();

      String detalleUbicacion = '';

      if (unidadSnapshot.docs.isNotEmpty) {
        final data = unidadSnapshot.docs.first.data();

        // Verificar que sea reciente
        final ultimaActualizacion = data['ultimaActualizacion'];
        if (ultimaActualizacion != null) {
          DateTime fechaActualizacion;
          if (ultimaActualizacion is Timestamp) {
            fechaActualizacion = ultimaActualizacion.toDate();
          } else if (ultimaActualizacion is String) {
            fechaActualizacion = DateTime.parse(ultimaActualizacion);
          } else {
            return;
          }

          final diferencia = DateTime.now().difference(fechaActualizacion);
          if (diferencia.inMinutes < _tiempoValidezUbicacionMinutos) {
            // Calcular distancia si tenemos ubicación del usuario
            if (_ubicacionUsuario != null &&
                data['lat'] != null &&
                data['lng'] != null) {
              final ubicacionBus = LatLng(data['lat'], data['lng']);
              const distance = Distance();
              final distanciaKm = distance.as(
                LengthUnit.Kilometer,
                _ubicacionUsuario!,
                ubicacionBus,
              );

              detalleUbicacion =
                  '\nUbicación: a ${distanciaKm.toStringAsFixed(1)}km de ti';
            }

            // Información del tiempo desde última actualización
            if (diferencia.inMinutes < 2) {
              detalleUbicacion +=
                  '\nActualizado: hace ${diferencia.inMinutes} min';
            }
          }
        }
      }

      await _enviarNotificacionOneSignal(
        titulo: '⚠️ ¡ÚLTIMA UNIDAD! - Línea $linea',
        mensaje:
            'Solo queda 1 bus disponible de línea $linea en este momento$detalleUbicacion',
        datos: {
          'tipo': 'ultima_unidad_critica',
          'linea': linea,
          'unidades': '1',
          'prioridad': 'alta',
        },
      );

      debugPrint('✅ Alerta de última unidad enviada para línea $linea');
    } catch (e) {
      debugPrint('❌ Error al enviar alerta de última unidad: $e');
    }
  }

  /// ✅ NUEVO: Enviar estado normal nocturno (para líneas con 2+ unidades)
  Future<void> _enviarEstadoNormalNocturno(
    Map<String, int> todasLasLineas,
    List<MapEntry<String, int>> lineasConVariasUnidades,
  ) async {
    try {
      // Si no hay unidades en absoluto
      if (todasLasLineas.isEmpty) {
        await _enviarNotificacionOneSignal(
          titulo: '🌙 Estado de transporte nocturno',
          mensaje: 'No hay unidades disponibles en este momento',
          datos: {'tipo': 'disponibilidad_nocturna', 'total': '0'},
        );
        return;
      }

      // Si solo hay líneas con 1 unidad (ya se enviaron alertas críticas)
      if (lineasConVariasUnidades.isEmpty) {
        debugPrint(
          '📊 Solo hay líneas con 1 unidad. Alertas críticas ya enviadas.',
        );
        return;
      }

      // Estado normal para líneas con 2+ unidades
      final lineasTexto = lineasConVariasUnidades
          .map((e) => 'Línea ${e.key}: ${e.value} unidades')
          .join('\n');

      final totalUnidades = lineasConVariasUnidades
          .map((e) => e.value)
          .reduce((a, b) => a + b);

      await _enviarNotificacionOneSignal(
        titulo: '🌙 Estado de transporte nocturno',
        mensaje: '$totalUnidades unidades disponibles\n$lineasTexto',
        datos: {
          'tipo': 'disponibilidad_nocturna',
          'total': totalUnidades.toString(),
          'lineas': lineasConVariasUnidades.map((e) => e.key).join(','),
        },
      );

      debugPrint('✅ Estado normal enviado: $totalUnidades unidades');
    } catch (e) {
      debugPrint('❌ Error al enviar estado normal: $e');
    }
  }

  /// ========== MÉTODOS COMPARTIDOS ==========

  /// Enviar notificación push usando OneSignal REST API
  Future<bool> _enviarNotificacionOneSignal({
    required String titulo,
    required String mensaje,
    Map<String, String>? datos,
  }) async {
    if (_playerId == null) {
      debugPrint('❌ No hay Player ID disponible');
      return false;
    }

    try {
      final url = Uri.parse('https://onesignal.com/api/v1/notifications');

      final body = {
        'app_id': _oneSignalAppId,
        'include_player_ids': [_playerId],
        'headings': {'en': titulo},
        'contents': {'en': mensaje},
        'data': datos ?? {},
        'priority': 10,
        'ttl': 300,
        'android_sound': 'default',
        'android_visibility': 1,
      };

      debugPrint('📤 Enviando notificación a OneSignal...');
      debugPrint('   Player ID: $_playerId');
      debugPrint('   Título: $titulo');
      debugPrint('   Mensaje: $mensaje');

      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Basic $_oneSignalApiKey',
        },
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        debugPrint('✅ Notificación enviada correctamente');
        debugPrint('   ID: ${responseData['id']}');
        return true;
      } else {
        debugPrint('❌ Error al enviar notificación: ${response.statusCode}');
        debugPrint('   Response: ${response.body}');
        return false;
      }
    } catch (e) {
      debugPrint('❌ Error al enviar notificación: $e');
      return false;
    }
  }

  /// Limpiar recursos
  void dispose() {
    detenerMonitoreo();
    _timerHorariosAutomaticos?.cancel();
    _timerHorariosAutomaticos = null;
    _inicializado = false;
    _playerId = null;
  }
}
