#!/bin/sh
# Draws the icon font from qalam.txt. Needs macOS 13 or later, and Python with fontTools.
set -e
cd "$(dirname "$0")/../.."
swift tool/icons/outline.swift tool/icons/qalam.txt > build/qalam.jsonl
"${PYTHON:-python3}" tool/icons/font.py build/qalam.jsonl
