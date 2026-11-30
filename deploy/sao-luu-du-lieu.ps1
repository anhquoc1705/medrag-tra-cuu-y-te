# Trên máy SV: đóng gói 3 kho dữ liệu Docker (Elasticsearch, Milvus, PostgreSQL) thành 3 file .tgz để tải lên máy chủ.
#   powershell -ExecutionPolicy Bypass -File deploy\sao-luu-du-lieu.ps1 -OutDir D:\medrag-sao-luu
# Dừng 3 container trong lúc đóng gói (dữ liệu nhất quán), xong bật lại. Dùng image postgres:16 có sẵn (có tar) – không tải thêm.
param([Parameter(Mandatory = $true)][string]$OutDir)

$ErrorActionPreference = "Stop"
if (-not (Test-Path $OutDir)) { throw "Thư mục $OutDir chưa có – tạo trước (hoặc chọn thư mục khác)." }
$OutDir = (Resolve-Path $OutDir).Path

$containers = "medrag-es", "medrag-milvus", "medrag-postgres"
$volumes = @{ es_data = "do_an_tt_2026_es_data"; milvus_data = "do_an_tt_2026_milvus_data"; pg_data = "do_an_tt_2026_pg_data" }

docker stop $containers | Out-Null
try {
    foreach ($name in $volumes.Keys) {
        Write-Host "Đóng gói $name ..."
        docker run --rm -v "$($volumes[$name]):/v:ro" -v "${OutDir}:/b" postgres:16 tar czf "/b/$name.tgz" -C /v .
        if ($LASTEXITCODE -ne 0) { throw "Đóng gói $name lỗi" }
    }
} finally {
    docker start $containers | Out-Null
}
Get-ChildItem $OutDir -Filter *.tgz | ForEach-Object { "{0,-18} {1,8:N1} MB" -f $_.Name, ($_.Length / 1MB) }
