// android/app/src/main/kotlin/com/example/busya/LocationService.kt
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
import com.google.firebase.Timestamp
import java.text.SimpleDateFormat
import java.util.*

class LocationService : Service() {

    private lateinit var fusedLocationClient: FusedLocationProviderClient
    private lateinit var locationCallback: LocationCallback
    private lateinit var notificationManager: NotificationManager
    private val firestore = FirebaseFirestore.getInstance()
    
    private var trabajadorId: String? = null
    private var linea: String? = null
    private var codigo: String? = null // ✅ NUEVO

    companion object {
        private const val TAG = "LocationService"
        private const val CHANNEL_ID = "busya_location_channel"
        private const val NOTIFICATION_ID = 888
        private const val UPDATE_INTERVAL = 15000L // 15 segundos
        private const val FASTEST_INTERVAL = 10000L // 10 segundos
        
        const val ACTION_START = "com.busya.app.action.START"
        const val ACTION_STOP = "com.busya.app.action.STOP"
        const val EXTRA_TRABAJADOR_ID = "trabajador_id"
        const val EXTRA_LINEA = "linea"
        const val EXTRA_CODIGO = "codigo" // ✅ NUEVO
        
        var isRunning = false
            private set
    }

    override fun onCreate() {
        super.onCreate()
        Log.d(TAG, "🚀 Servicio creado")
        
        notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        fusedLocationClient = LocationServices.getFusedLocationProviderClient(this)
        
        createNotificationChannel()
        setupLocationCallback()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.d(TAG, "📥 Comando recibido: ${intent?.action}")

        when (intent?.action) {
            ACTION_START -> {
                trabajadorId = intent.getStringExtra(EXTRA_TRABAJADOR_ID)
                linea = intent.getStringExtra(EXTRA_LINEA)
                codigo = intent.getStringExtra(EXTRA_CODIGO) // ✅ NUEVO: Recibir código
                
                if (trabajadorId != null && linea != null) {
                    Log.d(TAG, "✅ Iniciando servicio para trabajador: $trabajadorId, línea: $linea, código: $codigo")
                    startLocationUpdates()
                } else {
                    Log.e(TAG, "❌ Faltan datos del trabajador")
                    stopSelf()
                }
            }
            ACTION_STOP -> {
                Log.d(TAG, "🛑 Deteniendo servicio")
                stopLocationUpdates()
            }
        }

        // START_STICKY: El servicio se reinicia automáticamente si el sistema lo mata
        return START_STICKY
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Servicio de Ubicación Busya",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Mantiene tu ubicación actualizada mientras trabajas"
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
        // Verificar permisos
        if (ActivityCompat.checkSelfPermission(
                this,
                Manifest.permission.ACCESS_FINE_LOCATION
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            Log.e(TAG, "❌ Permiso de ubicación denegado")
            stopSelf()
            return
        }

        // ✅ NUEVO: Mostrar código en la notificación si existe
        val notificationText = if (codigo != null && codigo!!.isNotEmpty()) {
            "Unidad: $codigo - Iniciando..."
        } else {
            "Iniciando..."
        }
        val notification = createNotification(notificationText, "Conectando con GPS")
        startForeground(NOTIFICATION_ID, notification)
        isRunning = true

        // Configurar solicitud de ubicación
        val locationRequest = LocationRequest.Builder(
            Priority.PRIORITY_HIGH_ACCURACY,
            UPDATE_INTERVAL
        ).apply {
            setMinUpdateIntervalMillis(FASTEST_INTERVAL)
            setWaitForAccurateLocation(true)
        }.build()

        // Iniciar actualizaciones
        fusedLocationClient.requestLocationUpdates(
            locationRequest,
            locationCallback,
            Looper.getMainLooper()
        )

        Log.d(TAG, "✅ Actualizaciones de ubicación iniciadas")
    }

    private fun stopLocationUpdates() {
        fusedLocationClient.removeLocationUpdates(locationCallback)
        isRunning = false
        
        // Eliminar ubicación de Firestore
        trabajadorId?.let { id ->
            firestore.collection("ubicaciones_trabajadores")
                .document(id)
                .delete()
                .addOnSuccessListener {
                    Log.d(TAG, "🗑️ Ubicación eliminada de Firestore")
                }
                .addOnFailureListener { e ->
                    Log.e(TAG, "❌ Error al eliminar ubicación: $e")
                }
        }
        
        stopForeground(true)
        stopSelf()
        Log.d(TAG, "✅ Servicio detenido completamente")
    }

    private fun onLocationUpdate(location: Location) {
        val timestamp = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.getDefault())
            .format(Date())
        
        Log.d(TAG, "📍 Ubicación actualizada: ${location.latitude}, ${location.longitude}")

        // ✅ NUEVO: Mostrar código en la notificación
        val notificationTitle = if (codigo != null && codigo!!.isNotEmpty()) {
            "Unidad $codigo - Línea $linea"
        } else {
            "En servicio - Línea $linea"
        }
        
        val notification = createNotification(
            notificationTitle,
            "Última actualización: $timestamp"
        )
        notificationManager.notify(NOTIFICATION_ID, notification)

        // ✅ MODIFICADO: Guardar código en Firestore
        trabajadorId?.let { id ->
            val locationData = hashMapOf(
                "trabajadorId" to id,
                "linea" to linea,
                "lat" to location.latitude,
                "lng" to location.longitude,
                "velocidad" to location.speed,
                "rumbo" to location.bearing,
                "precision" to location.accuracy,
                "timestamp" to FieldValue.serverTimestamp(),
                "ultimaActualizacion" to timestamp
            )

            // ✅ NUEVO: Agregar código si existe
            if (codigo != null && codigo!!.isNotEmpty()) {
                locationData["codigo"] = codigo
                Log.d(TAG, "📦 Guardando con código: $codigo")
            } else {
                Log.w(TAG, "⚠️ No hay código para guardar")
            }

            firestore.collection("ubicaciones_trabajadores")
                .document(id)
                .set(locationData)
                .addOnSuccessListener {
                    Log.d(TAG, "✅ Ubicación guardada en Firestore${if (codigo != null) " (con código: $codigo)" else ""}")
                }
                .addOnFailureListener { e ->
                    Log.e(TAG, "❌ Error al guardar ubicación: $e")
                }
        }
    }

    private fun createNotification(title: String, content: String): Notification {
        // Intent para abrir la app al tocar la notificación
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
            .build()
    }

    override fun onBind(intent: Intent?): IBinder? {
        return null
    }

    override fun onDestroy() {
        super.onDestroy()
        Log.d(TAG, "💀 Servicio destruido")
        stopLocationUpdates()
    }
}