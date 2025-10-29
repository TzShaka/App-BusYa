// android/app/src/main/kotlin/com/example/busya/MainActivity.kt
package com.example.busya

import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL_WORKER = "com.busya.app/location_service"
    private val CHANNEL_PASSENGER = "com.busya.app/passenger_location_service"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // ========== CANAL PARA TRABAJADORES ==========
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_WORKER).setMethodCallHandler { call, result ->
            when (call.method) {
                "startLocationService" -> {
                    val trabajadorId = call.argument<String>("trabajadorId")
                    val linea = call.argument<String>("linea")
                    val codigo = call.argument<String>("codigo") // ✅ NUEVO: Recibir código

                    if (trabajadorId != null && linea != null) {
                        startLocationService(trabajadorId, linea, codigo) // ✅ NUEVO: Pasar código
                        result.success(true)
                    } else {
                        result.error("INVALID_ARGS", "Faltan datos del trabajador", null)
                    }
                }
                "stopLocationService" -> {
                    stopLocationService()
                    result.success(true)
                }
                "isLocationServiceRunning" -> {
                    result.success(LocationService.isRunning)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }

        // ========== CANAL PARA PASAJEROS ==========
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_PASSENGER).setMethodCallHandler { call, result ->
            when (call.method) {
                "startPassengerLocationService" -> {
                    val usuarioId = call.argument<String>("usuarioId")

                    if (usuarioId != null) {
                        startPassengerLocationService(usuarioId)
                        result.success(true)
                    } else {
                        result.error("INVALID_ARGS", "Falta ID del usuario", null)
                    }
                }
                "stopPassengerLocationService" -> {
                    stopPassengerLocationService()
                    result.success(true)
                }
                "isPassengerLocationServiceRunning" -> {
                    result.success(PassengerLocationService.isRunning)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    // ========== TRABAJADORES ==========
    // ✅ MODIFICADO: Agregar parámetro codigo
    private fun startLocationService(trabajadorId: String, linea: String, codigo: String?) {
        val serviceIntent = Intent(this, LocationService::class.java).apply {
            action = LocationService.ACTION_START
            putExtra(LocationService.EXTRA_TRABAJADOR_ID, trabajadorId)
            putExtra(LocationService.EXTRA_LINEA, linea)
            putExtra(LocationService.EXTRA_CODIGO, codigo) // ✅ NUEVO: Pasar código
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(serviceIntent)
        } else {
            startService(serviceIntent)
        }
    }

    private fun stopLocationService() {
        val serviceIntent = Intent(this, LocationService::class.java).apply {
            action = LocationService.ACTION_STOP
        }
        startService(serviceIntent)
    }

    // ========== PASAJEROS ==========
    private fun startPassengerLocationService(usuarioId: String) {
        val serviceIntent = Intent(this, PassengerLocationService::class.java).apply {
            action = PassengerLocationService.ACTION_START
            putExtra(PassengerLocationService.EXTRA_USUARIO_ID, usuarioId)
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(serviceIntent)
        } else {
            startService(serviceIntent)
        }
    }

    private fun stopPassengerLocationService() {
        val serviceIntent = Intent(this, PassengerLocationService::class.java).apply {
            action = PassengerLocationService.ACTION_STOP
        }
        startService(serviceIntent)
    }
}