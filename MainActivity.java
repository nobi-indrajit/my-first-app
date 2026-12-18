package com.scicalc.pro;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.os.Bundle;
import android.os.VibrationEffect;
import android.os.Vibrator;
import android.text.TextUtils;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.HapticFeedbackConstants;
import android.view.MenuItem;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.PopupMenu;
import android.widget.ScrollView;
import android.widget.Switch;
import android.widget.TextView;
import android.widget.Toast;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.Stack;

public class MainActivity extends Activity {

    private static final String PREFS_NAME = "SciCalcPrefs";
    private static final String KEY_THEME = "theme_mode"; // 0=Dark, 1=AMOLED, 2=Light
    private static final String KEY_VIBRATE = "vibrate";
    private static final String KEY_DEGREE = "degree_mode";
    private static final String KEY_PRECISION = "precision";
    private static final String KEY_HISTORY = "history_list";
    private static final String KEY_MEMORY = "memory_value";

    private SharedPreferences prefs;
    private Vibrator vibrator;

    private LinearLayout rootLayout;
    private LinearLayout headerLayout;
    private LinearLayout displayCard;
    private LinearLayout sciPanel;
    private LinearLayout keypadLayout;
    private TextView titleView;
    private TextView modeBadge;
    private TextView memBadge;
    private TextView exprView;
    private TextView resView;
    private TextView menuBtn;
    private TextView degBtn;
    private TextView sciToggleBtn;
    private HorizontalScrollView exprScroll;
    private HorizontalScrollView resScroll;

    private StringBuilder expression = new StringBuilder();
    private String lastResult = "0";
    private String lastAnswer = "0";
    private double memoryValue = 0.0;
    private boolean isDegree = true;
    private boolean isInv = false;
    private boolean isSciExpanded = true;
    private boolean isVibrate = true;
    private int themeMode = 0; // 0: Dark, 1: AMOLED, 2: Light
    private int precision = 10;
    private boolean justEvaluated = false;

    private List<String> history = new ArrayList<>();
    private List<Button> numButtons = new ArrayList<>();
    private List<Button> opButtons = new ArrayList<>();
    private List<Button> sciButtons = new ArrayList<>();
    private List<Button> funcButtons = new ArrayList<>();
    private Button eqButton;
    private Button invButton;
    private Button acButton;

    // Theme colors
    private int bgMain, bgCard, bgNum, bgOp, bgSci, bgFunc, bgAccent, bgClear;
    private int txtPrimary, txtSecondary, txtAccent, txtClear, txtOnAccent, badgeBg;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        prefs = getSharedPreferences(PREFS_NAME, MODE_PRIVATE);
        vibrator = (Vibrator) getSystemService(Context.VIBRATOR_SERVICE);

        loadPrefs();
        applyThemeColors();
        buildUI();
        updateSystemBars();
        updateDisplay();
    }

    private void loadPrefs() {
        themeMode = prefs.getInt(KEY_THEME, 0);
        isVibrate = prefs.getBoolean(KEY_VIBRATE, true);
        isDegree = prefs.getBoolean(KEY_DEGREE, true);
        precision = prefs.getInt(KEY_PRECISION, 10);
        try {
            memoryValue = Double.parseDouble(prefs.getString(KEY_MEMORY, "0"));
        } catch (Exception e) {
            memoryValue = 0.0;
        }
        String savedHistory = prefs.getString(KEY_HISTORY, "");
        history.clear();
        if (!savedHistory.isEmpty()) {
            String[] items = savedHistory.split("\\|\\|\\|");
            for (String s : items) {
                if (!s.trim().isEmpty()) history.add(s);
            }
        }
    }

    private void savePrefs() {
        StringBuilder hb = new StringBuilder();
        int start = Math.max(0, history.size() - 50);
        for (int i = start; i < history.size(); i++) {
            if (i > start) hb.append("|||");
            hb.append(history.get(i));
        }
        prefs.edit()
                .putInt(KEY_THEME, themeMode)
                .putBoolean(KEY_VIBRATE, isVibrate)
                .putBoolean(KEY_DEGREE, isDegree)
                .putInt(KEY_PRECISION, precision)
                .putString(KEY_MEMORY, String.valueOf(memoryValue))
                .putString(KEY_HISTORY, hb.toString())
                .apply();
    }

    private void applyThemeColors() {
        if (themeMode == 1) { // AMOLED Black
            bgMain = Color.parseColor("#000000");
            bgCard = Color.parseColor("#0D0F14");
            bgNum = Color.parseColor("#161922");
            bgOp = Color.parseColor("#1E2438");
            bgSci = Color.parseColor("#11141C");
            bgFunc = Color.parseColor("#1A1E2A");
            bgAccent = Color.parseColor("#00C896");
            bgClear = Color.parseColor("#2A161A");
            txtPrimary = Color.parseColor("#FFFFFF");
            txtSecondary = Color.parseColor("#9AA3B2");
            txtAccent = Color.parseColor("#00E5AD");
            txtClear = Color.parseColor("#FF5C72");
            txtOnAccent = Color.parseColor("#001A14");
            badgeBg = Color.parseColor("#1F2430");
        } else if (themeMode == 2) { // Clean Light
            bgMain = Color.parseColor("#F2F4F8");
            bgCard = Color.parseColor("#FFFFFF");
            bgNum = Color.parseColor("#FFFFFF");
            bgOp = Color.parseColor("#E3E8F8");
            bgSci = Color.parseColor("#E8ECF4");
            bgFunc = Color.parseColor("#DDE3EE");
            bgAccent = Color.parseColor("#3B5BDB");
            bgClear = Color.parseColor("#FFE3E3");
            txtPrimary = Color.parseColor("#1A1F2C");
            txtSecondary = Color.parseColor("#64748B");
            txtAccent = Color.parseColor("#3B5BDB");
            txtClear = Color.parseColor("#E03131");
            txtOnAccent = Color.parseColor("#FFFFFF");
            badgeBg = Color.parseColor("#E8ECF4");
        } else { // Modern Dark (Default)
            bgMain = Color.parseColor("#0F1218");
            bgCard = Color.parseColor("#171C26");
            bgNum = Color.parseColor("#1E2430");
            bgOp = Color.parseColor("#273147");
            bgSci = Color.parseColor("#191F2C");
            bgFunc = Color.parseColor("#232A38");
            bgAccent = Color.parseColor("#5C7CFA");
            bgClear = Color.parseColor("#331E26");
            txtPrimary = Color.parseColor("#F1F5F9");
            txtSecondary = Color.parseColor("#94A3B8");
            txtAccent = Color.parseColor("#748FFC");
            txtClear = Color.parseColor("#FF6B81");
            txtOnAccent = Color.parseColor("#FFFFFF");
            badgeBg = Color.parseColor("#252D3D");
        }
    }

    private void updateSystemBars() {
        Window window = getWindow();
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            window.addFlags(WindowManager.LayoutParams.FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS);
            window.setStatusBarColor(bgMain);
            window.setNavigationBarColor(bgMain);
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            View decor = window.getDecorView();
            int flags = decor.getSystemUiVisibility();
            if (themeMode == 2) {
                flags |= View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR;
            } else {
                flags &= ~View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR;
            }
            decor.setSystemUiVisibility(flags);
        }
    }

    private int dp(float v) {
        return Math.round(TypedValue.applyDimension(
                TypedValue.COMPLEX_UNIT_DIP, v, getResources().getDisplayMetrics()));
    }

    private GradientDrawable roundBg(int color, float radiusDp) {
        GradientDrawable gd = new GradientDrawable();
        gd.setColor(color);
        gd.setCornerRadius(dp(radiusDp));
        return gd;
    }

    private void vibrate() {
        if (!isVibrate) return;
        try {
            if (vibrator != null && vibrator.hasVibrator()) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrator.vibrate(VibrationEffect.createOneShot(18, VibrationEffect.DEFAULT_AMPLITUDE));
                } else {
                    vibrator.vibrate(18);
                }
            }
        } catch (Exception ignored) {}
    }

    private void buildUI() {
        numButtons.clear();
        opButtons.clear();
        sciButtons.clear();
        funcButtons.clear();

        rootLayout = new LinearLayout(this);
        rootLayout.setOrientation(LinearLayout.VERTICAL);
        rootLayout.setBackgroundColor(bgMain);
        rootLayout.setPadding(dp(12), dp(8), dp(12), dp(10));

        // 1. Header with badges + Three-dot menu
        headerLayout = new LinearLayout(this);
        headerLayout.setOrientation(LinearLayout.HORIZONTAL);
        headerLayout.setGravity(Gravity.CENTER_VERTICAL);
        headerLayout.setPadding(dp(4), dp(2), dp(2), dp(8));

        titleView = new TextView(this);
        titleView.setText("SciCalc Pro");
        titleView.setTextSize(TypedValue.COMPLEX_UNIT_SP, 18);
        titleView.setTypeface(null, Typeface.BOLD);
        titleView.setTextColor(txtPrimary);
        headerLayout.addView(titleView);

        View spacer = new View(this);
        headerLayout.addView(spacer, new LinearLayout.LayoutParams(0, 1, 1f));

        memBadge = makeBadge("M", false);
        memBadge.setVisibility(memoryValue != 0.0 ? View.VISIBLE : View.GONE);
        LinearLayout.LayoutParams mbLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        mbLp.setMargins(0, 0, dp(6), 0);
        headerLayout.addView(memBadge, mbLp);

        modeBadge = makeBadge(isDegree ? "DEG" : "RAD", true);
        modeBadge.setOnClickListener(v -> {
            vibrate();
            toggleDegRad();
        });
        LinearLayout.LayoutParams dbLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        dbLp.setMargins(0, 0, dp(8), 0);
        headerLayout.addView(modeBadge, dbLp);

        menuBtn = new TextView(this);
        menuBtn.setText("⋮");
        menuBtn.setTextSize(TypedValue.COMPLEX_UNIT_SP, 26);
        menuBtn.setTypeface(null, Typeface.BOLD);
        menuBtn.setTextColor(txtPrimary);
        menuBtn.setGravity(Gravity.CENTER);
        menuBtn.setPadding(dp(10), dp(2), dp(10), dp(2));
        menuBtn.setBackground(roundBg(badgeBg, 10));
        menuBtn.setOnClickListener(this::showThreeDotMenu);
        headerLayout.addView(menuBtn);

        rootLayout.addView(headerLayout, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));

        // 2. Display Card
        displayCard = new LinearLayout(this);
        displayCard.setOrientation(LinearLayout.VERTICAL);
        displayCard.setBackground(roundBg(bgCard, 20));
        displayCard.setPadding(dp(16), dp(14), dp(16), dp(14));
        displayCard.setGravity(Gravity.END | Gravity.BOTTOM);

        exprScroll = new HorizontalScrollView(this);
        exprScroll.setHorizontalScrollBarEnabled(false);
        exprView = new TextView(this);
        exprView.setTextSize(TypedValue.COMPLEX_UNIT_SP, 24);
        exprView.setTextColor(txtSecondary);
        exprView.setGravity(Gravity.END);
        exprView.setSingleLine(true);
        exprView.setHint("0");
        exprView.setHintTextColor(txtSecondary);
        exprScroll.addView(exprView);
        displayCard.addView(exprScroll, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));

        resScroll = new HorizontalScrollView(this);
        resScroll.setHorizontalScrollBarEnabled(false);
        resView = new TextView(this);
        resView.setTextSize(TypedValue.COMPLEX_UNIT_SP, 42);
        resView.setTypeface(null, Typeface.BOLD);
        resView.setTextColor(txtPrimary);
        resView.setGravity(Gravity.END);
        resView.setSingleLine(true);
        resView.setOnLongClickListener(v -> {
            copyToClipboard(resView.getText().toString());
            return true;
        });
        resScroll.addView(resView);
        LinearLayout.LayoutParams resLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        resLp.setMargins(0, dp(4), 0, 0);
        displayCard.addView(resScroll, resLp);

        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1.35f);
        cardLp.setMargins(0, 0, 0, dp(10));
        rootLayout.addView(displayCard, cardLp);

        // 3. Scientific Toggle Row + Quick Tools
        LinearLayout toolRow = new LinearLayout(this);
        toolRow.setOrientation(LinearLayout.HORIZONTAL);
        toolRow.setGravity(Gravity.CENTER_VERTICAL);
        toolRow.setPadding(dp(2), 0, dp(2), dp(6));

        sciToggleBtn = makeSmallChip(isSciExpanded ? "Scientific ▲" : "Scientific ▼");
        sciToggleBtn.setOnClickListener(v -> {
            vibrate();
            isSciExpanded = !isSciExpanded;
            sciPanel.setVisibility(isSciExpanded ? View.VISIBLE : View.GONE);
            sciToggleBtn.setText(isSciExpanded ? "Scientific ▲" : "Scientific ▼");
        });
        toolRow.addView(sciToggleBtn);

        TextView histChip = makeSmallChip("History");
        histChip.setOnClickListener(v -> {
            vibrate();
            showHistoryDialog();
        });
        LinearLayout.LayoutParams hLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        hLp.setMargins(dp(8), 0, 0, 0);
        toolRow.addView(histChip, hLp);

        TextView copyChip = makeSmallChip("Copy");
        copyChip.setOnClickListener(v -> {
            vibrate();
            copyToClipboard(resView.getText().toString());
        });
        LinearLayout.LayoutParams cLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cLp.setMargins(dp(8), 0, 0, 0);
        toolRow.addView(copyChip, cLp);

        View tSpacer = new View(this);
        toolRow.addView(tSpacer, new LinearLayout.LayoutParams(0, 1, 1f));

        degBtn = makeSmallChip(isDegree ? "DEG" : "RAD");
        degBtn.setTextColor(txtAccent);
        degBtn.setOnClickListener(v -> {
            vibrate();
            toggleDegRad();
        });
        toolRow.addView(degBtn);

        rootLayout.addView(toolRow, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));

        // 4. Scientific Panel (3 rows x 5 buttons)
        sciPanel = new LinearLayout(this);
        sciPanel.setOrientation(LinearLayout.VERTICAL);
        sciPanel.setVisibility(isSciExpanded ? View.VISIBLE : View.GONE);

        String[][] sciRows = {
                {"INV", "sin", "cos", "tan", "ln"},
                {"log", "√", "x²", "xʸ", "π"},
                {"e", "!", "(", ")", "MC/M+"}
        };
        for (int r = 0; r < sciRows.length; r++) {
            LinearLayout row = new LinearLayout(this);
            row.setOrientation(LinearLayout.HORIZONTAL);
            for (int c = 0; c < sciRows[r].length; c++) {
                String label = sciRows[r][c];
                if (label.equals("MC/M+")) label = "M+";
                Button b = makeButton(label, bgSci, txtSecondary, 14, 12);
                if (label.equals("INV")) {
                    invButton = b;
                }
                sciButtons.add(b);
                final String finalLabel = label;
                b.setOnClickListener(v -> onSciClick(finalLabel));
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                        0, ViewGroup.LayoutParams.MATCH_PARENT, 1f);
                lp.setMargins(dp(3), dp(3), dp(3), dp(3));
                row.addView(b, lp);
            }
            LinearLayout.LayoutParams rowLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f);
            sciPanel.addView(row, rowLp);
        }

        // Extra Memory Row
        LinearLayout memRow = new LinearLayout(this);
        memRow.setOrientation(LinearLayout.HORIZONTAL);
        String[] memLabels = {"MC", "MR", "M-", "Ans", "%"};
        for (String label : memLabels) {
            Button b = makeButton(label, bgSci, txtAccent, 13, 12);
            sciButtons.add(b);
            b.setOnClickListener(v -> onSciClick(label));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.MATCH_PARENT, 1f);
            lp.setMargins(dp(3), dp(3), dp(3), dp(3));
            memRow.addView(b, lp);
        }
        sciPanel.addView(memRow, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 0.9f));

        rootLayout.addView(sciPanel, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1.55f));

        // 5. Main Keypad (5 rows x 4 buttons)
        keypadLayout = new LinearLayout(this);
        keypadLayout.setOrientation(LinearLayout.VERTICAL);

        String[][] mainRows = {
                {"AC", "⌫", "1/x", "÷"},
                {"7", "8", "9", "×"},
                {"4", "5", "6", "−"},
                {"1", "2", "3", "+"},
                {"±", "0", ".", "="}
        };

        for (int r = 0; r < mainRows.length; r++) {
            LinearLayout row = new LinearLayout(this);
            row.setOrientation(LinearLayout.HORIZONTAL);
            for (int c = 0; c < mainRows[r].length; c++) {
                String label = mainRows[r][c];
                Button b;
                if (label.equals("AC")) {
                    b = makeButton(label, bgClear, txtClear, 18, 16);
                    acButton = b;
                } else if (label.equals("=")) {
                    b = makeButton(label, bgAccent, txtOnAccent, 24, 16);
                    eqButton = b;
                } else if (label.equals("÷") || label.equals("×") || label.equals("−") || label.equals("+")) {
                    b = makeButton(label, bgOp, txtAccent, 24, 16);
                    opButtons.add(b);
                } else if (label.equals("⌫") || label.equals("1/x")) {
                    b = makeButton(label, bgFunc, txtPrimary, 17, 16);
                    funcButtons.add(b);
                } else {
                    b = makeButton(label, bgNum, txtPrimary, 21, 16);
                    numButtons.add(b);
                }
                final String finalLabel = label;
                b.setOnClickListener(v -> onMainClick(finalLabel));
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                        0, ViewGroup.LayoutParams.MATCH_PARENT, 1f);
                lp.setMargins(dp(4), dp(4), dp(4), dp(4));
                row.addView(b, lp);
            }
            keypadLayout.addView(row, new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));
        }

        LinearLayout.LayoutParams padLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 2.5f);
        padLp.setMargins(0, dp(4), 0, 0);
        rootLayout.addView(keypadLayout, padLp);

        setContentView(rootLayout);
        updateInvLabels();
    }

    private TextView makeBadge(String text, boolean accent) {
        TextView tv = new TextView(this);
        tv.setText(text);
        tv.setTextSize(TypedValue.COMPLEX_UNIT_SP, 11);
        tv.setTypeface(null, Typeface.BOLD);
        tv.setTextColor(accent ? txtAccent : txtSecondary);
        tv.setBackground(roundBg(badgeBg, 8));
        tv.setPadding(dp(8), dp(4), dp(8), dp(4));
        return tv;
    }

    private TextView makeSmallChip(String text) {
        TextView tv = new TextView(this);
        tv.setText(text);
        tv.setTextSize(TypedValue.COMPLEX_UNIT_SP, 12);
        tv.setTypeface(null, Typeface.BOLD);
        tv.setTextColor(txtSecondary);
        tv.setBackground(roundBg(badgeBg, 10));
        tv.setPadding(dp(10), dp(5), dp(10), dp(5));
        return tv;
    }

    private Button makeButton(String text, int bgColor, int textColor, float sp, float radiusDp) {
        Button b = new Button(this);
        b.setText(text);
        b.setAllCaps(false);
        b.setTextSize(TypedValue.COMPLEX_UNIT_SP, sp);
        b.setTypeface(null, Typeface.BOLD);
        b.setTextColor(textColor);
        b.setBackground(roundBg(bgColor, radiusDp));
        b.setPadding(0, 0, 0, 0);
        b.setStateListAnimator(null);
        return b;
    }

    private void showThreeDotMenu(View anchor) {
        vibrate();
        PopupMenu popup = new PopupMenu(this, anchor);
        popup.getMenu().add(0, 1, 0, "History (হিস্ট্রি)");
        popup.getMenu().add(0, 2, 1, "Settings (সেটিংস)");
        popup.getMenu().add(0, 3, 2, "Theme (থিম পরিবর্তন)");
        popup.getMenu().add(0, 4, 3, "Copy Result (কপি)");
        popup.getMenu().add(0, 5, 4, "About (অ্যাপ সম্পর্কে)");
        popup.setOnMenuItemClickListener(item -> {
            switch (item.getItemId()) {
                case 1:
                    showHistoryDialog();
                    return true;
                case 2:
                    showSettingsDialog();
                    return true;
                case 3:
                    showThemeDialog();
                    return true;
                case 4:
                    copyToClipboard(resView.getText().toString());
                    return true;
                case 5:
                    showAboutDialog();
                    return true;
            }
            return false;
        });
        popup.show();
    }

    private void showSettingsDialog() {
        LinearLayout layout = new LinearLayout(this);
        layout.setOrientation(LinearLayout.VERTICAL);
        layout.setPadding(dp(20), dp(16), dp(20), dp(8));

        Switch vibSwitch = new Switch(this);
        vibSwitch.setText("Button Vibration (ভাইব্রেশন)");
        vibSwitch.setChecked(isVibrate);
        vibSwitch.setPadding(0, dp(8), 0, dp(12));
        vibSwitch.setOnCheckedChangeListener((buttonView, isChecked) -> {
            isVibrate = isChecked;
            savePrefs();
        });
        layout.addView(vibSwitch);

        Switch degSwitch = new Switch(this);
        degSwitch.setText("Degree Mode (ডিগ্রি / রেডিয়ান)");
        degSwitch.setChecked(isDegree);
        degSwitch.setPadding(0, dp(8), 0, dp(12));
        degSwitch.setOnCheckedChangeListener((buttonView, isChecked) -> {
            isDegree = isChecked;
            modeBadge.setText(isDegree ? "DEG" : "RAD");
            degBtn.setText(isDegree ? "DEG" : "RAD");
            savePrefs();
            updateDisplay();
        });
        layout.addView(degSwitch);

        TextView precLabel = new TextView(this);
        precLabel.setText("Decimal Precision: " + precision + " digits");
        precLabel.setTextSize(TypedValue.COMPLEX_UNIT_SP, 15);
        precLabel.setPadding(0, dp(8), 0, dp(8));
        layout.addView(precLabel);

        Button precBtn = new Button(this);
        precBtn.setText("Change Precision (4 / 6 / 8 / 10 / 12)");
        precBtn.setAllCaps(false);
        precBtn.setOnClickListener(v -> {
            final int[] opts = {4, 6, 8, 10, 12};
            String[] labels = {"4 digits", "6 digits", "8 digits", "10 digits", "12 digits"};
            new AlertDialog.Builder(this)
                    .setTitle("Decimal Precision")
                    .setItems(labels, (d, which) -> {
                        precision = opts[which];
                        precLabel.setText("Decimal Precision: " + precision + " digits");
                        savePrefs();
                        updateDisplay();
                    })
                    .show();
        });
        layout.addView(precBtn);

        new AlertDialog.Builder(this)
                .setTitle("Settings (সেটিংস)")
                .setView(layout)
                .setPositiveButton("Done", null)
                .setNeutralButton("Clear History", (d, w) -> {
                    history.clear();
                    savePrefs();
                    Toast.makeText(this, "History cleared", Toast.LENGTH_SHORT).show();
                })
                .show();
    }

    private void showThemeDialog() {
        String[] themes = {"Modern Dark", "AMOLED Black", "Clean Light"};
        new AlertDialog.Builder(this)
                .setTitle("Select Theme")
                .setSingleChoiceItems(themes, themeMode, (dialog, which) -> {
                    themeMode = which;
                    savePrefs();
                    applyThemeColors();
                    buildUI();
                    updateSystemBars();
                    updateDisplay();
                    dialog.dismiss();
                })
                .setNegativeButton("Cancel", null)
                .show();
    }

    private void showHistoryDialog() {
        if (history.isEmpty()) {
            new AlertDialog.Builder(this)
                    .setTitle("Calculation History")
                    .setMessage("এখনো কোনো হিসাব নেই।")
                    .setPositiveButton("OK", null)
                    .show();
            return;
        }
        String[] arr = new String[history.size()];
        for (int i = 0; i < history.size(); i++) {
            arr[i] = history.get(history.size() - 1 - i);
        }
        new AlertDialog.Builder(this)
                .setTitle("History (ট্যাপ করে ব্যবহার করুন)")
                .setItems(arr, (dialog, which) -> {
                    String item = arr[which];
                    String[] parts = item.split(" = ");
                    if (parts.length == 2) {
                        expression = new StringBuilder(parts[1]);
                        justEvaluated = false;
                        updateDisplay();
                    }
                })
                .setNegativeButton("Close", null)
                .setNeutralButton("Clear All", (d, w) -> {
                    history.clear();
                    savePrefs();
                    Toast.makeText(this, "History cleared", Toast.LENGTH_SHORT).show();
                })
                .show();
    }

    private void showAboutDialog() {
        new AlertDialog.Builder(this)
                .setTitle("SciCalc Pro v1.0")
                .setMessage("একটি আধুনিক ও সম্পূর্ণ সায়েন্টিফিক ক্যালকুলেটর অ্যাপ।\n\n"
                        + "ফিচারসমূহ:\n"
                        + "• Trigonometry (sin, cos, tan, asin, acos, atan)\n"
                        + "• Log, ln, e^x, 10^x, √, x², x³, xʸ, Factorial (!)\n"
                        + "• Memory (MC, MR, M+, M-), Ans, %\n"
                        + "• History, Copy, Vibration, Precision Control\n"
                        + "• 3টি সুন্দর থিম (Dark, AMOLED, Light)")
                .setPositiveButton("OK", null)
                .show();
    }

    private void copyToClipboard(String text) {
        ClipboardManager cb = (ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE);
        if (cb != null) {
            cb.setPrimaryClip(ClipData.newPlainText("Result", text));
            Toast.makeText(this, "Copied: " + text, Toast.LENGTH_SHORT).show();
        }
    }

    private void toggleDegRad() {
        isDegree = !isDegree;
        modeBadge.setText(isDegree ? "DEG" : "RAD");
        degBtn.setText(isDegree ? "DEG" : "RAD");
        savePrefs();
        updateDisplay();
    }

    private void updateInvLabels() {
        if (invButton != null) {
            invButton.setBackground(roundBg(isInv ? bgAccent : bgSci, 12));
            invButton.setTextColor(isInv ? txtOnAccent : txtSecondary);
        }
        for (Button b : sciButtons) {
            String t = b.getText().toString();
            if (isInv) {
                if (t.equals("sin")) b.setText("sin⁻¹");
                else if (t.equals("cos")) b.setText("cos⁻¹");
                else if (t.equals("tan")) b.setText("tan⁻¹");
                else if (t.equals("ln")) b.setText("eˣ");
                else if (t.equals("log")) b.setText("10ˣ");
                else if (t.equals("x²")) b.setText("x³");
            } else {
                if (t.equals("sin⁻¹")) b.setText("sin");
                else if (t.equals("cos⁻¹")) b.setText("cos");
                else if (t.equals("tan⁻¹")) b.setText("tan");
                else if (t.equals("eˣ")) b.setText("ln");
                else if (t.equals("10ˣ")) b.setText("log");
                else if (t.equals("x³")) b.setText("x²");
            }
        }
    }

    private void onMainClick(String label) {
        vibrate();
        switch (label) {
            case "AC":
                expression.setLength(0);
                lastResult = "0";
                justEvaluated = false;
                break;
            case "⌫":
                if (expression.length() > 0) {
                    expression.deleteCharAt(expression.length() - 1);
                }
                justEvaluated = false;
                break;
            case "=":
                evaluateAndSave();
                return;
            case "±":
                if (expression.length() == 0) {
                    expression.append("-");
                } else if (expression.charAt(0) == '-') {
                    expression.deleteCharAt(0);
                } else {
                    expression.insert(0, "-");
                }
                justEvaluated = false;
                break;
            case "1/x":
                if (expression.length() > 0) {
                    expression.insert(0, "1/(").append(")");
                    evaluateAndSave();
                    return;
                }
                break;
            case "÷":
                appendOperator("÷");
                break;
            case "×":
                appendOperator("×");
                break;
            case "−":
                appendOperator("-");
                break;
            case "+":
                appendOperator("+");
                break;
            default:
                if (justEvaluated) {
                    expression.setLength(0);
                    justEvaluated = false;
                }
                expression.append(label);
                break;
        }
        updateDisplay();
    }

    private void onSciClick(String label) {
        vibrate();
        if (label.equals("INV")) {
            isInv = !isInv;
            updateInvLabels();
            return;
        }
        if (label.equals("MC")) {
            memoryValue = 0.0;
            memBadge.setVisibility(View.GONE);
            savePrefs();
            Toast.makeText(this, "Memory cleared", Toast.LENGTH_SHORT).show();
            return;
        }
        if (label.equals("MR")) {
            if (justEvaluated) { expression.setLength(0); justEvaluated = false; }
            expression.append(formatNumber(memoryValue));
            updateDisplay();
            return;
        }
        if (label.equals("M+") || label.equals("M-")) {
            try {
                double cur = Double.parseDouble(resView.getText().toString().replace(",", ""));
                memoryValue += label.equals("M+") ? cur : -cur;
                memBadge.setVisibility(memoryValue != 0.0 ? View.VISIBLE : View.GONE);
                savePrefs();
                Toast.makeText(this, "Memory: " + formatNumber(memoryValue), Toast.LENGTH_SHORT).show();
            } catch (Exception ignored) {}
            return;
        }
        if (label.equals("Ans")) {
            if (justEvaluated) { expression.setLength(0); justEvaluated = false; }
            expression.append(lastAnswer);
            updateDisplay();
            return;
        }

        if (justEvaluated && !(label.equals("x²") || label.equals("x³") || label.equals("xʸ") || label.equals("!") || label.equals("%"))) {
            expression.setLength(0);
            justEvaluated = false;
        } else if (justEvaluated) {
            justEvaluated = false;
        }

        switch (label) {
            case "sin": expression.append(isInv ? "asin(" : "sin("); break;
            case "cos": expression.append(isInv ? "acos(" : "cos("); break;
            case "tan": expression.append(isInv ? "atan(" : "tan("); break;
            case "sin⁻¹": expression.append("asin("); break;
            case "cos⁻¹": expression.append("acos("); break;
            case "tan⁻¹": expression.append("atan("); break;
            case "ln": expression.append(isInv ? "e^(" : "ln("); break;
            case "eˣ": expression.append("e^("); break;
            case "log": expression.append(isInv ? "10^(" : "log("); break;
            case "10ˣ": expression.append("10^("); break;
            case "√": expression.append("sqrt("); break;
            case "x²": expression.append(isInv ? "^3" : "^2"); break;
            case "x³": expression.append("^3"); break;
            case "xʸ": expression.append("^"); break;
            case "π": expression.append("π"); break;
            case "e": expression.append("e"); break;
            case "!": expression.append("!"); break;
            case "%": expression.append("%"); break;
            case "(": expression.append("("); break;
            case ")": expression.append(")"); break;
        }
        updateDisplay();
    }

    private void appendOperator(String op) {
        justEvaluated = false;
        if (expression.length() == 0) {
            if (!lastAnswer.equals("0") && !op.equals("-")) {
                expression.append(lastAnswer);
            } else if (!op.equals("-")) {
                return;
            }
        }
        char last = expression.length() > 0 ? expression.charAt(expression.length() - 1) : ' ';
        if ((last == '+' || last == '-' || last == '×' || last == '÷') && expression.length() > 1) {
            expression.setCharAt(expression.length() - 1, op.charAt(0));
        } else {
            expression.append(op);
        }
    }

    private void updateDisplay() {
        exprView.setText(expression.length() == 0 ? "" : expression.toString());
        exprScroll.post(() -> exprScroll.fullScroll(HorizontalScrollView.FOCUS_RIGHT));
        if (expression.length() == 0) {
            resView.setText("0");
            return;
        }
        try {
            double val = evaluate(expression.toString());
            if (Double.isNaN(val) || Double.isInfinite(val)) {
                resView.setText("Error");
            } else {
                resView.setText(formatNumber(val));
            }
        } catch (Exception e) {
            // Keep previous valid preview while typing
        }
        resScroll.post(() -> resScroll.fullScroll(HorizontalScrollView.FOCUS_RIGHT));
    }

    private void evaluateAndSave() {
        if (expression.length() == 0) return;
        try {
            String exprStr = expression.toString();
            double val = evaluate(exprStr);
            if (Double.isNaN(val) || Double.isInfinite(val)) {
                resView.setText("Error");
                return;
            }
            String formatted = formatNumber(val);
            history.add(exprStr + " = " + formatted);
            savePrefs();
            lastAnswer = formatted;
            lastResult = formatted;
            exprView.setText(exprStr + " =");
            resView.setText(formatted);
            expression = new StringBuilder(formatted);
            justEvaluated = true;
        } catch (Exception e) {
            resView.setText("Error");
        }
    }

    private String formatNumber(double value) {
        if (Math.abs(value) < 1e-12) return "0";
        if (value == (long) value && Math.abs(value) < 1e14) {
            return String.format(Locale.US, "%d", (long) value);
        }
        if (Math.abs(value) >= 1e12 || Math.abs(value) < 1e-7) {
            return String.format(Locale.US, "%.6E", value).replaceAll("\\.?0+E", "E");
        }
        try {
            BigDecimal bd = BigDecimal.valueOf(value).setScale(precision, RoundingMode.HALF_UP).stripTrailingZeros();
            return bd.toPlainString();
        } catch (Exception e) {
            return String.valueOf(value);
        }
    }

    // ---- Recursive Descent Math Parser ----
    private double evaluate(final String raw) {
        String s = raw.replace("×", "*")
                .replace("÷", "/")
                .replace("−", "-")
                .replace("π", String.valueOf(Math.PI));
        // Auto-close unmatched parentheses
        int open = 0, close = 0;
        for (int i = 0; i < s.length(); i++) {
            if (s.charAt(i) == '(') open++;
            else if (s.charAt(i) == ')') close++;
        }
        StringBuilder sb = new StringBuilder(s);
        while (close < open) {
            sb.append(')');
            close++;
        }
        final String str = sb.toString();

        return new Object() {
            int pos = -1, ch;

            void nextChar() {
                ch = (++pos < str.length()) ? str.charAt(pos) : -1;
            }

            boolean eat(int charToEat) {
                while (ch == ' ') nextChar();
                if (ch == charToEat) {
                    nextChar();
                    return true;
                }
                return false;
            }

            double parse() {
                nextChar();
                double x = parseExpression();
                if (pos < str.length()) throw new RuntimeException("Unexpected: " + (char) ch);
                return x;
            }

            double parseExpression() {
                double x = parseTerm();
                for (;;) {
                    if (eat('+')) x += parseTerm();
                    else if (eat('-')) x -= parseTerm();
                    else return x;
                }
            }

            double parseTerm() {
                double x = parseFactor();
                for (;;) {
                    if (eat('*')) x *= parseFactor();
                    else if (eat('/')) {
                        double d = parseFactor();
                        if (d == 0) return Double.NaN;
                        x /= d;
                    } else return x;
                }
            }

            double parseFactor() {
                if (eat('+')) return parseFactor();
                if (eat('-')) return -parseFactor();

                double x;
                int startPos = this.pos;
                if (eat('(')) {
                    x = parseExpression();
                    eat(')');
                } else if ((ch >= '0' && ch <= '9') || ch == '.') {
                    while ((ch >= '0' && ch <= '9') || ch == '.') nextChar();
                    x = Double.parseDouble(str.substring(startPos, this.pos));
                } else if (ch >= 'a' && ch <= 'z') {
                    while (ch >= 'a' && ch <= 'z') nextChar();
                    String func = str.substring(startPos, this.pos);
                    if (func.equals("e")) {
                        x = Math.E;
                    } else {
                        x = parseFactor();
                        if (func.equals("sqrt")) x = Math.sqrt(x);
                        else if (func.equals("sin")) x = Math.sin(isDegree ? Math.toRadians(x) : x);
                        else if (func.equals("cos")) x = Math.cos(isDegree ? Math.toRadians(x) : x);
                        else if (func.equals("tan")) x = Math.tan(isDegree ? Math.toRadians(x) : x);
                        else if (func.equals("asin")) x = isDegree ? Math.toDegrees(Math.asin(x)) : Math.asin(x);
                        else if (func.equals("acos")) x = isDegree ? Math.toDegrees(Math.acos(x)) : Math.acos(x);
                        else if (func.equals("atan")) x = isDegree ? Math.toDegrees(Math.atan(x)) : Math.atan(x);
                        else if (func.equals("ln")) x = Math.log(x);
                        else if (func.equals("log")) x = Math.log10(x);
                        else throw new RuntimeException("Unknown function: " + func);
                    }
                } else {
                    throw new RuntimeException("Unexpected: " + (char) ch);
                }

                // Postfix operators: ! and %
                for (;;) {
                    if (eat('!')) {
                        x = factorial(x);
                    } else if (eat('%')) {
                        x = x / 100.0;
                    } else {
                        break;
                    }
                }

                if (eat('^')) x = Math.pow(x, parseFactor());
                return x;
            }
        }.parse();
    }

    private double factorial(double n) {
        if (n < 0 || n > 170) return Double.NaN;
        if (n != Math.floor(n)) return Double.NaN;
        double res = 1.0;
        for (int i = 2; i <= (int) n; i++) res *= i;
        return res;
    }
}
