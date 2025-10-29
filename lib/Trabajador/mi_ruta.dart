import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '/prefs_helper.dart';
import 'native_location_service.dart';

class MiRutaScreen extends StatefulWidget {
  const MiRutaScreen({super.key});

  @override
  State<MiRutaScreen> createState() => _MiRutaScreenState();
}

class _MiRutaScreenState extends State<MiRutaScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final MapController _mapController = MapController();
  StreamSubscription<QuerySnapshot>? _pasajerosListener;
  List<Map<String, dynamic>> _pasajeroCercanos = [];
  String? _lineaTrabajador;
  String? _trabajadorId;
  bool _isLoading = true;
  List<Map<String, dynamic>> _rutasActivas = [];
  Map<String, dynamic>? _rutaSeleccionada;
  String _tipoRutaSeleccionada = 'ida'; // 'ida' o 'vuelta'

  LatLng? _ubicacionTrabajador;
  bool _servicioActivo = false;

  // Listener para Firestore
  StreamSubscription<DocumentSnapshot>? _ubicacionListener;

  @override
  void initState() {
    super.initState();
    _inicializar();
    _escucharPasajeros();
  }

  Future<void> _inicializar() async {
    await _cargarDatos();
    await _verificarEstadoServicio();

    // Cargar ubicación desde Firestore si el servicio está activo
    if (_servicioActivo && _trabajadorId != null) {
      await _cargarUbicacionActual();
      _escucharCambiosUbicacion();
    }
  }

  void _escucharPasajeros() {
    _pasajerosListener?.cancel();

    _pasajerosListener = _firestore
        .collection('ubicaciones_pasajeros')
        .snapshots()
        .listen((snapshot) {
          if (mounted) {
            setState(() {
              _pasajeroCercanos = snapshot.docs.map((doc) {
                final data = doc.data();
                data['id'] = doc.id;
                return data;
              }).toList();
            });
            print('👥 Pasajeros detectados: ${_pasajeroCercanos.length}');
          }
        });
  }

  Future<void> _cargarDatos() async {
    setState(() => _isLoading = true);

    final userData = await PrefsHelper.getUserData();
    _lineaTrabajador = userData?['linea'];
    _trabajadorId = userData?['id'] ?? PrefsHelper.userId;

    if (_lineaTrabajador != null) {
      await _cargarRutasActivas();
    }

    setState(() => _isLoading = false);
  }

  Future<void> _verificarEstadoServicio() async {
    final isRunning = await NativeLocationService.estaCorriendo();
    setState(() {
      _servicioActivo = isRunning;
    });
  }

  Future<void> _cargarUbicacionActual() async {
    if (_trabajadorId == null) return;

    try {
      final doc = await _firestore
          .collection('ubicaciones_trabajadores')
          .doc(_trabajadorId)
          .get();

      if (doc.exists) {
        final data = doc.data();
        if (data != null && data['lat'] != null && data['lng'] != null) {
          setState(() {
            _ubicacionTrabajador = LatLng(data['lat'], data['lng']);
          });

          // Centrar mapa en la ubicación
          _mapController.move(_ubicacionTrabajador!, 16.0);

          print('✅ Ubicación cargada: ${_ubicacionTrabajador}');
        }
      } else {
        print('⚠️ No hay ubicación guardada aún');
      }
    } catch (e) {
      print('❌ Error al cargar ubicación: $e');
    }
  }

  void _escucharCambiosUbicacion() {
    if (_trabajadorId == null) return;

    _ubicacionListener?.cancel();

    _ubicacionListener = _firestore
        .collection('ubicaciones_trabajadores')
        .doc(_trabajadorId)
        .snapshots()
        .listen((snapshot) {
          if (snapshot.exists && mounted) {
            final data = snapshot.data();
            if (data != null && data['lat'] != null && data['lng'] != null) {
              setState(() {
                _ubicacionTrabajador = LatLng(data['lat'], data['lng']);
              });
              print('📍 Ubicación actualizada desde Firestore');
            }
          }
        });
  }

  Future<void> _toggleServicioUbicacion() async {
    if (_servicioActivo) {
      final confirmar = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Detener servicio'),
          content: const Text(
            '¿Estás seguro de que deseas detener el seguimiento de ubicación?\n\n'
            'Los usuarios ya no podrán ver tu ubicación en el mapa.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                foregroundColor: Colors.white,
              ),
              child: const Text('Detener'),
            ),
          ],
        ),
      );

      if (confirmar != true) return;

      _ubicacionListener?.cancel();

      try {
        await NativeLocationService.detener();
        await Future.delayed(const Duration(milliseconds: 500));
        final isRunning = await NativeLocationService.estaCorriendo();

        setState(() {
          _servicioActivo = isRunning;
          if (!isRunning) {
            _ubicacionTrabajador = null;
          }
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(
                    isRunning ? Icons.warning : Icons.check_circle,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isRunning
                          ? 'El servicio se está deteniendo...'
                          : 'Seguimiento detenido exitosamente',
                    ),
                  ),
                ],
              ),
              backgroundColor: isRunning
                  ? Colors.orange
                  : const Color(0xFF10B981),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al detener servicio: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } else {
      final permisoOK = await _verificarPermisos();
      if (!permisoOK) return;

      if (_trabajadorId == null || _lineaTrabajador == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Faltan datos del trabajador'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
      final userData = await PrefsHelper.getUserData();
      final codigo = userData?['codigo'];

      try {
        await NativeLocationService.iniciar(
          trabajadorId: _trabajadorId,
          linea: _lineaTrabajador,
        );

        await Future.delayed(const Duration(milliseconds: 1000));
        final isRunning = await NativeLocationService.estaCorriendo();

        setState(() {
          _servicioActivo = isRunning;
        });

        if (isRunning && _trabajadorId != null) {
          await _cargarUbicacionActual();
          _escucharCambiosUbicacion();
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(
                    isRunning ? Icons.check_circle : Icons.error,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isRunning
                          ? 'Servicio activado\n¡Funciona incluso si cierras la app!'
                          : 'Error al activar el servicio',
                    ),
                  ),
                ],
              ),
              backgroundColor: isRunning ? const Color(0xFF10B981) : Colors.red,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al iniciar servicio: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<bool> _verificarPermisos() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) _mostrarDialogoActivarUbicacion();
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

  Future<void> _cargarRutasActivas() async {
    try {
      final querySnapshot = await _firestore
          .collection('rutas')
          .where('linea', isEqualTo: _lineaTrabajador)
          .where('activa', isEqualTo: true)
          .orderBy('fechaCreacion', descending: true)
          .get();

      setState(() {
        _rutasActivas = querySnapshot.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return data;
        }).toList();

        if (_rutasActivas.isNotEmpty) {
          _rutaSeleccionada = _rutasActivas[0];
          // Determinar qué tipo de ruta mostrar por defecto
          if (_rutaSeleccionada!['ida'] != null) {
            _tipoRutaSeleccionada = 'ida';
          } else if (_rutaSeleccionada!['vuelta'] != null) {
            _tipoRutaSeleccionada = 'vuelta';
          }
          _centrarMapaEnRuta();
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error al cargar rutas: $e')));
      }
    }
  }

  // ✅ MÉTODO ACTUALIZADO: Obtener ruta actual según tipo seleccionado
  Map<String, dynamic>? _obtenerRutaActual() {
    if (_rutaSeleccionada == null) return null;
    return _rutaSeleccionada![_tipoRutaSeleccionada];
  }

  void _centrarMapaEnRuta() {
    final rutaActual = _obtenerRutaActual();
    if (rutaActual != null && rutaActual['puntos'] != null) {
      final puntos = List<Map<String, dynamic>>.from(rutaActual['puntos']);
      if (puntos.isNotEmpty) {
        final primerPunto = LatLng(puntos[0]['lat'], puntos[0]['lng']);
        Future.delayed(const Duration(milliseconds: 300), () {
          _mapController.move(primerPunto, 13.0);
        });
      }
    }
  }

  void _centrarEnMiUbicacion() {
    if (_ubicacionTrabajador != null) {
      _mapController.move(_ubicacionTrabajador!, 16.0);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ubicación no disponible'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _mostrarDialogoActivarUbicacion() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ubicación Desactivada'),
        content: const Text(
          'Para compartir tu ubicación, necesitas activar el servicio de ubicación en tu dispositivo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Geolocator.openLocationSettings();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E3A5F),
              foregroundColor: Colors.white,
            ),
            child: const Text('Abrir Configuración'),
          ),
        ],
      ),
    );
  }

  Color _getLineaColor() {
    if (_lineaTrabajador == null) return const Color(0xFF1E3A5F);
    switch (_lineaTrabajador!.toLowerCase()) {
      case '18':
        return const Color(0xFF1E3A5F);
      case '22':
        return const Color(0xFF2E7D32);
      case '55':
        return const Color(0xFFD32F2F);
      case 'naranja':
        return const Color(0xFFF57C00);
      default:
        return const Color(0xFF1E3A5F);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lineaColor = _getLineaColor();

    return Scaffold(
      backgroundColor: lineaColor,
      appBar: AppBar(
        backgroundColor: lineaColor,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Mi Ruta', style: TextStyle(fontSize: 20)),
            if (_lineaTrabajador != null)
              Text(
                'Línea $_lineaTrabajador',
                style: const TextStyle(fontSize: 14, color: Colors.white70),
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () async {
              await _cargarDatos();
              if (_servicioActivo && _trabajadorId != null) {
                await _cargarUbicacionActual();
              }
            },
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : _rutasActivas.isEmpty
          ? _buildEmptyState()
          : _buildContenido(lineaColor),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.extended(
            onPressed: _toggleServicioUbicacion,
            backgroundColor: _servicioActivo
                ? const Color(0xFF10B981)
                : const Color(0xFFEF4444),
            icon: Icon(
              _servicioActivo ? Icons.gps_fixed : Icons.gps_off,
              color: Colors.white,
            ),
            label: Text(
              _servicioActivo ? 'Activo' : 'Inactivo',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            heroTag: 'servicio',
          ),
          const SizedBox(height: 8),
          if (_ubicacionTrabajador != null)
            FloatingActionButton(
              onPressed: _centrarEnMiUbicacion,
              backgroundColor: lineaColor,
              heroTag: 'ubicacion',
              child: const Icon(Icons.my_location, color: Colors.white),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFE8EDF2),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(30),
          topRight: Radius.circular(30),
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.route_outlined, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'No hay rutas activas',
              style: TextStyle(fontSize: 18, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContenido(Color lineaColor) {
    final rutaActual = _obtenerRutaActual();
    final puntos = rutaActual != null
        ? List<Map<String, dynamic>>.from(rutaActual['puntos'] ?? [])
        : [];
    final puntosLatLng = puntos.map((p) => LatLng(p['lat'], p['lng'])).toList();

    // Verificar qué direcciones tiene la ruta seleccionada
    final tieneIda = _rutaSeleccionada?['ida'] != null;
    final tieneVuelta = _rutaSeleccionada?['vuelta'] != null;

    return Column(
      children: [
        // Indicador de estado del servicio
        Container(
          color: lineaColor,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _servicioActivo
                  ? const Color(0xFF10B981).withOpacity(0.2)
                  : Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _servicioActivo
                    ? const Color(0xFF10B981)
                    : Colors.white.withOpacity(0.3),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _servicioActivo
                        ? const Color(0xFF10B981)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _servicioActivo ? Icons.gps_fixed : Icons.gps_off,
                    color: _servicioActivo ? Colors.white : lineaColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _servicioActivo
                            ? 'Servicio Activo'
                            : 'Servicio Detenido',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        _servicioActivo
                            ? 'Tu ubicación se comparte automáticamente'
                            : 'Activa el servicio para compartir tu ubicación',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // ✅ NUEVO: Selector de tipo de ruta (IDA/VUELTA) si tiene ambas
        if (tieneIda && tieneVuelta)
          Container(
            color: lineaColor,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      setState(() {
                        _tipoRutaSeleccionada = 'ida';
                        _centrarMapaEnRuta();
                      });
                    },
                    icon: const Icon(Icons.arrow_forward, size: 18),
                    label: const Text('IDA'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _tipoRutaSeleccionada == 'ida'
                          ? Colors.green
                          : Colors.white.withOpacity(0.3),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      setState(() {
                        _tipoRutaSeleccionada = 'vuelta';
                        _centrarMapaEnRuta();
                      });
                    },
                    icon: const Icon(Icons.arrow_back, size: 18),
                    label: const Text('VUELTA'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _tipoRutaSeleccionada == 'vuelta'
                          ? Colors.blue
                          : Colors.white.withOpacity(0.3),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),

        // 🗺️ Mapa
        Expanded(
          child: Container(
            decoration: const BoxDecoration(color: Color(0xFFE8EDF2)),
            child: puntosLatLng.isEmpty
                ? Center(
                    child: Text(
                      'Esta ruta no tiene puntos trazados',
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  )
                : FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: puntosLatLng.isNotEmpty
                          ? puntosLatLng.first
                          : const LatLng(-15.4897, -70.1339),
                      initialZoom: 13.0,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.busya.app',
                      ),
                      if (puntosLatLng.isNotEmpty)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: puntosLatLng,
                              strokeWidth: 5.0,
                              color: _tipoRutaSeleccionada == 'ida'
                                  ? Colors.green
                                  : Colors.blue,
                            ),
                          ],
                        ),
                      // 🧩 Todos los marcadores (bus, paraderos, pasajeros)
                      MarkerLayer(
                        markers: [
                          // 🚌 Marcador de ubicación del trabajador
                          if (_ubicacionTrabajador != null)
                            Marker(
                              point: _ubicacionTrabajador!,
                              width: 50,
                              height: 50,
                              alignment: Alignment.center,
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: lineaColor,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: lineaColor.withOpacity(0.5),
                                      blurRadius: 10,
                                      spreadRadius: 3,
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.directions_bus,
                                  color: Colors.white,
                                  size: 24,
                                ),
                              ),
                            ),

                          // 📍 Marcadores de paraderos
                          if (rutaActual != null &&
                              rutaActual['paraderos'] != null)
                            ...List<Map<String, dynamic>>.from(
                              rutaActual['paraderos'],
                            ).asMap().entries.map((entry) {
                              final index = entry.key;
                              final paradero = entry.value;
                              final color = _tipoRutaSeleccionada == 'ida'
                                  ? Colors.green
                                  : Colors.blue;
                              final prefijo = _tipoRutaSeleccionada == 'ida'
                                  ? 'I'
                                  : 'V';

                              return Marker(
                                point: LatLng(paradero['lat'], paradero['lng']),
                                width: 70,
                                height: 60,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(3),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(
                                              0.2,
                                            ),
                                            blurRadius: 3,
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '$prefijo${index + 1}',
                                            style: TextStyle(
                                              fontSize: 8,
                                              fontWeight: FontWeight.bold,
                                              color: color,
                                            ),
                                          ),
                                          const SizedBox(width: 2),
                                          Flexible(
                                            child: Text(
                                              paradero['nombre'],
                                              style: const TextStyle(
                                                fontSize: 7,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.black87,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.location_on,
                                      color: color,
                                      size: 28,
                                      shadows: [
                                        Shadow(
                                          color: Colors.black.withOpacity(0.4),
                                          blurRadius: 3,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            }),

                          // 🧍‍♂️ NUEVO: Marcadores de pasajeros cercanos
                          ..._pasajeroCercanos
                              .where((pasajero) {
                                if (_ubicacionTrabajador == null) return true;

                                final pasajeroPos = LatLng(
                                  pasajero['lat'],
                                  pasajero['lng'],
                                );
                                final distance = const Distance();
                                final distancia = distance.as(
                                  LengthUnit.Meter,
                                  _ubicacionTrabajador!,
                                  pasajeroPos,
                                );

                                // Mostrar solo pasajeros a menos de 5 km
                                return distancia < 5000;
                              })
                              .map((pasajero) {
                                final esReciente = _esPasajeroReciente(
                                  pasajero,
                                );

                                return Marker(
                                  point: LatLng(
                                    pasajero['lat'],
                                    pasajero['lng'],
                                  ),
                                  width: 60,
                                  height: 60,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withOpacity(
                                                0.2,
                                              ),
                                              blurRadius: 4,
                                            ),
                                          ],
                                        ),
                                        child: Text(
                                          'Pasajero',
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                            color: esReciente
                                                ? Colors.green
                                                : Colors.grey,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.person_pin_circle,
                                        color: esReciente
                                            ? Colors.green
                                            : Colors.grey,
                                        size: 36,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black.withOpacity(
                                              0.3,
                                            ),
                                            blurRadius: 4,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              }),
                        ],
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  bool _esPasajeroReciente(Map<String, dynamic> pasajero) {
    try {
      final ultimaActualizacion = pasajero['ultimaActualizacion'];
      if (ultimaActualizacion == null) return false;

      DateTime fecha;
      if (ultimaActualizacion is String) {
        fecha = DateTime.parse(ultimaActualizacion);
      } else {
        return false;
      }

      final diferencia = DateTime.now().difference(fecha);
      return diferencia.inMinutes < 3; // Mostrar solo últimos 3 min
    } catch (e) {
      return false;
    }
  }

  @override
  void dispose() {
    _ubicacionListener?.cancel();
    _pasajerosListener?.cancel();
    super.dispose();
  }
}
