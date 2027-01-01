package lk.diyaalert.play_version;

import android.content.Context;
import androidx.annotation.NonNull;
import com.google.android.play.core.appupdate.AppUpdateManagerFactory;
import com.google.android.play.core.install.model.UpdateAvailability;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/** Asks Google Play for a newer version. Needs no screen, so the background check can use it. */
public class PlayVersionPlugin implements FlutterPlugin, MethodChannel.MethodCallHandler {
    private MethodChannel channel;
    private Context context;

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        context = binding.getApplicationContext();
        channel = new MethodChannel(binding.getBinaryMessenger(), "lk.diyaalert/play_version");
        channel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        channel.setMethodCallHandler(null);
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        if (!call.method.equals("newer")) {
            result.notImplemented();
            return;
        }
        AppUpdateManagerFactory.create(context).getAppUpdateInfo()
            .addOnSuccessListener(info -> result.success(
                info.updateAvailability() == UpdateAvailability.UPDATE_AVAILABLE ? info.availableVersionCode() : 0))
            .addOnFailureListener(e -> result.error("PLAY", e.getMessage(), null));
    }
}
