<img src="Update%20FileVault%20Password%20Icon.png" alt="Update FileVault Password" width="128">

# Jamf Update FileVault Password
![platform][platform-Jamf-shield] ![language][language-zshell-shield] ![language][language-osascript-shield] ![ui][ui-AppleScript-shield]

**macOS** script for use in **Jamf** that prompts the logged-in user for their old and new password and updates their FileVault (APFS) password on the Data volume.

---

## Overview

| Script | Prompts User | Confirms New Password | Validates FileVault User | Updates FileVault Password | Runs Jamf Recon |
|--------|--------------|-----------------------|--------------------------|----------------------------|-----------------|
| [Jamf Update FileVault Password](Jamf%20Update%20FileVault%20Password.zsh) | ✅ | ✅ | ✅ | ✅ | ✅ |

---

## Table of Contents

- [What It Does](#what-it-does)
- [Where It Looks](#where-it-looks)
- [How It Works](#how-it-works)
- [Usage](#usage)
- [Notes for Developers](#notes-for-developers)

---

## What It Does

- Detects the logged-in console user and their GeneratedUID
- Confirms the user is a FileVault (cryptographic) user on the Data volume
- Prompts the user for their old password, new password, and new password again
- Updates the user's APFS FileVault password
- Runs `jamf recon` so Jamf picks up the FileVault Recovery key

---

## Where It Looks

**Data volume:**
```
diskutil info /System/Volumes/Data
```

**System-level paths:**
- `/usr/sbin/diskutil`
- `/usr/bin/dscl`
- `/usr/bin/osascript`
- `/usr/local/bin/jamf`

**Log file:**
```
~/Library/Logs/ORG/Jamf Update FileVault Password <date>.log
```

---

## How It Works

1. **Get User and Volume**
   - Reads the console user, their UID, and their GeneratedUID
   - Reads the Data volume's device identifier

2. **Validate User and Volume**
   - Exits if no user is logged in, the GeneratedUID is missing, or the Data volume can't be found
   - Checks `diskutil apfs listUsers` for the user's GeneratedUID and exits if they aren't a cryptographic user

3. **Get Passwords**
   - Shows hidden-answer AppleScript dialogs as the logged-in user for the old, new, and confirmed new password
   - Exits cleanly (code 0) if the user clicks Cancel
   - Exits if a password is empty or the new passwords don't match

4. **Change FileVault Password**
   - Runs `diskutil apfs changePassphrase` against the Data volume for the user's GeneratedUID

5. **Update Jamf Inventory**
   - Runs `jamf recon` to submit inventory and the FileVault Recovery key

---

## Usage

Intended to be deployed as a Jamf policy:

- Must be run as root
- Self Service (Software Center)
- Requires a logged-in user who is a FileVault unlock user, with FileVault enabled

---

## Notes for Developers

- Validation runs before any prompts, so users aren't asked for passwords on a Mac computer where the change can't work
- Passwords are never written to the log
- Targets `/System/Volumes/Data` since `/` is a sealed, read-only snapshot on macOS 11 and later
- Passwords are passed to `diskutil` as arguments, so they're briefly visible in the process list while it runs
- Dialogs go through `launchctl asuser` and System Events so they show in the user's session on macOS Sequoia and later

[platform-Jamf-shield]: https://img.shields.io/badge/platform-Jamf-blue
[language-zshell-shield]: https://img.shields.io/badge/language-zshell-green
[language-osascript-shield]: https://img.shields.io/badge/language-osascript-green
[ui-AppleScript-shield]: https://img.shields.io/badge/ui-AppleScript-yellow
