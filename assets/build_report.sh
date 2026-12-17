#!/bin/bash
# © Sun Xinghao, Esq. · Dacheng Law Offices (author affiliation) · CC BY-NC 4.0
# build_report.sh —— 把 report_shell.html 的 {{占位符}} 填成实际内容，一步产出自包含报告页。
# 用法: build_report.sh <独立定位卡.html> <字段文件> <输出报告.html>
# 可选环境变量 SHELL_TPL=<路径> 指定壳文件(默认同目录 report_shell.html)。
# 字段文件用 ===KEY=== 分块，块内原样 HTML/文字：TITLE LEAD ITEM NEAR REL FORM HIT TBL1 TBL2 QUAL QUALKIND HITMODE（CARDSRCDOC/FURTHER 自动；旧 TIMINGTITLE/TIMING1 已废）
# QUALKIND：仅 nomatch 生效，决定「定性」框左竖条颜色——填 p1/他制度/军品/核/监控化学品/易制毒/商用密码/文物 → 紫色(q-p1)；缺省或填 nomatch/普通 → 绿色「可自由出口」(默认)。
# HITMODE 含 nomatch/无匹配/未命中（表①搜不到物项）→【进一步分析】注入 further_nomatch.html，且 build 自动剥离「表②·用途要件」＋「管制编码定位卡」两段、改在表①下方注入「定性」框(内容取 ===QUAL===)；缺省/命中→ further_hit.html，走表②＋定位卡、剥离定性框
# HITMODE 含 nomatch/无匹配/未命中（表①无匹配）→【进一步分析】注入 further_nomatch.html；缺省/命中→ further_hit.html
# (CARDSRCDOC 由本脚本自动从定位卡转义注入，勿手填；FURTHER 由本脚本按 HITMODE 自动选预制块注入，勿手填；全面管制条款声明已焊入 report_shell.html)
set -euo pipefail
CARD="${1:?用法: build_report.sh <card.html> <fields> <out.html>}"
FIELDS="${2:?缺少字段文件}"
OUT="${3:?缺少输出报告路径}"
HERE="$(cd "$(dirname "$0")" && pwd)"
SHELL_TPL="${SHELL_TPL:-$HERE/report_shell.html}"
[ -f "$CARD" ] || { echo "定位卡不存在: $CARD" >&2; exit 1; }
[ -f "$FIELDS" ] || { echo "字段文件不存在: $FIELDS" >&2; exit 1; }
[ -f "$SHELL_TPL" ] || { echo "报告壳不存在: $SHELL_TPL" >&2; exit 1; }

perl -e '
  my ($shell,$cardf,$fieldsf,$out,$here)=@ARGV;
  local $/; open my $s,"<",$shell or die "读壳失败:$!"; my $t=<$s>; close $s;
  # 解析字段块
  open my $ff,"<",$fieldsf or die "读字段失败:$!"; my $fc=<$ff>; close $ff;
  my %h; my $cur; 
  for my $line (split /\n/,$fc,-1){
    if($line=~/^===\s*([A-Z0-9_]+)\s*===\s*$/){ $cur=$1; $h{$cur}=""; next; }
    if(defined $cur){ $h{$cur}.= $line."\n"; }
  }
  for my $k (keys %h){ $h{$k}=~s/\s+$//; }   # 去尾部空白
  # 定位卡转义进 srcdoc: & -> &amp; 然后 " -> &quot;  (< > 在属性内合法)
  open my $cf,"<",$cardf or die "读卡失败:$!"; my $card=<$cf>; close $cf;
  $card=~s/&/&amp;/g; $card=~s/"/&quot;/g;
  $h{CARDSRCDOC}=$card;
  # 【进一步分析】按表①命中与否自动选预制块：===HITMODE=== 值为 nomatch 走无匹配块，缺省/其它值走命中块
  my $mode=(defined $h{HITMODE} && $h{HITMODE}=~/nomatch|no[-_ ]?match|无匹配|无命中|未命中/i)?"nomatch":"hit";
  my $ffile="$here/further_$mode.html";
  open my $fu,"<",$ffile or die "读进一步分析块失败($ffile):$!"; my $fbody=<$fu>; close $fu; $fbody=~s/\s+$//;
  $h{FURTHER}=$fbody;
  # nomatch（表①搜不到物项）：保留表①下方独立的「定性」段(QUALSEC，内容取 ===QUAL===)，剥离「表②·用途要件」＋「管制编码定位卡」两段(OPTSEC)
  # hit（表①有命中条目）：走表②＋定位卡(OPTSEC)，剥离「定性」段(QUALSEC)
  if($mode eq "nomatch"){
    $t =~ s/[ \t]*<!--OPTSEC-START-->.*?<!--OPTSEC-END-->\n?//s or warn "⚠ 未找到 OPTSEC 段(壳被改?)\n";
    $t =~ s/<!--QUALSEC-START-->|<!--QUALSEC-END-->//g;
    # nomatch 无表②/定位卡，表①编号失去意义→标题去掉「表① · 」只留「管制清单分析」(2026-12-10 用户定稿)
    $t =~ s/>\s*表①\s*·\s*管制清单分析\s*</>管制清单分析</;
    $h{QUAL} = defined $h{QUAL} ? $h{QUAL} : "";
    if($h{QUAL} eq ""){ warn "⚠ nomatch 但未提供 ===QUAL=== 定性内容\n"; }
    # 定性框颜色随性质变(2026-12-10 用户定稿)：QUALKIND=p1/他制度/军品/核/监控化学品/易制毒/商用密码/文物 → 加 q-p1(紫)；
    # 缺省/普通 nomatch → 绿色「可自由出口」(默认样式)。注：本处 perl 源码在 heredoc 内，正则字符类须避免双引号，改用字母匹配。
    if(defined $h{QUALKIND} && $h{QUALKIND}=~/p1|P1|他制度|军品|核|监控|易制毒|密码|文物/){
      $t =~ s/<section id="qualsec">/<section id="qualsec" class="q-p1">/;
    }
  } else {
    $t =~ s/[ \t]*<!--QUALSEC-START-->.*?<!--QUALSEC-END-->\n?//s;
  }
  # 页脚生成时间：字段未显式提供 ===GENTIME=== 时，自动填本机当前时间（北京时间口径）
  if(!defined $h{GENTIME} || $h{GENTIME} eq ""){
    my @t=localtime;
    $h{GENTIME}=sprintf("%04d-%02d-%02d %02d:%02d（北京时间）",$t[5]+1900,$t[4]+1,$t[3],$t[2],$t[1]);
  }
  # 一次性替换 {{KEY}}（/e 保证替换值为字面串，不再二次展开 $1/&）
  # LEAD 现规约一律留空(2026-12-10 定稿)：缺省即空，且空时连标题下的 <p class="lead"></p> 一并移除，避免抬头留空白导语行
  $h{LEAD} = "" unless defined $h{LEAD};
  if($h{LEAD} eq ""){ $t =~ s/\s*<p class="lead">\{\{LEAD\}\}<\/p>//s; }
  my $miss="";
  $t=~s/\{\{(\w+)\}\}/ exists $h{$1} ? $h{$1} : do{ $miss.="$1 "; "" } /ge;
  if($miss){ warn "⚠ 未提供占位符: $miss\n"; }
  open my $o,">",$out or die "写失败:$!"; print $o $t; close $o;
  print "built: $out\n";
' "$SHELL_TPL" "$CARD" "$FIELDS" "$OUT" "$HERE"

# 拼装后立即跑整页自检（结构 + 回编内层/外层脚本）
bash "$HERE/report_smoke.sh" "$OUT" "$CARD" || { echo "报告自检未通过，见上" >&2; exit 2; }
