# Lexit

![version](https://img.shields.io/github/v/tag/khelix-san/Lexit?label=version&sort=semver) ![license](https://img.shields.io/github/license/khelix-san/Lexit)

**Exit the Alexa clutter.** A script that debloats **Amazon Alexa tablets** and removes the **lock screen ads** using ADB, from **Windows, macOS or Linux**. No root, no unlocked bootloader, and every change can be undone.

> **Not affiliated with, endorsed by or sponsored by Amazon.** Amazon, Alexa, Fire, Kindle and Prime Video are trademarks of Amazon.com, Inc. or its affiliates. Other names belong to their respective owners. They are used here only to identify compatible devices and apps.

## Files

| File | Platform |
|---|---|
| `Lexit.ps1` | Windows (PowerShell 5.1 or 7) |
| `lexit.sh` | macOS and Linux (bash 3.2+) |

Both scripts do exactly the same thing and take the same options. See [CHANGELOG.md](CHANGELOG.md) for what changed in each version.

## Supported devices

| Device | Status |
|---|---|
| Alexa Tablet 8 (2026) | Tested |
| Other Alexa tablets (Android + Google Play) | Untested, likely to work. Run with `-DryRun` first |
| Old Fire tablets (Fire OS) | Not supported, different packages and settings |
| Non-Amazon tablets | Not applicable, nothing here targets them |

> **Disclaimer:** This was worked out by hand on one Alexa Tablet 8 running Android 16 with Google Play. Amazon can change package names or settings with any update. You use it at your own risk. Nothing is deleted from the system partition, and `-Revert` puts everything back.

---

## What it does

| Action | Packages / settings |
|---|---|
| **Uninstalls for your user** (restorable) | Amazon Kids, Kids browser, Silk browser, Amazon Music, Prime Video, Amazon Photos, Tips/tutorials, Customer service app, Alexa calendar, Kindle, Audible, YouTube Kids, YouTube Music, Google Meet |
| **Disables** | `com.amazon.kindle.kso` (special offers), `com.amazon.adidmanager` (advertising ID), `com.amazon.client.metrics`, `com.amazon.metrics`, `com.amazon.device.logmanager` (telemetry), `com.amazon.tablet.chameleon` (Fire OS → Play migration tool) |
| **Disables for system user 0** | `com.amazon.client.metrics` (it keeps running there otherwise) |
| **Turns off lock screen ads** | `settings put global LOCKSCREEN_AD_ENABLED 0` and `settings put global com.amazon.systemui.kso.mode 0` |
| **Disables the Amazon keyboard** | `com.amazon.firekeyboard`, **only if Gboard is already the default keyboard** |
| **Optional, with `-Extra`** | `com.amazon.ods.kindleconnect`, `com.amazon.kindle.magpie` (Kindle leftovers), `com.amazon.miracast.source` (screen mirroring), `com.amazon.venezia` (Amazon Appstore) |

What it does **not** touch: the Amazon launcher, system updates, account/identity services, Wi-Fi, power management, Alexa itself (`com.amazon.dee.app`, `com.amazon.tablet.voiceassistant`) and every other system service.

> **Why "for your user"?** The tablet has two Android users: **user 0**, a background system user, and **user 10** (or similar), which is your profile. Removing apps from user 0 has no visible effect. The script detects your active user automatically.

---

## Before you start: install Gboard and make it the default keyboard

The script disables the Amazon keyboard. If no other keyboard is set up, **you would be left unable to type**, so the script skips that step unless Gboard is already the default. Do this first:

1. Open the **Play Store** on the tablet and install **Gboard** (by Google).
2. Open **Settings → System → Keyboard → On-screen keyboard** (or search "keyboard" in Settings).
3. Turn **Gboard** on, then set it as the **default keyboard**.
4. Open any text field and check that Gboard appears.

---

## 1. Enable Developer options and USB debugging on the tablet

1. Open **Settings → About tablet** (sometimes under **Settings → Device options**).
2. Tap **Build number** **7 times**. Enter your PIN if asked. You will see "You are now a developer".
3. Go to **Settings → System → Developer options**. If you can't find it, search "developer" in Settings.
4. Turn on **USB debugging**.
5. *(Optional)* Turn on **Wireless debugging** if you want to connect without a cable.

---

## 2. Install ADB on the computer

**Windows** (PowerShell):

```powershell
winget install Google.PlatformTools
```

Then **close and reopen PowerShell** so the `adb` command is found.

**macOS** (needs [Homebrew](https://brew.sh)):

```bash
brew install --cask android-platform-tools
```

**Linux:**

```bash
sudo apt install adb                 # Debian / Ubuntu / Mint
sudo dnf install android-tools       # Fedora
sudo pacman -S android-tools         # Arch / Manjaro
```

On Linux, if `adb devices` shows `no permissions`, install the udev rules (`sudo apt install android-sdk-platform-tools-common` on Debian/Ubuntu) and replug the cable.

---

## 3. Connect the tablet to the computer

### Option A: USB cable

1. Connect the tablet with a USB-C data cable. If the tablet asks what the USB connection is for, **File transfer** is fine.
2. In a terminal (PowerShell on Windows) run:
   ```bash
   adb devices
   ```
3. On the tablet, accept the **"Allow USB debugging?"** prompt and tick **"Always allow from this computer"**.
4. Run `adb devices` again. You should see a serial number followed by **`device`**. If it says `unauthorized`, accept the prompt on the tablet.

### Option B: Wireless (same Wi-Fi network)

1. On the tablet: **Developer options → Wireless debugging → ON**, then tap the **"Wireless debugging"** label to open it.
2. Tap **"Pair device with pairing code"**. Note the **IP:port** and the **6-digit code**.
3. On the computer:
   ```bash
   adb pair 192.168.1.50:37123
   ```
   Use the IP:port shown in the pairing dialog, then enter the code.
4. Close the pairing dialog. On the Wireless debugging screen, note **"IP address & Port"**. This port is **different** from the pairing port.
   ```bash
   adb connect 192.168.1.50:41234
   ```
5. Check with `adb devices`.

You only pair once. **After every reboot the port changes**, so run `adb connect` again with the new port. If the cable and Wi-Fi are both connected you'll get "more than one device". Unplug one, or use `-Serial` / `--serial`.

---

## 4. Run the script

Start with a dry run. It prints the commands without changing anything.

### Windows

In PowerShell, go to the folder containing the script:

```powershell
cd $HOME\Downloads\lexit
```

Windows blocks downloaded scripts by default. Allow them for this PowerShell window only:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

Then:

```powershell
.\Lexit.ps1 -DryRun     # preview
.\Lexit.ps1             # run
.\Lexit.ps1 -Extra      # run, including the optional extras
```

### macOS / Linux

```bash
cd ~/Downloads/lexit
chmod +x lexit.sh
./lexit.sh --dry-run    # preview
./lexit.sh              # run
./lexit.sh --extra      # run, including the optional extras
```

At the end the script shows a summary and offers to reboot. After the reboot, check that:

- the lock screen shows **your** wallpaper with no Alexa/ad overlay,
- Gboard appears when you type,
- Wi-Fi and your Amazon account still work.

### Options

| Windows | macOS / Linux | Meaning |
|---|---|---|
| `-DryRun` | `--dry-run` | Print the ADB commands without running them |
| `-Extra` | `--extra` | Also disable Kindle leftovers, Miracast and the Amazon Appstore |
| `-Revert` | `--revert` | Undo everything: restore apps, re-enable packages, turn lock screen ads back on |
| `-Serial <id>` | `--serial <id>` | Target a specific device (serial or `IP:port`) when more than one is connected |

### Reading the output

- **`[OK]`**: done.
- **`[SKIP]`**: already removed, or that package doesn't exist on your firmware. This is harmless.
- **`[FAIL]`**: something unexpected. The ADB message is shown next to it.

---

## Undo

Undo everything:

```powershell
.\Lexit.ps1 -Revert      # Windows
```

```bash
./lexit.sh --revert     # macOS / Linux
```

Undo a single package by hand (replace `10` with your user, which you can find with `adb shell am get-current-user`):

```bash
adb shell cmd package install-existing --user 10 com.amazon.mp3   # restore an uninstalled app
adb shell pm enable --user 10 com.amazon.kindle.kso                # re-enable a disabled package
```

---

## Set your own lock screen wallpaper

On ad-supported devices the lock screen wallpaper option in **Settings** stays greyed out, even after Lexit has turned the ads off. Set the wallpaper with an app instead:

1. Install **Wallpaper & style** by Google from the Play Store. The Italian Play Store calls it **Sfondi**.
2. Pick your image and choose **Lock screen**, or **Home and lock screen**.
3. Lock the tablet to check.

**Google Photos** works too: open the image → ⋮ → **Use as** → **Wallpaper**. Lexit must have been run first, otherwise the Alexa/ad layer is drawn on top of your wallpaper.

---

## If the lock screen ads come back

A system update or an Amazon service may reset the settings. Run the script again, or just:

```bash
adb shell settings put global LOCKSCREEN_AD_ENABLED 0
adb shell settings put global com.amazon.systemui.kso.mode 0
```

---

## Extra tweaks (manual, optional)

- **Snappier UI:** Developer options → set *Window animation scale*, *Transition animation scale* and *Animator duration scale* to **0.5x**.
- **Keep the screen on while charging** (useful as a macropad / dashboard): Developer options → **Stay awake**.
- **Control the tablet from the computer:** install scrcpy (`winget install Genymobile.scrcpy` / `brew install scrcpy` / `sudo apt install scrcpy`), then run `scrcpy`.

## Troubleshooting

| Problem | Fix |
|---|---|
| `adb` is not recognized | Windows: reopen PowerShell after installing Platform Tools |
| `no permissions` (Linux) | Install the udev rules (see step 2) and replug the cable |
| `no devices/emulators found` | Reconnect the cable, or `adb connect IP:PORT` again (the port changes after a reboot) |
| `unauthorized` | Accept the debugging prompt on the tablet |
| `more than one device` | Unplug the cable or use `-Serial` / `--serial` |
| `running scripts is disabled` (Windows) | Run `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass` first |
| Can't type after the script | `adb shell pm enable --user 10 com.amazon.firekeyboard` |
| Lock screen wallpaper can't be changed in Settings | Expected on ad-supported devices. Use the Wallpaper & style app (see above) |
| "Tap to finish setting up your device" notification appears after a reboot | See [Setup notification comes back](#setup-notification-comes-back) below |

### Setup notification comes back

After running Lexit and rebooting, a **"Tap to finish setting up your device"** notification may appear, even though setup was already completed. Tapping it starts the "copy apps and data from another device" flow again.

What worked on the tested Alexa Tablet 8:

1. Tap the notification to open the setup flow.
2. When it asks you to choose a **Wi-Fi network**, tap **Continue setup offline**. This disconnects the Wi-Fi for a moment.
3. Reconnect to your Wi-Fi.
4. The flow then asks you to choose a **default browser**. Pick one, and setup completes.

The notification did not come back after that. No package had to be re-enabled.

> **Your mileage may vary.** This worked in one case and may not apply to every device or firmware. If it doesn't work for you, or you find another way, please [open an issue](../../issues/new/choose).

---

## Before you report a problem

Please [open an issue](../../issues/new/choose) and include:

- the tablet model (`adb shell getprop ro.product.model`) and Android version (`adb shell getprop ro.build.version.release`),
- your OS (Windows / macOS / Linux),
- the Lexit version (`-Version` / `--version`),
- the full output of the script, ideally a `-DryRun` / `--dry-run` first.

Reports from other Alexa tablets are welcome. They're how the supported-devices table grows.

---

## Legal notice

- **What Lexit is.** Lexit only runs standard Android Debug Bridge (ADB) commands that Android provides to every device owner: disabling or uninstalling apps for the current user, and changing system settings. It does not root the device, unlock the bootloader, modify system partitions, bypass any security or copy-protection mechanism, or contain any Amazon code, firmware or assets.
- **Ad-supported devices.** Devices sold "with Special Offers" are cheaper because they show ads. Turning those ads off with this tool may conflict with Amazon's device terms. **The official way is to remove Special Offers from your Amazon account for a one-time fee**, and if you want to be fully within the terms, that's what you should do. You are responsible for how you use Lexit on your own device.
- **Updates and services.** Amazon can re-enable packages or settings with any software update, and may restrict its services on modified devices. Lexit does not touch account, identity or update components.
- **Warranty.** Before sending the device for repair or support, run `-Revert` / `--revert` and reboot, so the device is in its stock configuration.
- **No warranty.** Lexit is provided "as is", without warranty of any kind. See [LICENSE](LICENSE). The authors are not liable for any damage, data loss, or loss of service resulting from its use.
- **Takedown / contact.** If you are a rights holder and have a concern about this repository, please open an issue and it will be addressed promptly.

## License

[MIT](LICENSE)
