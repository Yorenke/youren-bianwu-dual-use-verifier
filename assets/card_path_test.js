// © Sun Xinghao, Esq. · Dacheng Law Offices (author affiliation) · CC BY-NC 4.0
ObjC.import('Foundation');
// card_path_test.js —— 定位卡非贪心路径回归：指定几条作答轨迹，断言各自定位结论。
// 用法: osascript -l JavaScript assets/card_path_test.js <定位卡.html> "1:E,8:A" "1:D,7:A" "1:A,2:A"
// 轨迹格式 = 题号:选项，逗号分隔；一个参数一条路径。不传轨迹时跑内置搅拌机四路径样例。
// 原理：抽出卡片最后一个 <script>，注入 document/window 桩后在全局求值，再按卡片的真实状态模型
// （answers 存答案、confirmed 存已确认题号）灌入答案，直接调 conclKind()/conclStr()。
// 注意：JXA 里必须用 run(argv) 取参数，且不要再手动调 run（osascript 会自动调一次，空 argv 会崩）。
function stub() {
  return new Proxy(function () {}, {
    get: function (t, k) { if (k === 'length') return 0; if (k === 'style') return {}; return stub(); },
    apply: function () { return stub(); },
    set: function () { return true; }
  });
}
function run(argv) {
  if (!argv || argv.length < 1) return 'SKIP';
  var file = ObjC.unwrap($.NSString.stringWithContentsOfFileEncodingError(argv[0], $.NSUTF8StringEncoding, null));
  var blocks = file.match(/<script>([\s\S]*?)<\/script>/g);
  var code = blocks[blocks.length - 1].replace(/^<script>/, '').replace(/<\/script>$/, '');
  globalThis.document = stub(); globalThis.window = globalThis.document;
  globalThis.localStorage = stub(); globalThis.navigator = stub(); globalThis.location = stub();
  globalThis.alert = function () {}; globalThis.confirmed = {};
  globalThis.setTimeout = function (f) { try { f(); } catch (e) {} return 0; };
  (0, eval)(code);
  var paths = [];
  for (var i = 1; i < argv.length; i++) {
    paths.push(String(ObjC.unwrap($(argv[i]))).split(',').map(function (kv) {
      var p = kv.split(':'); return [Number(p[0]), p[1]];
    }).reduce(function (a, kv) { return a.concat(kv); }, []));
  }
  if (!paths.length) {
    paths = [[1, 'E', 8, 'A'], [1, 'D', 7, 'A'], [1, 'A', 2, 'A'], [1, 'C', 4, 'B', 6, 'A'], [1, 'F']];
  }
  var out = [];
  paths.forEach(function (t) {
    var a = {}, c = {}, lab = [];
    for (var k = 0; k < t.length; k += 2) { a[t[k]] = t[k + 1]; c[t[k]] = true; lab.push(t[k] + ':' + t[k + 1]); }
    globalThis.answers = a; globalThis.confirmed = c;
    out.push('路径 ' + lab.join(' ') + '  →  [' + conclKind() + '] ' + conclStr());
  });
  return out.join('\n');
}
