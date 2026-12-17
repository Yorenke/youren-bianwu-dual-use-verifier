#!/bin/bash
# 游刃辨物 © 孙兴豪 · 北京大成律师事务所〔作者执业机构〕 · 署名-非商业 CC BY-NC 4.0
# 用法: pool_extract.sh <词根1> [词根2] ...
# 在清单池全文（L0 合并版 merged_*.txt ＋ L1 底版 list51.txt ＋ ann/*.txt 补条）一次完成命中定位＋原文上下文带出。
# 命中比对提示：同一物项族若底版/补条有而合并版无＝该条已被修订公告删除/改号（须以合并版为准，见 SKILL.md 第2步、铁律5）。
# 输出: 逐文件逐命中区间打印前后各若干行原文，重叠区间自动合并、按行号排序。
# 铁律: 本脚本只做"定位＋带出原文"，参数判定仍须逐条读回原文，禁止只引行号不读原文。
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
POOL="$HERE/../pool_cache"
# 池 = L0 合并版 txt（现行有效，首选）＋ L1 底版 list51.txt ＋ ann/*.txt 修订公告补条。
# 合并版文件名约定 merged_*.txt；任一存在即可建池。
shopt -s nullglob
MERGED=("$POOL"/merged_*.txt)
[ -f "$POOL/list51.txt" ] || [ ${#MERGED[@]} -gt 0 ] || { echo "池不存在（既无 merged_*.txt 也无 list51.txt，先按第2步建池）" >&2; exit 1; }
[ $# -gt 0 ] || { echo "用法: pool_extract.sh <词根1> [词根2] ..." >&2; exit 1; }
PAT=$(IFS='|'; echo "$*")
BEFORE=2; AFTER=8
for f in "${MERGED[@]}" "$POOL/list51.txt" "$POOL"/ann/*.txt; do
  [ -f "$f" ] || continue
  grep -qE "$PAT" "$f" || continue
  echo "═══════ 文件: $(basename "$f") ═══════"
  grep -nE "$PAT" "$f" | cut -d: -f1 | sort -n | awk -v a=$BEFORE -v b=$AFTER '
    NR==1{ s=$1-a; e=$1+b; next }
    { if ($1-a<=e+1) { if ($1+b>e) e=$1+b } else { print s" "e; s=$1-a; e=$1+b } }
    END { print s" "e }' | while read -r s e; do
      [ "$s" -lt 1 ] && s=1
      echo "----- 行 $s-$e -----"
      sed -n "${s},${e}p" "$f"
    done
done
