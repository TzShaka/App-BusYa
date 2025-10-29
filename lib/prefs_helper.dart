import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'dart:convert';

class PrefsHelper {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const String _keyUserId = 'user_id';
  static const String _keyUserData = 'user_data';
  static const String _keyLinea = 'linea';
  static const String _keyCodigo = 'codigo';

  static String? _currentUserId;
  static Map<String, dynamic>? _currentUserData;

  static bool get isLoggedIn => _currentUserId != null;
  static String? get userId => _currentUserId;
  static Map<String, dynamic>? get currentUserData => _currentUserData;

  // ✅ NUEVO: Obtener Player ID actual
  static Future<String?> _obtenerPlayerIdActual() async {
    try {
      String? playerId;
      int intentos = 0;
      const maxIntentos = 10;

      while (playerId == null && intentos < maxIntentos) {
        await Future.delayed(const Duration(milliseconds: 500));
        playerId = OneSignal.User.pushSubscription.id;
        intentos++;

        if (playerId != null) {
          print('📱 Player ID obtenido: $playerId');
          return playerId;
        } else {
          print('⏳ Esperando Player ID... (intento $intentos/$maxIntentos)');
        }
      }

      print('❌ No se pudo obtener Player ID después de $maxIntentos intentos');
      return null;
    } catch (e) {
      print('❌ Error al obtener Player ID: $e');
      return null;
    }
  }

  static Future<void> inicializarOneSignal() async {
    try {
      print('🔔 Guardando Player ID en Firestore...');

      final playerId = await _obtenerPlayerIdActual();

      if (playerId == null) {
        print('❌ No se pudo obtener Player ID');
        return;
      }

      // ✅ Guardar Player ID en Firestore
      if (_currentUserId != null) {
        await guardarPlayerIdEnFirestore(_currentUserId!, playerId);
      }

      print('✅ Player ID guardado correctamente: $playerId');
    } catch (e) {
      print('❌ Error al guardar Player ID: $e');
    }
  }

  // ✅ NUEVO: Limpiar Player ID del usuario anterior
  static Future<void> _limpiarPlayerIdAnterior(String playerId) async {
    try {
      print('🧹 Limpiando Player ID de usuarios anteriores...');

      // Buscar todos los usuarios con este Player ID
      final querySnapshot = await _firestore
          .collection('usuarios')
          .where('playerId', isEqualTo: playerId)
          .get();

      // Limpiar el Player ID de todos los usuarios encontrados
      for (final doc in querySnapshot.docs) {
        await doc.reference.update({
          'playerId': FieldValue.delete(),
          'playerIdEliminadoEn': FieldValue.serverTimestamp(),
        });
        print('   ✅ Player ID eliminado de usuario: ${doc.id}');
      }

      print('✅ Limpieza completada');
    } catch (e) {
      print('❌ Error al limpiar Player ID anterior: $e');
    }
  }

  // ✅ MODIFICADO: Guardar Player ID con limpieza previa
  static Future<void> guardarPlayerIdEnFirestore(
    String userId,
    String playerId,
  ) async {
    try {
      // 1️⃣ Primero limpiar el Player ID de otros usuarios
      await _limpiarPlayerIdAnterior(playerId);

      // 2️⃣ Luego asignarlo al usuario actual
      await _firestore.collection('usuarios').doc(userId).update({
        'playerId': playerId,
        'playerIdActualizado': FieldValue.serverTimestamp(),
      });

      print('✅ Player ID guardado: $playerId para usuario: $userId');
    } catch (e) {
      print('❌ Error al guardar Player ID: $e');
    }
  }

  static void _configurarListenersOneSignal() {
    OneSignal.Notifications.addForegroundWillDisplayListener((event) {
      print('📩 Notificación en PRIMER PLANO: ${event.notification.title}');
      print('📩 Contenido: ${event.notification.body}');
      event.notification.display();
    });

    OneSignal.Notifications.addClickListener((event) {
      print('👆 Notificación clickeada: ${event.notification.title}');
      final additionalData = event.notification.additionalData;
      if (additionalData != null) {
        print('📦 Datos adicionales: $additionalData');
      }
    });

    print('✅ Listeners de OneSignal configurados');
  }

  static Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _currentUserId = prefs.getString(_keyUserId);

    final userDataString = prefs.getString(_keyUserData);
    if (userDataString != null) {
      _currentUserData = jsonDecode(userDataString);
    }

    if (_currentUserId != null) {
      await inicializarOneSignal();
    }
  }

  static Future<void> guardarLinea(String linea) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLinea, linea);

    if (_currentUserData != null) {
      _currentUserData!['linea'] = linea;
      await prefs.setString(_keyUserData, jsonEncode(_currentUserData!));
    }

    print('✅ Línea guardada en SharedPreferences: $linea');
  }

  static Future<String?> obtenerLinea() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLinea);
  }

  static Future<void> _saveSession(
    String userId,
    Map<String, dynamic> userData,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    print('🔍 Datos ANTES de convertir:');
    userData.forEach((key, value) {
      print('   $key: ${value.runtimeType} = $value');
    });

    final userDataToSave = _convertirTimestampsAString(userData);

    print('🔍 Datos DESPUÉS de convertir:');
    userDataToSave.forEach((key, value) {
      print('   $key: ${value.runtimeType} = $value');
    });

    await prefs.setString(_keyUserId, userId);
    await prefs.setString(_keyUserData, jsonEncode(userDataToSave));

    if (userData['linea'] != null) {
      await prefs.setString(_keyLinea, userData['linea']);
    }

    // ✅ NUEVO: Guardar código si existe
    if (userData['codigo'] != null) {
      await prefs.setString(_keyCodigo, userData['codigo']);
      print('✅ Código guardado en SharedPreferences: ${userData['codigo']}');
    }

    _currentUserId = userId;
    _currentUserData = userDataToSave;

    // Actualizar Player ID al guardar sesión
    await inicializarOneSignal();
  }

  static Map<String, dynamic> _convertirTimestampsAString(
    Map<String, dynamic> data,
  ) {
    final resultado = <String, dynamic>{};

    data.forEach((key, value) {
      if (value is Timestamp) {
        resultado[key] = value.toDate().toIso8601String();
      } else if (value is Map) {
        resultado[key] = _convertirTimestampsAString(
          Map<String, dynamic>.from(value),
        );
      } else if (value is List) {
        resultado[key] = value.map((item) {
          if (item is Map) {
            return _convertirTimestampsAString(Map<String, dynamic>.from(item));
          } else if (item is Timestamp) {
            return item.toDate().toIso8601String();
          }
          return item;
        }).toList();
      } else {
        resultado[key] = value;
      }
    });

    return resultado;
  }

  static Future<void> _clearSession() async {
    try {
      final playerId = await _obtenerPlayerIdActual();

      if (playerId != null && _currentUserId != null) {
        print('🧹 Limpiando Player ID del usuario actual...');
        await _firestore.collection('usuarios').doc(_currentUserId).update({
          'playerId': FieldValue.delete(),
          'playerIdEliminadoEn': FieldValue.serverTimestamp(),
        });
        print('✅ Player ID eliminado de Firestore');
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyUserId);
      await prefs.remove(_keyUserData);
      await prefs.remove(_keyLinea);
      await prefs.remove(_keyCodigo); // ✅ NUEVO: Limpiar código

      _currentUserId = null;
      _currentUserData = null;

      print('✅ Sesión limpiada correctamente');
    } catch (e) {
      print('❌ Error al limpiar sesión: $e');

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyUserId);
      await prefs.remove(_keyUserData);
      await prefs.remove(_keyLinea);
      await prefs.remove(_keyCodigo); // ✅ NUEVO: Limpiar código

      _currentUserId = null;
      _currentUserData = null;
    }
  }

  static Future<String?> obtenerCodigo() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyCodigo);
  }

  static Future<Map<String, dynamic>> registerUser({
    required String nombreCompleto,
    required String usuario,
    required String contrasena,
  }) async {
    try {
      if (usuario.trim().isEmpty) {
        return {'success': false, 'message': 'El usuario no puede estar vacío'};
      }

      if (nombreCompleto.trim().isEmpty) {
        return {
          'success': false,
          'message': 'El nombre completo no puede estar vacío',
        };
      }

      if (contrasena.length < 6) {
        return {
          'success': false,
          'message': 'La contraseña debe tener al menos 6 caracteres',
        };
      }

      final usuarioExiste = await _firestore
          .collection('usuarios')
          .where('usuario', isEqualTo: usuario.toLowerCase().trim())
          .get();

      if (usuarioExiste.docs.isNotEmpty) {
        return {'success': false, 'message': 'Este usuario ya está registrado'};
      }

      final docRef = await _firestore.collection('usuarios').add({
        'nombreCompleto': nombreCompleto.trim(),
        'usuario': usuario.toLowerCase().trim(),
        'password': contrasena,
        'rol': 'usuario',
        'fechaRegistro': FieldValue.serverTimestamp(),
        'activo': true,
      });

      return {
        'success': true,
        'message': 'Usuario registrado exitosamente',
        'uid': docRef.id,
      };
    } catch (e) {
      return {'success': false, 'message': 'Error al registrar usuario: $e'};
    }
  }

  static Future<Map<String, dynamic>> loginUser({
    required String usuario,
    required String contrasena,
  }) async {
    try {
      if (usuario.trim().isEmpty) {
        return {'success': false, 'message': 'El usuario no puede estar vacío'};
      }

      if (contrasena.isEmpty) {
        return {
          'success': false,
          'message': 'La contraseña no puede estar vacía',
        };
      }

      // Admin Línea 18
      if (usuario.toLowerCase().trim() == 'admin18' &&
          contrasena == 'admin18123') {
        final adminData = {
          'nombreCompleto': 'Admin Línea 18',
          'usuario': 'admin18',
          'rol': 'admin',
          'linea': '18',
          'activo': true,
        };

        await _saveSession('admin18_special', adminData);

        return {
          'success': true,
          'message': 'Inicio de sesión exitoso',
          'uid': 'admin18_special',
          'userData': adminData,
        };
      }

      // Admin Línea 22
      if (usuario.toLowerCase().trim() == 'admin22' &&
          contrasena == 'admin22123') {
        final adminData = {
          'nombreCompleto': 'Administrador Línea 22',
          'usuario': 'admin22',
          'rol': 'admin',
          'linea': '22',
          'activo': true,
        };

        await _saveSession('admin22_special', adminData);

        return {
          'success': true,
          'message': 'Inicio de sesión exitoso',
          'uid': 'admin22_special',
          'userData': adminData,
        };
      }

      // Admin Línea 55
      if (usuario.toLowerCase().trim() == 'admin55' &&
          contrasena == 'admin55123') {
        final adminData = {
          'nombreCompleto': 'Administrador Línea 55',
          'usuario': 'admin55',
          'rol': 'admin',
          'linea': '55',
          'activo': true,
        };

        await _saveSession('admin55_special', adminData);

        return {
          'success': true,
          'message': 'Inicio de sesión exitoso',
          'uid': 'admin55_special',
          'userData': adminData,
        };
      }

      // Admin Línea Naranja
      if (usuario.toLowerCase().trim() == 'adminnaranja' &&
          contrasena == 'adminnaranja123') {
        final adminData = {
          'nombreCompleto': 'Administrador Línea Naranja',
          'usuario': 'adminnaranja',
          'rol': 'admin',
          'linea': 'Naranja',
          'activo': true,
        };

        await _saveSession('adminnaranja_special', adminData);

        return {
          'success': true,
          'message': 'Inicio de sesión exitoso',
          'uid': 'adminnaranja_special',
          'userData': adminData,
        };
      }

      // TRABAJADOR ESPECIAL
      if (usuario.toLowerCase().trim() == 'trabajador' &&
          contrasena == 'trabajador123') {
        try {
          final trabajadorDocs = await _firestore
              .collection('trabajadores')
              .where('usuario', isEqualTo: 'trabajador')
              .limit(1)
              .get();

          String? linea;
          if (trabajadorDocs.docs.isNotEmpty) {
            linea = trabajadorDocs.docs.first.data()['linea'] as String?;
          }

          final trabajadorData = {
            'nombreCompleto': 'Trabajador',
            'usuario': 'trabajador',
            'rol': 'trabajador',
            'linea': linea ?? '18',
            'activo': true,
          };

          await _saveSession('trabajador_special', trabajadorData);

          print(
            '✅ Trabajador login exitoso - Línea: ${trabajadorData['linea']}',
          );

          return {
            'success': true,
            'message': 'Inicio de sesión exitoso',
            'uid': 'trabajador_special',
            'userData': trabajadorData,
          };
        } catch (e) {
          print('⚠️ Error buscando trabajador en Firestore: $e');

          final trabajadorData = {
            'nombreCompleto': 'Trabajador',
            'usuario': 'trabajador',
            'rol': 'trabajador',
            'linea': '18',
            'activo': true,
          };

          await _saveSession('trabajador_special', trabajadorData);

          return {
            'success': true,
            'message': 'Inicio de sesión exitoso',
            'uid': 'trabajador_special',
            'userData': trabajadorData,
          };
        }
      }

      // Buscar usuario normal en Firestore
      final querySnapshot = await _firestore
          .collection('usuarios')
          .where('usuario', isEqualTo: usuario.toLowerCase().trim())
          .limit(1)
          .get();

      if (querySnapshot.docs.isEmpty) {
        return {'success': false, 'message': 'Usuario no encontrado'};
      }

      final userDoc = querySnapshot.docs.first;
      final userData = userDoc.data();

      if (userData['activo'] != true) {
        return {
          'success': false,
          'message': 'Usuario desactivado. Contacta al administrador',
        };
      }

      if (userData['password'] != contrasena) {
        return {'success': false, 'message': 'Contraseña incorrecta'};
      }

      await _saveSession(userDoc.id, userData);

      return {
        'success': true,
        'message': 'Inicio de sesión exitoso',
        'uid': userDoc.id,
        'userData': _currentUserData,
      };
    } catch (e) {
      print('❌ Error en loginUser: $e');
      return {'success': false, 'message': 'Error al iniciar sesión: $e'};
    }
  }

  static Future<void> logout() async {
    await _clearSession();
  }

  static Future<Map<String, dynamic>?> getUserData() async {
    try {
      if (_currentUserId == null) {
        final prefs = await SharedPreferences.getInstance();
        _currentUserId = prefs.getString(_keyUserId);

        final userDataString = prefs.getString(_keyUserData);
        if (userDataString != null) {
          _currentUserData = jsonDecode(userDataString);
        }

        if (_currentUserId == null) return null;
      }

      if (_currentUserData != null) {
        return _currentUserData;
      }

      if (_currentUserId == 'admin18_special' ||
          _currentUserId == 'admin22_special' ||
          _currentUserId == 'admin55_special' ||
          _currentUserId == 'adminnaranja_special' ||
          _currentUserId == 'trabajador_special') {
        return _currentUserData;
      }

      final doc = await _firestore
          .collection('usuarios')
          .doc(_currentUserId)
          .get();

      if (!doc.exists) return null;

      final userData = doc.data();

      if (userData != null) {
        await _saveSession(_currentUserId!, userData);
      }

      return userData;
    } catch (e) {
      print('Error en getUserData: $e');
      return _currentUserData;
    }
  }

  static Future<String?> getUserRole() async {
    try {
      final userData = await getUserData();
      return userData?['rol'] as String?;
    } catch (e) {
      return null;
    }
  }

  static Future<bool> isAdmin() async {
    final role = await getUserRole();
    return role == 'admin';
  }

  static Future<bool> updateUserData(Map<String, dynamic> data) async {
    try {
      if (!isLoggedIn) return false;

      await _firestore.collection('usuarios').doc(_currentUserId).update(data);

      if (_currentUserData != null) {
        _currentUserData!.addAll(data);
        await _saveSession(_currentUserId!, _currentUserData!);
      }

      return true;
    } catch (e) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      if (!isLoggedIn) {
        return {'success': false, 'message': 'No hay sesión activa'};
      }

      if (newPassword.length < 6) {
        return {
          'success': false,
          'message': 'La nueva contraseña debe tener al menos 6 caracteres',
        };
      }

      final doc = await _firestore
          .collection('usuarios')
          .doc(_currentUserId)
          .get();

      if (!doc.exists) {
        return {'success': false, 'message': 'Usuario no encontrado'};
      }

      final userData = doc.data()!;

      if (userData['password'] != currentPassword) {
        return {'success': false, 'message': 'Contraseña actual incorrecta'};
      }

      await _firestore.collection('usuarios').doc(_currentUserId).update({
        'password': newPassword,
      });

      return {
        'success': true,
        'message': 'Contraseña actualizada exitosamente',
      };
    } catch (e) {
      return {'success': false, 'message': 'Error al cambiar contraseña: $e'};
    }
  }

  static Future<List<Map<String, dynamic>>> getAllUsers() async {
    try {
      final querySnapshot = await _firestore
          .collection('usuarios')
          .orderBy('fechaRegistro', descending: true)
          .get();

      return querySnapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      return [];
    }
  }

  static Future<bool> deleteUser(String userId) async {
    try {
      await _firestore.collection('usuarios').doc(userId).delete();
      return true;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> toggleUserStatus(String userId, bool activo) async {
    try {
      await _firestore.collection('usuarios').doc(userId).update({
        'activo': activo,
      });
      return true;
    } catch (e) {
      return false;
    }
  }
}
