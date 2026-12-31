package com.pryanik.questroot;

import android.Manifest;
import android.app.Activity;
import android.app.AlertDialog;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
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

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** Единственный экран приложения: Wireless ADB-сопряжение, кнопка ROOT, обновления. */
public final class MainActivity extends Activity implements ConnectionManager.Listener {

    private static final String TAG = "PryanikQuestROOT";
    private static final String APP_VERSION = "1.0.4";
    private static final String REPO = "pryanik-corp/PryanikQuestROOT";
    private static final String LATEST_API = "https://api.github.com/repos/" + REPO + "/releases/latest";
    private static final String RELEASES_PAGE = "https://github.com/" + REPO + "/releases/latest";
    private static final String APK_CACHE_NAME = "update.apk";
    private static final int C_BG = 0xFF070C16;
    private static final int C_CARD = 0xFF101A2E;
    private static final int C_EDGE = 0xFF1F2E48;
    private static final int C_TEXT = 0xFFE9EFFA;
    private static final int C_MUTED = 0xFF8195B5;
    private static final int C_CYAN = 0xFF22D3EE;
    private static final int C_GREEN = 0xFF34D399;
    private static final int C_AMBER = 0xFFFBBF24;
    private static final int C_VIOLET = 0xFF818CF8;
    private static final int C_LOGBG = 0xFF0A1222;

    private final Handler ui = new Handler(Looper.getMainLooper());

    private ConnectionManager cm;
    private TextView statusView;
    private TextView rootView;
    private TextView otaView;
    private TextView logView;
    private EditText codeEdit;
    private Button rootBtn;
    private Button pairBtn;
    private Button otaBtn;
    private ScrollView scroll;
    private final StringBuilder logBuf = new StringBuilder();
    private volatile boolean rootRunning = false;
    private volatile boolean otaBusy = false;
    private volatile boolean otaBlocked = false;
    private volatile boolean updateChecking = false;
    private volatile boolean updateDownloading = false;
    private String updatePromptedTag = null;
    private volatile boolean pendingInstall = false;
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
        appendLog("[UI] Готов. Версия " + APP_VERSION + ".");
        Intent intent = getIntent();
        boolean forceEnable = intent != null && intent.getBooleanExtra("pryanik_enable_wifi", false);
        int wifi = 0;
        try { wifi = Settings.Global.getInt(getContentResolver(), "adb_wifi_enabled", 0); } catch (Exception ignored) { }
        if (forceEnable || wifi != 1) {
            maybeEnableWirelessOnStart(forceEnable);
        }
        checkAppUpdate(false);
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (pendingInstall && getPackageManager().canRequestPackageInstalls()) {
            pendingInstall = false;
            installUpdateApk();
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
        sub.setText("v" + APP_VERSION + " · Meta Quest 3S · build 4183210031400610 · kernel 5.10.252-ge3ce31dc3774");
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

        // --- карточка 3: обновления (ОС шлема + приложение)
        LinearLayout card3 = makeCard();
        LinearLayout.LayoutParams c3Lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        c3Lp.topMargin = dp(12);
        root.addView(card3, c3Lp);

        card3.addView(makeCardTitle("3 · Обновления"));
        otaView = makeHint("Обновления ОС: ADB не подключён.");
        card3.addView(otaView);

        otaBtn = makeButton("Заблокировать обновление", C_AMBER, 0xFF2B1E00, 14);
        LinearLayout.LayoutParams ol = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(50));
        ol.topMargin = dp(8);
        card3.addView(otaBtn, ol);
        otaBtn.setEnabled(false);
        otaBtn.setAlpha(0.5f);
        otaBtn.setOnClickListener(v -> toggleOta());

        Button updBtn = makeButton("Проверить обновления", 0xFF24344F, C_TEXT, 14);
        LinearLayout.LayoutParams ul = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(46));
        ul.topMargin = dp(8);
        card3.addView(updBtn, ul);
        updBtn.setOnClickListener(v -> checkAppUpdate(true));

        // --- лог
        LinearLayout card4 = makeCard();
        LinearLayout.LayoutParams c4Lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        c4Lp.topMargin = dp(12);
        root.addView(card4, c4Lp);

        card4.addView(makeCardTitle("4 · Лог"));

        logView = new TextView(this);
        logView.setTextColor(0xFFC9D8EE);
        logView.setTextSize(TypedValue.COMPLEX_UNIT_SP, 10);
        logView.setTypeface(Typeface.MONOSPACE);
        logView.setBackground(bg(C_LOGBG, 12, 0xFF1D2C46));
        logView.setPadding(dp(10), dp(8), dp(10), dp(8));
        logView.setText("[UI] загрузка…");
        LinearLayout.LayoutParams ll = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        ll.topMargin = dp(6);
        card4.addView(logView, ll);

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

    // ------------------------------------------------------------------ обновления ОС шлема

    private String sh(String cmd, int timeoutMs) throws IOException {
        com.trinadhthatakula.wadb.WadbShellResult r = cm.shell(cmd, timeoutMs);
        return r.getStdout() == null ? "" : r.getStdout();
    }

    private void logLines(String out) {
        if (out == null) return;
        for (String ln : out.split("\n")) {
            String t = ln.trim();
            if (!t.isEmpty()) appendLog("    " + t);
        }
    }

    private boolean queryOtaBlocked() throws IOException {
        String d = sh("getprop persist.debug.oculus.disableota", 10000).trim();
        String a = sh("getprop persist.debug.oculus.disable_active_ota_override", 10000).trim().toLowerCase(Locale.US);
        String p = sh("pm list packages -d 2>/dev/null | grep com.oculus.updater | head -n 1", 15000);
        return "1".equals(d) || "true".equals(a) || p.contains("com.oculus.updater");
    }

    private void refreshOtaState() {
        if (!cm.isConnected()) {
            otaBlocked = false;
            ui.post(this::updateOtaUi);
            return;
        }
        new Thread(() -> {
            boolean blocked = false;
            try {
                blocked = queryOtaBlocked();
            } catch (Exception e) {
                Log.w(TAG, "OTA state: " + e.getMessage());
            }
            final boolean fb = blocked;
            ui.post(() -> {
                otaBlocked = fb;
                updateOtaUi();
            });
        }, "pryanik-ota-state").start();
    }

    private void updateOtaUi() {
        if (otaBtn == null || otaView == null) return;
        boolean conn = cm.isConnected();
        if (otaBusy) {
            otaView.setText("Обновления ОС: выполняется…");
            otaBtn.setEnabled(false);
            otaBtn.setAlpha(0.5f);
            return;
        }
        if (!conn) {
            otaView.setText("Обновления ОС: ADB не подключён — состояние неизвестно.");
            otaBtn.setText("Заблокировать обновление");
            otaBtn.setBackground(bg(C_AMBER, 12, 0));
            otaBtn.setTextColor(0xFF2B1E00);
        } else if (otaBlocked) {
            otaView.setText("Обновления ОС: заблокированы (обновление системы отключено).");
            otaBtn.setText("Вернуть обновление ОС");
            otaBtn.setBackground(bg(0xFF24344F, 12, 0));
            otaBtn.setTextColor(C_TEXT);
        } else {
            otaView.setText("Обновления ОС: включены (система может обновляться).");
            otaBtn.setText("Заблокировать обновление");
            otaBtn.setBackground(bg(C_AMBER, 12, 0));
            otaBtn.setTextColor(0xFF2B1E00);
        }
        boolean en = conn && !rootRunning && !otaBusy;
        otaBtn.setEnabled(en);
        otaBtn.setAlpha(en ? 1f : 0.5f);
    }

    private void toggleOta() {
        if (otaBusy || rootRunning) return;
        if (!cm.isConnected()) {
            appendLog("[UI] ADB не подключён — блокировка обновлений недоступна.");
            return;
        }
        final boolean blocked = otaBlocked;
        otaBusy = true;
        updateOtaUi();
        appendLog("================================================================");
        appendLog(blocked ? "[UI] Возвращаю обновления ОС…" : "[UI] Блокирую обновления ОС…");
        new Thread(() -> {
            int rc = 1;
            try {
                if (!blocked) {
                    String dis = sh("getprop persist.debug.oculus.disableota", 10000).trim();
                    String act = sh("getprop persist.debug.oculus.disable_active_ota_override", 10000).trim().toLowerCase(Locale.US);
                    if ("1".equals(dis) && "true".equals(act)) {
                        appendLog("[UI] Обновления ОС уже заблокированы.");
                        rc = 0;
                    } else {
                        String out = sh("pm disable-user --user 0 com.oculus.updater", 20000);
                        logLines(out);
                        if (out.contains("new state: disabled")) {
                            appendLog("[UI] Обновления ОС заблокированы (com.oculus.updater отключён).");
                            rc = 0;
                        } else {
                            if (out.contains("protected package")) {
                                appendLog("[!] com.oculus.updater защищён (прошивка v83+) — пробую через root…");
                            }
                            String su = sh("su -c 'setprop persist.debug.oculus.disableota 1; setprop persist.debug.oculus.disable_active_ota_override true'", 20000);
                            logLines(su);
                            String d2 = sh("getprop persist.debug.oculus.disableota", 10000).trim();
                            String a2 = sh("getprop persist.debug.oculus.disable_active_ota_override", 10000).trim().toLowerCase(Locale.US);
                            if ("1".equals(d2) && "true".equals(a2)) {
                                appendLog("[UI] Обновления ОС заблокированы (persist.debug.oculus.*).");
                                rc = 0;
                            } else {
                                appendLog("[ОШИБКА] Не удалось заблокировать обновления: нужен root (PryanikQuestROOT).");
                                appendLog("    persist.debug.oculus.disableota = " + (d2.isEmpty() ? "(не задано)" : d2));
                                appendLog("    persist.debug.oculus.disable_active_ota_override = " + (a2.isEmpty() ? "(не задано)" : a2));
                            }
                        }
                    }
                } else {
                    String dis = sh("getprop persist.debug.oculus.disableota", 10000).trim();
                    String act = sh("getprop persist.debug.oculus.disable_active_ota_override", 10000).trim().toLowerCase(Locale.US);
                    if ("1".equals(dis) || "true".equals(act)) {
                        String su = sh("su -c 'setprop persist.debug.oculus.disableota 0; setprop persist.debug.oculus.disable_active_ota_override false'", 20000);
                        logLines(su);
                        String d2 = sh("getprop persist.debug.oculus.disableota", 10000).trim();
                        String a2 = sh("getprop persist.debug.oculus.disable_active_ota_override", 10000).trim().toLowerCase(Locale.US);
                        if ("1".equals(d2) || "true".equals(a2)) {
                            appendLog("[ОШИБКА] Не удалось сбросить persist.debug.oculus.* — нужен root (su).");
                            rc = 1;
                        } else {
                            rc = 0;
                        }
                    } else {
                        rc = 0;
                    }
                    if (rc == 0) {
                        String out = sh("pm enable --user 0 com.oculus.updater", 20000);
                        logLines(out);
                        appendLog("[UI] Обновления ОС снова разрешены.");
                    }
                }
            } catch (Exception e) {
                appendLog("[ОШИБКА] " + e.getMessage());
                rc = 1;
            }
            boolean newBlocked = false;
            try {
                if (cm.isConnected()) newBlocked = queryOtaBlocked();
            } catch (Exception ignored) { }
            final boolean fb = newBlocked;
            final int frc = rc;
            ui.post(() -> {
                otaBusy = false;
                otaBlocked = fb;
                appendLog("================================================================");
                appendLog(frc == 0 ? "[UI] Операция с обновлениями ОС завершена."
                                   : "[UI] Операция с обновлениями ОС завершилась ошибкой.");
                updateOtaUi();
            });
        }, "pryanik-ota-toggle").start();
    }

    // ------------------------------------------------------------------ обновления приложения (GitHub)

    private static List<Integer> parseVer(String s) {
        List<Integer> nums = new ArrayList<>();
        if (s == null) return nums;
        Matcher m = Pattern.compile("\\d+").matcher(s);
        while (m.find() && nums.size() < 4) {
            try { nums.add(Integer.parseInt(m.group())); } catch (Exception ignored) { }
        }
        while (nums.size() > 1 && nums.get(nums.size() - 1) == 0) nums.remove(nums.size() - 1);
        return nums;
    }

    private static boolean verLess(List<Integer> a, List<Integer> b) {
        int n = Math.max(a.size(), b.size());
        for (int i = 0; i < n; i++) {
            int x = i < a.size() ? a.get(i) : 0;
            int y = i < b.size() ? b.get(i) : 0;
            if (x != y) return x < y;
        }
        return false;
    }

    private static final class ReleaseInfo {
        String tag = "";
        String apkUrl = "";
        String html = RELEASES_PAGE;
    }

    private ReleaseInfo fetchLatestRelease() {
        HttpURLConnection c = null;
        try {
            c = (HttpURLConnection) new URL(LATEST_API).openConnection();
            c.setConnectTimeout(10000);
            c.setReadTimeout(15000);
            c.setRequestProperty("User-Agent", "PryanikQuestROOT-Android");
            c.setRequestProperty("Accept", "application/vnd.github+json");
            if (c.getResponseCode() != 200) return null;
            StringBuilder sb = new StringBuilder();
            try (BufferedReader br = new BufferedReader(new InputStreamReader(c.getInputStream(), StandardCharsets.UTF_8))) {
                String line;
                while ((line = br.readLine()) != null) sb.append(line);
            }
            JSONObject obj = new JSONObject(sb.toString());
            ReleaseInfo rel = new ReleaseInfo();
            rel.tag = obj.optString("tag_name", "").trim();
            rel.html = obj.optString("html_url", RELEASES_PAGE);
            JSONArray assets = obj.optJSONArray("assets");
            if (assets != null) {
                for (int i = 0; i < assets.length(); i++) {
                    JSONObject a = assets.optJSONObject(i);
                    if (a == null) continue;
                    String name = a.optString("name", "").toLowerCase(Locale.US);
                    if (name.endsWith(".apk")) {
                        rel.apkUrl = a.optString("browser_download_url", "");
                        break;
                    }
                }
            }
            return rel.tag.isEmpty() ? null : rel;
        } catch (Exception e) {
            Log.w(TAG, "GitHub release: " + e.getMessage());
            return null;
        } finally {
            if (c != null) c.disconnect();
        }
    }

    private void checkAppUpdate(boolean manual) {
        if (updateChecking) return;
        updateChecking = true;
        if (manual) appendLog("[UI] Проверяю обновления на GitHub…");
        new Thread(() -> {
            final ReleaseInfo rel = fetchLatestRelease();
            ui.post(() -> {
                updateChecking = false;
                if (isFinishing() || isDestroyed()) return;
                if (rel == null) {
                    if (manual) {
                        appendLog("[UI] Не удалось проверить обновления (GitHub недоступен).");
                        new AlertDialog.Builder(this)
                                .setTitle("Обновление")
                                .setMessage("Не удалось проверить обновления.\nПроверьте подключение к интернету.")
                                .setPositiveButton("ОК", null)
                                .show();
                    }
                    return;
                }
                if (verLess(parseVer(APP_VERSION), parseVer(rel.tag))) {
                    if (manual || !rel.tag.equals(updatePromptedTag)) {
                        updatePromptedTag = rel.tag;
                        showUpdateDialog(rel);
                    }
                } else if (manual) {
                    appendLog("[UI] Установлена последняя версия: v" + APP_VERSION);
                    new AlertDialog.Builder(this)
                            .setTitle("Обновление")
                            .setMessage("У вас установлена последняя версия: v" + APP_VERSION + ".")
                            .setPositiveButton("ОК", null)
                            .show();
                }
            });
        }, "pryanik-update-check").start();
    }

    private void showUpdateDialog(final ReleaseInfo rel) {
        new AlertDialog.Builder(this)
                .setTitle("Доступно обновление")
                .setMessage("Доступна версия " + rel.tag + " (у вас v" + APP_VERSION + ").\nСкачать и установить?")
                .setNegativeButton("Отмена", null)
                .setPositiveButton("Загрузить", (d, w) -> downloadUpdate(rel))
                .show();
    }

    private void downloadUpdate(final ReleaseInfo rel) {
        if (updateDownloading) return;
        if (rel.apkUrl == null || rel.apkUrl.isEmpty()) {
            appendLog("[UI] В релизе нет APK — открываю GitHub…");
            openUrl(rel.html);
            return;
        }
        updateDownloading = true;
        appendLog("[UI] Скачиваю " + rel.tag + " с GitHub…");
        new Thread(() -> {
            File tmp = new File(getCacheDir(), APK_CACHE_NAME + ".part");
            File dst = new File(getCacheDir(), APK_CACHE_NAME);
            String err = null;
            HttpURLConnection c = null;
            try {
                c = (HttpURLConnection) new URL(rel.apkUrl).openConnection();
                c.setConnectTimeout(15000);
                c.setReadTimeout(120000);
                c.setRequestProperty("User-Agent", "PryanikQuestROOT-Android");
                if (c.getResponseCode() != 200) throw new IOException("HTTP " + c.getResponseCode());
                try (InputStream in = c.getInputStream(); FileOutputStream out = new FileOutputStream(tmp)) {
                    byte[] buf = new byte[65536];
                    int n;
                    while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
                }
                if (tmp.length() < 100000) throw new IOException("файл слишком маленький");
                if (dst.exists() && !dst.delete()) { /* перезапишется ниже */ }
                if (!tmp.renameTo(dst)) throw new IOException("не удалось сохранить APK");
            } catch (Exception e) {
                err = e.getMessage() == null ? e.toString() : e.getMessage();
            } finally {
                if (c != null) c.disconnect();
            }
            final String ferr = err;
            ui.post(() -> {
                updateDownloading = false;
                if (isFinishing() || isDestroyed()) return;
                if (ferr != null) {
                    appendLog("[UI] Не удалось скачать обновление: " + ferr);
                    new AlertDialog.Builder(this)
                            .setTitle("Обновление")
                            .setMessage("Не удалось скачать обновление:\n" + ferr)
                            .setPositiveButton("ОК", null)
                            .show();
                } else {
                    appendLog("[UI] Скачано: PryanikQuestROOT " + rel.tag + ". Устанавливаю…");
                    installUpdateApk();
                }
            });
        }, "pryanik-update-download").start();
    }

    private void openUrl(String url) {
        try {
            Intent i = new Intent(Intent.ACTION_VIEW, Uri.parse(url));
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(i);
        } catch (Exception e) {
            appendLog("[UI] Не удалось открыть ссылку: " + e.getMessage());
        }
    }

    private void installUpdateApk() {
        File apk = new File(getCacheDir(), APK_CACHE_NAME);
        if (!apk.exists()) {
            appendLog("[UI] Файл обновления не найден.");
            return;
        }
        if (!getPackageManager().canRequestPackageInstalls()) {
            pendingInstall = true;
            appendLog("[UI] Разрешите установку приложений из PryanikQuestROOT в настройках и вернитесь — установка продолжится.");
            try {
                Intent i = new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + getPackageName()));
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                startActivity(i);
            } catch (Exception e) {
                appendLog("[UI] Не удалось открыть настройки: " + e.getMessage());
            }
            return;
        }
        try {
            Intent i = new Intent(Intent.ACTION_VIEW);
            i.setDataAndType(ApkProvider.uri(), "application/vnd.android.package-archive");
            i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(i);
        } catch (Exception e) {
            appendLog("[UI] Не удалось запустить установщик: " + e.getMessage());
        }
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
        if (connected) {
            refreshOtaState();
        } else {
            otaBlocked = false;
            ui.post(this::updateOtaUi);
        }
    }

    @Override
    protected void onDestroy() {
        super.onDestroy();
        ui.removeCallbacksAndMessages(null);
        if (cm != null && !rootRunning) cm.shutdown();
    }
}
