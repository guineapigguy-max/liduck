#!/usr/bin/env bash
# liduck - Linux-optimized libimobiledevice helper
# Version: 1.0

LIDUCK_VERSION="1.0"

RED="\033[0;31m"
GREEN="\033[0;32m"
YELLOW="\033[0;33m"
BLUE="\033[0;34m"
CYAN="\033[0;36m"
RESET="\033[0m"
BOLD="\033[1m"

clear_screen() {
    printf "\033c"
}

header() {
    clear_screen
    echo -e "${CYAN}"
    echo "===================="
    echo "       LIDUCK 🦆"
    echo "===================="
    echo -e "${RESET}"
    echo -e "${GREEN}liduck v${LIDUCK_VERSION} — Linux libimobiledevice toolkit${RESET}"
    echo
}

pause() {
    echo
    read -rp "Press Enter to continue..." _
}

check_dep() {
    local cmd="$1"
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo -e "${RED}[!] Missing dependency: ${cmd}${RESET}"
        return 1
    fi
    return 0
}

check_linux_deps() {
    local missing=0
    for c in ideviceinfo idevice_id idevicerestore idevicesyslog usbmuxd; do
        if ! check_dep "$c"; then
            missing=1
        fi
    done

    if [ "$missing" -eq 1 ]; then
        echo
        echo -e "${YELLOW}Install dependencies with:${RESET}"
        echo -e "${CYAN}sudo apt install libimobiledevice6 libimobiledevice-utils usbmuxd idevicerestore${RESET}"
        pause
        return 1
    fi

    return 0
}

check_udev_rules() {
    if [ ! -f /etc/udev/rules.d/39-libimobiledevice.rules ]; then
        echo -e "${YELLOW}[!] udev rules missing — device may not connect properly.${RESET}"
        echo -e "${CYAN}Fix with:${RESET}"
        echo -e "${CYAN}sudo wget -O /etc/udev/rules.d/39-libimobiledevice.rules https://raw.githubusercontent.com/libimobiledevice/libimobiledevice/master/udev/39-libimobiledevice.rules${RESET}"
        echo -e "${CYAN}sudo udevadm control --reload-rules && sudo udevadm trigger${RESET}"
    else
        echo -e "${GREEN}[OK] udev rules installed.${RESET}"
    fi
}

get_udid() {
    idevice_id -l | head -n 1
}

detect_mode() {
    if ideviceinfo >/dev/null 2>&1; then
        echo "NORMAL"
        return
    fi

    if idevicerestore -e >/dev/null 2>&1; then
        echo "RECOVERY"
        return
    fi

    echo "DFU_OR_DISCONNECTED"
}

show_device_info() {
    header
    echo -e "${BLUE}[*] Detecting device...${RESET}"
    local udid
    udid=$(get_udid)

    if [ -z "$udid" ]; then
        echo -e "${RED}[!] No device detected.${RESET}"
        pause
        return
    fi

    echo -e "${GREEN}[+] Device UDID:${RESET} ${udid}"
    echo

    local mode
    mode=$(detect_mode)
    echo -e "${BLUE}[*] Mode:${RESET} ${CYAN}${mode}${RESET}"
    echo

    if [ "$mode" = "NORMAL" ]; then
        local name ios serial type
        name=$(ideviceinfo -u "$udid" -k DeviceName)
        ios=$(ideviceinfo -u "$udid" -k ProductVersion)
        serial=$(ideviceinfo -u "$udid" -k SerialNumber)
        type=$(ideviceinfo -u "$udid" -k ProductType)

        echo -e "${GREEN}Device Name:${RESET} $name"
        echo -e "${GREEN}Product Type:${RESET} $type"
        echo -e "${GREEN}Serial Number:${RESET} $serial"
        echo -e "${GREEN}iOS Version:${RESET} $ios"
    fi

    echo
    pause
}

doctor_mode() {
    header
    echo -e "${BLUE}[*] Doctor Mode (Linux diagnostic)${RESET}"
    echo

    check_udev_rules
    echo

    systemctl is-active --quiet usbmuxd \
        && echo -e "${GREEN}[OK] usbmuxd running.${RESET}" \
        || echo -e "${RED}[!] usbmuxd NOT running.${RESET}"

    echo

    local udid
    udid=$(get_udid)
    if [ -z "$udid" ]; then
        echo -e "${RED}[!] Device not detected.${RESET}"
    else
        echo -e "${GREEN}[OK] Device detected:${RESET} $udid"
    fi

    echo

    local mode
    mode=$(detect_mode)
    echo -e "${BLUE}[*] Mode:${RESET} ${CYAN}${mode}${RESET}"

    echo
    echo -e "${BLUE}[*] Quick USB stability test (5 pings)...${RESET}"
    for i in $(seq 1 5); do
        if ideviceinfo -k DeviceName >/dev/null 2>&1; then
            echo -e "Ping $i: ${GREEN}OK${RESET}"
        else
            echo -e "Ping $i: ${RED}FAILED${RESET}"
        fi
        sleep 0.3
    done

    echo
    pause
}

usb_stability_test() {
    header
    echo -e "${BLUE}[*] USB Stability Test (Linux)${RESET}"
    echo -e "${YELLOW}Running 20 pings...${RESET}"
    echo

    for i in $(seq 1 20); do
        if ideviceinfo -k DeviceName >/dev/null 2>&1; then
            echo -e "Ping $i: ${GREEN}OK${RESET}"
        else
            echo -e "Ping $i: ${RED}FAILED${RESET}"
        fi
        sleep 0.2
    done

    echo
    pause
}

crash_log_exporter() {
    header
    echo -e "${BLUE}[*] Crash Log Exporter${RESET}"
    echo

    local udid
    udid=$(get_udid)
    if [ -z "$udid" ]; then
        echo -e "${RED}[!] No device detected.${RESET}"
        pause
        return
    fi

    local out="$HOME/liduck_crashlogs_$(date +%Y-%m-%d)"
    mkdir -p "$out"

    if command -v idevicecrashreport >/dev/null 2>&1; then
        idevicecrashreport "$out"
        echo -e "${GREEN}[+] Crash logs saved to:${RESET} $out"
    else
        echo -e "${YELLOW}[!] idevicecrashreport not installed.${RESET}"
    fi

    echo
    pause
}

device_storage_info() {
    header
    echo -e "${BLUE}[*] Device Storage Info${RESET}"
    echo

    local udid
    udid=$(get_udid)
    if [ -z "$udid" ]; then
        echo -e "${RED}[!] No device detected.${RESET}"
        pause
        return
    fi

    local total free
    total=$(ideviceinfo -u "$udid" -k TotalDiskCapacity)
    free=$(ideviceinfo -u "$udid" -k FreeDiskCapacity)

    echo -e "${GREEN}Total Capacity:${RESET} $total bytes"
    echo -e "${GREEN}Free Space:${RESET}   $free bytes"

    echo
    pause
}

run_restore_normal() {
    header
    echo -e "${BLUE}[*] idevicerestore (normal mode)${RESET}"
    echo
    read -rp "IPSW path: " ipsw
    [ -z "$ipsw" ] && pause && return
    idevicerestore -w "$ipsw"
    pause
}

run_restore_recovery() {
    header
    echo -e "${BLUE}[*] idevicerestore (recovery mode)${RESET}"
    echo
    read -rp "IPSW path: " ipsw
    [ -z "$ipsw" ] && pause && return
    idevicerestore -w "$ipsw"
    pause
}

view_syslog() {
    header
    echo -e "${BLUE}[*] Live syslog${RESET}"
    echo -e "${YELLOW}Ctrl+C to stop.${RESET}"
    idevicesyslog
    pause
}

draw_menu() {
    local options=("$@")
    local index=0
    local key

    while true; do
        header
        echo -e "${BLUE}Use ↑/↓ and Enter:${RESET}"
        echo

        for i in "${!options[@]}"; do
            if [ "$i" -eq "$index" ]; then
                echo -e "${CYAN}> ${options[$i]}${RESET}"
            else
                echo "  ${options[$i]}"
            fi
        done

        IFS= read -rsn1 key

        if [[ $key == $'\x1b' ]]; then
            read -rsn2 key
            case "$key" in
                "[A") ((index--));;
                "[B") ((index++));;
            esac

            ((index < 0)) && index=$((${#options[@]} - 1))
            ((index >= ${#options[@]})) && index=0

        elif [[ $key == "" ]]; then
            return "$index"
        fi
    done
}

main_menu() {
    local options=(
        "Show device info"
        "Doctor Mode"
        "USB Stability Test"
        "Crash Log Exporter"
        "Device Storage Info"
        "Run idevicerestore (normal mode)"
        "Run idevicerestore (recovery mode)"
        "View live syslog"
        "Exit liduck"
    )

    while true; do
        draw_menu "${options[@]}"
        local choice=$?

        case "$choice" in
            0) check_linux_deps && show_device_info ;;
            1) check_linux_deps && doctor_mode ;;
            2) check_linux_deps && usb_stability_test ;;
            3) check_linux_deps && crash_log_exporter ;;
            4) check_linux_deps && device_storage_info ;;
            5) check_linux_deps && run_restore_normal ;;
            6) check_linux_deps && run_restore_recovery ;;
            7) check_linux_deps && view_syslog ;;
            8)
                header
                echo -e "${CYAN}Goodbye from liduck 🦆${RESET}"
                exit 0
                ;;
        esac
    done
}

main_menu
