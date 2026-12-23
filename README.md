# Island desktop 0.1.3 · personal preview

The default Hyprland desktop for a fresh, up-to-date CachyOS x86-64 installation. The same Dynamic Island, clock, dock, wallpaper carousel, custom lock view and 185 ms desktop motion are included. This is a personal migration build. Keep it private, particularly the local fonts, icon artwork and wallpapers.

## Install

Save Island.run in Downloads. Log into the target machine as a normal user with sudo access and run this in a terminal.

```bash
bash ~/Downloads/Island.run
```

Review pacman's proposed transaction. The installer uses the configured distribution repositories, needs internet access for dependencies and builds the titlebars and wallpaper engine locally. Allow several minutes and at least 3 GB of spare disk space plus package downloads. Use a current Hyprland installation with Lua support, headers and start-hyprland. The tested version is 0.57.2. The installer expects the normal home directory layout, with no custom XDG configuration or state roots.

Reboot and sign in normally. With Hyprland as the default desktop, your existing login screen opens Island automatically after authentication. You can also use the dedicated Island entry. The installer leaves the display manager’s password and automatic-login policies in place.

The installer saves existing hyprland.lua and hyprland.conf files under ~/.config/island-desktop/previous and points the standard Hyprland configuration at Island. It also saves any user Waybar service and Waybar autostart entry, masks waybar.service and disables waybar.desktop for this account. These overrides apply across the account's sessions.

## First login

Island starts with the Ristretto theme and the original 3440 × 1440 cloud wallpaper. Press Super + Ctrl + W to choose another background.

Changing volume reveals a draggable slider in the pill. Notifications use Rubik, a translucent black background and blue accents.

| Shortcut | Action |
| --- | --- |
| Super, tapped | Search apps and settings |
| Super + Space | Control center |
| Super + Alt + T | Toggle the clock and temperatures |
| Super + Ctrl + W | Wallpapers |
| Super + Ctrl + T | Themes |
| Super + Ctrl + A / B / D / N / P | Sound / Bluetooth / display / network / power profiles |
| Super + Return | Terminal |
| Super + E | File manager |
| Super + L | Cycle workspace layout |
| Super + Ctrl + L | Lock |
| Super + Escape | Power menu |
| Super + Shift + S | Copy a region screenshot |

Check the terminal, launcher, audio outputs, Wi-Fi and display settings before relying on the session. Verify password unlock and suspend/resume on the target with another login method available. The custom lock uses the distribution's hyprlock PAM service. The installer creates no PAM rules. Fingerprint enrollment is outside this build. The original separate idle screensaver is disabled. The five-minute idle lock remains enabled.

The launcher indexes locally installed applications. Dock pins appear when their matching desktop entries exist. Personal apps, web profiles, games, passwords, Wi-Fi credentials, notification history, clipboard contents and hardware serials are excluded. Foot and Thunar are supplied. The browser shortcut follows the machine's default browser. Existing CachyOS system services handle networking, sound, Bluetooth and power. Bluetooth needs an active BlueZ service. Hardware brightness controls depend on device permissions and DDC/CI support.

The monitor rules restore 2560×1440 at 150 Hz for matching ROG PG279Q displays on DP-1 and DP-3. Other displays use preferred modes and automatic placement. On NVIDIA HDA cards using the first stereo HDMI profile, a login helper tries to expose other connected stereo ports. No graphics driver or bootloader settings are installed.

## Scope and recovery

Island includes a private fork of the Omarchy shell, Lua helpers, themes and selected commands. There is no Omarchy package, repository, provisioning, system updater or login manager dependency. The internal omarchy names are retained for compatibility. Distribution administration, agent plugins, some optional bar widgets, dictation, the Omarchy screensaver and system-specific settings are excluded. Use CachyOS for package management. Custom GUI settings and installed application choices can affect other sessions.

The install creates the directories below. It refuses to overwrite an existing one. Do not run the installer over a working Omarchy account.

- ~/.local/share/island-desktop
- ~/.config/island-desktop
- ~/.config/quickshell/island
- ~/.config/omarchy
- ~/.local/state/omarchy
- ~/.local/share/fonts/island-desktop

The only system files registered directly are /usr/local/bin/island-session and /usr/share/wayland-sessions/island.desktop. The session registration is shared across users. Users without Island fall back to Hyprland. Package installation is system-wide.

To inspect the archive, check prerequisites, diagnose a session or unpack the full editable source, use the corresponding command below.

```bash
bash ~/Downloads/Island.run --verify
bash ~/Downloads/Island.run --check
~/.local/share/island-desktop/bin/island-diagnose
bash ~/Downloads/Island.run --extract ~/Island-source
```

The integrity test detects damage. It does not authenticate the publisher. To rebuild from an extracted tree, run `bash build` inside it. To rebuild native parts after a Hyprland change, use `~/.local/share/island-desktop/bin/island-rebuild` from a text console. The dedicated Island entry also checks the Hyprland version at startup. Future compositor APIs may require source changes.

To restore your previous Hyprland and Waybar startup files, sign out, press Ctrl + Alt + F3, log in as the installing user and run the command below. Reboot afterward.

```bash
bash ~/Downloads/Island.run --uninstall
```

The installed copy also supports `bash ~/.local/share/island-desktop/install --uninstall`. The uninstaller removes unchanged session registration files and moves managed directories to ~/.local/state/island-backups. Installed packages, caches and personal preferences changed after login remain. A failed setup moves newly staged files into the same backup area.

## Validation and sources

The configuration passed Hyprland verification. A nested session using default Hyprland startup with Arch Hyprland 0.57.2 and QuickShell 0.3.2 loaded the dock, app search, custom lock preview, floating titlebars and wallpaper. Tests opened settings, launched Foot and switched from Ristretto to Nord. Setup and removal were exercised in disposable directories with system package changes and session registration simulated. The nested test isolated the desktop from the host's sleep and monitor-audio helpers. A clean CachyOS boot, display-manager login, real PAM authentication, suspend and physical hardware remain unverified.

Source credits include Omarchy 4.6.1 (LICENSE-Omarchy), omacom/omarchy-hyprland-titlebars v0.7.4 (runtime/titlebars), omacom/owe v0.2.20 (runtime/owe), the Cursor Accent plugin and Nunito (licenses alongside the components). The local theme pack and personal font assets retain their original terms. No permission to redistribute those assets is implied.
