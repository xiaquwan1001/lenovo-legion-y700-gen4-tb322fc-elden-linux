package org.example.dismissprobe;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.widget.TextView;

// Observe both callbacks from the app, without modifying the ATL jar.
public final class Probe extends Activity {
    private final Handler main = new Handler(Looper.getMainLooper());

    private static void mark(String s) {
        System.out.println("D383 " + s);
        System.out.flush();
    }

    @Override protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        setContentView(new TextView(this));
        main.postDelayed(new Arm(DialogInterface.BUTTON_POSITIVE), 500);
    }

    private final class Arm implements Runnable, DialogInterface.OnClickListener,
            DialogInterface.OnDismissListener {
        final int which;
        AlertDialog dialog;
        int clicks, dismisses;

        Arm(int which) { this.which = which; }

        @Override public void run() {
            dialog = new AlertDialog.Builder(Probe.this).setMessage("callback test")
                .setPositiveButton("OK", this).setNegativeButton("Cancel", this)
                .setOnDismissListener(this).create();
            dialog.show();
            main.postDelayed(new Runnable() {
                @Override public void run() {
                    mark(which + " perform");
                    boolean ok = dialog.getButton(which).performClick();
                    mark(which + " returned=" + ok);
                    main.postDelayed(new Runnable() {
                        @Override public void run() {
                            mark(which + " counts=" + clicks + "," + dismisses);
                            if (which == DialogInterface.BUTTON_POSITIVE)
                                main.post(new Arm(DialogInterface.BUTTON_NEGATIVE));
                            else mark("end");
                        }
                    }, 1500);
                }
            }, 500);
        }

        @Override public void onClick(DialogInterface d, int button) {
            clicks++;
            mark(which + " click=" + button + " same=" + (d == dialog));
        }

        @Override public void onDismiss(DialogInterface d) {
            dismisses++;
            mark(which + " dismiss=" + dismisses + " same=" + (d == dialog));
        }
    }
}
