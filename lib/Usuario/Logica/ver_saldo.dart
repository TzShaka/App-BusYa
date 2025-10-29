import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '/prefs_helper.dart';
import 'dart:math';
import '/trabajador/notificaciones_pago.dart';

class VerSaldoLogic {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  double saldo = 0.0;
  bool isLoading = true;
  String? userId;

  // Callbacks para actualizar UI
  final Function(double, bool) onSaldoActualizado;
  final Function(String, Color) onMostrarMensaje;

  VerSaldoLogic({
    required this.onSaldoActualizado,
    required this.onMostrarMensaje,
  });

  Future<void> cargarSaldo() async {
    isLoading = true;
    onSaldoActualizado(saldo, isLoading);

    try {
      userId = PrefsHelper.userId;

      if (userId == null) {
        isLoading = false;
        onSaldoActualizado(saldo, isLoading);
        return;
      }

      final doc = await _firestore.collection('usuarios').doc(userId).get();

      if (doc.exists) {
        final data = doc.data();
        saldo = (data?['saldo'] ?? 0.0).toDouble();
        isLoading = false;
        onSaldoActualizado(saldo, isLoading);
      } else {
        isLoading = false;
        onSaldoActualizado(saldo, isLoading);
      }
    } catch (e) {
      print('❌ Error al cargar saldo: $e');
      isLoading = false;
      onSaldoActualizado(saldo, isLoading);
    }
  }

  Future<Map<String, dynamic>?> obtenerDatosTrabajador(
    String trabajadorId,
  ) async {
    try {
      final trabajadorDoc = await _firestore
          .collection('usuarios')
          .doc(trabajadorId)
          .get();

      if (!trabajadorDoc.exists) {
        onMostrarMensaje('❌ Trabajador no encontrado', Colors.red);
        return null;
      }

      final trabajadorData = trabajadorDoc.data() as Map<String, dynamic>;
      return {
        'nombreCompleto': trabajadorData['nombreCompleto'] ?? 'Trabajador',
        'codigo': trabajadorData['codigo'] ?? '',
      };
    } catch (e) {
      onMostrarMensaje('❌ Error: $e', Colors.red);
      return null;
    }
  }

  bool validarMonto(double? monto) {
    if (monto == null || monto <= 0) {
      onMostrarMensaje('❌ Ingresa un monto válido', Colors.red);
      return false;
    }

    if (monto > saldo) {
      onMostrarMensaje('❌ Saldo insuficiente', Colors.red);
      return false;
    }

    return true;
  }

  Future<bool> procesarPago(
    String trabajadorId,
    double monto,
    String nombreTrabajador,
  ) async {
    try {
      await _firestore.runTransaction((transaction) async {
        final userDoc = await transaction.get(
          _firestore.collection('usuarios').doc(userId),
        );

        final trabajadorDoc = await transaction.get(
          _firestore.collection('usuarios').doc(trabajadorId),
        );

        if (!userDoc.exists || !trabajadorDoc.exists) {
          throw Exception('Usuario o trabajador no encontrado');
        }

        final saldoActual = (userDoc.data()?['saldo'] ?? 0.0).toDouble();
        final saldoTrabajador = (trabajadorDoc.data()?['saldo'] ?? 0.0)
            .toDouble();

        if (saldoActual < monto) {
          throw Exception('Saldo insuficiente');
        }

        transaction.update(_firestore.collection('usuarios').doc(userId), {
          'saldo': saldoActual - monto,
        });

        transaction.update(
          _firestore.collection('usuarios').doc(trabajadorId),
          {'saldo': saldoTrabajador + monto},
        );

        transaction.set(_firestore.collection('transacciones').doc(), {
          'tipo': 'pago',
          'usuarioId': userId,
          'trabajadorId': trabajadorId,
          'monto': monto,
          'fecha': FieldValue.serverTimestamp(),
          'estado': 'completado',
        });
      });

      await cargarSaldo();

      final nombrePagador =
          PrefsHelper.currentUserData?['nombreCompleto'] ?? 'Usuario';

      print('📤 Enviando notificación al trabajador...');
      await NotificacionesPago.enviarNotificacionPagoRecibido(
        trabajadorId: trabajadorId,
        monto: monto,
        nombrePagador: nombrePagador,
      );

      print('📤 Enviando notificación de confirmación al usuario...');
      await NotificacionesPago.enviarNotificacionPagoConfirmado(
        usuarioId: userId!,
        monto: monto,
        nombreTrabajador: nombreTrabajador,
        metodoPago: 'QR',
      );

      onMostrarMensaje(
        '✅ Pago de S/ ${monto.toStringAsFixed(2)} realizado a $nombreTrabajador',
        Colors.green,
      );

      return true;
    } catch (e) {
      onMostrarMensaje('❌ Error al procesar pago: $e', Colors.red);
      return false;
    }
  }

  Future<bool> procesarRecargaTarjeta(double monto) async {
    try {
      await Future.delayed(const Duration(seconds: 2));

      await _firestore.collection('usuarios').doc(userId).update({
        'saldo': FieldValue.increment(monto),
      });

      await _firestore.collection('transacciones').add({
        'tipo': 'recarga',
        'metodo': 'tarjeta',
        'usuarioId': userId,
        'monto': monto,
        'fecha': FieldValue.serverTimestamp(),
        'estado': 'completado',
      });

      await NotificacionesPago.enviarNotificacionRecargaCompletada(
        usuarioId: userId!,
        monto: monto,
        metodoPago: 'tarjeta',
      );

      await cargarSaldo();

      onMostrarMensaje(
        '✅ Recarga de S/ ${monto.toStringAsFixed(2)} exitosa con tarjeta',
        Colors.green,
      );

      return true;
    } catch (e) {
      onMostrarMensaje('❌ Error: $e', Colors.red);
      return false;
    }
  }

  Future<String> generarCodigoAgente(double monto) async {
    final random = Random();
    final codigo = 'TRYA-${random.nextInt(90000) + 10000}';

    await _firestore.collection('recargas_pendientes').add({
      'codigo': codigo,
      'usuarioId': userId,
      'monto': monto,
      'metodo': 'agente',
      'estado': 'pendiente',
      'fechaCreacion': FieldValue.serverTimestamp(),
    });

    return codigo;
  }

  Future<void> simularPagoAgente(double monto) async {
    await Future.delayed(const Duration(seconds: 5));

    try {
      await _firestore.collection('usuarios').doc(userId).update({
        'saldo': FieldValue.increment(monto),
      });

      await _firestore.collection('transacciones').add({
        'tipo': 'recarga',
        'metodo': 'agente',
        'usuarioId': userId,
        'monto': monto,
        'fecha': FieldValue.serverTimestamp(),
        'estado': 'completado',
      });

      await NotificacionesPago.enviarNotificacionRecargaCompletada(
        usuarioId: userId!,
        monto: monto,
        metodoPago: 'agente',
      );

      await cargarSaldo();

      onMostrarMensaje(
        '✅ ¡Recarga confirmada! Se agregaron S/ ${monto.toStringAsFixed(2)} a tu saldo',
        Colors.green,
      );
    } catch (e) {
      onMostrarMensaje('❌ Error al procesar recarga: $e', Colors.red);
    }
  }

  Future<bool> procesarRecargaYape(double monto) async {
    try {
      await Future.delayed(const Duration(seconds: 2));

      await _firestore.collection('usuarios').doc(userId).update({
        'saldo': FieldValue.increment(monto),
      });

      await _firestore.collection('transacciones').add({
        'tipo': 'recarga',
        'metodo': 'yape',
        'usuarioId': userId,
        'monto': monto,
        'fecha': FieldValue.serverTimestamp(),
        'estado': 'completado',
      });

      await NotificacionesPago.enviarNotificacionRecargaCompletada(
        usuarioId: userId!,
        monto: monto,
        metodoPago: 'yape',
      );

      await cargarSaldo();

      onMostrarMensaje(
        '✅ Recarga de S/ ${monto.toStringAsFixed(2)} exitosa con Yape',
        Colors.green,
      );

      return true;
    } catch (e) {
      onMostrarMensaje('❌ Error: $e', Colors.red);
      return false;
    }
  }

  Stream<QuerySnapshot> obtenerTransacciones() {
    return _firestore
        .collection('transacciones')
        .where('usuarioId', isEqualTo: userId)
        .orderBy('fecha', descending: true)
        .limit(10)
        .snapshots();
  }

  String formatearFecha(DateTime fecha) {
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
