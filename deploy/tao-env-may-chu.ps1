# Trên máy SV: tạo file .env.may-chu (cấu hình cho máy chủ) từ .env hiện tại – KHÔNG in giá trị key ra màn hình.
#   powershell -ExecutionPolicy Bypass -File deploy\tao-env-may-chu.ps1 -OutDir D:\medrag-sao-luu
# Thay đổi so với .env của máy SV:
#  - JWT_SECRET mới (chuỗi ngẫu nhiên 48 byte) – khoá ký token đăng nhập riêng cho máy chủ
#  - bỏ các dòng máy chủ tự đặt trong deploy/docker-compose.yml: ES_URL, MILVUS_URI, DATABASE_URL, HF_HOME, CORS_ORIGINS
#  - thêm DOMAIN= (để trống – script khoi-phuc-du-lieu.sh sẽ hỏi tên miền DuckDNS)
# Các key API (Groq, Gemini, Cloudflare), GOOGLE_CLIENT_ID, ADMIN_EMAILS, mật khẩu PostgreSQL giữ nguyên
# (PostgreSQL trên máy chủ không mở cổng ra ngoài; dữ liệu chép từ máy SV dùng đúng mật khẩu này).
param([Parameter(Mandatory = $true)][string]$OutDir)

$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$src = Join-Path $root ".env"
if (-not (Test-Path $src)) { throw "Không thấy $src" }
if (-not (Test-Path $OutDir)) { throw "Thư mục $OutDir chưa có – tạo trước (hoặc chọn thư mục khác)." }

$drop = "ES_URL", "MILVUS_URI", "DATABASE_URL", "HF_HOME", "CORS_ORIGINS", "JWT_SECRET", "DOMAIN"
$bytes = New-Object byte[] 48
[System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$secret = [Convert]::ToBase64String($bytes).TrimEnd("=").Replace("+", "-").Replace("/", "_")

$out = @()
foreach ($line in Get-Content $src -Encoding UTF8) {
    $key = ($line -split "=", 2)[0].Trim()
    if ($drop -contains $key) { continue }
    $out += $line
}
$out += "", "# --- máy chủ Google Cloud (tạo bằng deploy/tao-env-may-chu.ps1) ---", "JWT_SECRET=$secret", "DOMAIN="

$dest = Join-Path $OutDir ".env.may-chu"
# UTF-8 KHÔNG BOM, xuống dòng kiểu Linux (máy chủ Ubuntu đọc)
[System.IO.File]::WriteAllText($dest, (($out -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding $false))
Write-Host "Đã tạo $dest ($($out.Count) dòng). Các dòng bỏ: $($drop -join ', ')."
Write-Host "File chứa key API – KHÔNG gửi qua chat / email, chỉ tải thẳng lên máy chủ rồi xoá bản trên máy nếu muốn."
