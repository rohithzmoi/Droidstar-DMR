package DroidStar;

import android.content.Context;
import android.content.Intent;

public class SstvCameraBridge {
    // Von C++ per QJniObject::callStaticMethod aufgerufen
    public static void startCapture(Context context, String outputPath) {
        System.out.println("SSTV: SstvCameraBridge.startCapture() -> " + outputPath);
        Intent intent = new Intent(context, SstvCameraActivity.class);
        intent.putExtra("outputPath", outputPath);
        context.startActivity(intent);
    }

    // Ergebnis zurueck nach C++ (JNI-Rueckruf)
    public static native void sstvCaptureFinished(String path);
}