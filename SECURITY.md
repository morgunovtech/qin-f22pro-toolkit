# Security and scope

## What this is for

This is a personal **diagnostics and digital-multitool** setup for a phone you
own. Everything here is defensive or diagnostic and is meant to be pointed at
**your own devices and your own networks**:

- see your own Wi-Fi environment, your own LAN hosts and open ports, your own
  app traffic ("what phones home");
- cut malicious/ad domains at the system level (Private DNS, only if you ask for it);
- not open phishing links from QR codes blindly;
- read your own car's OBD-II data, your own BLE devices, GPS satellites;
- control your own TVs and air conditioners over IR.

## What it deliberately does not do

- **No offensive use.** Do not scan networks, capture traffic, transmit IR, or
  probe devices you do not own or do not have explicit permission to test. The
  network scan in `qt` starts only when you choose a network: the Wi-Fi the
  phone is on, or another one by an address you type. It looks at the 256
  addresses around that one (`/24`), whatever the size of the network. It is intended for your
  own or your work network, with permission.
- **No radio attacks, no card cloning.** This hardware cannot do Wi-Fi monitor
  mode, deauth/rogue-AP detection, or NFC read/clone — and this toolkit does
  not try to.
- **No credential or key harvesting.** The backup script copies settings
  only; it never copies SSH keys, Syncthing keys, or app accounts.

## Root on the phone

- Only scripts of this repo use it: the start screen, the USB stick, the Wi-Fi router, the remotes, the digits held down
  on the home screen, the games (`j2me-set.sh`, `j2me-saves.sh`, `j2me-mode.sh`). The games listen on no port and send nothing.
- The installer turns off neither Google Play Protect nor Magisk's questions.
- Root for Termux is root for everything you run in Termux.

## No secrets, no firmware in this repo

The phone's firmware backup (partition dumps, `nvram`, `persist`, `otp`, …),
flashing logs, device-unique identifiers (IMEI, MEID, SoC ID), app binaries, games,
saves, and the owner's acceptance-test screenshots are **not** part of this
repository and must never be committed to it. CI runs a gitleaks secret scan
on every push and pull request as a second line of defence.

## Reporting

Found something sensitive that slipped in, or a security problem with the
scripts? Open an issue, or contact the maintainer listed on the GitHub profile.
