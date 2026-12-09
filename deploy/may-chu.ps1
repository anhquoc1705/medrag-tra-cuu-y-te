# Trên laptop SV: bật / tắt / xem trạng thái máy chủ Google Cloud "medrag".
#   deploy\bat-may-chu      bật máy, chờ đến khi web https://tracuuyte.duckdns.org trả lời được thì báo xong
#   deploy\tat-may-chu      tắt máy (Stop) cho đỡ tốn tín dụng
#   powershell -ExecutionPolicy Bypass -File deploy\may-chu.ps1 trang-thai
# Các container tự chạy lại khi máy bật (restart: unless-stopped), không cần SSH vào.
param([ValidateSet("bat", "tat", "trang-thai")][string]$Viec = "trang-thai")

$ErrorActionPreference = "Stop"
$gcloud = "D:\google-cloud-sdk\bin\gcloud.cmd"
$vung = "asia-southeast1-b"
$web = "https://tracuuyte.duckdns.org"

function Get-TrangThai { (& $gcloud compute instances describe medrag --zone $vung --format "value(status)").Trim() }

switch ($Viec) {
    "bat" {
        if ((Get-TrangThai) -ne "RUNNING") {
            Write-Host "Đang bật máy chủ medrag..."
            & $gcloud compute instances start medrag --zone $vung --quiet
        } else { Write-Host "Máy chủ đã chạy sẵn." }
        Write-Host "Chờ các dịch vụ khởi động (thường 2-5 phút)..."
        $batDau = Get-Date
        while ($true) {
            try {
                $r = Invoke-RestMethod "$web/api/health" -TimeoutSec 10
                if ($r.status -eq "ok") { break }
            } catch {}
            if (((Get-Date) - $batDau).TotalMinutes -gt 10) {
                Write-Host "Sau 10 phút web vẫn chưa sẵn sàng. Thử mở $web hoặc SSH vào máy kiểm tra." -ForegroundColor Yellow
                exit 1
            }
            Start-Sleep -Seconds 15
        }
        Write-Host "Xong: $web đã chạy." -ForegroundColor Green
        Write-Host "Nhớ tắt khi không dùng: deploy\tat-may-chu"
    }
    "tat" {
        if ((Get-TrangThai) -eq "TERMINATED") { Write-Host "Máy chủ đã tắt sẵn."; break }
        Write-Host "Đang tắt máy chủ medrag (khoảng 1-2 phút)..."
        & $gcloud compute instances stop medrag --zone $vung --quiet
        Write-Host "Đã tắt. Bật lại bằng: deploy\bat-may-chu" -ForegroundColor Green
    }
    "trang-thai" {
        $s = Get-TrangThai
        Write-Host ("Máy chủ medrag: " + $(if ($s -eq "RUNNING") { "đang chạy" } elseif ($s -eq "TERMINATED") { "đã tắt" } else { $s }))
    }
}
