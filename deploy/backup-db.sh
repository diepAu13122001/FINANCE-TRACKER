#!/usr/bin/env bash
# Sao lưu Postgres mỗi ngày, giữ 14 ngày. Cài bằng cron, xem planer/AWS_DEPLOY.md.
set -euo pipefail
umask 077
dir="${BACKUP_DIR:-$HOME/backups}"
mkdir -p "$dir"
file="$dir/finance_tracker_$(date +%F_%H%M).dump"
docker exec ft_postgres pg_dump -U ft_user -d finance_tracker -Fc > "$file.tmp"
mv "$file.tmp" "$file"
find "$dir" -name 'finance_tracker_*.dump' -mtime +14 -delete
