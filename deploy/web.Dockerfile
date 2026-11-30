# Giao diện web: build React (Vite) rồi đưa vào Caddy. Build context = thư mục gốc dự án.
FROM node:22-slim AS build
WORKDIR /app
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY frontend/ ./
# Gọi backend qua cùng địa chỉ: https://<tên miền>/api/... (Caddy chuyển vào backend) → không cần CORS, không ghi cứng tên miền
ENV VITE_API_URL=/api
RUN npm run build

FROM caddy:2
COPY deploy/Caddyfile /etc/caddy/Caddyfile
COPY --from=build /app/dist /srv
