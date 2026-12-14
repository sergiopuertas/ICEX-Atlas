package es.icexalumni.icex_atlas

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannel()
    }

    /**
     * Canal de las notificaciones push («icex_atlas», el que pide el servidor).
     *
     * Sin él, Android las mandaba al canal genérico de Firebase, de importancia normal: llegaban
     * a la bandeja sin sonar ni asomar arriba, y parecía que no saltaban.
     */
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Mensajes y avisos",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Mensajes privados, retos y actividad de tu red"
            enableVibration(true)
        }
        getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
    }

    companion object {
        const val CHANNEL_ID = "icex_atlas"
    }
}
