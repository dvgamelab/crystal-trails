package com.crystaltrails.reminders;

import android.app.Activity;
import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/**
 * Puente entre `ReminderService` (GDScript) y el AlarmManager de Android.
 *
 * DELIBERADAMENTE TONTO. Aqui NO se decide cuando avisar, ni cada cuanto, ni si el
 * jugador acaba de volver: todo eso vive en `scripts/core/reminder_service.gd`, donde
 * se puede leer, razonar y comprobar con una sonda. Este archivo solo sabe pedirle una
 * alarma al sistema y cancelarlas.
 *
 * La separacion importa por una razon practica: la politica se equivoca a menudo y se
 * corrige a menudo, y cada correccion aqui costaria recompilar un .aar, reexportar y
 * reinstalar. Alli cuesta guardar un archivo.
 *
 * IDs: cada recordatorio usa el suyo (1, 2, 3), asi que reprogramar sustituye el
 * anterior en vez de acumular alarmas. Es lo que hace que abrir el juego mil veces no
 * deje mil avisos en cola.
 */
public class RemindersPlugin extends GodotPlugin {

    /** Los mismos que `ReminderService.DELAYS_HOURS`: tres avisos, tres ranuras. */
    private static final int MAX_IDS = 8;

    public RemindersPlugin(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        // Tiene que coincidir EXACTAMENTE con el nombre que busca
        // `ReminderService._resolve_backend()` y con el `plugin.v2` del manifiesto.
        return "CrystalTrailsReminders";
    }

    @UsedByGodot
    public boolean has_permission() {
        Context context = getActivity();
        if (context == null) {
            return false;
        }
        // Antes de Android 13 no hay permiso que pedir: basta con declararlo.
        if (Build.VERSION.SDK_INT < 33) {
            return true;
        }
        return context.checkSelfPermission("android.permission.POST_NOTIFICATIONS")
                == PackageManager.PERMISSION_GRANTED;
    }

    @UsedByGodot
    public void request_permission() {
        Activity activity = getActivity();
        if (activity == null || Build.VERSION.SDK_INT < 33) {
            return;
        }
        if (has_permission()) {
            return;
        }
        activity.requestPermissions(
                new String[] {"android.permission.POST_NOTIFICATIONS"}, 8801);
    }

    @UsedByGodot
    public void schedule(int id, String title, String body, int delaySeconds) {
        Context context = getActivity();
        if (context == null || delaySeconds <= 0) {
            return;
        }
        AlarmManager alarms =
                (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        if (alarms == null) {
            return;
        }
        long at = System.currentTimeMillis() + (long) delaySeconds * 1000L;
        // `set` y NO `setExactAndAllowWhileIdle`: una alarma exacta necesita un permiso
        // aparte, despierta el dispositivo y esta pensada para alarmas y calendarios.
        // Un recordatorio de un juego que llegue con veinte minutos de retraso porque
        // el telefono estaba durmiendo es exactamente igual de util, y no gasta bateria
        // ajena para conseguirlo.
        alarms.set(AlarmManager.RTC, at, buildIntent(context, id, title, body));
    }

    @UsedByGodot
    public void cancel_all() {
        Context context = getActivity();
        if (context == null) {
            return;
        }
        AlarmManager alarms =
                (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        if (alarms == null) {
            return;
        }
        // Se recorren TODAS las ranuras posibles, no solo las que creemos haber usado:
        // si una version anterior del juego dejo alarmas puestas, esta tiene que poder
        // retirarlas igualmente.
        for (int id = 1; id <= MAX_IDS; id++) {
            alarms.cancel(buildIntent(context, id, null, null));
        }
    }

    private PendingIntent buildIntent(Context context, int id, String title, String body) {
        Intent intent = new Intent(context, ReminderReceiver.class);
        intent.putExtra(ReminderReceiver.EXTRA_ID, id);
        if (title != null) {
            intent.putExtra(ReminderReceiver.EXTRA_TITLE, title);
        }
        if (body != null) {
            intent.putExtra(ReminderReceiver.EXTRA_BODY, body);
        }
        int flags = PendingIntent.FLAG_UPDATE_CURRENT;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            flags |= PendingIntent.FLAG_IMMUTABLE;
        }
        return PendingIntent.getBroadcast(context, id, intent, flags);
    }
}
