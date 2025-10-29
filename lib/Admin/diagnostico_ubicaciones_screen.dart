import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class DiagnosticoUbicacionesScreen extends StatefulWidget {
  const DiagnosticoUbicacionesScreen({super.key});

  @override
  State<DiagnosticoUbicacionesScreen> createState() =>
      _DiagnosticoUbicacionesScreenState();
}

class _DiagnosticoUbicacionesScreenState
    extends State<DiagnosticoUbicacionesScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = true;
  List<Map<String, dynamic>> _ubicaciones = [];
  List<Map<String, dynamic>> _usuarios = [];

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    setState(() => _isLoading = true);

    try {
      // Cargar todas las ubicaciones
      final ubicacionesSnapshot = await _firestore
          .collection('ubicaciones_trabajadores')
          .get();

      _ubicaciones = ubicacionesSnapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();

      // Cargar todos los usuarios trabajadores
      final usuariosSnapshot = await _firestore
          .collection('usuarios')
          .where('rol', isEqualTo: 'trabajador')
          .get();

      _usuarios = usuariosSnapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();

      print('📊 Ubicaciones encontradas: ${_ubicaciones.length}');
      print('👥 Usuarios trabajadores: ${_usuarios.length}');
    } catch (e) {
      print('❌ Error al cargar datos: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }

    setState(() => _isLoading = false);
  }

  String _formatearFecha(dynamic timestamp) {
    if (timestamp == null) return 'Sin fecha';

    try {
      DateTime fecha;
      if (timestamp is Timestamp) {
        fecha = timestamp.toDate();
      } else if (timestamp is String) {
        fecha = DateTime.parse(timestamp);
      } else {
        return 'Formato inválido';
      }

      final diferencia = DateTime.now().difference(fecha);
      if (diferencia.inMinutes < 60) {
        return 'Hace ${diferencia.inMinutes} min';
      } else if (diferencia.inHours < 24) {
        return 'Hace ${diferencia.inHours}h';
      } else {
        return 'Hace ${diferencia.inDays}d';
      }
    } catch (e) {
      return 'Error en fecha';
    }
  }

  Color _getColorEstado(dynamic timestamp) {
    if (timestamp == null) return Colors.grey;

    try {
      DateTime fecha;
      if (timestamp is Timestamp) {
        fecha = timestamp.toDate();
      } else if (timestamp is String) {
        fecha = DateTime.parse(timestamp);
      } else {
        return Colors.grey;
      }

      final diferencia = DateTime.now().difference(fecha);
      if (diferencia.inMinutes <= 5) return Colors.green;
      if (diferencia.inMinutes <= 30) return Colors.orange;
      return Colors.red;
    } catch (e) {
      return Colors.grey;
    }
  }

  Map<String, dynamic>? _buscarUsuario(String trabajadorId) {
    try {
      return _usuarios.firstWhere((u) => u['id'] == trabajadorId);
    } catch (e) {
      return null;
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
        title: const Text('Diagnóstico de Ubicaciones'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _cargarDatos,
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : Column(
              children: [
                // Estadísticas generales
                Container(
                  color: const Color(0xFF1E3A5F),
                  padding: const EdgeInsets.all(16),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withOpacity(0.3)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildEstadistica(
                              'Ubicaciones',
                              _ubicaciones.length.toString(),
                              Icons.location_on,
                            ),
                            _buildEstadistica(
                              'Trabajadores',
                              _usuarios.length.toString(),
                              Icons.people,
                            ),
                            _buildEstadistica(
                              'Activos',
                              _ubicaciones
                                  .where((u) {
                                    final estado = _getColorEstado(
                                      u['ultimaActualizacion'],
                                    );
                                    return estado == Colors.green;
                                  })
                                  .length
                                  .toString(),
                              Icons.check_circle,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.orange.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.orange.withOpacity(0.5),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.info_outline,
                                color: Colors.white,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Activos: < 5min | Inactivos: > 5min',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.9),
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Lista de ubicaciones
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Color(0xFFE8EDF2),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(30),
                        topRight: Radius.circular(30),
                      ),
                    ),
                    child: _ubicaciones.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.location_off,
                                  size: 80,
                                  color: Colors.grey[400],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No hay ubicaciones registradas',
                                  style: TextStyle(
                                    fontSize: 18,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _ubicaciones.length,
                            itemBuilder: (context, index) {
                              final ubicacion = _ubicaciones[index];
                              final usuario = _buscarUsuario(ubicacion['id']);
                              return _buildUbicacionCard(ubicacion, usuario);
                            },
                          ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildEstadistica(String label, String valor, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 28),
        const SizedBox(height: 8),
        Text(
          valor,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.8)),
        ),
      ],
    );
  }

  Widget _buildUbicacionCard(
    Map<String, dynamic> ubicacion,
    Map<String, dynamic>? usuario,
  ) {
    final colorEstado = _getColorEstado(ubicacion['ultimaActualizacion']);
    final tieneCodigoEnUbicacion = ubicacion['codigo'] != null;
    final tieneCodigoEnUsuario = usuario?['codigo'] != null;
    final codigo =
        ubicacion['codigo'] ??
        usuario?['codigo'] ??
        ubicacion['codigoUnidad'] ??
        'SIN CÓDIGO';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ExpansionTile(
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: colorEstado.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colorEstado, width: 2),
          ),
          child: Icon(Icons.directions_bus, color: colorEstado, size: 28),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                codigo,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: colorEstado,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _formatearFecha(ubicacion['ultimaActualizacion']),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              ubicacion['nombreCompleto'] ??
                  usuario?['nombreCompleto'] ??
                  'Sin nombre',
              style: TextStyle(fontSize: 13, color: Colors.grey[700]),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.badge, size: 14, color: Colors.grey[600]),
                const SizedBox(width: 4),
                Text(
                  'Línea: ${ubicacion['linea'] ?? usuario?['linea'] ?? 'N/A'}',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '📍 Datos de Ubicación',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 8),
                _buildDatoFila(
                  'ID Trabajador',
                  ubicacion['id'],
                  Icons.fingerprint,
                ),
                _buildDatoFila(
                  'Latitud',
                  ubicacion['lat']?.toString() ?? 'N/A',
                  Icons.location_on,
                ),
                _buildDatoFila(
                  'Longitud',
                  ubicacion['lng']?.toString() ?? 'N/A',
                  Icons.location_on,
                ),
                _buildDatoFila(
                  'Línea',
                  ubicacion['linea']?.toString() ?? 'N/A',
                  Icons.route,
                ),
                const Divider(height: 24),

                const Text(
                  '🔑 Códigos Disponibles',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 8),
                _buildDatoFila(
                  'codigo (ubicación)',
                  ubicacion['codigo']?.toString() ?? '❌ No existe',
                  tieneCodigoEnUbicacion ? Icons.check_circle : Icons.cancel,
                  color: tieneCodigoEnUbicacion ? Colors.green : Colors.red,
                ),
                _buildDatoFila(
                  'codigoUnidad (ubicación)',
                  ubicacion['codigoUnidad']?.toString() ?? '❌ No existe',
                  ubicacion['codigoUnidad'] != null
                      ? Icons.check_circle
                      : Icons.cancel,
                  color: ubicacion['codigoUnidad'] != null
                      ? Colors.green
                      : Colors.red,
                ),
                _buildDatoFila(
                  'codigo (usuario)',
                  usuario?['codigo']?.toString() ?? '❌ No existe',
                  tieneCodigoEnUsuario ? Icons.check_circle : Icons.cancel,
                  color: tieneCodigoEnUsuario ? Colors.green : Colors.red,
                ),

                const Divider(height: 24),

                const Text(
                  '👤 Datos del Usuario',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 8),
                if (usuario != null) ...[
                  _buildDatoFila(
                    'Nombre',
                    usuario['nombreCompleto'] ?? 'N/A',
                    Icons.person,
                  ),
                  _buildDatoFila(
                    'Usuario',
                    usuario['usuario'] ?? 'N/A',
                    Icons.account_circle,
                  ),
                  _buildDatoFila('Rol', usuario['rol'] ?? 'N/A', Icons.work),
                  _buildDatoFila(
                    'Activo',
                    usuario['activo'] == true ? '✅ Sí' : '❌ No',
                    Icons.check_circle,
                  ),
                ] else
                  Text(
                    '❌ No se encontró usuario asociado',
                    style: TextStyle(color: Colors.red[700]),
                  ),

                const SizedBox(height: 16),

                // Diagnóstico
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: (tieneCodigoEnUbicacion || tieneCodigoEnUsuario)
                        ? Colors.green.withOpacity(0.1)
                        : Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: (tieneCodigoEnUbicacion || tieneCodigoEnUsuario)
                          ? Colors.green
                          : Colors.red,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        (tieneCodigoEnUbicacion || tieneCodigoEnUsuario)
                            ? Icons.check_circle
                            : Icons.error,
                        color: (tieneCodigoEnUbicacion || tieneCodigoEnUsuario)
                            ? Colors.green
                            : Colors.red,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          (tieneCodigoEnUbicacion || tieneCodigoEnUsuario)
                              ? '✅ Esta unidad puede ser detectada por el sistema'
                              : '❌ Esta unidad NO será detectada (falta código)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color:
                                (tieneCodigoEnUbicacion || tieneCodigoEnUsuario)
                                ? Colors.green[900]
                                : Colors.red[900],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDatoFila(
    String label,
    String valor,
    IconData icon, {
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color ?? Colors.grey[600]),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[700],
              fontWeight: FontWeight.w500,
            ),
          ),
          Expanded(
            child: Text(
              valor,
              style: TextStyle(
                fontSize: 13,
                color: color ?? Colors.grey[800],
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
