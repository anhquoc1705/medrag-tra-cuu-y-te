# Triển khai trên Google Cloud – ghi chú vận hành

Tài khoản dùng thử: 300 USD (7.754.701 đ), **hết hạn 01/03/2027**. Không bấm **Upgrade** → không bao giờ bị trừ tiền thẻ.
Máy chủ: `medrag` – e2-highmem-2 (2 vCPU, 16 GB RAM), Singapore (`asia-southeast1-b`), Ubuntu 24.04, ổ 50 GB.

**Đã triển khai 30/11/2026:**

| | |
|---|---|
| Web | **https://tracuuyte.duckdns.org** (API: `/api/...`) |
| IP tĩnh | `35.240.176.19` (`medrag-ip`) – tên miền DuckDNS trỏ vào đây |
| Dự án GCP chứa máy | **My First Project** (`project-c1a60b73-6927-4af2-8a7`, gắn tài khoản thanh toán dùng thử) |
| Dự án chứa OAuth (đăng nhập Google) | `tra-cuu-y-te` – client `frontend`, origin đã thêm `https://tracuuyte.duckdns.org` |
| Tường lửa | `medrag-allow-web` (tcp 80, 443; udp 443) |
| APK | `D:\Android_Data\apk\tra-cuu-y-te_20261130_1910.apk` (gọi `https://tracuuyte.duckdns.org/api`) |
| gcloud CLI trên laptop | `D:\google-cloud-sdk\bin\gcloud.cmd` (đã đăng nhập) |

Lệnh nhanh từ laptop (thay cho bấm trên web):
```
D:\google-cloud-sdk\bin\gcloud.cmd compute instances stop medrag --zone asia-southeast1-b    # tắt máy
D:\google-cloud-sdk\bin\gcloud.cmd compute instances start medrag --zone asia-southeast1-b   # bật máy
D:\google-cloud-sdk\bin\gcloud.cmd compute ssh medrag --zone asia-southeast1-b               # vào dòng lệnh máy chủ
```

## 0. Các bước triển khai lần đầu

File triển khai ở thư mục `deploy/`: `docker-compose.yml` (cấu hình máy chủ), `Caddyfile` + `web.Dockerfile`
(giao diện web + HTTPS), các script `.sh` (chạy trên máy chủ) và `.ps1` (chạy trên laptop).

Sơ đồ: Internet → **Caddy** (cổng 80/443, HTTPS) → giao diện web (`/`) và backend (`/api/...`) → Elasticsearch,
Milvus, PostgreSQL (chỉ trong máy chủ, không mở ra ngoài).

**A. Trên laptop (Docker Desktop đang chạy)**
1. Tạo một thư mục chứa file chuyển lên máy chủ, ví dụ `D:\medrag-sao-luu`.
2. `powershell -ExecutionPolicy Bypass -File deploy\sao-luu-du-lieu.ps1 -OutDir D:\medrag-sao-luu`
   → `es_data.tgz`, `milvus_data.tgz`, `pg_data.tgz` (~300 MB).
3. `powershell -ExecutionPolicy Bypass -File deploy\tao-env-may-chu.ps1 -OutDir D:\medrag-sao-luu`
   → `.env.may-chu` (**chứa key – không gửi qua chat / email**).

**B. Trên Google Cloud**
4. Tạo máy: e2-highmem-2, Singapore `asia-southeast1-b`, Ubuntu 24.04 x86/64, ổ Balanced 50 GB, tích Allow HTTP + HTTPS.
5. Đặt **IP tĩnh**: VPC network → IP addresses → dòng IP của máy `medrag` → **Promote to static IP address**.
6. **DuckDNS** (duckdns.org, đăng nhập Google): tạo tên miền, ô *current ip* điền IP tĩnh → *update ip*.
7. Bấm **SSH** cạnh máy `medrag` → cửa sổ dòng lệnh mở trong trình duyệt. Dán lệnh:
   `curl -fsSL https://raw.githubusercontent.com/anhquoc1705/medrag-tra-cuu-y-te/main/deploy/cai-dat-may-chu.sh | bash`
8. Trong cửa sổ SSH: **UPLOAD FILE** → chọn 4 file ở `D:\medrag-sao-luu` (cả `.env.may-chu`).
9. `bash ~/medrag/deploy/khoi-phuc-du-lieu.sh` → nhập tên miền DuckDNS khi được hỏi. Lần đầu ~10–15 phút.
10. Mở `https://<tên miền>` – hỏi thử 1 câu.

**C. Sau khi web chạy**
11. Google Cloud Console → APIs & Services → Credentials → OAuth client của web → *Authorized JavaScript origins*
    thêm `https://<tên miền>` (để nút "Đăng nhập bằng Google" chạy).
12. Build APK trên laptop: `powershell -ExecutionPolicy Bypass -File frontend\build-apk.ps1 -ApiUrl https://<tên miền>/api`
    → file trong `D:\Android_Data\apk`.

**Cập nhật về sau** (sửa code → push GitHub): SSH vào máy → `bash ~/medrag/deploy/cap-nhat.sh`.

## 1. Tắt / bật máy chủ (tiết kiệm tín dụng những ngày không demo)

| | Máy đang chạy | Máy đã tắt (Stop) |
|---|---|---|
| Tiền máy | ~70.000 đ/ngày | 0 |
| Tiền ổ đĩa 50 GB | ~5.000 đ/ngày | ~5.000 đ/ngày (vẫn tính) |
| Dữ liệu | giữ nguyên | **giữ nguyên** (không mất gì) |

**Cách nhanh nhất – gõ lệnh trong terminal VS Code (đứng ở thư mục đồ án):**
```
deploy\bat-may-chu      # bật máy, tự chờ đến khi web chạy được rồi báo "Xong" (2–5 phút)
deploy\tat-may-chu      # tắt máy
```
(Trong PowerShell gõ `.\deploy\bat-may-chu` nếu lệnh không chạy. Script chính: `deploy\may-chu.ps1`.)

Hoặc bấm trên trang web Google Cloud như dưới đây.

**Tắt máy:**
1. Vào https://console.cloud.google.com → menu ☰ → **Compute Engine** → **VM instances**.
2. Tích ô vuông cạnh máy **medrag**.
3. Bấm nút **Stop** (Dừng, biểu tượng ■) ở thanh phía trên → bấm **Stop** lần nữa để xác nhận.
4. Chờ cột **Status** chuyển sang **Stopped** (biểu tượng xám) là xong.

**Bật máy:**
1. Vào lại **Compute Engine → VM instances**, tích ô cạnh **medrag**.
2. Bấm **Start / Resume** (Khởi động, biểu tượng ▶) → xác nhận.
3. Chờ Status thành dấu ✓ xanh, rồi **chờ thêm ~3–5 phút** để Elasticsearch, Milvus, backend tự chạy lại.
4. Mở web / app kiểm tra hỏi thử 1 câu.

⚠️ Lưu ý:
- **Bật máy trước giờ demo / bảo vệ ít nhất 10–15 phút.**
- KHÔNG bấm **Delete** (Xoá) – xoá là mất cả máy lẫn dữ liệu. **Stop** mới là tắt.
- KHÔNG bấm **Suspend** (Tạm ngưng) thay cho Stop – Suspend vẫn tính tiền lưu bộ nhớ RAM.
- Địa chỉ IP: phải dùng **IP tĩnh** (bước 5 ở trên) – nếu không, mỗi lần tắt/bật máy Google cấp IP mới và web / app
  Android sẽ không vào được. IP tĩnh khi máy tắt tốn thêm ~6.000 đ/ngày (vẫn rẻ hơn nhiều so với để máy chạy).

## 2. Theo dõi chi tiêu

- **Billing → Overview**: xem đã dùng bao nhiêu tín dụng, còn bao nhiêu ngày.
- Cảnh báo ngân sách `medrag-300`: 2.600.000 đ/tháng, email ở mốc 50% / 90% / 100%. Nhận email mốc 100% = tiêu bất
  thường → kiểm tra (có máy nào khác đang chạy không).
- Dự kiến nếu chạy 24/7: ~2,35 triệu đ/tháng (~91 USD) → 3 tháng ~7 triệu đ, nằm trong 7,75 triệu đ tín dụng.

## 3. Khi hết hạn dùng thử (01/03/2027)

Máy tự dừng, **không trừ tiền**. Dữ liệu trên máy bị xoá sau 30 ngày. Bản gốc (code + dữ liệu) vẫn nằm trên laptop và
GitHub.
