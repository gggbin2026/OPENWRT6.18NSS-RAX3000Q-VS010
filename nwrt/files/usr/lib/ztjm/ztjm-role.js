/* ztjm-role 按钮接线 —— 防御式：任何异常都不外抛，绝不带崩主题页面
 * 用法：HTML 里加属性即可，不用写 JS
 *   <button data-ztjm-role="master">WDS 主模式</button>
 *   <button data-ztjm-role="client">WDS 客户端</button>
 *   <button data-ztjm-role="ap">AP 接入点</button>
 *   <a data-ztjm-goto="admin">系统后台</a>
 *   <a data-ztjm-goto="wds">WDS 界面</a>
 *   <a data-ztjm-goto="ap">AP 界面</a>
 *   <button data-ztjm-confirm>确认连接正常</button>
 *   R295 搜索上游 WDS 组：
 *   <button data-ztjm-scan>搜索无线 / WDS 组</button>
 *   <div data-ztjm-scan-list></div>
 *   <input data-ztjm-ssid> <input data-ztjm-key type="password">
 *   <input data-ztjm-syspass type="password">（R297：保存前必须输入系统登录密码）
 * R298：搜索结果每行显示 SSID / MAC / 设备型号 / 信号值；扫描完成自动把最像 WDS 组
 *       的一条填入 SSID 输入框（中文 SSID 按值透传，不做字符集转换）。
 *   <button data-ztjm-join>填入密码并切换为 WDS 客户端</button>
 *   <script src="/luci-static/ztjm/js/ztjm-role.js"></script>
 */
(function () {
	'use strict';
	if (window.__ztjmRoleWired) return;      // 防重复加载
	window.__ztjmRoleWired = true;

	var API_ROLE = '/cgi-bin/ztjm-role';
	/* R301：当前选中的上游 AP（含 BSSID/信道/频点），用于加入后锁定主端 */
	var selected = null;
	var UBUS = '/ubus';
	var PAGES = { admin: '/cgi-bin/luci/admin/ztjm/role', wds: '/cgi-bin/luci/admin/ztjm/wds', ap: '/cgi-bin/luci/admin/ztjm/ap' };

	/* 客户端网段提示文案 —— IP 变了不提示就会失联 */
	var TIP_CLIENT = '切换到 WDS 客户端后，本机 IP 将变为 172.10.10.242/22。\n\n'
		+ '你的电脑必须手动设置同网段地址才能继续访问：\n'
		+ '  IP：172.10.10.10 ~ 172.10.10.250\n'
		+ '  掩码：255.255.252.0\n'
		+ '  网关：172.10.10.241\n\n'
		+ '然后用 http://172.10.10.242 访问本页。\n'
		+ '无线会断开重连约 1~2 分钟（WDS 正常现象）。\n\n'
		+ '切换后有 30 秒确认窗口，未确认会自动回滚。确定切换？';
	var TIP_MASTER = '切换到 WDS 主模式后，本机 IP 为 172.10.10.241/22。\n电脑请设 172.10.10.10~250、掩码 255.255.252.0、网关 172.10.10.241。\n无线会重连 1~2 分钟。确定切换？';
	var TIP_JOIN = '将先校验系统登录密码，通过后才把选中的上游 SSID 写入 /etc/config/ztjm 并强制重灌 WDS 客户端模板。\n'
		+ '搜索选中的上游会同时锁定其 BSSID、信道与频点，不靠自动乱扫，直接按主端频率建链通信。\n'
		+ '只改过 SSID 就无线密码留空（保留原密码）；上游改过密码就填新无线密码。\n'
		+ '本机 IP 为 172.10.10.242/22，无线会重连 1~2 分钟，30 秒内请点「确认连接正常」。确定连接？';
	var TIP_AP = '切换到 AP 模式后，本机 IP 为 172.10.10.241/22，双频 SSID 开启。\n若有上层 DHCP，本机会自动取址，也可手动改。确定切换？';

	function safe(fn) { try { return fn(); } catch (e) { return undefined; } }

	function toast(msg, isErr) {
		return safe(function () {
			var d = document.createElement('div');
			d.textContent = msg;
			d.style.cssText = 'position:fixed;left:50%;top:24px;transform:translateX(-50%);z-index:99999;'
				+ 'padding:10px 18px;border-radius:4px;font-size:13px;max-width:86%;line-height:1.6;'
				+ 'background:' + (isErr ? '#a4262c' : '#2d7d46') + ';color:#fff;box-shadow:0 3px 10px rgba(0,0,0,.35)';
			document.body.appendChild(d);
			setTimeout(function () { safe(function () { d.remove(); }); }, isErr ? 6000 : 3200);
		});
	}

	/* ubus 优先，失败走 CGI 兜底（不依赖 ACL） */
	function callRole(mode, cb) {
		var done = false;
		function fin(r) { if (!done) { done = true; cb(r); } }
		safe(function () {
			var x = new XMLHttpRequest();
			x.open('POST', UBUS, true);
			x.setRequestHeader('Content-Type', 'application/json');
			x.timeout = 8000;
			x.onreadystatechange = function () {
				if (x.readyState !== 4) return;
				if (x.status === 200) {
					try { fin(JSON.parse(x.responseText)); } catch (e) { fin(null); }
				} else { fin(null); }
			};
			x.onerror = function () { fin(null); };
			x.send(JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'call',
				params: ['ztjm', 'role', { mode: mode }] }));
		});
		setTimeout(function () {
			if (done) return;
			safe(function () {
				var y = new XMLHttpRequest();
				y.open('GET', API_ROLE + '?mode=' + encodeURIComponent(mode), true);
				y.timeout = 10000;
				y.onreadystatechange = function () {
					if (y.readyState !== 4) return;
					try { fin(JSON.parse(y.responseText)); } catch (e) { fin({ ok: y.status === 200, fallback: true }); }
				};
				y.onerror = function () { fin({ ok: false, err: 'network' }); };
				y.send(null);
			});
		}, 1200);
	}

	/* R295 通用 ubus→CGI 兜底：ubus 优先，1.2s 没回就走 CGI（不依赖 ACL） */
	function ubusData(r) {
		if (!r) return null;
		if (r.result && r.result.length >= 2) return r.result[1];
		return r;
	}
	function rpc(method, params, fallbackUrl, cb, fallbackBody) {
		var done = false;
		function fin(r) { if (!done) { done = true; cb(ubusData(r)); } }
		safe(function () {
			var x = new XMLHttpRequest();
			x.open('POST', UBUS, true);
			x.setRequestHeader('Content-Type', 'application/json');
			x.timeout = 8000;
			x.onreadystatechange = function () {
				if (x.readyState !== 4) return;
				if (x.status === 200) {
					try { fin(JSON.parse(x.responseText)); } catch (e) { fin(null); }
				} else { fin(null); }
			};
			x.onerror = function () { fin(null); };
			x.send(JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'call',
				params: ['ztjm', method, params] }));
		});
		setTimeout(function () {
			if (done) return;
			safe(function () {
				var y = new XMLHttpRequest();
				y.open(fallbackBody ? 'POST' : 'GET', fallbackUrl, true);
				if (fallbackBody) y.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
				y.timeout = 10000;
				y.onreadystatechange = function () {
					if (y.readyState !== 4) return;
					try { fin(JSON.parse(y.responseText)); } catch (e) { fin(null); }
				};
				y.onerror = function () { fin(null); };
				y.send(fallbackBody || null);
			});
		}, 1200);
	}

	/* 扫描结果只用 textContent 渲染，SSID 再怪也不会 XSS */
	function renderScan(d) {
		var box = safe(function () { return document.querySelector('[data-ztjm-scan-list]'); });
		if (!box) return;
		safe(function () { while (box.firstChild) box.removeChild(box.firstChild); });
		var list = (d && d.aps) || [], i, empty, rowsArr = [];
		if (!d || d.ok === false) {
			empty = document.createElement('span');
			empty.textContent = '扫描失败：请确认 iwinfo 可用，或稍后重试';
			safe(function () { box.appendChild(empty); });
			return;
		}
		if (!list.length) {
			empty = document.createElement('span');
			empty.textContent = '未搜到无线，可再点一次搜索';
			safe(function () { box.appendChild(empty); });
			return;
		}
		for (i = 0; i < list.length && i < 32; i++) {
			(function (ap) {
				/* R295：row/left/mid/meta 必须是 IIFE 内局部，不能用外层 var，
				   否则所有行的点击回调都闭包到最后一行的 row，高亮会串行。 */
				var row = document.createElement('button'),
					left = document.createElement('span'),
					mid = document.createElement('span'),
					meta = document.createElement('span'), tag;
				row.type = 'button';
				row.className = 'zs-item';
				left.className = 'zs-ssid';
				left.textContent = ap.ssid || '(隐藏 SSID)';
				/* R298：MAC + 设备型号（取不到显示 --，不猜 OUI/机型） */
				mid.className = 'zs-mid';
				mid.textContent = 'MAC ' + (ap.mac || ap.bssid || '--')
					+ ' · 型号 ' + (ap.model || '--');
				meta.className = 'zs-meta';
				meta.textContent = (ap.signal === null || ap.signal === undefined ? '--' : ap.signal + ' dBm')
					+ ' · ch' + (ap.channel === null || ap.channel === undefined ? '--' : ap.channel)
					+ (ap.freq_mhz === null || ap.freq_mhz === undefined ? '' : ' · ' + ap.freq_mhz + 'MHz')
					+ ' · ' + (ap.encryption || '--');
				if (ap.wds_hint) {
					tag = document.createElement('span');
					tag.className = 'zs-tag';
					tag.textContent = '疑似 WDS 组';
					left.appendChild(tag);
				}
				safe(function () { row.appendChild(left); row.appendChild(mid); row.appendChild(meta); });
				row.addEventListener('click', function (ev) {
					ev.preventDefault();
					safe(function () {
						var si = document.querySelector('[data-ztjm-ssid]');
						var ki = document.querySelector('[data-ztjm-key]');
						if (si) si.value = ap.ssid || '';
						if (ki) { ki.value = ''; ki.focus(); }
						selected = ap;
						var on = document.querySelectorAll('.zs-item.is-on'), j;
						for (j = 0; j < on.length; j++) on[j].classList.remove('is-on');
						row.classList.add('is-on');
					});
					toast('已填入「' + (ap.ssid || '') + '」，上游改过密码就填新密码，没改就留空');
				});
				safe(function () { box.appendChild(row); });
				rowsArr.push(row);
			})(list[i]);
		}
		/* R298：扫描后自动填入最像 WDS 组的那条（没有就取信号最强的第一条），
		   中文 SSID 直接按值赋给 input.value，不经编码/解码，天然可识别。 */
		safe(function () {
			var pick = null, k;
			for (k = 0; k < list.length; k++) { if (list[k].wds_hint) { pick = list[k]; break; } }
			if (!pick && list.length) pick = list[0];
			if (!pick || !pick.ssid) return;
			var si = document.querySelector('[data-ztjm-ssid]');
			if (si) si.value = pick.ssid;
			selected = pick;
			var idx = 0;
			for (k = 0; k < list.length; k++) { if (list[k] === pick) { idx = k; break; } }
			if (rowsArr[idx]) rowsArr[idx].classList.add('is-on');
		});
	}

	function scanNow() {
		toast('正在搜索附近无线 / WDS 组…');
		rpc('scan', {}, API_ROLE + '?scan=1', renderScan);
	}

	function joinNow() {
		var si = safe(function () { return document.querySelector('[data-ztjm-ssid]'); });
		var ki = safe(function () { return document.querySelector('[data-ztjm-key]'); });
		var pi = safe(function () { return document.querySelector('[data-ztjm-syspass]'); });
		var ssid = si ? String(si.value || '').replace(/^\s+|\s+$/g, '') : '';
		var key = ki ? String(ki.value || '') : '';
		var syspass = pi ? String(pi.value || '') : '';
		if (!ssid) { toast('请先点「搜索无线 / WDS 组」并选中上游，或手填 SSID', true); return; }
		if (!syspass) { toast('保存前必须输入系统登录密码（不是无线密码）', true); return; }
		if (!safe(function () { return window.confirm(TIP_JOIN); })) return;
		toast('正在校验系统密码并写入 SSID…');
		/* R301：把扫描选中的 BSSID / 信道 / 频点一起下发，引擎写入 ztjm 后由
		   wireless_client 锁 bssid + radio.channel，wifi reload 即按主端频率建链。 */
		var bssid = selected ? (selected.mac || selected.bssid || '') : '';
		var ch = (selected && selected.channel !== null && selected.channel !== undefined) ? String(selected.channel) : '';
		var fq = (selected && selected.freq_mhz !== null && selected.freq_mhz !== undefined) ? String(selected.freq_mhz) : '';
		rpc('join', { ssid: ssid, key: key, syspass: syspass, bssid: bssid, channel: ch, freq_mhz: fq },
			API_ROLE + '?join=1&ssid=' + encodeURIComponent(ssid) + '&key=' + encodeURIComponent(key)
				+ '&bssid=' + encodeURIComponent(bssid) + '&channel=' + encodeURIComponent(ch)
				+ '&freq=' + encodeURIComponent(fq),
			function (r) {
				if (r && (r.ok === true || r.result)) {
					toast('已切换，请在 30 秒内点「确认连接正常」');
					setTimeout(function () { safe(function () { location.reload(); }); }, 2500);
				} else {
					toast('未保存：系统密码不正确或无法校验（需 openssl passwd）', true);
				}
			}, 'syspass=' + encodeURIComponent(syspass));
	}

	function confirmNow() {
		safe(function () {
			var x = new XMLHttpRequest();
			x.open('POST', UBUS, true);
			x.setRequestHeader('Content-Type', 'application/json');
			x.send(JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'call', params: ['ztjm', 'confirm', {}] }));
		});
		safe(function () {
			var y = new XMLHttpRequest();
			y.open('GET', API_ROLE + '?confirm=1', true);
			y.send(null);
		});
		toast('已确认，回滚已解除');
	}

	function wire() {
		safe(function () {
			var i, els = document.querySelectorAll('[data-ztjm-role]');
			for (i = 0; i < els.length; i++) {
				els[i].addEventListener('click', function (ev) {
					ev.preventDefault();
					var m = this.getAttribute('data-ztjm-role');
					var tip = m === 'client' ? TIP_CLIENT : (m === 'master' ? TIP_MASTER : (m === 'ap' ? TIP_AP : '确定切换模式？'));
					if (!safe(function () { return window.confirm(tip); })) return;
					toast('正在切换，请稍候…');
					callRole(m, function (r) {
						if (r && (r.ok === true || r.result)) {
							toast('切换成功，请在 30 秒内点“确认连接正常”');
							setTimeout(function () { safe(function () { location.reload(); }); }, 2500);
						} else {
							toast('切换失败：请检查 rpcd/ACL，或改用命令行 ztjm-role ' + m, true);
						}
					});
				});
			}
		});
		safe(function () {
			var i, els = document.querySelectorAll('[data-ztjm-goto]');
			for (i = 0; i < els.length; i++) {
				els[i].addEventListener('click', function (ev) {
					ev.preventDefault();
					var p = PAGES[this.getAttribute('data-ztjm-goto')];
					if (p) safe(function () { location.href = p; });
				});
			}
		});
		safe(function () {
			var i, els = document.querySelectorAll('[data-ztjm-scan]');
			for (i = 0; i < els.length; i++) {
				els[i].addEventListener('click', function (ev) { ev.preventDefault(); scanNow(); });
			}
		});
		safe(function () {
			var i, els = document.querySelectorAll('[data-ztjm-join]');
			for (i = 0; i < els.length; i++) {
				els[i].addEventListener('click', function (ev) { ev.preventDefault(); joinNow(); });
			}
		});
		safe(function () {
			var i, els = document.querySelectorAll('[data-ztjm-confirm]');
			for (i = 0; i < els.length; i++) {
				els[i].addEventListener('click', function (ev) { ev.preventDefault(); confirmNow(); });
			}
		});
	}

	if (document.readyState === 'loading') {
		document.addEventListener('DOMContentLoaded', function () { safe(wire); });
	} else { safe(wire); }
})();
