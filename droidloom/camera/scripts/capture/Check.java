// Camera2 smoke test. Only report metadata; never persist or return pixels.
package org.elden.webcamcheck;

import android.app.Activity;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.ImageFormat;
import android.graphics.SurfaceTexture;
import android.hardware.camera2.*;
import android.media.Image;
import android.media.ImageReader;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.view.Surface;
import android.view.TextureView;
import android.view.WindowManager;
import java.nio.ByteBuffer;
import java.util.Arrays;

public final class Check extends Activity implements TextureView.SurfaceTextureListener {
    private static final String TAG = "EldenCamCheck";
    private static final int W = 640, H = 480, FRAMES = 10;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private String run, lens;
    private CameraDevice device;
    private CameraCaptureSession session;
    private Surface preview;
    private ImageReader jpeg;
    private int updates;
    private long last;
    private boolean done;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        run = getIntent().getStringExtra("run");
        lens = getIntent().getStringExtra("lens");
        if (run == null || !run.matches("[a-zA-Z0-9_]+") ||
                !("Back".equals(lens) || "Front".equals(lens))) {
            finish();
            return;
        }
        TextureView view = new TextureView(this);
        view.setSurfaceTextureListener(this);
        setContentView(view);
        handler.postDelayed(() -> finishTest("FAIL timeout"), 20000);
    }

    private void finishTest(String result) {
        if (done) return;
        done = true;
        handler.removeCallbacksAndMessages(null);
        if (session != null) session.close();
        if (device != null) device.close();
        if (jpeg != null) jpeg.close();
        if (preview != null) preview.release();
        Log.i(TAG, run + " lens=" + lens + " updates=" + updates + " " + result);
        finishAndRemoveTask();
    }

    @Override public void onPause() {
        finishTest("FAIL paused");
        super.onPause();
    }

    @Override public void onSurfaceTextureAvailable(SurfaceTexture texture, int w, int h) {
        if (done) return;
        texture.setDefaultBufferSize(W, H);
        preview = new Surface(texture);
        jpeg = ImageReader.newInstance(W, H, ImageFormat.JPEG, 2);
        jpeg.setOnImageAvailableListener(this::decode, handler);
        CameraManager manager = getSystemService(CameraManager.class);
        int wanted = lens.equals("Back") ? CameraCharacteristics.LENS_FACING_BACK
                                         : CameraCharacteristics.LENS_FACING_FRONT;
        try {
            for (String id : manager.getCameraIdList()) {
                CameraCharacteristics c = manager.getCameraCharacteristics(id);
                if (!Integer.valueOf(wanted).equals(c.get(CameraCharacteristics.LENS_FACING))) continue;
                manager.openCamera(id, new CameraDevice.StateCallback() {
                    @Override public void onOpened(CameraDevice camera) {
                        if (done) { camera.close(); return; }
                        device = camera;
                        try {
                            camera.createCaptureSession(Arrays.asList(preview, jpeg.getSurface()),
                                    callbacks, handler);
                        } catch (Exception e) { fail("configure", e); }
                    }
                    @Override public void onDisconnected(CameraDevice camera) {
                        camera.close();
                        finishTest("FAIL disconnected");
                    }
                    @Override public void onError(CameraDevice camera, int error) {
                        camera.close();
                        finishTest("FAIL camera_error=" + error);
                    }
                }, handler);
                return;
            }
            finishTest("FAIL no_matching_lens");
        } catch (Exception e) { fail("open", e); }
    }

    private void fail(String step, Exception e) {
        finishTest("FAIL " + step + " " + e.getClass().getSimpleName());
    }

    private final CameraCaptureSession.StateCallback callbacks = new CameraCaptureSession.StateCallback() {
        @Override public void onConfigureFailed(CameraCaptureSession s) {
            finishTest("FAIL configure");
        }
        @Override public void onConfigured(CameraCaptureSession s) {
            if (done) { s.close(); return; }
            session = s;
            try {
                CaptureRequest.Builder b = device.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW);
                b.addTarget(preview);
                session.setRepeatingRequest(b.build(), null, handler);
            } catch (Exception e) { fail("preview", e); }
        }
    };

    @Override public void onSurfaceTextureUpdated(SurfaceTexture texture) {
        if (done || session == null || texture.getTimestamp() <= last) return;
        last = texture.getTimestamp();
        if (++updates != FRAMES) return;
        try {
            CaptureRequest.Builder b = device.createCaptureRequest(CameraDevice.TEMPLATE_STILL_CAPTURE);
            b.addTarget(jpeg.getSurface());
            session.capture(b.build(), new CameraCaptureSession.CaptureCallback() {
                @Override public void onCaptureFailed(CameraCaptureSession s, CaptureRequest r,
                                                       CaptureFailure failure) {
                    finishTest("FAIL still_reason=" + failure.getReason());
                }
            }, handler);
        } catch (Exception e) { fail("still", e); }
    }

    private void decode(ImageReader reader) {
        if (done) return;
        boolean valid;
        try (Image image = reader.acquireNextImage()) {
            ByteBuffer data = image.getPlanes()[0].getBuffer();
            byte[] bytes = new byte[data.remaining()];
            data.get(bytes);
            BitmapFactory.Options opts = new BitmapFactory.Options();
            Bitmap bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.length, opts);
            valid = bitmap != null && "image/jpeg".equals(opts.outMimeType)
                    && bitmap.getWidth() == W && bitmap.getHeight() == H;
            if (bitmap != null) bitmap.recycle();
        } catch (Exception e) { fail("decode", e); return; }
        finishTest(valid ? "PASS preview=" + W + "x" + H + " jpeg=" + W + "x" + H : "FAIL jpeg");
    }

    @Override public void onSurfaceTextureSizeChanged(SurfaceTexture t, int w, int h) {}
    @Override public boolean onSurfaceTextureDestroyed(SurfaceTexture t) {
        finishTest("FAIL surface_lost");
        return true;
    }
}
