package com.cepheus.askdshgo;

import android.animation.ValueAnimator;
import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.os.Build;
import android.os.Bundle;
import android.text.TextUtils;
import android.view.KeyEvent;
import android.view.View;
import android.view.WindowInsets;
import android.view.animation.AccelerateDecelerateInterpolator;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputMethodManager;
import android.widget.EditText;
import android.widget.ImageView;
import android.widget.TextView;
import android.widget.Toast;

public class AskActivity extends Activity {
    private static final String DSH_PACKAGE = "io.github.ccch1mneyyy.dsh_app";
    private EditText input;
    private ValueAnimator pulse;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_ask);

        input = findViewById(R.id.ask_input);
        ImageView orb = findViewById(R.id.orb);
        TextView send = findViewById(R.id.send_button);
        View root = findViewById(R.id.root);

        if (Build.VERSION.SDK_INT >= 30) {
            root.setOnApplyWindowInsetsListener(new View.OnApplyWindowInsetsListener() {
                @Override
                public WindowInsets onApplyWindowInsets(View v, WindowInsets insets) {
                    int ime = insets.getInsets(WindowInsets.Type.ime()).bottom;
                    v.setPadding(0, 0, 0, ime);
                    return insets;
                }
            });
        }

        root.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                finish();
            }
        });
        send.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                submit();
            }
        });
        input.setOnEditorActionListener(new TextView.OnEditorActionListener() {
            @Override
            public boolean onEditorAction(TextView v, int actionId, KeyEvent event) {
                if (actionId == EditorInfo.IME_ACTION_SEND
                        || actionId == EditorInfo.IME_ACTION_DONE
                        || (event != null && event.getKeyCode() == KeyEvent.KEYCODE_ENTER
                        && event.getAction() == KeyEvent.ACTION_DOWN)) {
                    submit();
                    return true;
                }
                return false;
            }
        });

        pulse = ValueAnimator.ofFloat(0.88f, 1.08f);
        pulse.setDuration(1500);
        pulse.setRepeatMode(ValueAnimator.REVERSE);
        pulse.setRepeatCount(ValueAnimator.INFINITE);
        pulse.setInterpolator(new AccelerateDecelerateInterpolator());
        pulse.addUpdateListener(new ValueAnimator.AnimatorUpdateListener() {
            @Override
            public void onAnimationUpdate(ValueAnimator anim) {
                float value = (float) anim.getAnimatedValue();
                orb.setScaleX(value);
                orb.setScaleY(value);
                orb.setAlpha(0.82f + (value - 0.88f) * 1.1f);
            }
        });
        pulse.start();

        input.postDelayed(new Runnable() {
            @Override
            public void run() {
                input.requestFocus();
                InputMethodManager imm = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
                if (imm != null) {
                    imm.showSoftInput(input, InputMethodManager.SHOW_IMPLICIT);
                }
            }
        }, 260);

    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        if (input != null) {
            input.requestFocus();
        }
    }

    @Override
    protected void onDestroy() {
        if (pulse != null) {
            pulse.cancel();
        }
        super.onDestroy();
    }

    private void submit() {
        String text = input.getText().toString().trim();
        if (TextUtils.isEmpty(text)) {
            return;
        }
        Intent send = new Intent(Intent.ACTION_SEND);
        send.setType("text/plain");
        send.putExtra(Intent.EXTRA_TEXT, text);
        send.setPackage(DSH_PACKAGE);
        send.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        try {
            startActivity(send);
            finish();
        } catch (ActivityNotFoundException e) {
            Toast.makeText(this, "未找到 DSH Go", Toast.LENGTH_SHORT).show();
        }
    }
}
