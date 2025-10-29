import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '/prefs_helper.dart';

class ReporteAsistenciasScreen extends StatefulWidget {
  const ReporteAsistenciasScreen({super.key});

  @override
  State<ReporteAsistenciasScreen> createState() =>
      _ReporteAsistenciasScreenState();
}

class _ReporteAsistenciasScreenState extends State<ReporteAsistenciasScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  String? _lineaAdmin;
  bool _isLoading = true;
  List<Map<String, dynamic>> _asistencias = [];
  DateTime _fechaSeleccionada = DateTime.now();

  // ✅ NUEVO: Filtros adicionales
  String _filtroTipoPunto = 'todos'; // 'todos', 'inicio', 'fin'
  String _filtroTipoRuta = 'todos'; // 'todos', 'ida', 'vuelta'
  bool _soloAutomaticos = false;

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
      await _cargarAsistencias();
    }

    setState(() => _isLoading = false);
  }

  Future<void> _cargarAsistencias() async {
    try {
      final inicioDia = DateTime(
        _fechaSeleccionada.year,
        _fechaSeleccionada.month,
        _fechaSeleccionada.day,
        0,
        0,
        0,
      );
      final finDia = DateTime(
        _fechaSeleccionada.year,
        _fechaSeleccionada.month,
        _fechaSeleccionada.day,
        23,
        59,
        59,
      );

      final querySnapshot = await _firestore
          .collection('asistencias')
          .where('linea', isEqualTo: _lineaAdmin)
          .where('fechaRegistro', isGreaterThanOrEqualTo: inicioDia)
          .where('fechaRegistro', isLessThanOrEqualTo: finDia)
          .orderBy('fechaRegistro', descending: true)
          .get();

      var asistencias = querySnapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();

      // ✅ NUEVO: Aplicar filtros
      if (_filtroTipoPunto != 'todos') {
        asistencias = asistencias
            .where((a) => a['tipoPunto'] == _filtroTipoPunto)
            .toList();
      }

      if (_filtroTipoRuta != 'todos') {
        asistencias = asistencias
            .where((a) => a['tipoRuta'] == _filtroTipoRuta)
            .toList();
      }

      if (_soloAutomaticos) {
        asistencias = asistencias
            .where((a) => a['esAutomatico'] == true)
            .toList();
      }

      setState(() {
        _asistencias = asistencias;
      });

      print('✅ Asistencias cargadas: ${_asistencias.length}');
    } catch (e) {
      print('❌ Error al cargar asistencias: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al cargar asistencias: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _seleccionarFecha() async {
    final fechaSeleccionada = await showDatePicker(
      context: context,
      initialDate: _fechaSeleccionada,
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
      locale: const Locale('es', 'PE'),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF1E3A5F),
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (fechaSeleccionada != null) {
      setState(() {
        _fechaSeleccionada = fechaSeleccionada;
      });
      await _cargarAsistencias();
    }
  }

  // ✅ NUEVO: Mostrar panel de filtros
  void _mostrarFiltros() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Filtros',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  TextButton(
                    onPressed: () {
                      setModalState(() {
                        _filtroTipoPunto = 'todos';
                        _filtroTipoRuta = 'todos';
                        _soloAutomaticos = false;
                      });
                    },
                    child: const Text('Limpiar'),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Filtro: Tipo de Punto
              const Text(
                'Tipo de Punto',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  _buildChip('Todos', _filtroTipoPunto == 'todos', () {
                    setModalState(() => _filtroTipoPunto = 'todos');
                  }),
                  _buildChip('Inicio', _filtroTipoPunto == 'inicio', () {
                    setModalState(() => _filtroTipoPunto = 'inicio');
                  }),
                  _buildChip('Fin', _filtroTipoPunto == 'fin', () {
                    setModalState(() => _filtroTipoPunto = 'fin');
                  }),
                ],
              ),
              const SizedBox(height: 16),

              // Filtro: Tipo de Ruta
              const Text(
                'Tipo de Ruta',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  _buildChip('Todos', _filtroTipoRuta == 'todos', () {
                    setModalState(() => _filtroTipoRuta = 'todos');
                  }),
                  _buildChip('Ida', _filtroTipoRuta == 'ida', () {
                    setModalState(() => _filtroTipoRuta = 'ida');
                  }),
                  _buildChip('Vuelta', _filtroTipoRuta == 'vuelta', () {
                    setModalState(() => _filtroTipoRuta = 'vuelta');
                  }),
                ],
              ),
              const SizedBox(height: 16),

              // Filtro: Solo automáticos
              SwitchListTile(
                title: const Text('Solo registros automáticos'),
                subtitle: const Text('Detectados por el sistema GPS'),
                value: _soloAutomaticos,
                onChanged: (value) {
                  setModalState(() => _soloAutomaticos = value);
                },
              ),
              const SizedBox(height: 16),

              // Botón aplicar
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    setState(() {});
                    _cargarAsistencias();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _getLineaColor(),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text('Aplicar Filtros'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChip(String label, bool selected, VoidCallback onTap) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: _getLineaColor().withOpacity(0.3),
      checkmarkColor: _getLineaColor(),
    );
  }

  Future<void> _registrarAsistencia() async {
    final codigoController = TextEditingController();

    final resultado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Registrar Asistencia Manual'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: codigoController,
              decoration: const InputDecoration(
                labelText: 'Código de Unidad',
                hintText: 'Ej: U-001, U-022',
                prefixIcon: Icon(Icons.directions_bus),
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.characters,
              autofocus: true,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange[200]!),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.orange[700], size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Registro manual (no automático)',
                      style: TextStyle(fontSize: 12, color: Colors.orange[900]),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              final codigo = codigoController.text.trim().toUpperCase();
              if (codigo.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Por favor ingresa un código'),
                    backgroundColor: Colors.orange,
                  ),
                );
                return;
              }

              try {
                await _firestore.collection('asistencias').add({
                  'codigoUnidad': codigo,
                  'linea': _lineaAdmin,
                  'fechaRegistro': FieldValue.serverTimestamp(),
                  'registradoPor': PrefsHelper.userId,
                  'esAutomatico': false, // ✅ Marcar como manual
                });

                if (context.mounted) {
                  Navigator.pop(context, true);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Asistencia registrada exitosamente'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error al registrar: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            icon: const Icon(Icons.check),
            label: const Text('Registrar'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E3A5F),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );

    if (resultado == true) {
      await _cargarAsistencias();
    }
  }

  Future<void> _eliminarAsistencia(String id, String codigo) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar Asistencia'),
        content: Text(
          '¿Estás seguro de eliminar la asistencia de la unidad "$codigo"?',
        ),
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
        await _firestore.collection('asistencias').doc(id).delete();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Asistencia eliminada'),
              backgroundColor: Colors.green,
            ),
          );
        }
        await _cargarAsistencias();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al eliminar: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Color _getLineaColor() {
    if (_lineaAdmin == null) return const Color(0xFF1E3A5F);
    switch (_lineaAdmin!.toLowerCase()) {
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
            const Text('Registro de Unidades'),
            if (_lineaAdmin != null)
              Text(
                'Línea $_lineaAdmin',
                style: const TextStyle(fontSize: 14, color: Colors.white70),
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _mostrarFiltros,
            tooltip: 'Filtros',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _cargarAsistencias,
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : Column(
              children: [
                // Selector de fecha
                Container(
                  color: lineaColor,
                  padding: const EdgeInsets.all(16),
                  child: InkWell(
                    onTap: _seleccionarFecha,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.calendar_today,
                              color: lineaColor,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Fecha seleccionada',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  DateFormat(
                                    'EEEE, d MMMM yyyy',
                                    'es_PE',
                                  ).format(_fechaSeleccionada),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.edit_calendar, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
                ),

                // ✅ NUEVO: Chips de filtros activos
                if (_filtroTipoPunto != 'todos' ||
                    _filtroTipoRuta != 'todos' ||
                    _soloAutomaticos)
                  Container(
                    color: lineaColor,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        if (_filtroTipoPunto != 'todos')
                          Chip(
                            label: Text('Punto: $_filtroTipoPunto'),
                            backgroundColor: Colors.white.withOpacity(0.2),
                            labelStyle: const TextStyle(color: Colors.white),
                            deleteIconColor: Colors.white,
                            onDeleted: () {
                              setState(() => _filtroTipoPunto = 'todos');
                              _cargarAsistencias();
                            },
                          ),
                        if (_filtroTipoRuta != 'todos')
                          Chip(
                            label: Text('Ruta: $_filtroTipoRuta'),
                            backgroundColor: Colors.white.withOpacity(0.2),
                            labelStyle: const TextStyle(color: Colors.white),
                            deleteIconColor: Colors.white,
                            onDeleted: () {
                              setState(() => _filtroTipoRuta = 'todos');
                              _cargarAsistencias();
                            },
                          ),
                        if (_soloAutomaticos)
                          Chip(
                            label: const Text('Solo automáticos'),
                            backgroundColor: Colors.green.withOpacity(0.3),
                            labelStyle: const TextStyle(color: Colors.white),
                            deleteIconColor: Colors.white,
                            onDeleted: () {
                              setState(() => _soloAutomaticos = false);
                              _cargarAsistencias();
                            },
                          ),
                      ],
                    ),
                  ),

                // Estadísticas
                Container(
                  color: lineaColor,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildEstadistica(
                          'Total',
                          _asistencias.length.toString(),
                          Icons.directions_bus,
                          lineaColor,
                        ),
                        Container(
                          width: 1,
                          height: 40,
                          color: Colors.grey[300],
                        ),
                        _buildEstadistica(
                          'Automáticos',
                          _asistencias
                              .where((a) => a['esAutomatico'] == true)
                              .length
                              .toString(),
                          Icons.gps_fixed,
                          Colors.green,
                        ),
                        Container(
                          width: 1,
                          height: 40,
                          color: Colors.grey[300],
                        ),
                        _buildEstadistica(
                          'Manuales',
                          _asistencias
                              .where((a) => a['esAutomatico'] != true)
                              .length
                              .toString(),
                          Icons.edit,
                          Colors.orange,
                        ),
                      ],
                    ),
                  ),
                ),

                // Lista de asistencias
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Color(0xFFE8EDF2),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(30),
                        topRight: Radius.circular(30),
                      ),
                    ),
                    child: _asistencias.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.event_busy,
                                  size: 80,
                                  color: Colors.grey[400],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No hay asistencias registradas',
                                  style: TextStyle(
                                    fontSize: 18,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  DateFormat(
                                    'd MMMM yyyy',
                                    'es_PE',
                                  ).format(_fechaSeleccionada),
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey[500],
                                  ),
                                ),
                              ],
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _cargarAsistencias,
                            child: ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _asistencias.length,
                              itemBuilder: (context, index) {
                                final asistencia = _asistencias[index];
                                return _buildAsistenciaCard(
                                  asistencia,
                                  index,
                                  lineaColor,
                                );
                              },
                            ),
                          ),
                  ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _registrarAsistencia,
        backgroundColor: lineaColor,
        icon: const Icon(Icons.add),
        label: const Text('Registrar Manual'),
      ),
    );
  }

  Widget _buildEstadistica(
    String label,
    String valor,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 8),
        Text(
          valor,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey[600])),
      ],
    );
  }

  Widget _buildAsistenciaCard(
    Map<String, dynamic> asistencia,
    int index,
    Color lineaColor,
  ) {
    final fechaRegistro = asistencia['fechaRegistro'] as Timestamp?;
    final codigo = asistencia['codigoUnidad'] ?? 'SIN CÓDIGO';
    final esAutomatico = asistencia['esAutomatico'] == true;
    final tipoPunto = asistencia['tipoPunto'];
    final tipoRuta = asistencia['tipoRuta'];
    final distancia = asistencia['distanciaDeteccion'];

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: esAutomatico
                ? Colors.green.withOpacity(0.1)
                : lineaColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Icon(
              esAutomatico ? Icons.gps_fixed : Icons.edit,
              color: esAutomatico ? Colors.green : lineaColor,
              size: 24,
            ),
          ),
        ),
        title: Row(
          children: [
            Icon(Icons.directions_bus, size: 20, color: lineaColor),
            const SizedBox(width: 8),
            Text(
              codigo,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const Spacer(),
            // ✅ NUEVO: Badges de tipo de ruta y punto
            if (tipoRuta != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: tipoRuta == 'ida' ? Colors.green : Colors.blue,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  tipoRuta.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 10,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            // ✅ NUEVO: Mostrar tipo de punto
            if (tipoPunto != null)
              Row(
                children: [
                  Icon(
                    tipoPunto == 'inicio' ? Icons.start : Icons.flag,
                    size: 14,
                    color: Colors.grey[600],
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Llegada a ${tipoPunto == 'inicio' ? 'INICIO' : 'FIN'}',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[700],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.calendar_today, size: 14, color: Colors.grey[600]),
                const SizedBox(width: 6),
                Text(
                  _formatearFecha(fechaRegistro),
                  style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.access_time, size: 14, color: Colors.grey[600]),
                const SizedBox(width: 6),
                Text(
                  _formatearHora(fechaRegistro),
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey[700],
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            // ✅ NUEVO: Mostrar distancia si es automático
            if (esAutomatico && distancia != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.near_me, size: 14, color: Colors.green),
                  const SizedBox(width: 6),
                  Text(
                    'Detectado a ${distancia}m',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.green,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
            // ✅ NUEVO: Badge de registro manual
            if (!esAutomatico) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.edit, size: 14, color: Colors.orange),
                  const SizedBox(width: 6),
                  const Text(
                    'Registro manual',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.orange,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          color: Colors.red,
          onPressed: () => _eliminarAsistencia(asistencia['id'], codigo),
        ),
      ),
    );
  }

  String _formatearFecha(Timestamp? timestamp) {
    if (timestamp == null) return 'Fecha no disponible';
    try {
      final fecha = timestamp.toDate();
      return DateFormat('d MMMM yyyy', 'es_PE').format(fecha);
    } catch (e) {
      return 'Fecha no disponible';
    }
  }

  String _formatearHora(Timestamp? timestamp) {
    if (timestamp == null) return '--:--';
    try {
      final fecha = timestamp.toDate();
      return DateFormat('HH:mm').format(fecha);
    } catch (e) {
      return '--:--';
    }
  }
}
