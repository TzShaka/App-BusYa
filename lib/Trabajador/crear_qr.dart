import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '/prefs_helper.dart';
import '/trabajador/pagos_excel.dart'; // ✅ IMPORTAR

class CrearQRPage extends StatefulWidget {
  const CrearQRPage({super.key});

  @override
  State<CrearQRPage> createState() => _CrearQRPageState();
}

class _CrearQRPageState extends State<CrearQRPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  double _saldo = 0.0;
  bool _isLoading = true;
  String? _trabajadorId;
  String? _nombreTrabajador;
  String? _codigoTrabajador;

  @override
  void initState() {
    super.initState();
    _cargarDatosTrabajador();
  }

  Future<void> _cargarDatosTrabajador() async {
    setState(() => _isLoading = true);

    try {
      _trabajadorId = PrefsHelper.userId;

      if (_trabajadorId == null) {
        setState(() => _isLoading = false);
        return;
      }

      // Cargar datos del trabajador desde Firestore
      final doc = await _firestore
          .collection('usuarios')
          .doc(_trabajadorId)
          .get();

      if (doc.exists) {
        final data = doc.data();
        setState(() {
          _saldo = (data?['saldo'] ?? 0.0).toDouble();
          _nombreTrabajador = data?['nombreCompleto'] ?? 'Trabajador';
          _codigoTrabajador = data?['codigo'] ?? '';
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      print('❌ Error al cargar datos del trabajador: $e');
      setState(() => _isLoading = false);
    }
  }

  // ✅ NUEVO: Exportar a Excel
  Future<void> _exportarExcel() async {
    if (_trabajadorId == null) {
      _mostrarError('No se pudo identificar al trabajador');
      return;
    }

    try {
      // Mostrar indicador de carga
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      final filePath = await PagosExcel.generarReporteExcel(
        trabajadorId: _trabajadorId!,
        nombreTrabajador: _nombreTrabajador ?? 'Trabajador',
        codigoTrabajador: _codigoTrabajador ?? 'Sin código',
      );

      if (!mounted) return;
      Navigator.pop(context); // Cerrar indicador de carga

      if (filePath != null) {
        // Preguntar si desea abrir el archivo
        _mostrarDialogoArchivoGenerado(filePath, 'Excel');
      } else {
        _mostrarError('No hay transacciones para exportar');
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      _mostrarError('Error al generar el reporte: $e');
    }
  }

  // ✅ NUEVO: Exportar a PDF
  Future<void> _exportarPDF() async {
    if (_trabajadorId == null) {
      _mostrarError('No se pudo identificar al trabajador');
      return;
    }

    try {
      // Mostrar indicador de carga
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      final filePath = await PagosExcel.generarReportePDF(
        trabajadorId: _trabajadorId!,
        nombreTrabajador: _nombreTrabajador ?? 'Trabajador',
        codigoTrabajador: _codigoTrabajador ?? 'Sin código',
      );

      if (!mounted) return;
      Navigator.pop(context); // Cerrar indicador de carga

      if (filePath != null) {
        // Preguntar si desea abrir el archivo
        _mostrarDialogoArchivoGenerado(filePath, 'PDF');
      } else {
        _mostrarError('No hay transacciones para exportar');
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      _mostrarError('Error al generar el reporte: $e');
    }
  }

  // ✅ NUEVO: Mostrar opciones de exportación
  Future<void> _mostrarOpcionesExportacion() async {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Exportar Reporte de Pagos',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E3A5F),
              ),
            ),
            const SizedBox(height: 24),

            // Opción Excel
            _buildOpcionExportacion(
              icon: Icons.table_chart,
              title: 'Exportar a Excel',
              subtitle: 'Archivo .xlsx para análisis',
              color: const Color(0xFF217346),
              onTap: () {
                Navigator.pop(context);
                _exportarExcel();
              },
            ),

            const SizedBox(height: 12),

            // Opción PDF
            _buildOpcionExportacion(
              icon: Icons.picture_as_pdf,
              title: 'Exportar a PDF',
              subtitle: 'Documento portable para imprimir',
              color: const Color(0xFFDC3545),
              onTap: () {
                Navigator.pop(context);
                _exportarPDF();
              },
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildOpcionExportacion({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: color, size: 20),
          ],
        ),
      ),
    );
  }

  void _mostrarDialogoArchivoGenerado(String filePath, String tipo) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Column(
          children: [
            Icon(Icons.check_circle, size: 60, color: Colors.green),
            const SizedBox(height: 10),
            Text(
              'Reporte $tipo Generado',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'El reporte se ha generado exitosamente',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey[700]),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.folder, color: Colors.orange),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      filePath.split('/').last,
                      style: const TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              PagosExcel.abrirArchivo(filePath);
            },
            icon: const Icon(Icons.open_in_new, size: 20),
            label: const Text('Abrir'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E3A5F),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarError(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: Colors.red),
    );
  }

  Future<void> _mostrarHistorialPagos() async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text(
                'Historial de Pagos Recibidos',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E3A5F),
                ),
              ),
            ),
            const Divider(),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _firestore
                    .collection('transacciones')
                    .where('trabajadorId', isEqualTo: _trabajadorId)
                    .where('tipo', isEqualTo: 'pago')
                    .orderBy('fecha', descending: true)
                    .limit(50)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final pagos = snapshot.data!.docs;

                  if (pagos.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.inbox_outlined,
                              size: 80,
                              color: Colors.grey,
                            ),
                            SizedBox(height: 15),
                            Text(
                              'No hay pagos recibidos aún',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: pagos.length,
                    itemBuilder: (context, index) {
                      final pago = pagos[index].data() as Map<String, dynamic>;
                      final monto = (pago['monto'] ?? 0.0).toDouble();
                      final fecha = pago['fecha'] as Timestamp?;
                      final usuarioId = pago['usuarioId'] ?? '';

                      return FutureBuilder<DocumentSnapshot>(
                        future: _firestore
                            .collection('usuarios')
                            .doc(usuarioId)
                            .get(),
                        builder: (context, userSnapshot) {
                          String nombreUsuario = 'Usuario';
                          if (userSnapshot.hasData &&
                              userSnapshot.data!.exists) {
                            nombreUsuario =
                                userSnapshot.data!.get('nombreCompleto') ??
                                'Usuario';
                          }

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(16),
                              leading: CircleAvatar(
                                backgroundColor: Colors.green.shade100,
                                radius: 25,
                                child: const Icon(
                                  Icons.arrow_downward,
                                  color: Colors.green,
                                  size: 28,
                                ),
                              ),
                              title: Text(
                                nombreUsuario,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              subtitle: Text(
                                fecha != null
                                    ? _formatearFecha(fecha.toDate())
                                    : 'Fecha desconocida',
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: 14,
                                ),
                              ),
                              trailing: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.green.shade50,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '+ S/ ${monto.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: Colors.green,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E3A5F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A5F),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Mi QR de Cobro',
          style: TextStyle(color: Colors.white),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history, color: Colors.white),
            onPressed: _mostrarHistorialPagos,
            tooltip: 'Ver historial de pagos',
          ),
          // ✅ NUEVO: Botón de exportación
          IconButton(
            icon: const Icon(Icons.file_download, color: Colors.white),
            onPressed: _mostrarOpcionesExportacion,
            tooltip: 'Exportar reporte',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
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
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          children: [
                            const SizedBox(height: 20),

                            // Información del trabajador
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 10,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Column(
                                children: [
                                  CircleAvatar(
                                    radius: 35,
                                    backgroundColor: const Color(0xFF1E3A5F),
                                    child: Text(
                                      _nombreTrabajador != null &&
                                              _nombreTrabajador!.isNotEmpty
                                          ? _nombreTrabajador![0].toUpperCase()
                                          : 'T',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 32,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _nombreTrabajador ?? 'Trabajador',
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF1E3A5F),
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  if (_codigoTrabajador != null &&
                                      _codigoTrabajador!.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(
                                            0xFF1E3A5F,
                                          ).withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Text(
                                          'Código: $_codigoTrabajador',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            color: Color(0xFF1E3A5F),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 25),

                            // Tarjeta de Saldo de Ganancias
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(25),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF1E3A5F),
                                    Color(0xFF2E5A8F),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 10,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Column(
                                children: [
                                  const Icon(
                                    Icons.monetization_on,
                                    color: Colors.white,
                                    size: 45,
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'Ganancias Acumuladas',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'S/ ${_saldo.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 38,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 30),

                            // Instrucciones
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(
                                  color: Colors.blue.shade200,
                                  width: 1.5,
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.info_outline,
                                    color: Color(0xFF1E3A5F),
                                    size: 28,
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Muestra este código QR para recibir pagos de los usuarios',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Color(0xFF1E3A5F),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 25),

                            // Código QR
                            Container(
                              padding: const EdgeInsets.all(25),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(25),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 15,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Column(
                                children: [
                                  if (_trabajadorId != null)
                                    QrImageView(
                                      data: _trabajadorId!,
                                      version: QrVersions.auto,
                                      size: 250.0,
                                      backgroundColor: Colors.white,
                                      eyeStyle: const QrEyeStyle(
                                        eyeShape: QrEyeShape.square,
                                        color: Color(0xFF1E3A5F),
                                      ),
                                      dataModuleStyle: const QrDataModuleStyle(
                                        dataModuleShape:
                                            QrDataModuleShape.square,
                                        color: Color(0xFF1E3A5F),
                                      ),
                                    )
                                  else
                                    const SizedBox(
                                      height: 250,
                                      child: Center(
                                        child: Text(
                                          'No se pudo generar el código QR',
                                          style: TextStyle(color: Colors.red),
                                        ),
                                      ),
                                    ),
                                  const SizedBox(height: 15),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFF1E3A5F,
                                      ).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      'ID: ${_trabajadorId?.substring(0, 8) ?? ''}...',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF1E3A5F),
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 25),

                            // ✅ Botón Ver Historial
                            SizedBox(
                              width: double.infinity,
                              height: 55,
                              child: ElevatedButton.icon(
                                onPressed: _mostrarHistorialPagos,
                                icon: const Icon(Icons.history, size: 24),
                                label: const Text(
                                  'Ver Historial de Pagos',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1E3A5F),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                  elevation: 2,
                                ),
                              ),
                            ),

                            const SizedBox(height: 15),

                            // ✅ NUEVO: Botón Exportar Reporte
                            SizedBox(
                              width: double.infinity,
                              height: 55,
                              child: OutlinedButton.icon(
                                onPressed: _mostrarOpcionesExportacion,
                                icon: const Icon(Icons.file_download, size: 24),
                                label: const Text(
                                  'Exportar Reporte',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF1E3A5F),
                                  side: const BorderSide(
                                    color: Color(0xFF1E3A5F),
                                    width: 2,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatearFecha(DateTime fecha) {
    final ahora = DateTime.now();
    final diferencia = ahora.difference(fecha);

    if (diferencia.inDays == 0) {
      return 'Hoy ${fecha.hour}:${fecha.minute.toString().padLeft(2, '0')}';
    } else if (diferencia.inDays == 1) {
      return 'Ayer ${fecha.hour}:${fecha.minute.toString().padLeft(2, '0')}';
    } else {
      return '${fecha.day}/${fecha.month}/${fecha.year}';
    }
  }
}
