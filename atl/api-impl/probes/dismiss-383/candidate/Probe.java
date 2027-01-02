package org.example.dismissprobe;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.widget.TextView;

// Same APK for both uninstrumented jars. T383 ids and sequences belong to the app.
public final class Probe extends Activity {
    private final Handler main = new Handler(Looper.getMainLooper());
    private int nextId;

    @Override protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        setContentView(new TextView(this));
        main.postDelayed(() -> new Arm(DialogInterface.BUTTON_POSITIVE).show(false), 500);
    }

    private final class Arm implements DialogInterface.OnClickListener,
            DialogInterface.OnDismissListener {
        final int id = ++nextId;
        final int which;
        final AlertDialog dialog;
        int seq, clicks, dismisses;

        Arm(int which) {
            this.which = which;
            AlertDialog.Builder builder = new AlertDialog.Builder(Probe.this)
                .setMessage("callback test");
            if (which != 0)
                builder.setPositiveButton("OK", this).setNegativeButton("Cancel", this);
            dialog = builder.setOnDismissListener(this).create();
        }

        void mark(String event) {
            if (Thread.currentThread() != Looper.getMainLooper().getThread())
                event = "off-main " + event;
            System.out.println("T383 " + id + " " + (++seq) + " " + event);
            System.out.flush();
        }

        void show(boolean again) {
            mark((again ? "reshow" : "show " + which) + " visible=" + dialog.isShowing());
            dialog.show();
            main.postDelayed(() -> {
                mark("act " + (again ? "dismiss" : which) + " visible=" + dialog.isShowing());
                if (again) {
                    dialog.dismiss();
                    mark("dismiss-return");
                } else if (which == 0) {
                    dialog.hide();
                    mark("hide-return");
                } else {
                    boolean ok = dialog.getButton(which).performClick();
                    mark("returned=" + ok);
                }
                main.postDelayed(() -> finishArm(again), 1500);
            }, 500);
        }

        void finishArm(boolean again) {
            mark("counts " + clicks + " " + dismisses + " visible=" + dialog.isShowing());
            if (again)
                new Arm(DialogInterface.BUTTON_NEGATIVE).show(false);
            else if (which == DialogInterface.BUTTON_POSITIVE)
                show(true); // Keep the same dialog, listeners, sequence and cumulative counts.
            else if (which == DialogInterface.BUTTON_NEGATIVE)
                new Arm(0).show(false);
            else
                mark("end");
        }

        @Override public void onClick(DialogInterface d, int button) {
            clicks++;
            mark("click " + button + " same=" + (d == dialog));
        }

        @Override public void onDismiss(DialogInterface d) {
            mark("callback " + (++dismisses) + " same=" + (d == dialog));
        }
    }
}
