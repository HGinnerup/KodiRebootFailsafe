#!/bin/bash

# Target text strings to monitor
TARGET_KEY="select (0x00)"
TARGET_FINAL="STANDBY (0x36)"

# The core counter tracks consecutive valid presses
CONSECUTIVE_COUNT=0

# Background watchdog that yields instantly to Kodi
maintain_hardware_link() {
    local backup_active=false
    while true; do
        if pgrep -f "kodi" > /dev/null; then
            if [ "$backup_active" = true ]; then
                echo "Kodi process detected. Clearing backup registration immediately..."
                cec-ctl -d /dev/cec0 --clear > /dev/null 2>&1
                backup_active=false
                sleep 2
            fi
        else
            if [ "$backup_active" = false ] || ! cec-ctl -d /dev/cec0 -l | grep -q "Logical Address"; then
                echo "Kodi is absent. Activating temporary backup listener..."
                cec-ctl -d /dev/cec0 --playback > /dev/null 2>&1
                backup_active=true
            fi
        fi
        sleep 2
    done
}

# Launch the lock-and-release engine into the background
maintain_hardware_link &

# Monitor all traffic passing through the chip tier passively
sudo cec-ctl -d /dev/cec0 --monitor-all | while read -r LINE; do

    echo "$LINE"

    # 1. First Priority: Check for the exact target key string match
    if [[ "$LINE" == *"$TARGET_KEY"* ]]; then
        ((CONSECUTIVE_COUNT++))
        echo "Failsafe progress: $CONSECUTIVE_COUNT/10 strings matched."

    # 2. Second Priority: Catch any other button event and force a reset
    elif [[ "$LINE" == *"ui-cmd: "* ]]; then
        if [ $CONSECUTIVE_COUNT -gt 0 ]; then
            echo "Different USER_CONTROL_PRESSED event seen. Resetting counter to 0."
        fi
        CONSECUTIVE_COUNT=0

    # 3. Third Priority: If we have 10+ consecutive counts, watch for the standby trigger
    elif [ $CONSECUTIVE_COUNT -ge 10 ] && [[ "$LINE" == *"$TARGET_FINAL"* ]]; then
        echo "Failsafe sequence matched perfectly. Force rebooting system..."
        sudo reboot
    fi

done
