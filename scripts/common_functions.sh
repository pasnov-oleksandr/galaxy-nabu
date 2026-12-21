#!/bin/bash

if [ -n "$TERM" ] && [ "$TERM" != "dumb" ]; then
    RED=$(tput setaf 1)
    GREEN=$(tput setaf 2)
    YELLOW=$(tput setaf 3)
    POWDER_BLUE=$(tput setaf 153)
    RESET=$(tput sgr0)
fi

function print_error() {
    printf "${RED}%s${RESET}\\n" "${*}" 1>&2
}

function print_warning() {
    printf "${YELLOW}%s${RESET}\\n" "${*}"
}

function print_success() {
    printf "${GREEN}%s${RESET}\\n" "${*}"
}

function print_info() {
    printf "${POWDER_BLUE}%s${RESET}\\n" "${*}"
}

function print_message() {
    printf "${RESET}%s${RESET}\\n" "${*}"
}

function print_header() {
    printf "${GREEN}%s${RESET}\\n" "${*}"
}
repo_root() {
  local script_dir
  script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  cd "${script_dir}/.." && pwd
}

load_deviceinfo() {
  local root
  root="$(repo_root)"
  if [ -f "${root}/config/deviceinfo" ]; then
    source "${root}/config/deviceinfo"
  elif [ -f "${root}/deviceinfo" ]; then
    source "${root}/deviceinfo"
  else
    echo "Missing config/deviceinfo" >&2
    return 1
  fi
}
require_zip_sources() {
  local dir="${1:-$(repo_root)/packages}"
  mkdir -p "$dir"
  local found
  found="$(find -L "$dir" -maxdepth 2 -type f -name "*.zip" | sort)"
  if [ -z "$found" ]; then
    print_warning "No .zip archives found in: $dir (place source .zip files here before unpacking)"
    return 1
  fi
  echo "$found"
}


# Prepend architecture-specific local tools dir (prevents x64/arm64 collisions)
_detect_host_arch() {
  case "$(uname -m)" in
    x86_64|amd64) echo "x86_64" ;;
    aarch64|arm64) echo "arm64" ;;
    *) uname -m ;;
  esac
}
HOST_ARCH="$(_detect_host_arch)"
LOCAL_TOOLS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tools/${HOST_ARCH}"
if [ -d "$LOCAL_TOOLS_DIR" ]; then
  export PATH="${LOCAL_TOOLS_DIR}:${PATH}"
fi
