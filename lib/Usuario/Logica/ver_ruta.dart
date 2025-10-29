import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:async';
import 'notificaciones_acercamiento.dart';
import 'native_passenger_location_service.dart';
import '/prefs_helper.dart';
import '/usuario/logica/ver_lineas_unidades.dart';

class VerRutaLogica {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final MapController mapController = MapController();
  final NotificacionesAcercamiento notificaciones =
      NotificacionesAcercamiento();
  late VerLineasUnidadesLogica _lineasLogica;
  static const LatLng juliacaCenter = LatLng(-15.4897, -70.1339);
  static const double precisionMaxima = 50.0;
  static const double velocidadMaxima = 150.0;
  static const double saltoMaximo = 200.0;
  static const double radioJuliaca = 30000.0;

  List<Map<String, dynamic>> rutasActivas = [];
  Map<String, dynamic>? rutaSeleccionada;

  // Variable para controlar tipo de ruta (ida/vuelta)
  String tipoRutaSeleccionada = 'ida';

  LatLng? ubicacionActual;
  LatLng? ultimaUbicacionValida;
  StreamSubscription<Position>? positionStream;
  StreamSubscription<QuerySnapshot>? unidadesStream;
  StreamSubscription<DocumentSnapshot>? ubicacionListener;

  bool isLoading = true;
  bool siguiendoUbicacion = false;
  double? distanciaARuta;
  bool mostrarUnidades = false;
  bool notificacionesActivas = false;
  bool compartirUbicacion = false;
  String? usuarioId;

  List<Map<String, dynamic>> unidadesActivas = [];

  Function()? onStateChanged;

  VerRutaLogica({this.onStateChanged});

  void _notifyStateChanged() {
    onStateChanged?.call();
  }

  Future<void> inicializar() async {
    usuarioId = PrefsHelper.userId;
    await cargarRutas();
    await obtenerUbicacion();
    iniciarSeguimiento();
    escucharUbicacionesUnidades();
    await verificarEstadoServicioCompartir();

    if (!notificaciones.estaInicializado) {
      await notificaciones.inicializar();
    }
  }

  Future<void> verificarEstadoServicioCompartir() async {
    final isRunning = await NativePassengerLocationService.estaCorriendo();
    compartirUbicacion = isRunning;
    _notifyStateChanged();

    if (isRunning && usuarioId != null) {
      escucharCambiosUbicacionPasajero();
    }
  }

  void escucharCambiosUbicacionPasajero() {
    if (usuarioId == null) return;

    ubicacionListener?.cancel();

    ubicacionListener = _firestore
        .collection('ubicaciones_pasajeros')
        .doc(usuarioId)
        .snapshots()
        .listen((snapshot) {
          if (snapshot.exists) {
            final data = snapshot.data();
            if (data != null && data['lat'] != null && data['lng'] != null) {
              ubicacionActual = LatLng(data['lat'], data['lng']);
              _notifyStateChanged();
              print('📍 Ubicación de pasajero actualizada desde Firestore');
            }
          }
        });
  }

  Future<Map<String, dynamic>> toggleCompartirUbicacion() async {
    if (compartirUbicacion) {
      try {
        ubicacionListener?.cancel();
        await NativePassengerLocationService.detener();
        await Future.delayed(const Duration(milliseconds: 500));

        final isRunning = await NativePassengerLocationService.estaCorriendo();
        compartirUbicacion = isRunning;
        _notifyStateChanged();

        return {
          'success': true,
          'isRunning': isRunning,
          'message': isRunning
              ? 'El servicio se está deteniendo...'
              : 'Dejaste de compartir tu ubicación',
        };
      } catch (e) {
        return {'success': false, 'error': e.toString()};
      }
    } else {
      if (usuarioId == null) {
        return {'success': false, 'error': 'No se pudo identificar tu usuario'};
      }

      try {
        await NativePassengerLocationService.iniciar(usuarioId: usuarioId!);
        await Future.delayed(const Duration(milliseconds: 1000));

        final isRunning = await NativePassengerLocationService.estaCorriendo();
        compartirUbicacion = isRunning;
        _notifyStateChanged();

        if (isRunning && usuarioId != null) {
          escucharCambiosUbicacionPasajero();
        }

        return {
          'success': true,
          'isRunning': isRunning,
          'message': isRunning
              ? '¡Compartiendo ubicación!\nLos buses pueden verte ahora'
              : 'Error al activar el servicio',
        };
      } catch (e) {
        return {'success': false, 'error': e.toString()};
      }
    }
  }

  Future<bool> verificarPermisos() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return false;
    }

    return true;
  }

  void escucharUbicacionesUnidades() {
    unidadesStream = _firestore
        .collection('ubicaciones_trabajadores')
        .snapshots()
        .listen((snapshot) {
          unidadesActivas = snapshot.docs.map((doc) {
            final data = doc.data();
            data['id'] = doc.id;
            return data;
          }).toList();
          _notifyStateChanged();
        });
  }

  Future<void> cargarRutas() async {
    try {
      final querySnapshot = await _firestore
          .collection('rutas')
          .where('activa', isEqualTo: true)
          .orderBy('fechaCreacion', descending: true)
          .get();

      print('📦 Documentos encontrados: ${querySnapshot.docs.length}');

      rutasActivas = querySnapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;

        print('📄 Procesando ruta: ${data['nombre'] ?? doc.id}');
        print('   - Tiene IDA: ${data['ida'] != null}');
        print('   - Tiene VUELTA: ${data['vuelta'] != null}');

        if (data['ida'] != null) {
          final puntosIda = (data['ida']['puntos'] as List?)?.length ?? 0;
          print('   - Puntos IDA: $puntosIda');
        }

        if (data['vuelta'] != null) {
          final puntosVuelta = (data['vuelta']['puntos'] as List?)?.length ?? 0;
          print('   - Puntos VUELTA: $puntosVuelta');
        }

        return data;
      }).toList();

      isLoading = false;
      _notifyStateChanged();

      print('✅ Total rutas cargadas: ${rutasActivas.length}');
    } catch (e) {
      print('❌ Error al cargar rutas: $e');
      isLoading = false;
      _notifyStateChanged();
      throw Exception('Error al cargar rutas: $e');
    }
  }

  Future<void> obtenerUbicacion() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    if (permission == LocationPermission.deniedForever) return;

    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );

      final nuevaUbicacion = LatLng(position.latitude, position.longitude);

      if (esUbicacionValida(position, nuevaUbicacion)) {
        ubicacionActual = nuevaUbicacion;
        ultimaUbicacionValida = nuevaUbicacion;
        _notifyStateChanged();
      }
    } catch (e) {
      print('Error al obtener ubicación: $e');
    }
  }

  bool esUbicacionValida(Position position, LatLng nuevaUbicacion) {
    if (position.accuracy > precisionMaxima) {
      print(
        '❌ Ubicación rechazada: Precisión baja (${position.accuracy.toStringAsFixed(1)}m)',
      );
      return false;
    }

    const distance = Distance();
    final distanciaAlCentro = distance.as(
      LengthUnit.Meter,
      juliacaCenter,
      nuevaUbicacion,
    );

    if (distanciaAlCentro > radioJuliaca) {
      print('❌ Ubicación rechazada: Fuera del área de Juliaca');
      return false;
    }

    if (ultimaUbicacionValida != null) {
      final distanciaSalto = distance.as(
        LengthUnit.Meter,
        ultimaUbicacionValida!,
        nuevaUbicacion,
      );

      if (distanciaSalto > saltoMaximo) {
        print('❌ Ubicación rechazada: Salto muy grande');
        return false;
      }

      if (position.speed > 0) {
        final velocidadKmh = position.speed * 3.6;
        if (velocidadKmh > velocidadMaxima) {
          print('❌ Ubicación rechazada: Velocidad muy alta');
          return false;
        }
      }
    }

    print(
      '✅ Ubicación válida: Precisión ${position.accuracy.toStringAsFixed(1)}m',
    );
    return true;
  }

  void iniciarSeguimiento() {
    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10,
    );

    positionStream =
        Geolocator.getPositionStream(locationSettings: locationSettings).listen(
          (Position position) {
            final nuevaUbicacion = LatLng(
              position.latitude,
              position.longitude,
            );

            if (!esUbicacionValida(position, nuevaUbicacion)) return;

            if (ubicacionActual != null) {
              const distance = Distance();
              final distanciaMovida = distance.as(
                LengthUnit.Meter,
                ubicacionActual!,
                nuevaUbicacion,
              );

              if (distanciaMovida < 5) return;
            }

            ubicacionActual = nuevaUbicacion;
            ultimaUbicacionValida = nuevaUbicacion;

            if (rutaSeleccionada != null) {
              calcularDistanciaARuta();
            }

            if (siguiendoUbicacion) {
              mapController.move(nuevaUbicacion, mapController.camera.zoom);
            }

            _notifyStateChanged();
          },
          onError: (error) {
            print('❌ Error en stream de ubicación: $error');
          },
        );
  }

  void calcularDistanciaARuta() {
    if (ubicacionActual == null || rutaSeleccionada == null) return;

    final rutaData = rutaSeleccionada![tipoRutaSeleccionada];
    if (rutaData == null) return;

    final puntos = List<Map<String, dynamic>>.from(rutaData['puntos'] ?? []);
    if (puntos.isEmpty) return;

    double distanciaMinima = double.infinity;
    const distance = Distance();

    for (var punto in puntos) {
      final puntoRuta = LatLng(punto['lat'], punto['lng']);
      final distancia = distance.as(
        LengthUnit.Meter,
        ubicacionActual!,
        puntoRuta,
      );

      if (distancia < distanciaMinima) {
        distanciaMinima = distancia;
      }
    }

    distanciaARuta = distanciaMinima;
    _notifyStateChanged();
  }

  Future<Map<String, dynamic>> toggleNotificaciones() async {
    if (rutaSeleccionada == null) {
      return {
        'success': false,
        'message': 'Selecciona una ruta primero',
        'type': 'warning',
      };
    }

    final linea = rutaSeleccionada!['linea'];
    if (linea == null) {
      return {
        'success': false,
        'message': 'La ruta no tiene línea asignada',
        'type': 'warning',
      };
    }

    if (!notificacionesActivas) {
      print('🔔 ANTES de iniciar monitoreo');
      print('🔔 OneSignal inicializado: ${notificaciones.estaInicializado}');
      print('🔔 Player ID actual: ${notificaciones.playerId}');
      await notificaciones.iniciarMonitoreo(
        rutaId: rutaSeleccionada!['id'],
        linea: linea,
      );

      notificacionesActivas = true;
      _notifyStateChanged();

      return {
        'success': true,
        'message': 'Notificaciones activadas para línea $linea',
        'active': true,
      };
    } else {
      notificaciones.detenerMonitoreo();
      notificacionesActivas = false;
      _notifyStateChanged();

      return {
        'success': true,
        'message': 'Notificaciones desactivadas',
        'active': false,
      };
    }
  }

  void seleccionarRuta(Map<String, dynamic> ruta, {String tipo = 'ida'}) {
    if (notificacionesActivas) {
      notificaciones.detenerMonitoreo();
      notificacionesActivas = false;
    }

    rutaSeleccionada = ruta;

    // Verificar que el tipo solicitado existe
    if (tipo == 'vuelta' && ruta['vuelta'] == null) {
      print('⚠️ No hay ruta de vuelta, cambiando a ida');
      tipo = 'ida';
    } else if (tipo == 'ida' && ruta['ida'] == null) {
      print('⚠️ No hay ruta de ida, cambiando a vuelta');
      tipo = 'vuelta';
    }

    tipoRutaSeleccionada = tipo;
    mostrarUnidades = true;

    print('✅ Ruta seleccionada: ${ruta['nombre']} - Tipo: $tipo');

    calcularDistanciaARuta();
    _notifyStateChanged();

    final rutaData = ruta[tipo];
    if (rutaData != null) {
      final puntos = List<Map<String, dynamic>>.from(rutaData['puntos'] ?? []);
      print('   - Puntos encontrados: ${puntos.length}');
      if (puntos.isNotEmpty) {
        final primerPunto = LatLng(puntos.first['lat'], puntos.first['lng']);
        mapController.move(primerPunto, 14.5);
      }
    } else {
      print('⚠️ No se encontraron datos para tipo: $tipo');
    }
  }

  void cambiarTipoRuta(String tipo) {
    if (rutaSeleccionada == null) {
      print('⚠️ No hay ruta seleccionada');
      return;
    }

    // Verificar que el tipo solicitado existe
    final rutaData = rutaSeleccionada![tipo];
    if (rutaData == null) {
      print('⚠️ No existe ruta de tipo: $tipo');
      return;
    }

    print('✅ Cambiando a ruta de $tipo');
    tipoRutaSeleccionada = tipo;
    calcularDistanciaARuta();
    _notifyStateChanged();

    final puntos = List<Map<String, dynamic>>.from(rutaData['puntos'] ?? []);
    print('   - Puntos: ${puntos.length}');
    if (puntos.isNotEmpty) {
      final primerPunto = LatLng(puntos.first['lat'], puntos.first['lng']);
      mapController.move(primerPunto, 14.5);
    }
  }

  void toggleSeguimiento() {
    siguiendoUbicacion = !siguiendoUbicacion;
    _notifyStateChanged();

    if (siguiendoUbicacion && ubicacionActual != null) {
      mapController.move(ubicacionActual!, 16.0);
    }
  }

  void toggleMostrarUnidades() {
    if (rutaSeleccionada == null) {
      print('⚠️ No se puede mostrar unidades sin ruta seleccionada');
      return;
    }

    mostrarUnidades = !mostrarUnidades;
    _notifyStateChanged();
  }

  bool esUbicacionReciente(Map<String, dynamic> unidad) {
    try {
      final ultimaActualizacion = unidad['ultimaActualizacion'];
      if (ultimaActualizacion == null) return false;

      DateTime fechaActualizacion;
      if (ultimaActualizacion is Timestamp) {
        fechaActualizacion = ultimaActualizacion.toDate();
      } else if (ultimaActualizacion is String) {
        fechaActualizacion = DateTime.parse(ultimaActualizacion);
      } else {
        return false;
      }

      final diferencia = DateTime.now().difference(fechaActualizacion);
      return diferencia.inMinutes < 2;
    } catch (e) {
      return false;
    }
  }

  List<Map<String, dynamic>> obtenerUnidadesFiltradas() {
    if (!mostrarUnidades || rutaSeleccionada == null) return [];

    final lineaRuta = rutaSeleccionada!['linea'];
    return unidadesActivas.where((unidad) {
      return unidad['linea'] == lineaRuta && esUbicacionReciente(unidad);
    }).toList();
  }

  String obtenerFechaActualizacionFormateada(Map<String, dynamic> unidad) {
    try {
      final ultimaActualizacion = unidad['ultimaActualizacion'];
      if (ultimaActualizacion == null) return 'Desconocida';

      DateTime fecha;
      if (ultimaActualizacion is Timestamp) {
        fecha = ultimaActualizacion.toDate();
      } else if (ultimaActualizacion is String) {
        fecha = DateTime.parse(ultimaActualizacion);
      } else {
        return 'Desconocida';
      }

      final diferencia = DateTime.now().difference(fecha);
      if (diferencia.inSeconds < 60) {
        return 'Hace ${diferencia.inSeconds} segundos';
      } else if (diferencia.inMinutes < 60) {
        return 'Hace ${diferencia.inMinutes} minuto${diferencia.inMinutes != 1 ? "s" : ""}';
      } else {
        return 'Hace ${diferencia.inHours} hora${diferencia.inHours != 1 ? "s" : ""}';
      }
    } catch (e) {
      return 'Desconocida';
    }
  }

  Map<String, dynamic>? obtenerRutaActual() {
    if (rutaSeleccionada == null) return null;
    return rutaSeleccionada![tipoRutaSeleccionada];
  }

  void dispose() {
    if (notificacionesActivas) {
      notificaciones.detenerMonitoreo();
    }
    ubicacionListener?.cancel();
    positionStream?.cancel();
    unidadesStream?.cancel();
  }
}
