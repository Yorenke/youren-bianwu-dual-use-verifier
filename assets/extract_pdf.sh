#!/bin/bash
# Licensed CC BY-NC 4.0 by Sun Xinghao, Esq. · Dacheng Law Offices (author affiliation)
# 用法: extract_pdf.sh <PDF路径> <输出TXT路径>
# 两用物项 Skill 第2步的零依赖 PDF 文本提取器（macOS）。
# 通道一：系统 PDFKit（osascript，无需 Xcode 许可/无需 pip，138页实测 <1 秒）
# 通道二：python3 + pypdf（备用）
# 两通道都失败 → 非零退出，调用方按"失败处理"降级（内置 Read 分页读），禁止让用户安装任何东西
set -e
pdf="$1"; out="$2"
[ -f "$pdf" ] || { echo "文件不存在: $pdf"; exit 1; }
d=$(mktemp -d /tmp/dcc_pdf.XXXXXX)
cat > "$d/extract.js" <<JSEOF
ObjC.import("Quartz"); ObjC.import("Foundation");
var doc = $.PDFDocument.alloc.initWithURL($.NSURL.fileURLWithPath("$pdf"));
if (doc.isNil()) { throw "PDFKit 无法打开"; }
var out = "";
for (var i = 0; i < doc.pageCount; i++) {
  out += "\n@@PAGE " + (i+1) + "@@\n" + doc.pageAtIndex(i).string.js;
}
$.NSString.stringWithString(out).writeToFileAtomicallyEncodingError("$d/out.txt", true, $.NSUTF8StringEncoding, null);
"pages=" + doc.pageCount;
JSEOF
if osascript -l JavaScript "$d/extract.js" >/dev/null 2>&1 && [ -s "$d/out.txt" ]; then
  mv "$d/out.txt" "$out"; echo "extracted via PDFKit: $out"; exit 0
fi
python3 - "$pdf" "$out" <<'PY' 2>/dev/null && [ -s "$out" ] && { echo "extracted via pypdf: $out"; exit 0; }
import sys
from pypdf import PdfReader
r = PdfReader(sys.argv[1])
with open(sys.argv[2], "w", encoding="utf-8") as f:
    for i, p in enumerate(r.pages):
        f.write(f"\n@@PAGE {i+1}@@\n" + (p.extract_text() or ""))
PY
echo "两通道均失败：调用方降级（内置 Read 分页读取）或停止"
exit 1
