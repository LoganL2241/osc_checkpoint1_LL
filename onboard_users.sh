#!/bin/bash

##############################################################################################
# Script: onboard_users.sh
# Purpose: Automate user onboarding from a CSV file with full auditing,
#          validation, error handling, group management, directory setup,
#          and logging.
# Note: This script was made using Copilot based on the instructions given in the checkpoint.
##############################################################################################

#-------------------------------------------------------------#
# Ensure the script is run as root
#-------------------------------------------------------------#
if [[ $EUID -ne 0 ]]; then  # Checks if user id is not equal to 0, so not running as root.
   echo "This script must be run as root." >&2
   exit 1
fi

#-------------------------------------------------------------#
# Initial variable setup
#-------------------------------------------------------------#
users="users.csv"
logfile="/var/log/onboard_users.log"

#-------------------------------------------------------------#
#  Requirement 6 - Log all actions
#-------------------------------------------------------------#
# Every significant action must be logged with a timestamp. This function
# centralizes logging so the format is consistent and easy to audit.
log_action() {
  echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" >> "$logfile"
}

#--------------------------------------------------------------#
# Validate that the CSV file exists before attempting to read it
#--------------------------------------------------------------#
# If the CSV is missing, onboarding cannot proceed. This is a fatal error,
# but it is still logged for audit purposes.

if [[ ! -f "$users" ]]; then  # Checks if users file does not exist.
  echo "CSV file '$users' not found." >&2  #Prints error message and redirects to stderr.
  log_action "ERROR: CSV file '$users' not found." 
  exit 1
fi

#--------------------------------------------------------------#
# Main CSV processing loop (Requirement 1)
#--------------------------------------------------------------#
# Reads each line, splits fields by comma, and processes each user independently.
# Blank lines and comment lines are skipped to avoid unnecessary errors.
while IFS=',' read -r username groupname shell; do

  # Skip blank or comment lines
  [[ -z "$username" ]] && continue  # Checks if username field is empty, if so skips to the next line.
  [[ "$username" =~ ^# ]] && continue # Same as above but checking if the line starts with a comment.

  #--------------------------------------------------------------------------#
  # Input validation for each record (Requirement 7)
  #--------------------------------------------------------------------------#
  # Ensures all fields are present and username is safe and valid. Invalid
  # records are logged and skipped without stopping the entire script.
  if [[ -z "$groupname" || -z "$shell" ]]; then  # Checks if either groupname or shell are empty.
    log_action "ERROR: Invalid record for username '$username' — missing fields."
    continue
  fi

  # Username must contain only lowercase letters, digits, hyphens, underscores
  if [[ ! "$username" =~ ^[a-z0-9_-]+$ ]]; then  # Uses regex to ensure username is valid.
    log_action "ERROR: Invalid username '$username' — contains illegal characters."
    continue
  fi

  log_action "Processing user: $username"
  echo "Processing user: $username"

  #--------------------------------------------------------------------------#
  # Ensure the group exists or create it (Requirement 3)
  #--------------------------------------------------------------------------#
  # Groups define shared permissions and ownership. If the group does not exist,
  # it is created. Errors are logged and the user is skipped to avoid inconsistent
  # state.
  if getent group "$groupname" > /dev/null; then  # Checks group database to see if group exists and discards output.
    log_action "Group '$groupname' exists."
  else  # If group does not exist.
    if groupadd "$groupname"; then  # Attempts to create the group.
      log_action "Created group '$groupname'."
    else
      log_action "ERROR: Failed to create group '$groupname'."
      continue
    fi
  fi

  #--------------------------------------------------------------------------#
  # Create or update the user account (Requirement 2)
  #--------------------------------------------------------------------------#
  # Existing users have their shell updated. New users are created with a home
  # directory. Errors are logged and processing continues with the next record.
  if id "$username" &>/dev/null; then
    if usermod -s "$shell" "$username"; then
      log_action "Updated shell for user '$username' to '$shell'."
    else
      log_action "ERROR: Failed to update shell for '$username'."
      continue
    fi
  else
    if useradd -m -s "$shell" "$username"; then
      log_action "Created user '$username' with shell '$shell'."
    else
      log_action "ERROR: Failed to create user '$username'."
      continue
    fi
  fi

  #--------------------------------------------------------------------------#
  # Add the user to the specified group (Requirement 3 continuation)
  #--------------------------------------------------------------------------#
  # -aG ensures the user is added without removing them from other groups.
  if usermod -aG "$groupname" "$username"; then
    log_action "Added user '$username' to group '$groupname'."
  else
    log_action "ERROR: Failed to add '$username' to group '$groupname'."
  fi

  #--------------------------------------------------------------------------#
  # Ensure the user's home directory exists and is secure (Requirement 4)
  #--------------------------------------------------------------------------#
  # Home directories must exist, be owned by the user, and have restrictive
  # permissions (700) to protect privacy.
  homedir="/home/$username"  # Assigns home directory

  if [[ ! -d "$homedir" ]]; then  # Checks if the home directory does not exist.
    if mkdir -p "$homedir"; then  # Attempts to create home directory.
      log_action "Created home directory '$homedir'."
    else
      log_action "ERROR: Failed to create home directory '$homedir'."
      continue
    fi
  fi

  chmod 700 "$homedir"
  chown "$username":"$groupname" "$homedir"
  log_action "Set permissions (700) and ownership on '$homedir'."

 #--------------------------------------------------------------#
 # Requirement 5 - Create a project directory
 #--------------------------------------------------------------#
 # /opt/projects is the parent directory for all per-user project directories.
 # This function checks if a project directory exists, and if not creates one and assigns appropiate permissions.
 projectdir="/opt/projects/$username"  # Assigns directory name using username
 mkdir -p /opt/projects  # Makes root projects directory for per user directories to go in

  if [[ ! -d "$projectdir" ]]; then  # Checks if project directory does not exist.
    if mkdir -p "$projectdir"; then
      log_action "Created project directory '$projectdir'."  # If directory creation succeeded, log confirmation.
    else
      log_action "ERROR: Failed to create project directory '$projectdir'."  # If directory creation failed, log error.
      continue
    fi
  fi

  chmod 750 "$projectdir"  # Sets permissions so that the Owner may read/write/execute, Group can read/execute.
  chown "$username":"$groupname" "$projectdir"  # Sets the user to be directory owner and groupname to group.
  log_action "Set permissions (750) and ownership on '$projectdir'."


done < "$users"
