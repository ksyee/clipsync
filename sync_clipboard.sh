#!/bin/bash
# Sync Windows clipboard image to WSL clipboard
# Usage: ./sync_clipboard.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PS_SCRIPT="$SCRIPT_DIR/save_clipboard_image.ps1"
TEMP_IMAGE="/tmp/wsl_clipboard_image.png"

# Convert WSL path to Windows path for temp file
WIN_TEMP_PATH=$(wslpath -w "$TEMP_IMAGE" 2>/dev/null || echo "C:\\Temp\\wsl_clipboard_image.png")

# Run PowerShell to save clipboard image
if powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(wslpath -w "$PS_SCRIPT")" -OutputPath "$WIN_TEMP_PATH" > /dev/null 2>&1; then
    # Wait a moment for file to be written
    sleep 0.1
    
    # Copy to WSL clipboard using xclip
    if [ -f "$TEMP_IMAGE" ]; then
        xclip -selection clipboard -t image/png -i "$TEMP_IMAGE"
        echo "✓ Image synced to WSL clipboard"
        exit 0
    else
        echo "✗ Image file not found"
        exit 1
    fi
else
    echo "✗ No image in Windows clipboard"
    exit 1
fi
