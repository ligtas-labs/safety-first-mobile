package dev.ligtas.safetyfirst.auth;

import android.app.Activity;
import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import java.security.KeyStore;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import java.nio.charset.StandardCharsets;

public final class SessionStorage {
    private static final String ALIAS = "safetyfirst.session.v1";
    private static final String TRANSFORM = "AES/GCM/NoPadding";

    private static SharedPreferences prefs(Activity activity) {
        return activity.getSharedPreferences(ALIAS, Context.MODE_PRIVATE);
    }

    private static SecretKey key() throws Exception {
        KeyStore store = KeyStore.getInstance("AndroidKeyStore");
        store.load(null);
        if (store.containsAlias(ALIAS)) return (SecretKey) store.getKey(ALIAS, null);
        KeyGenerator gen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
        gen.init(new KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
        return gen.generateKey();
    }

    public static synchronized boolean save(Activity activity, String session) {
        try {
            Cipher cipher = Cipher.getInstance(TRANSFORM);
            cipher.init(Cipher.ENCRYPT_MODE, key());
            String iv = Base64.encodeToString(cipher.getIV(), Base64.NO_WRAP);
            String data = Base64.encodeToString(cipher.doFinal(session.getBytes(StandardCharsets.UTF_8)), Base64.NO_WRAP);
            return prefs(activity).edit().putString("iv", iv).putString("data", data).commit();
        } catch (Exception e) { return false; }
    }

    public static synchronized String load(Activity activity) {
        try {
            SharedPreferences prefs = prefs(activity);
            if (!prefs.contains("data")) return "";
            Cipher cipher = Cipher.getInstance(TRANSFORM);
            byte[] iv = Base64.decode(prefs.getString("iv", ""), Base64.NO_WRAP);
            cipher.init(Cipher.DECRYPT_MODE, key(), new GCMParameterSpec(128, iv));
            byte[] data = Base64.decode(prefs.getString("data", ""), Base64.NO_WRAP);
            return new String(cipher.doFinal(data), StandardCharsets.UTF_8);
        } catch (Exception e) { return ""; }
    }

    public static synchronized boolean clear(Activity activity) {
        return prefs(activity).edit().clear().commit();
    }
}
