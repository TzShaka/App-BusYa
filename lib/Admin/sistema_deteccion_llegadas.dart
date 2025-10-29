import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';
import 'dart:async';

/// Sistema para detectar automáticamente cuando una unidad llega
/// a los puntos de inicio y fin de una ruta
class SistemaDeteccionLlegadas {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final Distance _distance = const Distance();

  // Radio de detección en metros (ajusta según necesites)
  static const double RADIO_LLEGADA = 100.0; // 100 metros

  // Tiempo mínimo entre registros del mismo tipo (evitar duplicados)
  static const Duration TIEMPO_ENTRE_REGISTROS = Duration(minutes: 5);

  // Stream para escuchar cambios en ubicaciones de trabajadores
  StreamSubscription<QuerySnapshot>? _ubicacionesStream;

  // Cache de últimos registros para evitar duplicados
  final Map<String, Map<String, DateTime>> _ultimosRegistros = {};
  // Estructura: {trabajadorId: {'inicio': DateTime, 'fin': DateTime}}

  bool _estaActivo = false;

  /// Iniciar el monitoreo de llegadas
  Future<void> iniciar() async {
    if (_estaActivo) {
      print('⚠️ El sistema de detección ya está activo');
      return;
    }

    print('🚀 Iniciando sistema de detección de llegadas...');

    // Escuchar cambios en ubicaciones de trabajadores
    _ubicacionesStream = _firestore
        .collection('ubicaciones_trabajadores')
        .snapshots()
        .listen(_procesarUbicaciones);

    _estaActivo = true;
    print('✅ Sistema de detección activo');
  }

  /// Procesar las ubicaciones actualizadas
  Future<void> _procesarUbicaciones(QuerySnapshot snapshot) async {
    for (var doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final trabajadorId = doc.id;

      // Validar datos necesarios
      if (!_validarDatosUbicacion(data)) continue;

      final ubicacionTrabajador = LatLng(data['lat'], data['lng']);
      final linea = data['linea'] as String;

      // ✅ CORRECCIÓN: Buscar 'codigo' primero, luego 'codigoUnidad', y por último 'nombreCompleto'
      final codigoUnidad =
          (data['codigo'] ?? data['codigoUnidad'] ?? data['nombreCompleto'])
              as String?;

      // Si no hay código de unidad, saltar este registro
      if (codigoUnidad == null || codigoUnidad.isEmpty) {
        print('⚠️ Trabajador $trabajadorId sin código de unidad, omitiendo...');
        continue;
      }

      // Buscar rutas activas de esta línea
      await _verificarLlegadasEnRutas(
        trabajadorId: trabajadorId,
        ubicacion: ubicacionTrabajador,
        linea: linea,
        codigoUnidad: codigoUnidad,
      );
    }
  }

  /// Validar que los datos de ubicación sean correctos
  bool _validarDatosUbicacion(Map<String, dynamic> data) {
    // Validar coordenadas
    if (data['lat'] == null || data['lng'] == null) {
      print('⚠️ Ubicación sin coordenadas');
      return false;
    }

    // Validar línea
    if (data['linea'] == null) {
      print('⚠️ Ubicación sin línea asignada');
      return false;
    }

    // Verificar que la ubicación sea reciente (últimos 5 minutos)
    final ultimaActualizacion = data['ultimaActualizacion'];
    if (ultimaActualizacion != null) {
      DateTime fecha;
      try {
        if (ultimaActualizacion is Timestamp) {
          fecha = ultimaActualizacion.toDate();
        } else if (ultimaActualizacion is String) {
          fecha = DateTime.parse(ultimaActualizacion);
        } else {
          print('⚠️ Formato de fecha no reconocido');
          return false;
        }

        final diferencia = DateTime.now().difference(fecha);
        if (diferencia.inMinutes > 5) {
          print('⚠️ Ubicación muy antigua (${diferencia.inMinutes} minutos)');
          return false; // Ubicación muy antigua
        }
      } catch (e) {
        print('⚠️ Error al validar fecha: $e');
        return false;
      }
    }

    return true;
  }

  /// Verificar llegadas a puntos de inicio y fin en todas las rutas
  Future<void> _verificarLlegadasEnRutas({
    required String trabajadorId,
    required LatLng ubicacion,
    required String linea,
    required String codigoUnidad,
  }) async {
    try {
      // Obtener rutas activas de esta línea
      final rutasSnapshot = await _firestore
          .collection('rutas')
          .where('linea', isEqualTo: linea)
          .where('activa', isEqualTo: true)
          .get();

      if (rutasSnapshot.docs.isEmpty) {
        // No hay rutas activas, no hacer nada
        return;
      }

      for (var rutaDoc in rutasSnapshot.docs) {
        final rutaData = rutaDoc.data();
        final rutaId = rutaDoc.id;

        // Verificar ruta de IDA
        if (rutaData['ida'] != null) {
          await _verificarLlegada(
            trabajadorId: trabajadorId,
            ubicacion: ubicacion,
            rutaId: rutaId,
            rutaData: rutaData['ida'],
            tipoRuta: 'ida',
            linea: linea,
            codigoUnidad: codigoUnidad,
          );
        }

        // Verificar ruta de VUELTA
        if (rutaData['vuelta'] != null) {
          await _verificarLlegada(
            trabajadorId: trabajadorId,
            ubicacion: ubicacion,
            rutaId: rutaId,
            rutaData: rutaData['vuelta'],
            tipoRuta: 'vuelta',
            linea: linea,
            codigoUnidad: codigoUnidad,
          );
        }
      }
    } catch (e) {
      print('❌ Error al verificar llegadas: $e');
    }
  }

  /// Verificar llegada a puntos específicos de una ruta
  Future<void> _verificarLlegada({
    required String trabajadorId,
    required LatLng ubicacion,
    required String rutaId,
    required Map<String, dynamic> rutaData,
    required String tipoRuta,
    required String linea,
    required String codigoUnidad,
  }) async {
    // ✅ VALIDACIÓN: Verificar que existan puntos
    if (rutaData['puntos'] == null) {
      print('⚠️ Ruta sin puntos definidos');
      return;
    }

    final puntos = List<Map<String, dynamic>>.from(rutaData['puntos']);
    if (puntos.isEmpty) {
      print('⚠️ Ruta sin puntos');
      return;
    }

    // ✅ VALIDACIÓN: Verificar que los puntos tengan coordenadas
    if (puntos.first['lat'] == null || puntos.first['lng'] == null) {
      print('⚠️ Punto de inicio sin coordenadas');
      return;
    }

    if (puntos.last['lat'] == null || puntos.last['lng'] == null) {
      print('⚠️ Punto de fin sin coordenadas');
      return;
    }

    // Punto de INICIO (primer punto)
    final puntoInicio = LatLng(
      puntos.first['lat'] as double,
      puntos.first['lng'] as double,
    );
    final distanciaInicio = _distance.as(
      LengthUnit.Meter,
      ubicacion,
      puntoInicio,
    );

    if (distanciaInicio <= RADIO_LLEGADA) {
      await _registrarAsistencia(
        trabajadorId: trabajadorId,
        linea: linea,
        codigoUnidad: codigoUnidad,
        tipoPunto: 'inicio',
        tipoRuta: tipoRuta,
        rutaId: rutaId,
        distancia: distanciaInicio,
      );
    }

    // Punto de FIN (último punto)
    final puntoFin = LatLng(
      puntos.last['lat'] as double,
      puntos.last['lng'] as double,
    );
    final distanciaFin = _distance.as(LengthUnit.Meter, ubicacion, puntoFin);

    if (distanciaFin <= RADIO_LLEGADA) {
      await _registrarAsistencia(
        trabajadorId: trabajadorId,
        linea: linea,
        codigoUnidad: codigoUnidad,
        tipoPunto: 'fin',
        tipoRuta: tipoRuta,
        rutaId: rutaId,
        distancia: distanciaFin,
      );
    }
  }

  /// Registrar asistencia si no existe registro reciente
  Future<void> _registrarAsistencia({
    required String trabajadorId,
    required String linea,
    required String codigoUnidad,
    required String tipoPunto, // 'inicio' o 'fin'
    required String tipoRuta, // 'ida' o 'vuelta'
    required String rutaId,
    required double distancia,
  }) async {
    // Verificar si ya hay un registro reciente
    if (_yaRegistradoRecientemente(trabajadorId, tipoPunto, tipoRuta)) {
      print(
        '⏭️ Ya existe un registro reciente para $codigoUnidad ($tipoPunto - $tipoRuta)',
      );
      return;
    }

    try {
      // Registrar en Firestore
      await _firestore.collection('asistencias').add({
        'codigoUnidad': codigoUnidad,
        'linea': linea,
        'trabajadorId': trabajadorId,
        'tipoPunto': tipoPunto, // 'inicio' o 'fin'
        'tipoRuta': tipoRuta, // 'ida' o 'vuelta'
        'rutaId': rutaId,
        'distanciaDeteccion': distancia.round(),
        'fechaRegistro': FieldValue.serverTimestamp(),
        'registradoPor': 'sistema_automatico',
        'esAutomatico': true,
      });

      // Actualizar cache
      _actualizarCacheRegistro(trabajadorId, tipoPunto, tipoRuta);

      print('✅ Asistencia registrada: $codigoUnidad - $tipoPunto ($tipoRuta)');
      print('   📍 Distancia: ${distancia.toStringAsFixed(1)}m');
    } catch (e) {
      print('❌ Error al registrar asistencia: $e');
    }
  }

  /// Verificar si ya existe un registro reciente
  bool _yaRegistradoRecientemente(
    String trabajadorId,
    String tipoPunto,
    String tipoRuta,
  ) {
    final key = '${tipoPunto}_$tipoRuta';

    if (!_ultimosRegistros.containsKey(trabajadorId)) {
      return false;
    }

    final registros = _ultimosRegistros[trabajadorId]!;
    if (!registros.containsKey(key)) {
      return false;
    }

    final ultimoRegistro = registros[key]!;
    final diferencia = DateTime.now().difference(ultimoRegistro);

    return diferencia < TIEMPO_ENTRE_REGISTROS;
  }

  /// Actualizar cache de últimos registros
  void _actualizarCacheRegistro(
    String trabajadorId,
    String tipoPunto,
    String tipoRuta,
  ) {
    final key = '${tipoPunto}_$tipoRuta';

    if (!_ultimosRegistros.containsKey(trabajadorId)) {
      _ultimosRegistros[trabajadorId] = {};
    }

    _ultimosRegistros[trabajadorId]![key] = DateTime.now();
  }

  /// Detener el monitoreo
  void detener() {
    _ubicacionesStream?.cancel();
    _ubicacionesStream = null;
    _ultimosRegistros.clear();
    _estaActivo = false;
    print('🛑 Sistema de detección detenido');
  }

  /// Verificar si el sistema está activo
  bool get estaActivo => _estaActivo;

  /// Limpiar registros antiguos del cache (ejecutar periódicamente)
  void limpiarCacheAntiguo() {
    final ahora = DateTime.now();
    _ultimosRegistros.removeWhere((trabajadorId, registros) {
      registros.removeWhere((key, fecha) {
        return ahora.difference(fecha) > TIEMPO_ENTRE_REGISTROS;
      });
      return registros.isEmpty;
    });
    print(
      '🧹 Cache limpiado: ${_ultimosRegistros.length} trabajadores activos',
    );
  }
}
