#!/usr/bin/env python3
# R196 · apk-tools 3 `apk extract` 兼容 shim（纯 Python，零外部依赖）
# 调用约定：ztjm-apk-extract-shim.py extract --allow-untrusted --destination <dir> <pkg>
# 用途：25.12 SDK 出品的 .apk 是 ADB 容器（头 ADBd / ADB. + 块序列），
#   官方用 apk-tools 3 的 `apk extract` 解；GitHub Ubuntu runner 无该工具，
#   由本 shim 按 apk-tools 源码（src/adb.h / adb.c / extract_v3.c / apk_adb.h）
#   的 ADB val / 块布局解析，落地与官方 extract 等价的文件树。
# 布局依据（apk-tools master src/）：adb.h 的 ADB val 类型 / adb_block_init /
#   adb_r_deref、adb.c 的 __adb_m_stream 块遍历、apk_adb.h 的
#   ADBI_PKG_PATHS / ADBI_DI_FILES / ADBI_FI_NAME / ADBI_FI_TARGET / ADBI_ACL_MODE、
#   extract_v3.c 的 ADB_BLOCK_DATA (path_idx,file_idx) 与 schema_package 文件树。
# 不联网、不写 uci、不装包、不改 .config；只把包内文件解到 --destination。
import os, sys, struct, stat

def u32(b, o): return struct.unpack_from('<I', b, o)[0]
def align8(n): return (n + 7) & ~7

class ADB:
    """解析 ADB 块 payload 里的 adb 对象数据库（val 低 28 位 = blob 内偏移）"""
    def __init__(self, blob):
        self.b = blob
        self.root = u32(blob, 4) if len(blob) >= 8 else 0  # struct adb_hdr.root
    def val(self, v, i=0):
        t = v & 0xf0000000
        off = (v & 0x0fffffff)
        if t == 0x10000000: return v & 0x0fffffff          # INT
        if t == 0x20000000: return u32(self.b, off)         # INT_32
        if t == 0x80000000:                                  # BLOB_8
            n = self.b[off]; return bytes(self.b[off+1:off+1+n])
        if t == 0x90000000:                                  # BLOB_16
            n = struct.unpack_from('<H', self.b, off)[0]; return bytes(self.b[off+2:off+2+n])
        if t == 0xa0000000:                                  # BLOB_32
            n = u32(self.b, off); return bytes(self.b[off+4:off+4+n])
        if t in (0xd0000000, 0xe0000000):                    # ARRAY / OBJECT
            if i == 0: return self.arr(v)
            return self.arr(v)[i] if i < len(self.arr(v)) else 0
        return b''
    def arr(self, v):
        off = v & 0x0fffffff
        if off + 4 > len(self.b): return [0]
        num = u32(self.b, off)
        if not num or num > 0x1000000: return [0]
        end = off + 4 * num
        if end > len(self.b): return [0]
        return [u32(self.b, off + 4*k) for k in range(num)]
    def obj(self, v, i):
        a = self.arr(v)
        return a[i] if 0 <= i < len(a) else 0
    def ival(self, v):
        if v & 0xf0000000 == 0x10000000: return v & 0x0fffffff
        if v & 0xf0000000 == 0x20000000: return u32(self.b, v & 0x0fffffff)
        return 0
    def blob(self, v):
        r = self.val(v)
        return r if isinstance(r, bytes) else b''

def blocks(d, start):
    """按 adb_block 布局遍历：type_size 高 2 位 = type, 低 30 位 = rawsize = 4 + length"""
    off, out = start, []
    while off + 4 <= len(d):
        ts = u32(d, off)
        typ, raw = ts >> 30, ts & 0x3fffffff
        if typ > 3 or raw < 4 or off + raw > len(d): break
        out.append((typ, d[off+4:off+raw]))
        off += align8(raw)
    return out

def build_tree(adb):
    """schema_package: root obj[2]=paths array -> dir obj[1]=name, obj[3]=files array
       -> file obj[1]=name, obj[3]=size, obj[6]=target(可选), obj[2]=acl(mode=obj[1])"""
    tree = {}
    root = adb.arr(adb.root)
    if len(root) < 3: raise SystemExit('ADB root 不是 package 对象')
    paths = adb.arr(root[2])
    for p in range(1, len(paths)):
        d = adb.arr(paths[p])
        if len(d) < 4: continue
        dn = adb.blob(d[1]).decode('utf-8', 'replace').lstrip('./').lstrip('/').strip('/')
        files = adb.arr(d[3])
        for f in range(1, len(files)):
            fo = adb.arr(files[f])
            if len(fo) < 4: continue
            fn = adb.blob(fo[1]).decode('utf-8', 'replace')
            acl = adb.arr(fo[2]) if len(fo) > 2 else [0]
            mode = adb.ival(acl[1]) & 0o7777 if len(acl) > 1 else 0o644
            tgt = adb.blob(fo[6]) if len(fo) > 6 else b''
            rel = (dn + '/' + fn) if dn else fn
            rel = os.path.normpath(rel).lstrip('/')
            if rel.startswith('..') or not rel: continue
            tree[(p, f)] = (rel, mode, tgt, adb.ival(fo[3]))
    return tree

def main():
    a = sys.argv[1:]
    if not a or a[0] != 'extract': raise SystemExit('只支持 extract 子命令')
    dest, pkg = None, None
    i = 1
    while i < len(a):
        if a[i] == '--destination' and i+1 < len(a): dest = a[i+1]; i += 2
        elif a[i].startswith('--destination='): dest = a[i].split('=',1)[1]; i += 1
        elif a[i].startswith('--'): i += 1          # --allow-untrusted 等忽略
        else: pkg = a[i]; i += 1
    if not dest or not pkg or not os.path.isfile(pkg): raise SystemExit('缺 --destination 或包不存在')
    d = open(pkg, 'rb').read()
    if d[:3] != b'ADB': raise SystemExit('不是 apk v3 ADB 容器（头非 ADB）')
    # 兼容官方 8 字节 adb_file_header 与 ADBd 4 字节变体：自动探测块起点
    best, bestblk = None, []
    for start in (8, 4, 12):
        bl = blocks(d, start)
        adbblob = next((p for t, p in bl if t == 0), b'')
        if len(adbblob) >= 8 and adbblob[0] == 0:
            try:
                tr = build_tree(ADB(adbblob))
                if tr and (best is None or len(tr) > len(best)): best, bestblk, besttree = tr, bl, tr
            except Exception: pass
    if not best: raise SystemExit('ADB 容器里没有可解析的 package 对象数据库')
    tree = besttree
    os.makedirs(dest, exist_ok=True)
    n = 0
    for typ, payload in bestblk:
        if typ != 2 or len(payload) < 8: continue       # ADB_BLOCK_DATA
        pidx, fidx = u32(payload, 0), u32(payload, 4)
        info = tree.get((pidx, fidx))
        if not info: continue
        rel, mode, tgt, sz = info
        out = os.path.join(dest, rel)
        os.makedirs(os.path.dirname(out) or dest, exist_ok=True)
        data = payload[8:]
        if tgt and len(tgt) >= 2 and struct.unpack_from('<H', tgt, 0)[0] & 0o170000 == 0o120000:
            try: os.symlink(tgt[2:].decode('utf-8', 'replace'), out)
            except OSError: pass
        else:
            with open(out, 'wb') as f: f.write(data)
            try: os.chmod(out, mode or 0o644)
            except OSError: pass
        n += 1
    print('[ztjm-apk-shim] ADB 容器 extract 落地 %d 文件 → %s' % (n, dest))
    return 0 if n else 1
sys.exit(main())
