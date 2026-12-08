# Pen Sketch(QField プラグイン)

ペンで描いた点・線・面を、属性フォームを開かずにそのまま地物として保存する QField 用アプリプラグインです。
Pen Auto Split(ペンで線)と Point Stamp(ペンで点)を1つにまとめたものです。

Author: motohirooya / License: MIT

## English

Pen Sketch is a QField plugin for drawing points, lines and polygons with a pen (or a finger) and saving them as features without opening the attribute form.

- Tap the menu button to show/hide the tools (Point, Line, Polygon, Select). Long-press it for common settings (input method: pen only / finger too).
- Tap a tool to turn it on; long-press it to choose the output layer and the type field (a field with a Value Map). Settings are remembered per project.
- Point: placed where the pen touches (or where you tap with a finger). Line / Polygon: saved when you lift the pen. A self-intersecting polygon is not saved.
- Select: draw a lasso to select the features it touches in QField's feature list.
- The UI is shown in Japanese when QField's language is Japanese, otherwise in English.

Install: QField Settings → Plugins → "Install plugin from URL" with `https://raw.githubusercontent.com/motohirooya/qfield_plugins/main/dist/pen-sketch.zip`


QField の 設定 → プラグイン →「URLからプラグインをインストール」に次の URL を入れ、有効にします。

`https://raw.githubusercontent.com/motohirooya/qfield_plugins/main/dist/pen-sketch.zip`

## 使い方

- ツールバーに **折りたたみボタン** と、**ポイント**(ピン)、**ライン**(ペン)、**ポリゴン**、**範囲選択**(投げ縄)のボタンが出ます
- 初めて使うときは、最初に入力方法(ペンのみ / 指でも描く)を選ぶ画面が出ます
- 折りたたみボタン **タップ**: ツールのボタンを開閉します(下側の三角: ▲開いている / ▼閉じている)。閉じている間は、オンのツールの絵で表示されます
- 折りたたみボタン **長押し**: 共通の設定(入力方法、デバッグログ)
  - 入力方法「ペンのみ」: ペンで描き、指で地図を動かします(タブレット+ペン向け)
  - 入力方法「指でも描く」: スマートフォンなど、ペンが無いとき向け
- スマートフォンなど画面が小さいときは、ツールをオンにすると自動で折りたたみます(ズームボタンと重ならないように)
  - 指で描くときは、指1本で描き、2本指で地図を動かします。ポイントは指でタップして置きます
- ボタン **タップ**: その形のモードのオン/オフ。別の形のボタンを押すと切り替わります
- ボタン **長押し**: その形の設定(出力先レイヤ、種別フィールド、デバッグログ)。OK を押すとそのツールがオンになります
- ポイント: ペンが触れた最初の1点に点を置きます(少し動いても1点だけ)
- ライン: ペンを離した瞬間に線を確定します。次に書いた線は新しい地物になります
- ポリゴン: ペンを離した瞬間に、始点と終点を結んで確定します。自己交差している形は保存せず、エラーを通知します
- 範囲選択: ペンで囲んだ範囲と少しでも重なる地物を選択します。編集や削除は QField の機能で行います(開発中・デバッグ版)
  - 対象レイヤは設定で「出力先レイヤ(最後に使ったポイント/ライン/ポリゴン)」か「レイヤを選ぶ」から選びます
- 種別フィールドを選ぶと、地図の左に種別ボタンが出ます。選んだ値が地物に書き込まれます
- ペンで描くときは、指で従来どおり地図を移動・拡大できます

## 前提

- 出力先レイヤは形ごとに必ず選びます(ポイント: Point / MultiPoint、ライン: LineString / MultiLineString、ポリゴン: Polygon / MultiPolygon)
- 種別フィールドは、QGIS で「値マップ」を設定したフィールドから選びます。レイヤを選んだとき、値マップのある TYPE フィールドがあれば自動でセットされます。「(種別なし)」なら属性を書き込まずに地物だけを作ります
- 他の属性は入力しないため、必須項目などの制約は既定値で満たしておくこと
- 各ツールの出力先レイヤ・種別フィールド・選んだ種別は、プロジェクトごとに記憶します
- 非表示のレイヤも選択肢に出ます(表示中のレイヤの下に「(非表示)」付きで並びます)。レイヤの表示は切り替えません(描いた地物は、凡例でレイヤを表示にすると見えます)

## 履歴

- 2026-12-09 v0.20 スマートフォンではツールをオンにしたら自動で折りたたむ(デバッグ版)
- 2026-12-09 v0.19 プラグインマネージャーの説明が消えた不具合を修正(英日併記の1文に)(デバッグ版)
- 2026-12-09 v0.18 言語の変更をすぐ反映、プラグインマネージャーの説明を英語+日本語に(デバッグ版)
- 2026-12-09 v0.17 英語に対応(QField の言語設定が日本語以外なら英語で表示)(デバッグ版)
- 2026-12-09 v0.16 折りたたみボタンの絵を大きく(デバッグ版)
- 2026-12-09 v0.15 指でポイントを置けない不具合を修正、入力方法の自動判定を廃止(デバッグ版)
- 2026-12-08 v0.14 指でポイントを置けない不具合を修正、折りたたみボタンの絵を大きく(デバッグ版)
- 2026-12-08 v0.13 ペンの線が途中で切れる不具合を修正、初回の設定画面、折りたたみボタンの印を下側中央に(デバッグ版)
- 2026-12-08 v0.12 ペンで描けなくなる不具合を修正、折りたたみボタンを専用の絵に(デバッグ版)
- 2026-12-08 v0.11 折りたたみボタンと共通の設定(入力方法: 自動/ペンのみ/指でも描く)を追加(デバッグ版)
- 2026-12-08 v0.10 種別ボタンをコンパクトに(横幅約2/3、はみ出る文字は後ろを切る)(デバッグ版)
- 2026-12-08 v0.9 レイヤの選択肢を表示中のレイヤが上になるように並べ、TYPE フィールド(値マップ)を自動でセット(デバッグ版)
- 2026-12-08 v0.8 設定で OK を押したら、そのツールをオンにする(デバッグ版)
- 2026-12-08 v0.7 レイヤの表示を切り替える処理を取り下げ(デバッグ版)
- 2026-12-08 v0.6 折りたたまれた非表示グループの中のレイヤも選択肢に出す方法を試す(デバッグ版)
- 2026-12-08 v0.5 出力先を選んで OK でツールをオン、設定をプロジェクトごとに記憶、非表示レイヤも選択可能に(デバッグ版)
- 2026-12-08 v0.4 範囲選択の不具合を修正(前回の選択が残る、自己交差した範囲で0件になる、軽く触れると一覧が空になる)(デバッグ版)
- 2026-12-08 v0.3 ポリゴンモードを追加(自己交差はエラー)(デバッグ版)
- 2026-12-08 v0.2 範囲選択モードを追加(デバッグ版)
- 2026-12-07 v0.1 新規作成(デバッグログ付き)

## ライセンス

MIT License(リポジトリ直下の LICENSE を参照)
