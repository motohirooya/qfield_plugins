// ============================================================
// 名称: Bezier Interpolate (ベジェ内挿) (デバッグ版)
// Author: motohirooya
// Version: 0.1-debug
// 対象: QField (iOS 最新版で確認予定。実機未確認)
//
// 概要:
//   QField で選択中のライン・ポリゴンを、すべての頂点を通る
//   ベジェ曲線(求心 Catmull-Rom を三次ベジェに変換)に置き換える。
//   QGIS 標準のスムージング(Chaikin)と違い、元の頂点は動かさず、
//   頂点の間に曲線上の点を足すだけ。張力で丸みを調整できる。
//
// 使い方:
//   1. QField の 設定 → プラグイン →「URLからプラグインをインストール」で
//      bezier-interpolate.zip の URL を入れる
//   2. 地物をタップして選択(複数は長押しで複数選択。同じレイヤの地物だけ)
//   3. ツールバーのベジェボタンを押し、張力と分割数を決めて「実行」
//   4. ボタン長押し、またはダイアログの「ログ」でデバッグログを開く
//
// 前提:
//   ライン / ポリゴンレイヤ(Multi・Z・M 可)。編集可能であること。
//   Z と M は頂点の間を直線的に補間する。
//
// 履歴:
//   2026-12-11 v0.1 (デバッグ版) 新規作成
//
// 注意:
//   - 同じ地物に 2 回かけると、足した点も頂点として扱うため点が増える
//   - 選択の取得と地物の書き換え方法は実機未確認。複数の方法を順に試し、
//     どれが効いたかをログに出す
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
        try { iface.logMessage("[Bezier] " + msg); } catch (e) {}
    }
    function safe(fn) { try { var v = fn(); return v === undefined ? "undefined" : v; } catch (e) { return "n/a(" + e + ")"; } }
    // 知らないオブジェクトのメンバー名を正規表現で絞って列挙する
    function keysOf(obj, re) {
        var out = [];
        try { for (var k in obj) { if (!re || re.test(k)) out.push(k); } } catch (e) { return "n/a(" + e + ")"; }
        return out.join(",");
    }

    // ---- 設定の保存 ----------------------------------------------
    property var store: null
    function initStore() {
        try {
            store = Qt.createQmlObject("import QtQuick\nimport QtCore\nSettings { category: \"BezierInterpolate\" }", plugin);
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
        if (!m[2] && t && /^(LINESTRING|MULTILINESTRING|POLYGON|MULTIPOLYGON)$/.test(t[1])) { type = t[1]; dims = t[2]; }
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
        var depth = { LINESTRING: 0, POLYGON: 1, MULTILINESTRING: 1, MULTIPOLYGON: 2 }[g.type];
        return g.type + (g.dims ? " " + g.dims : "") + " " + nest(g.body, depth);
    }

    function samePt(a, b) { return a[0] === b[0] && a[1] === b[1]; }

    // 頂点を通る三次ベジェ曲線の点列を返す。
    //   pts: 座標配列の配列(3 次元目以降は直線補間)
    //   closed: 閉じた輪か(最後の点は最初の点と同じ前提)
    //   tension: 0 = 求心 Catmull-Rom、1 = 元の折れ線と同じ
    //   n: 1 区間あたりの分割数
    // 元の頂点は計算せずにそのまま入れるので、位置は変わらない。
    function smoothPath(pts, closed, tension, n) {
        var p = [];
        for (var i = 0; i < pts.length; i++) {
            if (p.length === 0 || !samePt(p[p.length - 1], pts[i])) p.push(pts[i].slice());
        }
        if (closed && p.length > 1 && samePt(p[0], p[p.length - 1])) p.pop();
        var L = p.length;
        if (L < 3 || tension >= 1) return pts.map(function (q) { return q.slice(); });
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
        var s = 1 - tension;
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
            for (var k = 1; k < n; k++) {
                var t = k / n, u = 1 - t;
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

    // ジオメトリ全体を曲線化する。対象外の型なら null
    function smoothWkt(wkt, tension, n) {
        var g = parseWkt(wkt);
        if (!g) return null;
        function isClosed(r) { return r.length > 3 && samePt(r[0], r[r.length - 1]); }
        if (g.type === "LINESTRING") {
            g.body = smoothPath(g.body, isClosed(g.body), tension, n);
        } else if (g.type === "MULTILINESTRING") {
            g.body = g.body.map(function (r) { return smoothPath(r, isClosed(r), tension, n); });
        } else if (g.type === "POLYGON") {
            g.body = g.body.map(function (r) { return smoothPath(r, true, tension, n); });
        } else if (g.type === "MULTIPOLYGON") {
            g.body = g.body.map(function (poly) { return poly.map(function (r) { return smoothPath(r, true, tension, n); }); });
        } else {
            return null;
        }
        return buildWkt(g);
    }

    function countVertices(wkt) {
        var m = String(wkt).match(/-?[\d.eE+-]+(\s+-?[\d.eE+-]+)+/g);
        return m ? m.length : 0;
    }
    // ============================================================
    // END-PURE
    // ============================================================

    // ---- 選択中の地物を取る --------------------------------------
    // QField の選択の持ち方は実機で未確認。候補を順に試し、ログに残す。
    function getSelection() {
        var ff = null;
        try { ff = iface.findItemByObjectName("featureForm"); } catch (e) { log("featureForm 取得失敗: " + e); }
        if (!ff) { log("featureForm が見つからない"); return null; }
        log("featureForm.state=" + safe(function () { return ff.state; }) +
            " multiSelection=" + safe(function () { return ff.multiSelection; }));
        log("featureForm keys: " + keysOf(ff, /select|focus|feature|layer|model/i));
        var model = null, sel = null;
        try { model = ff.model; } catch (e1) {}
        try { sel = ff.selection; } catch (e2) {}
        if (model) log("model keys: " + keysOf(model, /select|feature|layer|count/i));
        if (sel) log("selection keys: " + keysOf(sel, /select|focus|feature|layer|model/i));

        // 候補 1: 複数選択の selectedFeatures / selectedLayer
        try {
            if (model && model.selectedCount > 0 && model.selectedFeatures) {
                var lyr = model.selectedLayer;
                var list = [];
                for (var i = 0; i < model.selectedFeatures.length; i++) list.push(model.selectedFeatures[i]);
                log("候補1 model.selectedFeatures: " + list.length + " 件 layer=" + safe(function () { return lyr.name; }));
                if (lyr && list.length > 0) return { layer: lyr, features: list, how: "model.selectedFeatures" };
            } else {
                log("候補1 selectedCount=" + safe(function () { return model.selectedCount; }));
            }
        } catch (e3) { log("候補1 例外: " + e3); }

        // 候補 2: 開いている 1 件 (focusedFeature / focusedLayer)
        try {
            if (sel && sel.focusedLayer && sel.focusedFeature) {
                log("候補2 selection.focusedFeature id=" + safe(function () { return sel.focusedFeature.id; }) +
                    " layer=" + safe(function () { return sel.focusedLayer.name; }));
                return { layer: sel.focusedLayer, features: [sel.focusedFeature], how: "selection.focusedFeature" };
            } else {
                log("候補2 focusedLayer=" + safe(function () { return sel.focusedLayer; }) +
                    " focusedItem=" + safe(function () { return sel.focusedItem; }));
            }
        } catch (e4) { log("候補2 例外: " + e4); }
        return null;
    }

    function geomWkt(f) {
        try { return f.geometry.asWkt(); } catch (e) {}
        try { return GeometryUtils.geometryToWkt ? GeometryUtils.geometryToWkt(f.geometry) : ""; } catch (e2) {}
        return "";
    }

    // ---- 地物のジオメトリを書き換える ----------------------------
    // 書き換え方法は実機未確認。A→B→C の順に試し、書き戻した結果を
    // 読み直して確かめる。D(作り直し)は地物 ID が変わるので最後の手段。
    function readBack(layer, fid) {
        try { var g = layer.getFeature(fid); return geomWkt(g); } catch (e) { return "n/a(" + e + ")"; }
    }
    function replaceGeometry(layer, feature, newWkt) {
        var fid = feature.id;
        var geom = GeometryUtils.createGeometryFromWkt(newWkt);
        var want = countVertices(newWkt);
        function ok(label) {
            var back = readBack(layer, fid);
            var nv = countVertices(back);
            log("  " + label + " 読み直し頂点数=" + nv + " (期待 " + want + ")");
            return nv === want;
        }
        // A: changeGeometry
        try {
            if (typeof layer.changeGeometry === "function") {
                var ra = layer.changeGeometry(fid, geom);
                log("  A changeGeometry 戻り値=" + ra);
                if (ok("A")) return "A";
            } else log("  A changeGeometry は関数ではない");
        } catch (e1) { log("  A 例外: " + e1); }
        // B: feature.geometry を差し替えて updateFeature
        try {
            if (typeof layer.updateFeature === "function") {
                var f2 = feature;
                f2.geometry = geom;
                var rb = layer.updateFeature(f2);
                log("  B updateFeature 戻り値=" + rb);
                if (ok("B")) return "B";
            } else log("  B updateFeature は関数ではない");
        } catch (e2) { log("  B 例外: " + e2); }
        // C: FeatureModel で保存
        try {
            var fm = Qt.createQmlObject("import QtQuick\nimport org.qfield\nFeatureModel {}", plugin);
            fm.currentLayer = layer;
            fm.feature = feature;
            log("  C FeatureModel keys: " + keysOf(fm, /geom|save|apply|feature/i));
            var f3 = fm.feature;
            f3.geometry = geom;
            fm.feature = f3;
            var rc = fm.save();
            log("  C save 戻り値=" + rc);
            fm.destroy();
            if (ok("C")) return "C";
        } catch (e3) { log("  C 例外: " + e3); }
        // D: 属性を写した新しい地物を足して元を消す(ID が変わる)
        try {
            if (typeof layer.deleteFeature !== "function") { log("  D deleteFeature は関数ではない"); return ""; }
            var nf = FeatureUtils.createFeature(layer, geom);
            var names = feature.fields.names;
            for (var i = 0; i < names.length; i++) {
                if (/^(fid|ogc_fid)$/i.test(names[i])) continue;   // 主キーは写さない
                try { nf.setAttribute(nf.fields.names.indexOf(names[i]), feature.attribute(names[i])); } catch (ea) {}
            }
            var addOk = LayerUtils.addFeature(layer, nf);
            var delOk = layer.deleteFeature(fid);
            log("  D addFeature=" + addOk + " deleteFeature=" + delOk);
            if (addOk && delOk) return "D";
        } catch (e4) { log("  D 例外: " + e4); }
        return "";
    }

    function run(tension, n, dryRun) {
        var s = getSelection();
        if (!s || !s.layer || s.features.length === 0) {
            mainWindow.displayToast(tl("ラインかポリゴンを選択してください", "Select a line or polygon first"));
            return;
        }
        var layer = s.layer;
        log("実行: 張力=" + tension + " 分割=" + n + " 試算のみ=" + dryRun + " 取得方法=" + s.how);
        log("layer=" + safe(function () { return layer.name; }) +
            " wkbType=" + safe(function () { return layer.wkbType(); }) +
            " geometryType=" + safe(function () { return layer.geometryType(); }) +
            " layerCRS=" + safe(function () { return layer.crs.authid; }) +
            " projectCRS=" + safe(function () { return qgisProject.crs.authid; }));
        log("layer keys: " + keysOf(layer, /geom|feature|edit|commit/i));

        if (!dryRun) {
            var started = safe(function () { return layer.startEditing(); });
            log("startEditing=" + started);
        }
        var done = 0, skipped = 0, how = {};
        for (var i = 0; i < s.features.length; i++) {
            var f = s.features[i];
            try {
                var wkt = geomWkt(f);
                log("[" + i + "] id=" + safe(function () { return f.id; }) + " 元WKT(先頭)=" + String(wkt).substring(0, 160));
                var nw = smoothWkt(wkt, tension, n);
                if (!nw) { skipped++; log("  対象外の型なので飛ばす"); continue; }
                log("  頂点数 " + countVertices(wkt) + " → " + countVertices(nw) + " 新WKT(先頭)=" + nw.substring(0, 160));
                if (dryRun) { done++; continue; }
                var r = replaceGeometry(layer, f, nw);
                if (r) { done++; how[r] = (how[r] || 0) + 1; } else { skipped++; log("  書き換え失敗"); }
            } catch (e) { skipped++; log("  例外: " + e); }
        }
        if (!dryRun) {
            var c = safe(function () { return layer.commitChanges(); });
            log("commitChanges=" + c);
            if (c !== true) {
                log("commitErrors=" + safe(function () { return layer.commitErrors(); }));
                safe(function () { return layer.rollBack(); });
            }
            safe(function () { layer.triggerRepaint(); return true; });
        }
        log("結果: 成功 " + done + " / 飛ばし " + skipped + " 方法=" + JSON.stringify(how));
        mainWindow.displayToast(tl((dryRun ? "試算 " : "曲線化 ") + done + " 件" + (skipped ? "(失敗 " + skipped + ")" : ""),
                                   (dryRun ? "Tested " : "Smoothed ") + done + (skipped ? " (failed " + skipped + ")" : "")));
    }

    // ---- 画面 ----------------------------------------------------
    QfToolButton {
        id: bezierButton
        iconSource: Qt.resolvedUrl("icon.svg")
        iconColor: "white"
        bgcolor: Theme.darkGray
        round: true
        onClicked: { refreshLang(); settingsDialog.open(); }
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

    Dialog {
        id: settingsDialog
        parent: mainWindow.contentItem
        modal: true
        width: Math.min(mainWindow.width - 32, 420)
        x: (mainWindow.width - width) / 2
        y: Math.max(16, (mainWindow.height - height) / 3)
        title: tl("ベジェ内挿 (デバッグ版)", "Bezier interpolate (debug)")
        onAboutToShow: {
            tensionSlider.value = getVal("tension", 0);
            divSpin.value = getVal("divisions", 8);
        }
        ColumnLayout {
            anchors.fill: parent
            spacing: 8
            Label {
                text: tl("張力: ", "Tension: ") + tensionSlider.value.toFixed(2)
            }
            Slider {
                id: tensionSlider
                Layout.fillWidth: true
                from: 0; to: 1; stepSize: 0.05
            }
            Label {
                text: tl("0 = なめらか / 1 = 元の折れ線", "0 = smooth / 1 = original polyline")
                font.pixelSize: 12; opacity: 0.7
                Layout.fillWidth: true; wrapMode: Text.WordWrap
            }
            RowLayout {
                Label { text: tl("1区間の分割数", "Divisions per segment"); Layout.fillWidth: true }
                SpinBox { id: divSpin; from: 2; to: 32; editable: false }
            }
            CheckBox { id: dryRunBox; text: tl("試算のみ", "Test only"); checked: false }
            Label {
                text: tl("保存せずに計算結果だけをログに出す", "Write results to the log without saving")
                font.pixelSize: 12; opacity: 0.7
                Layout.fillWidth: true; wrapMode: Text.WordWrap
            }
            RowLayout {
                Layout.fillWidth: true
                Button { text: tl("ログ", "Log"); onClicked: logDialog.open() }
                Item { Layout.fillWidth: true }
                Button { text: tl("キャンセル", "Cancel"); onClicked: settingsDialog.close() }
                Button {
                    text: tl("実行", "Run")
                    highlighted: true
                    onClicked: {
                        setVal("tension", tensionSlider.value);
                        setVal("divisions", divSpin.value);
                        settingsDialog.close();
                        run(tensionSlider.value, divSpin.value, dryRunBox.checked);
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
        title: tl("デバッグログ", "Debug log")
        onAboutToShow: logArea.text = logLines.join("\n")
        ColumnLayout {
            anchors.fill: parent
            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                TextArea { id: logArea; readOnly: true; selectByMouse: true; wrapMode: TextEdit.WrapAnywhere; font.pixelSize: 11 }
            }
            RowLayout {
                Button { text: tl("全てコピー", "Copy all"); onClicked: { logArea.selectAll(); logArea.copy(); mainWindow.displayToast(tl("コピーしました", "Copied")); } }
                Button { text: tl("消去", "Clear"); onClicked: { logLines = []; logArea.text = ""; } }
                Item { Layout.fillWidth: true }
                Button { text: tl("閉じる", "Close"); onClicked: logDialog.close() }
            }
        }
    }

    Component.onCompleted: {
        refreshLang();
        initStore();
        iface.addItemToPluginsToolbar(bezierButton);
        log("読み込み完了 v0.1-debug");
    }
}
