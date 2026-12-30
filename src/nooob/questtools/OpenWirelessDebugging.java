package com.nooob.questtools;

import android.app.Activity;
import android.content.ComponentName;
import android.content.Intent;
import android.content.pm.ActivityInfo;
import android.content.pm.ResolveInfo;
import android.net.Uri;
import android.os.Bundle;
import android.provider.Settings;
import android.widget.Toast;

/** Opens Android Developer options (Wireless debugging) on Quest, or system settings if unreachable, then closes. */
public class OpenWirelessDebugging extends Activity {
    private static final String SETTINGS = "com.android.settings";
    private static final String DISABLED = "com.android.settings.development.DevelopmentSettingsDisabledActivity";
    private static final int FLAGS = Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        // Tapping Build number sets this flag; without it, Developer options can't be used.
        boolean enabled = Settings.Global.getInt(getContentResolver(),
                Settings.Global.DEVELOPMENT_SETTINGS_ENABLED, 0) != 0;
        if (!enabled || (!start(highlightIntent()) && !start(tileIntent()))) {
            openSystemSettings();
        }
        finish();
    }

    // Fallback: App info for Android Settings. Its Open button leads to the hidden Android menu.
    private void openSystemSettings() {
        Intent info = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", SETTINGS, null)).addFlags(FLAGS);
        String message = "Tap Open, then About headset, then Build number 7 times.";
        try {
            startActivity(info);
        } catch (RuntimeException e) {
            message = "Couldn't open App info for Android Settings.";
        }
        Toast.makeText(this, message, Toast.LENGTH_LONG).show();
    }

    // Developer options, scrolled to the Wireless debugging entry.
    private static Intent highlightIntent() {
        Bundle args = new Bundle();
        args.putString(":settings:fragment_args_key", "toggle_adb_wireless");
        return new Intent("android.settings.APPLICATION_DEVELOPMENT_SETTINGS")
                .setPackage(SETTINGS)
                .putExtra(":settings:show_fragment_args", args)
                .addFlags(FLAGS);
    }

    // Long-press action of the Wireless debugging Quick Settings tile.
    private static Intent tileIntent() {
        return new Intent("android.service.quicksettings.action.QS_TILE_PREFERENCES")
                .setPackage(SETTINGS)
                .putExtra(Intent.EXTRA_COMPONENT_NAME,
                        new ComponentName(SETTINGS, SETTINGS + ".development.qstile.DevelopmentTiles$WirelessDebugging"))
                .addFlags(FLAGS);
    }

    // Start only if the intent resolves to the exported Developer options dashboard.
    private boolean start(Intent intent) {
        ResolveInfo ri = getPackageManager().resolveActivity(intent, 0);
        ActivityInfo ai = ri == null ? null : ri.activityInfo;
        if (ai == null || !SETTINGS.equals(ai.packageName) || !ai.exported || DISABLED.equals(ai.name)) return false;
        try {
            startActivity(intent);
            return true;
        } catch (RuntimeException e) {
            return false;
        }
    }
}
