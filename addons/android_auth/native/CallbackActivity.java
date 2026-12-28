package dev.ligtas.safetyfirst.auth;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import java.util.concurrent.atomic.AtomicReference;

public final class CallbackActivity extends Activity {
    private static final AtomicReference<String> callback = new AtomicReference<>("");

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        Uri uri = getIntent().getData();
        if (uri != null && "https".equals(uri.getScheme())
                && ClientSettings.HOST.equals(uri.getAuthority())
                && ClientSettings.CALLBACK_PATH.equals(uri.getPath())) {
            callback.set(uri.toString());
            Intent launch = getPackageManager().getLaunchIntentForPackage(getPackageName());
            if (launch != null) {
                launch.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
                startActivity(launch);
            }
        }
        finish();
    }

    public static String configuration() {
        return new String(android.util.Base64.decode(ClientSettings.ENCODED, android.util.Base64.DEFAULT),
                java.nio.charset.StandardCharsets.UTF_8);
    }

    public static String takeCallback() { return callback.getAndSet(""); }
}
