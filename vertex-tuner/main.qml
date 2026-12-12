// ============================================================
// 名称: Vertex Tuner (頂点調整)
// Author: motohirooya
// Version: 2.9.1
// 対象: QField (iOS 最新版、iPad で確認)
//
// 概要:
//   QField で選択中のライン・ポリゴンの頂点を調整する。2 つのモードがある。
//   挿入: すべての頂点を通る
//   ベジェ曲線(求心 Catmull-Rom を三次ベジェに変換)に置き換える。
//   QGIS 標準のスムージング(Chaikin)と違い、元の頂点は動かさず、
//   頂点の間に曲線上の点を足すだけ。丸み(0〜200%)で曲がり方を調整できる。
//   間引きモードでは、手書きの線のように多い頂点を減らす(曲線にはしない)。
//   間引いてから挿入モードにかけると、少ない頂点を通るなめらかな曲線になる。
//   移動モードでは、頂点をドラッグして動かす(v2.8)。
//
// 使い方:
//   1. QField の 設定 → プラグイン →「URLからプラグインをインストール」で
//      vertex-tuner.zip の URL を入れる
//   2. 地物を選択(複数選択。同じレイヤの地物だけ)
//   3. ツールバーの Vertex Tuner のボタンを押すと画面下にパネルが出て、地図に曲線が
//      プレビューされる。上部のタブで「挿入」「間引き」「編集」を選び、値を決めて(編集は頂点を動かして)「実行」
//      (もう一度押すと閉じる)
//   4. ボタン長押し、または設定画面の「ログ」でログを開く(不具合の報告用)
//   書き換えは QField の「元に戻す」で戻せる
//
// 前提:
//   ライン / ポリゴンレイヤ(Multi・Z・M 可)。編集可能であること。ポイントは編集の「移動」だけ(v2.9.1)。
//   Z と M は頂点の間を直線的に補間する。
//
// 履歴:
//   2026-12-11 v1.0 デバッグ版(v0.1)の結果から通常版にした
//                    (書き換えは FeatureModel の save、選択は複数選択から取る)
//   2026-12-11 v1.1 張力(0〜1)を丸み(0〜200%、初期値 150%)に変更。
//                    張力 0 でも角を取るだけに見えたため、より大胆に曲げられるようにした
//   2026-12-11 v1.2 設定を画面下のパネルにし、地図の上に曲線をプレビューする
//                    (変更後の線と頂点は青。地図はパネルを出したまま動かせる)
//   2026-12-11 v1.3 丸みのスライダーを触りやすくした(帯のどこでも反応、−/+ ボタン)
//   2026-12-11 v1.4 プレビューの曲線をマゼンタ(白い縁付き)にした
//   2026-12-11 v1.5 頂点の間引き(Douglas-Peucker、幅は画面の px)を追加。
//                    間引いてから曲線にする。スライダーを部品(BigSlider)にした
//   2026-12-11 v1.6 挿入モードと間引きモードを分けた(パネル上部で切り替え。
//                    挿入は間引かずに曲線化、間引きは頂点を減らすだけ)
//   2026-12-11 v1.7 間引きの幅に 0 を戻した(元の形と頂点を確かめる用。実行しても変わらない)
//   2026-12-11 v1.8 プレビューの点を、挿入でも変更後の頂点にした(両モードで意味をそろえた)
//   2026-12-11 v1.9 プレビューを青にした。元の線は QField の選択表示(赤系)で見えるので灰色の線はやめた
//   2026-12-11 v2.0 名前を Vertex Tuner(頂点調整)に変更(設定は引き継がない)。
//                    プレビュー中は QField の選択の色を半透明の灰色にし、青い線が見えるようにする。
//                    頂点の点の白い縁をやめ、小さくした
//   2026-12-11 v2.1 アイコンを変更(頂点のある鋭角の線と、なめらかな線)
//   2026-12-12 v2.2 プレビューを軽くした(WKT をパネルを開いたときに 1 回だけ取る)
//   2026-12-12 v2.3 パネルのボタンと分割数を自作のボタンにし、ペンで押せるようにした
//   2026-12-12 v2.4 プレビューを軽くした(文字列を作らずに計算、スライダーの間はまとめて計算、点を四角に)
//   2026-12-12 v2.5 挿入と間引きでパネルの大きさが変わらないようにした
//   2026-12-12 v2.6 挿入に「最小間隔」(足す点どうしの最小の間隔、画面の px)を追加。丸みの説明文を削除
//   2026-12-12 v2.7 選択の色が灰色のまま残ることがあったのを直した
//   2026-12-12 v2.8 「移動」モードを追加(#22)。頂点をドラッグして動かし、同じ位置の頂点は一緒に動く。
//                    パネルを開いたら Pen Sketch のツールをオフにする(ドラッグを取られるため。閉じても戻さない)。
//                    1区間の分割数をスライダーにした(デバッグ版で地図の移動・ドラッグ・保存位置を実機確認)
//   2026-12-12 v2.9 「移動」を「編集」にし、中で移動・追加・削除を選ぶ。追加は中間点をタップかドラッグ、
//                    削除は頂点をタップ。スナップ(なし / 表示レイヤ / 同一レイヤ)を追加。
//                    パネル上部の「挿入・間引き・編集」をタブにした(デバッグ版で追加・削除・スナップ・タブを実機確認。
//                    地物が多いときの重さと、CRS が違うレイヤへのスナップは未確認)
//   2026-12-12 v2.9.1 ポイントにも使えるようにした(編集の「移動」だけ。ほかはグレー)。実機未確認
//
// 注意:
//   - 同じ地物に 2 回かけると、足した点も頂点として扱うため点が増える
//   - 実機で分かった注意点は getSelection / replaceGeometry の説明に書いた
// ============================================================
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.qfield
import org.qgis
import Theme

Item {
    id: plugin

    property var mainWindow: iface.mainWindow()
    property var logLines: []
    property bool isJa: true

    // ---- 言語 ----------------------------------------------------
    // QField の言語は起動後に変わってもプラグインは読み直されないので、
    // ボタンを押すたびに読み直す
    function refreshLang() {
        var lang = "";
        try { lang = settings.value("customLanguage", ""); } catch (e) { lang = ""; }
        if (!lang) { try { lang = Qt.uiLanguage; } catch (e2) { lang = ""; } }
        if (!lang) { try { lang = Qt.locale().name; } catch (e3) { lang = "ja"; } }
        isJa = String(lang).toLowerCase().indexOf("ja") === 0;
    }
    function tl(ja, en) { return isJa ? ja : en; }

    // ---- ログ ----------------------------------------------------
    function log(msg) {
        var d = new Date();
        var ts = ("0" + d.getHours()).slice(-2) + ":" + ("0" + d.getMinutes()).slice(-2) + ":" +
                 ("0" + d.getSeconds()).slice(-2) + "." + ("00" + d.getMilliseconds()).slice(-3);
        var line = ts + " " + msg;
        logLines.push(line);
        if (logLines.length > 400) logLines.splice(0, logLines.length - 400);
        try { iface.logMessage("[VertexTuner] " + msg); } catch (e) {}
    }
    function safe(fn) { try { var v = fn(); return v === undefined ? "undefined" : v; } catch (e) { return "n/a(" + e + ")"; } }

    // ---- 設定の保存 ----------------------------------------------
    property var store: null
    function initStore() {
        try {
            store = Qt.createQmlObject("import QtQuick\nimport QtCore\nSettings { category: \"VertexTuner\" }", plugin);
        } catch (e) { store = null; log("Settings 作成失敗: " + e); }
    }
    function getVal(k, def) {
        if (!store) return def;
        var v = store.value("global_" + k, def);
        var n = Number(v);
        return isNaN(n) ? def : n;
    }
    function setVal(k, v) { if (store) { store.setValue("global_" + k, v); store.sync(); } }

    // ============================================================
    // ここから純粋な JS(node で検証する部分)  BEGIN-PURE
    // ============================================================

    // WKT を { type, dims, body } に分ける。dims は "" / "Z" / "M" / "ZM"
    // body は入れ子の配列で、葉は座標の数値配列 [x, y, (z), (m)]
    function parseWkt(wkt) {
        var s = String(wkt).trim();
        var m = s.match(/^([A-Za-z]+)\s*(ZM|Z|M)?\s*(\(.*\))\s*$/);
        if (!m) return null;
        var type = m[1].toUpperCase();
        var dims = m[2] ? m[2].toUpperCase() : "";
        var t = type.match(/^(.*?)(ZM|Z|M)$/);
        if (!m[2] && t && /^(POINT|MULTIPOINT|LINESTRING|MULTILINESTRING|POLYGON|MULTIPOLYGON)$/.test(t[1])) { type = t[1]; dims = t[2]; }
        var str = m[3], pos = 0;
        function parseList() {
            // str[pos] === "("
            pos++;
            var items = [];
            while (pos < str.length) {
                while (str[pos] === " ") pos++;
                if (str[pos] === "(") {
                    items.push(parseList());
                } else {
                    var end = pos;
                    while (end < str.length && str[end] !== "," && str[end] !== ")") end++;
                    var nums = str.substring(pos, end).trim().split(/\s+/).map(Number);
                    items.push(nums);
                    pos = end;
                }
                while (str[pos] === " ") pos++;
                if (str[pos] === ",") { pos++; continue; }
                if (str[pos] === ")") { pos++; break; }
            }
            return items;
        }
        var body = parseList();
        // MULTIPOINT (1 2, 3 4) の形は MULTIPOINT ((1 2), (3 4)) にそろえる(v2.9.1)
        if (type === "MULTIPOINT" && body.length > 0 && typeof body[0][0] === "number") body = body.map(function (q) { return [q]; });
        return { type: type, dims: dims, body: body };
    }

    function fmtNum(v) {
        if (!isFinite(v)) return String(v);
        var r = Math.round(v * 1e9) / 1e9;   // 不要な桁を落とす
        return String(r);
    }
    function buildWkt(g) {
        function ring(pts) { return "(" + pts.map(function (p) { return p.map(fmtNum).join(" "); }).join(", ") + ")"; }
        function nest(list, depth) {
            if (depth === 0) return ring(list);
            return "(" + list.map(function (x) { return nest(x, depth - 1); }).join(", ") + ")";
        }
        var depth = { POINT: 0, MULTIPOINT: 1, LINESTRING: 0, POLYGON: 1, MULTILINESTRING: 1, MULTIPOLYGON: 2 }[g.type];
        return g.type + (g.dims ? " " + g.dims : "") + " " + nest(g.body, depth);
    }

    function samePt(a, b) { return a[0] === b[0] && a[1] === b[1]; }

    // 頂点を通る三次ベジェ曲線の点列を返す。
    //   pts: 座標配列の配列(3 次元目以降は直線補間)
    //   closed: 閉じた輪か(最後の点は最初の点と同じ前提)
    //   roundness: 頂点での接線の長さの倍率。1 = 求心 Catmull-Rom、0 = 元の折れ線、
    //              1 より大きいと大胆に膨らむ(2 を超えると波打ちやすい)
    //   n: 1 区間あたりの分割数(minSp があるときは上限)
    //   minSp: 足す点どうしの最小間隔(地図単位。0 以下なら使わない)。区間の長さ / minSp まで
    //          分割数を減らす。足す点だけを調整し、元の頂点は減らさない(v2.6)
    // 元の頂点は計算せずにそのまま入れるので、位置は変わらない。
    function smoothPath(pts, closed, roundness, n, minSp) {
        var p = [];
        for (var i = 0; i < pts.length; i++) {
            if (p.length === 0 || !samePt(p[p.length - 1], pts[i])) p.push(pts[i].slice());
        }
        if (closed && p.length > 1 && samePt(p[0], p[p.length - 1])) p.pop();
        var L = p.length;
        if (L < 3 || roundness <= 0) return pts.map(function (q) { return q.slice(); });
        var dim = p[0].length;
        function reflect(a, b) { var r = []; for (var d = 0; d < dim; d++) r.push(2 * a[d] - b[d]); return r; }
        function get(k) {
            if (closed) return p[((k % L) + L) % L];
            if (k < 0) return reflect(p[0], p[1]);
            if (k >= L) return reflect(p[L - 1], p[L - 2]);
            return p[k];
        }
        function knot(a, b) {
            var dx = b[0] - a[0], dy = b[1] - a[1];
            return Math.max(Math.sqrt(Math.sqrt(dx * dx + dy * dy)), 1e-12);
        }
        var s = roundness;
        var segs = closed ? L : L - 1;
        var out = [];
        for (var sg = 0; sg < segs; sg++) {
            var p0 = get(sg - 1), p1 = get(sg), p2 = get(sg + 1), p3 = get(sg + 2);
            var t01 = knot(p0, p1), t12 = knot(p1, p2), t23 = knot(p2, p3);
            var c1 = [], c2 = [];
            for (var d = 0; d < 2; d++) {
                var m1 = (p1[d] - p0[d]) / t01 - (p2[d] - p0[d]) / (t01 + t12) + (p2[d] - p1[d]) / t12;
                var m2 = (p2[d] - p1[d]) / t12 - (p3[d] - p1[d]) / (t12 + t23) + (p3[d] - p2[d]) / t23;
                c1.push(p1[d] + s * t12 * m1 / 3);
                c2.push(p2[d] - s * t12 * m2 / 3);
            }
            out.push(p1.slice());
            var segN = n;
            if (minSp > 0) {
                // 曲線の長さは、弦と制御点の折れ線の長さの平均で近似する
                function dist(a, b) { return Math.sqrt((b[0] - a[0]) * (b[0] - a[0]) + (b[1] - a[1]) * (b[1] - a[1])); }
                var len = (dist(p1, p2) + dist(p1, c1) + dist(c1, c2) + dist(c2, p2)) / 2;
                segN = Math.max(1, Math.min(n, Math.floor(len / minSp)));
            }
            for (var k = 1; k < segN; k++) {
                var t = k / segN, u = 1 - t;
                var b0 = u * u * u, b1 = 3 * u * u * t, b2 = 3 * u * t * t, b3 = t * t * t;
                var q = [b0 * p1[0] + b1 * c1[0] + b2 * c2[0] + b3 * p2[0],
                         b0 * p1[1] + b1 * c1[1] + b2 * c2[1] + b3 * p2[1]];
                for (var e = 2; e < dim; e++) q.push(p1[e] + (p2[e] - p1[e]) * t);
                out.push(q);
            }
        }
        out.push(closed ? p[0].slice() : p[L - 1].slice());
        return out;
    }

    // 頂点を間引く(Douglas-Peucker)。tol は地図単位。0 以下なら何もしない。
    // 始点・終点は必ず残す。閉じた輪は始点から最も遠い点で 2 つに分けて間引き、
    // 3 点未満になるときは元のまま返す。3 次元目以降(Z/M)は残った頂点の値をそのまま使う。
    function simplifyPath(pts, closed, tol) {
        if (!(tol > 0) || pts.length < 3) return pts;
        function segDist(q, a, b) {
            var dx = b[0] - a[0], dy = b[1] - a[1];
            var l2 = dx * dx + dy * dy;
            var t = l2 > 0 ? ((q[0] - a[0]) * dx + (q[1] - a[1]) * dy) / l2 : 0;
            t = Math.max(0, Math.min(1, t));
            var ex = a[0] + t * dx - q[0], ey = a[1] + t * dy - q[1];
            return Math.sqrt(ex * ex + ey * ey);
        }
        function dp(arr) {
            var keep = []; for (var i = 0; i < arr.length; i++) keep.push(false);
            keep[0] = keep[arr.length - 1] = true;
            var stack = [[0, arr.length - 1]];
            while (stack.length) {
                var se = stack.pop(), s0 = se[0], e0 = se[1], best = -1, bd = tol;
                for (var k = s0 + 1; k < e0; k++) {
                    var d = segDist(arr[k], arr[s0], arr[e0]);
                    if (d > bd) { bd = d; best = k; }
                }
                if (best >= 0) { keep[best] = true; stack.push([s0, best]); stack.push([best, e0]); }
            }
            return arr.filter(function (q, i) { return keep[i]; });
        }
        if (!closed) return dp(pts);
        var ring = pts.slice(0, pts.length - 1);
        if (ring.length < 4) return pts;
        var far = 1, fd = -1;
        for (var i = 1; i < ring.length; i++) {
            var dx = ring[i][0] - ring[0][0], dy = ring[i][1] - ring[0][1], d = dx * dx + dy * dy;
            if (d > fd) { fd = d; far = i; }
        }
        var a = dp(ring.slice(0, far + 1));
        var b = dp(ring.slice(far).concat([ring[0]]));
        var out = a.concat(b.slice(1));          // 最後は始点に戻る
        return out.length >= 4 ? out : pts;
    }

    // 解析済みのジオメトリ({ type, dims, body })の各線・各輪に fn(点列, 閉じているか) をかけ、
    // 新しいジオメトリを返す。対象外の型なら null。元の g は変えない。
    // プレビューでは WKT の文字列を作らず、これを直接使う(v2.4。文字列の作成と解析が重かった)。
    function mapRings(g, fn) {
        if (!g) return null;
        function isClosed(r) { return r.length > 3 && samePt(r[0], r[r.length - 1]); }
        var body;
        if (g.type === "LINESTRING") body = fn(g.body, isClosed(g.body));
        else if (g.type === "MULTILINESTRING") body = g.body.map(function (r) { return fn(r, isClosed(r)); });
        else if (g.type === "POLYGON") body = g.body.map(function (r) { return fn(r, true); });
        else if (g.type === "MULTIPOLYGON") body = g.body.map(function (pl) { return pl.map(function (r) { return fn(r, true); }); });
        else return null;
        return { type: g.type, dims: g.dims, body: body };
    }
    function thinGeom(g, tol) { return mapRings(g, function (r, c) { return simplifyPath(r, c, tol); }); }
    function smoothGeom(g, roundness, n, minSp) { return mapRings(g, function (r, c) { return smoothPath(r, c, roundness, n, minSp); }); }
    // 線・輪ごとの点列の一覧
    function pathsOfGeom(g) {
        if (!g) return [];
        if (g.type === "LINESTRING") return [g.body];
        if (g.type === "MULTILINESTRING" || g.type === "POLYGON") return g.body;
        if (g.type === "MULTIPOLYGON") { var out = []; g.body.forEach(function (p) { p.forEach(function (r) { out.push(r); }); }); return out; }
        return [];
    }

    // ジオメトリ全体の頂点を間引いた WKT を返す。対象外の型なら null
    function thinWkt(wkt, tol) {
        var g = thinGeom(parseWkt(wkt), tol);
        return g ? buildWkt(g) : null;
    }

    // ジオメトリ全体を曲線化する。対象外の型なら null
    function smoothWkt(wkt, roundness, n, minSp) {
        var g = smoothGeom(parseWkt(wkt), roundness, n, minSp);
        return g ? buildWkt(g) : null;
    }

    // 線・輪ごとの { path: 点列, closed: 閉じているか } の一覧(点列は g の中の配列そのもの)
    function pathsInfo(g) {
        if (!g) return [];
        function isClosed(r) { return r.length > 3 && samePt(r[0], r[r.length - 1]); }
        // ポイントは 1 点の点列として扱う(移動だけに使う。v2.9.1)
        if (g.type === "POINT") return [{ path: g.body, closed: false }];
        if (g.type === "MULTIPOINT") return g.body.map(function (r) { return { path: r, closed: false }; });
        if (g.type === "LINESTRING") return [{ path: g.body, closed: isClosed(g.body) }];
        if (g.type === "MULTILINESTRING") return g.body.map(function (r) { return { path: r, closed: isClosed(r) }; });
        if (g.type === "POLYGON") return g.body.map(function (r) { return { path: r, closed: true }; });
        if (g.type === "MULTIPOLYGON") {
            var out = [];
            g.body.forEach(function (p) { p.forEach(function (r) { out.push({ path: r, closed: true }); }); });
            return out;
        }
        return [];
    }
    // 移動モード: 同じ位置の頂点をひとまとめにする(ポリゴンの始点と終点、
    // 選択中の別の地物との共有点)。戻り値は [{ x, y, refs: [{ gi, q, path, closed }] }]。
    // q は geoms の中の座標配列そのものなので、動かすと geoms も変わる(v2.8)
    function buildVertexGroups(geoms) {
        var groups = [], index = {};
        for (var gi = 0; gi < geoms.length; gi++) {
            var infos = pathsInfo(geoms[gi]);
            for (var r = 0; r < infos.length; r++) {
                var path = infos[r].path;
                for (var k = 0; k < path.length; k++) {
                    var q = path[k];
                    var key = q[0] + "," + q[1];
                    var g = index[key];
                    if (g === undefined) { g = index[key] = groups.length; groups.push({ x: q[0], y: q[1], refs: [] }); }
                    groups[g].refs.push({ gi: gi, q: q, path: path, closed: infos[r].closed });
                }
            }
        }
        return groups;
    }
    // まとめた頂点を (x, y) に動かす。Z と M はそのまま
    function moveGroup(group, x, y) {
        group.x = x; group.y = y;
        for (var i = 0; i < group.refs.length; i++) { group.refs[i].q[0] = x; group.refs[i].q[1] = y; }
    }
    // 辺の中間点の一覧(v2.9、頂点の追加用)。選択中の地物どうしで共有している辺は 1 つにまとめる。
    // 戻り値 [{ a, b: 辺の両端(座標配列そのもの), segs: [{ gi, path, k }] }](k は辺の始まりの番号)
    function buildMidpoints(geoms) {
        var mids = [], index = {};
        for (var gi = 0; gi < geoms.length; gi++) {
            var infos = pathsInfo(geoms[gi]);
            for (var r = 0; r < infos.length; r++) {
                var path = infos[r].path;
                for (var k = 0; k + 1 < path.length; k++) {
                    var a = path[k], b = path[k + 1];
                    if (samePt(a, b)) continue;
                    var ka = a[0] + "," + a[1], kb = b[0] + "," + b[1];
                    var key = ka < kb ? ka + "|" + kb : kb + "|" + ka;
                    var m = index[key];
                    if (m === undefined) { m = index[key] = mids.length; mids.push({ a: a, b: b, segs: [] }); }
                    mids[m].segs.push({ gi: gi, path: path, k: k });
                }
            }
        }
        return mids;
    }
    // 中間点に頂点を足す。位置は (x, y)、Z と M は辺の両端の平均。共有している辺には全部に足す
    function insertAtMid(mid, x, y) {
        var segs = mid.segs.slice().sort(function (s, t) { return t.k - s.k; });   // 同じ線では後ろから足す
        for (var i = 0; i < segs.length; i++) {
            var s = segs[i], a = s.path[s.k], b = s.path[s.k + 1];
            var q = [x, y];
            for (var e = 2; e < a.length; e++) q.push((a[e] + b[e]) / 2);
            s.path.splice(s.k + 1, 0, q);
        }
    }
    // まとめた頂点を消す(v2.9)。線は 2 点、閉じた輪は 3 点(閉じる点を除く)より少なくなるなら
    // 何もせず false。輪の始点を消したときは、新しい始点で閉じ直す
    function deleteGroup(group) {
        var byPath = [];
        group.refs.forEach(function (ref) {
            var e = null;
            for (var i = 0; i < byPath.length; i++) if (byPath[i].path === ref.path) e = byPath[i];
            if (!e) { e = { path: ref.path, closed: ref.closed, qs: [] }; byPath.push(e); }
            e.qs.push(ref.q);
        });
        var plans = [];
        for (var i = 0; i < byPath.length; i++) {
            var e = byPath[i], p = e.path, n = p.length, del = {}, cnt = 0;
            for (var k = 0; k < n; k++) {
                if (e.qs.indexOf(p[k]) < 0) continue;
                var kk = e.closed && k === n - 1 ? 0 : k;
                if (!del[kk]) { del[kk] = true; cnt++; }
            }
            if (e.closed) { if ((n - 1) - cnt < 3) return false; }
            else if (n - cnt < 2) return false;
            plans.push({ e: e, del: del });
        }
        plans.forEach(function (pl) {
            var p = pl.e.path, n = p.length, out = [];
            var last = pl.e.closed ? n - 1 : n;
            for (var k = 0; k < last; k++) if (!pl.del[k]) out.push(p[k]);
            if (pl.e.closed) out.push(out[0].slice());
            p.length = 0;
            for (var j = 0; j < out.length; j++) p.push(out[j]);
        });
        return true;
    }
    // WKT を解析した body から、点列(数値配列の配列)をすべて取り出す(スナップの相手用。型は問わない)
    function collectPaths(body) {
        var out = [];
        function isPt(a) { return a.length > 0 && typeof a[0] === "number"; }
        function walk(node) {
            if (!node || node.length === 0) return;
            if (isPt(node)) { out.push([node]); return; }
            if (isPt(node[0])) { out.push(node); return; }
            for (var i = 0; i < node.length; i++) walk(node[i]);
        }
        walk(body);
        return out;
    }
    // スナップ先を探す(画面座標)。verts: [[x, y]]、segs: [[ax, ay, bx, by]]。
    // 頂点を優先し、なければ辺。戻り値 { kind: "v"|"s", i, t } または null
    function findSnap(x, y, verts, segs, r) {
        var vi = nearestIndex(verts, x, y, r);
        if (vi >= 0) return { kind: "v", i: vi, t: 0 };
        var best = null, bd = r * r;
        for (var i = 0; i < segs.length; i++) {
            var s = segs[i], dx = s[2] - s[0], dy = s[3] - s[1], l2 = dx * dx + dy * dy;
            var t = l2 > 0 ? ((x - s[0]) * dx + (y - s[1]) * dy) / l2 : 0;
            t = Math.max(0, Math.min(1, t));
            var ex = s[0] + t * dx - x, ey = s[1] + t * dy - y, d = ex * ex + ey * ey;
            if (d <= bd) { bd = d; best = { kind: "s", i: i, t: t }; }
        }
        return best;
    }
    // 点の一覧 pts([x, y] の配列)のうち (x, y) に一番近く、距離 r 以内のものの番号。無ければ -1
    function nearestIndex(pts, x, y, r) {
        var best = -1, bd = r * r;
        for (var i = 0; i < pts.length; i++) {
            var dx = pts[i][0] - x, dy = pts[i][1] - y, d = dx * dx + dy * dy;
            if (d <= bd) { bd = d; best = i; }
        }
        return best;
    }

    function countVertices(wkt) {
        var m = String(wkt).match(/-?[\d.eE+-]+(\s+-?[\d.eE+-]+)+/g);
        return m ? m.length : 0;
    }
    // ============================================================
    // END-PURE
    // ============================================================

    // ---- 選択中の地物を取る --------------------------------------
    // QField の複数選択(地物を長押し)を使う。featureForm.model の
    // selectedFeatures / selectedLayer で取れた(v0.1 デバッグ版のログで確認)。
    // 複数選択にしていないと selectedCount は 0 で、focusedFeature も空だった。
    function getSelection() {
        var ff = null;
        try { ff = iface.findItemByObjectName("featureForm"); } catch (e) { log("featureForm 取得失敗: " + e); }
        if (!ff) { log("featureForm が見つからない"); return null; }
        var model = null, sel = null;
        try { model = ff.model; } catch (e1) {}
        try { sel = ff.selection; } catch (e2) {}
        try {
            if (model && model.selectedCount > 0 && model.selectedLayer) {
                var list = [];
                for (var i = 0; i < model.selectedFeatures.length; i++) list.push(model.selectedFeatures[i]);
                if (list.length > 0) return { layer: model.selectedLayer, features: list };
            }
        } catch (e3) { log("selectedFeatures 例外: " + e3); }
        // 地物のフォームを開いているときの 1 件(実機未確認)
        try {
            if (sel && sel.focusedLayer && sel.focusedFeature) return { layer: sel.focusedLayer, features: [sel.focusedFeature] };
        } catch (e4) { log("focusedFeature 例外: " + e4); }
        log("選択なし: state=" + safe(function () { return ff.state; }) +
            " multiSelection=" + safe(function () { return ff.multiSelection; }) +
            " selectedCount=" + safe(function () { return model.selectedCount; }));
        return null;
    }

    function geomWkt(f) {
        try { return f.geometry.asWkt(); } catch (e) {}
        return "";
    }

    // ---- 地物のジオメトリを書き換える ----------------------------
    // QgsVectorLayer の changeGeometry / updateFeature は QField から呼べない。
    // FeatureModel に地物を入れ、ジオメトリを差し替えて save() すると書き換わり、
    // 地物 ID はそのまま。QField の「元に戻す」でも戻せた(v0.1 デバッグ版で確認)。
    function replaceGeometry(layer, feature, newWkt) {
        var fm = null;
        try {
            var geom = GeometryUtils.createGeometryFromWkt(newWkt);
            fm = Qt.createQmlObject("import QtQuick\nimport org.qfield\nFeatureModel {}", plugin);
            fm.currentLayer = layer;
            fm.feature = feature;
            var f = fm.feature;
            f.geometry = geom;
            fm.feature = f;
            var ok = fm.save();
            fm.destroy();
            if (!ok) log("  save が false");
            return ok === true;
        } catch (e) {
            log("  書き換え例外: " + e);
            try { if (fm) fm.destroy(); } catch (e2) {}
            return false;
        }
    }

    // roundness は % (0〜200)
    // sel はパネルを開いたときの選択(無ければ今の選択を取る)
    // tol は間引きの幅(地図単位、0 = 間引かない)
    // 1 本分の処理。挿入: 頂点を通るベジェ曲線にする / 間引き: 頂点を減らすだけ
    // tol: 間引きの幅、minSp: 挿入で足す点の最小間隔(どちらも地図単位)
    function processWkt(wkt, mode, r, n, tol, minSp) {
        if (mode === "thin") return thinWkt(wkt, tol);
        return smoothWkt(wkt, r, n, minSp);
    }

    // geoms: パネルで頂点を動かしたあとの形(動かしていなければ null)
    // movedSet: 移動モードで動かした地物の番号 { 番号: true }
    function run(mode, roundness, n, sel, tol, minSp, geoms, movedSet) {
        tol = tol || 0;
        minSp = minSp || 0;
        var s = sel || getSelection();
        if (!s || !s.layer || s.features.length === 0) {
            mainWindow.displayToast(tl("地物を選択してください", "Select features first"));
            return;
        }
        var layer = s.layer;
        log("実行: モード=" + mode + " 丸み=" + roundness + "% 分割=" + n + " 間引き=" + tol + " 最小間隔=" + minSp + " 件数=" + s.features.length +
            " layer=" + safe(function () { return layer.name; }) +
            " wkbType=" + safe(function () { return layer.wkbType(); }));
        log("startEditing=" + safe(function () { return layer.startEditing(); }));
        var done = 0, skipped = 0;
        for (var i = 0; i < s.features.length; i++) {
            var f = s.features[i];
            try {
                var wkt = geoms && geoms[i] ? buildWkt(geoms[i]) : geomWkt(f);
                var nw;
                if (mode === "move") {
                    if (!movedSet || !movedSet[i]) continue;   // 動かしていない地物は書き換えない
                    nw = wkt;
                } else nw = processWkt(wkt, mode, roundness / 100, n, tol, minSp);
                if (!nw) { skipped++; log("[" + i + "] 対象外の型: " + String(wkt).substring(0, 40)); continue; }
                if (replaceGeometry(layer, f, nw)) {
                    done++;
                    log("[" + i + "] id=" + safe(function () { return f.id; }) + " 頂点数 " + countVertices(wkt) + " → " + countVertices(nw));
                } else { skipped++; log("[" + i + "] 書き換え失敗"); }
            } catch (e) { skipped++; log("[" + i + "] 例外: " + e); }
        }
        var c = safe(function () { return layer.commitChanges(); });
        log("commitChanges=" + c);
        if (c !== true) {
            log("commitErrors=" + safe(function () { return layer.commitErrors(); }));
            safe(function () { return layer.rollBack(); });
        }
        safe(function () { layer.triggerRepaint(); return true; });
        log("結果: 成功 " + done + " / 失敗 " + skipped);
        mainWindow.displayToast(tl((mode === "thin" ? "間引き " : mode === "move" ? "編集 " : "曲線化 ") + done + " 件" + (skipped ? "(失敗 " + skipped + ")" : ""),
                                   (mode === "thin" ? "Thinned " : mode === "move" ? "Edited " : "Smoothed ") + done + (skipped ? " (failed " + skipped + ")" : "")));
    }

    // ---- 画面 ----------------------------------------------------
    QfToolButton {
        id: tunerButton
        iconSource: Qt.resolvedUrl("icon.svg")
        iconColor: "white"
        bgcolor: Theme.darkGray
        round: true
        onClicked: { refreshLang(); if (settingsPanel.opened) settingsPanel.close(); else settingsPanel.open(); }
        onPressAndHold: logDialog.open()
        // QfToolButton はペンの操作を受けないので、ペン用に TapHandler を足す
        TapHandler {
            acceptedDevices: PointerDevice.Stylus
            gesturePolicy: TapHandler.WithinBounds
            grabPermissions: PointerHandler.CanTakeOverFromAnything
            onTapped: parent.clicked()
            onLongPressed: parent.pressAndHold()
        }
    }

    // ---- プレビュー ----------------------------------------------
    // パネルを開いたときの選択を previewSel に持ち、スライダーを動かすたびに
    // 曲線を計算し直して地図の上の Canvas に描く。保存は「実行」のときだけ。
    property var mapCanvas: iface.mapCanvas()
    property var previewSel: null      // { layer, features }
    property var origPaths: []         // 元の線 [[ [x,y], ... ], ...](プロジェクトCRS)
    property var curvePaths: []        // 曲線
    property var keptPaths: []         // 変更後の頂点
    property var previewGeoms: []      // 選択した地物の解析済みの形(パネルを開いたときに取る)
    property bool previewOn: false
    property string toolMode: "insert"   // "insert"(ベジェ挿入) / "thin"(間引き) / "move"(移動、v2.8)
    // 移動モード(v2.8)。頂点を動かすと previewGeoms が変わり、挿入・間引きのプレビューと実行もその形を使う
    // v2.9 で頂点の追加・削除とスナップを足し、パネルのボタン名を「編集」にした
    property string editTool: "move"   // "move"(移動) / "add"(追加) / "delete"(削除)
    property bool pointSel: false      // 選択がポイントだけ(移動だけ使える。v2.9.1)
    property int snapMode: 0           // 0 なし / 1 表示レイヤ / 2 同一レイヤ
    property var vertexGroups: []      // buildVertexGroups の結果。各要素に px, py(プロジェクトCRS)を足す
    property var midpoints: []         // buildMidpoints の結果(追加用)
    property var origGeoms: []         // 開いたときの形(どの地物を変えたかを見る用)
    property var editHistory: []       // 変える前の previewGeoms の写し(1つ戻る用)
    property int dragGroup: -1         // ドラッグ中の頂点
    property var dragOff: [0, 0]       // 押した位置から頂点までのずれ(画面 px)
    property var dragUnmap: null
    property var dragStartXY: null     // 移動を始めた位置(動かさなかったら履歴から外す)
    property int dragMoves: 0
    property var snapCand: null        // スナップ先 { pv, ps: プロジェクトCRS, sv, ss: 画面 }
    property var snapMark: null        // スナップしている位置(画面)
    property var snapLayerCache: null
    readonly property real hitRadius: 24   // 頂点をつかめる距離(画面 px)
    readonly property real snapRadius: 15  // スナップする距離(画面 px)
    // プレビューの線と頂点の色。選択中の地物は QField が赤系(選択の色)で強調表示し、
    // その上に元の線の灰色を描いても隠れてしまう(v1.8 の実機画面)。
    // 赤系と区別できる青にし、元の線は QField の選択表示に任せる(v1.9)
    readonly property string previewColor: "#0a6cff"

    // WKT から線の点列だけを取り出す(輪・パーツごとに 1 本)
    function pathsOfWkt(wkt) {
        var g = parseWkt(wkt);
        if (!g) return [];
        if (g.type === "LINESTRING") return [g.body];
        if (g.type === "MULTILINESTRING" || g.type === "POLYGON") return g.body;
        if (g.type === "MULTIPOLYGON") { var out = []; g.body.forEach(function (p) { p.forEach(function (r) { out.push(r); }); }); return out; }
        return [];
    }

    // レイヤCRSとプロジェクトCRSが違うときは点ごとに変換する(実機未確認)
    property bool crsDiffers: false
    function toProject(paths) {
        if (!crsDiffers) return paths;
        try {
            var lc = previewSel.layer.crs, pc = mapCanvas.mapSettings.destinationCrs;
            return paths.map(function (r) {
                return r.map(function (q) {
                    var p = GeometryUtils.reprojectPoint(GeometryUtils.point(q[0], q[1]), lc, pc);
                    return [p.x, p.y];
                });
            });
        } catch (e) { log("プレビューのCRS変換に失敗: " + e); return []; }
    }

    function toProjectPt(x, y) {
        if (!crsDiffers) return [x, y];
        var p = GeometryUtils.reprojectPoint(GeometryUtils.point(x, y), previewSel.layer.crs, mapCanvas.mapSettings.destinationCrs);
        return [p.x, p.y];
    }
    function toLayerPt(x, y) {
        if (!crsDiffers) return [x, y];
        var p = GeometryUtils.reprojectPoint(GeometryUtils.point(x, y), mapCanvas.mapSettings.destinationCrs, previewSel.layer.crs);
        return [p.x, p.y];
    }

    function startPreview() {
        var s = getSelection();
        if (!s || !s.layer || s.features.length === 0) {
            mainWindow.displayToast(tl("地物を選択してください", "Select features first"));
            return false;
        }
        previewSel = s;
        crsDiffers = safe(function () { return s.layer.crs.authid !== mapCanvas.mapSettings.destinationCrs.authid; }) === true;
        if (crsDiffers) log("レイヤCRSとプロジェクトCRSが違う: " + safe(function () { return s.layer.crs.authid; }));
        // 形はパネルを開いたときに 1 回だけ取り出して解析しておく(スライダーを動かすたびに取ると重い)
        previewGeoms = s.features.map(function (f) { return parseWkt(geomWkt(f)); });
        var op = [];
        previewGeoms.forEach(function (g) { op = op.concat(pathsOfGeom(g)); });
        origPaths = toProject(op);
        origGeoms = cloneGeoms(previewGeoms);
        // ポイントは編集の「移動」だけ(挿入・間引き・追加・削除はグレー。v2.9.1)
        pointSel = previewGeoms.length > 0 && previewGeoms.every(function (g) { return g && (g.type === "POINT" || g.type === "MULTIPOINT"); });
        if (pointSel) { toolMode = "move"; editTool = "move"; log("ポイントなので移動だけ"); }
        editHistory = [];
        dragGroup = -1;
        snapLayerCache = null;
        try {
            rebuildEditIndex();
            log("編集用の頂点 " + vertexGroups.length + " か所、中間点 " + midpoints.length);
        } catch (eg) { vertexGroups = []; midpoints = []; log("編集用の頂点の準備に失敗: " + eg); }
        previewOn = true;
        updatePreview();
        return true;
    }

    // スライダーを動かしている間は計算が追いつかないので、まとめて間引いて計算する
    function updatePreview() {
        if (!previewOn || !previewSel) return;
        if (!previewTimer.running) previewTimer.start();
    }
    Timer { id: previewTimer; interval: 40; repeat: false; onTriggered: plugin.computePreview() }

    function computePreview() {
        if (!previewOn || !previewSel) return;
        var t0 = Date.now();
        var r = Math.round(roundSlider.value) / 100, n = Math.round(divSlider.value);
        var thin = toolMode === "thin", move = toolMode === "move";
        var tol = thin ? thinTolerance() : 0;
        var minSp = thin ? 0 : pxToMap(Math.round(spaceSlider.value));
        var cp = [];
        previewGeoms.forEach(function (g) {
            var ng = move ? g : thin ? thinGeom(g, tol) : smoothGeom(g, r, n, minSp);
            if (ng) cp = cp.concat(pathsOfGeom(ng));
        });
        // 点はどちらのモードでも、変更後の頂点(v1.8)。線と同じ点列を使う
        curvePaths = toProject(cp);
        keptPaths = curvePaths;
        previewCanvas.requestPaint();
        var ms = Date.now() - t0;
        if (ms > 50) log("プレビュー計算 " + ms + "ms");
    }

    // QField は選択中の地物を選択の色で、プラグインの描画より上に描くので、
    // 青いプレビューが下に隠れた(v1.9 の実機画面)。プレビュー中だけ選択の色を
    // 半透明の灰色にし、閉じたら元に戻す(v2.0 の実機で効くことを確認)。
    // パネルを開いたままプラグインが読み直されると灰色のまま残り、次に開いたとき灰色を
    // 「元の色」として覚えてしまった(v2.6 の実機ログ)。元の色は設定にも保存し、今の色が
    // 灰色ならそちらを使う(v2.7)。
    readonly property string dimColor: "#66808080"
    property var savedSelectionColor: null
    function dimSelection() {
        try {
            var ff = iface.findItemByObjectName("featureForm");
            if (!ff || ff.selectionColor === undefined) { log("selectionColor なし"); return; }
            var cur = String(ff.selectionColor);
            if (cur.toLowerCase() === dimColor) {
                cur = store ? String(store.value("global_origSelColor", "#ff7777")) : "#ff7777";
                log("選択の色が灰色のまま残っていたので、元の色を " + cur + " とする");
            } else if (store) {
                store.setValue("global_origSelColor", cur); store.sync();
            }
            savedSelectionColor = cur;
            ff.selectionColor = dimColor;
            log("選択の色 " + savedSelectionColor + " → " + ff.selectionColor);
        } catch (e) { log("選択の色の変更に失敗: " + e); }
    }
    function restoreSelection() {
        if (savedSelectionColor === null) return;
        try {
            var ff = iface.findItemByObjectName("featureForm");
            if (ff) ff.selectionColor = savedSelectionColor;
        } catch (e) { log("選択の色の復元に失敗: " + e); }
        savedSelectionColor = null;
    }

    // Pen Sketch のツールがオンだと、その描画用の層(地図の一番上)がペンの操作を取ってしまい、
    // 頂点をドラッグできなかった(v2.8 debug の実機)。パネルを開いたら、同じツールバーにある
    // Pen Sketch のボタンの penSketchToolOff を呼んでツールをオフにする。閉じても戻さない。
    // その関数がない版の Pen Sketch なら何もしない
    function turnOffPenSketch() {
        try {
            var kids = tunerButton.parent ? tunerButton.parent.children : [];
            for (var i = 0; i < kids.length; i++) {
                if (typeof kids[i].penSketchToolOff === "function") {
                    log("Pen Sketch のツールをオフ: " + kids[i].penSketchToolOff("Vertex Tuner"));
                    return;
                }
            }
        } catch (e) { log("Pen Sketch のツールをオフにできなかった: " + e); }
    }

    function stopPreview() {
        previewOn = false;
        previewSel = null;
        origPaths = [];
        curvePaths = [];
        keptPaths = [];
        previewGeoms = [];
        vertexGroups = [];
        midpoints = [];
        origGeoms = [];
        editHistory = [];
        dragGroup = -1;
        snapCand = null;
        snapMark = null;
        snapLayerCache = null;
        previewCanvas.requestPaint();
    }

    // 地図座標 → 画面座標。画面の左上と右下を screenToCoordinate で地図座標にし、
    // その間を比例で割り当てる(地図の回転は考えない)。点ごとに API を呼ばないので速い。
    function screenMapper(w, h) {
        var ms = mapCanvas.mapSettings;
        var a = ms.screenToCoordinate(Qt.point(0, 0));
        var b = ms.screenToCoordinate(Qt.point(w, h));
        var kx = w / (b.x - a.x), ky = h / (b.y - a.y);
        return function (q) { return [(q[0] - a.x) * kx, (q[1] - a.y) * ky]; };
    }

    // screenMapper の逆(画面座標 → プロジェクトCRS)。描くときと同じ比例で戻すので、表示とずれない
    function screenUnmapper(w, h) {
        var ms = mapCanvas.mapSettings;
        var a = ms.screenToCoordinate(Qt.point(0, 0));
        var b = ms.screenToCoordinate(Qt.point(w, h));
        var kx = (b.x - a.x) / w, ky = (b.y - a.y) / h;
        return function (sx, sy) { return [a.x + sx * kx, a.y + sy * ky]; };
    }

    // ---- 編集モード(v2.8 移動、v2.9 追加・削除・スナップ) ----------
    // 頂点を変えるたびに、変える前の previewGeoms の写しを editHistory に積む(「1つ戻る」用)。
    // 追加・削除で頂点の数が変わったら、まとめた頂点と中間点を作り直す
    function cloneGeoms(gs) { return JSON.parse(JSON.stringify(gs)); }
    function rebuildEditIndex() {
        var groups = buildVertexGroups(previewGeoms);
        groups.forEach(function (g) { var p = toProjectPt(g.x, g.y); g.px = p[0]; g.py = p[1]; });
        vertexGroups = groups;
        midpoints = buildMidpoints(previewGeoms);
    }
    function pushHistory() { editHistory = editHistory.concat([cloneGeoms(previewGeoms)]); }
    function popHistory() {
        var last = editHistory[editHistory.length - 1];
        editHistory = editHistory.slice(0, editHistory.length - 1);
        return last;
    }
    function undoEdit() {
        if (editHistory.length === 0) return;
        previewGeoms = popHistory();
        rebuildEditIndex();
        log("1つ戻す(残り " + editHistory.length + ")");
        updatePreview();
    }
    // 開いたときと形が変わった地物の番号 { 番号: true }
    function changedFeatures() {
        var set = {}, n = 0;
        for (var i = 0; i < previewGeoms.length; i++) {
            if (previewGeoms[i] && origGeoms[i] && buildWkt(previewGeoms[i]) !== buildWkt(origGeoms[i])) { set[i] = true; n++; }
        }
        return n > 0 ? set : null;
    }
    function midProject(m) { return toProjectPt((m.a[0] + m.b[0]) / 2, (m.a[1] + m.b[1]) / 2); }
    function setEditTool(t) {
        editTool = t;
        setVal("editTool", t === "add" ? 1 : t === "delete" ? 2 : 0);
        snapMark = null;
        previewCanvas.requestPaint();
    }
    function setSnapMode(m) {
        snapMode = m;
        setVal("snap", m);
        snapLayerCache = null;
    }

    // 画面の (x, y) の近くにある頂点の番号。無ければ -1。地図の上の入力欄の
    // containmentMask から呼ぶので、頂点(追加では中間点)の近くを押したときだけプラグインが
    // 受け取り、それ以外は QField の地図の操作になる
    function hitVertex(x, y) {
        if (!previewOn || toolMode !== "move" || vertexGroups.length === 0) return -1;
        try {
            var map = screenMapper(mapCanvas.width, mapCanvas.height);
            var pts = vertexGroups.map(function (g) { return map([g.px, g.py]); });
            return nearestIndex(pts, x, y, hitRadius);
        } catch (e) { return -1; }
    }
    function hitMid(x, y) {
        if (!previewOn || toolMode !== "move" || midpoints.length === 0) return -1;
        try {
            var map = screenMapper(mapCanvas.width, mapCanvas.height);
            var pts = midpoints.map(function (m) { return map(midProject(m)); });
            return nearestIndex(pts, x, y, hitRadius);
        } catch (e) { return -1; }
    }
    function hitTarget(x, y) { return editTool === "add" ? hitMid(x, y) : hitVertex(x, y); }
    function groupAt(x, y) {
        for (var i = 0; i < vertexGroups.length; i++) if (vertexGroups[i].x === x && vertexGroups[i].y === y) return i;
        return -1;
    }
    // 中間点に頂点を足し、その頂点の番号を返す
    function addAtMid(mi) {
        var m = midpoints[mi];
        var x = (m.a[0] + m.b[0]) / 2, y = (m.a[1] + m.b[1]) / 2;
        pushHistory();
        insertAtMid(m, x, y);
        rebuildEditIndex();
        log("頂点を追加 " + x + "," + y + "(地物 " + m.segs.length + ")");
        return groupAt(x, y);
    }

    // タップ。追加: 中間点に頂点を足す / 削除: 頂点を消す / 移動: 何もしない
    // (タップを受けるのは、QField の地物のタップや長押しの選択に渡さないため)
    function tapAt(pos) {
        try {
            if (editTool === "add") {
                var mi = hitMid(pos.x, pos.y);
                if (mi >= 0) { addAtMid(mi); updatePreview(); }
            } else if (editTool === "delete") {
                var gi = hitVertex(pos.x, pos.y);
                if (gi < 0) return;
                pushHistory();
                var g = vertexGroups[gi];
                if (!deleteGroup(g)) {
                    popHistory();
                    log("削除できない(頂点が少ない) " + g.x + "," + g.y);
                    mainWindow.displayToast(tl("これ以上頂点を減らせません", "Cannot remove more vertices"));
                    return;
                }
                rebuildEditIndex();
                log("頂点を削除 " + g.x + "," + g.y + "(" + g.refs.length + " 点)");
                updatePreview();
            }
        } catch (e) { log("タップの処理で例外: " + e); }
    }

    function dragStart(press, pos) {
        dragGroup = -1;
        if (editTool === "delete") return;
        try {
            var gi;
            if (editTool === "add") {
                var mi = hitMid(press.x, press.y);
                if (mi < 0) mi = hitMid(pos.x, pos.y);
                if (mi < 0) { log("ドラッグ開始の位置に中間点がない"); return; }
                gi = addAtMid(mi);
                dragStartXY = null;   // 追加は動かさなくても履歴に残す
            } else {
                gi = hitVertex(press.x, press.y);
                if (gi < 0) gi = hitVertex(pos.x, pos.y);
                if (gi < 0) { log("ドラッグ開始の位置に頂点がない"); return; }
                pushHistory();
                dragStartXY = [vertexGroups[gi].x, vertexGroups[gi].y];
            }
            if (gi < 0) { log("足した頂点が見つからない"); return; }
            var g = vertexGroups[gi];
            var s = screenMapper(mapCanvas.width, mapCanvas.height)([g.px, g.py]);
            dragOff = [s[0] - press.x, s[1] - press.y];
            dragUnmap = screenUnmapper(mapCanvas.width, mapCanvas.height);
            dragMoves = 0;
            dragGroup = gi;
            prepareSnap(gi);
            previewCanvas.requestPaint();
        } catch (e) { dragGroup = -1; log("ドラッグ開始で例外: " + e); }
    }
    function dragMove(pos) {
        if (dragGroup < 0 || !dragUnmap) return;
        try {
            var g = vertexGroups[dragGroup];
            var sx = pos.x + dragOff[0], sy = pos.y + dragOff[1];
            var p = null;
            if (snapCand) {
                var hit = findSnap(sx, sy, snapCand.sv, snapCand.ss, snapRadius);
                if (hit && hit.kind === "v") {
                    p = snapCand.pv[hit.i].slice();
                    snapMark = snapCand.sv[hit.i];
                } else if (hit) {
                    var a = snapCand.ps[hit.i], b = snapCand.ss[hit.i];
                    p = [a[0] + hit.t * (a[2] - a[0]), a[1] + hit.t * (a[3] - a[1])];
                    snapMark = [b[0] + hit.t * (b[2] - b[0]), b[1] + hit.t * (b[3] - b[1])];
                } else snapMark = null;
            }
            if (!p) p = dragUnmap(sx, sy);
            var l = toLayerPt(p[0], p[1]);
            moveGroup(g, l[0], l[1]);
            g.px = p[0]; g.py = p[1];
            dragMoves++;
            updatePreview();
        } catch (e) { log("ドラッグ中の例外: " + e); }
    }
    function dragEnd() {
        if (dragGroup < 0) return;
        var g = vertexGroups[dragGroup];
        if (dragStartXY && g && g.x === dragStartXY[0] && g.y === dragStartXY[1]) popHistory();   // 動かさなかった
        else if (g) log("頂点 → " + g.x + "," + g.y + (snapMark ? "(スナップ)" : "") + "(履歴 " + editHistory.length + ")");
        dragGroup = -1;
        snapMark = null;
        snapCand = null;
        rebuildEditIndex();   // スナップで重なった頂点を、次からは一緒に動かす
        updatePreview();
    }

    // ---- スナップ(v2.9) ------------------------------------------
    // ドラッグを始めたときに、スナップ先の頂点と辺(プロジェクトCRS と画面座標)を集める。
    // 選択中の地物は編集中の形を使い、動かす頂点とそのとなりの頂点・つながる辺は除く。
    // ほかの地物は画面内のものだけを読み、表示範囲が同じ間は読み直さない
    function prepareSnap(gi) {
        snapCand = null;
        snapMark = null;
        if (snapMode === 0) return;
        var t0 = Date.now();
        var pv = [], ps = [];
        var lc = loadSnapLayerCands();
        if (lc) { pv = lc.pv.slice(); ps = lc.ps.slice(); }
        var dragged = vertexGroups[gi].refs.map(function (r) { return r.q; });
        previewGeoms.forEach(function (geom) {
            pathsInfo(geom).forEach(function (info) {
                var p = info.path, n = p.length, m = info.closed ? n - 1 : n;
                function dr(k) {
                    if (info.closed) k = ((k % m) + m) % m;
                    else if (k < 0 || k >= n) return false;
                    return dragged.indexOf(p[k]) >= 0 || (info.closed && k === 0 && dragged.indexOf(p[n - 1]) >= 0);
                }
                for (var k = 0; k < m; k++) {
                    if (!dr(k) && !dr(k - 1) && !dr(k + 1)) pv.push(toProjectPt(p[k][0], p[k][1]));
                }
                for (var k2 = 0; k2 + 1 < n; k2++) {
                    if (dr(k2) || dr(k2 + 1)) continue;
                    var a = toProjectPt(p[k2][0], p[k2][1]), b = toProjectPt(p[k2 + 1][0], p[k2 + 1][1]);
                    ps.push([a[0], a[1], b[0], b[1]]);
                }
            });
        });
        var map = screenMapper(mapCanvas.width, mapCanvas.height);
        snapCand = {
            pv: pv, ps: ps,
            sv: pv.map(function (q) { return map(q); }),
            ss: ps.map(function (s) { var a = map([s[0], s[1]]), b = map([s[2], s[3]]); return [a[0], a[1], b[0], b[1]]; })
        };
        var ms0 = Date.now() - t0;
        if (ms0 > 200) log("スナップ先の準備に " + ms0 + "ms(頂点 " + pv.length + " 辺 " + ps.length + ")");
    }
    // 選択中でない地物のスナップ先。1: 表示中のベクタレイヤ、2: 編集中のレイヤ
    function loadSnapLayerCands() {
        var ms = mapCanvas.mapSettings, ext = ms.visibleExtent;
        var key = snapMode + "|" + ext.xMinimum + "|" + ext.yMinimum + "|" + ext.xMaximum + "|" + ext.yMaximum;
        if (snapLayerCache && snapLayerCache.key === key) return snapLayerCache;
        var t0 = Date.now();
        var layers = [];
        if (snapMode === 2) layers = [previewSel.layer];
        else { try { var ls = ms.layers; for (var i = 0; i < ls.length; i++) layers.push(ls[i]); } catch (e) { log("表示レイヤの取得に失敗: " + e); } }
        var selIds = {};
        previewSel.features.forEach(function (f) { selIds[safe(function () { return f.id; })] = true; });
        var pc = ms.destinationCrs, pv = [], ps = [], limit = 20000, full = false;
        for (var li = 0; li < layers.length && !full; li++) {
            var layer = layers[li];
            if (!layer || typeof layer.wkbType !== "function") continue;
            var name = safe(function () { return layer.name; });
            var same = safe(function () { return layer.crs.authid === pc.authid; }) === true;
            var lcrs = layer.crs;
            var it = null, how = "";
            try {
                if (same) { it = LayerUtils.createFeatureIteratorFromRectangle(layer, ext); how = "rect"; }
                else {
                    // CRS が違うレイヤは、画面の四隅をレイヤCRSにして範囲の式で読む(実機未確認)
                    var cs = [[ext.xMinimum, ext.yMinimum], [ext.xMaximum, ext.yMinimum], [ext.xMaximum, ext.yMaximum], [ext.xMinimum, ext.yMaximum]].map(function (c) {
                        var q = GeometryUtils.reprojectPoint(GeometryUtils.point(c[0], c[1]), pc, lcrs); return q.x + " " + q.y;
                    });
                    var wkt = "POLYGON((" + cs.join(",") + "," + cs[0] + "))";
                    it = LayerUtils.createFeatureIteratorFromExpression(layer, "bbox($geometry, geom_from_wkt('" + wkt + "'))");
                    how = "expr";
                }
            } catch (e) { log(name + ": スナップ先の地物を読めない " + e); continue; }
            var nf = 0, nv0 = pv.length;
            try {
                while (it.hasNext()) {
                    var f = it.next();
                    if (layer === previewSel.layer && selIds[f.id]) continue;
                    var g = parseWkt(geomWkt(f));
                    if (!g) continue;
                    nf++;
                    collectPaths(g.body).forEach(function (path) {
                        var pts = path.map(function (q) {
                            if (same) return [q[0], q[1]];
                            var r = GeometryUtils.reprojectPoint(GeometryUtils.point(q[0], q[1]), lcrs, pc); return [r.x, r.y];
                        });
                        for (var k = 0; k < pts.length; k++) {
                            pv.push(pts[k]);
                            if (k + 1 < pts.length) ps.push([pts[k][0], pts[k][1], pts[k + 1][0], pts[k + 1][1]]);
                        }
                    });
                    if (pv.length > limit) { full = true; log("スナップ先が多いので " + limit + " 点で打ち切り"); break; }
                }
            } catch (e2) { log(name + ": スナップ先の読み込み中の例外 " + e2); }
            try { it.close(); } catch (e3) {}
        }
        snapLayerCache = { key: key, pv: pv, ps: ps };
        var ms1 = Date.now() - t0;
        if (ms1 > 200) log("スナップ先の読み込みに " + ms1 + "ms(レイヤ " + layers.length + "、頂点 " + pv.length + ")");
        return snapLayerCache;
    }

    // 間引きの幅(画面の px)を、今の縮尺での地図単位に直す。
    // レイヤCRSとプロジェクトCRSが違うときは単位が合わないことがある(未対応)。
    function thinTolerance() { return pxToMap(Math.round(thinSlider.value)); }
    // 画面の px を今の縮尺での地図単位に直す(間引きの幅、挿入の最小間隔で使う)
    function pxToMap(px) {
        if (!(px > 0)) return 0;
        try {
            var w = mapCanvas.width > 0 ? mapCanvas.width : 100;
            var ms = mapCanvas.mapSettings;
            var a = ms.screenToCoordinate(Qt.point(0, 0)), b = ms.screenToCoordinate(Qt.point(w, 0));
            return px * Math.abs(b.x - a.x) / w;
        } catch (e) { log("px から地図単位への変換に失敗: " + e); return 0; }
    }

    Item {
        id: previewLayer
        parent: plugin.mapCanvas
        anchors.fill: parent
        z: 900
        enabled: false          // 地図の操作はそのまま QField に渡す
        visible: plugin.previewOn
        Canvas {
            id: previewCanvas
            anchors.fill: parent
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                if (!plugin.previewOn) return;
                var map;
                try { map = plugin.screenMapper(width, height); } catch (e) { plugin.log("座標変換に失敗: " + e); return; }
                function draw(paths, color, lw) {
                    ctx.strokeStyle = color; ctx.lineWidth = lw;
                    ctx.lineJoin = "round"; ctx.lineCap = "round";
                    for (var i = 0; i < paths.length; i++) {
                        var r = paths[i];
                        ctx.beginPath();
                        for (var k = 0; k < r.length; k++) {
                            var p = map(r[k]);
                            if (k === 0) ctx.moveTo(p[0], p[1]); else ctx.lineTo(p[0], p[1]);
                        }
                        ctx.stroke();
                    }
                }
                // 白い縁で背景や選択の表示から浮かせる
                draw(plugin.curvePaths, "white", 6);
                draw(plugin.curvePaths, plugin.previewColor, 3);
                // 変更後の頂点
                // 白い縁があると点が詰んだときに線が見えにくかった(v1.9 の実機画面)ので縁なし・小さめ
                if (plugin.toolMode === "move") {
                    // 編集モードはつかみやすいよう、頂点を大きく白い縁付きにする。ドラッグ中の頂点はさらに大きく
                    for (var j = 0; j < plugin.vertexGroups.length; j++) {
                        var g = plugin.vertexGroups[j];
                        var s = map([g.px, g.py]);
                        var h = j === plugin.dragGroup ? 9 : 5;
                        ctx.fillStyle = "white";
                        ctx.fillRect(s[0] - h - 2, s[1] - h - 2, 2 * h + 4, 2 * h + 4);
                        ctx.fillStyle = plugin.editTool === "delete" ? "#e53935" : plugin.previewColor;
                        ctx.fillRect(s[0] - h, s[1] - h, 2 * h, 2 * h);
                    }
                    // 追加: 辺の中間点を白抜きの四角で
                    if (plugin.editTool === "add" && plugin.dragGroup < 0) {
                        ctx.lineWidth = 2;
                        ctx.strokeStyle = plugin.previewColor;
                        ctx.fillStyle = "white";
                        for (var m = 0; m < plugin.midpoints.length; m++) {
                            var c = map(plugin.midProject(plugin.midpoints[m]));
                            ctx.fillRect(c[0] - 5, c[1] - 5, 10, 10);
                            ctx.strokeRect(c[0] - 5, c[1] - 5, 10, 10);
                        }
                    }
                    // スナップしている位置
                    if (plugin.snapMark) {
                        ctx.lineWidth = 3;
                        ctx.strokeStyle = "#ff9500";
                        ctx.beginPath();
                        ctx.arc(plugin.snapMark[0], plugin.snapMark[1], 12, 0, 2 * Math.PI);
                        ctx.stroke();
                    }
                    return;
                }
                ctx.fillStyle = plugin.previewColor;
                for (var i = 0; i < plugin.keptPaths.length; i++) {
                    var r = plugin.keptPaths[i];
                    for (var k = 0; k < r.length; k++) {
                        var p = map(r[k]);
                        ctx.fillRect(p[0] - 2.5, p[1] - 2.5, 5, 5);   // 円より速い四角(v2.4)
                    }
                }
            }
        }
    }

    // 地図が動いたら描き直す
    Connections {
        target: plugin.mapCanvas ? plugin.mapCanvas.mapSettings : null
        ignoreUnknownSignals: true
        function onExtentChanged() { if (plugin.previewOn) previewCanvas.requestPaint(); }
        function onVisibleExtentChanged() { if (plugin.previewOn) previewCanvas.requestPaint(); }
    }

    // 移動モードで頂点をつかむ入力欄(v2.8)。containmentMask で頂点の近くだけを
    // 自分の範囲にするので、頂点から離れたところの操作は下の地図に届く(v2.8 の実機で確認)
    Item {
        id: moveInput
        parent: plugin.mapCanvas
        anchors.fill: parent
        z: 901
        enabled: plugin.previewOn && plugin.toolMode === "move"
        visible: enabled
        containmentMask: QtObject {
            function contains(point: point): bool { return plugin.hitTarget(point.x, point.y) >= 0; }
        }
        // タップ(追加・削除)。押した時点で受け取り、QField の地物のタップや長押しの選択には渡さない(v2.9)
        // 追加ではドラッグ(DragHandler)に引き継げるよう、別の種類のハンドラーへの横取りは認める。
        // 移動では使わない(v2.8 の実機で確かめた動きのまま)
        TapHandler {
            enabled: plugin.editTool !== "move"
            acceptedDevices: PointerDevice.AllDevices
            gesturePolicy: TapHandler.WithinBounds
            grabPermissions: PointerHandler.CanTakeOverFromAnything | PointerHandler.ApprovesTakeOverByHandlersOfDifferentType
            onTapped: function (eventPoint, button) { plugin.tapAt(eventPoint.position); }
        }
        DragHandler {
            id: vertexDrag
            target: null
            enabled: plugin.editTool !== "delete"
            dragThreshold: 0
            acceptedDevices: PointerDevice.AllDevices
            grabPermissions: PointerHandler.CanTakeOverFromAnything
            onActiveChanged: {
                if (active) plugin.dragStart(centroid.pressPosition, centroid.position);
                else plugin.dragEnd();
            }
            onCentroidChanged: { if (active) plugin.dragMove(centroid.position); }
            onCanceled: plugin.log("ドラッグが取り消された")
        }
    }

    // 標準の Slider はつまみが小さく、地図の上で指・ペンが外れやすかった(v1.2 の実機)。
    // 高さを取り、帯のどこを触っても・なぞってもその位置の値になる自作のスライダー(v1.3)。
    // パネルのボタン。標準の Button / ToolButton はペンで押すと見た目は反応するのに
    // clicked が来なかった(v2.1、v2.2 で TapHandler を足しても同じ)。ペンで動いた
    // 自作スライダーと同じく、四角と TapHandler だけで作ったボタンにした(v2.3)。
    component PenButton: Rectangle {
        id: pb
        property string text: ""
        property bool highlighted: false
        property bool flat: false
        property real fontSize: 16
        signal clicked()
        implicitHeight: 44
        implicitWidth: Math.max(flat ? 44 : 72, lbl.implicitWidth + (flat ? 16 : 32))
        radius: height / 2
        readonly property color base: flat ? "transparent" : (highlighted ? Theme.mainColor : "#5a5a5a")
        color: tap.pressed ? (flat ? "#40ffffff" : Qt.darker(base, 1.3)) : base
        Label {
            id: lbl
            anchors.centerIn: parent
            text: pb.text
            color: "white"
            font.pixelSize: pb.fontSize
        }
        TapHandler {
            id: tap
            acceptedDevices: PointerDevice.AllDevices
            gesturePolicy: TapHandler.WithinBounds
            grabPermissions: PointerHandler.CanTakeOverFromAnything
            onTapped: pb.clicked()
        }
    }

    // パネル上部のモードのタブ(v2.9)。PenButton と同じく TapHandler で受け、ペンでも押せる
    component ModeTab: Item {
        id: mt
        property string text: ""
        property bool selected: false
        signal clicked()
        Layout.fillWidth: true
        Layout.fillHeight: true
        Label {
            anchors.centerIn: parent
            text: mt.text
            font.pixelSize: 17
            font.bold: mt.selected
            opacity: !mt.enabled ? 0.25 : mt.selected ? 1 : 0.55
        }
        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            height: 4
            color: Theme.mainColor
            visible: mt.selected
        }
        Rectangle { anchors.fill: parent; color: "#20000000"; visible: mtTap.pressed }
        TapHandler {
            id: mtTap
            acceptedDevices: PointerDevice.AllDevices
            gesturePolicy: TapHandler.WithinBounds
            grabPermissions: PointerHandler.CanTakeOverFromAnything
            onTapped: mt.clicked()
        }
    }

    component BigSlider: Item {
        id: bs
        Layout.preferredHeight: 44
        property real from: 0
        property real to: 100
        property real stepSize: 1
        property real value: 0
        readonly property real knob: 14
        readonly property real ratio: (value - from) / (to - from)
        function setFromX(px) {
            var r = (px - knob) / Math.max(1, width - 2 * knob);
            r = Math.max(0, Math.min(1, r));
            value = Math.round((from + r * (to - from)) / stepSize) * stepSize;
        }
        function step(dir) { value = Math.max(from, Math.min(to, value + dir * stepSize)); }
        Rectangle {
            x: bs.knob; width: bs.width - 2 * bs.knob
            anchors.verticalCenter: parent.verticalCenter
            height: 6; radius: 3; color: "#9e9e9e"
        }
        Rectangle {
            x: bs.knob; width: (bs.width - 2 * bs.knob) * bs.ratio
            anchors.verticalCenter: parent.verticalCenter
            height: 6; radius: 3; color: Theme.mainColor
        }
        Rectangle {
            width: 2 * bs.knob; height: width; radius: width / 2
            x: (bs.width - 2 * bs.knob) * bs.ratio
            anchors.verticalCenter: parent.verticalCenter
            color: "white"; border.color: Theme.mainColor; border.width: 3
        }
        TapHandler {
            acceptedDevices: PointerDevice.AllDevices
            grabPermissions: PointerHandler.CanTakeOverFromAnything
            onTapped: function (ev) { bs.setFromX(ev.position.x); }
        }
        DragHandler {
            target: null
            dragThreshold: 0
            acceptedDevices: PointerDevice.AllDevices
            grabPermissions: PointerHandler.CanTakeOverFromAnything
            onCentroidChanged: { if (active) bs.setFromX(centroid.position.x); }
        }
    }

    // ---- 設定パネル(画面の下。地図は見えたまま操作できる) ----------
    Popup {
        id: settingsPanel
        parent: mainWindow.contentItem
        modal: false
        dim: false
        closePolicy: Popup.NoAutoClose
        width: Math.min(mainWindow.width - 16, 480)
        x: (mainWindow.width - width) / 2
        y: mainWindow.height - height - 16
        padding: 12
        onAboutToShow: {
            roundSlider.value = getVal("roundness", 150);
            thinSlider.value = getVal("thinPx", 3);
            spaceSlider.value = getVal("minSpacePx", 0);
            divSlider.value = getVal("divisions", 8);
            var md = getVal("mode", 0);
            plugin.toolMode = md === 1 ? "thin" : md === 2 ? "move" : "insert";
            var et = getVal("editTool", 0);
            plugin.editTool = et === 1 ? "add" : et === 2 ? "delete" : "move";
            plugin.snapMode = Math.max(0, Math.min(2, getVal("snap", 0)));
        }
        onOpened: { if (!startPreview()) close(); else { dimSelection(); turnOffPenSketch(); } }
        onClosed: { restoreSelection(); stopPreview(); }
        ColumnLayout {
            width: settingsPanel.availableWidth
            spacing: 6
            Label {
                text: tl("頂点調整 v2.9.1", "Vertex Tuner v2.9.1") +
                      (plugin.previewSel ? "  (" + plugin.previewSel.features.length + tl(" 件)", ")") : "")
                font.bold: true
            }
            // モードの切り替え。選んだモードの項目だけを出す。
            // 中の「移動・追加・削除」などのボタンと見分けやすいよう、文字だけのタブにした(v2.9、比較画像の案 A)
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 2; color: "#dddddd" }
                RowLayout {
                    anchors.fill: parent
                    spacing: 0
                    ModeTab { enabled: !plugin.pointSel; text: tl("挿入", "Insert"); selected: plugin.toolMode === "insert"; onClicked: { plugin.toolMode = "insert"; plugin.updatePreview(); } }
                    ModeTab { enabled: !plugin.pointSel; text: tl("間引き", "Thin"); selected: plugin.toolMode === "thin"; onClicked: { plugin.toolMode = "thin"; plugin.updatePreview(); } }
                    ModeTab { text: tl("編集", "Edit"); selected: plugin.toolMode === "move"; onClicked: { plugin.toolMode = "move"; plugin.updatePreview(); } }
                }
            }
            // モードごとの項目。StackLayout は高い方に合わせるので、切り替えてもパネルの大きさが変わらない(v2.5)
            StackLayout {
                Layout.fillWidth: true
                currentIndex: plugin.toolMode === "move" ? 2 : plugin.toolMode === "thin" ? 1 : 0
                ColumnLayout {
                    spacing: 6
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: tl("丸み ", "Roundness ") + Math.round(roundSlider.value) + "%"; Layout.preferredWidth: 100 }
                        PenButton { text: "−"; flat: true; fontSize: 22; onClicked: roundSlider.step(-1) }
                        BigSlider {
                            id: roundSlider
                            Layout.fillWidth: true
                            from: 0; to: 200; stepSize: 10; value: 150
                            onValueChanged: plugin.updatePreview()
                        }
                        PenButton { text: "+"; flat: true; fontSize: 22; onClicked: roundSlider.step(1) }
                    }
                    // 足す点どうしの最小間隔(画面の px)。0 = 使わない。元の頂点は減らさない(v2.6)
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: tl("最小間隔 ", "Min gap ") + Math.round(spaceSlider.value) + "px"; Layout.preferredWidth: 100 }
                        PenButton { text: "−"; flat: true; fontSize: 22; onClicked: spaceSlider.step(-1) }
                        BigSlider {
                            id: spaceSlider
                            Layout.fillWidth: true
                            from: 0; to: 40; stepSize: 2; value: 0
                            onValueChanged: plugin.updatePreview()
                        }
                        PenButton { text: "+"; flat: true; fontSize: 22; onClicked: spaceSlider.step(1) }
                    }
                    // 1区間の分割数。ほかの項目とそろえてスライダーにした(v2.8)
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: tl("分割数 ", "Divisions ") + Math.round(divSlider.value); Layout.preferredWidth: 100 }
                        PenButton { text: "−"; flat: true; fontSize: 22; onClicked: divSlider.step(-1) }
                        BigSlider {
                            id: divSlider
                            Layout.fillWidth: true
                            from: 2; to: 32; stepSize: 1; value: 8
                            onValueChanged: plugin.updatePreview()
                        }
                        PenButton { text: "+"; flat: true; fontSize: 22; onClicked: divSlider.step(1) }
                    }
                }
                ColumnLayout {
                    spacing: 6
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: tl("間引き ", "Thin ") + Math.round(thinSlider.value) + "px"; Layout.preferredWidth: 100 }
                        PenButton { text: "−"; flat: true; fontSize: 22; onClicked: thinSlider.step(-1) }
                        BigSlider {
                            id: thinSlider
                            Layout.fillWidth: true
                            from: 0; to: 20; stepSize: 1; value: 3
                            onValueChanged: plugin.updatePreview()
                        }
                        PenButton { text: "+"; flat: true; fontSize: 22; onClicked: thinSlider.step(1) }
                    }
                    Label {
                        text: tl("線からこの幅(画面上)以内の頂点を省く。始点と終点は残る。0 = 元の形と頂点を見るだけ",
                                 "Removes vertices within this distance (on screen) of the line. The ends are kept. 0 = just view the original shape and vertices")
                        font.pixelSize: 12; opacity: 0.7
                        Layout.fillWidth: true; wrapMode: Text.WordWrap
                    }
                    Item { Layout.fillHeight: true }
                }
                // 編集(v2.8 移動、v2.9 追加・削除・スナップ)
                ColumnLayout {
                    spacing: 6
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        PenButton { Layout.fillWidth: true; text: tl("移動", "Move"); highlighted: plugin.editTool === "move"; onClicked: plugin.setEditTool("move") }
                        PenButton { Layout.fillWidth: true; enabled: !plugin.pointSel; opacity: enabled ? 1 : 0.4; text: tl("追加", "Add"); highlighted: plugin.editTool === "add"; onClicked: plugin.setEditTool("add") }
                        PenButton { Layout.fillWidth: true; enabled: !plugin.pointSel; opacity: enabled ? 1 : 0.4; text: tl("削除", "Delete"); highlighted: plugin.editTool === "delete"; onClicked: plugin.setEditTool("delete") }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Label { text: tl("スナップ", "Snap"); Layout.preferredWidth: 70 }
                        PenButton { Layout.fillWidth: true; fontSize: 14; text: tl("なし", "Off"); highlighted: plugin.snapMode === 0; onClicked: plugin.setSnapMode(0) }
                        PenButton { Layout.fillWidth: true; fontSize: 14; text: tl("表示レイヤ", "Visible"); highlighted: plugin.snapMode === 1; onClicked: plugin.setSnapMode(1) }
                        PenButton { Layout.fillWidth: true; fontSize: 14; text: tl("同一レイヤ", "Same layer"); highlighted: plugin.snapMode === 2; onClicked: plugin.setSnapMode(2) }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Label {
                            text: plugin.editTool === "add" ? tl("中間点をタップかドラッグ", "Tap or drag a midpoint")
                                : plugin.editTool === "delete" ? tl("頂点をタップ", "Tap a vertex")
                                : tl("頂点をドラッグ", "Drag a vertex")
                            font.pixelSize: 12; opacity: 0.7
                            Layout.fillWidth: true; wrapMode: Text.WordWrap
                        }
                        PenButton {
                            text: tl("↶ 1つ戻る", "↶ Undo")
                            enabled: plugin.editHistory.length > 0
                            opacity: enabled ? 1 : 0.4
                            onClicked: plugin.undoEdit()
                        }
                    }
                    Item { Layout.fillHeight: true }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                PenButton { text: tl("ログ", "Log"); onClicked: logDialog.open() }
                Item { Layout.fillWidth: true }
                PenButton { text: tl("キャンセル", "Cancel"); onClicked: settingsPanel.close() }
                PenButton {
                    text: tl("実行", "Run")
                    highlighted: true
                    onClicked: {
                        setVal("roundness", Math.round(roundSlider.value));
                        setVal("divisions", Math.round(divSlider.value));
                        setVal("thinPx", Math.round(thinSlider.value));
                        // ポイントで「編集」に固定したときは、ライン・ポリゴン用に覚えたモードを変えない
                        if (!plugin.pointSel) setVal("mode", plugin.toolMode === "thin" ? 1 : plugin.toolMode === "move" ? 2 : 0);
                        var sel = plugin.previewSel;
                        var mode = plugin.toolMode;
                        var movedSet = plugin.changedFeatures();
                        if (mode === "move" && !movedSet) {
                            mainWindow.displayToast(tl("頂点を変更していません", "No vertex has been changed"));
                            return;
                        }
                        // 閉じると previewGeoms が空になるので先に取っておく
                        var geoms = movedSet ? plugin.previewGeoms : null;
                        setVal("minSpacePx", Math.round(spaceSlider.value));
                        var tol = mode === "thin" ? plugin.thinTolerance() : 0;
                        var minSp = mode === "thin" ? 0 : plugin.pxToMap(Math.round(spaceSlider.value));
                        settingsPanel.close();
                        run(mode, Math.round(roundSlider.value), Math.round(divSlider.value), sel, tol, minSp, geoms, movedSet);
                    }
                }
            }
        }
    }

    Dialog {
        id: logDialog
        parent: mainWindow.contentItem
        modal: true
        width: mainWindow.width - 32
        height: mainWindow.height - 64
        x: 16; y: 32
        title: tl("ログ", "Log")
        onAboutToShow: logArea.text = logLines.join("\n")
        ColumnLayout {
            anchors.fill: parent
            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                TextArea { id: logArea; readOnly: true; selectByMouse: true; wrapMode: TextEdit.WrapAnywhere; font.pixelSize: 11 }
            }
            RowLayout {
                PenButton { text: tl("全てコピー", "Copy all"); onClicked: { logArea.selectAll(); logArea.copy(); mainWindow.displayToast(tl("コピーしました", "Copied")); } }
                PenButton { text: tl("消去", "Clear"); onClicked: { logLines = []; logArea.text = ""; } }
                Item { Layout.fillWidth: true }
                PenButton { text: tl("閉じる", "Close"); onClicked: logDialog.close() }
            }
        }
    }

    // プラグインが読み直されるときも、選択の色を戻しておく
    Component.onDestruction: restoreSelection()

    Component.onCompleted: {
        refreshLang();
        initStore();
        iface.addItemToPluginsToolbar(tunerButton);
        log("読み込み完了 v2.9.1");
    }
}
