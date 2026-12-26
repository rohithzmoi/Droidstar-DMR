package DroidStar;

import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Size;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.camera.core.CameraSelector;
import androidx.camera.core.ImageCapture;
import androidx.camera.core.ImageCaptureException;
import androidx.camera.core.Preview;
import androidx.camera.lifecycle.ProcessCameraProvider;
import androidx.camera.view.PreviewView;
import androidx.camera.core.resolutionselector.ResolutionSelector;
import androidx.camera.core.resolutionselector.ResolutionStrategy;
import androidx.core.content.ContextCompat;
import androidx.lifecycle.Lifecycle;
import androidx.lifecycle.LifecycleOwner;
import androidx.lifecycle.LifecycleRegistry;

import com.google.common.util.concurrent.ListenableFuture;

import java.io.File;

public class SstvCameraActivity extends Activity {
    private PreviewView mPreviewView;
    private ImageCapture mImageCapture;
    private ProcessCameraProvider mProvider;
    private final SimpleLifecycle mLifecycle = new SimpleLifecycle();
    private String mOutputPath;
    private boolean mDone = false;
    private final Handler mHandler = new Handler(Looper.getMainLooper());

    // CameraX braucht einen LifecycleOwner; eine schlanke Eigenimplementierung
    // erspart appcompat und passt zu einer schlichten android.app.Activity.
    private static final class SimpleLifecycle implements LifecycleOwner {
        private final LifecycleRegistry mRegistry = new LifecycleRegistry(this);
        @Override @NonNull public Lifecycle getLifecycle() { return mRegistry; }
        void fire(Lifecycle.Event event) { mRegistry.handleLifecycleEvent(event); }
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        System.out.println("SSTV: SstvCameraActivity.onCreate()");
        mOutputPath = getIntent().getStringExtra("outputPath");

        mPreviewView = new PreviewView(this);
        mPreviewView.setBackgroundColor(Color.BLACK);
        TextView hint = new TextView(this);
        hint.setText("SSTV-Foto…");
        hint.setTextColor(Color.WHITE);
        FrameLayout root = new FrameLayout(this);
        root.addView(mPreviewView, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
                root.addView(hint, new FrameLayout.LayoutParams(
                                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT));
                        // [PC] Manueller Ausloeser ueber der Vorschau
                        Button shutter = new Button(this);
                        shutter.setText("Foto aufnehmen");
                        shutter.setOnClickListener(v -> {
                            // [PC] Ausloesung jetzt nur noch hier; vor gebundener Kamera ignorieren
                            if (mImageCapture != null) captureNow();
                        });
                        root.addView(shutter, new FrameLayout.LayoutParams(
                                FrameLayout.LayoutParams.WRAP_CONTENT, FrameLayout.LayoutParams.WRAP_CONTENT,
                                Gravity.BOTTOM | Gravity.CENTER_HORIZONTAL));
                        setContentView(root);

        if (checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
            System.out.println("SSTV: Kamera-Erlaubnis fehlt in der Activity");
            finishWithResult(null);
            return;
        }

        ListenableFuture<ProcessCameraProvider> future = ProcessCameraProvider.getInstance(this);
        future.addListener(() -> {
            try {
                mProvider = future.get();
                mLifecycle.fire(Lifecycle.Event.ON_CREATE);
                mLifecycle.fire(Lifecycle.Event.ON_START);
                mLifecycle.fire(Lifecycle.Event.ON_RESUME);

                Preview preview = new Preview.Builder().build();
                preview.setSurfaceProvider(mPreviewView.getSurfaceProvider());

                mImageCapture = new ImageCapture.Builder()
                                    .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY)
                                    // [PC] Aufloesung auf 1920x1440 (4:3) begrenzen
                                    .setResolutionSelector(new ResolutionSelector.Builder()
                                        .setResolutionStrategy(new ResolutionStrategy(
                                                new Size(1920, 1440),
                                                ResolutionStrategy.FALLBACK_RULE_CLOSEST_LOWER_THEN_HIGHER))
                                        .build())
                                    .build();

                mProvider.bindToLifecycle(mLifecycle,
                        CameraSelector.DEFAULT_BACK_CAMERA, preview, mImageCapture);
                System.out.println("SSTV: CameraX gebunden");

            } catch (Exception e) {
                System.out.println("SSTV: CameraX-Fehler: " + e.getMessage());
                finishWithResult(null);
            }
        }, ContextCompat.getMainExecutor(this));
    }

    @Override
    public void onBackPressed() {
        // [PC] Abbruch ohne Bild -> QML sauber benachrichtigen
        finishWithResult(null);
    }

    private void captureNow() {
        if (mDone || mImageCapture == null || mOutputPath == null) {
            finishWithResult(null);
            return;
        }
        ImageCapture.OutputFileOptions opts =
                new ImageCapture.OutputFileOptions.Builder(new File(mOutputPath)).build();
        mImageCapture.takePicture(opts, ContextCompat.getMainExecutor(this),
                new ImageCapture.OnImageSavedCallback() {
                    @Override
                    public void onImageSaved(@NonNull ImageCapture.OutputFileResults results) {
                        System.out.println("SSTV: onImageSaved -> " + mOutputPath);
                        finishWithResult(mOutputPath);
                    }
                    @Override
                    public void onError(@NonNull ImageCaptureException e) {
                        System.out.println("SSTV: onError: " + e.getMessage());
                        finishWithResult(null);
                    }
                });
    }

    private void finishWithResult(String path) {
        if (mDone) return;
        mDone = true;
        mHandler.removeCallbacksAndMessages(null);
        if (mProvider != null) {
            try { mProvider.unbindAll(); } catch (Exception ignored) {}
        }
        mLifecycle.fire(Lifecycle.Event.ON_PAUSE);
        mLifecycle.fire(Lifecycle.Event.ON_STOP);
        mLifecycle.fire(Lifecycle.Event.ON_DESTROY);
        System.out.println("SSTV: native Aufnahme fertig -> " + path);
        SstvCameraBridge.sstvCaptureFinished(path);
        finish();
    }
}
