package com.pryanik.questroot;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;

import com.trinadhthatakula.wadb.Wadb;
import com.trinadhthatakula.wadb.WadbPairingResult;
import com.trinadhthatakula.wadb.WadbSession;
import com.trinadhthatakula.wadb.WadbShellResult;

import java.io.Closeable;
import java.io.IOException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.atomic.AtomicBoolean;

import kotlin.Unit;
import kotlin.jvm.functions.Function1;

/**
 * Управляет Wireless ADB на самом шлеме: mDNS-поиск портов, сопряжение (6 цифр),
 * подключение и выполнение shell-команд через локальный adbd.
 */
public final class ConnectionManager {

    public static final String IDENTITY = "pryanik-root";
    public static final String DISPLAY_NAME = "PryanikQuestROOT";

    public interface Listener {
        void onStatus(String text, int color);
        void onLog(String line);
        void onConnectionChanged(boolean connected);
    }

    public static final int COL_MUTED = 0xFF8195B5;
    public static final int COL_CYAN = 0xFF22D3EE;
    public static final int COL_GREEN = 0xFF34D399;
    public static final int COL_AMBER = 0xFFFBBF24;
    public static final int COL_RED = 0xFFF87171;

    private final Context appCtx;
    private final Listener listener;
    private final Handler main = new Handler(Looper.getMainLooper());
    private final ExecutorService io = Executors.newSingleThreadExecutor();

    private final AtomicBoolean running = new AtomicBoolean(false);
    private Closeable pairingDiscovery;
    private Closeable connectionDiscovery;

    private volatile int pairingPort = -1;
    private volatile int connectPort = -1;
    private volatile WadbSession session;
    private volatile boolean pairingBusy = false;
    private volatile boolean connectBusy = false;

    public ConnectionManager(Context context, Listener listener) {
        this.appCtx = context.getApplicationContext();
        this.listener = listener;
    }

    // ------------------------------------------------------------------ discovery
    public void start() {
        running.set(true);
        main.post(() -> {
            startConnectionDiscoveryOnMain();
            boolean hasIdentity;
            try {
                hasIdentity = Wadb.hasIdentity(IDENTITY);
            } catch (IOException e) {
                status("ADB: проверка сопряжения не удалась: " + e.getMessage(), COL_RED);
                return;
            }
            if (hasIdentity) {
                status("ADB: ищу порт подключения (mDNS)…", COL_MUTED);
            } else {
                // После переустановки APK ключ сопряжения теряется: сразу ищем и порт сопряжения.
                status("ADB: не сопряжён. Включите «Беспроводную отладку» и откройте «Сопряжение с кодом» на шлеме", COL_AMBER);
                startPairingDiscovery();
            }
        });
    }

    public void startPairingDiscovery() {
        main.post(() -> {
            if (!running.get()) return;
            if (pairingDiscovery != null) {
                try { pairingDiscovery.close(); } catch (Exception ignored) { }
                pairingDiscovery = null;
            }
            pairingPort = -1;
            pairingDiscovery = Wadb.discoverPairingPort(appCtx,
                    port -> {
                        pairingPort = port;
                        log("Найден порт сопряжения: " + port);
                        status("ADB: порт сопряжения " + port + " — введите 6 цифр с диалога шлема", COL_CYAN);
                        return Unit.INSTANCE;
                    },
                    e -> {
                        log("Ошибка mDNS (сопряжение): " + e.getMessage());
                        return Unit.INSTANCE;
                    },
                    e -> {
                        log("Порт сопряжения не разрешён (повторю сам): " + e.getMessage());
                        return Unit.INSTANCE;
                    });
            log("Ищу порт сопряжения по mDNS (_adb-tls-pairing._tcp)…");
        });
    }

    /** Перезапускает поиск порта подключения (например, после включения беспроводной отладки). */
    public void restartConnectionDiscovery() {
        main.post(this::startConnectionDiscoveryOnMain);
    }

    /** Вызывается, когда на шлеме включили беспроводную отладку (adb_wifi_enabled=1). */
    public void wirelessDebuggingEnabled() {
        io.execute(() -> {
            boolean has;
            try { has = Wadb.hasIdentity(IDENTITY); } catch (IOException e) { has = false; }
            final boolean fhas = has;
            main.post(() -> {
                log("Беспроводная отладка включена. Ищу порт " + (fhas ? "подключения" : "сопряжения") + "…");
                startConnectionDiscoveryOnMain();
                if (!fhas) {
                    startPairingDiscovery();
                    status("ADB: не сопряжён — откройте «Сопряжение с кодом» на шлеме и введите 6 цифр", COL_AMBER);
                } else {
                    status("ADB: ищу порт подключения (mDNS)…", COL_MUTED);
                }
            });
        });
    }

    private void startConnectionDiscoveryOnMain() {
        if (connectionDiscovery != null) {
            try { connectionDiscovery.close(); } catch (Exception ignored) { }
            connectionDiscovery = null;
        }
        connectPort = -1;
        connectionDiscovery = Wadb.discoverConnectionPort(appCtx,
                port -> {
                    connectPort = port;
                    log("Найден порт подключения: " + port);
                    maybeAutoConnect();
                    return Unit.INSTANCE;
                },
                e -> {
                    log("Ошибка mDNS (подключение): " + e.getMessage());
                    return Unit.INSTANCE;
                },
                e -> {
                    log("Порт подключения не разрешён (повторю сам): " + e.getMessage());
                    return Unit.INSTANCE;
                });
        log("Ищу порт подключения по mDNS (_adb-tls-connect._tcp)…");
    }

    private void maybeAutoConnect() {
        if (session != null || connectBusy) return;
        try {
            if (!Wadb.hasIdentity(IDENTITY)) return;
        } catch (IOException e) {
            return;
        }
        connect();
    }

    // ------------------------------------------------------------------ pairing
    public void pair(String code) {
        if (pairingBusy) return;
        if (code == null) code = "";
        code = code.trim();
        if (code.length() != 6) {
            log("Введите 6 цифр кода сопряжения.");
            return;
        }
        final String fcode = code;
        pairingBusy = true;
        status("ADB: сопряжение…", COL_CYAN);
        io.execute(() -> {
            try {
                int port = pairingPort;
                if (port <= 0) {
                    main.post(() -> { log("Порт сопряжения ещё не найден — нажмите «Найти порт» и откройте диалог «Сопряжение с кодом» на шлеме."); pairingBusy = false; });
                    return;
                }
                WadbPairingResult res = Wadb.pair(port, fcode, IDENTITY, DISPLAY_NAME);
                log("Сопряжение успешно. GUID шлема: " + res.getDeviceGuid());
                main.post(() -> {
                    pairingBusy = false;
                    status("ADB: сопряжён. Ищу порт подключения…", COL_CYAN);
                    connect();
                });
            } catch (Exception e) {
                main.post(() -> {
                    pairingBusy = false;
                    log("Сопряжение не удалось: " + e.getMessage());
                    status("ADB: ошибка сопряжения (" + e.getMessage() + ")", COL_RED);
                });
            }
        });
    }

    // ------------------------------------------------------------------ connect
    public void connect() {
        if (connectBusy) return;
        if (session != null) {
            log("ADB уже подключён.");
            return;
        }
        connectBusy = true;
        status("ADB: подключаюсь…", COL_CYAN);
        io.execute(() -> {
            try {
                boolean has;
                try { has = Wadb.hasIdentity(IDENTITY); } catch (IOException e) { has = false; }
                if (!has) {
                    main.post(() -> {
                        connectBusy = false;
                        log("Нет сохранённого ключа сопряжения. Сначала выполните сопряжение (6 цифр).");
                        status("ADB: не сопряжён", COL_AMBER);
                    });
                    return;
                }
                int port = connectPort;
                if (port <= 0) {
                    main.post(() -> {
                        connectBusy = false;
                        log("Порт подключения пока не найден по mDNS. Включена ли «Беспроводная отладка» на шлеме?");
                        status("ADB: порт подключения не найден", COL_AMBER);
                    });
                    return;
                }
                WadbSession s = Wadb.connect(port, IDENTITY);
                session = s;
                main.post(() -> {
                    connectBusy = false;
                    log("ADB подключён (порт " + port + ").");
                    status("ADB: подключён", COL_GREEN);
                    listener.onConnectionChanged(true);
                });
            } catch (Exception e) {
                main.post(() -> {
                    connectBusy = false;
                    log("Подключение не удалось: " + e.getMessage());
                    status("ADB: подключение не удалось (" + e.getMessage() + ")", COL_RED);
                });
            }
        });
    }

    public void forget() {
        if (connectBusy || pairingBusy) return;
        io.execute(() -> {
            try {
                WadbSession s = session;
                session = null;
                if (s != null) s.close();
                Wadb.forgetIdentity(IDENTITY);
                main.post(() -> {
                    log("Сопряжение забыто (ключ удалён).");
                    status("ADB: не сопряжён", COL_AMBER);
                    listener.onConnectionChanged(false);
                });
            } catch (Exception e) {
                main.post(() -> log("Не удалось забыть сопряжение: " + e.getMessage()));
            }
        });
    }

    // ------------------------------------------------------------------ shell
    public boolean isConnected() {
        return session != null;
    }

    public WadbShellResult shell(String command, int timeoutMillis) throws IOException {
        WadbSession s = session;
        if (s == null) throw new IOException("ADB не подключён");
        try {
            return s.shell(command, timeoutMillis);
        } catch (IOException e) {
            handleSessionLost(e);
            throw e;
        }
    }

    private void handleSessionLost(IOException e) {
        WadbSession s = session;
        session = null;
        if (s != null) {
            try { s.close(); } catch (Exception ignored) { }
        }
        main.post(() -> {
            log("ADB-сессия оборвалась (" + e.getMessage() + ") — переподключаюсь…");
            status("ADB: сессия потеряна, ищу порт заново…", COL_AMBER);
            listener.onConnectionChanged(false);
            startConnectionDiscoveryOnMain();
        });
    }

    /** Ждёт восстановления подключения (используется RootFlow, если сессия оборвалась во время эксплойта). */
    public boolean waitConnected(long timeoutMillis) {
        long end = System.currentTimeMillis() + timeoutMillis;
        while (System.currentTimeMillis() < end) {
            if (session != null) return true;
            main.post(() -> {
                if (session != null) return;
                if (connectPort <= 0) {
                    if (connectionDiscovery == null) startConnectionDiscoveryOnMain();
                } else if (!connectBusy) {
                    connect();
                }
            });
            try {
                Thread.sleep(1000L);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                return false;
            }
        }
        return session != null;
    }

    public void shutdown() {
        running.set(false);
        main.post(() -> {
            try { if (pairingDiscovery != null) pairingDiscovery.close(); } catch (Exception ignored) { }
            try { if (connectionDiscovery != null) connectionDiscovery.close(); } catch (Exception ignored) { }
            pairingDiscovery = null;
            connectionDiscovery = null;
        });
        WadbSession s = session;
        session = null;
        if (s != null) {
            try { s.close(); } catch (Exception ignored) { }
        }
        io.shutdownNow();
    }

    private void status(String text, int color) {
        main.post(() -> listener.onStatus(text, color));
    }

    private void log(String line) {
        main.post(() -> listener.onLog(line));
    }
}
