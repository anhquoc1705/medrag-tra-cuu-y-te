#!/usr/bin/env bash
# BƯỚC 1 trên máy chủ Google Cloud (Ubuntu 24.04) – chạy MỘT lần sau khi tạo máy:
#   curl -fsSL https://raw.githubusercontent.com/anhquoc1705/medrag-tra-cuu-y-te/main/deploy/cai-dat-may-chu.sh | bash
# Làm: thêm bộ nhớ ảo (swap) 4 GB, chỉnh hệ thống cho Elasticsearch, cài Docker, tải code về ~/medrag.
set -euo pipefail

echo "== 1/4 Bộ nhớ ảo (swap) 4 GB – phòng khi RAM 16 GB không đủ lúc build"
if ! sudo swapon --show | grep -q /swapfile; then
  sudo fallocate -l 4G /swapfile
  sudo chmod 600 /swapfile
  sudo mkswap /swapfile
  sudo swapon /swapfile
  echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab >/dev/null
fi

echo "== 2/4 Elasticsearch cần vm.max_map_count >= 262144"
echo 'vm.max_map_count=262144' | sudo tee /etc/sysctl.d/99-elasticsearch.conf >/dev/null
sudo sysctl --system >/dev/null

echo "== 3/4 Cài Docker (bản chính thức)"
if ! command -v docker >/dev/null; then
  curl -fsSL https://get.docker.com | sudo sh
fi
sudo systemctl enable --now docker

echo "== 4/4 Tải code về ~/medrag"
if [ -d ~/medrag/.git ]; then
  git -C ~/medrag pull --ff-only
else
  git clone https://github.com/anhquoc1705/medrag-tra-cuu-y-te.git ~/medrag
fi

echo
echo "XONG BƯỚC 1. Tiếp theo: tải lên (nút UPLOAD FILE của cửa sổ SSH) 4 file: .env.may-chu, es_data.tgz,"
echo "milvus_data.tgz, pg_data.tgz – rồi chạy:  bash ~/medrag/deploy/khoi-phuc-du-lieu.sh"
