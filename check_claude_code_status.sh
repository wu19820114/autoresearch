#!/bin/bash
# check_claude_code_status.sh
# 檢查 Mac Mini 上 Claude Code 的運行狀態
# 用法: bash check_claude_code_status.sh

set -euo pipefail

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "======================================"
echo "  Claude Code 狀態檢查工具 (macOS)"
echo "======================================"
echo ""

# 1. 檢查 Claude Code 是否已安裝
echo "【1】Claude Code 安裝狀態"
if command -v claude &> /dev/null; then
    CLAUDE_PATH=$(which claude)
    echo -e "  ${GREEN}✔ 已安裝${NC} — 路徑: $CLAUDE_PATH"
    CLAUDE_VERSION=$(claude --version 2>/dev/null || echo "無法取得版本")
    echo "  版本: $CLAUDE_VERSION"
else
    echo -e "  ${RED}✘ 未安裝${NC} — 請執行 'npm install -g @anthropic-ai/claude-code' 安裝"
fi
echo ""

# 2. 檢查 Claude Code 相關進程
echo "【2】Claude Code 進程狀態"
CLAUDE_PROCS=$(ps aux 2>/dev/null | grep -i "[c]laude" || true)
if [ -n "$CLAUDE_PROCS" ]; then
    PROC_COUNT=$(echo "$CLAUDE_PROCS" | wc -l | tr -d ' ')
    echo -e "  ${GREEN}✔ 正在運行${NC} — 找到 $PROC_COUNT 個相關進程"
    echo "$CLAUDE_PROCS" | while read -r line; do
        PID=$(echo "$line" | awk '{print $2}')
        CPU=$(echo "$line" | awk '{print $3}')
        MEM=$(echo "$line" | awk '{print $4}')
        CMD=$(echo "$line" | awk '{for(i=11;i<=NF;i++) printf "%s ", $i; print ""}')
        echo "  PID: $PID | CPU: ${CPU}% | MEM: ${MEM}% | CMD: $CMD"
    done
else
    echo -e "  ${YELLOW}— 沒有正在運行的 Claude Code 進程${NC}"
fi
echo ""

# 3. 檢查 Node.js 環境 (Claude Code 依賴)
echo "【3】Node.js 環境"
if command -v node &> /dev/null; then
    echo -e "  ${GREEN}✔ Node.js${NC}: $(node --version)"
else
    echo -e "  ${RED}✘ Node.js 未安裝${NC}"
fi
if command -v npm &> /dev/null; then
    echo -e "  ${GREEN}✔ npm${NC}: $(npm --version)"
else
    echo -e "  ${RED}✘ npm 未安裝${NC}"
fi
echo ""

# 4. 檢查 Claude Code 設定檔
echo "【4】Claude Code 設定檔"
CLAUDE_CONFIG_DIR="$HOME/.claude"
if [ -d "$CLAUDE_CONFIG_DIR" ]; then
    echo -e "  ${GREEN}✔ 設定目錄存在${NC}: $CLAUDE_CONFIG_DIR"
    # 列出設定檔
    CONFIG_FILES=$(ls -la "$CLAUDE_CONFIG_DIR" 2>/dev/null || true)
    if [ -n "$CONFIG_FILES" ]; then
        echo "  檔案列表:"
        ls -1 "$CLAUDE_CONFIG_DIR" 2>/dev/null | while read -r f; do
            echo "    - $f"
        done
    fi
else
    echo -e "  ${YELLOW}— 設定目錄不存在${NC} ($CLAUDE_CONFIG_DIR)"
fi
echo ""

# 5. 檢查網路連線 (Claude API 需要)
echo "【5】網路連線狀態"
if curl -s --max-time 5 -o /dev/null -w "%{http_code}" https://api.anthropic.com | grep -q "^[2-4]"; then
    echo -e "  ${GREEN}✔ 可連線到 Anthropic API${NC}"
else
    echo -e "  ${RED}✘ 無法連線到 Anthropic API${NC} — 請檢查網路或防火牆設定"
fi
echo ""

# 6. 檢查磁碟空間
echo "【6】磁碟空間"
DISK_USAGE=$(df -h / 2>/dev/null | tail -1)
DISK_USED=$(echo "$DISK_USAGE" | awk '{print $5}')
echo "  根目錄使用率: $DISK_USED"
USED_PCT=$(echo "$DISK_USED" | tr -d '%')
if [ "$USED_PCT" -gt 90 ] 2>/dev/null; then
    echo -e "  ${RED}⚠ 磁碟空間不足，可能影響 Claude Code 運行${NC}"
else
    echo -e "  ${GREEN}✔ 磁碟空間充足${NC}"
fi
echo ""

# 7. 檢查系統資源
echo "【7】系統資源概況"
if command -v sysctl &> /dev/null; then
    # macOS 特定
    TOTAL_MEM=$(sysctl -n hw.memsize 2>/dev/null || echo "0")
    if [ "$TOTAL_MEM" -gt 0 ] 2>/dev/null; then
        TOTAL_MEM_GB=$((TOTAL_MEM / 1073741824))
        echo "  總記憶體: ${TOTAL_MEM_GB} GB"
    fi
    CPU_CORES=$(sysctl -n hw.ncpu 2>/dev/null || echo "未知")
    echo "  CPU 核心數: $CPU_CORES"
else
    # Linux fallback
    if [ -f /proc/meminfo ]; then
        TOTAL_MEM=$(grep MemTotal /proc/meminfo | awk '{printf "%.1f GB", $2/1024/1024}')
        echo "  總記憶體: $TOTAL_MEM"
    fi
    CPU_CORES=$(nproc 2>/dev/null || echo "未知")
    echo "  CPU 核心數: $CPU_CORES"
fi
echo ""

echo "======================================"
echo "  檢查完成"
echo "======================================"
