#!/usr/bin/env bash
# BƯỚC 2 trên máy chủ – chạy MỘT lần, sau khi đã tải lên thư mục nhà (~) 4 file:
#   .env.may-chu  es_data.tgz  milvus_data.tgz  pg_data.tgz      (tạo trên máy SV bằng deploy/*.ps1)
#   bash ~/medrag/deploy/khoi-phuc-du-lieu.sh
# Làm: đặt .env, hỏi tên miền DuckDNS, nạp 3 kho dữ liệu vào volume Docker, build + chạy toàn bộ hệ thống.
# Máy SV và máy chủ cùng kiến trúc x86-64, cùng phiên bản ES / Milvus / PostgreSQL → chép thẳng dữ liệu, không lập chỉ mục lại.
set -euo pipefail
cd ~/medrag

if [ -f ~/.env.may-chu ]; then mv ~/.env.may-chu .env; chmod 600 .env; fi
[ -f .env ] || { echo "Thiếu file .env.may-chu – tải lên rồi chạy lại."; exit 1; }

if ! grep -q '^DOMAIN=..*' .env; then
  read -rp "Tên miền DuckDNS (vd. ten-ban.duckdns.org): " domain </dev/tty
  sed -i '/^DOMAIN=/d' .env
  echo "DOMAIN=${domain}" >> .env
fi

for v in es_data milvus_data pg_data; do
  f=~/"$v.tgz"
  [ -f "$f" ] || { echo "Thiếu $f – tải lên rồi chạy lại."; exit 1; }
  echo "== Nạp $v"
  sudo docker volume create "medrag_$v" >/dev/null
  sudo docker run --rm -v "medrag_$v":/v -v ~:/b alpine sh -c "rm -rf /v/* /v/..?* /v/.[!.]* 2>/dev/null; tar xzf /b/$v.tgz -C /v"
done

echo "== Build và chạy (lần đầu ~10–15 phút: tải image, cài thư viện, tải mô hình bge-m3)"
sudo docker compose --env-file .env -f deploy/docker-compose.yml up -d --build
sudo docker compose --env-file .env -f deploy/docker-compose.yml ps
echo
echo "XONG. Mở https://$(grep '^DOMAIN=' .env | cut -d= -f2) (HTTPS có thể mất 1–2 phút ở lần đầu)."
echo "Kiểm tra backend: curl -s https://$(grep '^DOMAIN=' .env | cut -d= -f2)/api/health"
