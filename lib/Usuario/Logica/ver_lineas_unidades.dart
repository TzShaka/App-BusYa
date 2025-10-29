import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';

class VerLineasUnidadesLogica {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final MapController mapController;
  final VoidCallback onStateChanged;

  // Cache optimizado
  final Map<String, String> lineasDisponibles = {};
  final Map<String, List<Map<String, dynamic>>> unidadesPorLinea = {};

  // ✅ ValueNotifier para forzar reconstrucción del modal
  final ValueNotifier<int> updateNotifier = ValueNotifier<int>(0);

  String? lineaSeleccionada;
  bool isLoading = false;
  bool cargandoUnidades = false;
  StreamSubscription<QuerySnapshot>? _lineaActualStream;

  VerLineasUnidadesLogica({
    required this.mapController,
    required this.onStateChanged,
  });

  Future<void> inicializar() async {
    cargarLineasRapido();
    _cargarLineasDesdeFirestore();
  }

  void cargarLineasRapido() {
    lineasDisponibles['18'] = '18';
    lineasDisponibles['22'] = '22';
    lineasDisponibles['55'] = '55';
    lineasDisponibles['Naranja'] = 'Naranja';

    print('✅ Líneas precargadas: ${lineasDisponibles.length}');
    _notificarCambio();
  }

  void _notificarCambio() {
    updateNotifier.value++;
    onStateChanged();
  }

  Future<void> _cargarLineasDesdeFirestore() async {
    try {
      final snapshot = await _firestore
          .collection('ubicaciones_trabajadores')
          .limit(100)
          .get();

      final Set<String> nuevasLineas = {};

      for (var doc in snapshot.docs) {
        try {
          final data = doc.data();
          final linea = data['linea'] as String?;
          if (linea != null && linea.isNotEmpty) {
            nuevasLineas.add(linea);
          }
        } catch (e) {
          continue;
        }
      }

      for (var linea in nuevasLineas) {
        if (!lineasDisponibles.containsKey(linea)) {
          lineasDisponibles[linea] = linea;
        }
      }

      print('📋 Líneas totales: ${lineasDisponibles.length}');
      _notificarCambio();
    } catch (e) {
      print('❌ Error cargando líneas: $e');
    }
  }

  void _escucharLineaSeleccionada() {
    _lineaActualStream?.cancel();

    if (lineaSeleccionada == null) {
      unidadesPorLinea.clear();
      cargandoUnidades = false;
      _notificarCambio();
      return;
    }

    print('👂 Escuchando línea: $lineaSeleccionada');
    cargandoUnidades = true;
    _notificarCambio();

    _lineaActualStream = _firestore
        .collection('ubicaciones_trabajadores')
        .where('linea', isEqualTo: lineaSeleccionada)
        .snapshots()
        .listen(
          (snapshot) {
            print(
              '📦 Recibidos ${snapshot.docs.length} docs para línea $lineaSeleccionada',
            );
            _procesarUnidadesLineaActual(snapshot.docs);
          },
          onError: (error) {
            print('❌ Error en stream: $error');
            cargandoUnidades = false;
            _notificarCambio();
          },
        );
  }

  void _procesarUnidadesLineaActual(List<QueryDocumentSnapshot> docs) {
    if (lineaSeleccionada == null) return;

    final List<Map<String, dynamic>> unidadesActualizadas = [];
    final ahora = DateTime.now();

    for (var doc in docs) {
      try {
        final data = Map<String, dynamic>.from(
          doc.data() as Map<String, dynamic>,
        );
        data['id'] = doc.id;

        if (!_esUbicacionReciente(data, ahora)) {
          print('⏰ Unidad ${doc.id} descartada (antigua)');
          continue;
        }

        unidadesActualizadas.add(data);
      } catch (e) {
        print('⚠️ Error procesando doc ${doc.id}: $e');
        continue;
      }
    }

    print(
      '✅ ${unidadesActualizadas.length} unidades válidas para línea $lineaSeleccionada',
    );

    unidadesPorLinea[lineaSeleccionada!] = unidadesActualizadas;
    cargandoUnidades = false;

    // Forzar reconstrucción inmediata
    _notificarCambio();
  }

  bool _esUbicacionReciente(Map<String, dynamic> unidad, DateTime ahora) {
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

      final diferencia = ahora.difference(fechaActualizacion);
      return diferencia.inMinutes < 10;
    } catch (e) {
      return false;
    }
  }

  void seleccionarLinea(String? lineaId) {
    print('📍 Seleccionando línea: $lineaId');

    if (lineaSeleccionada == lineaId) {
      lineaSeleccionada = null;
      _lineaActualStream?.cancel();
      unidadesPorLinea.clear();
      cargandoUnidades = false;
      _notificarCambio();
      return;
    }

    lineaSeleccionada = lineaId;
    unidadesPorLinea.clear();

    _escucharLineaSeleccionada();
  }

  void centrarEnUnidad(Map<String, dynamic> unidad) {
    try {
      final lat = unidad['lat'];
      final lng = unidad['lng'];
      if (lat != null && lng != null) {
        mapController.move(LatLng(lat, lng), 16.0);
        print('📍 Centrando en unidad: $lat, $lng');
      }
    } catch (e) {
      print('❌ Error al centrar: $e');
    }
  }

  List<Map<String, dynamic>> obtenerUnidadesLineaSeleccionada() {
    if (lineaSeleccionada == null) return [];
    return unidadesPorLinea[lineaSeleccionada] ?? [];
  }

  int getCantidadUnidades(String lineaId) {
    if (lineaId == lineaSeleccionada) {
      return unidadesPorLinea[lineaId]?.length ?? 0;
    }
    return 0;
  }

  Color getColorLinea(String? nombreLinea) {
    if (nombreLinea == null) return const Color(0xFF64748B);

    switch (nombreLinea.toLowerCase()) {
      case '18':
        return const Color(0xFF1E3A5F);
      case '22':
        return const Color(0xFF2E7D32);
      case '55':
        return const Color(0xFFD32F2F);
      case 'naranja':
        return const Color(0xFFF57C00);
      default:
        return const Color(0xFF64748B);
    }
  }

  String obtenerFechaActualizacion(Map<String, dynamic> unidad) {
    try {
      final ultimaActualizacion = unidad['ultimaActualizacion'];
      if (ultimaActualizacion == null) return 'Ahora';

      DateTime fecha;
      if (ultimaActualizacion is Timestamp) {
        fecha = ultimaActualizacion.toDate();
      } else if (ultimaActualizacion is String) {
        fecha = DateTime.parse(ultimaActualizacion);
      } else {
        return 'Ahora';
      }

      final diferencia = DateTime.now().difference(fecha);

      if (diferencia.inSeconds < 30) return 'Ahora';
      if (diferencia.inSeconds < 60) return '${diferencia.inSeconds}s';
      if (diferencia.inMinutes < 60) return '${diferencia.inMinutes}m';
      if (diferencia.inHours < 24) return '${diferencia.inHours}h';
      return '${diferencia.inDays}d';
    } catch (e) {
      return 'Ahora';
    }
  }

  void dispose() {
    _lineaActualStream?.cancel();
    updateNotifier.dispose();
    unidadesPorLinea.clear();
  }
}

class VerLineasUnidadesWidget extends StatefulWidget {
  final VerLineasUnidadesLogica logica;

  const VerLineasUnidadesWidget({super.key, required this.logica});

  @override
  State<VerLineasUnidadesWidget> createState() =>
      _VerLineasUnidadesWidgetState();
}

class _VerLineasUnidadesWidgetState extends State<VerLineasUnidadesWidget> {
  @override
  void initState() {
    super.initState();
    // NO necesitamos hacer nada aquí
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.35,
      minChildSize: 0.25,
      maxChildSize: 0.7,
      snap: true,
      snapSizes: const [0.35, 0.7],
      builder: (context, scrollController) {
        // ✅ USAR VALUELISTENABLEBUILDER PARA ESCUCHAR CAMBIOS
        return ValueListenableBuilder<int>(
          valueListenable: widget.logica.updateNotifier,
          builder: (context, value, child) {
            print('🔄 Modal reconstruido (value: $value)');

            return Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1E3A5F),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 15,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Handle
                  Container(
                    margin: const EdgeInsets.only(top: 8, bottom: 4),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),

                  // Header
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF4285F4),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.directions_bus,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            widget.logica.lineaSeleccionada != null
                                ? 'Línea ${widget.logica.lineaSeleccionada}'
                                : 'Líneas y Unidades',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (widget.logica.cargandoUnidades)
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Contenido
                  Expanded(child: _buildContent(scrollController)),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildContent(ScrollController scrollController) {
    final lineas = widget.logica.lineasDisponibles.entries.toList();

    if (lineas.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    return Column(
      children: [
        // Chips de líneas
        Container(
          height: 50,
          margin: const EdgeInsets.only(bottom: 12),
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: lineas.length,
            itemBuilder: (context, index) {
              final entry = lineas[index];
              final lineaId = entry.key;
              final lineaNombre = entry.value;
              final isSelected = widget.logica.lineaSeleccionada == lineaId;
              return _buildLineaChip(lineaId, lineaNombre, isSelected);
            },
          ),
        ),

        // Lista de unidades
        Expanded(child: _buildUnidadesContent(scrollController)),
      ],
    );
  }

  Widget _buildUnidadesContent(ScrollController scrollController) {
    if (widget.logica.lineaSeleccionada == null) {
      return _buildSeleccionarLineaHint();
    }

    if (widget.logica.cargandoUnidades) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: Colors.white),
            const SizedBox(height: 16),
            Text(
              'Cargando unidades de línea ${widget.logica.lineaSeleccionada}...',
              style: TextStyle(
                color: Colors.white.withOpacity(0.7),
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    return _buildUnidadesList(scrollController);
  }

  Widget _buildLineaChip(String lineaId, String lineaNombre, bool isSelected) {
    final color = widget.logica.getColorLinea(lineaNombre);
    final cantidadUnidades = widget.logica.getCantidadUnidades(lineaId);

    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            print('🖱️ Chip presionado: $lineaId');
            widget.logica.seleccionarLinea(isSelected ? null : lineaId);
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: isSelected ? color : const Color(0xFF2C3E50),
              borderRadius: BorderRadius.circular(12),
              border: isSelected
                  ? Border.all(color: Colors.white, width: 1.5)
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.directions_bus, color: Colors.white, size: 16),
                const SizedBox(width: 6),
                Text(
                  lineaNombre,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                if (isSelected && cantidadUnidades > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.25),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$cantidadUnidades',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSeleccionarLineaHint() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.touch_app, size: 48, color: Colors.white.withOpacity(0.3)),
          const SizedBox(height: 10),
          Text(
            'Selecciona una línea',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.white.withOpacity(0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnidadesList(ScrollController scrollController) {
    final unidades = widget.logica.obtenerUnidadesLineaSeleccionada();

    print('🎨 Renderizando lista con ${unidades.length} unidades');

    if (unidades.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.bus_alert,
              size: 48,
              color: Colors.white.withOpacity(0.3),
            ),
            const SizedBox(height: 10),
            Text(
              'No hay unidades activas\nen esta línea',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.white.withOpacity(0.7),
              ),
            ),
          ],
        ),
      );
    }

    final colorLinea = widget.logica.getColorLinea(
      widget.logica.lineaSeleccionada,
    );

    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: unidades.length,
      physics: const AlwaysScrollableScrollPhysics(),
      itemBuilder: (context, index) {
        return _buildUnidadCard(unidades[index], colorLinea);
      },
    );
  }

  Widget _buildUnidadCard(Map<String, dynamic> unidad, Color colorLinea) {
    final codigo = unidad['codigo'] ?? unidad['trabajadorId'] ?? '???';
    final fecha = widget.logica.obtenerFechaActualizacion(unidad);
    final velocidad = unidad['velocidad'];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            widget.logica.centrarEnUnidad(unidad);
            Navigator.pop(context);
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF2C3E50),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorLinea,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.directions_bus,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Unidad $codigo',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            Icons.access_time,
                            size: 12,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            fecha,
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 11,
                            ),
                          ),
                          if (velocidad != null) ...[
                            const SizedBox(width: 10),
                            Icon(
                              Icons.speed,
                              size: 12,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${(velocidad * 3.6).toStringAsFixed(0)} km/h',
                              style: TextStyle(
                                color: Colors.grey[400],
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(Icons.my_location, color: colorLinea, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
