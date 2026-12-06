// ============================================================
// 名称: 種別ポイント配置 (Point Stamp)
// Author: motohirooya
// License: MIT
// Version: 1.0
// 対象: QField (iOS App Store 版 / iPad + Apple Pencil 互換ペンで確認)
//
// 概要:
//   画面左の種別ボタン(郵便ポストなど)を選んでおき、ペンで地図に触れるたびに
//   その位置へ点の地物を追加し、種別フィールドに選んだ値を書き込む。
//   属性フォームは開かない。ペンが少し動いても、触れた最初の1点だけを使う。
//   種別の一覧は、QGIS で種別フィールドに設定した「値マップ」から読み取る。
//
// 使い方:
//   1. QField の 設定 → プラグイン →「URLからプラグインをインストール」で
//      このプラグインの zip の URL を入れてインストールし、有効にする
//   2. プロジェクトを開き、ツールバーのピンボタンを長押しして設定を開き、
//      出力先の点レイヤと種別フィールド(値マップのあるフィールドから選ぶ)を選ぶ
//   3. ピンボタンをタップして配置モードをオンにし、左の種別ボタンを選んで、
//      ペンで地図に触れる(指では従来どおり地図を動かせる)
//   4. もう一度タップするとオフ
//
// 前提:
//   - 出力先は Point / MultiPoint のレイヤ(Z/M付きは 0 を補う)
//   - 種別フィールドに QGIS で「値マップ」を設定しておく。
//     ボタンには値マップの説明、地物には値を書き込む
//   - 他の属性は入力しないので、NOT NULL などの制約は既定値で満たしておくこと
//   - 座標はプロジェクトCRSで取得する。レイヤCRSが違う場合は変換を試みる(実機未確認)
//   - 設定は保存しない(QField を再起動すると初期値に戻る)
//
// 履歴:
//   2026-12-06 v1.0 通常版。デバッグログ画面と手入力の一覧を削除。
//                   種別フィールドを、値マップのあるフィールドから選ぶ方式に変更
//   2026-12-06 v0.2 値マップを AttributeFormModel から読めることを確認
//                   (layer.editorWidgetSetup は関数として使えず、editFormConfig は中身が空だった)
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
  property bool stampMode: false
  property string targetLayerName: "point"   // 見つからなければ QField で選択中の点レイヤ
  property string typeFieldName: "TYPE"      // 値マップのあるフィールド

  // ---- 種別 ----
  // 各要素: { label: ボタンに出す文字(値マップの説明), value: 書き込む値 }
  property var typeItems: []
  property int selectedIndex: -1

  // QField のログにだけ出す(画面には出さない)。
  function log(msg) {
    try { iface.logMessage("[PointStamp] " + msg); } catch (e) {}
  }

  function toast(msg) {
    try { mainWindow.displayToast(msg); } catch (e) { log("toast失敗: " + e); }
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

  // ---- レイヤ ----
  function layerByName(name) {
    if (!name) return null;
    try {
      var ls = qgisProject.mapLayersByName(name);
      if (ls && ls.length > 0) return ls[0];
    } catch (e) { log("mapLayersByName 例外: " + e); }
    return null;
  }

  // 出力先。名前で探し、無ければ QField で選択中のレイヤ(点レイヤのとき)。
  function resolveLayer() {
    var l = layerByName(targetLayerName);
    if (l) return l;
    try {
      var db = iface.findItemByObjectName("dashBoard");
      if (db && db.activeLayer) {
        var b = wkbBase(db.activeLayer.wkbType());
        if (b === 1 || b === 4) return db.activeLayer;
      }
    } catch (e) { log("選択中レイヤ取得で例外: " + e); }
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

  function fieldNames(layer) {
    try {
      var n = layer.fields.names;
      var arr = [];
      for (var k = 0; k < n.length; k++) arr.push(String(n[k]));
      return arr;
    } catch (e) { log("layer.fields.names 失敗: " + e); }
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

  // QField の属性フォーム用モデル(AttributeFormModel)から、値マップのあるフィールドを集める。
  // (layer.editorWidgetSetup は QField では関数として使えず、editFormConfig も空だったため)
  // 役割(role)の番号は QField の版で変わるかもしれないので決め打ちにせず、
  // 各項目の値のうち「フィールド名」「"ValueMap"」「map を持つ設定」を探して判定する。
  // 戻り値: { フィールド名: [種別...], ... }
  property var formModelObj: null

  function scanValueMaps(layer) {
    var result = {};
    if (!layer) return result;
    var names = fieldNames(layer);
    var am = formModelObj;
    if (!am) {
      try {
        am = Qt.createQmlObject("import QtQuick\nimport org.qfield\nAttributeFormModel { featureModel: FeatureModel {} }", plugin, "formModel");
        formModelObj = am;
      } catch (e) { log("AttributeFormModel 作成失敗: " + e); return result; }
    }
    try {
      if (am.featureModel.currentLayer !== layer) am.featureModel.currentLayer = layer;
    } catch (e1) { log("FeatureModel に currentLayer を設定できない: " + e1); return result; }

    var visited = 0;
    function walk(parentIdx, depth) {
      var n = 0;
      try { n = parentIdx ? am.rowCount(parentIdx) : am.rowCount(); } catch (e2) { return; }
      for (var r = 0; r < n && visited < 300; r++) {
        var idx = null;
        try { idx = parentIdx ? am.index(r, 0, parentIdx) : am.index(r, 0); } catch (e3) { continue; }
        visited++;
        var fname = null, isValueMap = false, cfgItems = [];
        for (var role = 256; role <= 330; role++) {
          var v;
          try { v = am.data(idx, role); } catch (e4) { continue; }
          if (v === undefined || v === null || v === "") continue;
          if (typeof v === "string") {
            if (v === "ValueMap") isValueMap = true;
            else if (fname === null && names.indexOf(v) >= 0) fname = v;
          } else if (typeof v === "object" && cfgItems.length === 0) {
            try { if (v.map !== undefined) cfgItems = parseValueMap(v.map); } catch (e5) {}
          }
        }
        if (fname !== null && isValueMap && cfgItems.length > 0 && result[fname] === undefined) {
          result[fname] = cfgItems;
        }
        if (depth < 4) walk(idx, depth + 1);
      }
    }
    walk(null, 0);
    return result;
  }

  // 種別の一覧を作り直す。
  function reloadTypes() {
    var layer = resolveLayer();
    var maps = scanValueMaps(layer);
    var items = maps[typeFieldName] || [];
    typeItems = items;
    selectedIndex = items.length > 0 ? 0 : -1;
    log("種別 " + items.length + "件 (" + typeFieldName + ")");
  }

  // ---- 点の追加 ----
  // ペンが触れた最初の1点で呼ぶ。属性フォームは開かない。
  function stampAt(pos) {
    // 種別ボタンの上で触れたときは点を置かない(ボタン操作が地図にも届くことがあるため)
    if (palette.visible && pos.x >= palette.x && pos.x <= palette.x + palette.width &&
        pos.y >= palette.y && pos.y <= palette.y + palette.height) return;
    if (selectedIndex < 0 || selectedIndex >= typeItems.length) {
      toast("種別がありません(ピンボタン長押しで設定)");
      return;
    }
    var item = typeItems[selectedIndex];
    var layer = resolveLayer();
    if (!layer) { toast("出力先の点レイヤが見つかりません"); return; }

    var t = 0;
    try { t = layer.wkbType(); } catch (e0) {}
    var b = wkbBase(t);
    if (b !== 1 && b !== 4) { toast("出力先が点レイヤではありません: " + layer.name); return; }

    var pt = null;
    try { pt = mapCanvas.mapSettings.screenToCoordinate(Qt.point(pos.x, pos.y)); }
    catch (e) { log("screenToCoordinate 例外: " + e); return; }
    if (!pt) return;
    var x = pt.x, y = pt.y;

    // CRS が違えば変換を試みる(実機未確認)
    try {
      var pc = mapCanvas.mapSettings.destinationCrs, lc = layer.crs;
      if (pc.authid !== lc.authid) {
        var rp = GeometryUtils.reprojectPoint(pt, pc, lc);
        x = rp.x; y = rp.y;
      }
    } catch (e1) {
      log("CRS変換に失敗(未変換のまま): " + e1);
      toast("注意: CRSが違うため位置がずれる可能性があります");
    }

    try {
      layer.startEditing();
      var geom = GeometryUtils.createGeometryFromWkt(buildPointWkt(x, y, t));
      var feature = FeatureUtils.createFeature(layer, geom);
      var fidx = -1;
      try { fidx = feature.fields.names.indexOf(typeFieldName); } catch (e2) {}
      if (fidx < 0) fidx = fieldNames(layer).indexOf(typeFieldName);
      if (fidx >= 0) feature.setAttribute(fidx, item.value);
      LayerUtils.addFeature(layer, feature);
      if (!layer.commitChanges()) {
        var errs = "";
        try { errs = layer.commitErrors(); } catch (e3) {}
        log("commitChanges 失敗: " + errs);
        try { layer.rollBack(); } catch (e4) {}
        toast("点の保存に失敗しました");
        return;
      }
      try { layer.triggerRepaint(); } catch (e5) {}
    } catch (e6) {
      log("保存処理で例外: " + e6);
      toast("点の保存でエラーが起きました");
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
          else overlay.waitingFirst = true;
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
          text: "種別がありません。ピンボタン長押しで、値マップのあるフィールドを選んでください"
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
              onTapped: plugin.selectedIndex = index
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
        plugin.toast("配置モード オフ");
      } else {
        plugin.reloadTypes();
        plugin.stampMode = true;
        var layer = plugin.resolveLayer();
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
    title: "種別ポイント配置 設定 (v1.0)"
    standardButtons: Dialog.Ok | Dialog.Cancel

    property var layerNames: []
    property var fieldList: []

    // 選んだレイヤで、値マップのあるフィールドの一覧を作る。
    function refreshFields(layerName, preferField) {
      var layer = plugin.layerByName(layerName);
      var maps = plugin.scanValueMaps(layer);
      var list = [];
      for (var f in maps) list.push(f);
      // レイヤのフィールド順に並べる
      var order = layer ? plugin.fieldNames(layer) : [];
      list.sort(function(a, b) { return order.indexOf(a) - order.indexOf(b); });
      fieldList = list;
      fieldCombo.model = list;
      var i = list.indexOf(preferField);
      fieldCombo.currentIndex = i >= 0 ? i : (list.length > 0 ? 0 : -1);
    }

    onAboutToShow: {
      layerNames = plugin.pointLayerNames();
      layerCombo.model = layerNames;
      var li = layerNames.indexOf(plugin.targetLayerName);
      if (li < 0) {
        var cur = plugin.resolveLayer();
        li = cur ? layerNames.indexOf(cur.name) : -1;
      }
      layerCombo.currentIndex = li >= 0 ? li : (layerNames.length > 0 ? 0 : -1);
      refreshFields(layerCombo.currentText, plugin.typeFieldName);
    }

    onAccepted: {
      if (layerCombo.currentText !== "") plugin.targetLayerName = layerCombo.currentText;
      if (fieldCombo.currentText !== "") plugin.typeFieldName = fieldCombo.currentText;
      plugin.reloadTypes();
    }

    ColumnLayout {
      anchors.fill: parent
      spacing: 8

      Label { text: "出力先の点レイヤ" }
      ComboBox {
        id: layerCombo
        Layout.fillWidth: true
        onActivated: settingsDialog.refreshFields(currentText, plugin.typeFieldName)
      }

      Label { text: "種別フィールド(値マップのあるフィールド)" }
      ComboBox { id: fieldCombo; Layout.fillWidth: true }

      Label {
        visible: settingsDialog.fieldList.length === 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        color: "red"
        text: "このレイヤには値マップのあるフィールドがありません。QGIS で設定してください。"
      }
    }
  }

  Component.onCompleted: {
    iface.addItemToPluginsToolbar(stampButton);
  }
}
