// ============================================================
// 名称: ペン自動確定 (Pen Auto Split)
// Author: motohirooya
// License: MIT
// Version: 1.0
// 対象: QField (iOS App Store 版 / iPad + Apple Pencil 互換ペンで確認)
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
//      出力先レイヤを選ぶ(初期値は QField で選択中のレイヤ)
//   3. ペンボタンをタップしてペンモードをオンにし、ペンで線を書く
//      (指では従来どおり地図を動かせる。ペンが認識されない場合は設定で
//       「指でも描く」をオンにする。このときは地図を指で動かせない)
//   4. もう一度タップするとオフ
//
// 前提:
//   - 出力先は LineString / MultiLineString のレイヤ(Z/M付きは 0 を補う)
//   - 属性は入力しないので、NOT NULL などの制約は既定値で満たしておくこと
//   - 座標はプロジェクトCRSで取得する。レイヤCRSが違う場合は変換を試みる(実機未確認)
//   - 設定は保存しない(QField を再起動すると初期値に戻る)
//
// 履歴:
//   2026-12-06 v1.0 通常版。デバッグログ画面と設定保存テストを削除。
//                   描き始めの位置が (0, 0) になり、画面左上から線が引かれる不具合を修正
//   2026-12-06 v0.4 設定を保存できるかのテストを追加(QtCore の Settings で再起動後も残ることを確認)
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

  // ---- 設定(保存しない) ----
  property bool penMode: false
  property bool acceptAllDevices: false   // true: 指でも描く
  property string targetLayerName: ""     // "" = QFieldで選択中のレイヤ
  property real minPixelStep: 2           // これより短い移動は頂点にしない(px)

  // ---- 書いている線 ----
  // 各要素: { x, y (プロジェクトCRS), pt (QgsPoint), sx, sy (画面座標) }
  property var pendingVertices: []

  // QField のログにだけ出す(画面には出さない)。
  function log(msg) {
    try { iface.logMessage("[PenAutoSplit] " + msg); } catch (e) {}
  }

  function toast(msg) {
    try { mainWindow.displayToast(msg); } catch (e) { log("toast失敗: " + e); }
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
    } catch (e2) { log("mapSettings.layers 例外: " + e2); }
    names.sort();
    return names;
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
  // 画面座標 (0, 0) は位置が取れなかったときの値として捨てる。
  // (v0.4 で「指でも描く」使用時に、左上の隅から線が引かれる例があったため)
  function addVertex(pos, force) {
    if (!pos || isNaN(pos.x) || isNaN(pos.y)) return;
    if (pos.x === 0 && pos.y === 0) return;
    var n = pendingVertices.length;
    if (!force && n > 0) {
      var last = pendingVertices[n - 1];
      var dx = pos.x - last.sx, dy = pos.y - last.sy;
      if (dx * dx + dy * dy < minPixelStep * minPixelStep) return;
    }
    var pt = null;
    try { pt = mapCanvas.mapSettings.screenToCoordinate(Qt.point(pos.x, pos.y)); }
    catch (e) { log("screenToCoordinate 例外: " + e); return; }
    if (!pt) return;
    pendingVertices.push({ x: pt.x, y: pt.y, pt: pt, sx: pos.x, sy: pos.y });
    previewCanvas.requestPaint();
  }

  function strokeStart(pos) {
    pendingVertices = [];
    addVertex(pos, true);
  }

  function strokeMove(pos) { addVertex(pos, false); }

  function strokeEnd() { commitPending(); }

  // 1本分の線を地物として保存する(ペンを離した瞬間に呼ぶ)。属性フォームは開かない。
  function commitPending() {
    var verts = pendingVertices;
    pendingVertices = [];
    previewCanvas.requestPaint();

    if (verts.length < 2) return;   // タップだけなら保存しない

    var layer = resolveLayer();
    if (!layer) { toast("出力先レイヤが見つかりません(ペンボタン長押しで設定)"); return; }

    var t = 0;
    try { t = layer.wkbType(); } catch (e) { log("wkbType 例外: " + e); }
    var b = wkbBase(t);
    if (b !== 2 && b !== 5) { toast("出力先が線レイヤではありません: " + layer.name); return; }

    // CRS が違えば変換を試みる(実機未確認)
    var coords = verts;
    var projCrs = null, layerCrs = null;
    try { projCrs = mapCanvas.mapSettings.destinationCrs; layerCrs = layer.crs; } catch (e1) { log("CRS取得 例外: " + e1); }
    var pa = "", la = "";
    try { pa = projCrs.authid; la = layerCrs.authid; } catch (e1b) {}
    if (projCrs && layerCrs && pa !== la) {
      try {
        coords = [];
        for (var i = 0; i < verts.length; i++) {
          var rp = GeometryUtils.reprojectPoint(verts[i].pt, projCrs, layerCrs);
          coords.push({ x: rp.x, y: rp.y });
        }
      } catch (e2) {
        log("座標変換に失敗(未変換のまま保存): " + e2);
        toast("注意: CRSが違うため位置がずれる可能性があります");
        coords = verts;
      }
    }

    try {
      layer.startEditing();
      var geom = GeometryUtils.createGeometryFromWkt(buildWkt(coords, t));
      var feature = FeatureUtils.createFeature(layer, geom);
      LayerUtils.addFeature(layer, feature);
      if (!layer.commitChanges()) {
        var errs = "";
        try { errs = layer.commitErrors(); } catch (e3) {}
        log("commitChanges 失敗: " + errs);
        try { layer.rollBack(); } catch (e4) {}
        toast("線の保存に失敗しました");
        return;
      }
      try { layer.triggerRepaint(); } catch (e5) {}
    } catch (e6) {
      log("保存処理で例外: " + e6);
      toast("線の保存でエラーが起きました");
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

    // 書いている線のプレビュー。地図座標で持っているので、地図を動かしても追従する。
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
        plugin.pendingVertices = [];
        previewCanvas.requestPaint();
        plugin.penMode = false;
        plugin.toast("ペンモード オフ");
      } else {
        plugin.penMode = true;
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
    title: "ペン自動確定 設定 (v1.0)"
    standardButtons: Dialog.Ok | Dialog.Cancel

    property var layerNames: []

    onAboutToShow: {
      layerNames = plugin.lineLayerNames();
      layerCombo.model = ["(QFieldで選択中のレイヤ)"].concat(layerNames);
      var idx = plugin.targetLayerName === "" ? 0 : (layerNames.indexOf(plugin.targetLayerName) + 1);
      layerCombo.currentIndex = idx > 0 ? idx : 0;
      allDevicesCheck.checked = plugin.acceptAllDevices;
    }

    onAccepted: {
      plugin.targetLayerName = layerCombo.currentIndex <= 0 ? "" : layerNames[layerCombo.currentIndex - 1];
      plugin.acceptAllDevices = allDevicesCheck.checked;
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
    }
  }

  Component.onCompleted: {
    iface.addItemToPluginsToolbar(penButton);
  }
}
