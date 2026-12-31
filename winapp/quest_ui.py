# -*- coding: utf-8 -*-
"""PryanikQuestROOT — настольный UI для Meta Quest 3S (panther).

Красивое окно: при подключении шлема показывает его переднюю часть,
данные устройства (модель, ядро, сборка, boot id, батарея, SELinux, root, Wi-Fi ADB)
и позволяет запустить root по USB или Wi-Fi с живым логом.

Запуск:  python winapp/quest_ui.py   (или quest_ui.bat), либо собранный PryanikQuestROOT-1.0.2.exe.
Нужны:   Python 3.9+, tkinter, Pillow, adb в PATH (для exe всё уже внутри).
"""
import json
import os
import queue
import re
import shutil
import subprocess
import sys
import threading
import time
import urllib.request
from pathlib import Path

import tkinter as tk
from tkinter import font as tkfont
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageTk

APP_VERSION = "1.0.2"

# В собранном PyInstaller .exe ресурсы лежат в _MEIPASS, а exe — в BASE_DIR.
if getattr(sys, "frozen", False):
    BASE_DIR = Path(sys.executable).resolve().parent
    RES_DIR = Path(getattr(sys, "_MEIPASS", str(BASE_DIR)))
    CACHE_DIR = Path(os.environ.get("LOCALAPPDATA") or str(Path.home())) / "PryanikQuestROOT" / "cache"
else:
    BASE_DIR = Path(__file__).resolve().parent
    RES_DIR = BASE_DIR
    CACHE_DIR = BASE_DIR / "_cache"

ASSETS_DIR = RES_DIR / "ui_assets"
HERO_PATH = ASSETS_DIR / "quest3s_front.png"
ICON_PATH = ASSETS_DIR / "app_icon.ico"

if os.name == "nt":
    try:
        import ctypes
        ctypes.windll.shcore.SetProcessDpiAwareness(1)
    except Exception:
        pass

# ------------------------------------------------------------------ палитра
BG = "#070c16"
CARD = "#101a2e"
CARD_EDGE = "#1f2e48"
LINE = "#22304a"
LOGBG = "#0a1222"
TEXT = "#e9effa"
MUTED = "#8195b5"
DIM = "#5d7193"
CYAN = "#22d3ee"
GREEN = "#34d399"
AMBER = "#fbbf24"
RED = "#f87171"
VIOLET = "#818cf8"

CYAN_RGB = (34, 211, 238)
GREEN_RGB = (52, 211, 153)
AMBER_RGB = (251, 191, 36)

WIN_W, WIN_H = 960, 520
HERO_W, HERO_H = 330, 273

DEVICE_BUILD = "4183210031400610"
DEVICE_KERNEL = "5.10.252-ge3ce31dc3774"

REPO = "pryanik-corp/PryanikQuestROOT"
APP_PKG = "com.pryanik.questroot"
LATEST_API = "https://api.github.com/repos/%s/releases/latest" % REPO


def parse_ver(s):
    nums = [int(x) for x in re.findall(r"\d+", s or "")[:4]]
    while len(nums) > 1 and nums[-1] == 0:
        nums.pop()
    return tuple(nums)


def fetch_latest_release():
    """Возвращает (tag, version_tuple, apk_url) последнего релиза GitHub."""
    try:
        req = urllib.request.Request(LATEST_API, headers={
            "User-Agent": "PryanikQuestROOT-UI",
            "Accept": "application/vnd.github+json",
        })
        with urllib.request.urlopen(req, timeout=10) as r:
            data = json.loads(r.read().decode("utf-8"))
    except Exception:
        return None, (), None
    tag = (data.get("tag_name") or "").strip()
    url = None
    for a in data.get("assets") or []:
        if (a.get("name") or "").lower().endswith(".apk"):
            url = a.get("browser_download_url")
            break
    return tag, parse_ver(tag), url


def download_file(url, dest):
    req = urllib.request.Request(url, headers={"User-Agent": "PryanikQuestROOT-UI"})
    with urllib.request.urlopen(req, timeout=60) as r, open(dest, "wb") as f:
        while True:
            chunk = r.read(65536)
            if not chunk:
                break
            f.write(chunk)


def find_adb():
    bundled = RES_DIR / "adb.exe" if os.name == "nt" else RES_DIR / "adb"
    if bundled.exists():
        return str(bundled)
    exe = shutil.which("adb")
    if exe:
        return exe
    for cand in (BASE_DIR / "platform-tools" / "adb.exe", BASE_DIR / "adb.exe", BASE_DIR / "platform-tools" / "adb"):
        if cand.exists():
            return str(cand)
    return "adb"


ADB = find_adb()
NO_WINDOW = subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0


def run_adb(args, timeout=8):
    try:
        p = subprocess.run([ADB, *args], stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                           timeout=timeout, creationflags=NO_WINDOW)
        return p.stdout.decode("utf-8", "replace")
    except subprocess.TimeoutExpired:
        return "adb: таймаут %d с" % timeout
    except Exception as e:
        return "adb: ошибка: %s" % e


def is_wifi_serial(s):
    # ip:port, либо mDNS-имя беспроводной отладки (adb-<serial>-<id>._adb-tls-connect._tcp)
    return ":" in s or "_adb-tls-connect" in s or s.endswith("._tcp")


# ------------------------------------------------------------------ PIL-помощники
def rounded_photo(w, h, radius, fill, outline=None, ow=0, ss=3):
    img = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([0, 0, w * ss - 1, h * ss - 1], radius=radius * ss, fill=fill,
                        outline=outline, width=int(ow * ss))
    img = img.resize((w, h), Image.LANCZOS)
    return ImageTk.PhotoImage(img)


def glow_layer(w, h, rgb, peak=185):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx, cy = w / 2.0, h / 2.0 + 2
    rx, ry = w * 0.64, h * 0.58
    r, g, b = rgb
    for y in range(h):
        dy = (y - cy) / ry
        for x in range(w):
            dx = (x - cx) / rx
            d2 = dx * dx + dy * dy
            if d2 < 1.0:
                a = int(peak * (1.0 - d2) ** 1.6)
                if a > 0:
                    px[x, y] = (r, g, b, a)
    return img.filter(ImageFilter.GaussianBlur(14))


# ------------------------------------------------------------------ кнопка со скруглением
class RButton(tk.Canvas):
    def __init__(self, master, text, command, w=176, h=46, r=15, color=CYAN, hover="#67e8f9",
                 fg="#04202a", bg=BG, font=None):
        super().__init__(master, width=w, height=h, bg=bg, highlightthickness=0, bd=0)
        self.command = command
        self.enabled = True
        self._hovered = False
        self._bw, self._bh = w, h
        self._fg = fg
        self._imgs = {
            "normal": rounded_photo(w, h, r, color, outline=(255, 255, 255, 46), ow=1),
            "hover": rounded_photo(w, h, r, hover, outline=(255, 255, 255, 80), ow=1),
            "dis": rounded_photo(w, h, r, "#1c2a42", outline="#2a3d5c", ow=1),
        }
        self._img_item = self.create_image(0, 0, anchor="nw", image=self._imgs["normal"])
        self._txt_item = self.create_text(w // 2, h // 2, text=text, font=font, fill=fg)
        self.bind("<Enter>", self._on_enter)
        self.bind("<Leave>", self._on_leave)
        self.bind("<Button-1>", self._on_click)
        self.configure(cursor="hand2")

    def _paint(self):
        if not self.enabled:
            self.itemconfigure(self._img_item, image=self._imgs["dis"])
            self.itemconfigure(self._txt_item, fill=DIM)
        else:
            self.itemconfigure(self._img_item, image=self._imgs["hover" if self._hovered else "normal"])
            self.itemconfigure(self._txt_item, fill=self._fg)

    def _on_enter(self, _e):
        self._hovered = True
        self._paint()

    def _on_leave(self, _e):
        self._hovered = False
        self._paint()

    def _on_click(self, _e):
        if self.enabled and self.command:
            self.command()

    def set_enabled(self, en):
        self.enabled = bool(en)
        self.configure(cursor="hand2" if en else "arrow")
        self._paint()


# ------------------------------------------------------------------ приложение
class QuestApp:
    def __init__(self, root, shot_path=None):
        self.root = root
        self.shot_path = shot_path
        root.title("PryanikQuestROOT v%s — Meta Quest 3S" % APP_VERSION)
        root.configure(bg=BG)
        root.geometry("%dx%d" % (WIN_W, WIN_H))
        root.resizable(False, False)
        try:
            root.iconbitmap(default=str(ICON_PATH) if ICON_PATH.exists() else "")
        except Exception:
            pass

        # шрифты
        self.f_h1 = tkfont.Font(family="Segoe UI", size=18, weight="bold")
        self.f_sub = tkfont.Font(family="Segoe UI", size=8)
        self.f_btn = tkfont.Font(family="Segoe UI", size=10, weight="bold")
        self.f_pill = tkfont.Font(family="Segoe UI", size=9, weight="bold")
        self.f_dev = tkfont.Font(family="Segoe UI", size=12, weight="bold")
        self.f_small = tkfont.Font(family="Segoe UI", size=8)
        self.f_lbl = tkfont.Font(family="Segoe UI", size=8)
        self.f_val = tkfont.Font(family="Segoe UI", size=8, weight="bold")
        self.f_log = tkfont.Font(family="Consolas", size=8)
        self.f_h2 = tkfont.Font(family="Segoe UI", size=9, weight="bold")

        self.q = queue.Queue()
        self.refresh_evt = threading.Event()
        self.busy = False
        self.stop_flag = False
        self.state = {"status": "none", "info": {}}
        self.pulse_frames = None
        self.pulse_i = 0
        self.pill_cache = {}
        self._hero_cache = {}
        self._last_status = None
        self._last_serial = None
        self._rel_tag = None
        self._rel_ver = ()
        self._rel_url = None
        self._rel_at = 0.0
        self._rel_loading = False
        self._installing = False
        self._last_install = None

        self._build_ui()
        self._load_hero()

        threading.Thread(target=self._poll_loop, daemon=True).start()
        self.root.after(80, self._drain)
        self.root.after(300, self._pulse_tick)
        self.root.protocol("WM_DELETE_WINDOW", self._on_close)

        if shot_path:
            self.root.after(4200, self._do_shot)

    # ---------------------------------------------------------- построение UI
    def _build_ui(self):
        # -------- левая карточка: передняя часть шлема + статус
        self.left = tk.Canvas(self.root, width=360, height=480, bg=BG, highlightthickness=0)
        self.left.place(x=20, y=20)
        self.left_bg = rounded_photo(360, 480, 22, CARD, outline=CARD_EDGE, ow=1)
        self.left.create_image(0, 0, anchor="nw", image=self.left_bg)

        self.hero_item = self.left.create_image(180, 156, anchor="center")
        self.hero_placeholder = tk.PhotoImage(width=HERO_W, height=HERO_H)

        self.pill_item = self.left.create_image(180, 322, anchor="center")
        self.pill_dot = self.left.create_oval(60, 315, 74, 329, fill=MUTED, outline="")
        self.pill_text = self.left.create_text(86, 322, anchor="w", text="Поиск шлема…",
                                               font=self.f_pill, fill=TEXT)

        self.dev_title = self.left.create_text(180, 362, text="Шлем не найден", font=self.f_dev, fill=TEXT)
        self.dev_sub = self.left.create_text(180, 384, text="Подключите шлем по USB",
                                             font=self.f_small, fill=MUTED)

        self.left.create_line(44, 402, 316, 402, fill=LINE)
        self.left.create_text(180, 420, text="Root рантаймовый — разделы не изменяются.",
                              font=self.f_small, fill=DIM)
        self.left.create_text(180, 440, text="После перезагрузки шлема root пропадёт.",
                              font=self.f_small, fill=DIM)
        self.left.create_text(180, 464, text="Проба KASLR  →  эксплойт  →  Magisk",
                              font=self.f_h2, fill=LINE)

        # -------- правая часть: заголовок
        self.header = tk.Canvas(self.root, width=550, height=62, bg=BG, highlightthickness=0)
        self.header.place(x=392, y=14)
        self.header.create_text(0, 0, anchor="nw", text="PryanikQuestROOT",
                                font=self.f_h1, fill=TEXT)
        self.header.create_text(548, 7, anchor="ne", text="v" + APP_VERSION,
                                font=self.f_pill, fill=MUTED)
        self.header.create_text(2, 42, anchor="nw",
                                text="Meta Quest 3S  ·  build %s  ·  kernel %s" % (DEVICE_BUILD, DEVICE_KERNEL),
                                font=self.f_sub, fill=MUTED)

        # -------- карточка устройства
        self.info = tk.Canvas(self.root, width=550, height=232, bg=BG, highlightthickness=0)
        self.info.place(x=392, y=78)
        self.info_bg = rounded_photo(550, 232, 20, CARD, outline=CARD_EDGE, ow=1)
        self.info.create_image(0, 0, anchor="nw", image=self.info_bg)
        self.info.create_text(22, 12, anchor="nw", text="Устройство", font=self.f_h2, fill=MUTED)

        rows = [
            ("model", "Модель"),
            ("kernel", "Ядро"),
            ("build", "Сборка"),
            ("boot", "Boot ID"),
            ("batt", "Батарея"),
            ("selinux", "SELinux"),
            ("root", "Root"),
            ("wifi", "Wi-Fi ADB"),
            ("app", "Приложение"),
        ]
        self.row_items = {}
        y = 38
        for key, label in rows:
            self.info.create_text(22, y, anchor="w", text=label, font=self.f_lbl, fill=MUTED)
            it = self.info.create_text(160, y, anchor="w", text="—", font=self.f_val, fill=DIM)
            self.row_items[key] = it
            y += 21

        # -------- кнопки
        self.buttons = tk.Canvas(self.root, width=550, height=42, bg=BG, highlightthickness=0)
        self.buttons.place(x=392, y=316)
        self.btn_usb = RButton(self.buttons, "Root по USB", lambda: self._ask_root("usb"),
                               w=176, h=42, color="#2dd4bf", hover="#5eead4", fg="#03231f",
                               font=self.f_btn)
        self.btn_usb.place(x=0, y=0)
        self.btn_wifi = RButton(self.buttons, "Root по Wi-Fi", lambda: self._ask_root("wifi"),
                                w=176, h=42, color="#818cf8", hover="#a5b4fc", fg="#0c1130",
                                font=self.f_btn)
        self.btn_wifi.place(x=187, y=0)
        self.btn_refresh = RButton(self.buttons, "Обновить", self._on_refresh,
                                   w=176, h=42, color="#24344f", hover="#31456a", fg="#dbe6f7",
                                   font=self.f_btn)
        self.btn_refresh.place(x=374, y=0)
        self.btn_usb.set_enabled(False)
        self.btn_wifi.set_enabled(False)

        # -------- лог
        self.logc = tk.Canvas(self.root, width=550, height=130, bg=BG, highlightthickness=0)
        self.logc.place(x=392, y=366)
        self.logc_bg = rounded_photo(550, 130, 20, CARD, outline=CARD_EDGE, ow=1)
        self.logc.create_image(0, 0, anchor="nw", image=self.logc_bg)
        self.logc.create_text(20, 10, anchor="nw", text="Лог", font=self.f_h2, fill=MUTED)
        self.copy_lbl = self.logc.create_text(530, 10, anchor="ne", text="копировать",
                                              font=self.f_small, fill=DIM)
        self.logc.tag_bind(self.copy_lbl, "<Button-1>", lambda _e: self._copy_log())
        self.logc.tag_bind(self.copy_lbl, "<Enter>", lambda _e: self.logc.itemconfigure(self.copy_lbl, fill=CYAN))
        self.logc.tag_bind(self.copy_lbl, "<Leave>", lambda _e: self.logc.itemconfigure(self.copy_lbl, fill=DIM))

        self.log_frame = tk.Frame(self.logc, bg=LOGBG, highlightthickness=1, highlightbackground="#1d2c46")
        self.log = tk.Text(self.log_frame, bg=LOGBG, fg="#c9d8ee", bd=0, highlightthickness=0,
                           font=self.f_log, wrap="word", insertbackground=TEXT, padx=10, pady=8,
                           state="disabled")
        sb = tk.Scrollbar(self.log_frame, command=self.log.yview, bg=CARD, troughcolor=LOGBG,
                          bd=0, highlightthickness=0, activebackground="#31456a", width=12)
        self.log.configure(yscrollcommand=sb.set)
        self.log.pack(side="left", fill="both", expand=True)
        sb.pack(side="right", fill="y")
        self.logc.create_window(12, 30, anchor="nw", width=526, height=92, window=self.log_frame)

        self._append_log("[UI] Готов. Подключите шлем по USB и разрешите отладку.")

    # ---------------------------------------------------------- герой (передняя часть шлема)
    def _load_hero(self):
        if not HERO_PATH.exists():
            self.hero_rgba = Image.new("RGBA", (HERO_W, HERO_H), (0, 0, 0, 0))
        else:
            src = Image.open(HERO_PATH).convert("RGBA")
            self.hero_rgba = src.resize((HERO_W, HERO_H), Image.LANCZOS)

        # приглушённая (серая) версия для состояния «не подключён»
        r, g, b, a = self.hero_rgba.split()
        rgb = Image.merge("RGB", (r, g, b))
        rgb = ImageEnhance.Color(rgb).enhance(0.06)
        rgb = ImageEnhance.Brightness(rgb).enhance(0.52)
        a2 = a.point(lambda v: int(v * 0.55))
        dim = Image.merge("RGBA", rgb.split() + (a2,))
        self.dim_photo = ImageTk.PhotoImage(dim)

        self.left.itemconfigure(self.hero_item, image=self.dim_photo)

    def _get_frames(self, rgb_tuple):
        frames = self._hero_cache.get(rgb_tuple)
        if frames is not None:
            return frames
        glow = glow_layer(HERO_W, HERO_H, rgb_tuple)
        frames = []
        for s in (0.35, 0.6, 0.85, 1.0, 0.85, 0.6):
            g2 = glow.copy()
            a = g2.getchannel("A").point(lambda v, s=s: int(v * s))
            g2.putalpha(a)
            comp = Image.alpha_composite(g2, self.hero_rgba)
            frames.append(ImageTk.PhotoImage(comp))
        self._hero_cache[rgb_tuple] = frames
        return frames

    # ---------------------------------------------------------- опрос ADB
    def _poll_loop(self):
        while not self.stop_flag:
            if self.busy:
                time.sleep(0.3)
                continue
            try:
                st = self._collect_state()
            except Exception as e:  # noqa
                st = {"status": "none", "info": {}, "error": str(e)}
            self.q.put(("state", st))
            self.refresh_evt.wait(2.2)
            self.refresh_evt.clear()

    def _collect_state(self):
        out = run_adb(["devices"])
        entries = []
        for line in out.splitlines()[1:]:
            line = line.strip()
            if not line:
                continue
            parts = line.split()
            if len(parts) >= 2:
                entries.append((parts[0], parts[1]))
        if not entries:
            return {"status": "none", "info": {}}

        devices = [e for e in entries if e[1] == "device"]
        if not devices:
            if any(e[1] == "unauthorized" for e in entries):
                return {"status": "unauthorized", "info": {}}
            if any(e[1] == "offline" for e in entries):
                return {"status": "offline", "info": {}}
            return {"status": "none", "info": {}}

        usb = [e for e in devices if not is_wifi_serial(e[0])]
        wifi = [e for e in devices if is_wifi_serial(e[0])]
        wifi_ip = [e for e in wifi if ":" in e[0]]
        wifi_mdns = [e for e in wifi if ":" not in e[0]]
        wifi_pick = wifi_ip or wifi_mdns
        serial = usb[0][0] if usb else (wifi_ip[0][0] if wifi_ip else devices[0][0])

        cmd = "\n".join([
            "echo BOOT_ID=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)",
            "echo MODEL=$(getprop ro.product.device 2>/dev/null)",
            "echo KERNEL=$(uname -r 2>/dev/null)",
            "echo BUILD=$(getprop ro.build.version.incremental 2>/dev/null)",
            "echo BATT=$(dumpsys battery 2>/dev/null | awk '/ level:/ {print $2}')",
            "echo ENFORCE=$(getenforce 2>/dev/null)",
            "echo ID=$(id)",
            "echo SU=$(timeout 5 su -c id 2>/dev/null | head -n 1)",
            "echo WLAN=$(ip -f inet addr show wlan0 2>/dev/null | awk '/inet / {print $2}')",
            "echo QROOT_VER=$(dumpsys package com.pryanik.questroot 2>/dev/null | grep -m1 versionName | cut -d= -f2)",
        ])
        info_out = run_adb(["-s", serial, "shell", cmd], timeout=10)
        info = {}
        for line in info_out.splitlines():
            m = re.match(r"^([A-Z_]+)=(.*)$", line.strip())
            if m:
                info[m.group(1)] = m.group(2).strip()
        return {
            "status": "device",
            "serial": serial,
            "usb_serial": usb[0][0] if usb else "",
            "wifi_serial": wifi_pick[0][0] if wifi_pick else "",
            "info": info,
        }

    # ---------------------------------------------------------- обновление интерфейса
    def _drain(self):
        try:
            for _ in range(60):
                kind, payload = self.q.get_nowait()
                if kind == "state":
                    self._apply_state(payload)
                elif kind == "log":
                    self._append_log(payload)
                elif kind == "task_done":
                    self._on_task_done(payload)
        except queue.Empty:
            pass
        self.root.after(80, self._drain)

    def _pill(self, fill, outline):
        key = (fill, outline)
        img = self.pill_cache.get(key)
        if img is None:
            img = rounded_photo(300, 36, 18, fill, outline=outline, ow=1)
            self.pill_cache[key] = img
        return img

    def _set_row(self, key, text, color=TEXT):
        self.info.itemconfigure(self.row_items[key], text=text, fill=color)

    def _apply_state(self, st):
        self.state = st
        status = st.get("status")
        info = st.get("info", {}) or {}
        serial = st.get("serial", "")

        # запись в лог при смене состояния подключения
        if status == "device" and (self._last_status != "device" or self._last_serial != serial):
            self._append_log("[UI] Шлем подключён: %s  ·  Boot %s" % (serial, (info.get("BOOT_ID") or "")[:8]))
        elif status != "device" and self._last_status == "device":
            self._append_log("[UI] Шлем отключён.")
        elif status == "unauthorized" and self._last_status != "unauthorized":
            self._append_log("[UI] Шлем найден, но USB-отладка не разрешена на шлеме.")
        self._last_status = status
        self._last_serial = serial if status == "device" else None

        if status == "device":
            su = info.get("SU", "")
            idt = info.get("ID", "")
            root_active = su.startswith("uid=0") or "uid=0" in idt
            model = info.get("MODEL", "")
            kernel = info.get("KERNEL", "")
            build = info.get("BUILD", "")
            boot = info.get("BOOT_ID", "")
            batt = info.get("BATT", "")
            enf = info.get("ENFORCE", "")
            wlan = info.get("WLAN", "").split("/")[0]
            compat = (model == "panther" and kernel == DEVICE_KERNEL and build == DEVICE_BUILD)

            if root_active:
                self.left.itemconfigure(self.pill_item,
                                        image=self._pill("#0f2b26", "#1c5c4d"))
                self.left.itemconfigure(self.pill_dot, fill=GREEN, outline="")
                self.left.itemconfigure(self.pill_text, text="Шлем подключён  ·  ROOT активен", fill="#86efac")
                frames = self._get_frames(GREEN_RGB)
            else:
                self.left.itemconfigure(self.pill_item,
                                        image=self._pill("#0f2536", "#1e4e6e"))
                self.left.itemconfigure(self.pill_dot, fill=CYAN, outline="")
                self.left.itemconfigure(self.pill_text, text="Шлем подключён", fill="#a5f3fc")
                frames = self._get_frames(CYAN_RGB)
            self.pulse_frames = frames
            self.left.itemconfigure(self.hero_item, image=frames[self.pulse_i % len(frames)])

            model_title = "Meta Quest 3S  ·  panther" if model == "panther" else (model or "Устройство")
            self.left.itemconfigure(self.dev_title, text=model_title, fill=TEXT)
            sub = serial
            if boot:
                sub += "  ·  Boot " + boot[:8]
            self.left.itemconfigure(self.dev_sub, text=sub, fill=MUTED)

            self._set_row("model", "Meta Quest 3S (panther)" if model == "panther" else (model or "—"),
                          GREEN if compat else AMBER)
            self._set_row("kernel", kernel or "—", TEXT)
            self._set_row("build", build or "—", TEXT)
            self._set_row("boot", boot[:8] if boot else "—", TEXT)
            self._set_row("batt", (batt + "%") if batt else "—", TEXT)
            self._set_row("selinux", enf or "—", GREEN if enf == "Permissive" else TEXT)
            if root_active:
                self._set_row("root", "активен", GREEN)
            else:
                self._set_row("root", "не получен", "#93a5c4")
            ws = st.get("wifi_serial", "")
            if ws:
                self._set_row("wifi", ws, GREEN)
            elif wlan:
                self._set_row("wifi", "выкл  ·  IP " + wlan, "#93a5c4")
            else:
                self._set_row("wifi", "выключен", DIM)

            qv = info.get("QROOT_VER", "")
            self._show_app_row(qv)
            self._maybe_update_app(serial, qv)

            self.btn_usb.set_enabled(not self.busy)
            self.btn_wifi.set_enabled(not self.busy)

        elif status == "unauthorized":
            self._set_offline(
                "Ожидает разрешения", "Подтвердите USB-отладку на шлеме",
                AMBER, AMBER_RGB, "#2e2610", "#66541a", "#fde68a")
        elif status == "offline":
            self._set_offline(
                "Шлем offline", "Переподключите кабель или включите отладку",
                AMBER, AMBER_RGB, "#2e2610", "#66541a", "#fde68a")
        else:
            self._set_offline(
                "Шлем не найден", "Подключите шлем по USB и разрешите отладку",
                MUTED, None, "#152135", "#263956", "#9fb3d1")

    def _set_offline(self, pill_text, subtitle, dot_color, glow_rgb, pill_fill, pill_edge, pill_fg):
        self.pulse_frames = None
        self.left.itemconfigure(self.pill_item, image=self._pill(pill_fill, pill_edge))
        self.left.itemconfigure(self.pill_dot, fill=dot_color, outline="")
        self.left.itemconfigure(self.pill_text, text=pill_text, fill=pill_fg)
        self.left.itemconfigure(self.hero_item, image=self.dim_photo)
        self.left.itemconfigure(self.dev_title, text="Шлем не подключён", fill=TEXT)
        self.left.itemconfigure(self.dev_sub, text=subtitle, fill=MUTED)
        for key in ("model", "kernel", "build", "boot", "batt", "selinux", "root", "wifi", "app"):
            self._set_row(key, "—", DIM)
        self.btn_usb.set_enabled(False)
        self.btn_wifi.set_enabled(False)

    def _pulse_tick(self):
        if self.pulse_frames and self.state.get("status") == "device":
            self.pulse_i = (self.pulse_i + 1) % len(self.pulse_frames)
            self.left.itemconfigure(self.hero_item, image=self.pulse_frames[self.pulse_i])
        self.root.after(260, self._pulse_tick)

    # ---------------------------------------------------------- приложение на шлеме
    def _show_app_row(self, ver):
        if ver:
            vt = parse_ver(ver)
            if self._rel_tag and self._rel_ver and vt < self._rel_ver:
                self._set_row("app", "v%s → %s" % (ver, self._rel_tag), AMBER)
            elif self._rel_tag:
                self._set_row("app", "v%s  ✓" % ver, GREEN)
            else:
                self._set_row("app", "v%s" % ver, TEXT)
        else:
            self._set_row("app", "не установлено", AMBER)

    def _refresh_release_bg(self):
        if self._rel_loading:
            return
        self._rel_loading = True

        def work():
            tag, vt, url = fetch_latest_release()
            self._rel_loading = False
            self._rel_at = time.time()
            if tag and url:
                changed = tag != self._rel_tag
                self._rel_tag, self._rel_ver, self._rel_url = tag, vt, url
                if changed:
                    self.q.put(("log", "[UI] GitHub: последний релиз %s" % tag))

        threading.Thread(target=work, daemon=True).start()

    def _maybe_update_app(self, serial, ver):
        if self._installing or self.busy or not serial:
            return
        if time.time() - self._rel_at > 300:
            self._refresh_release_bg()
        tag = self._rel_tag
        if not tag or not self._rel_url:
            return
        outdated = (not ver) or (parse_ver(ver) < self._rel_ver)
        if not outdated:
            return
        now = time.time()
        if self._last_install and self._last_install[0] == serial and \
                self._last_install[1] == tag and now - self._last_install[2] < 120:
            return
        self._last_install = (serial, tag, now)
        self._installing = True
        was = ("v" + ver) if ver else "не установлено"
        self.q.put(("log", "[UI] PryanikQuestROOT на шлеме: %s — качаю %s с GitHub…" % (was, tag)))
        threading.Thread(target=self._install_app_bg, args=(serial, tag, self._rel_url), daemon=True).start()

    def _install_app_bg(self, serial, tag, url):
        try:
            cache = CACHE_DIR
            cache.mkdir(parents=True, exist_ok=True)
            dst = cache / ("PryanikQuestROOT-%s.apk" % tag)
            if not dst.exists() or dst.stat().st_size == 0:
                tmp = dst.with_name(dst.name + ".part")
                download_file(url, tmp)
                os.replace(tmp, dst)
                self.q.put(("log", "[UI] Скачано: %s (%d байт). Устанавливаю…" % (dst.name, dst.stat().st_size)))
            else:
                self.q.put(("log", "[UI] Беру из кэша: %s. Устанавливаю…" % dst.name))
            out = run_adb(["-s", serial, "install", "-r", str(dst)], timeout=180)
            lines = [ln.strip() for ln in out.splitlines() if ln.strip()]
            tail = " | ".join(lines[-2:]) if lines else "нет ответа"
            self.q.put(("log", "[UI] Установка: %s" % tail))
            if "Success" in out:
                self.q.put(("log", "[UI] PryanikQuestROOT %s установлен на шлем." % tag))
                grant = run_adb(["-s", serial, "shell", "pm", "grant", APP_PKG, "android.permission.WRITE_SECURE_SETTINGS"], timeout=30)
                self.q.put(("log", "[UI] WRITE_SECURE_SETTINGS: %s" % (grant.strip() or "выдано")))
        except Exception as e:
            self.q.put(("log", "[UI] Автообновление приложения не удалось: %s" % e))
        finally:
            self._installing = False
            self.refresh_evt.set()

    # ---------------------------------------------------------- лог
    def _append_log(self, text):
        self.log.configure(state="normal")
        self.log.insert("end", text + "\n")
        try:
            lines = int(self.log.index("end-1c").split(".")[0])
            if lines > 1600:
                self.log.delete("1.0", "%d.0" % (lines - 1600))
        except Exception:
            pass
        self.log.see("end")
        self.log.configure(state="disabled")

    def _copy_log(self):
        try:
            txt = self.log.get("1.0", "end-1c")
            self.root.clipboard_clear()
            self.root.clipboard_append(txt)
        except Exception:
            pass

    # ---------------------------------------------------------- действия
    def _on_refresh(self):
        self._append_log("[UI] Обновляю состояние…")
        self.refresh_evt.set()

    def _ask_root(self, mode):
        if self.busy:
            return
        if self.state.get("status") != "device":
            self._append_log("[UI] Шлем не подключён — root не запускаю.")
            return
        if mode == "usb":
            self._start_root("usb")
            return
        # диалог ввода IP
        dlg = tk.Toplevel(self.root)
        dlg.title("Root по Wi-Fi")
        dlg.configure(bg=CARD)
        dlg.resizable(False, False)
        dlg.transient(self.root)
        dlg.grab_set()
        w, h = 400, 190
        self.root.update_idletasks()
        x = self.root.winfo_rootx() + (WIN_W - w) // 2
        y = self.root.winfo_rooty() + (WIN_H - h) // 2
        dlg.geometry("%dx%d+%d+%d" % (w, h, x, y))

        tk.Label(dlg, text="IP шлема", bg=CARD, fg=TEXT, font=self.f_h2).pack(anchor="w", padx=24, pady=(22, 6))
        prefill = ""
        wlan = (self.state.get("info") or {}).get("WLAN", "").split("/")[0]
        if wlan:
            prefill = wlan
        ent_var = tk.StringVar(value=prefill)
        ent = tk.Entry(dlg, textvariable=ent_var, bg="#0b1426", fg=TEXT, insertbackground=TEXT,
                       relief="flat", font=("Segoe UI", 12), highlightthickness=1,
                       highlightbackground="#2a3f61", highlightcolor=CYAN)
        ent.pack(fill="x", padx=24, ipady=7)
        ent.focus_set()
        ent.selection_range(0, "end")

        btns = tk.Frame(dlg, bg=CARD)
        btns.pack(fill="x", padx=24, pady=20)

        def ok(_e=None):
            ip = ent_var.get().strip()
            dlg.destroy()
            if not ip:
                self._append_log("[UI] IP не введён — отмена.")
                return
            self._start_root("wifi", ip)

        b1 = RButton(btns, "Запустить", ok, w=160, h=44, color="#818cf8", hover="#a5b4fc",
                     fg="#0c1130", bg=CARD, font=self.f_btn)
        b1.pack(side="left", padx=(0, 12))
        b2 = RButton(btns, "Отмена", dlg.destroy, w=140, h=44, color="#24344f", hover="#31456a",
                     fg="#dbe6f7", bg=CARD, font=self.f_btn)
        b2.pack(side="left")
        dlg.bind("<Return>", ok)
        dlg.bind("<Escape>", lambda _e: dlg.destroy())

    def _find_root_script(self):
        # exe: root.ps1 лежит внутри _MEIPASS; dev-режим: winapp/quest_ui.py -> root.ps1 в корне репозитория
        for cand in (RES_DIR / "root.ps1", BASE_DIR / "root.ps1", BASE_DIR.parent / "root.ps1"):
            if cand.exists():
                return cand
        return None

    def _start_root(self, mode, ip=None):
        if self.busy:
            return
        script = self._find_root_script()
        if script is None:
            self._append_log("[UI] Не найден root.ps1 рядом с приложением или в корне репозитория")
            return

        def _q(s):
            return str(s).replace("'", "''")

        ps = "[Console]::OutputEncoding=[System.Text.Encoding]::UTF8; & '%s' -Mode %s -AdbPath '%s'" % (
            _q(script), mode, _q(ADB))
        if mode == "wifi" and ip:
            ps += " -Ip '%s'" % _q(ip)
        ps += "; exit $LASTEXITCODE"
        args = ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", ps]
        self.busy = True
        self.btn_usb.set_enabled(False)
        self.btn_wifi.set_enabled(False)
        self._append_log("=" * 66)
        self._append_log("[UI] Запуск root.ps1 -Mode %s%s" % (mode, (" -Ip " + ip) if ip else ""))
        threading.Thread(target=self._run_proc, args=(args, str(script.parent)), daemon=True).start()

    @staticmethod
    def _dec_line(raw):
        try:
            return raw.decode("utf-8")
        except UnicodeDecodeError:
            return raw.decode("cp866", "replace")

    def _run_proc(self, args, cwd):
        try:
            p = subprocess.Popen(args, cwd=cwd, stdout=subprocess.PIPE,
                                 stderr=subprocess.STDOUT, creationflags=NO_WINDOW)
            for raw in iter(p.stdout.readline, b""):
                line = self._dec_line(raw).rstrip("\r\n")
                self.q.put(("log", line))
            rc = p.wait()
        except Exception as e:  # noqa
            self.q.put(("log", "[UI] Ошибка запуска: %s" % e))
            rc = -1
        self.q.put(("task_done", rc))

    def _on_task_done(self, rc):
        self.busy = False
        self._append_log("=" * 66)
        if rc == 0:
            self._append_log("[UI] Готово: код 0.")
        else:
            self._append_log("[UI] Процесс завершился с кодом %s." % rc)
        self.refresh_evt.set()

    # ---------------------------------------------------------- служебное
    def _do_shot(self):
        try:
            self.root.attributes("-topmost", True)
            self.root.lift()
            self.root.focus_force()
            self.root.update()
        except Exception:
            pass
        self.root.after(450, self._do_shot_grab)

    def _do_shot_grab(self):
        try:
            from PIL import ImageGrab
            self.root.update()
            x = self.root.winfo_rootx()
            y = self.root.winfo_rooty()
            w = self.root.winfo_width()
            h = self.root.winfo_height()
            img = ImageGrab.grab(bbox=(x, y, x + w, y + h))
            img.save(self.shot_path)
        except Exception as e:  # noqa
            self._append_log("[UI] Не удалось сделать скриншот: %s" % e)
        self.root.after(300, self._on_close)

    def _on_close(self):
        self.stop_flag = True
        try:
            self.root.destroy()
        except Exception:
            pass


def main():
    shot = None
    if "--shot" in sys.argv:
        i = sys.argv.index("--shot")
        if i + 1 < len(sys.argv):
            shot = sys.argv[i + 1]
    root = tk.Tk()
    QuestApp(root, shot_path=shot)
    root.mainloop()


if __name__ == "__main__":
    main()
