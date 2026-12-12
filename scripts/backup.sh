#!/bin/bash
LOG_FILE="/opt/mini_project_pipeline/logs/sysadmin_backup.log"
SRC_DIR="/opt/mini_project_pipeline/data/clean/"
DEST_DIR="/var/backups/pipeline_kel4/"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Memulai backup rsync..." >> "$LOG_FILE"
rsync -avz --delete "$SRC_DIR" "$DEST_DIR" >> "$LOG_FILE" 2>&1
echo "[$(date '+%Y-%m-%d %H:%M:%S')] Backup selesai." >> "$LOG_FILE"
