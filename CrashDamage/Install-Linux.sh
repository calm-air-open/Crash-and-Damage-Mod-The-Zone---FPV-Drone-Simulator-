#!/bin/sh
cd "$(dirname "$0")" || exit 1
if command -v python3 >/dev/null 2>&1; then
  python3 installer.py
else
  echo "Python 3.9 or newer is required. Install Python, then run this again."
  exit 1
fi
