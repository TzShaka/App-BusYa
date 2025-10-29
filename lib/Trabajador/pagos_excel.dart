import 'dart:io';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:open_file/open_file.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';

class PagosExcel {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Genera el reporte de pagos en formato Excel
  static Future<String?> generarReporteExcel({
    required String trabajadorId,
    required String nombreTrabajador,
    required String codigoTrabajador,
  }) async {
    try {
      print('📊 Generando reporte Excel...');
      final permisoConcedido = await _solicitarPermisos();
      if (!permisoConcedido) {
        print('❌ Permiso de almacenamiento denegado');
        return null;
      }
      // Obtener las transacciones del trabajador
      final querySnapshot = await _firestore
          .collection('transacciones')
          .where('trabajadorId', isEqualTo: trabajadorId)
          .where('tipo', isEqualTo: 'pago')
          .orderBy('fecha', descending: true)
          .get();

      if (querySnapshot.docs.isEmpty) {
        print('⚠️ No hay transacciones para exportar');
        return null;
      }

      // Crear el libro de Excel
      var excel = Excel.createExcel();
      Sheet sheetObject = excel['Reporte de Pagos'];
      excel.delete('Sheet1'); // Eliminar hoja por defecto

      // Estilos
      final headerStyle = CellStyle(
        backgroundColorHex: ExcelColor.fromHexString('#1E3A5F'),
        fontColorHex: ExcelColor.white,
        bold: true,
        fontSize: 12,
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
      );

      final titleStyle = CellStyle(
        bold: true,
        fontSize: 14,
        horizontalAlign: HorizontalAlign.Center,
      );

      final moneyStyle = CellStyle(
        horizontalAlign: HorizontalAlign.Right,
        bold: true,
      );

      // TÍTULO DEL REPORTE
      var cellTitulo = sheetObject.cell(CellIndex.indexByString('A1'));
      cellTitulo.value = TextCellValue('REPORTE DE PAGOS RECIBIDOS');
      cellTitulo.cellStyle = titleStyle;
      sheetObject.merge(
        CellIndex.indexByString('A1'),
        CellIndex.indexByString('E1'),
      );

      // INFORMACIÓN DEL TRABAJADOR
      int currentRow = 3;
      _agregarInfoTrabajador(
        sheetObject,
        currentRow,
        nombreTrabajador,
        codigoTrabajador,
      );

      // ENCABEZADOS DE LA TABLA
      currentRow = 6;
      final headers = ['#', 'Fecha y Hora', 'Pasajero', 'Monto (S/)', 'Estado'];

      for (int i = 0; i < headers.length; i++) {
        var cell = sheetObject.cell(
          CellIndex.indexByColumnRow(columnIndex: i, rowIndex: currentRow),
        );
        cell.value = TextCellValue(headers[i]);
        cell.cellStyle = headerStyle;
      }

      // DATOS DE LAS TRANSACCIONES
      currentRow++;
      double totalPagos = 0.0;
      int numeroTransaccion = 1;

      for (var doc in querySnapshot.docs) {
        final data = doc.data();
        final monto = (data['monto'] ?? 0.0).toDouble();
        final fecha = data['fecha'] as Timestamp?;
        final usuarioId = data['usuarioId'] ?? '';
        final estado = data['estado'] ?? 'completado';

        totalPagos += monto;

        // Obtener nombre del usuario que pagó
        String nombreUsuario = 'Usuario';
        try {
          final userDoc = await _firestore
              .collection('usuarios')
              .doc(usuarioId)
              .get();
          if (userDoc.exists) {
            nombreUsuario = userDoc.data()?['nombreCompleto'] ?? 'Usuario';
          }
        } catch (e) {
          print('⚠️ Error obteniendo nombre de usuario: $e');
        }

        // Formatear fecha
        String fechaFormateada = 'N/A';
        if (fecha != null) {
          final dt = fecha.toDate();
          fechaFormateada = DateFormat('dd/MM/yyyy HH:mm').format(dt);
        }

        // Agregar fila de datos
        sheetObject
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: currentRow),
            )
            .value = IntCellValue(
          numeroTransaccion,
        );

        sheetObject
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: currentRow),
            )
            .value = TextCellValue(
          fechaFormateada,
        );

        sheetObject
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: currentRow),
            )
            .value = TextCellValue(
          nombreUsuario,
        );

        var cellMonto = sheetObject.cell(
          CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: currentRow),
        );
        cellMonto.value = TextCellValue('S/ ${monto.toStringAsFixed(2)}');
        cellMonto.cellStyle = moneyStyle;

        sheetObject
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: currentRow),
            )
            .value = TextCellValue(
          estado,
        );

        numeroTransaccion++;
        currentRow++;
      }

      // FILA DE TOTAL
      currentRow++;
      var cellTotalLabel = sheetObject.cell(
        CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: currentRow),
      );
      cellTotalLabel.value = TextCellValue('TOTAL:');
      cellTotalLabel.cellStyle = CellStyle(
        bold: true,
        horizontalAlign: HorizontalAlign.Right,
        fontSize: 12,
      );

      var cellTotalMonto = sheetObject.cell(
        CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: currentRow),
      );
      cellTotalMonto.value = TextCellValue(
        'S/ ${totalPagos.toStringAsFixed(2)}',
      );
      cellTotalMonto.cellStyle = CellStyle(
        bold: true,
        horizontalAlign: HorizontalAlign.Right,
        fontSize: 12,
        backgroundColorHex: ExcelColor.fromHexString('#D1E7DD'),
      );

      // RESUMEN
      currentRow += 2;
      _agregarResumen(
        sheetObject,
        currentRow,
        querySnapshot.docs.length,
        totalPagos,
      );

      final rutaDocumentos = await _obtenerRutaDocumentos();
      if (rutaDocumentos == null) {
        print('❌ No se pudo obtener la ruta de documentos');
        return null;
      }
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'Reporte_Pagos_$timestamp.xlsx';
      final filePath = '$rutaDocumentos/$fileName';

      final fileBytes = excel.encode();
      if (fileBytes == null) {
        print('❌ Error al codificar el archivo Excel');
        return null;
      }

      File(filePath)
        ..createSync(recursive: true)
        ..writeAsBytesSync(fileBytes);

      print('✅ Reporte Excel generado en: $filePath');
      return filePath;
    } catch (e) {
      print('❌ Error generando reporte Excel: $e');
      return null;
    }
  }

  static Future<bool> _solicitarPermisos() async {
    if (Platform.isAndroid) {
      final status = await Permission.storage.request();
      if (status.isDenied) {
        final status2 = await Permission.manageExternalStorage.request();
        return status2.isGranted;
      }
      return status.isGranted;
    }
    return true; // iOS no necesita estos permisos
  }

  static Future<String?> _obtenerRutaDocumentos() async {
    try {
      if (Platform.isAndroid) {
        // Para Android, usa la carpeta Documents pública
        return '/storage/emulated/0/Documents';
      } else {
        // Para iOS, usa el directorio de documentos de la app
        final directory = await getApplicationDocumentsDirectory();
        return directory.path;
      }
    } catch (e) {
      print('❌ Error obteniendo ruta de documentos: $e');
      return null;
    }
  }

  /// Genera el reporte de pagos en formato PDF
  static Future<String?> generarReportePDF({
    required String trabajadorId,
    required String nombreTrabajador,
    required String codigoTrabajador,
  }) async {
    try {
      print('📄 Generando reporte PDF...');
      final permisoConcedido = await _solicitarPermisos();
      if (!permisoConcedido) {
        print('❌ Permiso de almacenamiento denegado');
        return null;
      }
      // Obtener las transacciones del trabajador
      final querySnapshot = await _firestore
          .collection('transacciones')
          .where('trabajadorId', isEqualTo: trabajadorId)
          .where('tipo', isEqualTo: 'pago')
          .orderBy('fecha', descending: true)
          .get();

      if (querySnapshot.docs.isEmpty) {
        print('⚠️ No hay transacciones para exportar');
        return null;
      }

      final pdf = pw.Document();
      double totalPagos = 0.0;

      // Preparar datos de las transacciones
      List<List<String>> datosTabla = [];
      int numeroTransaccion = 1;

      for (var doc in querySnapshot.docs) {
        final data = doc.data();
        final monto = (data['monto'] ?? 0.0).toDouble();
        final fecha = data['fecha'] as Timestamp?;
        final usuarioId = data['usuarioId'] ?? '';

        totalPagos += monto;

        // Obtener nombre del usuario
        String nombreUsuario = 'Usuario';
        try {
          final userDoc = await _firestore
              .collection('usuarios')
              .doc(usuarioId)
              .get();
          if (userDoc.exists) {
            nombreUsuario = userDoc.data()?['nombreCompleto'] ?? 'Usuario';
          }
        } catch (e) {
          print('⚠️ Error obteniendo nombre de usuario: $e');
        }

        // Formatear fecha
        String fechaFormateada = 'N/A';
        if (fecha != null) {
          final dt = fecha.toDate();
          fechaFormateada = DateFormat('dd/MM/yyyy HH:mm').format(dt);
        }

        datosTabla.add([
          numeroTransaccion.toString(),
          fechaFormateada,
          nombreUsuario,
          'S/ ${monto.toStringAsFixed(2)}',
        ]);

        numeroTransaccion++;
      }

      // Crear página del PDF
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (pw.Context context) {
            return [
              // ENCABEZADO
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColors.blue900,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Center(
                  child: pw.Text(
                    'REPORTE DE PAGOS RECIBIDOS',
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ),

              pw.SizedBox(height: 20),

              // INFORMACIÓN DEL TRABAJADOR
              pw.Container(
                padding: const pw.EdgeInsets.all(15),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          'Trabajador:',
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        pw.Text(
                          nombreTrabajador,
                          style: const pw.TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 5),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          'Código:',
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        pw.Text(
                          codigoTrabajador,
                          style: const pw.TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 5),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          'Fecha de generación:',
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        pw.Text(
                          DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now()),
                          style: const pw.TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 20),

              // TABLA DE TRANSACCIONES
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400),
                columnWidths: {
                  0: const pw.FixedColumnWidth(40),
                  1: const pw.FlexColumnWidth(2),
                  2: const pw.FlexColumnWidth(3),
                  3: const pw.FlexColumnWidth(2),
                },
                children: [
                  // Encabezado
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.blue900,
                    ),
                    children: [
                      _buildPdfCell('#', isHeader: true),
                      _buildPdfCell('Fecha y Hora', isHeader: true),
                      _buildPdfCell('Pasajero', isHeader: true),
                      _buildPdfCell('Monto', isHeader: true),
                    ],
                  ),
                  // Datos
                  ...datosTabla.map((fila) {
                    return pw.TableRow(
                      children: fila
                          .map((celda) => _buildPdfCell(celda))
                          .toList(),
                    );
                  }),
                ],
              ),

              pw.SizedBox(height: 15),

              // TOTAL
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColors.green100,
                  border: pw.Border.all(color: PdfColors.green700, width: 2),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'TOTAL RECIBIDO:',
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    pw.Text(
                      'S/ ${totalPagos.toStringAsFixed(2)}',
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 14,
                        color: PdfColors.green900,
                      ),
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 20),

              // RESUMEN
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey200,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'RESUMEN',
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      'Total de transacciones: ${datosTabla.length}',
                      style: const pw.TextStyle(fontSize: 11),
                    ),
                    pw.Text(
                      'Monto total recibido: S/ ${totalPagos.toStringAsFixed(2)}',
                      style: const pw.TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ];
          },
        ),
      );

      final rutaDocumentos = await _obtenerRutaDocumentos();
      if (rutaDocumentos == null) {
        print('❌ No se pudo obtener la ruta de documentos');
        return null;
      }
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'Reporte_Pagos_$timestamp.pdf';
      final filePath = '$rutaDocumentos/$fileName';

      final file = File(filePath);
      await file.writeAsBytes(await pdf.save());

      print('✅ Reporte PDF generado: $filePath');
      return filePath;
    } catch (e) {
      print('❌ Error generando reporte PDF: $e');
      return null;
    }
  }

  /// Abre un archivo con la aplicación predeterminada
  static Future<void> abrirArchivo(String filePath) async {
    try {
      await OpenFile.open(filePath);
    } catch (e) {
      print('❌ Error abriendo archivo: $e');
    }
  }

  // MÉTODOS PRIVADOS AUXILIARES

  static void _agregarInfoTrabajador(
    Sheet sheet,
    int row,
    String nombre,
    String codigo,
  ) {
    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row))
        .value = TextCellValue(
      'Trabajador:',
    );
    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row))
        .value = TextCellValue(
      nombre,
    );

    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row + 1))
        .value = TextCellValue(
      'Código:',
    );
    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row + 1))
        .value = TextCellValue(
      codigo,
    );

    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row + 2))
        .value = TextCellValue(
      'Fecha:',
    );
    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row + 2))
        .value = TextCellValue(
      DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now()),
    );
  }

  static void _agregarResumen(
    Sheet sheet,
    int row,
    int totalTransacciones,
    double totalMonto,
  ) {
    final resumenStyle = CellStyle(bold: true, fontSize: 11);

    var cellResumen = sheet.cell(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row),
    );
    cellResumen.value = TextCellValue('RESUMEN:');
    cellResumen.cellStyle = resumenStyle;

    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row + 1))
        .value = TextCellValue(
      'Total de transacciones:',
    );
    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row + 1))
        .value = IntCellValue(
      totalTransacciones,
    );

    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row + 2))
        .value = TextCellValue(
      'Monto total recibido:',
    );
    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row + 2))
        .value = TextCellValue(
      'S/ ${totalMonto.toStringAsFixed(2)}',
    );
  }

  static pw.Widget _buildPdfCell(String text, {bool isHeader = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: isHeader ? 11 : 10,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: isHeader ? PdfColors.white : PdfColors.black,
        ),
        textAlign: isHeader ? pw.TextAlign.center : pw.TextAlign.left,
      ),
    );
  }
}
