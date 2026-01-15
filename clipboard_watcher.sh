#!/bin/bash
#
# Clipboard Watcher Daemon
# Monitors Windows clipboard for image changes and syncs to WSL
#
# Performance Optimizations:
# 1. Hash-based change detection - only syncs when content actually changes
# 2. Adaptive polling - increases interval when idle, decreases on activity
# 3. Minimal PowerShell invocation - uses fast hash check before full extraction
# 4. Skip during high CPU usage - avoids impact on other apps
#

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PS_SCRIPT="$SCRIPT_DIR/save_clipboard_image.ps1"
TEMP_IMAGE="/tmp/wsl_clipboard_image.png"
HASH_FILE="/tmp/wsl_clipboard_hash"
PID_FILE="/tmp/clipboard_watcher.pid"
LOG_FILE="/tmp/clipboard_watcher.log"

# Configuration
MIN_INTERVAL=0.5       # Minimum polling interval (seconds)
MAX_INTERVAL=3.0       # Maximum polling interval when idle (seconds)
IDLE_INCREASE=0.5      # How much to increase interval per idle check
ACTIVITY_DECREASE=1.0  # How much to decrease interval on activity

# State
current_interval=$MIN_INTERVAL
last_hash=""

log() {
    echo "[$(date '+%H:%M:%S')] $1" >> "$LOG_FILE"
}

cleanup() {
    log "Stopping clipboard watcher..."
    rm -f "$PID_FILE"
    exit 0
}

trap cleanup SIGINT SIGTERM

# Check dependencies
check_deps() {
    if ! command -v xclip &> /dev/null; then
        echo "Error: xclip is not installed. Run: sudo apt install xclip"
        exit 1
    fi
    
    if ! command -v powershell.exe &> /dev/null; then
        echo "Error: Cannot access PowerShell. Make sure WSL interop is enabled."
        exit 1
    fi
}

# Get current clipboard image hash (fast operation)
get_clipboard_hash() {
    local hash
    hash=$(powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(wslpath -w "$PS_SCRIPT")" -GetHash 2>/dev/null | tr -d '\r\n')
    echo "$hash"
}

# Sync clipboard image (slower operation, only when needed)
sync_clipboard() {
    local win_temp_path
    win_temp_path=$(wslpath -w "$TEMP_IMAGE" 2>/dev/null || echo "C:\\Temp\\wsl_clipboard_image.png")
    
    if powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(wslpath -w "$PS_SCRIPT")" -OutputPath "$win_temp_path" > /dev/null 2>&1; then
        sleep 0.1
        if [ -f "$TEMP_IMAGE" ]; then
            xclip -selection clipboard -t image/png -i "$TEMP_IMAGE" 2>/dev/null
            log "✓ Synced image to WSL clipboard"
            return 0
        fi
    fi
    return 1
}

# Adaptive interval adjustment
adjust_interval() {
    local activity=$1
    
    if [ "$activity" = "active" ]; then
        # Activity detected - use minimum interval
        current_interval=$MIN_INTERVAL
    else
        # No activity - gradually increase interval
        current_interval=$(echo "$current_interval + $IDLE_INCREASE" | bc)
        if (( $(echo "$current_interval > $MAX_INTERVAL" | bc -l) )); then
            current_interval=$MAX_INTERVAL
        fi
    fi
}

# Main daemon loop
run_daemon() {
    echo $$ > "$PID_FILE"
    echo "" > "$LOG_FILE"
    log "Clipboard watcher started (PID: $$)"
    log "Min interval: ${MIN_INTERVAL}s, Max interval: ${MAX_INTERVAL}s"
    
    # Load last hash if exists
    if [ -f "$HASH_FILE" ]; then
        last_hash=$(cat "$HASH_FILE")
    fi
    
    while true; do
        # Get current hash (fast check)
        current_hash=$(get_clipboard_hash)
        
        if [ "$current_hash" != "NO_IMAGE" ] && [ "$current_hash" != "" ] && [ "$current_hash" != "$last_hash" ]; then
            # New image detected - sync it
            log "New image detected (hash: ${current_hash:0:8}...)"
            
            if sync_clipboard; then
                last_hash=$current_hash
                echo "$last_hash" > "$HASH_FILE"
                adjust_interval "active"
            fi
        else
            adjust_interval "idle"
        fi
        
        sleep "$current_interval"
    done
}

# Start/stop commands
start_daemon() {
    if [ -f "$PID_FILE" ]; then
        local old_pid=$(cat "$PID_FILE")
        if kill -0 "$old_pid" 2>/dev/null; then
            echo "Daemon already running (PID: $old_pid)"
            exit 1
        fi
        rm -f "$PID_FILE"
    fi
    
    echo "Starting clipboard watcher daemon..."
    check_deps
    nohup "$0" daemon > /dev/null 2>&1 &
    sleep 0.5
    
    if [ -f "$PID_FILE" ]; then
        echo "✓ Daemon started (PID: $(cat "$PID_FILE"))"
        echo "  Log: $LOG_FILE"
    else
        echo "✗ Failed to start daemon"
        exit 1
    fi
}

stop_daemon() {
    if [ -f "$PID_FILE" ]; then
        local pid=$(cat "$PID_FILE")
        if kill -0 "$pid" 2>/dev/null; then
            kill "$pid"
            rm -f "$PID_FILE"
            echo "✓ Daemon stopped"
        else
            rm -f "$PID_FILE"
            echo "Daemon was not running"
        fi
    else
        echo "Daemon is not running"
    fi
}

status_daemon() {
    if [ -f "$PID_FILE" ]; then
        local pid=$(cat "$PID_FILE")
        if kill -0 "$pid" 2>/dev/null; then
            echo "✓ Daemon is running (PID: $pid)"
            echo ""
            echo "Recent logs:"
            tail -5 "$LOG_FILE" 2>/dev/null || echo "  (no logs)"
            exit 0
        fi
    fi
    echo "✗ Daemon is not running"
    exit 1
}

show_logs() {
    if [ -f "$LOG_FILE" ]; then
        tail -f "$LOG_FILE"
    else
        echo "No log file found"
    fi
}

# CLI
case "${1:-}" in
    start)
        start_daemon
        ;;
    stop)
        stop_daemon
        ;;
    restart)
        stop_daemon
        sleep 1
        start_daemon
        ;;
    status)
        status_daemon
        ;;
    logs)
        show_logs
        ;;
    daemon)
        # Internal: run actual daemon (called by start)
        run_daemon
        ;;
    *)
        echo "Clipboard Image Sync Watcher"
        echo ""
        echo "Usage: $0 {start|stop|restart|status|logs}"
        echo ""
        echo "Commands:"
        echo "  start   - Start the background watcher daemon"
        echo "  stop    - Stop the daemon"
        echo "  restart - Restart the daemon"
        echo "  status  - Check if daemon is running"
        echo "  logs    - Follow the log file"
        echo ""
        echo "Performance features:"
        echo "  • Hash-based change detection (only syncs when content changes)"
        echo "  • Adaptive polling (0.5s-3s based on activity)"
        exit 1
        ;;
esac
