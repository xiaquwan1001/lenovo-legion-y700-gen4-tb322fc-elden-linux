package org.example.dismissprobe;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.widget.TextView;

// Compile only against the observed ATL copy. No APK calls to dismiss() or cancel().
public final class Probe extends Activity {
    private final Handler main = new Handler(Looper.getMainLooper());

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
            AlertDialog.Builder builder = new AlertDialog.Builder(Probe.this)
                .setMessage("callback test");
            if (which != 0)
                builder.setPositiveButton("OK", this).setNegativeButton("Cancel", this);
            dialog = builder.setOnDismissListener(this).create();
            dialog.trace383("show " + which);
            dialog.show();
            main.postDelayed(new Runnable() {
                @Override public void run() {
                    dialog.trace383("act " + which + " visible=" + dialog.isShowing());
                    if (which == 0) {
                        // This ATL revision calls nativeClose directly from hide().
                        dialog.hide();
                        dialog.trace383("hidden");
                    } else {
                        boolean ok = dialog.getButton(which).performClick();
                        dialog.trace383("returned=" + ok);
                    }
                    main.postDelayed(new Runnable() {
                        @Override public void run() {
                            dialog.trace383("counts " + clicks + " " + dismisses
                                + " visible=" + dialog.isShowing());
                            if (which == DialogInterface.BUTTON_POSITIVE)
                                main.post(new Arm(DialogInterface.BUTTON_NEGATIVE));
                            else if (which == DialogInterface.BUTTON_NEGATIVE)
                                main.post(new Arm(0));
                            else dialog.trace383("end");
                        }
                    }, 1500);
                }
            }, 500);
        }

        @Override public void onClick(DialogInterface d, int button) {
            clicks++;
            dialog.trace383("click " + button + " same=" + (d == dialog));
        }

        @Override public void onDismiss(DialogInterface d) {
            dialog.trace383("callback " + (++dismisses) + " same=" + (d == dialog));
        }
    }
}
