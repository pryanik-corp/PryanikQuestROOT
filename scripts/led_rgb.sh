#!/system/bin/sh
# led_rgb.sh - перебор всех цветов RGB на LED-индикаторах Meta Quest 3S.
#
# Скрипт сам находит в /sys/class/leds все RGB-каналы (red/green/blue) и
# синхронно переливает их всеми цветами (полный круг оттенков:
# красный -> жёлтый -> зелёный -> голубой -> синий -> пурпурный -> красный).
# Если RGB-групп несколько (несколько индикаторов) - меняют цвет все сразу.
#
# Запуск на шлеме (после root):
#   adb push scripts/led_rgb.sh /data/local/tmp/
#   adb shell "su -c 'sh /data/local/tmp/led_rgb.sh'"
# либо просто через scripts.bat в корне репозитория.
#
# Необязательные переменные окружения:
#   LED_ROOT=/sys/class/leds   - где искать LED-устройства
#   LED_STEP=12                - шаг по палитре (1..256)
#   LED_DELAY=0.05             - пауза между кадрами, сек
#   LED_ONCE=1                 - один полный круг и выход (для проверки)
#   LED_TRACE=1                - печатать текущий RGB
#
# Остановка: Ctrl+C. При выходе индикаторы гасятся.

LED_ROOT="${LED_ROOT:-/sys/class/leds}"
STEP="${LED_STEP:-12}"
DELAY="${LED_DELAY:-0.05}"

RED_FILES=""
GREEN_FILES=""
BLUE_FILES=""
OTHER_FILES=""

# --- поиск LED-устройств -----------------------------------------------------
for d in "$LED_ROOT"/*; do
    [ -e "$d/brightness" ] || continue
    name="${d##*/}"
    lc=$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]')
    case "$lc" in
        red|*:red|*_red|*-red)         RED_FILES="$RED_FILES $d" ;;
        green|*:green|*_green|*-green) GREEN_FILES="$GREEN_FILES $d" ;;
        blue|*:blue|*_blue|*-blue)     BLUE_FILES="$BLUE_FILES $d" ;;
        *)                             OTHER_FILES="$OTHER_FILES $d" ;;
    esac
done

count_list() {
    set -- $1
    echo $#
}

echo "led_rgb.sh: LED в $LED_ROOT"
echo "  red-каналов:   $(count_list "$RED_FILES")"
echo "  green-каналов: $(count_list "$GREEN_FILES")"
echo "  blue-каналов:  $(count_list "$BLUE_FILES")"
if [ -n "$OTHER_FILES" ]; then
    echo "  прочие LED (не RGB, не трогаю):"
    for d in $OTHER_FILES; do
        echo "    ${d##*/}"
    done
fi

if [ -z "$RED_FILES$GREEN_FILES$BLUE_FILES" ]; then
    echo "ОШИБКА: RGB-каналы (red/green/blue) в $LED_ROOT не найдены."
    exit 1
fi

# --- проверка прав -----------------------------------------------------------
writable=0
for f in $RED_FILES $GREEN_FILES $BLUE_FILES; do
    if [ -w "$f/brightness" ]; then
        writable=1
        break
    fi
done
if [ "$writable" != "1" ]; then
    echo "ОШИБКА: нет прав на запись brightness."
    echo "Запустите root.bat (после рута session.sh делает LED-файлы доступными на запись)"
    echo "либо запустите скрипт от root: su -c 'sh /data/local/tmp/led_rgb.sh'"
    exit 1
fi

# --- запись яркости с учётом max_brightness ----------------------------------
set_bright() {
    f="$1"
    v="$2"
    m=""
    if [ -r "$f/max_brightness" ]; then
        read -r m < "$f/max_brightness"
    fi
    case "$m" in
        ''|*[!0-9]*) m=255 ;;
    esac
    if [ "$m" -le 0 ] 2>/dev/null; then
        m=255
    fi
    if [ "$m" -ne 255 ]; then
        v=$((v * m / 255))
    fi
    echo "$v" > "$f/brightness" 2>/dev/null
}

set_color() {
    for d in $RED_FILES;   do set_bright "$d" "$1"; done
    for d in $GREEN_FILES; do set_bright "$d" "$2"; done
    for d in $BLUE_FILES;  do set_bright "$d" "$3"; done
}

cleanup() {
    set_color 0 0 0
    echo ""
    echo "led_rgb.sh: индикаторы погашены."
    exit 0
}
trap cleanup INT TERM HUP

# --- основной цикл: полный круг оттенков (6 сегментов по 256 шагов) ---------
step=0
while :; do
    seg=$((step / 256))
    pos=$((step % 256))
    case $seg in
        0) r=255; g=$pos; b=0 ;;                    # красный -> жёлтый
        1) r=$((255 - pos)); g=255; b=0 ;;          # жёлтый -> зелёный
        2) r=0; g=255; b=$pos ;;                    # зелёный -> голубой
        3) r=0; g=$((255 - pos)); b=255 ;;          # голубой -> синий
        4) r=$pos; g=0; b=255 ;;                    # синий -> пурпурный
        5) r=255; g=0; b=$((255 - pos)) ;;          # пурпурный -> красный
    esac
    set_color $r $g $b
    [ "${LED_TRACE:-0}" = 1 ] && echo "RGB $r $g $b"
    step=$((step + STEP))
    if [ $step -ge 1536 ]; then
        step=0
        if [ "${LED_ONCE:-0}" = 1 ]; then
            break
        fi
    fi
    sleep "$DELAY"
done

cleanup
