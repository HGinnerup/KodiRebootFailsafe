# KodiRebootFailsafe

Reboot a hung Kodi box on a Raspberry Pi with nothing but the TV remote.

When Kodi freezes on a black screen, the usual fix is to pull the Pi's power cable or log in over SSH.
This small Bash daemon gives you a third way: it listens to the HDMI-CEC traffic between the TV and the Pi below Kodi, and reboots the Pi when it sees a deliberate button sequence from the remote.
It is for anyone who runs Kodi on a Raspberry Pi connected to a TV with HDMI-CEC, and wants the household to be able to recover it from the sofa.

![How it works: the remote's key presses reach the Pi over HDMI-CEC; cec-ctl listens beside Kodi, a state machine counts Select presses and reboots on Standby after ten, and a link keeper registers the Pi on the CEC bus while Kodi is gone](docs/images/how-it-works.png)

The diagram above shows the path of a key press and the two loops of the script, described under [How it works](#how-it-works).

![A reboot from the sofa, step by step: holding OK sends repeated Select key events that the script counts to 10, turning the TV off sends Standby and the script reboots the Pi, and after boot the script stands in on the CEC bus until Kodi is back](docs/images/reboot-step-by-step.png)

The second diagram follows one reboot from the sofa, with the lines the script logs at each step, as described under [How to use](#how-to-use).

## How to use

Hold down the remote's **OK/Select/Enter** button for **at least 10 seconds**, then **turn off the TV**.
The Pi reboots.

What counts is 10 consecutive *Select* key events followed by the TV's *Standby* command.
Holding the button makes the TV repeat the key event, so 10 seconds is a safe margin; pressing Select 10 times works as well.
Any other button pressed in between resets the count to zero.

## How it works

The script, [`cec_failsafe.sh`](cec_failsafe.sh), runs two loops.

1. **Passive monitoring:** `cec-ctl --monitor-all` from the Linux kernel's CEC framework prints every message on the HDMI-CEC bus (`/dev/cec0`).
   Monitoring does not take the CEC adapter away from Kodi, so the daemon sees the remote's key presses whether Kodi is running, frozen or gone.
2. **A small state machine** reads that output line by line:
   a *Select* key event counts up, any other key event resets the count, and a *Standby* message after 10 or more counts runs `reboot`.
3. **Link keeper:** a background loop checks every 2 seconds whether a Kodi process is running.
   If Kodi has crashed and released the adapter, the loop registers the Pi as a CEC playback device itself, so the TV keeps sending remote key presses to it.
   As soon as Kodi is back, the loop clears that registration so the two never fight over the adapter.

## Requirements

- A Raspberry Pi (or other Linux machine) whose HDMI-CEC adapter the kernel exposes as `/dev/cec0`.
- A TV with HDMI-CEC enabled, connected to that HDMI port.
- `cec-ctl`, from the `v4l-utils` package, and `curl` to download the script.

```bash
sudo apt update
sudo apt install v4l-utils curl -y
```

## Installation

Download the script into your system binary directory and make it executable:

```bash
sudo curl -sSL https://raw.githubusercontent.com/HGinnerup/KodiRebootFailsafe/refs/heads/main/cec_failsafe.sh -o /usr/local/bin/cec_failsafe.sh
sudo chmod +x /usr/local/bin/cec_failsafe.sh
```

## Setting up the systemd service

Run the script as a `systemd` service, so it starts at boot and is restarted if it ever stops.

1. Create the service file:

   ```bash
   sudo nano /etc/systemd/system/cec-failsafe.service
   ```

2. Paste this configuration.
   It starts the script once the system is up, runs it as root so it can reboot, and restarts it 5 seconds after it stops, unless an administrator stops it:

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

3. Reload systemd, enable the service at boot and start it now:

   ```bash
   sudo systemctl daemon-reload
   sudo systemctl enable cec-failsafe.service
   sudo systemctl start cec-failsafe.service
   ```

## Monitoring and maintenance

The script logs every CEC message it sees, its progress through the sequence and each time the link keeper steps in or steps aside.
Follow it in the system journal:

```bash
sudo journalctl -u cec-failsafe.service -f
```

To stop the listener, or keep it from starting at boot:

```bash
sudo systemctl stop cec-failsafe.service
sudo systemctl disable cec-failsafe.service
```

## Limits

- It reboots through the operating system's `reboot` command, so it helps when Kodi or the desktop hangs, not when the Linux kernel itself has frozen.
- The reboot comes without a confirmation: pressing Select 10 times in a row in Kodi and then turning off the TV also reboots the Pi.
- It reads `cec-ctl`'s text output, so the key names it matches (`select (0x00)` and `STANDBY (0x36)`) depend on that output format.
- It treats any process whose command line contains `kodi` as Kodi running, and it uses `/dev/cec0` only.
- The two buttons are set at the top of the script, and the count of 10 and the device in its code; there is no configuration file.
