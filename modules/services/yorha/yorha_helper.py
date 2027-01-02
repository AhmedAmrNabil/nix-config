#!/usr/bin/env python3
# ported from: https://github.com/CalebFrums/yorha-terminal/tree/main/helper
"""Linux helper for the YoRHa Terminal wallpaper (protocol v8).

Provides pairing, media/volume keys, keyboard input dialog, app/script shortcuts
with custom icons, and background-sampled PC hardware stats over 127.0.0.1:47823.
"""

from __future__ import annotations

import argparse
import base64
import collections
import configparser
from dataclasses import dataclass
import glob
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import io
import json
import os
import re
import secrets
import select
import shlex
import shutil
import signal
import socket
import subprocess
import sys
import threading
import time
from typing import Any, Iterator, Literal, TypedDict
import urllib.error
import urllib.request
from urllib.parse import parse_qs, urlsplit

# ---------- constants & paths ----------

APP_NAME = "YoRHa Helper"
VERSION = 8
DEFAULT_PORT = 47823
MAX_KEYS = 8
MAX_APPS = 48
MAX_ICON_BYTES = 8 * 1024 * 1024
MAX_ICON_B64_LEN = 40_000
ICON_SIZE = 32

STATE_DIR = os.path.join(
    os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"),
    "yorha-helper",
)
KEY_FILE = os.path.join(STATE_DIR, "keys.txt")
APPS_FILE = os.path.join(STATE_DIR, "apps.json")
ICON_DIR = os.path.join(STATE_DIR, "icons")

BROWSE_SENTINEL = "__YORHA_BROWSE__"
SINK = "@DEFAULT_AUDIO_SINK@"

MEDIA_CMDS: dict[str, list[str]] = {
    "playpause": ["play-pause"],
    "next": ["next"],
    "prev": ["previous"],
    "stop": ["stop"],
}
WPCTL_VOLUME_CMDS: dict[str, list[str]] = {
    "volup": ["set-volume", "-l", "1.0", SINK, "5%+"],
    "voldown": ["set-volume", SINK, "5%-"],
    "mute": ["set-mute", SINK, "toggle"],
}
PACTL_VOLUME_CMDS: dict[str, list[str]] = {
    "volup": ["set-sink-volume", "@DEFAULT_SINK@", "+5%"],
    "voldown": ["set-sink-volume", "@DEFAULT_SINK@", "-5%"],
    "mute": ["set-sink-mute", "@DEFAULT_SINK@", "toggle"],
}

ORIGIN_RE = re.compile(
    r"null|file://.*|https?://(localhost|127\.0\.0\.1)(:\d+)?|https://calebfrums\.github\.io"
)
KEY_RE = re.compile(r"^[0-9a-f]{32}$")
CODE_RE = re.compile(r"^\d{6}$")
CONTROL_RE = re.compile(r"[\x00-\x1f\x7f-\x9f\u2028\u2029]")
WHITESPACE_RE = re.compile(r"\s+")
SCRIPT_EXTS = (".sh", ".bash", ".zsh", ".fish", ".py")

# ---------- localized strings (helper's own words, never the caller's) ----------

PAIR_TEXT: dict[str, tuple[str, str, str]] = {
    "en": (
        "Type the six-digit code that YoRHa Terminal shows on your desktop (SYSTEM > YORHA HELPER). "
        "If a website or anyone else gave you a code, press CANCEL.",
        "PAIR",
        "CANCEL",
    ),
    "de": (
        "Gib den sechsstelligen Code ein, den YoRHa Terminal auf deinem Desktop zeigt (SYSTEM > YORHA HELPER). "
        "Hat dir eine Website oder jemand anderes einen Code gegeben, drücke ABBRECHEN.",
        "KOPPELN",
        "ABBRECHEN",
    ),
    "fr": (
        "Tapez le code à six chiffres affiché par YoRHa Terminal sur votre bureau (SYSTÈME > YORHA HELPER). "
        "Si un site web ou quelqu'un d'autre vous a donné un code, appuyez sur ANNULER.",
        "ASSOCIER",
        "ANNULER",
    ),
    "es": (
        "Escribe el código de seis dígitos que YoRHa Terminal muestra en tu escritorio (SISTEMA > YORHA HELPER). "
        "Si una web o cualquier otra persona te dio un código, pulsa CANCELAR.",
        "VINCULAR",
        "CANCELAR",
    ),
    "pt": (
        "Digite o código de seis dígitos que o YoRHa Terminal mostra na sua área de trabalho (SISTEMA > YORHA HELPER). "
        "Se um site ou outra pessoa lhe deu um código, clique em CANCELAR.",
        "PAREAR",
        "CANCELAR",
    ),
    "ru": (
        "Введите шестизначный код, который YoRHa Terminal показывает на рабочем столе (СИСТЕМА > YORHA HELPER). "
        "Если код вам дал сайт или кто-то другой, нажмите ОТМЕНА.",
        "СВЯЗАТЬ",
        "ОТМЕНА",
    ),
    "ja": (
        "YoRHa Terminal がデスクトップに表示している6桁のコードを入力してください（システム > YORHA HELPER）。"
        "Webサイトや他の誰かから渡されたコードなら、キャンセルを押してください。",
        "ペアリング",
        "キャンセル",
    ),
    "ko": (
        "YoRHa Terminal이 바탕 화면에 표시한 6자리 코드를 입력하세요(시스템 > YORHA HELPER). "
        "웹사이트나 다른 사람이 알려 준 코드라면 취소를 누르세요.",
        "페어링",
        "취소",
    ),
    "zh": (
        "输入 YoRHa Terminal 在桌面上显示的六位数代码（系统 > YORHA HELPER）。"
        "如果代码来自网站或其他人，请按“取消”。",
        "配对",
        "取消",
    ),
}

# Order: cal, sched, order, app, title, done, cancel
ASK_TEXT: dict[str, tuple[str, str, str, str, str, str, str]] = {
    "en": ("CALENDAR", "WEEKLY SCHEDULE", "DAILY ORDERS", "APPS", "TITLE", "DONE", "CANCEL"),
    "de": ("KALENDER", "WOCHENPLAN", "TAGESBEFEHLE", "APPS", "TITEL", "ERLEDIGT", "ABBRECHEN"),
    "fr": ("CALENDRIER", "PLANNING DE LA SEMAINE", "ORDRES DU JOUR", "APPLIS", "TITRE", "FAIT", "ANNULER"),
    "es": ("CALENDARIO", "HORARIO SEMANAL", "ÓRDENES DIARIAS", "APPS", "TÍTULO", "HECHO", "CANCELAR"),
    "pt": ("CALENDÁRIO", "AGENDA SEMANAL", "ORDENS DIÁRIAS", "APPS", "TÍTULO", "FEITO", "CANCELAR"),
    "ru": ("КАЛЕНДАРЬ", "РАСПИСАНИЕ НЕДЕЛИ", "ЕЖЕДНЕВНЫЕ ПРИКАЗЫ", "ПРОГРАММЫ", "НАЗВАНИЕ", "ГОТОВО", "ОТМЕНА"),
    "ja": ("カレンダー", "週間スケジュール", "デイリー指令", "アプリ", "タイトル", "完了", "キャンセル"),
    "ko": ("캘린더", "주간 일정표", "일일 지령", "앱", "제목", "완료", "취소"),
    "zh": ("日历", "每周日程", "每日指令", "应用", "标题", "完成", "取消"),
}

PICK_TEXT: dict[str, tuple[str, str]] = {
    "en": ("YoRHa Helper // Add a shortcut to YoRHa Terminal", "Browse for a file..."),
    "de": ("YoRHa Helper // Verknüpfung zu YoRHa Terminal hinzufügen", "Nach Datei suchen..."),
    "fr": ("YoRHa Helper // Ajouter un raccourci à YoRHa Terminal", "Parcourir un fichier..."),
    "es": ("YoRHa Helper // Añadir un acceso directo a YoRHa Terminal", "Buscar un archivo..."),
    "pt": ("YoRHa Helper // Adicionar um atalho ao YoRHa Terminal", "Procurar um arquivo..."),
    "ru": ("YoRHa Helper // Добавить ярлык в YoRHa Terminal", "Выбрать файл..."),
    "ja": ("YoRHa Helper // YoRHa Terminal にショートカットを追加", "ファイルを参照..."),
    "ko": ("YoRHa Helper // YoRHa Terminal에 바로 가기 추가", "파일 찾아보기..."),
    "zh": ("YoRHa Helper // 向 YoRHa Terminal 添加快捷方式", "浏览文件..."),
}

PICK_ICON_TEXT: dict[str, str] = {
    "en": "YoRHa Helper // Choose an icon for a shortcut",
    "de": "YoRHa Helper // Symbol für eine Verknüpfung wählen",
    "fr": "YoRHa Helper // Choisir une icône pour un raccourci",
    "es": "YoRHa Helper // Elegir un icono para un acceso directo",
    "pt": "YoRHa Helper // Escolher um ícone para um atalho",
    "ru": "YoRHa Helper // Выбрать значок для ярлыка",
    "ja": "YoRHa Helper // ショートカットのアイコンを選択",
    "ko": "YoRHa Helper // 바로 가기 아이콘 선택",
    "zh": "YoRHa Helper // 为快捷方式选择图标",
}

CONFIRM_TEXT: dict[str, tuple[str, str]] = {
    "en": (
        "Run {file} without a window? You will not see it while it runs. "
        "If you did not ask for this in YoRHa Terminal, press CANCEL.",
        "NO WINDOW",
    ),
    "de": (
        "{file} ohne Fenster ausführen? Während es läuft, siehst du es nicht. "
        "Wenn du das nicht in YoRHa Terminal angefordert hast, drücke ABBRECHEN.",
        "OHNE FENSTER",
    ),
    "fr": (
        "Exécuter {file} sans fenêtre ? Vous ne le verrez pas pendant son exécution. "
        "Si vous ne l'avez pas demandé dans YoRHa Terminal, appuyez sur ANNULER.",
        "SANS FENÊTRE",
    ),
    "es": (
        "¿Ejecutar {file} sin ventana? No lo verás mientras se ejecuta. "
        "Si no lo pediste en YoRHa Terminal, pulsa CANCELAR.",
        "SIN VENTANA",
    ),
    "pt": (
        "Executar {file} sem janela? Você não o verá enquanto ele roda. "
        "Se você não pediu isso no YoRHa Terminal, clique em CANCELAR.",
        "SEM JANELA",
    ),
    "ru": (
        "Запускать {file} без окна? Пока он работает, вы его не увидите. "
        "Если вы не просили об этом в YoRHa Terminal, нажмите ОТМЕНА.",
        "БЕЗ ОКНА",
    ),
    "ja": (
        "{file} をウィンドウなしで実行しますか？実行中は表示されません。"
        "YoRHa Terminal で依頼していない場合は キャンセル を押してください。",
        "ウィンドウなし",
    ),
    "ko": (
        "{file}을(를) 창 없이 실행할까요? 실행되는 동안 보이지 않습니다. "
        "YoRHa Terminal에서 요청하지 않았다면 취소를 누르세요.",
        "창 없음",
    ),
    "zh": (
        "要在无窗口状态下运行 {file} 吗？运行期间你将看不到它。"
        "如果这不是你在 YoRHa Terminal 中发起的，请按“取消”。",
        "无窗口",
    ),
}

# ---------- data types ----------

DialogKind = Literal["pair", "input", "pick", "confirm"]


class AppRecord(TypedDict, total=False):
    id: str
    name: str
    path: str
    hidden: bool


class AppItemOut(TypedDict):
    id: str
    name: str
    kind: str
    missing: bool
    script: bool
    hidden: bool
    icon: str


class DriveStats(TypedDict):
    name: str
    label: str
    used: int
    total: int


class GpuStats(TypedDict):
    name: str
    load: float | None
    temp: float | None
    vram: int | None
    vramTotal: int | None
    power: float | None


@dataclass
class DialogResult:
    ok: bool
    text: str | None = None
    disconnected: bool = False
    missing_backend: bool = False


# ---------- utility helpers ----------


def clean_name(text: str, max_len: int) -> str:
    cleaned = WHITESPACE_RE.sub(" ", CONTROL_RE.sub(" ", text)).strip()
    return cleaned[:max_len].strip()


def shorten_filename(name: str, max_len: int = 60) -> str:
    if len(name) <= max_len:
        return name
    return f"{name[:28]}...{name[-28:]}"


def run_cmd(cmd: list[str], timeout: float = 3.0) -> str | None:
    try:
        proc = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return proc.stdout.rstrip("\n") if proc.returncode == 0 else None
    except (OSError, subprocess.TimeoutExpired):
        return None


def read_text(path: str) -> str | None:
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            return f.read().strip()
    except OSError:
        return None


def read_float(path: str, scale: float = 1.0) -> float | None:
    raw = read_text(path)
    if raw is None:
        return None
    try:
        return float(raw) / scale
    except ValueError:
        return None


def round_opt(value: float | None, digits: int = 0) -> float | int | None:
    if value is None:
        return None
    rounded = round(value, digits)
    return int(rounded) if digits == 0 else rounded


def data_dirs() -> list[str]:
    dirs: list[str] = [os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")]
    dirs.extend(os.environ.get("XDG_DATA_DIRS", "").split(":"))
    dirs.extend(
        [
            os.path.expanduser("~/.local/share/flatpak/exports/share"),
            "/var/lib/flatpak/exports/share",
            "/usr/local/share",
            "/usr/share",
        ]
    )
    return list(dict.fromkeys(d for d in dirs if d and os.path.isdir(d)))


def unescape_mount_path(path: str) -> str:
    return (
        path.replace("\\040", " ")
        .replace("\\011", "\t")
        .replace("\\012", "\n")
        .replace("\\134", "\\")
    )


def get_ask_text(lang: str, kind: str) -> tuple[str, str, str]:
    words = ASK_TEXT.get(lang, ASK_TEXT["en"])
    kinds = ("cal", "sched", "order", "app")
    if kind in kinds:
        head = f"{words[kinds.index(kind)]} // {words[4]}"
    else:
        head = words[4]
    return head, words[5], words[6]


# ---------- key storage ----------


class KeyStore:
    def __init__(self, key_file: str, max_keys: int = MAX_KEYS) -> None:
        self._key_file = key_file
        self._max_keys = max_keys
        self._lock = threading.Lock()
        self._keys: list[str] = self._load()

    def _load(self) -> list[str]:
        raw = read_text(self._key_file)
        if not raw:
            return []
        loaded: list[str] = []
        for line in raw.splitlines():
            k = line.strip().lower()
            if KEY_RE.fullmatch(k) and k not in loaded:
                loaded.append(k)
        return loaded[-self._max_keys :]

    def _save_locked(self) -> None:
        if not self._keys:
            try:
                os.remove(self._key_file)
            except FileNotFoundError:
                pass
            return
        os.makedirs(os.path.dirname(self._key_file), mode=0o700, exist_ok=True)
        tmp = f"{self._key_file}.{secrets.token_hex(4)}.tmp"
        fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                f.write("\n".join(self._keys) + "\n")
            os.replace(tmp, self._key_file)
        finally:
            if os.path.exists(tmp):
                try:
                    os.remove(tmp)
                except OSError:
                    pass

    def count(self) -> int:
        with self._lock:
            return len(self._keys)

    def has(self, key: str) -> bool:
        norm = key.strip().lower()
        if not KEY_RE.fullmatch(norm):
            return False
        with self._lock:
            return norm in self._keys

    def create(self) -> str:
        with self._lock:
            key = secrets.token_hex(16)
            self._keys.append(key)
            self._keys = self._keys[-self._max_keys :]
            self._save_locked()
            return key

    def remove(self, key: str) -> None:
        norm = key.strip().lower()
        with self._lock:
            if norm in self._keys:
                self._keys.remove(norm)
                self._save_locked()

    def clear(self) -> bool:
        with self._lock:
            had = bool(self._keys) or os.path.exists(self._key_file)
            self._keys.clear()
            self._save_locked()
            return had


# ---------- rate limiters & dialog slots ----------


class GateManager:
    """Separate per-dialog slots and cooldowns matching YoRHaHelper.ps1."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._open: dict[DialogKind, bool] = {
            "pair": False,
            "input": False,
            "pick": False,
            "confirm": False,
        }
        self._pair_next: float = 0.0
        self._pair_lock_until: float = 0.0
        self._pair_fails: int = 0
        self._input_next: float = 0.0
        self._pick_next: float = 0.0
        self._opened_times: collections.deque[float] = collections.deque()

    def acquire_pair(self) -> str | None:
        now = time.monotonic()
        with self._lock:
            if now < self._pair_lock_until:
                return "wait"
            if self._open["pair"] or now < self._pair_next:
                return "busy"
            self._open["pair"] = True
            return None

    def release_pair(self, matched: bool) -> None:
        now = time.monotonic()
        with self._lock:
            self._open["pair"] = False
            self._pair_next = now + 10.0
            if matched:
                self._pair_fails = 0
            else:
                self._pair_fails += 1
                if self._pair_fails >= 3:
                    self._pair_fails = 0
                    self._pair_lock_until = now + 600.0

    def acquire_input(self) -> bool:
        now = time.monotonic()
        with self._lock:
            if self._open["input"] or now < self._input_next:
                return False
            self._open["input"] = True
            return True

    def release_input(self) -> None:
        with self._lock:
            self._open["input"] = False
            self._input_next = time.monotonic() + 2.0

    def acquire_pick_or_confirm(self, kind: Literal["pick", "confirm"]) -> bool:
        now = time.monotonic()
        with self._lock:
            if self._open["pick"] or self._open["confirm"] or now < self._pick_next:
                return False
            self._open[kind] = True
            return True

    def release_pick_or_confirm(self, kind: Literal["pick", "confirm"]) -> None:
        with self._lock:
            self._open[kind] = False
            self._pick_next = time.monotonic() + 3.0

    def allow_open(self) -> bool:
        """At most 1 app launch per second and 10 per minute."""
        now = time.monotonic()
        with self._lock:
            while self._opened_times and now - self._opened_times[0] >= 60.0:
                self._opened_times.popleft()
            if len(self._opened_times) >= 10:
                return False
            if self._opened_times and now - self._opened_times[-1] < 1.0:
                return False
            self._opened_times.append(now)
            return True


# ---------- dialogs with hangup cancellation ----------


def _terminate_proc(proc: subprocess.Popen[str]) -> None:
    if proc.poll() is not None:
        return
    try:
        proc.terminate()
        proc.wait(timeout=1.0)
    except (OSError, subprocess.TimeoutExpired):
        try:
            proc.kill()
            proc.wait(timeout=1.0)
        except (OSError, subprocess.TimeoutExpired):
            pass


def run_dialog_watched(
    cmd: list[str],
    client_sock: socket.socket | None,
    timeout: float,
    min_accept_seconds: float = 0.0,
) -> DialogResult:
    """Run a GUI dialog subprocess and kill it immediately if the HTTP client disconnects."""
    try:
        proc = subprocess.Popen(
            cmd,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
        )
    except FileNotFoundError:
        return DialogResult(ok=False, missing_backend=True)
    except OSError:
        return DialogResult(ok=False)

    started = time.monotonic()
    deadline = started + timeout
    drained = 0
    disconnected = False

    try:
        while proc.poll() is None:
            now = time.monotonic()
            if now >= deadline:
                _terminate_proc(proc)
                return DialogResult(ok=False)

            if client_sock is not None:
                try:
                    readable, _, _ = select.select([client_sock], [], [], 0.2)
                    if readable:
                        chunk = client_sock.recv(4096)
                        if not chunk:
                            disconnected = True
                        else:
                            drained += len(chunk)
                            if drained > 65_536:
                                disconnected = True
                        if disconnected:
                            _terminate_proc(proc)
                            return DialogResult(ok=False, disconnected=True)
                except OSError:
                    _terminate_proc(proc)
                    return DialogResult(ok=False, disconnected=True)
            else:
                time.sleep(0.2)

        stdout, _ = proc.communicate(timeout=1.0)
        elapsed = time.monotonic() - started
        if proc.returncode == 0:
            if min_accept_seconds > 0 and elapsed < min_accept_seconds:
                # Guard against an accidental click-through right as a confirmation popped up.
                return DialogResult(ok=False)
            return DialogResult(ok=True, text=stdout.rstrip("\n"))
        return DialogResult(ok=False)
    except (OSError, subprocess.TimeoutExpired):
        _terminate_proc(proc)
        return DialogResult(ok=False)


def dialog_backend() -> Literal["zenity", "kdialog"] | None:
    if shutil.which("zenity"):
        return "zenity"
    if shutil.which("kdialog"):
        return "kdialog"
    return None


def dialog_ask(
    title: str,
    prompt: str,
    prefill: str,
    ok_label: str,
    cancel_label: str,
    client_sock: socket.socket | None,
    timeout: float,
) -> DialogResult:
    backend = dialog_backend()
    if backend == "zenity":
        cmd = [
            "zenity",
            "--entry",
            f"--title={title}",
            "--no-markup",
            f"--text={prompt}",
            f"--entry-text={prefill}",
            f"--ok-label={ok_label}",
            f"--cancel-label={cancel_label}",
        ]
    elif backend == "kdialog":
        cmd = [
            "kdialog",
            "--title",
            title,
            "--ok-label",
            ok_label,
            "--cancel-label",
            cancel_label,
            "--inputbox",
            prompt,
            prefill,
        ]
    else:
        return DialogResult(ok=False, missing_backend=True)
    return run_dialog_watched(cmd, client_sock, timeout)


def dialog_confirm(
    title: str,
    text: str,
    ok_label: str,
    cancel_label: str,
    client_sock: socket.socket | None,
    timeout: float = 90.0,
) -> DialogResult:
    backend = dialog_backend()
    if backend == "zenity":
        cmd = [
            "zenity",
            "--question",
            f"--title={title}",
            "--no-markup",
            f"--text={text}",
            f"--ok-label={ok_label}",
            f"--cancel-label={cancel_label}",
            "--default-cancel",
        ]
    elif backend == "kdialog":
        cmd = [
            "kdialog",
            "--title",
            title,
            "--yes-label",
            ok_label,
            "--no-label",
            cancel_label,
            "--yesno",
            text,
        ]
    else:
        return DialogResult(ok=False, missing_backend=True)
    return run_dialog_watched(cmd, client_sock, timeout, min_accept_seconds=0.5)


def dialog_pick_file(
    title: str,
    start_dir: str,
    client_sock: socket.socket | None,
    timeout: float = 180.0,
    file_filter: str | None = None,
) -> DialogResult:
    backend = dialog_backend()
    if backend == "zenity":
        cmd = [
            "zenity",
            "--file-selection",
            f"--title={title}",
            f"--filename={start_dir.rstrip('/')}/",
        ]
        if file_filter:
            cmd.append(f"--file-filter={file_filter}")
            cmd.append("--file-filter=All files | *")
    elif backend == "kdialog":
        cmd = ["kdialog", "--title", title, "--getopenfilename", start_dir]
        if file_filter:
            cmd.append(file_filter)
    else:
        return DialogResult(ok=False, missing_backend=True)
    return run_dialog_watched(cmd, client_sock, timeout)


def dialog_pick_app(
    title: str,
    browse_label: str,
    installed_apps: list[tuple[str, str]],
    client_sock: socket.socket | None,
    timeout: float = 180.0,
) -> DialogResult:
    backend = dialog_backend()
    rows: list[tuple[str, str]] = [(BROWSE_SENTINEL, browse_label)] + [
        (path, name) for name, path in installed_apps
    ]
    flat_args = [item for row in rows for item in row]
    if backend == "zenity":
        cmd = [
            "zenity",
            "--list",
            f"--title={title}",
            "--column=path",
            "--column=Application",
            "--hide-column=1",
            "--print-column=1",
            "--width=480",
            "--height=600",
            "--",
            *flat_args,
        ]
    elif backend == "kdialog":
        cmd = [
            "kdialog",
            "--title",
            title,
            "--menu",
            title,
            "--",
            *flat_args,
        ]
    else:
        return DialogResult(ok=False, missing_backend=True)

    res = run_dialog_watched(cmd, client_sock, timeout)
    if not res.ok or not res.text:
        return res
    if res.text == BROWSE_SENTINEL:
        desktop = os.path.expanduser("~/Desktop")
        start = desktop if os.path.isdir(desktop) else os.path.expanduser("~")
        return dialog_pick_file(title, start, client_sock, timeout)
    return res


# ---------- icons (resize/convert to 32x32 PNG with caching) ----------


def _is_known_image_bytes(data: bytes) -> bool:
    if len(data) < 8:
        return False
    return (
        data.startswith(b"\x89PNG\r\n\x1a\n")
        or data.startswith(b"\xff\xd8\xff")
        or data.startswith((b"GIF87a", b"GIF89a"))
        or data.startswith(b"BM")
        or data.startswith(b"\x00\x00\x01\x00")
    )


def _is_svg_bytes(data: bytes) -> bool:
    head = data[:512].lstrip().lower()
    return head.startswith((b"<svg", b"<?xml")) and b"<svg" in data[:4096].lower()


def _fit_raster_pillow(data: bytes, size: int = ICON_SIZE) -> bytes | None:
    try:
        from PIL import Image  # type: ignore[import-not-found]
    except ImportError:
        return None
    try:
        with Image.open(io.BytesIO(data)) as img:
            if img.width < 1 or img.height < 1 or img.width * img.height > 30_000_000:
                return None
            img = img.convert("RGBA")
            img.thumbnail((size, size), Image.Resampling.LANCZOS)
            canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
            canvas.paste(img, ((size - img.width) // 2, (size - img.height) // 2), img)
            buf = io.BytesIO()
            canvas.save(buf, format="PNG", optimize=True)
            return buf.getvalue()
    except Exception:
        return None


def _fit_raster_cli(path: str, size: int = ICON_SIZE) -> bytes | None:
    magick = shutil.which("magick") or shutil.which("convert")
    if magick:
        try:
            proc = subprocess.run(
                [
                    magick,
                    f"{path}[0]",
                    "-resize",
                    f"{size}x{size}",
                    "-background",
                    "none",
                    "-gravity",
                    "center",
                    "-extent",
                    f"{size}x{size}",
                    "png:-",
                ],
                capture_output=True,
                timeout=8,
                check=True,
            )
            if proc.stdout.startswith(b"\x89PNG"):
                return proc.stdout
        except (OSError, subprocess.SubprocessError):
            pass

    ffmpeg = shutil.which("ffmpeg")
    if ffmpeg:
        vf = (
            f"scale={size}:{size}:force_original_aspect_ratio=decrease,"
            f"pad={size}:{size}:(ow-iw)/2:(oh-ih)/2:color=0x00000000"
        )
        try:
            proc = subprocess.run(
                [
                    ffmpeg,
                    "-v",
                    "error",
                    "-i",
                    path,
                    "-vf",
                    vf,
                    "-frames:v",
                    "1",
                    "-f",
                    "image2pipe",
                    "-vcodec",
                    "png",
                    "-",
                ],
                capture_output=True,
                timeout=8,
                check=True,
            )
            if proc.stdout.startswith(b"\x89PNG"):
                return proc.stdout
        except (OSError, subprocess.SubprocessError):
            pass

    return None


def _render_svg_png(path: str, size: int = ICON_SIZE) -> bytes | None:
    if shutil.which("rsvg-convert"):
        try:
            proc = subprocess.run(
                ["rsvg-convert", "-w", str(size), "-h", str(size), "--keep-aspect-ratio", path],
                capture_output=True,
                timeout=8,
                check=True,
            )
            if proc.stdout.startswith(b"\x89PNG"):
                return proc.stdout
        except (OSError, subprocess.SubprocessError):
            pass

    magick = shutil.which("magick") or shutil.which("convert")
    if magick:
        try:
            proc = subprocess.run(
                [
                    magick,
                    "-background",
                    "none",
                    path,
                    "-resize",
                    f"{size}x{size}",
                    "-gravity",
                    "center",
                    "-extent",
                    f"{size}x{size}",
                    "png:-",
                ],
                capture_output=True,
                timeout=8,
                check=True,
            )
            if proc.stdout.startswith(b"\x89PNG"):
                return proc.stdout
        except (OSError, subprocess.SubprocessError):
            pass

    if shutil.which("inkscape"):
        try:
            proc = subprocess.run(
                [
                    "inkscape",
                    "--export-type=png",
                    f"--export-width={size}",
                    f"--export-height={size}",
                    "--export-filename=-",
                    path,
                ],
                capture_output=True,
                timeout=10,
                check=True,
            )
            if proc.stdout.startswith(b"\x89PNG"):
                return proc.stdout
        except (OSError, subprocess.SubprocessError):
            pass

    return None


def load_icon_as_png_bytes(path: str, size: int = ICON_SIZE) -> bytes | None:
    """Convert PNG/JPEG/GIF/BMP/ICO/SVG (or a .desktop file's icon) into a small PNG."""
    if not path or not os.path.isfile(path):
        return None
    if path.lower().endswith(".desktop"):
        entry = parse_desktop_entry(path)
        icon_name = entry.get("icon", "")
        if not icon_name:
            return None
        for candidate in iter_theme_icons(icon_name):
            png = load_icon_as_png_bytes(candidate, size=size)
            if png:
                return png
        return None

    try:
        file_size = os.path.getsize(path)
    except OSError:
        return None
    if file_size <= 0 or file_size > MAX_ICON_BYTES:
        return None

    try:
        with open(path, "rb") as f:
            raw = f.read(MAX_ICON_BYTES)
    except OSError:
        return None

    if path.lower().endswith(".svg") or _is_svg_bytes(raw):
        png = _render_svg_png(path, size=size)
        return png if png and len(base64.b64encode(png)) <= MAX_ICON_B64_LEN else None

    if not _is_known_image_bytes(raw):
        return None

    png = _fit_raster_pillow(raw, size=size) or _fit_raster_cli(path, size=size)
    if png is None and raw.startswith(b"\x89PNG\r\n\x1a\n") and len(raw) <= 29_000:
        png = raw
    if png and png.startswith(b"\x89PNG") and len(base64.b64encode(png)) <= MAX_ICON_B64_LEN:
        return png
    return None


def parse_desktop_entry(path: str) -> dict[str, str]:
    parser = configparser.ConfigParser(interpolation=None, strict=False)
    try:
        parser.read(path, encoding="utf-8")
        if "Desktop Entry" not in parser:
            return {}
        return {k: v for k, v in parser["Desktop Entry"].items()}
    except (configparser.Error, OSError, UnicodeError):
        return {}


def _detect_icon_themes() -> list[str]:
    themes: list[str] = []
    # Check GTK/KDE user settings if present
    for cfg_path, key in (
        (os.path.expanduser("~/.config/gtk-3.0/settings.ini"), "gtk-icon-theme-name"),
        (os.path.expanduser("~/.config/gtk-4.0/settings.ini"), "gtk-icon-theme-name"),
        (os.path.expanduser("~/.config/kdeglobals"), "Theme"),
    ):
        txt = read_text(cfg_path)
        if not txt:
            continue
        m = re.search(rf"^\s*{re.escape(key)}\s*=\s*(.+)$", txt, re.MULTILINE)
        if m:
            themes.append(m.group(1).strip().strip("\"'"))
    themes.extend(["hicolor", "breeze", "Adwaita", "Papirus", "Papirus-Dark", "default"])
    return list(dict.fromkeys(t for t in themes if t))


def iter_theme_icons(name: str) -> Iterator[str]:
    if not name:
        return
    if os.path.isabs(name):
        if os.path.isfile(name):
            yield name
        return

    esc = glob.escape(name)
    dirs = data_dirs()
    themes = _detect_icon_themes()
    sizes = ("48x48", "64x64", "32x32", "96x96", "128x128", "scalable", "256x256")
    categories = ("apps", "categories", "places", "mimetypes")

    for theme in themes:
        for size in sizes:
            for cat in categories:
                for d in dirs:
                    for ext in ("png", "svg", "xpm"):
                        p = os.path.join(d, "icons", theme, size, cat, f"{name}.{ext}")
                        if os.path.isfile(p):
                            yield p
        # Some themes (e.g. breeze) use <theme>/apps/<size>/<name>.svg
        for cat in ("apps", "categories"):
            for size in ("48", "64", "32", "22", "scalable"):
                for d in dirs:
                    for ext in ("svg", "png"):
                        p = os.path.join(d, "icons", theme, cat, size, f"{name}.{ext}")
                        if os.path.isfile(p):
                            yield p

    for d in dirs:
        for pattern in (
            os.path.join(d, "pixmaps", f"{esc}.png"),
            os.path.join(d, "pixmaps", f"{esc}.svg"),
            os.path.join(d, "icons", f"{esc}.png"),
            os.path.join(d, "icons", f"{esc}.svg"),
        ):
            yield from glob.glob(pattern)


# ---------- PC stats background sampler ----------


class StatsSampler:
    """Samples CPU, memory, disks, network, GPUs, temperature, and uptime in the background.

    Stays asleep until a paired wallpaper asks for stats; goes back to sleep 30 s after
    the last request and resets baselines on wake, matching YoRHaHelper.ps1.
    """

    WARMING_JSON: dict[str, Any] = {"ok": False, "warming": True}

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._stop = threading.Event()
        self._last_ask: float = 0.0
        self._latest: dict[str, Any] = self.WARMING_JSON
        self._cpu_name: str = self._read_cpu_name()
        self._prev_cpu: tuple[int, int] | None = None
        self._prev_io: tuple[float, float, float, dict[str, int]] | None = None
        self._drives: list[DriveStats] = []
        self._pci_gpu_names: dict[str, str] = {}
        self._nv_cache: list[GpuStats] = []
        self._thread = threading.Thread(target=self._run, name="yorha-stats", daemon=True)

    def start(self) -> None:
        self._thread.start()

    def stop(self) -> None:
        self._stop.set()

    def get(self) -> dict[str, Any]:
        with self._lock:
            self._last_ask = time.monotonic()
            return self._latest

    @staticmethod
    def _read_cpu_name() -> str:
        raw = read_text("/proc/cpuinfo") or ""
        for pat in (r"model name\s*:\s*(.+)", r"Model\s*:\s*(.+)", r"Hardware\s*:\s*(.+)"):
            m = re.search(pat, raw)
            if m:
                return clean_name(m.group(1), 80)
        return "CPU"

    @staticmethod
    def _read_cpu_totals() -> tuple[int, int] | None:
        raw = read_text("/proc/stat")
        if not raw:
            return None
        parts = raw.splitlines()[0].split()
        if len(parts) < 5:
            return None
        try:
            vals = [int(x) for x in parts[1:9]]
        except ValueError:
            return None
        total = sum(vals)
        idle = vals[3] + (vals[4] if len(vals) > 4 else 0)
        return total, idle

    def _sample_cpu_load(self) -> float | None:
        cur = self._read_cpu_totals()
        if cur is None:
            return None
        prev = self._prev_cpu
        self._prev_cpu = cur
        if prev is None:
            return None
        dt_total = cur[0] - prev[0]
        dt_idle = cur[1] - prev[1]
        if dt_total <= 0:
            return 0.0
        pct = 100.0 * (1.0 - dt_idle / dt_total)
        return max(0.0, min(100.0, pct))

    @staticmethod
    def _read_mem() -> tuple[int | None, int | None]:
        raw = read_text("/proc/meminfo")
        if not raw:
            return None, None
        info: dict[str, int] = {}
        for line in raw.splitlines():
            parts = line.split()
            if len(parts) >= 2 and parts[0].endswith(":"):
                try:
                    info[parts[0][:-1]] = int(parts[1]) * 1024
                except ValueError:
                    pass
        total = info.get("MemTotal")
        avail = info.get("MemAvailable")
        if total is None:
            return None, None
        used = max(0, total - avail) if avail is not None else None
        return used, total

    @staticmethod
    def _read_io_counters() -> tuple[float, float, dict[str, int]]:
        rx = 0.0
        tx = 0.0
        for dev in glob.glob("/sys/class/net/*"):
            if os.path.exists(os.path.join(dev, "device")):
                rx += read_float(os.path.join(dev, "statistics", "rx_bytes")) or 0.0
                tx += read_float(os.path.join(dev, "statistics", "tx_bytes")) or 0.0

        busy: dict[str, int] = {}
        raw = read_text("/proc/diskstats") or ""
        for line in raw.splitlines():
            f = line.split()
            if len(f) < 13:
                continue
            dev_name = f[2]
            if dev_name.startswith(("loop", "ram", "zram", "sr")):
                continue
            block_dir = f"/sys/block/{dev_name}"
            if not os.path.isdir(block_dir):
                continue
            # Count physical disks (/device) and mapped/raid devices (dm-*, md*)
            if os.path.exists(os.path.join(block_dir, "device")) or dev_name.startswith(("dm-", "md")):
                try:
                    busy[dev_name] = int(f[12])
                except ValueError:
                    pass
        return rx, tx, busy

    def _sample_rates(self, now: float) -> tuple[float | None, float | None, float | None]:
        rx, tx, busy = self._read_io_counters()
        prev = self._prev_io
        self._prev_io = (now, rx, tx, busy)
        if prev is None:
            return None, None, None
        dt = max(0.001, now - prev[0])
        down = max(0.0, rx - prev[1]) / dt
        up = max(0.0, tx - prev[2]) / dt
        disk_pcts = [
            max(0.0, (busy[d] - prev[3][d]) / (dt * 10.0))
            for d in busy
            if d in prev[3]
        ]
        disk_busy = min(100.0, max(disk_pcts)) if disk_pcts else 0.0
        return down, up, disk_busy

    @staticmethod
    def _sample_drives() -> list[DriveStats]:
        raw = read_text("/proc/mounts")
        if not raw:
            return []
        out: list[DriveStats] = []
        seen: set[str] = set()
        for line in raw.splitlines():
            parts = line.split()
            if len(parts) < 2:
                continue
            dev, mnt_raw = parts[0], parts[1]
            if (
                not dev.startswith("/dev/")
                or dev.startswith(("/dev/loop", "/dev/zram", "/dev/sr"))
                or dev in seen
            ):
                continue
            seen.add(dev)
            mnt = unescape_mount_path(mnt_raw)
            try:
                usage = shutil.disk_usage(mnt)
            except OSError:
                continue
            if usage.total <= 0:
                continue
            base = os.path.basename(mnt.rstrip("/")) or "/"
            out.append(
                {
                    "name": base[:8],
                    "label": base,
                    "used": usage.used,
                    "total": usage.total,
                }
            )
        return out[:12]

    @staticmethod
    def _refresh_pci_gpu_names() -> dict[str, str]:
        names: dict[str, str] = {}
        out = run_cmd(["lspci", "-D", "-mm"], timeout=3.0)
        if not out:
            return names
        for line in out.splitlines():
            try:
                cols = shlex.split(line)
            except ValueError:
                continue
            if len(cols) >= 4:
                slot = cols[0].lower()
                vendor = cols[2]
                device = cols[3]
                # Trim verbose vendor suffixes for cleaner display
                label = device if any(k in device for k in ("Radeon", "GeForce", "Intel", "Arc", "UHD", "Iris")) else f"{vendor} {device}"
                names[slot] = clean_name(label, 80)
        return names

    @staticmethod
    def _query_nvidia() -> list[GpuStats]:
        q = run_cmd(
            [
                "nvidia-smi",
                "--query-gpu=name,utilization.gpu,temperature.gpu,memory.used,memory.total,power.draw",
                "--format=csv,noheader,nounits",
            ],
            timeout=3.0,
        )
        if not q:
            return []

        def parse_num(s: str, scale: float = 1.0) -> float | None:
            try:
                return float(s) * scale
            except ValueError:
                return None

        out: list[GpuStats] = []
        for line in q.splitlines():
            f = [x.strip() for x in line.split(",")]
            if len(f) != 6:
                continue
            vram = parse_num(f[3], 1024 * 1024)
            vram_total = parse_num(f[4], 1024 * 1024)
            out.append(
                {
                    "name": clean_name(f[0], 80),
                    "load": round_opt(parse_num(f[1]), 0),
                    "temp": round_opt(parse_num(f[2]), 0),
                    "vram": int(vram) if vram is not None else None,
                    "vramTotal": int(vram_total) if vram_total is not None else None,
                    "power": round_opt(parse_num(f[5]), 1),
                }
            )
        return out

    @staticmethod
    def _hwmon_temp_and_power(device_dir: str) -> tuple[float | None, float | None]:
        temp: float | None = None
        power: float | None = None
        for hw in glob.glob(os.path.join(device_dir, "hwmon", "hwmon*")):
            if temp is None:
                for tp in sorted(glob.glob(os.path.join(hw, "temp*_input"))):
                    val = read_float(tp, 1000.0)
                    if val is not None and -50.0 < val < 150.0:
                        temp = val
                        break
            if power is None:
                for pw in ("power1_average", "power1_input"):
                    val = read_float(os.path.join(hw, pw), 1_000_000.0)
                    if val is not None and val >= 0.0:
                        power = val
                        break
        return temp, power

    def _sample_drm_gpus(self, mem_total: int | None) -> list[GpuStats]:
        out: list[GpuStats] = []
        for card in sorted(glob.glob("/sys/class/drm/card*/device")):
            vendor = (read_text(os.path.join(card, "vendor")) or "").lower()
            if vendor not in ("0x1002", "0x8086"):
                continue

            slot = os.path.basename(os.path.realpath(card)).lower()
            default_name = "AMD Radeon" if vendor == "0x1002" else "Intel Graphics"
            name = (
                read_text(os.path.join(card, "product_name"))
                or self._pci_gpu_names.get(slot)
                or default_name
            )
            temp, power = self._hwmon_temp_and_power(card)
            load = read_float(os.path.join(card, "gpu_busy_percent"))

            vram_f = read_float(os.path.join(card, "mem_info_vram_used"))
            vram_tot_f = read_float(os.path.join(card, "mem_info_vram_total"))
            vram = int(vram_f) if vram_f is not None else None
            vram_total = int(vram_tot_f) if vram_tot_f is not None else None

            # Integrated GPUs (AMD APUs / Intel iGPUs): include shared GTT/system memory if VRAM < 1 GiB.
            if vendor == "0x1002" and (vram_total is None or vram_total < 1024**3):
                gtt_used = read_float(os.path.join(card, "mem_info_gtt_used"))
                gtt_total = read_float(os.path.join(card, "mem_info_gtt_total"))
                if gtt_total is not None and gtt_total > 0:
                    vram_total = (vram_total or 0) + int(gtt_total)
                    if gtt_used is not None:
                        vram = (vram or 0) + int(gtt_used)
            elif vendor == "0x8086" and vram_total is None and mem_total:
                # Intel iGPUs share up to half of system RAM (like Task Manager's Shared GPU Memory).
                vram_total = mem_total // 2

            out.append(
                {
                    "name": clean_name(name, 80),
                    "load": round_opt(load, 0),
                    "temp": round_opt(temp, 0),
                    "vram": vram,
                    "vramTotal": vram_total,
                    "power": round_opt(power, 1),
                }
            )
        return out

    @staticmethod
    def _sample_cpu_temp() -> float | None:
        preferred = (
            "k10temp",
            "zenpower",
            "coretemp",
            "cpu_thermal",
            "thinkpad",
            "dell_smm",
            "asus-ec-sensors",
            "nct6775",
            "it87",
            "acpitz",
        )
        by_driver: dict[str, list[float]] = {}
        for hw in glob.glob("/sys/class/hwmon/hwmon*"):
            drv = read_text(os.path.join(hw, "name"))
            if drv not in preferred:
                continue
            vals: list[float] = []
            for tp in glob.glob(os.path.join(hw, "temp*_input")):
                val = read_float(tp, 1000.0)
                if val is not None and -50.0 < val < 150.0:
                    vals.append(val)
            if vals:
                by_driver.setdefault(drv, []).extend(vals)

        for drv in preferred:
            if drv in by_driver:
                return round_opt(max(by_driver[drv]), 0)

        # Fallback: ACPI thermal zones
        zone_temps: list[float] = []
        for tz in glob.glob("/sys/class/thermal/thermal_zone*/temp"):
            val = read_float(tz, 1000.0)
            if val is not None and -50.0 < val < 150.0:
                zone_temps.append(val)
        return round_opt(max(zone_temps), 0) if zone_temps else None

    @staticmethod
    def _sample_uptime() -> int | None:
        raw = read_text("/proc/uptime")
        if not raw:
            return None
        try:
            return int(float(raw.split()[0]))
        except (IndexError, ValueError):
            return None

    def _run(self) -> None:
        was_idle = True
        tick = 0
        while not self._stop.is_set():
            with self._lock:
                last_ask = self._last_ask
            if time.monotonic() - last_ask > 30.0:
                if not was_idle:
                    with self._lock:
                        self._latest = self.WARMING_JSON
                    was_idle = True
                self._stop.wait(0.5)
                continue

            try:
                if was_idle:
                    self._prev_cpu = self._read_cpu_totals()
                    self._prev_io = (time.monotonic(), *self._read_io_counters())
                    was_idle = False
                    tick = 0
                    if self._stop.wait(1.0):
                        break

                now = time.monotonic()
                if tick % 15 == 0:
                    self._drives = self._sample_drives()
                    self._pci_gpu_names = self._refresh_pci_gpu_names()

                if tick % 3 == 0:
                    self._nv_cache = self._query_nvidia()

                mem_used, mem_total = self._read_mem()
                cpu_load = self._sample_cpu_load()
                down, up, disk_busy = self._sample_rates(now)

                gpus = self._nv_cache + self._sample_drm_gpus(mem_total)
                gpus.sort(key=lambda g: -(g["vramTotal"] or 0))

                snapshot: dict[str, Any] = {
                    "ok": True,
                    "cpu": {
                        "name": self._cpu_name,
                        "load": round_opt(cpu_load, 1),
                        "cores": os.cpu_count(),
                    },
                    "mem": {"used": mem_used, "total": mem_total},
                    "disk": {"busy": round_opt(disk_busy, 1), "drives": self._drives},
                    "net": {"down": round_opt(down, 0), "up": round_opt(up, 0)},
                    "gpus": gpus[:4],
                    "temp": self._sample_cpu_temp(),
                    "uptime": self._sample_uptime(),
                    "time": int(time.time() * 1000),
                }
                with self._lock:
                    self._latest = snapshot
            except Exception:
                # One bad sample must not kill the background sampler.
                pass

            tick += 1
            self._stop.wait(2.0)


# ---------- app shortcuts ----------


class AppStore:
    def __init__(self, apps_file: str, icon_dir: str, max_apps: int = MAX_APPS) -> None:
        self._apps_file = apps_file
        self._icon_dir = icon_dir
        self._legacy_icon_dir = os.path.dirname(apps_file)
        self._max_apps = max_apps
        self._lock = threading.Lock()
        self._icon_cache: dict[str, tuple[int, str]] = {}

    def _load_locked(self) -> list[AppRecord]:
        raw = read_text(self._apps_file)
        if not raw:
            return []
        try:
            data = json.loads(raw)
        except ValueError:
            return []
        if not isinstance(data, list):
            return []
        apps: list[AppRecord] = []
        seen_ids: set[str] = set()
        for item in data:
            if not isinstance(item, dict):
                continue
            aid = str(item.get("id", ""))
            name = clean_name(str(item.get("name", "")), 40)
            path = str(item.get("path", ""))
            if not re.fullmatch(r"[0-9a-f]{8}", aid) or not name or not path or aid in seen_ids:
                continue
            seen_ids.add(aid)
            apps.append({"id": aid, "name": name, "path": path, "hidden": bool(item.get("hidden", False))})
            if len(apps) >= self._max_apps:
                break
        return apps

    def _save_locked(self, apps: list[AppRecord]) -> None:
        os.makedirs(os.path.dirname(self._apps_file), mode=0o700, exist_ok=True)
        tmp = f"{self._apps_file}.{secrets.token_hex(4)}.tmp"
        try:
            with open(tmp, "w", encoding="utf-8") as f:
                json.dump(apps, f, ensure_ascii=False)
            os.replace(tmp, self._apps_file)
        finally:
            if os.path.exists(tmp):
                try:
                    os.remove(tmp)
                except OSError:
                    pass

    @staticmethod
    def is_script(path: str) -> bool:
        if path.lower().endswith(SCRIPT_EXTS):
            return True
        if os.path.isfile(path) and os.access(path, os.X_OK):
            try:
                with open(path, "rb") as f:
                    return f.read(2) == b"#!"
            except OSError:
                return False
        return False

    @staticmethod
    def is_elf_binary(path: str) -> bool:
        if not os.path.isfile(path) or not os.access(path, os.X_OK):
            return False
        try:
            with open(path, "rb") as f:
                return f.read(4) == b"\x7fELF"
        except OSError:
            return False

    @staticmethod
    def list_installed_desktop_apps() -> list[tuple[str, str]]:
        found: dict[str, str] = {}
        for d in data_dirs():
            app_root = os.path.join(d, "applications")
            if not os.path.isdir(app_root):
                continue
            for root, _, files in os.walk(app_root):
                for fn in files:
                    if not fn.endswith(".desktop"):
                        continue
                    rel = os.path.relpath(os.path.join(root, fn), app_root)
                    found.setdefault(rel, os.path.join(root, fn))
        out: list[tuple[str, str]] = []
        for path in found.values():
            entry = parse_desktop_entry(path)
            if (
                entry.get("type") == "Application"
                and entry.get("nodisplay", "").lower() != "true"
                and entry.get("hidden", "").lower() != "true"
            ):
                name = clean_name(entry.get("name", "?"), 60) or "?"
                out.append((name, path))
        return sorted(out, key=lambda x: x[0].lower())

    def _custom_icon_paths(self, app_id: str) -> tuple[str, str]:
        return (
            os.path.join(self._icon_dir, f"{app_id}.png"),
            os.path.join(self._legacy_icon_dir, f"{app_id}.png"),
        )

    def _read_cached_b64(self, cache_key: str, path: str) -> str:
        try:
            mtime_ns = os.stat(path).st_mtime_ns
        except OSError:
            self._icon_cache.pop(cache_key, None)
            return ""
        cached = self._icon_cache.get(cache_key)
        if cached and cached[0] == mtime_ns:
            return cached[1]
        png = load_icon_as_png_bytes(path)
        b64 = base64.b64encode(png).decode("ascii") if png else ""
        self._icon_cache[cache_key] = (mtime_ns, b64)
        return b64

    def _icon_of(self, app: AppRecord) -> str:
        for own in self._custom_icon_paths(app["id"]):
            if os.path.isfile(own):
                b64 = self._read_cached_b64(f"own|{app['id']}|{own}", own)
                if b64:
                    return b64
        path = app["path"]
        if not path.lower().endswith(".desktop"):
            return ""
        return self._read_cached_b64(f"desk|{path}", path)

    def count(self) -> int:
        with self._lock:
            return len(self._load_locked())

    def is_full(self) -> bool:
        return self.count() >= self._max_apps

    def get_app(self, app_id: str) -> AppRecord | None:
        with self._lock:
            return next((a for a in self._load_locked() if a["id"] == app_id), None)

    def to_json(self) -> dict[str, Any]:
        with self._lock:
            apps = self._load_locked()
        items: list[AppItemOut] = []
        for a in apps:
            ext = os.path.splitext(a["path"])[1].lstrip(".").lower()
            kind = re.sub(r"[^a-z0-9]", "", ext)[:8]
            script = self.is_script(a["path"])
            items.append(
                {
                    "id": a["id"],
                    "name": a["name"],
                    "kind": "app" if kind == "desktop" else kind,
                    "missing": not os.path.exists(a["path"]),
                    "script": script,
                    "hidden": bool(a.get("hidden", False) and script),
                    "icon": self._icon_of(a),
                }
            )
        return {"ok": True, "max": self._max_apps, "apps": items}

    def add(self, chosen: str) -> dict[str, Any]:
        with self._lock:
            apps = self._load_locked()
            same = next((a for a in apps if a["path"] == chosen), None)
            if same:
                return {"ok": True, "same": True, "id": same["id"]}
            if len(apps) >= self._max_apps:
                return {"ok": False, "error": "full"}
            name: str | None = None
            if chosen.lower().endswith(".desktop"):
                name = parse_desktop_entry(chosen).get("name")
            if not name:
                name = os.path.splitext(os.path.basename(chosen))[0]
            clean = clean_name(name, 40) or "APP"
            existing_ids = {a["id"] for a in apps}
            new_id = secrets.token_hex(4)
            while new_id in existing_ids:
                new_id = secrets.token_hex(4)
            apps.append({"id": new_id, "name": clean, "path": chosen, "hidden": False})
            self._save_locked(apps)
            return {"ok": True, "id": new_id}

    def set_icon(self, app_id: str, src_path: str) -> tuple[int, dict[str, Any]]:
        png = load_icon_as_png_bytes(src_path, size=ICON_SIZE)
        if not png:
            return 200, {"ok": False, "error": "icon"}
        with self._lock:
            apps = self._load_locked()
            if not any(a["id"] == app_id for a in apps):
                return 404, {"ok": False, "error": "id"}
            os.makedirs(self._icon_dir, mode=0o700, exist_ok=True)
            dst, legacy = self._custom_icon_paths(app_id)
            tmp = f"{dst}.{secrets.token_hex(4)}.tmp"
            try:
                with open(tmp, "wb") as f:
                    f.write(png)
                os.replace(tmp, dst)
            finally:
                if os.path.exists(tmp):
                    try:
                        os.remove(tmp)
                    except OSError:
                        pass
            if os.path.exists(legacy):
                try:
                    os.remove(legacy)
                except OSError:
                    pass
            for k in [k for k in self._icon_cache if k.startswith(f"own|{app_id}|")]:
                self._icon_cache.pop(k, None)
        return 200, {"ok": True}

    def clear_icon(self, app_id: str) -> tuple[int, dict[str, Any]]:
        with self._lock:
            apps = self._load_locked()
            if not any(a["id"] == app_id for a in apps):
                return 404, {"ok": False, "error": "id"}
            for p in self._custom_icon_paths(app_id):
                if os.path.exists(p):
                    try:
                        os.remove(p)
                    except OSError:
                        pass
            for k in [k for k in self._icon_cache if k.startswith(f"own|{app_id}|")]:
                self._icon_cache.pop(k, None)
        return 200, {"ok": True}

    def set_hidden(self, app_id: str, hidden: bool) -> tuple[int, dict[str, Any]]:
        with self._lock:
            apps = self._load_locked()
            app = next((a for a in apps if a["id"] == app_id), None)
            if not app:
                return 404, {"ok": False, "error": "id"}
            if not self.is_script(app["path"]):
                return 400, {"ok": False, "error": "kind"}
            app["hidden"] = hidden
            self._save_locked(apps)
        return 200, {"ok": True}

    def rename(self, app_id: str, new_name: str) -> tuple[int, dict[str, Any]]:
        clean = clean_name(new_name, 40)
        if not clean:
            return 400, {"ok": False, "error": "name"}
        with self._lock:
            apps = self._load_locked()
            app = next((a for a in apps if a["id"] == app_id), None)
            if not app:
                return 404, {"ok": False, "error": "id"}
            app["name"] = clean
            self._save_locked(apps)
        return 200, {"ok": True}

    def move(self, app_id: str, to_raw: str) -> tuple[int, dict[str, Any]]:
        try:
            to = int(to_raw)
        except ValueError:
            return 400, {"ok": False, "error": "to"}
        with self._lock:
            apps = self._load_locked()
            app = next((a for a in apps if a["id"] == app_id), None)
            if not app:
                return 404, {"ok": False, "error": "id"}
            to = max(0, min(len(apps) - 1, to))
            apps.remove(app)
            apps.insert(to, app)
            self._save_locked(apps)
        return 200, {"ok": True}

    def remove(self, app_id: str) -> tuple[int, dict[str, Any]]:
        with self._lock:
            apps = self._load_locked()
            app = next((a for a in apps if a["id"] == app_id), None)
            if not app:
                return 404, {"ok": False, "error": "id"}
            apps.remove(app)
            self._save_locked(apps)
            for p in self._custom_icon_paths(app_id):
                if os.path.exists(p):
                    try:
                        os.remove(p)
                    except OSError:
                        pass
            self._icon_cache.pop(f"desk|{app['path']}", None)
            for k in [k for k in self._icon_cache if k.startswith(f"own|{app_id}|")]:
                self._icon_cache.pop(k, None)
        return 200, {"ok": True}


# ---------- process spawning & media ----------


def _terminal_prefix() -> list[str] | None:
    env_term = os.environ.get("TERMINAL", "").strip()
    if env_term:
        parts = shlex.split(env_term)
        if parts and shutil.which(parts[0]):
            exe = os.path.basename(parts[0])
            if len(parts) > 1:
                return parts
            if exe == "wezterm":
                return [parts[0], "start", "--"]
            if exe == "gnome-terminal":
                return [parts[0], "--"]
            if exe in ("kitty", "foot", "xdg-terminal-exec"):
                return [parts[0]]
            return [parts[0], "-e"]

    candidates: list[list[str]] = [
        ["xdg-terminal-exec"],
        ["kitty"],
        ["foot"],
        ["ghostty", "-e"],
        ["alacritty", "-e"],
        ["wezterm", "start", "--"],
        ["konsole", "-e"],
        ["gnome-terminal", "--"],
        ["xfce4-terminal", "-e"],
        ["xterm", "-e"],
    ]
    for cand in candidates:
        if shutil.which(cand[0]):
            return cand
    return None


def _desktop_launch_cmd(path: str) -> list[str] | None:
    if shutil.which("gio"):
        return ["gio", "launch", path]
    if shutil.which("gtk-launch"):
        return ["gtk-launch", os.path.basename(path)]
    if shutil.which("kioclient"):
        return ["kioclient", "exec", path]
    entry = parse_desktop_entry(path)
    exec_val = entry.get("exec", "")
    if exec_val:
        tokens = [t for t in shlex.split(exec_val) if not re.fullmatch(r"%[fFuUdDnNickvm]", t)]
        if tokens:
            return tokens
    return None


def _script_cmd(path: str) -> list[str]:
    if os.access(path, os.X_OK):
        return [path]
    ext = os.path.splitext(path)[1].lower()
    interpreters = {
        ".py": "python3",
        ".zsh": "zsh",
        ".fish": "fish",
        ".bash": "bash",
        ".sh": "bash",
    }
    return [interpreters.get(ext, "bash"), path]


def spawn_detached(cmd: list[str], cwd: str | None = None) -> bool:
    if not cmd:
        return False
    # Verify the target executable exists before wrapping in systemd-run.
    if not (os.path.isabs(cmd[0]) and os.access(cmd[0], os.X_OK)) and not shutil.which(cmd[0]):
        return False

    launch_cmd = list(cmd)
    if os.environ.get("INVOCATION_ID") and shutil.which("systemd-run"):
        prefix = ["systemd-run", "--user", "--scope", "--quiet", "--collect"]
        if cwd and os.path.isdir(cwd):
            prefix.append(f"--working-directory={cwd}")
        launch_cmd = [*prefix, "--", *launch_cmd]

    try:
        proc = subprocess.Popen(
            launch_cmd,
            cwd=cwd if cwd and os.path.isdir(cwd) else None,
            start_new_session=True,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    except OSError:
        return False
    threading.Thread(target=proc.wait, daemon=True).start()
    return True


def open_app(app: AppRecord) -> bool:
    path = app["path"]
    cwd = os.path.dirname(path) or None
    if path.lower().endswith(".desktop"):
        cmd = _desktop_launch_cmd(path)
        return spawn_detached(cmd, cwd=cwd) if cmd else False
    if AppStore.is_script(path):
        cmd = _script_cmd(path)
        if not app.get("hidden"):
            term = _terminal_prefix()
            if not term:
                return False
            cmd = [*term, *cmd]
        return spawn_detached(cmd, cwd=cwd)
    if AppStore.is_elf_binary(path):
        return spawn_detached([path], cwd=cwd)
    return spawn_detached(["xdg-open", path], cwd=cwd)


def run_media_action(action: str, dry_run: bool = False) -> None:
    if dry_run:
        print(f"[DRY] media: {action}", flush=True)
        return
    if action in MEDIA_CMDS:
        run_cmd(["playerctl", *MEDIA_CMDS[action]])
    elif action in WPCTL_VOLUME_CMDS:
        if shutil.which("wpctl"):
            run_cmd(["wpctl", *WPCTL_VOLUME_CMDS[action]])
        elif shutil.which("pactl"):
            run_cmd(["pactl", *PACTL_VOLUME_CMDS[action]])


# ---------- HTTP server ----------


class HelperContext:
    def __init__(self, port: int, dry_run: bool, max_apps: int) -> None:
        self.port = port
        self.dry_run = dry_run
        self.keys = KeyStore(KEY_FILE)
        self.gates = GateManager()
        self.apps = AppStore(APPS_FILE, ICON_DIR, max_apps=max_apps)
        self.stats = StatsSampler()
        self.server: ThreadingHTTPServer | None = None


class YoRHaHandler(BaseHTTPRequestHandler):
    timeout = 10
    ctx: HelperContext  # attached by subclass factory

    def log_message(self, format: str, *args: Any) -> None:  # noqa: A002
        pass

    def _reply(self, code: int, body: dict[str, Any] | None = None) -> None:
        data = json.dumps(body, separators=(",", ":"), ensure_ascii=False).encode("utf-8") if body is not None else b""
        try:
            self.send_response(code)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
            self.send_header("Access-Control-Allow-Private-Network", "true")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Connection", "close")
            self.end_headers()
            if data:
                self.wfile.write(data)
        except OSError:
            pass

    def _valid_host(self) -> bool:
        host = (self.headers.get("Host") or "").strip().lower()
        return host in (f"127.0.0.1:{self.ctx.port}", f"localhost:{self.ctx.port}")

    def _valid_origin(self) -> bool:
        origin = self.headers.get("Origin")
        return not origin or bool(ORIGIN_RE.fullmatch(origin.strip()))

    def _from_browser(self) -> bool:
        if self.headers.get("Origin") or self.headers.get("Referer"):
            return True
        return any(k.lower().startswith("sec-fetch-") for k in self.headers.keys())

    def do_OPTIONS(self) -> None:
        if not self._valid_host():
            self._reply(403, {"ok": False, "error": "host"})
            return
        if not self._valid_origin():
            self._reply(403, {"ok": False, "error": "origin"})
            return
        self._reply(204)

    def do_GET(self) -> None:
        if not self._valid_host():
            self._reply(403, {"ok": False, "error": "host"})
            return
        url = urlsplit(self.path)
        if url.path != "/yorha/ping":
            self._reply(404, {"ok": False})
            return
        key = parse_qs(url.query).get("k", [""])[0]
        self._reply(
            200,
            {
                "ok": True,
                "app": APP_NAME,
                "version": VERSION,
                "input": True,
                "pair": True,
                "apps": True,
                "threads": True,
                "stats": True,
                "tools": True,
                "paired": self.ctx.keys.has(key),
            },
        )

    def do_POST(self) -> None:
        if not self._valid_host():
            self._reply(403, {"ok": False, "error": "host"})
            return
        if not self._valid_origin():
            if self.ctx.dry_run:
                print("[DRY] refused request from disallowed origin", flush=True)
            self._reply(403, {"ok": False, "error": "origin"})
            return

        url = urlsplit(self.path)
        q = {k: v[0] for k, v in parse_qs(url.query, keep_blank_values=True).items()}
        if not url.path.startswith("/yorha/"):
            self._reply(404, {"ok": False})
            return
        subpath = url.path[len("/yorha/") :]

        if subpath == "quit" and not self._from_browser():
            self._reply(200, {"ok": True})
            if self.ctx.server is not None:
                threading.Thread(target=self.ctx.server.shutdown, daemon=True).start()
            return

        if subpath == "pair":
            self._handle_pair(q)
            return

        key = q.get("k", "")
        if not self.ctx.keys.has(key):
            if self.ctx.dry_run:
                print("[DRY] refused unpaired request", flush=True)
            self._reply(401, {"ok": False, "error": "key"})
            return

        if subpath == "stats":
            self._reply(200, self.ctx.stats.get())
        elif subpath.startswith("media/") and (
            subpath[6:] in MEDIA_CMDS or subpath[6:] in WPCTL_VOLUME_CMDS
        ):
            run_media_action(subpath[6:], dry_run=self.ctx.dry_run)
            self._reply(200, {"ok": True})
        elif subpath == "input":
            self._handle_input(q)
        elif subpath == "apps" or subpath.startswith("apps/"):
            self._handle_apps(subpath[5:] if subpath.startswith("apps/") else "", q)
        elif subpath == "unpair":
            self.ctx.keys.remove(key)
            self._reply(200, {"ok": True})
        else:
            self._reply(404, {"ok": False})

    def _handle_pair(self, q: dict[str, str]) -> None:
        code = WHITESPACE_RE.sub("", q.get("c", ""))
        if not CODE_RE.fullmatch(code):
            self._reply(400, {"ok": False, "error": "code"})
            return

        err = self.ctx.gates.acquire_pair()
        if err is not None:
            self._reply(429, {"ok": False, "error": err})
            return

        matched = False
        try:
            lang = q.get("lang", "en").lower()
            note, ok_lbl, cancel_lbl = PAIR_TEXT.get(lang, PAIR_TEXT["en"])
            if self.ctx.dry_run:
                print("[DRY] opening pairing box", flush=True)
            res = dialog_ask(
                title=APP_NAME,
                prompt=note,
                prefill="",
                ok_label=ok_lbl,
                cancel_label=cancel_lbl,
                client_sock=self.connection,
                timeout=90.0,
            )
            if res.missing_backend:
                print("[ERROR] neither zenity nor kdialog found in PATH", file=sys.stderr, flush=True)
                self._reply(500, {"ok": False, "error": "helper"})
                return
            if res.disconnected:
                return
            typed = WHITESPACE_RE.sub("", res.text or "") if res.ok else ""
            matched = res.ok and typed == code
            if matched:
                new_key = self.ctx.keys.create()
                if self.ctx.dry_run:
                    print("[DRY] paired a wallpaper", flush=True)
                self._reply(200, {"ok": True, "key": new_key})
            elif not res.ok:
                self._reply(200, {"ok": False, "cancel": True})
            else:
                self._reply(200, {"ok": False, "error": "mismatch"})
        finally:
            self.ctx.gates.release_pair(matched)

    def _handle_input(self, q: dict[str, str]) -> None:
        if not self.ctx.gates.acquire_input():
            self._reply(429, {"ok": False, "error": "wait"})
            return
        try:
            try:
                max_len = int(q.get("n", "60"))
            except ValueError:
                max_len = 60
            if max_len <= 0:
                max_len = 60
            max_len = min(200, max_len)

            lang = q.get("lang", "en").lower()
            kind = q.get("kind", "")
            head, ok_lbl, cancel_lbl = get_ask_text(lang, kind)
            prefill = clean_name(q.get("t", ""), max_len)
            if self.ctx.dry_run:
                print("[DRY] opening text input box", flush=True)
            res = dialog_ask(
                title="YoRHa Terminal",
                prompt=head,
                prefill=prefill,
                ok_label=ok_lbl,
                cancel_label=cancel_lbl,
                client_sock=self.connection,
                timeout=180.0,
            )
            if res.missing_backend:
                print("[ERROR] neither zenity nor kdialog found in PATH", file=sys.stderr, flush=True)
                self._reply(500, {"ok": False, "error": "helper"})
                return
            if res.disconnected:
                return
            if not res.ok or res.text is None:
                self._reply(200, {"ok": False, "cancel": True})
                return
            self._reply(200, {"ok": True, "text": clean_name(res.text, max_len)})
        finally:
            self.ctx.gates.release_input()

    def _handle_apps(self, verb: str, q: dict[str, str]) -> None:
        if verb == "":
            self._reply(200, self.ctx.apps.to_json())
            return

        if verb == "add":
            if self.ctx.apps.is_full():
                self._reply(200, {"ok": False, "error": "full"})
                return
            if not self.ctx.gates.acquire_pick_or_confirm("pick"):
                self._reply(429, {"ok": False, "error": "wait"})
                return
            try:
                lang = q.get("lang", "en").lower()
                title, browse_lbl = PICK_TEXT.get(lang, PICK_TEXT["en"])
                if self.ctx.dry_run:
                    print("[DRY] opening shortcut picker", flush=True)
                res = dialog_pick_app(
                    title=title,
                    browse_label=browse_lbl,
                    installed_apps=AppStore.list_installed_desktop_apps(),
                    client_sock=self.connection,
                    timeout=180.0,
                )
                if res.missing_backend:
                    self._reply(500, {"ok": False, "error": "helper"})
                    return
                if res.disconnected:
                    return
                if not res.ok or not res.text:
                    self._reply(200, {"ok": False, "cancel": True})
                    return
                self._reply(200, self.ctx.apps.add(res.text))
            finally:
                self.ctx.gates.release_pick_or_confirm("pick")
            return

        app_id = q.get("id", "")
        app = self.ctx.apps.get_app(app_id)
        if not app:
            self._reply(404, {"ok": False, "error": "id"})
            return

        if verb == "open":
            if not os.path.exists(app["path"]):
                self._reply(200, {"ok": False, "error": "missing"})
                return
            if not self.ctx.gates.allow_open():
                self._reply(429, {"ok": False, "error": "wait"})
                return
            if self.ctx.dry_run:
                print(f"[DRY] would open: {app['name']} ({app['path']})", flush=True)
                self._reply(200, {"ok": True})
                return
            ok = open_app(app)
            self._reply(200, {"ok": True} if ok else {"ok": False, "error": "start"})
            return

        if verb == "icon":
            if not self.ctx.gates.acquire_pick_or_confirm("pick"):
                self._reply(429, {"ok": False, "error": "wait"})
                return
            try:
                lang = q.get("lang", "en").lower()
                title = PICK_ICON_TEXT.get(lang, PICK_ICON_TEXT["en"])
                pictures = os.path.expanduser("~/Pictures")
                start = pictures if os.path.isdir(pictures) else os.path.expanduser("~")
                if self.ctx.dry_run:
                    print("[DRY] opening icon picker", flush=True)
                res = dialog_pick_file(
                    title=title,
                    start_dir=start,
                    client_sock=self.connection,
                    timeout=180.0,
                    file_filter="Images & shortcuts | *.png *.jpg *.jpeg *.gif *.bmp *.ico *.svg *.desktop",
                )
                if res.missing_backend:
                    self._reply(500, {"ok": False, "error": "helper"})
                    return
                if res.disconnected:
                    return
                if not res.ok or not res.text:
                    self._reply(200, {"ok": False, "cancel": True})
                    return
                code, body = self.ctx.apps.set_icon(app_id, res.text)
                self._reply(code, body)
            finally:
                self.ctx.gates.release_pick_or_confirm("pick")
            return

        if verb == "autoicon":
            code, body = self.ctx.apps.clear_icon(app_id)
            self._reply(code, body)
            return

        if verb == "hidden":
            if not AppStore.is_script(app["path"]):
                self._reply(400, {"ok": False, "error": "kind"})
                return
            if q.get("on") != "1":
                code, body = self.ctx.apps.set_hidden(app_id, False)
                self._reply(code, body)
                return
            if app.get("hidden"):
                self._reply(200, {"ok": True})
                return
            if not self.ctx.gates.acquire_pick_or_confirm("confirm"):
                self._reply(429, {"ok": False, "error": "wait"})
                return
            try:
                lang = q.get("lang", "en").lower()
                tmpl, ok_lbl = CONFIRM_TEXT.get(lang, CONFIRM_TEXT["en"])
                _, _, cancel_lbl = get_ask_text(lang, "")
                fname = shorten_filename(os.path.basename(app["path"]))
                note = tmpl.replace("{file}", fname)
                if self.ctx.dry_run:
                    print(f"[DRY] confirming NO WINDOW for: {fname}", flush=True)
                res = dialog_confirm(
                    title=f"{APP_NAME} // {ok_lbl}",
                    text=note,
                    ok_label=ok_lbl,
                    cancel_label=cancel_lbl,
                    client_sock=self.connection,
                    timeout=90.0,
                )
                if res.missing_backend:
                    self._reply(500, {"ok": False, "error": "helper"})
                    return
                if res.disconnected:
                    return
                if not res.ok:
                    self._reply(200, {"ok": False, "cancel": True})
                    return
                code, body = self.ctx.apps.set_hidden(app_id, True)
                self._reply(code, body)
            finally:
                self.ctx.gates.release_pick_or_confirm("confirm")
            return

        if verb == "rename":
            code, body = self.ctx.apps.rename(app_id, q.get("name", ""))
            self._reply(code, body)
            return

        if verb == "move":
            code, body = self.ctx.apps.move(app_id, q.get("to", ""))
            self._reply(code, body)
            return

        if verb == "remove":
            code, body = self.ctx.apps.remove(app_id)
            self._reply(code, body)
            return

        self._reply(404, {"ok": False})


def make_handler(ctx: HelperContext) -> type[YoRHaHandler]:
    class BoundHandler(YoRHaHandler):
        pass

    BoundHandler.ctx = ctx
    return BoundHandler


# ---------- CLI & lifecycle ----------


def send_quit(port: int) -> bool:
    req = urllib.request.Request(f"http://127.0.0.1:{port}/yorha/quit", method="POST")
    try:
        with urllib.request.urlopen(req, timeout=3.0):
            return True
    except (urllib.error.URLError, OSError):
        return False


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Linux helper for the YoRHa Terminal wallpaper.")
    p.add_argument("--port", type=int, default=DEFAULT_PORT, help="Localhost port (default: 47823)")
    p.add_argument("--max-apps", type=int, default=MAX_APPS, help="Maximum number of shortcuts")
    p.add_argument("--dry-run", action="store_true", help="Log actions instead of pressing keys or opening apps")
    p.add_argument("--stop", action="store_true", help="Stop a running helper instance")
    p.add_argument("--forget", action="store_true", help="Stop helper and forget all paired wallpapers")
    p.add_argument("--uninstall", action="store_true", help="Stop helper and delete all saved state")
    return p.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)

    if args.stop:
        if send_quit(args.port):
            print(f"[OK] Stopped the running {APP_NAME}.")
        else:
            print(f"[INFO] {APP_NAME} was not running.")
        return 0

    if args.forget:
        send_quit(args.port)
        if KeyStore(KEY_FILE).clear():
            print("[OK] Forgot every paired wallpaper.")
        else:
            print("[INFO] No wallpaper was paired.")
        return 0

    if args.uninstall:
        send_quit(args.port)
        if os.path.isdir(STATE_DIR):
            shutil.rmtree(STATE_DIR, ignore_errors=True)
            print(f"[OK] Removed {STATE_DIR}.")
        else:
            print("[INFO] No helper data was saved.")
        return 0

    ctx = HelperContext(port=args.port, dry_run=args.dry_run, max_apps=args.max_apps)
    try:
        server = ThreadingHTTPServer(("127.0.0.1", args.port), make_handler(ctx))
    except OSError as exc:
        print(f"[ERROR] Could not listen on 127.0.0.1:{args.port}: {exc}", file=sys.stderr)
        return 1

    server.daemon_threads = True
    ctx.server = server
    ctx.stats.start()

    def handle_signal(signum: int, _frame: Any) -> None:
        threading.Thread(target=server.shutdown, daemon=True).start()

    signal.signal(signal.SIGINT, handle_signal)
    signal.signal(signal.SIGTERM, handle_signal)

    print(f"[OK] {APP_NAME} {VERSION} listening on 127.0.0.1:{args.port} (local only).", flush=True)
    print(f"[INFO] Paired wallpapers: {ctx.keys.count()}, shortcuts: {ctx.apps.count()}.", flush=True)
    if args.dry_run:
        print("[INFO] Dry run enabled: media keys and app launches are logged only.", flush=True)

    try:
        server.serve_forever(poll_interval=0.5)
    finally:
        ctx.stats.stop()
        server.server_close()
        print(f"[OK] {APP_NAME} stopped.", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
