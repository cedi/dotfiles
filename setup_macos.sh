#!/usr/bin/env bash
# One-time macOS setup that isn't a preference, so nix-darwin doesn't do it:
# Remote Login, a Gatekeeper and FileVault check, Night Shift, login items,
# and restoring Raycast's settings. The defaults, the Dock, Touch ID for sudo
# and the computer name come from nix-darwin (nix/darwin/macos.nix and
# default.nix).
#
# Usage: ./setup_macos.sh (asks for the sudo password where needed)

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_header() {
  echo -e "\n${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
  echo -e "${BLUE}  $1${NC}"
  echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

print_status() {
  echo -e "  ${GREEN}✓${NC} $1"
}

configure_remote_login() {
  print_header "Remote Login (SSH)"

  # Check if already enabled
  if sudo systemsetup -getremotelogin 2>/dev/null | grep -q "On"; then
    print_status "Remote Login already enabled"
    return 0
  fi

  echo -e "  ${BLUE}→${NC} Enabling Remote Login (requires password)..."

  # Enable SSH
  sudo systemsetup -setremotelogin on

  if sudo systemsetup -getremotelogin 2>/dev/null | grep -q "On"; then
    print_status "Remote Login (SSH) enabled"
  else
    echo -e "  ${YELLOW}○${NC} Failed to enable Remote Login"
  fi
}

configure_security() {
  print_header "Security"

  # Enable Gatekeeper (App Store & Known Developers)
  if spctl --status 2>/dev/null | grep -q "enabled"; then
    print_status "Gatekeeper already enabled"
  else
    echo -e "  ${BLUE}→${NC} Enabling Gatekeeper (requires password)..."
    sudo spctl --global-enable
    print_status "Gatekeeper enabled"
  fi
  print_status "Allow apps from: App Store & Known Developers"

  # FileVault (full disk encryption)
  if fdesetup status | grep -q "FileVault is On"; then
    print_status "FileVault already enabled"
  else
    echo -e "  ${YELLOW}○${NC} FileVault is Off - enable manually in System Settings > Privacy & Security"
    echo -e "    ${YELLOW}(Requires recovery key setup which needs user interaction)${NC}"
  fi

  # 1 = Ask, 2 = Automatically allow when unlocked, 3 = Always allow
}

configure_night_shift() {
  print_header "Night Shift"

  if ! command -v nightlight &>/dev/null; then
    echo -e "  ${YELLOW}○${NC} nightlight not installed (the workstation profile installs it with Nix)"
    return 0
  fi

  nightlight schedule start
  nightlight temp 50

  print_status "Night Shift: Sunset to Sunrise"
}

configure_login_items() {
  print_header "Login Items"

  # Function to add login item if app exists
  add_login_item() {
    local app_path="$1"
    local app_name="$2"

    if [[ -e "$app_path" ]]; then
      # Check if already a login item
      if osascript -e "tell application \"System Events\" to get the name of every login item" 2>/dev/null | grep -q "$app_name"; then
        print_status "$app_name (already set)"
      else
        osascript -e "tell application \"System Events\" to make login item at end with properties {path:\"$app_path\", hidden:false}" 2>/dev/null
        print_status "$app_name"
      fi
    fi
  }

  # Add common apps as login items (only if installed)
  add_login_item "/Applications/Raycast.app" "Raycast"
  add_login_item "/Applications/1Password.app" "1Password"
  add_login_item "/Applications/iStatistica Pro.app" "iStatistica Pro"
  add_login_item "/Applications/Ice.app" "Ice"
  add_login_item "/Applications/OrbStack.app" "OrbStack"
  # Rex.app starts the bundled Rex server (and its tailnet node) that the iPhone/iPad apps connect to
  add_login_item "/Applications/Rex.app" "Rex"
}

configure_raycast() {
  print_header "Raycast Settings"

  local DOTFILES_DIR="${DOTFILES_DIR:-$HOME/.dotfiles}"
  local raycast_plist="$HOME/Library/Preferences/com.raycast.macos.plist"
  local backup_plist="$DOTFILES_DIR/.raycast.plist"

  # If backup exists in dotfiles, restore it
  if [[ -f "$backup_plist" ]]; then
    if [[ -f "$raycast_plist" ]]; then
      print_status "Raycast settings exist, skipping restore"
      echo -e "  ${YELLOW}To restore from backup: cp $backup_plist $raycast_plist${NC}"
    else
      cp "$backup_plist" "$raycast_plist"
      print_status "Raycast settings restored from dotfiles"
    fi
  else
    # No backup in dotfiles - offer to create one
    if [[ -f "$raycast_plist" ]]; then
      echo -e "  ${YELLOW}○${NC} No Raycast backup in dotfiles"
      echo -n "  Export current Raycast settings to dotfiles? [y/N] "
      read -r response
      if [[ "$response" =~ ^[Yy]$ ]]; then
        cp "$raycast_plist" "$backup_plist"
        print_status "Raycast settings exported to .raycast.plist"
      else
        print_status "Skipped Raycast backup"
      fi
    else
      print_status "Raycast not configured yet"
    fi
  fi
}

main() {
  configure_remote_login
  configure_security
  configure_night_shift
  configure_login_items
  configure_raycast
  echo -e "\n${GREEN}✓ macOS one-time setup done${NC}\n"
}

main "$@"
