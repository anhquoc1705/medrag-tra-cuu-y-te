#!/usr/bin/env bash
# Cập nhật máy chủ sau khi đã push code mới lên GitHub:   bash ~/medrag/deploy/cap-nhat.sh
# Giao diện web: ~1 phút, không gián đoạn. Backend: ~3–5 phút, gián đoạn vài giây lúc khởi động lại.
set -euo pipefail
cd "$(dirname "$0")/.."
git pull --ff-only
sudo docker compose --env-file .env -f deploy/docker-compose.yml up -d --build
sudo docker image prune -f >/dev/null   # xoá image cũ không dùng nữa cho đỡ tốn ổ đĩa
sudo docker compose --env-file .env -f deploy/docker-compose.yml ps
