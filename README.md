# Raspberry Pi CEC Hardware Failsafe Listener

A lightweight, crash-proof Bash daemon that monitors the Raspberry Pi's native HDMI-CEC bus layer. It listens for a specific emergency sequence from your TV remote control to trigger a hardware-level system reboot—even if your media center software (like Kodi) completely crashes or hangs.

## How to use 

Hold down the remote-control **Enter/Select/Ok** button for **at least 10 seconds**, and **then turn off the TV**. This will reboot the raspberry pi.

## How It Works

1. **Passive Eavesdropping**: Using native Linux kernel utilities (`cec-ctl`), the script mirrors all incoming HDMI-CEC packets over the physical bus without snatching exclusive access away from Kodi.
2. **Crash & Freeze Resilient**: Because it taps into the underlying hardware layer (`/dev/cec0`), it catches remote button presses even if Kodi freezes into a black screen.
3. **Automated Port Takeover**: If Kodi suffers a hard crash and drops its connection, a background watchdog process steps in within seconds to keep the TV's logical link alive. The moment Kodi starts back up, the script steps aside instantly to prevent hardware resource fights.
4. **The Failsafe Sequence**: The script monitors for exactly **10 consecutive clicks** of your chosen target button, immediately followed by hitting the **Standby** command. Any other button pressed during the sequence instantly resets the counter back to zero.

---

## Dependencies

The script relies strictly on native Linux kernel drivers and tools rather than third-party binary locks.

```bash
sudo apt update
sudo apt install v4l-utils git -y
```

---

## Installation

Download the script directly into your system binary directory and make it executable:

```bash
sudo curl -sSL https://raw.githubusercontent.com/HGinnerup/KodiRebootFailsafe/refs/heads/main/cec_failsafe.sh -o /usr/local/bin/cec_failsafe.sh
sudo chmod +x /usr/local/bin/cec_failsafe.sh
```

---

## Setting Up the Systemd Service

To ensure the safety net runs persistently in the background from the moment the Raspberry Pi power cable is plugged in, install it as a `systemd` system service.

### 1. Create the Service File
Open a new service configuration file:

```bash
sudo nano /etc/systemd/system/cec-failsafe.service
```

### 2. Paste the Service Configuration
Paste the configuration layout below. This tells the system to start the script after the multi-user terminal is ready and to auto-restart it indefinitely unless manually stopped by an administrator:

```ini
[Unit]
Description=Kernel-Level CEC Failsafe Reboot Listener
After=multi-user.target

[Service]
Type=simple
ExecStart=/usr/local/bin/cec_failsafe.sh
User=root

# Keep restarting the service automatically unless explicitly stopped
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
```

### 3. Enable and Start the Service
Register your new service file with the system management engine, configure it to fire automatically on system boot, and launch it right now:

```bash
# Reload the system daemon configs
sudo systemctl daemon-reload

# Enable automatic start on system boot
sudo systemctl enable cec-failsafe.service

# Start the service right now
sudo systemctl start cec-failsafe.service
```

---

## Monitoring and Maintenance

You can easily trace the state engine counters, watch incoming commands, or confirm the Kodi background takeover loop is healthy by inspecting the system journal output:

```bash
# View real-time log outputs
sudo journalctl -u cec-failsafe.service -f
```

If you ever need to temporarily stop or disable the emergency listener sequence, use standard system controls:

```bash
# Stop the daemon
sudo systemctl stop cec-failsafe.service

# Disable starting on boot
sudo systemctl disable cec-failsafe.service
```
