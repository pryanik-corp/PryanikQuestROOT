package com.pryanik.questroot;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import android.text.InputFilter;
import android.text.InputType;
import android.util.Log;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.EditText;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** Единственный экран приложения: Wireless ADB-сопряжение и кнопка ROOT. */
public final class MainActivity extends Activity implements ConnectionManager.Listener {

    private static final String TAG = "PryanikQuestROOT";
    private static final int C_BG = 0xFF070C16;
    private static final int C_CARD = 0xFF101A2E;
    private static final int C_EDGE = 0xFF1F2E48;
    private static final int C_TEXT = 0xFFE9EFFA;
    private static final int C_MUTED = 0xFF8195B5;
    private static final int C_CYAN = 0xFF22D3EE;
    private static final int C_GREEN = 0xFF34D399;
    private static final int C_VIOLET = 0xFF818CF8;
    private static final int C_LOGBG = 0xFF0A1222;

    private final Handler ui = new Handler(Looper.getMainLooper());

    private ConnectionManager cm;
    private TextView statusView;
    private TextView rootView;
    private TextView logView;
    private EditText codeEdit;
    private Button rootBtn;
    private Button pairBtn;
    private ScrollView scroll;
    private final StringBuilder logBuf = new StringBuilder();
    private volatile boolean rootRunning = false;
    private int lastWifiSetting = -1;

    private int dp(int v) {
        return (int) TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, getResources().getDisplayMetrics());
    }

    private GradientDrawable bg(int color, int radiusDp, int strokeColor) {
        GradientDrawable g = new GradientDrawable();
        g.setColor(color);
        g.setCornerRadius(dp(radiusDp));
        if (strokeColor != 0) g.setStroke(dp(1), strokeColor);
        return g;
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        getWindow().getDecorView().setBackgroundColor(C_BG);
        setContentView(buildUi());
        cm = new ConnectionManager(getApplicationContext(), this);
        cm.start();
        startWirelessWatch();
        appendLog("[UI] Готов. Версия 1.0.2.");
        Intent intent = getIntent();
        boolean forceEnable = intent != null && intent.getBooleanExtra("pryanik_enable_wifi", false);
        int wifi = 0;
        try { wifi = Settings.Global.getInt(getContentResolver(), "adb_wifi_enabled", 0); } catch (Exception ignored) { }
        if (forceEnable || wifi != 1) {
            maybeEnableWirelessOnStart(forceEnable);
        }
    }

    private void startWirelessWatch() {
        try { lastWifiSetting = Settings.Global.getInt(getContentResolver(), "adb_wifi_enabled", 0); } catch (Exception e) { lastWifiSetting = 0; }
        ui.postDelayed(this::checkWirelessSetting, 1000);
    }

    private void checkWirelessSetting() {
        if (isDestroyed()) return;
        int cur;
        try { cur = Settings.Global.getInt(getContentResolver(), "adb_wifi_enabled", 0); } catch (Exception e) { cur = 0; }
        if (cur != lastWifiSetting) {
            lastWifiSetting = cur;
            if (cur == 1) {
                appendLog("[UI] Беспроводная отладка включена.");
                if (!rootRunning) {
                    rootView.setText("Беспроводная отладка включена.\nЕсли приложение ещё не сопряжено: откройте на шлеме «Сопряжение с кодом», нажмите «Найти порт», введите 6 цифр и «Сопрячь».");
                }
                cm.wirelessDebuggingEnabled();
            } else {
                appendLog("[UI] Беспроводная отладка выключена.");
            }
        }
        ui.postDelayed(this::checkWirelessSetting, 1000);
    }

    private void maybeEnableWirelessOnStart(boolean force) {
        int cur;
        try { cur = Settings.Global.getInt(getContentResolver(), "adb_wifi_enabled", 0); } catch (Exception e) { cur = 0; }
        if (cur == 1) return;
        if (hasSecureSettingsPermission()) {
            appendLog("[UI] Беспроводная отладка выключена — запрашиваю включение…");
            enableWirelessDebugging();
        } else {
            appendLog("[UI] Нет права WRITE_SECURE_SETTINGS (сбрасывается после переустановки APK). Включите беспроводную отладку вручную через «Настройки разработчика».");
            showPermissionInstructions();
        }
    }

    /** Видимая инструкция на экране, если после переустановки APK нет права включать отладку автоматически. */
    private void showPermissionInstructions() {
        if (rootRunning) return;
        rootView.setText("Беспроводная отладка выключена, а права WRITE_SECURE_SETTINGS нет (оно сбрасывается при переустановке APK).\n"
                + "1. Нажмите «Настройки разработчика» → «Беспроводная отладка» → включите её.\n"
                + "2. В беспроводной отладке выберите «Сопряжение с кодом» (появятся 6 цифр).\n"
                + "3. В приложении нажмите «Найти порт», введите 6 цифр и «Сопрячь».\n"
                + "4. Нажмите «Подключиться» (или подождите) → ROOT NOW.\n"
                + "Либо один раз с ПК: adb shell pm grant com.pryanik.questroot android.permission.WRITE_SECURE_SETTINGS");
    }

    private View buildUi() {
        scroll = new ScrollView(this);
        scroll.setBackgroundColor(C_BG);
        scroll.setFillViewport(true);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(C_BG);
        root.setPadding(dp(20), dp(14), dp(20), dp(20));
        scroll.addView(root, new ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));

        // --- заголовок с картинкой передней части шлема
        LinearLayout header = new LinearLayout(this);
        header.setOrientation(LinearLayout.HORIZONTAL);
        header.setGravity(Gravity.CENTER_VERTICAL);
        root.addView(header);

        ImageView hero = new ImageView(this);
        hero.setImageResource(R.drawable.hero_quest3s);
        hero.setAdjustViewBounds(true);
        hero.setScaleType(ImageView.ScaleType.FIT_CENTER);
        LinearLayout.LayoutParams heroLp = new LinearLayout.LayoutParams(dp(118), dp(98));
        heroLp.rightMargin = dp(14);
        header.addView(hero, heroLp);

        LinearLayout titles = new LinearLayout(this);
        titles.setOrientation(LinearLayout.VERTICAL);
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        TextView title = new TextView(this);
        title.setText("PryanikQuestROOT");
        title.setTextColor(C_TEXT);
        title.setTextSize(TypedValue.COMPLEX_UNIT_SP, 24);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        titles.addView(title);

        TextView sub = new TextView(this);
        sub.setText("v1.0.2 · Meta Quest 3S · build 4183210031400610 · kernel 5.10.252-ge3ce31dc3774");
        sub.setTextColor(C_MUTED);
        sub.setTextSize(TypedValue.COMPLEX_UNIT_SP, 10);
        titles.addView(sub);

        statusView = new TextView(this);
        statusView.setText("ADB: запуск…");
        statusView.setTextColor(C_MUTED);
        statusView.setTextSize(TypedValue.COMPLEX_UNIT_SP, 13);
        statusView.setTypeface(Typeface.DEFAULT_BOLD);
        LinearLayout.LayoutParams stLp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        stLp.topMargin = dp(10);
        root.addView(statusView, stLp);

        // --- карточка 1: Wireless ADB
        LinearLayout card1 = makeCard();
        LinearLayout.LayoutParams c1Lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        c1Lp.topMargin = dp(12);
        root.addView(card1, c1Lp);

        card1.addView(makeCardTitle("1 · Wireless ADB на самом шлеме"));
        card1.addView(makeHint("После переустановки APK право автовключения сбрасывается: откройте «Настройки разработчика» → «Беспроводная отладка», "
                + "включите её и выберите «Сопряжение с кодом» (6 цифр). Затем «Найти порт» → введите код → «Сопрячь» → «Подключиться»."));

        LinearLayout row1 = new LinearLayout(this);
        row1.setOrientation(LinearLayout.HORIZONTAL);
        LinearLayout.LayoutParams rowLp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        rowLp.topMargin = dp(8);
        card1.addView(row1, rowLp);

        Button devBtn = makeButton("Настройки разработчика", 0xFF24344F, C_TEXT, 11);
        devBtn.setOnClickListener(v -> openDeveloperSettings());
        row1.addView(devBtn, weightLp(1f));

        Button wifiBtn = makeButton("Вкл. беспроводную отладку", 0xFF24344F, C_TEXT, 10);
        wifiBtn.setOnClickListener(v -> enableWirelessDebugging());
        LinearLayout.LayoutParams wfl = weightLp(1f);
        wfl.leftMargin = dp(8);
        row1.addView(wifiBtn, wfl);

        Button findBtn = makeButton("Найти порт", 0xFF24344F, C_TEXT, 11);
        findBtn.setOnClickListener(v -> {
            cm.startPairingDiscovery();
            appendLog("[UI] Ищу порт сопряжения…");
        });
        LinearLayout.LayoutParams fl = weightLp(1f);
        fl.leftMargin = dp(8);
        row1.addView(findBtn, fl);

        Button forgetBtn = makeButton("Забыть", 0xFF24344F, C_TEXT, 11);
        forgetBtn.setOnClickListener(v -> {
            cm.forget();
            codeEdit.setText("");
        });
        LinearLayout.LayoutParams frl = weightLp(1f);
        frl.leftMargin = dp(8);
        row1.addView(forgetBtn, frl);

        LinearLayout row2 = new LinearLayout(this);
        row2.setOrientation(LinearLayout.HORIZONTAL);
        row2.setGravity(Gravity.CENTER_VERTICAL);
        LinearLayout.LayoutParams row2Lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        row2Lp.topMargin = dp(8);
        card1.addView(row2, row2Lp);

        codeEdit = new EditText(this);
        codeEdit.setHint("6 цифр кода");
        codeEdit.setHintTextColor(0xFF54688A);
        codeEdit.setTextColor(C_TEXT);
        codeEdit.setTextSize(TypedValue.COMPLEX_UNIT_SP, 16);
        codeEdit.setInputType(InputType.TYPE_CLASS_NUMBER);
        codeEdit.setFilters(new InputFilter[]{new InputFilter.LengthFilter(6), new InputFilter.AllCaps()});
        codeEdit.setBackground(bg(0xFF0B1426, 12, 0xFF2A3F61));
        codeEdit.setPadding(dp(12), dp(8), dp(12), dp(8));
        LinearLayout.LayoutParams codeLp = new LinearLayout.LayoutParams(dp(130), dp(46));
        row2.addView(codeEdit, codeLp);

        pairBtn = makeButton("Сопрячь", C_VIOLET, 0xFF0C1130, 12);
        pairBtn.setOnClickListener(v -> {
            String code = codeEdit.getText().toString().trim();
            if (code.length() != 6) {
                appendLog("[UI] Введите 6 цифр кода из диалога сопряжения на шлеме.");
                return;
            }
            cm.pair(code);
        });
        LinearLayout.LayoutParams pl = new LinearLayout.LayoutParams(0, dp(46), 1f);
        pl.leftMargin = dp(8);
        row2.addView(pairBtn, pl);

        Button connBtn = makeButton("Подключиться", C_CYAN, 0xFF04202A, 12);
        connBtn.setOnClickListener(v -> cm.connect());
        LinearLayout.LayoutParams cl = new LinearLayout.LayoutParams(0, dp(46), 1f);
        cl.leftMargin = dp(8);
        row2.addView(connBtn, cl);

        // --- карточка 2: Root
        LinearLayout card2 = makeCard();
        LinearLayout.LayoutParams c2Lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        c2Lp.topMargin = dp(12);
        root.addView(card2, c2Lp);

        card2.addView(makeCardTitle("2 · Root"));
        rootView = makeHint("Нажмите «ROOT NOW» — проба KASLR, эксплойт и проверка root (одна попытка на загрузку, до 15 минут).");
        card2.addView(rootView);

        rootBtn = makeButton("ROOT NOW", C_CYAN, 0xFF04202A, 20);
        LinearLayout.LayoutParams rl = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(62));
        rl.topMargin = dp(10);
        card2.addView(rootBtn, rl);
        rootBtn.setOnClickListener(v -> onRootClicked());

        // --- лог
        LinearLayout card3 = makeCard();
        LinearLayout.LayoutParams c3Lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        c3Lp.topMargin = dp(12);
        root.addView(card3, c3Lp);

        card3.addView(makeCardTitle("Лог"));

        logView = new TextView(this);
        logView.setTextColor(0xFFC9D8EE);
        logView.setTextSize(TypedValue.COMPLEX_UNIT_SP, 10);
        logView.setTypeface(Typeface.MONOSPACE);
        logView.setBackground(bg(C_LOGBG, 12, 0xFF1D2C46));
        logView.setPadding(dp(10), dp(8), dp(10), dp(8));
        logView.setText("[UI] загрузка…");
        LinearLayout.LayoutParams ll = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        ll.topMargin = dp(6);
        card3.addView(logView, ll);

        return scroll;
    }

    private LinearLayout makeCard() {
        LinearLayout card = new LinearLayout(this);
        card.setOrientation(LinearLayout.VERTICAL);
        card.setBackground(bg(C_CARD, 18, C_EDGE));
        card.setPadding(dp(14), dp(12), dp(14), dp(12));
        return card;
    }

    private TextView makeCardTitle(String text) {
        TextView tv = new TextView(this);
        tv.setText(text);
        tv.setTextColor(C_MUTED);
        tv.setTextSize(TypedValue.COMPLEX_UNIT_SP, 11);
        tv.setTypeface(Typeface.DEFAULT_BOLD);
        tv.setAllCaps(true);
        tv.setLetterSpacing(0.06f);
        return tv;
    }

    private TextView makeHint(String text) {
        TextView tv = new TextView(this);
        tv.setText(text);
        tv.setTextColor(0xFF9FB3D1);
        tv.setTextSize(TypedValue.COMPLEX_UNIT_SP, 11);
        tv.setLineSpacing(0f, 1.15f);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(4);
        tv.setLayoutParams(lp);
        return tv;
    }

    private Button makeButton(String text, int bgColor, int textColor, int sizeSp) {
        Button b = new Button(this);
        b.setText(text);
        b.setAllCaps(false);
        b.setTextColor(textColor);
        b.setTextSize(TypedValue.COMPLEX_UNIT_SP, sizeSp);
        b.setTypeface(Typeface.DEFAULT_BOLD);
        b.setBackground(bg(bgColor, 12, 0));
        b.setPadding(dp(8), 0, dp(8), 0);
        b.setStateListAnimator(null);
        b.setMinHeight(0);
        b.setMinimumHeight(0);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, dp(44));
        b.setLayoutParams(lp);
        return b;
    }

    private LinearLayout.LayoutParams weightLp(float weight) {
        return new LinearLayout.LayoutParams(0, dp(44), weight);
    }

    private void openDeveloperSettings() {
        try {
            Intent i = new Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS);
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(i);
        } catch (Exception e) {
            appendLog("[UI] Не удалось открыть Настройки разработчика: " + e.getMessage());
            try {
                Intent i = new Intent(Settings.ACTION_SETTINGS);
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                startActivity(i);
            } catch (Exception e2) {
                appendLog("[UI] Android-настройки на шлеме не открылись — включите Wireless ADB вручную: Настройки → Для разработчиков.");
            }
        }
    }

    private boolean hasSecureSettingsPermission() {
        return checkSelfPermission(Manifest.permission.WRITE_SECURE_SETTINGS) == PackageManager.PERMISSION_GRANTED;
    }

    /** Просит систему включить «Беспроводную отладку» (нужен WRITE_SECURE_SETTINGS: выдаётся один раз с ПК). */
    private void enableWirelessDebugging() {
        int cur;
        try { cur = Settings.Global.getInt(getContentResolver(), "adb_wifi_enabled", 0); } catch (Exception e) { cur = 0; }
        if (cur == 1) {
            appendLog("[UI] Беспроводная отладка уже включена.");
            cm.wirelessDebuggingEnabled();
            return;
        }
        if (!hasSecureSettingsPermission()) {
            appendLog("[UI] Нет права WRITE_SECURE_SETTINGS (сбрасывается после переустановки APK). Открываю настройки разработчика — включите «Беспроводную отладку» вручную.");
            showPermissionInstructions();
            openDeveloperSettings();
            return;
        }
        try {
            Settings.Global.putInt(getContentResolver(), "adb_wifi_enabled", 1);
            appendLog("[UI] Запрошено включение беспроводной отладки. В шлеме появится окно «Allow wireless debugging on this network?» — нажмите Allow (Разрешить).");
            cm.startPairingDiscovery();
        } catch (SecurityException e) {
            appendLog("[UI] Нет права WRITE_SECURE_SETTINGS (сбрасывается после переустановки APK). Включите беспроводную отладку вручную через «Настройки разработчика».");
            showPermissionInstructions();
            openDeveloperSettings();
        } catch (Exception e) {
            appendLog("[UI] Не удалось включить беспроводную отладку: " + e.getMessage());
            cm.startPairingDiscovery();
        }
    }

    private void onRootClicked() {
        if (rootRunning) return;
        if (!cm.isConnected()) {
            appendLog("[UI] ADB не подключён — запрашиваю беспроводную отладку и жду подключения…");
            if (!rootRunning) {
                rootView.setText("ADB не подключён.\nВключите «Беспроводную отладку» и, если нужно, сопрягите приложение: «Настройки разработчика» → «Беспроводная отладка» → «Сопряжение с кодом» → «Найти порт» → 6 цифр → «Сопрячь» → «Подключиться».");
            }
            enableWirelessDebugging();
            Thread wait = new Thread(() -> {
                boolean ok = cm.waitConnected(15000L);
                ui.post(() -> {
                    if (rootRunning) return;
                    if (ok) {
                        rootView.setText("ADB подключён — нажмите ROOT NOW.");
                        appendLog("[UI] ADB подключён — теперь нажмите ROOT NOW.");
                    } else {
                        rootView.setText("ADB не подключился.\n1) «Настройки разработчика» → «Беспроводная отладка» — включите.\n2) Там же «Сопряжение с кодом» (6 цифр).\n3) В приложении «Найти порт» → введите 6 цифр → «Сопрячь».\n4) «Подключиться» → ROOT NOW.");
                        appendLog("[UI] ADB не подключился. В шлеме: Настройки → Для разработчиков → Беспроводная отладка; при первом запуске — «Сопряжение с кодом» и кнопка «Найти порт».");
                    }
                });
            }, "pryanik-wait-adb");
            wait.setDaemon(true);
            wait.start();
            return;
        }
        rootRunning = true;
        rootBtn.setEnabled(false);
        rootBtn.setAlpha(0.5f);
        rootView.setText("Выполняется… не отключайте шлем. Это может занять до 15 минут.");
        appendLog("================================================================");
        final long t0 = System.currentTimeMillis();
        Thread flow = new Thread(() -> {
            RootFlow rf = new RootFlow(getApplicationContext(), cm, this::appendLog);
            RootFlow.Result res = rf.run();
            final long dt = (System.currentTimeMillis() - t0) / 1000;
            ui.post(() -> {
                rootRunning = false;
                rootBtn.setEnabled(true);
                rootBtn.setAlpha(1f);
                if (res.ok && res.alreadyRoot) {
                    rootView.setText("Root уже активен на этой загрузке:\n" + res.message);
                    appendLog("[UI] Root уже активен: " + res.message);
                } else if (res.ok) {
                    rootView.setText("ROOT ПОЛУЧЕН!\n" + res.message);
                    appendLog("[UI] Готово за " + dt + " с: " + res.message);
                } else {
                    rootView.setText("Ошибка: " + res.message);
                    appendLog("[UI] Не удалось (" + dt + " с): " + res.message);
                }
            });
        }, "pryanik-root-flow");
        flow.start();
    }

    private void appendLog(String line) {
        final String ts = new SimpleDateFormat("HH:mm:ss", Locale.US).format(new Date());
        final String entry = "[" + ts + "] " + line;
        Log.i(TAG, line);
        ui.post(() -> {
            logBuf.append(entry).append('\n');
            int idx = logBuf.indexOf("\n");
            if (logBuf.length() > 12000 && idx > 0) logBuf.delete(0, idx);
            if (logView != null) {
                logView.setText(logBuf.toString());
                scroll.post(() -> scroll.fullScroll(View.FOCUS_DOWN));
            }
        });
    }

    @Override
    public void onStatus(String text, int color) {
        ui.post(() -> {
            statusView.setText(text);
            statusView.setTextColor(color);
        });
    }

    @Override
    public void onLog(String line) {
        appendLog(line);
    }

    @Override
    public void onConnectionChanged(boolean connected) {
        // статус уже выставлен менеджером
    }

    @Override
    protected void onDestroy() {
        super.onDestroy();
        ui.removeCallbacksAndMessages(null);
        if (cm != null && !rootRunning) cm.shutdown();
    }
}
