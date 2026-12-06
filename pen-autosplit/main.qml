// ============================================================
// 名称: ペン自動確定 (Pen Auto Split)
// Author: motohirooya
// License: MIT
// Version: 0.4 (デバッグ版・設定保存テスト)
// 対象: QField (iOS App Store 最新版で確認予定。実機未確認)
//
// 概要:
//   タッチペンで地図上に手書きした線を、ペンを離した瞬間に自動で LINE 地物として
//   保存する。属性フォームは開かない。ペンを置くたびに新しい地物になるので、
//   離して書き直しても前の線の終点と次の線の始点はつながらない。
//
// 使い方:
//   1. QField の 設定 → プラグイン →「URLからプラグインをインストール」で
//      このプラグインの zip の URL を入れてインストールし、有効にする
//   2. プロジェクトを開き、ツールバーのペンボタンを長押しして設定を開き、
//      出力先レイヤを選ぶ
//   3. ペンボタンをタップしてペンモードをオンにし、ペンで線を書く
//      (指では従来どおり地図を動かせる。ペンが認識されない場合は設定で
//       「指でも描く」をオンにする。このときは地図を指で動かせない)
//   4. もう一度タップするとオフ
//
// 前提:
//   - 出力先は LineString / MultiLineString のレイヤ(Z/M付きは 0 を補う)
//   - 属性は入力しないので、NOT NULL などの制約は既定値で満たしておくこと
//   - 座標はプロジェクトCRSで取得する。レイヤCRSが違う場合は変換を試み、
//     結果をデバッグログに出す
//
// 履歴:
//   2026-12-06 v0.4 設定を保存できるかのテストを追加(デバッグログ画面のボタンと起動時のログ。線の描画は変更なし)
//   2026-12-06 v0.3 ペンを離した瞬間に確定する方式に変更(待ち時間の設定とタイマーを廃止)
//   2026-12-06 v0.2 設定のレイヤ一覧が空になる不具合を修正(mapSettings.layers を使用)。
//                   QFieldで使えない featureCount の件数ログを削除
//   2026-12-06 v0.1 MITライセンスを明記(動作の変更なし)
//   2026-12-06 v0.1 新規作成(デバッグログ付き)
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
  property var mapCanvas: iface.mapCanvas()

  // ---- 設定 ----
  property bool penMode: false
  property bool acceptAllDevices: false   // true: 指でも描く
  property string targetLayerName: ""     // "" = QFieldで選択中のレイヤ
  property real minPixelStep: 2           // これより短い移動は頂点にしない(px)

  // ---- 作業中の線 ----
  // 各要素: { x, y (プロジェクトCRS), pt (QgsPoint), sx, sy (画面座標) }
  property var pendingVertices: []

  // ---- デバッグログ ----
  property var logLines: []

  // ログを1行追加する。末尾 400 行だけ保持し、QField のログにも出す。
  function log(msg) {
    var d = new Date();
    var ts = ("0" + d.getHours()).slice(-2) + ":" + ("0" + d.getMinutes()).slice(-2) + ":" +
             ("0" + d.getSeconds()).slice(-2) + "." + ("00" + d.getMilliseconds()).slice(-3);
    var line = ts + " " + msg;
    logLines.push(line);
    if (logLines.length > 400) logLines.splice(0, logLines.length - 400);
    try { iface.logMessage("[PenAutoSplit] " + msg); } catch (e) {}
  }

  function toast(msg) {
    try { mainWindow.displayToast(msg); } catch (e) { log("toast失敗: " + e); }
  }

  // ---- 設定の保存テスト ----
  // QField で設定を保存できる方式を調べる。QtCore → Qt.labs.settings の順に試し、
  // 使えたほうを store に入れる(import が使えないと例外になるので createQmlObject で試す)。
  property var store: null

  function initStore() {
    var srcs = [
      ["QtCore", "import QtQuick\nimport QtCore\nSettings { category: \"PenAutoSplit\" }"],
      ["Qt.labs.settings", "import QtQuick\nimport Qt.labs.settings 1.0\nSettings { category: \"PenAutoSplit\" }"]
    ];
    for (var i = 0; i < srcs.length; i++) {
      try {
        var o = Qt.createQmlObject(srcs[i][1], plugin, "store" + i);
        if (o) { store = o; log("設定の保存: " + srcs[i][0] + " を使用"); return; }
      } catch (e) { log("設定の保存: " + srcs[i][0] + " は使えない: " + e); }
    }
    log("設定の保存: 使える方式が見つからない");
  }

  function storeSave() {
    if (!store) { log("保存できない(方式なし)"); toast("設定を保存する仕組みが使えません"); return; }
    var v = Qt.formatDateTime(new Date(), "yyyy-MM-dd HH:mm:ss");
    try { store.setValue("testValue", v); log("テスト値を保存: " + v); }
    catch (e) { log("setValue 例外: " + e); return; }
    try { store.sync(); log("sync 完了"); } catch (e2) { log("sync 例外(無視): " + e2); }
    toast("テスト値を保存: " + v);
  }

  function storeLoad() {
    if (!store) return "(方式なし)";
    try { return String(store.value("testValue", "(未保存)")); }
    catch (e) { return "(value 例外: " + e + ")"; }
  }

  // 値を安全に文字列化する。取得できなければ "n/a"。
  function safe(fn) {
    try { var v = fn(); return (v === undefined || v === null) ? "n/a" : String(v); }
    catch (e) { return "n/a (" + e + ")"; }
  }

  // ---- WKB 型の判定 ----
  // 25D フラグ(0x80000000)を外し、千の位を除いた基本型を返す(2=LineString, 5=MultiLineString)。
  function wkbBase(t) {
    var n = Number(t);
    if (n >= 0x80000000) n -= 0x80000000;
    return n % 1000;
  }
  function wkbHasZ(t) {
    var n = Number(t);
    if (n >= 0x80000000) return true;
    return (n >= 1000 && n < 2000) || n >= 3000;
  }
  function wkbHasM(t) {
    var n = Number(t);
    if (n >= 0x80000000) return false;
    return n >= 2000;
  }

  // 頂点配列 [{x,y}] とレイヤの wkbType から WKT を作る。
  // Multi のレイヤには MULTILINESTRING、Z/M 付きには 0 を補う。
  // (Z/M やMultiが合わないと addFeature が成功を返しても入らない例があったため)
  function buildWkt(verts, t) {
    var z = wkbHasZ(t), m = wkbHasM(t), multi = (wkbBase(t) === 5);
    var parts = [];
    for (var i = 0; i < verts.length; i++) {
      var s = verts[i].x + " " + verts[i].y;
      if (z) s += " 0";
      if (m) s += " 0";
      parts.push(s);
    }
    var tag = "";
    if (z && m) tag = " ZM"; else if (z) tag = " Z"; else if (m) tag = " M";
    var body = "(" + parts.join(", ") + ")";
    return multi ? ("MULTILINESTRING" + tag + " (" + body + ")") : ("LINESTRING" + tag + " " + body);
  }

  // ---- 出力先レイヤ ----
  // 設定が空なら QField で選択中のレイヤ、そうでなければ名前で探す。
  function resolveLayer() {
    if (targetLayerName === "") {
      try {
        var db = iface.findItemByObjectName("dashBoard");
        if (db && db.activeLayer) return db.activeLayer;
        log("選択中レイヤを取得できません (dashBoard=" + (db ? "あり" : "なし") + ")");
      } catch (e) { log("選択中レイヤ取得で例外: " + e); }
      return null;
    }
    try {
      var ls = qgisProject.mapLayersByName(targetLayerName);
      if (ls && ls.length > 0) return ls[0];
    } catch (e2) { log("mapLayersByName 例外: " + e2); }
    return null;
  }

  // 地図に表示中の線レイヤ名の一覧。
  // (qgisProject.mapLayers() は QField では関数として使えなかったため、mapSettings.layers を使う)
  function lineLayerNames() {
    var names = [];
    try {
      var ls = mapCanvas.mapSettings.layers;
      for (var i = 0; i < ls.length; i++) {
        try {
          var b = wkbBase(ls[i].wkbType());
          if (b === 2 || b === 5) names.push(ls[i].name);
        } catch (e) {}
      }
      log("表示中レイヤ数=" + ls.length + " / 線レイヤ=" + names.length);
    } catch (e2) { log("mapSettings.layers 例外: " + e2); }
    names.sort();
    return names;
  }

  function layerInfo(layer) {
    if (!layer) return "レイヤ: なし";
    return "レイヤ: " + safe(function() { return layer.name; }) +
           " / wkbType=" + safe(function() { return layer.wkbType(); }) +
           " / レイヤCRS=" + safe(function() { return layer.crs.authid; });
  }

  function envInfo() {
    log("--- 環境 ---");
    log("OS=" + Qt.platform.os + " / 地図サイズ=" + safe(function() { return mapCanvas.width + "x" + mapCanvas.height; }));
    log("プロジェクトCRS=" + safe(function() { return mapCanvas.mapSettings.destinationCrs.authid; }));
    log("地図中心=" + safe(function() { var c = mapCanvas.mapSettings.center; return c.x + ", " + c.y; }));
    log("出力先設定=" + (targetLayerName === "" ? "(選択中のレイヤ)" : targetLayerName));
    log(layerInfo(resolveLayer()));
    log("指でも描く=" + acceptAllDevices);
  }

  // ---- 座標変換 ----
  function toScreen(v) {
    try {
      var p = mapCanvas.mapSettings.coordinateToScreen(v.pt);
      if (p && !isNaN(p.x)) return p;
    } catch (e) {}
    return Qt.point(v.sx, v.sy);
  }

  // ---- ストローク処理 ----
  function addVertex(pos, force) {
    var n = pendingVertices.length;
    if (!force && n > 0) {
      var last = pendingVertices[n - 1];
      var dx = pos.x - last.sx, dy = pos.y - last.sy;
      if (dx * dx + dy * dy < minPixelStep * minPixelStep) return;
    }
    var pt = null;
    try { pt = mapCanvas.mapSettings.screenToCoordinate(Qt.point(pos.x, pos.y)); }
    catch (e) { log("screenToCoordinate 例外: " + e); return; }
    if (!pt) { log("screenToCoordinate が空"); return; }
    pendingVertices.push({ x: pt.x, y: pt.y, pt: pt, sx: pos.x, sy: pos.y });
    previewCanvas.requestPaint();
  }

  function strokeStart(pos) {
    log("ペン接地 (" + Math.round(pos.x) + ", " + Math.round(pos.y) + ") → 新しい線");
    addVertex(pos, true);
    if (pendingVertices.length === 1) {
      var v = pendingVertices[0];
      log("最初の頂点 画面=(" + Math.round(v.sx) + ", " + Math.round(v.sy) + ") 地図=(" + v.x + ", " + v.y + ")");
    }
  }

  function strokeMove(pos) { addVertex(pos, false); }

  function strokeEnd() {
    log("ペン離す 頂点数=" + pendingVertices.length + " → 確定");
    commitPending();
  }

  // 1本分の線を地物として保存する(ペンを離した瞬間に呼ぶ)。属性フォームは開かない。
  function commitPending() {
    var verts = pendingVertices;
    pendingVertices = [];
    previewCanvas.requestPaint();

    log("--- 確定処理 --- 頂点数=" + verts.length);
    if (verts.length < 2) { log("頂点が2未満のため保存しない(タップのみ)"); return; }

    var layer = resolveLayer();
    log(layerInfo(layer));
    if (!layer) { toast("出力先レイヤが見つかりません(長押しで設定)"); return; }

    var t = 0;
    try { t = layer.wkbType(); } catch (e) { log("wkbType 例外: " + e); }
    var b = wkbBase(t);
    if (b !== 2 && b !== 5) { toast("出力先が線レイヤではありません: " + layer.name); log("基本型=" + b + " のため中止"); return; }

    // CRS が違えば変換を試みる
    var coords = verts;
    var projCrs = null, layerCrs = null;
    try { projCrs = mapCanvas.mapSettings.destinationCrs; layerCrs = layer.crs; } catch (e1) { log("CRS取得 例外: " + e1); }
    var pa = safe(function() { return projCrs.authid; });
    var la = safe(function() { return layerCrs.authid; });
    if (projCrs && layerCrs && pa !== la) {
      log("CRSが異なる: プロジェクト=" + pa + " レイヤ=" + la + " → 変換を試みる");
      try {
        coords = [];
        for (var i = 0; i < verts.length; i++) {
          var rp = GeometryUtils.reprojectPoint(verts[i].pt, projCrs, layerCrs);
          coords.push({ x: rp.x, y: rp.y });
        }
        log("変換後 最初の頂点=(" + coords[0].x + ", " + coords[0].y + ")");
      } catch (e2) {
        log("座標変換に失敗(未変換のまま保存): " + e2);
        toast("注意: CRSが違うため位置がずれる可能性があります");
        coords = verts;
      }
    }

    var wkt = buildWkt(coords, t);
    log("WKT(先頭200字)=" + wkt.substring(0, 200));

    try {
      var started = layer.startEditing();
      log("startEditing=" + started);
      var geom = GeometryUtils.createGeometryFromWkt(wkt);
      log("ジオメトリ=" + safe(function() { return geom.asWkt ? geom.asWkt().substring(0, 120) : geom; }));
      var feature = FeatureUtils.createFeature(layer, geom);
      var added = LayerUtils.addFeature(layer, feature);
      log("addFeature=" + added);
      var committed = layer.commitChanges();
      log("commitChanges=" + committed);
      if (!committed) {
        log("commitErrors=" + safe(function() { return layer.commitErrors(); }));
        try { layer.rollBack(); } catch (e3) {}
        toast("保存に失敗しました(ログを確認)");
        return;
      }
      try { layer.triggerRepaint(); } catch (e4) { log("triggerRepaint 例外: " + e4); }
      toast("線を保存しました(" + coords.length + "頂点)");
    } catch (e5) {
      log("保存処理で例外: " + e5);
      toast("保存処理でエラー(ログを確認)");
    }
  }

  // ---- 地図の上に重ねる入力層 ----
  Item {
    id: overlay
    parent: plugin.mapCanvas
    anchors.fill: parent
    z: 1000
    visible: plugin.penMode
    enabled: plugin.penMode

    // 未確定の線のプレビュー。地図座標で持っているので、地図を動かしても追従する。
    Canvas {
      id: previewCanvas
      anchors.fill: parent
      onPaint: {
        var ctx = getContext("2d");
        ctx.reset();
        var vs = plugin.pendingVertices;
        if (vs.length < 1) return;
        ctx.lineWidth = 3;
        ctx.strokeStyle = "#ff3b30";
        ctx.lineJoin = "round";
        ctx.lineCap = "round";
        ctx.beginPath();
        for (var i = 0; i < vs.length; i++) {
          var p = plugin.toScreen(vs[i]);
          if (i === 0) ctx.moveTo(p.x, p.y); else ctx.lineTo(p.x, p.y);
        }
        if (vs.length === 1) { var p0 = plugin.toScreen(vs[0]); ctx.lineTo(p0.x + 0.1, p0.y); }
        ctx.stroke();
      }
    }

    // ペンの描画を受け取る。指(タッチ)は受け取らないので地図を動かせる。
    DragHandler {
      id: penHandler
      target: null
      dragThreshold: 0
      acceptedDevices: plugin.acceptAllDevices ? PointerDevice.AllDevices : PointerDevice.Stylus
      grabPermissions: PointerHandler.CanTakeOverFromAnything
      onActiveChanged: {
        if (active) plugin.strokeStart(centroid.pressPosition);
        else plugin.strokeEnd();
      }
      onCentroidChanged: {
        if (active) plugin.strokeMove(centroid.position);
      }
    }

    // デバッグ用: どの入力デバイスとして認識されたかを記録する(操作は奪わない)。
    PointHandler {
      id: deviceProbe
      acceptedDevices: PointerDevice.AllDevices
      onActiveChanged: {
        if (!active) return;
        plugin.log("入力デバイス: type=" + plugin.safe(function() { return point.device.type; }) +
                   " pointerType=" + plugin.safe(function() { return point.device.pointerType; }) +
                   " name=" + plugin.safe(function() { return point.device.name; }) +
                   " / ペンとして受付=" + (plugin.acceptAllDevices ? "全デバイス" : "Stylusのみ"));
      }
    }
  }

  // 地図が動いたらプレビューを描き直す
  Connections {
    target: plugin.mapCanvas ? plugin.mapCanvas.mapSettings : null
    ignoreUnknownSignals: true
    function onExtentChanged() { if (plugin.penMode) previewCanvas.requestPaint(); }
  }

  // ---- ツールバーボタン: タップでオン/オフ、長押しで設定 ----
  QfToolButton {
    id: penButton
    iconSource: Qt.resolvedUrl("icon.svg")
    iconColor: plugin.penMode ? Theme.mainColor : "white"
    bgcolor: plugin.penMode ? "#ffffff" : Theme.darkGray
    round: true

    onClicked: {
      if (plugin.penMode) {
        if (plugin.pendingVertices.length > 0) plugin.commitPending();
        plugin.penMode = false;
        plugin.log("ペンモード オフ");
        plugin.toast("ペンモード オフ");
      } else {
        plugin.penMode = true;
        plugin.log("ペンモード オン");
        plugin.envInfo();
        var layer = plugin.resolveLayer();
        plugin.toast("ペンモード オン → " + (layer ? layer.name : "出力先未設定(長押しで設定)"));
      }
    }
    onPressAndHold: settingsDialog.open()
  }

  // ---- 設定ダイアログ ----
  Dialog {
    id: settingsDialog
    parent: plugin.mainWindow.contentItem
    modal: true
    anchors.centerIn: parent
    width: Math.min(parent ? parent.width - 40 : 400, 440)
    title: "ペン自動確定 設定 (v0.4)"
    standardButtons: Dialog.Ok | Dialog.Cancel

    property var layerNames: []

    onAboutToShow: {
      layerNames = plugin.lineLayerNames();
      var model = ["(QFieldで選択中のレイヤ)"].concat(layerNames);
      layerCombo.model = model;
      var idx = plugin.targetLayerName === "" ? 0 : (layerNames.indexOf(plugin.targetLayerName) + 1);
      layerCombo.currentIndex = idx > 0 ? idx : 0;
      allDevicesCheck.checked = plugin.acceptAllDevices;
    }

    onAccepted: {
      plugin.targetLayerName = layerCombo.currentIndex <= 0 ? "" : layerNames[layerCombo.currentIndex - 1];
      plugin.acceptAllDevices = allDevicesCheck.checked;
      plugin.log("設定変更: 出力先=" + (plugin.targetLayerName === "" ? "(選択中)" : plugin.targetLayerName) +
                 " 指でも描く=" + plugin.acceptAllDevices);
    }

    ColumnLayout {
      anchors.fill: parent
      spacing: 8

      Label { text: "出力先レイヤ(線)" }
      ComboBox { id: layerCombo; Layout.fillWidth: true }

      CheckBox {
        id: allDevicesCheck
        text: "指でも描く(ペンが認識されないとき用。地図を指で動かせなくなる)"
        Layout.fillWidth: true
      }

      RowLayout {
        Layout.fillWidth: true
        Button {
          text: "デバッグログ"
          Layout.fillWidth: true
          onClicked: { settingsDialog.close(); debugDialog.open(); }
        }
      }
    }
  }

  // ---- デバッグログ表示 ----
  Dialog {
    id: debugDialog
    parent: plugin.mainWindow.contentItem
    modal: true
    anchors.centerIn: parent
    width: parent ? parent.width - 30 : 400
    height: parent ? parent.height - 80 : 500
    title: "デバッグログ"
    standardButtons: Dialog.Close

    onAboutToShow: logArea.text = plugin.logLines.join("\n")

    ColumnLayout {
      anchors.fill: parent
      spacing: 6

      ScrollView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        TextArea {
          id: logArea
          readOnly: true
          selectByMouse: true
          wrapMode: TextEdit.WrapAnywhere
          font.pixelSize: 11
        }
      }
      RowLayout {
        Layout.fillWidth: true
        Button {
          text: "テスト値を保存"
          Layout.fillWidth: true
          onClicked: { plugin.storeSave(); logArea.text = plugin.logLines.join("\n"); }
        }
        Button {
          text: "保存値を読む"
          Layout.fillWidth: true
          onClicked: { plugin.log("保存値=" + plugin.storeLoad()); logArea.text = plugin.logLines.join("\n"); }
        }
      }
      RowLayout {
        Layout.fillWidth: true
        Button {
          text: "全てコピー"
          Layout.fillWidth: true
          onClicked: { logArea.selectAll(); logArea.copy(); logArea.deselect(); plugin.toast("コピーしました"); }
        }
        Button {
          text: "環境を記録"
          Layout.fillWidth: true
          onClicked: { plugin.envInfo(); logArea.text = plugin.logLines.join("\n"); }
        }
        Button {
          text: "消去"
          Layout.fillWidth: true
          onClicked: { plugin.logLines = []; logArea.text = ""; }
        }
      }
    }
  }

  Component.onCompleted: {
    iface.addItemToPluginsToolbar(penButton);
    log("プラグイン読み込み完了 v0.4");
    initStore();
    if (store) log("起動時の保存値=" + storeLoad());
  }
}
