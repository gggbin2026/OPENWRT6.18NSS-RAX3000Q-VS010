#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""R125 · 日志 / 清单 / 缓存 自动整理合并（以后每轮修复优化后跑一次，防止日志越堆越多）

用法：
  python3 nwrt/scripts/consolidate-logs.py --check [仓库根]   # 只体检，列出待合并/待清理，rc=0 干净 / 1 有活干
  python3 nwrt/scripts/consolidate-logs.py --apply [仓库根]   # 真合并 + 删冗余 + 改名同步 + 重算两份清单（幂等）

规则（与《VS010-6.18-R124-配置优化清单》第 3 节一致）：
  · 唯一主日志：nwrt/docs/修复日志-全量合并-R1-R<最新>.md，结论只追加到它的 ## Rxxx 章节。
  · 单轮说明 / 核验报告 / 简报 / 复盘：一律不新建文件；发现就全文追加进主日志附录区，再删原文件。
  · 专题技术文档白名单（离线资产 / BDF / ART / 免责声明真值 / 下载页 / 界面预览 / 参考归档）：保留。
  · 基准清单 / 全仓清单 / 配置优化清单：保留（不是过程日志）。
  · 根目录包控文件（apply.sh / verify.sh 等）：按文件名 + 内容特征删，特征不符保留防误伤。
  · 收尾固定顺序：先写全仓清单 → 再写根 CHECKSUMS（顺序反了清单自身 hash 失配）。
  · 全程不改 nwrt/files/**（进固件文件）、两份 build.yml、DTS/BDF、无线参数。
"""
import pathlib,re,sys,hashlib,datetime,argparse,shutil

# R176：与 check-principles.py 同一套碎片模式（每轮 --apply 自动合并）
JUNK = re.compile(r"^(VS010-6\.18-R\d+.*(说明|报告|核验|简报|复盘)|核验日志-R\d+|清单-R\d+|逐行检查报告-R\d+|包大小标识-核验.*|配置与保留5-核验清单.*|本次改了什么-.*)\.(md|txt)$")
WHITE = set()   # R125：专题技术文档已去单轮前缀，不再需要白名单豁免
KEEP_NAME = ("配置优化清单","全仓文件清单","免责声明与使用说明")
# R182 · 固定文件（首页介绍/清单/契约/主日志）：合并清理绝不改写或删除
FROZEN = set(['README.md', 'README.wds-ap.md', 'UPSTREAM-SYNC.md', 'VS010-6.18-配置清单-R179.md', 'VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-配置优化清单.md', 'VS010-RAX3000Q-MR3000DCI-k6.18.64-R152-配置清单.md', 'VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt', 'CHECKSUMS.sha256', 'nwrt/docs/修复日志-全量合并-R1-R179.md', 'nwrt/docs/主题仓发版契约-R179.md', 'nwrt/docs/VS010-6.18-修改大原则.md', '主题仓对接约定-R190.md'])
CURRENT_LIST = "VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-配置优化清单.md"
CURRENT_INV  = "VS010-RAX3000Q-MR3000DCI-k6.18.64-R125-全仓文件清单.txt"
# R125：现行清单只允许一份；根目录/docs 下其它 *基准清单* / *配置优化清单* 一律合并删除
STALE_LIST = re.compile(r".*(基准清单|配置优化清单|全量核验报告|三机全修好说明|hotfix2-免责声明说明).*\.(md|txt)$")
CONTROL = {
 "apply.sh":       ("仓库文件_只上传这个","cp -f"),
 "verify.sh":      ("sha256sum -c","RESULT: PASS"),
 "verify-fix.sh":  ("ci-gate.sh","grep -qF"),
}
def sha(b): return hashlib.sha256(b).hexdigest()
def newest_from(p):
    return max([int(x) for x in re.findall(r"R(\d+)", p.name)] or [0])

def scan(R):
    logs = sorted((R/"nwrt/docs").glob("修复日志-全量合并-*.md"))
    junk = []
    for d in (R, R/"nwrt/docs"):
        for p in sorted(d.glob("*")):
            if not p.is_file() or p.suffix not in (".md",".txt"): continue
            if p.name in WHITE or any(k in p.name for k in KEEP_NAME) or str(p.relative_to(R)) in FROZEN: continue
            if JUNK.match(p.name): junk.append(p)
    # R125：Python 缓存一律不进仓库（.gitignore 已忽略，护栏已禁止入仓）
    pyc = [p for p in R.rglob("*.pyc")] + [p for p in R.rglob("__pycache__") if p.is_dir()]
    # R125：现行清单唯一；其余旧基准/旧优化清单合并删除
    stale = []
    for d in (R, R/"nwrt/docs"):
        for p in sorted(d.glob("*")):
            if p.is_file() and STALE_LIST.match(p.name) and p.name not in (CURRENT_LIST,CURRENT_INV):
                stale.append(p)
    lists = sorted(R.glob("*配置优化清单*.md")) + sorted(R.glob("*基准清单*.md"))
    ctrl = []
    for n,feats in CONTROL.items():
        p=R/n
        if not p.exists(): continue
        t=p.read_text(encoding="utf-8",errors="replace")
        ctrl.append((p, any(f in t for f in feats)))
    return logs, junk, ctrl, pyc, stale, lists

def recompute(R):
    skip={"CHECKSUMS.sha256",CURRENT_INV}
    regs=sorted(p.relative_to(R).as_posix() for p in R.rglob("*")
                if p.is_file() and p.relative_to(R).as_posix() not in skip)
    lines=["="*100,
           "VS010-RAX3000Q-MR3000DCI-k6.18.64-R125 · 全仓文件清单（逐文件带大小）",
           "设备: 联通 VS010 / 移动 RAX3000Q / 移动 MR3000D-CI ｜ 内核: k6.18.64 ｜ 版本: R125",
           "="*100,
           f"登记文件数 : {len(regs)} ｜ 生成时间 : {datetime.date.today().isoformat()}",
           "字段       : 字节数  sha256前16位  相对路径","","── 逐文件 ──"]
    tot=0
    for r in regs:
        b=(R/r).read_bytes(); tot+=len(b)
        lines.append(f"{len(b):>10}  {sha(b)[:16]}  {r}")
    lines += ["",f"原始总大小: {tot:,} B / {tot/1024:.1f} KiB / {tot/1024/1024:.2f} MiB"]
    (R/CURRENT_INV).write_text("\n".join(lines)+"\n",encoding="utf-8")
    regs2=sorted(p.relative_to(R).as_posix() for p in R.rglob("*")
                 if p.is_file() and p.relative_to(R).as_posix()!="CHECKSUMS.sha256")
    (R/"CHECKSUMS.sha256").write_text(
        "\n".join(f"{sha((R/r).read_bytes())}  {r}" for r in regs2)+"\n",encoding="utf-8")
    return len(regs2)

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("--check",action="store_true"); ap.add_argument("--apply",action="store_true")
    ap.add_argument("root",nargs="?",default=".")
    a=ap.parse_args(); R=pathlib.Path(a.root).resolve()
    if not (R/"nwrt/docs").is_dir(): print("[consolidate] 不是 6.18 定制层仓库根:",R); return 2
    logs,junk,ctrl,pyc,stale,lists=scan(R)
    todo=[]
    if len(logs)!=1: todo.append(f"主日志应恰好 1 份，实得 {len(logs)}")
    else:
        m=logs[0]; n=newest_from(m)
        if not m.name.endswith(f"R1-R{n}.md"): todo.append(f"主日志文件名未到最新轮: {m.name}")
        if f"R1 → R{n}" not in m.read_text(encoding="utf-8"): todo.append("主日志标题未到最新轮")
    for p in junk: todo.append("待合并单轮报告: "+p.relative_to(R).as_posix())
    for p,ok in ctrl: todo.append(("待清包控: " if ok else "⚠ 特征不符保留: ")+p.name)
    if pyc: todo.append("待清 Python 缓存: %d 项" % len(pyc))
    for p in stale: todo.append("待合并旧清单/单轮报告: "+p.relative_to(R).as_posix())
    if len(lists)!=1: todo.append("现行配置优化清单应恰好 1 份，实得 %d" % len(lists))
    if a.check or not a.apply:
        print("[consolidate] --check: "+("干净 ✅" if not todo else f"{len(todo)} 项待处理"))
        for t in todo: print("  "+t)
        return 0 if not todo else 1
    # ── apply ──
    # 🔴 支持「新旧主日志并存」：上传层写入新日志后，仓库里会同时有 R1-R79 和 R1-R124，
    #    此时选 R 号最大的那份为主，旧名内容已在全文里则直接删，不在则追加附录防丢。
    changed=0
    if logs:
        m=max(logs,key=newest_from); n=newest_from(m)
        target=m.with_name(f"修复日志-全量合并-R1-R{n}.md")
        txt=m.read_text(encoding="utf-8")
        alljunk = sorted(set([p for p in junk] + [p for p in stale]),key=lambda x:x.relative_to(R).as_posix())
        if alljunk:
            now=datetime.date.today().isoformat()
            if "## 附录：已合并的单轮报告" not in txt:
                txt=txt.rstrip("\n")+"\n\n---\n\n## 附录：已合并的单轮报告（自动整理，原文一字未删）\n\n" \
                    "> 由 `nwrt/scripts/consolidate-logs.py --apply` 合并；以下为当时原文，" \
                    "口径以主日志各轮次章节为准，历史事实不改写。\n"
            for p in alljunk:
                body=p.read_text(encoding="utf-8",errors="replace").rstrip("\n")
                marker=f"### 来源：{p.relative_to(R).as_posix()}"
                if marker not in txt:
                    txt += f"\n{marker}\n\n> 合并日期 {now} · 原文件 sha256 `{sha(p.read_bytes())}` · 原文件已删除\n\n" \
                           "````text\n"+body+"\n````\n"
                    changed+=1
                p.unlink()
        # 其它主日志（旧名）：按「## Rxx 章节集合」判断——旧文件的每个轮次章节
        # 都已在主日志里，说明是同一份的旧版本，直接删；有缺失才追加全文附录，绝不丢内容。
        new_rs=set(re.findall(r"^## (R\d+)",txt,re.M))
        for other in logs:
            if other==m: continue
            ot=other.read_text(encoding="utf-8",errors="replace").rstrip("\n")
            missing=set(re.findall(r"^## (R\d+)",ot,re.M))-new_rs
            marker=f"### 来源：{other.relative_to(R).as_posix()}"
            # 只按「章节集合」判断：全部已包含 → 同一份的旧版本，直接删；
            # 有缺失才追加全文（否则标题/头注改动会让 ot 不是连续子串，误触发 48KB 重复）。
            if missing and marker not in txt:
                txt += f"\n{marker}\n\n> 旧主日志全文（检测到缺失章节 {sorted(missing)}，合并防丢）\n\n" \
                       "````text\n"+ot+"\n````\n"
            other.unlink(); changed+=1
        m.write_text(txt,encoding="utf-8")
        if target!=m:
            m.rename(target); changed+=1
        # 引用同步：把任何旧日志名替换成新名（不管这次有没有发生改名）
        old_names={p.name for p in logs if p.name!=target.name}
        if m.name!=target.name: old_names.add(m.name)
        for f in (".r87_changed","README.wds-ap.md","README.md","nwrt/README.home.md"):
            q=R/f
            if not q.exists(): continue
            t0=q.read_text(encoding="utf-8",errors="replace"); t1=t0
            for old in old_names: t1=t1.replace(old,target.name)
            if t1!=t0: q.write_text(t1,encoding="utf-8"); changed+=1
        print(f"[consolidate] 主日志归并到 {target.name}，引用已同步")
    # R125：清 __pycache__ / *.pyc
    for p in pyc:
        if p.is_dir(): shutil.rmtree(str(p),ignore_errors=True)
        elif p.is_file(): p.unlink()
        changed+=1
    cleared=0
    for p,ok in ctrl:
        if ok: p.unlink(); changed+=1; cleared+=1
        else: print("[consolidate] ⚠ 特征不符，保留:",p.name)
    n=recompute(R)
    print(f"[consolidate] 完成：合并 {len(alljunk)} 份报告与旧清单 / 清 Python 缓存 {len(pyc)} 项 / 清包控 {cleared} 个 / "
          f"改名+引用+归并共 {changed} 处变化 / 两份清单已重算（{n} 条登记）")
    return 0

if __name__=="__main__": sys.exit(main())
