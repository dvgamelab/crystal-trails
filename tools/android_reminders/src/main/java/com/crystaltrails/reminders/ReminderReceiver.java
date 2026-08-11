package com.crystaltrails.reminders;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.os.Build;

/**
 * Recibe la alarma y publica la notificacion.
 *
 * ESTO CORRE CON EL JUEGO CERRADO, y ahi esta todo el motivo de que exista. Un
 * recordatorio para volver no lo puede lanzar el juego: cuando llega el momento de
 * lanzarlo, el juego no se esta ejecutando. Lo lanza Android porque se lo pedimos
 * antes de irnos, y este receptor es la parte que Android despierta.
 *
 * No hace nada mas que construir la notificacion. Ni lee el progreso, ni abre nada, ni
 * habla con el motor: cuanto menos haga un receptor que se despierta solo, menos puede
 * fallar en un dispositivo que no vamos a poder depurar.
 */
public class ReminderReceiver extends BroadcastReceiver {

    public static final String EXTRA_ID = "com.crystaltrails.reminders.ID";
    public static final String EXTRA_TITLE = "com.crystaltrails.reminders.TITLE";
    public static final String EXTRA_BODY = "com.crystaltrails.reminders.BODY";

    private static final String CHANNEL_ID = "crystaltrails_reminders";

    @Override
    public void onReceive(Context context, Intent intent) {
        if (context == null || intent == null) {
            return;
        }

        NotificationManager manager =
                (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
        if (manager == null) {
            return;
        }

        // El canal es obligatorio desde Android 8. IMPORTANCE_DEFAULT y no HIGH: un
        // recordatorio para volver a un juego no merece sonido ni ventana emergente.
        // Se queda en la barra, que es lo que se pidio y lo que no molesta.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            NotificationChannel channel = new NotificationChannel(
                    CHANNEL_ID,
                    "Crystal Trails",
                    NotificationManager.IMPORTANCE_DEFAULT);
            channel.setDescription("Recordatorios para retomar la aventura");
            channel.setShowBadge(false);
            manager.createNotificationChannel(channel);
        }

        String title = intent.getStringExtra(EXTRA_TITLE);
        String body = intent.getStringExtra(EXTRA_BODY);
        int id = intent.getIntExtra(EXTRA_ID, 1);
        if (title == null) {
            title = "Crystal Trails";
        }
        if (body == null) {
            return;
        }

        // Al tocarla se abre el juego por su lanzador. No se inventa un Intent a una
        // actividad concreta: el nombre de la actividad de Godot puede cambiar entre
        // versiones del motor y esto seguiria compilando pero abriria la nada.
        PendingIntent open = null;
        Intent launch = context.getPackageManager()
                .getLaunchIntentForPackage(context.getPackageName());
        if (launch != null) {
            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK
                    | Intent.FLAG_ACTIVITY_CLEAR_TOP);
            int flags = PendingIntent.FLAG_UPDATE_CURRENT;
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                flags |= PendingIntent.FLAG_IMMUTABLE;
            }
            open = PendingIntent.getActivity(context, id, launch, flags);
        }

        Notification.Builder builder;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            builder = new Notification.Builder(context, CHANNEL_ID);
        } else {
            builder = new Notification.Builder(context);
        }
        builder.setContentTitle(title)
                .setContentText(body)
                .setSmallIcon(context.getApplicationInfo().icon)
                .setAutoCancel(true);
        if (open != null) {
            builder.setContentIntent(open);
        }

        try {
            manager.notify(id, builder.build());
        } catch (SecurityException ignored) {
            // Sin permiso concedido. No es un error: el jugador dijo que no y el juego
            // tiene que seguir funcionando exactamente igual.
        }
    }
}
