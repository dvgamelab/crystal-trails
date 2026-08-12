package com.crystaltrails.reminders;

import android.app.AlarmManager;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import android.os.SystemClock;

/** Programa, persiste y cancela las alarmas locales del juego. */
final class ReminderScheduler {

    static final int MAX_IDS = 8;

    private static final String PREFS = "crystal_trails_reminder_schedules";
    private static final String ACTION_FIRE = "com.crystaltrails.reminders.FIRE";

    private ReminderScheduler() {}

    static void schedule(
            Context context, int id, String title, String body, int delaySeconds) {
        if (id < 1 || id > MAX_IDS || title == null || body == null || delaySeconds <= 0) {
            return;
        }
        long dueWallTime = System.currentTimeMillis() + (long) delaySeconds * 1000L;
        SharedPreferences.Editor editor = preferences(context).edit();
        editor.putLong(key("due", id), dueWallTime);
        editor.putString(key("title", id), title);
        editor.putString(key("body", id), body);
        if (!editor.commit()) {
            return;
        }
        scheduleAt(context, id, title, body, dueWallTime);
    }

    static void rescheduleAll(Context context) {
        SharedPreferences preferences = preferences(context);
        long now = System.currentTimeMillis();
        int latestExpiredId = 0;
        long latestExpiredDue = Long.MIN_VALUE;
        for (int id = 1; id <= MAX_IDS; id++) {
            long due = preferences.getLong(key("due", id), 0L);
            String title = preferences.getString(key("title", id), null);
            String body = preferences.getString(key("body", id), null);
            if (due <= 0L || title == null || body == null) {
                clear(context, id);
                continue;
            }
            if (due <= now) {
                // Si vencieron varios mientras el móvil estaba apagado, solo interesa
                // el más reciente. Lanzar tres avisos juntos al arrancar sería spam.
                if (due > latestExpiredDue) {
                    if (latestExpiredId > 0) {
                        clear(context, latestExpiredId);
                    }
                    latestExpiredId = id;
                    latestExpiredDue = due;
                } else {
                    clear(context, id);
                }
                continue;
            }
            scheduleAt(context, id, title, body, due);
        }
        if (latestExpiredId > 0) {
            String title = preferences.getString(key("title", latestExpiredId), null);
            String body = preferences.getString(key("body", latestExpiredId), null);
            if (title != null && body != null) {
                scheduleAt(context, latestExpiredId, title, body, now + 1000L);
            }
        }
    }

    static void markDelivered(Context context, int id) {
        clear(context, id);
    }

    static void cancelAll(Context context) {
        AlarmManager alarms =
                (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        NotificationManager notifications =
                (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
        for (int id = 1; id <= MAX_IDS; id++) {
            if (alarms != null) {
                alarms.cancel(buildIntent(context, id, null, null));
            }
            if (notifications != null) {
                notifications.cancel(id);
            }
        }
        preferences(context).edit().clear().apply();
    }

    private static void scheduleAt(
            Context context, int id, String title, String body, long dueWallTime) {
        AlarmManager alarms =
                (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        if (alarms == null) {
            return;
        }
        long remaining = Math.max(1000L, dueWallTime - System.currentTimeMillis());
        long at = SystemClock.elapsedRealtime() + remaining;
        // Es inexacta: no pide SCHEDULE_EXACT_ALARM. Sí puede atravesar Doze y Android
        // conserva libertad para agruparla y reducir consumo.
        alarms.setAndAllowWhileIdle(
                AlarmManager.ELAPSED_REALTIME_WAKEUP,
                at,
                buildIntent(context, id, title, body));
    }

    private static PendingIntent buildIntent(
            Context context, int id, String title, String body) {
        Intent intent = new Intent(context, ReminderReceiver.class)
                .setAction(ACTION_FIRE)
                .putExtra(ReminderReceiver.EXTRA_ID, id);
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

    private static SharedPreferences preferences(Context context) {
        return context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    private static void clear(Context context, int id) {
        preferences(context).edit()
                .remove(key("due", id))
                .remove(key("title", id))
                .remove(key("body", id))
                .apply();
    }

    private static String key(String field, int id) {
        return field + "_" + id;
    }
}
