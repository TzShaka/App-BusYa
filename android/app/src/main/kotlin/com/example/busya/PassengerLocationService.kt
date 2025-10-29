// android/app/src/main/kotlin/com/example/busya/PassengerLocationService.kt
package com.example.busya

import android.Manifest
import android.app.*
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.os.Build
import android.os.IBinder
import android.os.Looper
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import com.google.android.gms.location.*
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.firestore.FieldValue
import java.text.SimpleDateFormat
import java.util.*

class PassengerLocationService : Service() {

    private lateinit var fusedLocationClient: FusedLocationProviderClient
    private lateinit var locationCallback: LocationCallback
    private lateinit var notificationManager: NotificationManager
    private val firestore = FirebaseFirestore.getInstance()
    
    private var usuarioId: String? = null

    companion object {
        private const val TAG = "PassengerLocationService"
        private const val CHANNEL_ID = "busya_passenger_location_channel"
        private const val NOTIFICATION_ID = 999
        private const val UPDATE_INTERVAL = 20000L // 20 segundos (menos frecuente que trabajadores)
        private const val FASTEST_INTERVAL = 15000L // 15 segundos
        
        const val ACTION_START = "com.busya.app.action.START_PASSENGER"
        const val ACTION_STOP = "com.busya.app.action.STOP_PASSENGER"
        const val EXTRA_USUARIO_ID = "usuario_id"
        
        var isRunning = false
            private set
    }

    override fun onCreate() {
        super.onCreate()
        Log.d(TAG, "🚀 Servicio de pasajero creado")
        
        notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        fusedLocationClient = LocationServices.getFusedLocationProviderClient(this)
        
        createNotificationChannel()
        setupLocationCallback()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.d(TAG, "📥 Comando recibido: ${intent?.action}")

        when (intent?.action) {
            ACTION_START -> {
                usuarioId = intent.getStringExtra(EXTRA_USUARIO_ID)
                
                if (usuarioId != null) {
                    Log.d(TAG, "✅ Iniciando servicio para pasajero: $usuarioId")
                    startLocationUpdates()
                } else {
                    Log.e(TAG, "❌ Falta ID del usuario")
                    stopSelf()
                }
            }
            ACTION_STOP -> {
                Log.d(TAG, "🛑 Deteniendo servicio de pasajero")
                stopLocationUpdates()
            }
        }

        return START_STICKY
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Compartir Ubicación - Busya",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Comparte tu ubicación para que los buses puedan encontrarte"
                setShowBadge(false)
            }
            notificationManager.createNotificationChannel(channel)
        }
    }

    private fun setupLocationCallback() {
        locationCallback = object : LocationCallback() {
            override fun onLocationResult(locationResult: LocationResult) {
                super.onLocationResult(locationResult)
                
                locationResult.lastLocation?.let { location ->
                    onLocationUpdate(location)
                }
            }
        }
    }

    private fun startLocationUpdates() {
        if (ActivityCompat.checkSelfPermission(
                this,
                Manifest.permission.ACCESS_FINE_LOCATION
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            Log.e(TAG, "❌ Permiso de ubicación denegado")
            stopSelf()
            return
        }

        val notification = createNotification("Compartiendo ubicación", "Los buses pueden verte en el mapa")
        startForeground(NOTIFICATION_ID, notification)
        isRunning = true

        val locationRequest = LocationRequest.Builder(
            Priority.PRIORITY_HIGH_ACCURACY,
            UPDATE_INTERVAL
        ).apply {
            setMinUpdateIntervalMillis(FASTEST_INTERVAL)
            setWaitForAccurateLocation(true)
        }.build()

        fusedLocationClient.requestLocationUpdates(
            locationRequest,
            locationCallback,
            Looper.getMainLooper()
        )

        Log.d(TAG, "✅ Actualizaciones de ubicación de pasajero iniciadas")
    }

    private fun stopLocationUpdates() {
        fusedLocationClient.removeLocationUpdates(locationCallback)
        isRunning = false
        
        // Eliminar ubicación de Firestore
        usuarioId?.let { id ->
            firestore.collection("ubicaciones_pasajeros")
                .document(id)
                .delete()
                .addOnSuccessListener {
                    Log.d(TAG, "🗑️ Ubicación de pasajero eliminada de Firestore")
                }
                .addOnFailureListener { e ->
                    Log.e(TAG, "❌ Error al eliminar ubicación: $e")
                }
        }
        
        stopForeground(true)
        stopSelf()
        Log.d(TAG, "✅ Servicio de pasajero detenido completamente")
    }

    private fun onLocationUpdate(location: Location) {
        val timestamp = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.getDefault())
            .format(Date())
        
        Log.d(TAG, "📍 Ubicación de pasajero actualizada: ${location.latitude}, ${location.longitude}")

        val notification = createNotification(
            "Compartiendo ubicación",
            "Última actualización: $timestamp"
        )
        notificationManager.notify(NOTIFICATION_ID, notification)

        // Guardar en Firestore
        usuarioId?.let { id ->
            val locationData = hashMapOf(
                "usuarioId" to id,
                "lat" to location.latitude,
                "lng" to location.longitude,
                "velocidad" to location.speed,
                "precision" to location.accuracy,
                "timestamp" to FieldValue.serverTimestamp(),
                "ultimaActualizacion" to timestamp
            )

            firestore.collection("ubicaciones_pasajeros")
                .document(id)
                .set(locationData)
                .addOnSuccessListener {
                    Log.d(TAG, "✅ Ubicación de pasajero guardada en Firestore")
                }
                .addOnFailureListener { e ->
                    Log.e(TAG, "❌ Error al guardar ubicación: $e")
                }
        }
    }

    private fun createNotification(title: String, content: String): Notification {
        val notificationIntent = Intent(this, MainActivity::class.java)
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            notificationIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(title)
            .setContentText(content)
            .setSmallIcon(android.R.drawable.ic_menu_mylocation)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setColor(0xFF4285F4.toInt())
            .build()
    }

    override fun onBind(intent: Intent?): IBinder? {
        return null
    }

    override fun onDestroy() {
        super.onDestroy()
        Log.d(TAG, "💀 Servicio de pasajero destruido")
        stopLocationUpdates()
    }
}