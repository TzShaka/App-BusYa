import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '/prefs_helper.dart';

class GestionarRutasScreen extends StatefulWidget {
  const GestionarRutasScreen({super.key});

  @override
  State<GestionarRutasScreen> createState() => _GestionarRutasScreenState();
}

class _GestionarRutasScreenState extends State<GestionarRutasScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  String? _lineaAdmin;
  bool _isLoading = true;
  List<Map<String, dynamic>> _rutas = [];

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    setState(() => _isLoading = true);

    final userData = await PrefsHelper.getUserData();
    _lineaAdmin = userData?['linea'];

    if (_lineaAdmin != null) {
      await _cargarRutas();
    }

    setState(() => _isLoading = false);
  }

  Future<void> _cargarRutas() async {
    try {
      final querySnapshot = await _firestore
          .collection('rutas')
          .where('linea', isEqualTo: _lineaAdmin)
          .orderBy('fechaCreacion', descending: true)
          .get();

      setState(() {
        _rutas = querySnapshot.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return data;
        }).toList();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error al cargar rutas: $e')));
      }
    }
  }

  Future<void> _crearNuevaRuta() async {
    final resultado = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CrearRutaMapaScreen(lineaAdmin: _lineaAdmin!),
      ),
    );

    if (resultado == true) {
      await _cargarRutas();
    }
  }

  Future<void> _editarRuta(Map<String, dynamic> ruta) async {
    final resultado = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            CrearRutaMapaScreen(lineaAdmin: _lineaAdmin!, rutaExistente: ruta),
      ),
    );

    if (resultado == true) {
      await _cargarRutas();
    }
  }

  Future<void> _eliminarRuta(String rutaId, String nombreRuta) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar Ruta'),
        content: Text('¿Estás seguro de eliminar la ruta "$nombreRuta"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      try {
        await _firestore.collection('rutas').doc(rutaId).delete();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Ruta eliminada exitosamente'),
              backgroundColor: Colors.green,
            ),
          );
        }
        await _cargarRutas();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al eliminar ruta: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _toggleEstadoRuta(String rutaId, bool estadoActual) async {
    try {
      await _firestore.collection('rutas').doc(rutaId).update({
        'activa': !estadoActual,
      });
      await _cargarRutas();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al cambiar estado: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E3A5F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A5F),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Gestionar Rutas'),
            if (_lineaAdmin != null)
              Text(
                'Línea $_lineaAdmin',
                style: const TextStyle(fontSize: 14, color: Colors.white70),
              ),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : Column(
              children: [
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Color(0xFFE8EDF2),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(30),
                        topRight: Radius.circular(30),
                      ),
                    ),
                    child: _rutas.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.route_outlined,
                                  size: 80,
                                  color: Colors.grey[400],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No hay rutas registradas',
                                  style: TextStyle(
                                    fontSize: 18,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Toca el botón + para crear una nueva ruta',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey[500],
                                  ),
                                ),
                              ],
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _cargarRutas,
                            child: ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _rutas.length,
                              itemBuilder: (context, index) {
                                final ruta = _rutas[index];
                                return _buildRutaCard(ruta);
                              },
                            ),
                          ),
                  ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _crearNuevaRuta,
        backgroundColor: const Color(0xFF1E3A5F),
        icon: const Icon(Icons.add_location_alt),
        label: const Text('Nueva Ruta'),
      ),
    );
  }

  Widget _buildRutaCard(Map<String, dynamic> ruta) {
    final activa = ruta['activa'] ?? true;
    final tieneIda = ruta['ida'] != null;
    final tieneVuelta = ruta['vuelta'] != null;

    // Contar puntos y paraderos totales
    int puntosIda = 0;
    int paraderosIda = 0;
    int puntosVuelta = 0;
    int paraderosVuelta = 0;

    if (tieneIda) {
      puntosIda = (ruta['ida']['puntos'] as List?)?.length ?? 0;
      paraderosIda = (ruta['ida']['paraderos'] as List?)?.length ?? 0;
    }

    if (tieneVuelta) {
      puntosVuelta = (ruta['vuelta']['puntos'] as List?)?.length ?? 0;
      paraderosVuelta = (ruta['vuelta']['paraderos'] as List?)?.length ?? 0;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: activa
                    ? const Color(0xFF1E3A5F).withOpacity(0.1)
                    : Colors.grey[200],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.route,
                color: activa ? const Color(0xFF1E3A5F) : Colors.grey,
                size: 28,
              ),
            ),
            title: Text(
              ruta['nombre'] ?? 'Sin nombre',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: activa ? Colors.black87 : Colors.grey,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (ruta['descripcion'] != null &&
                    ruta['descripcion'].toString().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      ruta['descripcion'],
                      style: TextStyle(color: Colors.grey[600], fontSize: 13),
                    ),
                  ),
                const SizedBox(height: 8),
                // Indicador de rutas configuradas
                Row(
                  children: [
                    if (tieneIda) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green[50],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.green[300]!),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.arrow_forward,
                              size: 14,
                              color: Colors.green[700],
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'IDA',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.green[700],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (tieneVuelta) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue[50],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.blue[300]!),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.arrow_back,
                              size: 14,
                              color: Colors.blue[700],
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'VUELTA',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue[700],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                // Estadísticas
                if (tieneIda || tieneVuelta) ...[
                  Row(
                    children: [
                      Icon(Icons.timeline, size: 14, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        '${puntosIda + puntosVuelta} puntos',
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                      const SizedBox(width: 12),
                      Icon(Icons.place, size: 14, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        '${paraderosIda + paraderosVuelta} paraderos',
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                    ],
                  ),
                ],
                if (ruta['tarifa'] != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.attach_money,
                        size: 14,
                        color: Colors.grey[600],
                      ),
                      const SizedBox(width: 2),
                      Text(
                        'S/ ${ruta['tarifa'].toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green[700],
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
            trailing: Switch(
              value: activa,
              onChanged: (value) => _toggleEstadoRuta(ruta['id'], activa),
              activeColor: const Color(0xFF1E3A5F),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(16),
                bottomRight: Radius.circular(16),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () => _editarRuta(ruta),
                  icon: const Icon(Icons.edit_location, size: 18),
                  label: const Text('Editar'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF1E3A5F),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () => _eliminarRuta(ruta['id'], ruta['nombre']),
                  icon: const Icon(Icons.delete, size: 18),
                  label: const Text('Eliminar'),
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// PANTALLA PARA CREAR/EDITAR RUTA CON MAPA
// ============================================================================

class CrearRutaMapaScreen extends StatefulWidget {
  final String lineaAdmin;
  final Map<String, dynamic>? rutaExistente;

  const CrearRutaMapaScreen({
    super.key,
    required this.lineaAdmin,
    this.rutaExistente,
  });

  @override
  State<CrearRutaMapaScreen> createState() => _CrearRutaMapaScreenState();
}

class _CrearRutaMapaScreenState extends State<CrearRutaMapaScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final MapController _mapController = MapController();

  // Coordenadas de Juliaca, Perú
  static const LatLng _juliacaCenter = LatLng(-15.4897, -70.1339);

  final TextEditingController _nombreController = TextEditingController();
  final TextEditingController _descripcionController = TextEditingController();
  final TextEditingController _tarifaController = TextEditingController();

  // Tipo de ruta que se está editando actualmente
  String _tipoRutaActual = 'ida'; // 'ida' o 'vuelta'

  // Datos de la ruta de IDA
  List<LatLng> _puntosRutaIda = [];
  List<Map<String, dynamic>> _paraderosIda = [];

  // Datos de la ruta de VUELTA
  List<LatLng> _puntosRutaVuelta = [];
  List<Map<String, dynamic>> _paraderosVuelta = [];

  bool _modoAgregarParaderos = false;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    if (widget.rutaExistente != null) {
      _cargarRutaExistente();
    }
  }

  void _cargarRutaExistente() {
    final ruta = widget.rutaExistente!;
    _nombreController.text = ruta['nombre'] ?? '';
    _descripcionController.text = ruta['descripcion'] ?? '';
    _tarifaController.text = ruta['tarifa']?.toString() ?? '';

    // Cargar ruta de IDA
    if (ruta['ida'] != null) {
      final ida = ruta['ida'];
      if (ida['puntos'] != null) {
        _puntosRutaIda = List<Map<String, dynamic>>.from(
          ida['puntos'],
        ).map((p) => LatLng(p['lat'], p['lng'])).toList();
      }
      if (ida['paraderos'] != null) {
        _paraderosIda = List<Map<String, dynamic>>.from(ida['paraderos']);
      }
    }

    // Cargar ruta de VUELTA
    if (ruta['vuelta'] != null) {
      final vuelta = ruta['vuelta'];
      if (vuelta['puntos'] != null) {
        _puntosRutaVuelta = List<Map<String, dynamic>>.from(
          vuelta['puntos'],
        ).map((p) => LatLng(p['lat'], p['lng'])).toList();
      }
      if (vuelta['paraderos'] != null) {
        _paraderosVuelta = List<Map<String, dynamic>>.from(vuelta['paraderos']);
      }
    }
  }

  // Getters para obtener los datos de la ruta actual
  List<LatLng> get _puntosRutaActual =>
      _tipoRutaActual == 'ida' ? _puntosRutaIda : _puntosRutaVuelta;

  List<Map<String, dynamic>> get _paraderosActuales =>
      _tipoRutaActual == 'ida' ? _paraderosIda : _paraderosVuelta;

  void _onMapTap(TapPosition tapPosition, LatLng position) {
    setState(() {
      if (_modoAgregarParaderos) {
        _agregarParadero(position);
      } else {
        if (_tipoRutaActual == 'ida') {
          _puntosRutaIda.add(position);
        } else {
          _puntosRutaVuelta.add(position);
        }
      }
    });
  }

  void _agregarParadero(LatLng position) async {
    final nombreController = TextEditingController();
    final nombre = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Nombre del Paradero (${_tipoRutaActual.toUpperCase()})'),
        content: TextField(
          controller: nombreController,
          decoration: const InputDecoration(
            hintText: 'Ej: Plaza de Armas',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(context, nombreController.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E3A5F),
              foregroundColor: Colors.white,
            ),
            child: const Text('Agregar'),
          ),
        ],
      ),
    );

    if (nombre != null && nombre.isNotEmpty) {
      setState(() {
        final paradero = {
          'nombre': nombre,
          'lat': position.latitude,
          'lng': position.longitude,
        };

        if (_tipoRutaActual == 'ida') {
          _paraderosIda.add(paradero);
        } else {
          _paraderosVuelta.add(paradero);
        }
      });
    }
  }

  void _deshacerUltimoPunto() {
    setState(() {
      if (_tipoRutaActual == 'ida' && _puntosRutaIda.isNotEmpty) {
        _puntosRutaIda.removeLast();
      } else if (_tipoRutaActual == 'vuelta' && _puntosRutaVuelta.isNotEmpty) {
        _puntosRutaVuelta.removeLast();
      }
    });
  }

  void _limpiarRuta() {
    setState(() {
      if (_tipoRutaActual == 'ida') {
        _puntosRutaIda.clear();
      } else {
        _puntosRutaVuelta.clear();
      }
    });
  }

  void _eliminarParadero(int index) {
    setState(() {
      if (_tipoRutaActual == 'ida') {
        _paraderosIda.removeAt(index);
      } else {
        _paraderosVuelta.removeAt(index);
      }
    });
  }

  void _cambiarTipoRuta(String tipo) {
    setState(() {
      _tipoRutaActual = tipo;
      _modoAgregarParaderos = false; // Resetear modo al cambiar de ruta
    });
  }

  Future<void> _guardarRuta() async {
    if (_nombreController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor ingresa un nombre para la ruta'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_puntosRutaIda.isEmpty && _puntosRutaVuelta.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debes trazar al menos una ruta (IDA o VUELTA)'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _guardando = true);

    try {
      final data = {
        'nombre': _nombreController.text.trim(),
        'descripcion': _descripcionController.text.trim(),
        'tarifa': double.tryParse(_tarifaController.text.trim()),
        'linea': widget.lineaAdmin,
        'activa': true,
        'fechaActualizacion': FieldValue.serverTimestamp(),
      };

      // Agregar ruta de IDA si existe
      if (_puntosRutaIda.isNotEmpty) {
        data['ida'] = {
          'puntos': _puntosRutaIda
              .map((p) => {'lat': p.latitude, 'lng': p.longitude})
              .toList(),
          'paraderos': _paraderosIda,
        };
      }

      // Agregar ruta de VUELTA si existe
      if (_puntosRutaVuelta.isNotEmpty) {
        data['vuelta'] = {
          'puntos': _puntosRutaVuelta
              .map((p) => {'lat': p.latitude, 'lng': p.longitude})
              .toList(),
          'paraderos': _paraderosVuelta,
        };
      }

      if (widget.rutaExistente == null) {
        data['fechaCreacion'] = FieldValue.serverTimestamp();
        await _firestore.collection('rutas').add(data);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Ruta creada exitosamente'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        await _firestore
            .collection('rutas')
            .doc(widget.rutaExistente!['id'])
            .update(data);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Ruta actualizada exitosamente'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al guardar: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A5F),
        foregroundColor: Colors.white,
        title: Text(
          widget.rutaExistente == null ? 'Nueva Ruta' : 'Editar Ruta',
        ),
        actions: [
          if (_guardando)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.check),
              onPressed: _guardarRuta,
              tooltip: 'Guardar',
            ),
        ],
      ),
      body: Column(
        children: [
          // Formulario superior
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: _nombreController,
                  decoration: const InputDecoration(
                    labelText: 'Nombre de la Ruta',
                    hintText: 'Ej: Ruta Principal',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _descripcionController,
                        decoration: const InputDecoration(
                          labelText: 'Descripción',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 100,
                      child: TextField(
                        controller: _tarifaController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Tarifa S/',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Selector de tipo de ruta (IDA/VUELTA)
          Container(
            color: Colors.grey[100],
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _cambiarTipoRuta('ida'),
                    icon: const Icon(Icons.arrow_forward, size: 18),
                    label: Text(
                      'IDA (${_puntosRutaIda.length} pts, ${_paraderosIda.length} par)',
                      style: const TextStyle(fontSize: 12),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _tipoRutaActual == 'ida'
                          ? Colors.green
                          : Colors.grey[300],
                      foregroundColor: _tipoRutaActual == 'ida'
                          ? Colors.white
                          : Colors.black87,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _cambiarTipoRuta('vuelta'),
                    icon: const Icon(Icons.arrow_back, size: 18),
                    label: Text(
                      'VUELTA (${_puntosRutaVuelta.length} pts, ${_paraderosVuelta.length} par)',
                      style: const TextStyle(fontSize: 12),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _tipoRutaActual == 'vuelta'
                          ? Colors.blue
                          : Colors.grey[300],
                      foregroundColor: _tipoRutaActual == 'vuelta'
                          ? Colors.white
                          : Colors.black87,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Controles del mapa
          Container(
            color: Colors.grey[200],
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      setState(() {
                        _modoAgregarParaderos = !_modoAgregarParaderos;
                      });
                    },
                    icon: Icon(
                      _modoAgregarParaderos ? Icons.route : Icons.place,
                    ),
                    label: Text(
                      _modoAgregarParaderos
                          ? 'Trazar Ruta'
                          : 'Agregar Paraderos',
                      style: const TextStyle(fontSize: 12),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _modoAgregarParaderos
                          ? Colors.orange
                          : const Color(0xFF1E3A5F),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.undo),
                  onPressed: _puntosRutaActual.isEmpty
                      ? null
                      : _deshacerUltimoPunto,
                  tooltip: 'Deshacer',
                  color: const Color(0xFF1E3A5F),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_sweep),
                  onPressed: _puntosRutaActual.isEmpty ? null : _limpiarRuta,
                  tooltip: 'Limpiar ruta actual',
                  color: Colors.red,
                ),
              ],
            ),
          ),

          // Mapa
          Expanded(
            flex: 3,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _juliacaCenter,
                    initialZoom: 13.0,
                    onTap: _onMapTap,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all,
                    ),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.busya.app',
                    ),
                    // Polyline de IDA (verde)
                    if (_puntosRutaIda.isNotEmpty)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: _puntosRutaIda,
                            strokeWidth: _tipoRutaActual == 'ida' ? 5.0 : 3.0,
                            color: _tipoRutaActual == 'ida'
                                ? Colors.green
                                : Colors.green.withOpacity(0.4),
                          ),
                        ],
                      ),
                    // Polyline de VUELTA (azul)
                    if (_puntosRutaVuelta.isNotEmpty)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: _puntosRutaVuelta,
                            strokeWidth: _tipoRutaActual == 'vuelta'
                                ? 5.0
                                : 3.0,
                            color: _tipoRutaActual == 'vuelta'
                                ? Colors.blue
                                : Colors.blue.withOpacity(0.4),
                          ),
                        ],
                      ),
                    // Marcadores
                    MarkerLayer(
                      markers: [
                        // Marcadores de IDA
                        if (_puntosRutaIda.isNotEmpty) ...[
                          // Inicio de IDA
                          Marker(
                            point: _puntosRutaIda.first,
                            width: 40,
                            height: 40,
                            child: Icon(
                              Icons.location_on,
                              color: Colors.green[700],
                              size: 40,
                            ),
                          ),
                          // Fin de IDA
                          if (_puntosRutaIda.length > 1)
                            Marker(
                              point: _puntosRutaIda.last,
                              width: 40,
                              height: 40,
                              child: Icon(
                                Icons.flag,
                                color: Colors.green[700],
                                size: 35,
                              ),
                            ),
                        ],
                        // Marcadores de VUELTA
                        if (_puntosRutaVuelta.isNotEmpty) ...[
                          // Inicio de VUELTA
                          Marker(
                            point: _puntosRutaVuelta.first,
                            width: 40,
                            height: 40,
                            child: Icon(
                              Icons.location_on,
                              color: Colors.blue[700],
                              size: 40,
                            ),
                          ),
                          // Fin de VUELTA
                          if (_puntosRutaVuelta.length > 1)
                            Marker(
                              point: _puntosRutaVuelta.last,
                              width: 40,
                              height: 40,
                              child: Icon(
                                Icons.flag,
                                color: Colors.blue[700],
                                size: 35,
                              ),
                            ),
                        ],
                        // Paraderos de IDA
                        ..._paraderosIda.asMap().entries.map((entry) {
                          final index = entry.key;
                          final paradero = entry.value;
                          return Marker(
                            point: LatLng(paradero['lat'], paradero['lng']),
                            width: 80,
                            height: 80,
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(4),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.2),
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    'I${index + 1}',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.location_on,
                                  color: Colors.green[400],
                                  size: 32,
                                ),
                              ],
                            ),
                          );
                        }),
                        // Paraderos de VUELTA
                        ..._paraderosVuelta.asMap().entries.map((entry) {
                          final index = entry.key;
                          final paradero = entry.value;
                          return Marker(
                            point: LatLng(paradero['lat'], paradero['lng']),
                            width: 80,
                            height: 80,
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(4),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.2),
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    'V${index + 1}',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blue,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.location_on,
                                  color: Colors.blue[400],
                                  size: 32,
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  top: 16,
                  left: 16,
                  right: 16,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _tipoRutaActual == 'ida'
                                    ? Colors.green
                                    : Colors.blue,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                _tipoRutaActual == 'ida'
                                    ? 'EDITANDO IDA'
                                    : 'EDITANDO VUELTA',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _modoAgregarParaderos
                                    ? '📍 Toca para agregar paraderos'
                                    : '🗺️ Toca para trazar la ruta',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Puntos: ${_puntosRutaActual.length} | Paraderos: ${_paraderosActuales.length}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[700],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Lista de paraderos
          if (_paraderosActuales.isNotEmpty)
            Expanded(
              flex: 1,
              child: Container(
                color: Colors.white,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Text(
                            'Paraderos ${_tipoRutaActual.toUpperCase()}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _tipoRutaActual == 'ida'
                                  ? Colors.green[100]
                                  : Colors.blue[100],
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_paraderosActuales.length}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: _tipoRutaActual == 'ida'
                                    ? Colors.green[700]
                                    : Colors.blue[700],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: _paraderosActuales.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final paradero = _paraderosActuales[index];
                          return ListTile(
                            dense: true,
                            leading: CircleAvatar(
                              radius: 16,
                              backgroundColor: _tipoRutaActual == 'ida'
                                  ? Colors.green
                                  : Colors.blue,
                              child: Text(
                                '${index + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            title: Text(
                              paradero['nombre'],
                              style: const TextStyle(fontSize: 13),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete, size: 20),
                              onPressed: () => _eliminarParadero(index),
                              color: Colors.red,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _descripcionController.dispose();
    _tarifaController.dispose();
    super.dispose();
  }
}
