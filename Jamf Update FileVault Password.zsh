#!/bin/zsh --no-rcs

####################################################################################################
#
# Jamf Update FileVault Password
#
####################################################################################################
#
# Description
#
#   Securely prompts the current user to change their login password, updates the corresponding
#   APFS user passphrase on the system volume, and submits an inventory update to Jamf.
#
#   Based on:
#   https://community.jamf.com/t5/jamf-pro/a-reliable-fix-for-filevault-2-password-sync-issue/m-p/234241
#
####################################################################################################
#
# HISTORY
#
#   Version 1.0.0, 12.17.2026, Mike Fredette (@beatlemike)
#
####################################################################################################

####################################################################################################
#
# Global Variables
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Disk Info
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Get the device identifier of the Data volume (where FileVault users live)
data_volume=$(/usr/sbin/diskutil info /System/Volumes/Data | /usr/bin/awk -F': *' '/Device Identifier/{print $2}')

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# User
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Get the logged in user and their home folder
logged_in_user=$(/usr/bin/stat -f %Su /dev/console)
user_home=$(/usr/bin/dscl . -read "/Users/$logged_in_user" NFSHomeDirectory | /usr/bin/awk '{print $2}')

# Get the user's UID (for launchctl) and GeneratedUID (for APFS)
logged_in_uid=$(/usr/bin/id -u "$logged_in_user")
user_uuid=$(/usr/bin/dscl . -read "/Users/$logged_in_user" GeneratedUID | /usr/bin/awk '{print $2}')

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Use the user's Logs folder if someone's logged in, otherwise the system Logs folder
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	log_dir="/Library/Logs/ORG"
else
	log_dir="$user_home/Library/Logs/ORG"
fi
log_name="Jamf Update FileVault Password $(/bin/date "+%Y-%m-%d %H.%M.%S").log"
logfile="$log_dir/$log_name"

####################################################################################################
#
# Functions
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Logs a timestamped message to terminal
logMe() {
	local msg="$1"
	local notimestamp="$2"

	if [[ -z "$msg" || -n "$notimestamp" ]]; then
		echo "$msg"
		[[ -n "$logfile" ]] && echo "$msg" >> "$logfile"
		return
	fi

	local ts
	ts=$(date "+%b %e %T")

	echo "$ts $msg"
	[[ -n "$logfile" ]] && echo "$ts $msg" >> "$logfile"
}

# Logs a success message
logSuccess() {
	logMe "✅ $1"
}

# Logs a warning message
logWarn() {
	logMe "⚠️ $1"
}

# Logs an error message
logError() {
	logMe "❌ $1"
}

# Logs the closing banner and exits with the given code
exitScript() {
	logMe ""
	logMe "================================================================" "banner"
	if [[ "$1" -eq 0 ]]; then
		logMe " ✅ Jamf Update FileVault Password Complete" "banner"
	else
		logMe " ❌ Jamf Update FileVault Password Failed ($1)" "banner"
	fi
	logMe "================================================================" "banner"

	exit "$1"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Password Prompt
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Shows a hidden-answer dialog as the logged in user and returns what they typed (fails on Cancel)
promptPassword() {
	/bin/launchctl asuser "$logged_in_uid" /usr/bin/osascript \
		-e "tell application \"System Events\" to display dialog \"$1\" default answer \"\" with title \"Login Password\" buttons {\"Cancel\", \"OK\"} default button \"OK\" cancel button \"Cancel\" with hidden answer" \
		-e 'text returned of result' 2>/dev/null
}

####################################################################################################
#
# Do The Thing
#
####################################################################################################

/bin/mkdir -p "$log_dir"
[[ "$log_dir" == "$user_home"* ]] && /usr/sbin/chown -R "$logged_in_user" "$log_dir"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Begin Log
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "================================================================" "banner"
logMe " Jamf Update FileVault Password" "banner"
logMe "================================================================" "banner"
logMe ""

# Make sure someone is actually logged in
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	logError "No user logged in"
	exitScript 1
fi

logSuccess "Logged in user: $logged_in_user"
logSuccess "User home: $user_home"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Validate User and Volume
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Validate User and Volume" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# No GeneratedUID, no FileVault
if [[ -z "$user_uuid" ]]; then
	logError "Unable to determine GeneratedUID for $logged_in_user"
	exitScript 1
fi
logSuccess "User UUID: $user_uuid"

# Gotta know which volume we're unlocking
if [[ -z "$data_volume" ]]; then
	logError "Unable to determine Data volume"
	exitScript 1
fi
logSuccess "Data volume: $data_volume"

# Make sure the user can actually unlock the disk
if ! /usr/sbin/diskutil apfs listUsers "$data_volume" | /usr/bin/grep -qi "$user_uuid"; then
	logError "$user_uuid is not a cryptographic user on $data_volume"
	logMe "Available cryptographic users on $data_volume:"
	logMe "$(/usr/sbin/diskutil apfs listUsers "$data_volume")" "banner"
	exitScript 1
fi
logSuccess "$logged_in_user is a cryptographic user on $data_volume"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Get Passwords
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Get Passwords" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Ask for the old password
old_pass=$(promptPassword "Please enter your Old login password:") || { logWarn "User cancelled at old password prompt"; exitScript 0; }
[[ -z "$old_pass" ]] && logError "Old password was empty" && exitScript 1
logSuccess "Old password entered"

# Ask for the new password
new_pass=$(promptPassword "Please enter your New login password:") || { logWarn "User cancelled at new password prompt"; exitScript 0; }
[[ -z "$new_pass" ]] && logError "New password was empty" && exitScript 1
logSuccess "New password entered"

# Ask for it again, just to be sure
confirm_pass=$(promptPassword "Please confirm your New login password:") || { logWarn "User cancelled at confirm password prompt"; exitScript 0; }
[[ "$new_pass" != "$confirm_pass" ]] && logError "New passwords do not match" && exitScript 1
logSuccess "New password confirmed"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Change FileVault Password
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Change FileVault Password" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Swap the APFS passphrase for the user
if ! /usr/sbin/diskutil apfs changePassphrase "$data_volume" -user "$user_uuid" -oldPassphrase "$old_pass" -newPassphrase "$new_pass"; then
	logError "Failed to change FileVault password on $data_volume for $logged_in_user"
	exitScript 1
fi
logSuccess "FileVault password changed for $logged_in_user"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Update Jamf Inventory
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Update Jamf Inventory" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Send a recon so Jamf picks up the FileVault Recovery key
if ! /usr/local/bin/jamf recon; then
	logError "Jamf recon failed"
	exitScript 1
fi
logSuccess "Jamf recon complete"

####################################################################################################
#
# Exit
#
####################################################################################################

exitScript 0
