// ============================================================
// 名称: 種別ポイント配置 (Point Stamp)
// Author: motohirooya
// License: MIT
// Version: 0.2 (デバッグ版)
// 対象: QField (iOS App Store 最新版 / iPad + Apple Pencil 互換ペン。実機未確認)
//
// 概要:
//   画面左の種別ボタン(郵便ポストなど)を選んでおき、ペンで地図に触れるたびに
//   その位置へ点の地物を追加し、種別フィールドに選んだ値を書き込む。
//   属性フォームは開かない。ペンが少し動いても、触れた最初の1点だけを使う。
//   種別の一覧は、QGIS で種別フィールドに設定した「値マップ」から読み取る。
//   読めない場合は設定画面で手入力した一覧(カンマ区切り)を使う。
//
// 使い方:
//   1. QField の 設定 → プラグイン →「URLからプラグインをインストール」で
//      このプラグインの zip の URL を入れてインストールし、有効にする
//   2. プロジェクトを開き、ツールバーのピンボタンを長押しして設定を開き、
//      出力先の点レイヤと種別フィールド(初期値 TYPE)を確かめる
//   3. ピンボタンをタップして配置モードをオンにし、左の種別ボタンを選んで、
//      ペンで地図に触れる(指では従来どおり地図を動かせる)
//   4. もう一度タップするとオフ
//
// 前提:
//   - 出力先は Point / MultiPoint のレイヤ(Z/M付きは 0 を補う)
//   - 種別フィールドは文字列。値マップの「値」を書き込む(ボタンには「説明」を表示)
//   - 他の属性は入力しないので、NOT NULL などの制約は既定値で満たしておくこと
//   - 座標はプロジェクトCRSで取得する。レイヤCRSが違う場合は変換を試みる
//
// 履歴:
//   2026-12-06 v0.2 値マップの読み取りを editFormConfig と AttributeFormModel で試す
//                   (layer.editorWidgetSetup は QField では関数として使えなかった)
//   2026-12-06 v0.1 新規作成(デバッグログ付き。値マップの読み取り方法を実機で調べる)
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
  property bool stampMode: false
  property string targetLayerName: "point"   // 見つからなければ QField で選択中のレイヤ
  property string typeFieldName: "TYPE"
  property string manualTypes: ""            // 値マップが読めないときの一覧(カンマ区切り)

  // ---- 種別 ----
  // 各要素: { label: ボタンに出す文字, value: 書き込む値 }
  property var typeItems: []
  property int selectedIndex: -1
  property string typeSource: ""             // "値マップ" / "手入力" / ""

  // ---- デバッグログ ----
  property var logLines: []

  function log(msg) {
    var d = new Date();
    var ts = ("0" + d.getHours()).slice(-2) + ":" + ("0" + d.getMinutes()).slice(-2) + ":" +
             ("0" + d.getSeconds()).slice(-2) + "." + ("00" + d.getMilliseconds()).slice(-3);
    logLines.push(ts + " " + msg);
    if (logLines.length > 400) logLines.splice(0, logLines.length - 400);
    try { iface.logMessage("[PointStamp] " + msg); } catch (e) {}
  }

  function toast(msg) {
    try { mainWindow.displayToast(msg); } catch (e) { log("toast失敗: " + e); }
  }

  function safe(fn) {
    try { var v = fn(); return (v === undefined || v === null) ? "n/a" : String(v); }
    catch (e) { return "n/a (" + e + ")"; }
  }

  // ---- WKB 型の判定 ----
  // 25D フラグを外し、千の位を除いた基本型(1=Point, 4=MultiPoint)。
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

  // 1点の WKT。Multi のレイヤには MULTIPOINT、Z/M 付きには 0 を補う。
  function buildPointWkt(x, y, t) {
    var z = wkbHasZ(t), m = wkbHasM(t), multi = (wkbBase(t) === 4);
    var c = x + " " + y;
    if (z) c += " 0";
    if (m) c += " 0";
    var tag = "";
    if (z && m) tag = " ZM"; else if (z) tag = " Z"; else if (m) tag = " M";
    return multi ? ("MULTIPOINT" + tag + " ((" + c + "))") : ("POINT" + tag + " (" + c + ")");
  }

  // ---- 出力先レイヤ ----
  // 名前で探し、無ければ QField で選択中のレイヤ(点レイヤのとき)を使う。
  function resolveLayer() {
    if (targetLayerName !== "") {
      try {
        var ls = qgisProject.mapLayersByName(targetLayerName);
        if (ls && ls.length > 0) return ls[0];
      } catch (e) { log("mapLayersByName 例外: " + e); }
    }
    try {
      var db = iface.findItemByObjectName("dashBoard");
      if (db && db.activeLayer) {
        var b = wkbBase(db.activeLayer.wkbType());
        if (b === 1 || b === 4) return db.activeLayer;
      }
    } catch (e2) { log("選択中レイヤ取得で例外: " + e2); }
    return null;
  }

  // 地図に表示中の点レイヤ名の一覧。
  function pointLayerNames() {
    var names = [];
    try {
      var ls = mapCanvas.mapSettings.layers;
      for (var i = 0; i < ls.length; i++) {
        try {
          var b = wkbBase(ls[i].wkbType());
          if (b === 1 || b === 4) names.push(ls[i].name);
        } catch (e) {}
      }
    } catch (e2) { log("mapSettings.layers 例外: " + e2); }
    names.sort();
    return names;
  }

  // ---- フィールド ----
  // フィールド名の一覧を取る(取り方が版で違うかもしれないので順に試す)。
  function fieldNames(layer) {
    var tries = [
      ["layer.fields.names", function() { return layer.fields.names; }],
      ["layer.fields().names", function() { return layer.fields().names; }]
    ];
    for (var i = 0; i < tries.length; i++) {
      try {
        var n = tries[i][1]();
        if (n && n.length !== undefined) {
          var arr = [];
          for (var k = 0; k < n.length; k++) arr.push(String(n[k]));
          log("フィールド名: " + tries[i][0] + " で取得 → " + arr.join(", "));
          return arr;
        }
      } catch (e) { log("フィールド名: " + tries[i][0] + " 失敗: " + e); }
    }
    return [];
  }

  // ---- 値マップの読み取り ----
  // 値マップの設定 map は、[{説明: 値}, ...] の配列か {説明: 値} の形。
  // QGIS の NULL を表す特別な値は除く。
  function parseValueMap(map) {
    var items = [];
    var NULLV = "{2839923C-8B7D-419E-B84B-CA2FE9B80EC7}";
    function addPair(desc, val) {
      if (String(val) === NULLV) return;
      items.push({ label: String(desc), value: String(val) });
    }
    if (map === undefined || map === null) return items;
    if (map.length !== undefined && typeof map !== "string") {
      for (var i = 0; i < map.length; i++) {
        var e = map[i];
        for (var k in e) addPair(k, e[k]);
      }
    } else {
      for (var k2 in map) addPair(k2, map[k2]);
    }
    return items;
  }

  // オブジェクトの中身を短く文字列にする(ログ用)。
  function brief(v) {
    try {
      if (v === undefined) return "undefined";
      if (v === null) return "null";
      var s = (typeof v === "object") ? JSON.stringify(v) : String(v);
      if (s === undefined) s = String(v);
      return s.length > 200 ? s.substring(0, 200) + "…" : s;
    } catch (e) { return "(" + typeof v + ")"; }
  }

  // 値マップの設定(config)から種別を取り出す。config.map が無ければ空。
  function itemsFromConfig(cfg) {
    if (!cfg) return [];
    var map = null;
    try { map = cfg.map; } catch (e) {}
    if (map === undefined || map === null) return [];
    return parseValueMap(map);
  }

  // 方法1: layer.editFormConfig から読む。
  function tryEditFormConfig(layer) {
    var efc = null;
    try { efc = layer.editFormConfig; } catch (e) { log("editFormConfig 取得失敗: " + e); return []; }
    log("editFormConfig: typeof=" + typeof efc + " 値=" + brief(efc));
    if (!efc) return [];
    try {
      var keys = [];
      for (var k in efc) keys.push(k);
      log("editFormConfig のメンバー: " + (keys.length ? keys.join(", ") : "(なし)"));
    } catch (e1) {}
    var tries = [
      ["widgetConfig(name)", function() { return efc.widgetConfig(typeFieldName); }],
      ["widgetConfigs[name]", function() { return efc.widgetConfigs[typeFieldName]; }]
    ];
    for (var i = 0; i < tries.length; i++) {
      try {
        var cfg = tries[i][1]();
        log("editFormConfig." + tries[i][0] + " → " + brief(cfg));
        var items = itemsFromConfig(cfg);
        if (items.length > 0) { log("値マップを読めた(editFormConfig): " + items.length + "件"); return items; }
      } catch (e2) { log("editFormConfig." + tries[i][0] + " 失敗: " + e2); }
    }
    return [];
  }

  // 方法2: QField の属性フォーム用モデル(AttributeFormModel)を作って読む。
  // 役割(role)の番号が分からないので、各項目について 256〜330 番を総当たりで調べ、
  // 値がフィールド名と一致する項目を見つけ、その項目で map を持つ値を探す。
  property var formModelObj: null

  function tryAttributeFormModel(layer) {
    var am = formModelObj;
    if (!am) {
      try {
        am = Qt.createQmlObject("import QtQuick\nimport org.qfield\nAttributeFormModel { featureModel: FeatureModel {} }", plugin, "formModel");
        formModelObj = am;
        log("AttributeFormModel を作成");
      } catch (e) { log("AttributeFormModel 作成失敗: " + e); return []; }
    }
    try {
      if (am.featureModel.currentLayer !== layer) am.featureModel.currentLayer = layer;
      log("FeatureModel.currentLayer=" + brief(am.featureModel.currentLayer ? am.featureModel.currentLayer.name : null));
    } catch (e1) { log("FeatureModel に currentLayer を設定できない: " + e1); return []; }

    var rows = 0;
    try { rows = am.rowCount(); } catch (e2) { log("rowCount 失敗: " + e2); return []; }
    log("AttributeFormModel 最上位の行数=" + rows);

    var found = [];
    var visited = 0;
    function walk(parentIdx, depth) {
      var n = 0;
      try { n = parentIdx ? am.rowCount(parentIdx) : am.rowCount(); } catch (e) { return; }
      for (var r = 0; r < n && visited < 200; r++) {
        var idx = null;
        try { idx = parentIdx ? am.index(r, 0, parentIdx) : am.index(r, 0); } catch (e3) { continue; }
        visited++;
        var vals = {};
        var nameRole = -1;
        for (var role = 256; role <= 330; role++) {
          var v;
          try { v = am.data(idx, role); } catch (e4) { continue; }
          if (v === undefined || v === null || v === "") continue;
          vals[role] = v;
          if (String(v) === typeFieldName) nameRole = role;
        }
        if (nameRole >= 0) {
          var summary = [];
          for (var rk in vals) summary.push(rk + "=" + brief(vals[rk]).substring(0, 80));
          log("フィールド " + typeFieldName + " の項目(深さ" + depth + ") nameRole=" + nameRole + " : " + summary.join(" | "));
          for (var rk2 in vals) {
            var its = itemsFromConfig(vals[rk2]);
            if (its.length > 0) { log("値マップを読めた(AttributeFormModel role " + rk2 + "): " + its.length + "件"); found = its; return; }
          }
        }
        if (depth < 4) { walk(idx, depth + 1); if (found.length > 0) return; }
      }
    }
    walk(null, 0);
    log("AttributeFormModel 調べた項目数=" + visited);
    return found;
  }

  // 値マップを読む方法を順に試す。どれで読めたかをログに残す。
  function readValueMap(layer, idx) {
    var items = tryEditFormConfig(layer);
    if (items.length > 0) return items;
    items = tryAttributeFormModel(layer);
    if (items.length > 0) return items;
    // 参考: 既存データにある値(値マップではない)
    try { log("参考 uniqueValues=" + brief(layer.uniqueValues(idx))); } catch (e) { log("uniqueValues 失敗: " + e); }
    return [];
  }

  // 手入力の一覧を種別にする(カンマ区切り。全角カンマ・読点も可)。
  function parseManual(text) {
    var items = [];
    var parts = String(text).split(/[,、，]/);
    for (var i = 0; i < parts.length; i++) {
      var p = parts[i].trim();
      if (p !== "") items.push({ label: p, value: p });
    }
    return items;
  }

  // 種別の一覧を作り直す。値マップ → 手入力 の順。
  function reloadTypes() {
    var layer = resolveLayer();
    var items = [];
    typeSource = "";
    if (layer) {
      var names = fieldNames(layer);
      var idx = names.indexOf(typeFieldName);
      log("種別フィールド " + typeFieldName + " の位置=" + idx);
      if (idx >= 0) {
        items = readValueMap(layer, idx);
        if (items.length > 0) typeSource = "値マップ";
      }
    } else {
      log("出力先の点レイヤが見つからない");
    }
    if (items.length === 0 && manualTypes.trim() !== "") {
      items = parseManual(manualTypes);
      if (items.length > 0) typeSource = "手入力";
    }
    typeItems = items;
    selectedIndex = items.length > 0 ? 0 : -1;
    log("種別 " + items.length + "件 (" + (typeSource || "なし") + "): " +
        items.map(function(it) { return it.label + "=" + it.value; }).join(", "));
  }

  // ---- 点の追加 ----
  // ペンが触れた最初の1点で呼ぶ。属性フォームは開かない。
  function stampAt(pos) {
    // 種別ボタンの上で触れたときは点を置かない(ボタン操作が地図にも届くことがあるため)
    if (palette.visible && pos.x >= palette.x && pos.x <= palette.x + palette.width &&
        pos.y >= palette.y && pos.y <= palette.y + palette.height) {
      log("種別ボタンの上なので配置しない");
      return;
    }
    if (selectedIndex < 0 || selectedIndex >= typeItems.length) {
      toast("種別がありません(ピンボタン長押しで設定)");
      return;
    }
    var item = typeItems[selectedIndex];
    var layer = resolveLayer();
    if (!layer) { toast("出力先の点レイヤが見つかりません"); return; }

    var pt = null;
    try { pt = mapCanvas.mapSettings.screenToCoordinate(Qt.point(pos.x, pos.y)); }
    catch (e) { log("screenToCoordinate 例外: " + e); return; }
    if (!pt) return;
    var x = pt.x, y = pt.y;

    // CRS が違えば変換を試みる
    try {
      var pc = mapCanvas.mapSettings.destinationCrs, lc = layer.crs;
      if (pc.authid !== lc.authid) {
        var rp = GeometryUtils.reprojectPoint(pt, pc, lc);
        log("CRS変換 " + pc.authid + " → " + lc.authid);
        x = rp.x; y = rp.y;
      }
    } catch (e1) { log("CRS変換に失敗(未変換のまま): " + e1); }

    var t = 0;
    try { t = layer.wkbType(); } catch (e2) {}
    var b = wkbBase(t);
    if (b !== 1 && b !== 4) { toast("出力先が点レイヤではありません: " + layer.name); return; }

    var wkt = buildPointWkt(x, y, t);
    log("--- 配置 --- 種別=" + item.label + "(" + item.value + ") 画面=(" + Math.round(pos.x) + ", " + Math.round(pos.y) + ") WKT=" + wkt);
    try {
      log("startEditing=" + layer.startEditing());
      var geom = GeometryUtils.createGeometryFromWkt(wkt);
      var feature = FeatureUtils.createFeature(layer, geom);

      // 種別フィールドへ書き込む
      var fidx = -1;
      try { fidx = feature.fields.names.indexOf(typeFieldName); } catch (e3) { log("feature.fields.names 失敗: " + e3); }
      if (fidx < 0) fidx = fieldNames(layer).indexOf(typeFieldName);
      if (fidx >= 0) {
        var okA = feature.setAttribute(fidx, item.value);
        log("setAttribute(" + fidx + ", " + item.value + ")=" + okA + " / 読み戻し=" + safe(function() { return feature.attribute(typeFieldName); }));
      } else {
        log("種別フィールド " + typeFieldName + " が見つからないので属性なしで追加");
      }

      log("addFeature=" + LayerUtils.addFeature(layer, feature));
      var committed = layer.commitChanges();
      log("commitChanges=" + committed);
      if (!committed) {
        log("commitErrors=" + safe(function() { return layer.commitErrors(); }));
        try { layer.rollBack(); } catch (e4) {}
        toast("点の保存に失敗しました(ログを確認)");
        return;
      }
      try { layer.triggerRepaint(); } catch (e5) {}
    } catch (e6) {
      log("保存処理で例外: " + e6);
      toast("点の保存でエラー(ログを確認)");
    }
  }

  // ---- 地図の上に重ねる入力層 ----
  Item {
    id: overlay
    parent: plugin.mapCanvas
    anchors.fill: parent
    z: 1000
    visible: plugin.stampMode
    enabled: plugin.stampMode

    // ペンが触れた最初の1点だけ使う。動いても追加しない。
    // 触れた位置が (0, 0) のときは位置が取れていないとみなし、最初の移動点を使う。
    property bool waitingFirst: false

    DragHandler {
      id: penHandler
      target: null
      dragThreshold: 0
      acceptedDevices: PointerDevice.Stylus
      grabPermissions: PointerHandler.CanTakeOverFromAnything
      onActiveChanged: {
        if (active) {
          var p = centroid.pressPosition;
          if (p && !(p.x === 0 && p.y === 0)) { overlay.waitingFirst = false; plugin.stampAt(p); }
          else { overlay.waitingFirst = true; plugin.log("接地位置が (0, 0) のため最初の移動点を待つ"); }
        } else {
          overlay.waitingFirst = false;
        }
      }
      onCentroidChanged: {
        if (active && overlay.waitingFirst) {
          var p = centroid.position;
          if (p && !(p.x === 0 && p.y === 0)) { overlay.waitingFirst = false; plugin.stampAt(p); }
        }
      }
    }
  }

  // ---- 種別ボタン(地図の左側) ----
  Rectangle {
    id: palette
    parent: plugin.mapCanvas
    z: 1001
    visible: plugin.stampMode
    x: 8
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    width: 150
    height: Math.min(paletteColumn.implicitHeight + 16, parent ? parent.height - 160 : 600)
    radius: 8
    color: "#cc222222"

    Flickable {
      anchors.fill: parent
      anchors.margins: 8
      contentHeight: paletteColumn.implicitHeight
      clip: true

      Column {
        id: paletteColumn
        width: parent.width
        spacing: 6

        Label {
          visible: plugin.typeItems.length === 0
          width: parent.width
          wrapMode: Text.WordWrap
          color: "white"
          text: "種別がありません。ピンボタン長押しで設定"
        }

        Repeater {
          model: plugin.typeItems.length
          delegate: Rectangle {
            width: paletteColumn.width
            height: 44
            radius: 6
            color: index === plugin.selectedIndex ? Theme.mainColor : "#555555"
            border.color: "white"
            border.width: index === plugin.selectedIndex ? 2 : 0
            Text {
              anchors.fill: parent
              anchors.margins: 4
              text: plugin.typeItems[index] ? plugin.typeItems[index].label : ""
              color: "white"
              font.pixelSize: 15
              font.bold: index === plugin.selectedIndex
              elide: Text.ElideRight
              verticalAlignment: Text.AlignVCenter
              horizontalAlignment: Text.AlignHCenter
            }
            TapHandler {
              onTapped: {
                plugin.selectedIndex = index;
                plugin.log("種別選択: " + plugin.typeItems[index].label);
              }
            }
          }
        }
      }
    }
  }

  // ---- ツールバーボタン: タップでオン/オフ、長押しで設定 ----
  QfToolButton {
    id: stampButton
    iconSource: Qt.resolvedUrl("icon.svg")
    iconColor: plugin.stampMode ? Theme.mainColor : "white"
    bgcolor: plugin.stampMode ? "#ffffff" : Theme.darkGray
    round: true

    onClicked: {
      if (plugin.stampMode) {
        plugin.stampMode = false;
        plugin.log("配置モード オフ");
        plugin.toast("配置モード オフ");
      } else {
        plugin.reloadTypes();
        plugin.stampMode = true;
        var layer = plugin.resolveLayer();
        plugin.log("配置モード オン 出力先=" + (layer ? layer.name + " wkbType=" + plugin.safe(function() { return layer.wkbType(); }) : "なし"));
        plugin.toast("配置モード オン → " + (layer ? layer.name : "出力先なし(長押しで設定)") +
                     " / 種別 " + plugin.typeItems.length + "件");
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
    width: Math.min(parent ? parent.width - 40 : 400, 460)
    title: "種別ポイント配置 設定 (v0.2)"
    standardButtons: Dialog.Ok | Dialog.Cancel

    property var layerNames: []

    onAboutToShow: {
      layerNames = plugin.pointLayerNames();
      var model = layerNames.slice();
      if (model.indexOf(plugin.targetLayerName) < 0 && plugin.targetLayerName !== "") model.unshift(plugin.targetLayerName);
      layerCombo.model = model;
      layerCombo.currentIndex = Math.max(0, model.indexOf(plugin.targetLayerName));
      fieldField.text = plugin.typeFieldName;
      manualField.text = plugin.manualTypes;
    }

    onAccepted: {
      if (layerCombo.currentText !== "") plugin.targetLayerName = layerCombo.currentText;
      if (fieldField.text.trim() !== "") plugin.typeFieldName = fieldField.text.trim();
      plugin.manualTypes = manualField.text;
      plugin.log("設定変更: 出力先=" + plugin.targetLayerName + " フィールド=" + plugin.typeFieldName + " 手入力=" + plugin.manualTypes);
      plugin.reloadTypes();
    }

    ColumnLayout {
      anchors.fill: parent
      spacing: 8

      Label { text: "出力先の点レイヤ" }
      ComboBox { id: layerCombo; Layout.fillWidth: true }

      Label { text: "種別フィールド名" }
      TextField { id: fieldField; Layout.fillWidth: true; inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText }

      Label { text: "種別の手入力(値マップが読めないとき用。カンマ区切り)"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
      TextField { id: manualField; Layout.fillWidth: true; placeholderText: "郵便ポスト, 消火栓, 電柱" }

      Button {
        text: "デバッグログ"
        Layout.fillWidth: true
        onClicked: { settingsDialog.close(); debugDialog.open(); }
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
          text: "種別を読み直す"
          Layout.fillWidth: true
          onClicked: { plugin.reloadTypes(); logArea.text = plugin.logLines.join("\n"); }
        }
        Button {
          text: "全てコピー"
          Layout.fillWidth: true
          onClicked: { logArea.selectAll(); logArea.copy(); logArea.deselect(); plugin.toast("コピーしました"); }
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
    iface.addItemToPluginsToolbar(stampButton);
    log("プラグイン読み込み完了 v0.2");
  }
}
