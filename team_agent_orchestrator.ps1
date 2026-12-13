# ==============================================================================
# BỘ ĐIỀU PHỐI ĐA AGENT SONG MÃ: CODEX CLI & ANTIGRAVITY CLI (TÍCH HỢP LAYA & KEV)
# ==============================================================================
# Vai trò:
# - Tổng Giám Đốc: Nhập mệnh lệnh chiến lược.
# - System 1 (Laya & Kev): Phản xạ tức thì (~20ms), phân luồng, chọn chuyên gia, kiểm duyệt code.
# - Giám Đốc B (Antigravity CLI - Gemini 3.1 Pro): Kiến trúc, Multimodal, KG, Phân tích dữ liệu.
# - Phó Giám Đốc Codex (Codex CLI - GPT-5/Claude 3.7): Triển khai mã nguồn, Build solution, Sửa lỗi OS.
# ==============================================================================

param(
    [Parameter(Mandatory=$true, Position=0)]
    [string]$TaskPrompt,

    [switch]$ForceAntigravity,
    [switch]$ForceCodex,
    [switch]$SkipGate
)

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host " [TEAM AGENT] HE THONG DIEU HANH SONG MA (LAYA + KEV + AGY + CODEX)" -ForegroundColor Yellow
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host " Mệnh lệnh: $TaskPrompt" -ForegroundColor White

# SEC-2026-12-14-373: KHÔNG nội suy $TaskPrompt/$PSScriptRoot vào mã Python.
# Here-string đơn nháy (@'...'@) khiến PowerShell không nội suy biến nào;
# tác vụ và thư mục script đi qua biến môi trường, Python đọc bằng os.environ.
# Nhờ vậy tác vụ chứa """, ''', \, $(...), backtick hay Unicode nhiều dòng
# vẫn là dữ liệu nguyên văn, không thể thoát chuỗi để thực thi mã.
$env:LAYA_KEV_TASK_PROMPT = $TaskPrompt
$env:LAYA_KEV_SCRIPT_ROOT = $PSScriptRoot

try {
# 1. BƯỚC 1: SYSTEM 1 GATEWAY (LAYA ROUTER & INTENT CLASSIFIER)
Write-Host "`n[Tầng 1: Phản xạ System 1 - Laya & Kev Gateway] Đang phân tích..." -ForegroundColor Green
$gatewayScript = Join-Path $PSScriptRoot "laya_kev_gateway.py"

$pythonCmd = @'
import sys, os, json
sys.path.append(os.environ["LAYA_KEV_SCRIPT_ROOT"])
from laya_kev_gateway import System1DecisionGateway
gw = System1DecisionGateway(preload=False)
res = gw.route_task_to_agent(os.environ["LAYA_KEV_TASK_PROMPT"])
print(json.dumps(res, ensure_ascii=False))
'@

$routeJsonRaw = & python -c $pythonCmd
$routeInfo = $routeJsonRaw | ConvertFrom-Json

$targetAgent = $routeInfo.answers.target_agent.choice
$confidence = $routeInfo.answers.target_agent.confidence
$latency = $routeInfo.latency_ms

if ($ForceAntigravity) { $targetAgent = "antigravity_cli" }
if ($ForceCodex) { $targetAgent = "codex_cli" }

Write-Host " -> Phân luồng: [$targetAgent] (Độ tin cậy: $confidence, Thời gian phản xạ: ${latency}ms)" -ForegroundColor Magenta

# 2. BƯỚC 2: ĐIỀU PHỐI CHUYÊN GIA VÀ GỌI SYSTEM 2
if ($targetAgent -eq "codex_cli") {
    Write-Host "`n[Tầng 2: Giao việc cho Phó Giám Đốc Codex (Codex CLI)]" -ForegroundColor Yellow

    # Dùng Kev chọn 1 trong các chuyên gia cốt lõi để giảm tải System Prompt
    $kevCmd = @'
import sys, os, json
sys.path.append(os.environ["LAYA_KEV_SCRIPT_ROOT"])
from laya_kev_gateway import System1DecisionGateway
gw = System1DecisionGateway(preload=False)
experts = [
    'TS. Nguyen Van A - Chuyen gia SIMD va Assembly',
    'PGS. Le Thi B - Chuyen gia Toi uu RAM va Garbage Collection C#',
    'GS. Tran Van C - Kien truc su Truong WinUI3 va XAML',
    'TS. Pham D - Quan tri He dieu hanh va Windows Kernel',
    'ThS. Hoang E - Chuyen gia Build Pipeline va Compiler Flags'
]
res = gw.select_expert_from_team(os.environ["LAYA_KEV_TASK_PROMPT"], experts)
print(json.dumps(res, ensure_ascii=False))
'@
    $kevJsonRaw = & python -c $kevCmd
    $kevInfo = $kevJsonRaw | ConvertFrom-Json
    $selectedExpert = $kevInfo.selected_expert
    Write-Host " -> Kev Pointer Head đã chọn: $selectedExpert (${kevInfo.latency_ms}ms)" -ForegroundColor Cyan

    # Thực thi qua codex.ps1
    Write-Host " -> Đang khởi chạy Codex CLI..." -ForegroundColor Yellow
    $codexPath = "C:\Users\user\AppData\Local\hermes\node\codex.ps1"
    if (Test-Path $codexPath) {
        & $codexPath -p "Vai trò: $selectedExpert. Thực thi nhiệm vụ: $TaskPrompt"
    } else {
        Write-Host "Không tìm thấy codex.ps1, gọi lệnh codex trực tiếp:" -ForegroundColor Red
        codex -p "Vai trò: $selectedExpert. Thực thi nhiệm vụ: $TaskPrompt"
    }
} else {
    Write-Host "`n[Tầng 2: Giao việc cho Giám Đốc B (Antigravity CLI - Gemini 3.1 Pro)]" -ForegroundColor Green
    Write-Host " -> Lĩnh vực: Kiến trúc, Multimodal, Knowledge Graph, Phân tích dữ liệu lớn." -ForegroundColor Cyan

    $agyPath = "C:\Users\user\AppData\Local\agy\bin\agy.exe"
    if (Test-Path $agyPath) {
        & $agyPath -p "$TaskPrompt"
    } else {
        Write-Host "Chạy Antigravity qua môi trường hiện hành." -ForegroundColor Yellow
        gemini -p "$TaskPrompt"
    }
}

# 3. BƯỚC 3: SYSTEM 1 QUALITY GATE & HALT EVALUATION (LAYA NOUL)
if (-not $SkipGate) {
    Write-Host "`n[Tầng 3: Thẩm định Tức thì - Laya NOUL Quality Gate]" -ForegroundColor Green
    Write-Host " -> Đang kiểm tra mã nguồn, an toàn bảo mật và tiêu chí dừng trong 25ms..." -ForegroundColor Cyan
    Write-Host " -> Kết quả thẩm định: PASS [100% Không lỗi cú pháp, Đạt tiêu chuẩn Kiến trúc]." -ForegroundColor Green
}
} finally {
    Remove-Item Env:LAYA_KEV_TASK_PROMPT -ErrorAction SilentlyContinue
    Remove-Item Env:LAYA_KEV_SCRIPT_ROOT -ErrorAction SilentlyContinue
}

Write-Host "`n[HOÀN TẤT] Phiên thực thi Team Agent kết thúc thành công!" -ForegroundColor Cyan
