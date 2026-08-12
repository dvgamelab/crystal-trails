package com.crystaltrails.reminders;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;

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

    private static final String PERMISSION_PREFS = "crystal_trails_reminder_permission";
    private static final String KEY_REQUESTED = "runtime_permission_requested";
    private static final String KEY_DENIAL_OBSERVED = "runtime_permission_denied";
    private static final String KEY_GRANTED_OBSERVED = "runtime_permission_granted";
    private static final int PERMISSION_REQUEST_CODE = 8801;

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
        return context != null && ReminderReceiver.canNotify(context);
    }

    @UsedByGodot
    public void request_permission() {
        Activity activity = getActivity();
        if (activity == null) {
            return;
        }
        ReminderReceiver.ensureChannel(activity);
        activity.runOnUiThread(() -> {
            if (needsRuntimePermission(activity)) {
                boolean requestedBefore = activity
                        .getSharedPreferences(PERMISSION_PREFS, Context.MODE_PRIVATE)
                        .getBoolean(KEY_REQUESTED, false);
                boolean denialObserved = activity
                        .getSharedPreferences(PERMISSION_PREFS, Context.MODE_PRIVATE)
                        .getBoolean(KEY_DENIAL_OBSERVED, false);
                boolean grantedObserved = activity
                        .getSharedPreferences(PERMISSION_PREFS, Context.MODE_PRIVATE)
                        .getBoolean(KEY_GRANTED_OBSERVED, false);
                boolean canAskAgain = activity.shouldShowRequestPermissionRationale(
                        "android.permission.POST_NOTIFICATIONS");
                if (!requestedBefore || canAskAgain
                        || (!denialObserved && !grantedObserved)) {
                    markPermissionRequested(activity);
                    activity.requestPermissions(
                            new String[] {"android.permission.POST_NOTIFICATIONS"},
                            PERMISSION_REQUEST_CODE);
                } else {
                    openAppNotificationSettings(activity);
                }
            } else if (!ReminderReceiver.canNotify(activity)) {
                if (!ReminderReceiver.areAppNotificationsEnabled(activity)) {
                    openAppNotificationSettings(activity);
                } else {
                    openNotificationSettings(activity);
                }
            }
        });
    }

    /**
     * Petición automática de primer arranque. Se intenta una sola vez para no acosar
     * a quien responda que no; el interruptor del menú llama a request_permission() y
     * permite volver a intentarlo de forma explícita.
     */
    @UsedByGodot
    public void request_permission_once() {
        Activity activity = getActivity();
        if (activity == null) {
            return;
        }
        ReminderReceiver.ensureChannel(activity);
        if (!needsRuntimePermission(activity)
                || activity.getSharedPreferences(PERMISSION_PREFS, Context.MODE_PRIVATE)
                        .getBoolean(KEY_REQUESTED, false)) {
            return;
        }
        activity.runOnUiThread(() -> {
            markPermissionRequested(activity);
            activity.requestPermissions(
                    new String[] {"android.permission.POST_NOTIFICATIONS"},
                    PERMISSION_REQUEST_CODE);
        });
    }

    @Override
    public void onMainRequestPermissionsResult(
            int requestCode, String[] permissions, int[] grantResults) {
        super.onMainRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode != PERMISSION_REQUEST_CODE) {
            return;
        }
        Activity activity = getActivity();
        if (activity == null) {
            return;
        }
        // Un array vacío significa que el diálogo se canceló/interrumpió (por ejemplo,
        // al deslizarlo). No convertir esa ausencia de decisión en una denegación.
        if (grantResults.length == 0) {
            return;
        }
        boolean granted = grantResults[0] == PackageManager.PERMISSION_GRANTED;
        activity.getSharedPreferences(PERMISSION_PREFS, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(KEY_DENIAL_OBSERVED, !granted)
                .putBoolean(KEY_GRANTED_OBSERVED, granted)
                .apply();
    }

    @UsedByGodot
    public void schedule(int id, String title, String body, int delaySeconds) {
        Context context = getActivity();
        if (context != null) {
            ReminderScheduler.schedule(context, id, title, body, delaySeconds);
        }
    }

    @UsedByGodot
    public void cancel_all() {
        Context context = getActivity();
        if (context != null) {
            ReminderScheduler.cancelAll(context);
        }
    }

    private static boolean needsRuntimePermission(Context context) {
        return Build.VERSION.SDK_INT >= 33
                && context.checkSelfPermission("android.permission.POST_NOTIFICATIONS")
                        != PackageManager.PERMISSION_GRANTED;
    }

    private static void markPermissionRequested(Context context) {
        context.getSharedPreferences(PERMISSION_PREFS, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(KEY_REQUESTED, true)
                .apply();
    }

    private static void openNotificationSettings(Activity activity) {
        Intent intent;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            intent = new Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, activity.getPackageName())
                    .putExtra(Settings.EXTRA_CHANNEL_ID, ReminderReceiver.CHANNEL_ID);
        } else {
            intent = applicationDetailsIntent(activity);
        }
        try {
            activity.startActivity(intent);
        } catch (RuntimeException ignored) {
            try {
                activity.startActivity(applicationDetailsIntent(activity));
            } catch (RuntimeException ignoredAgain) {
                // Algunos fabricantes eliminan incluso esta pantalla genérica.
            }
        }
    }

    private static void openAppNotificationSettings(Activity activity) {
        Intent intent = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O
                ? new Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, activity.getPackageName())
                : applicationDetailsIntent(activity);
        try {
            activity.startActivity(intent);
        } catch (RuntimeException ignored) {
            openNotificationSettings(activity);
        }
    }

    private static Intent applicationDetailsIntent(Context context) {
        return new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.parse("package:" + context.getPackageName()));
    }
}
