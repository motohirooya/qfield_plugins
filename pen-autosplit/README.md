# Pen Auto Split (QField プラグイン)

タッチペンで手書きした線を、ペンを離してから一定時間(初期値 1.0 秒)たつと
自動で LINE 地物として保存する QField 用アプリプラグインです。属性フォームは開きません。

- 待ち時間内にもう一度書き始めた場合 → 同じ線の続き
- 待ち時間が過ぎてから書き始めた場合 → 新しい地物

Author: motohirooya

## インストール

1. インストール用 zip はリポジトリの `dist/pen-autosplit.zip`
   (リポジトリの「Source code (zip)」は中にフォルダが1段入るため使えません。
   `main.qml` が zip の直下にある必要があります)
2. QField の 設定 → プラグイン →「URLからプラグインをインストール」に次の URL を入れる

   `https://raw.githubusercontent.com/motohirooya/qfield_plugins/main/dist/pen-autosplit.zip`

3. プラグインを有効にする

## 使い方

- ツールバーのペンボタン **タップ**: ペンモードのオン/オフ
- ペンボタン **長押し**: 設定(出力先レイヤ、待ち時間、指でも描く、デバッグログ)
- ペンモード中、ペンで書いた線は赤くプレビューされ、確定後にレイヤへ保存されます
- 指では従来どおり地図を移動・拡大できます

## 前提

- 出力先は LineString / MultiLineString レイヤ
- 属性は入力しないため、必須項目などの制約は既定値で満たしておくこと

## 履歴

- 2026-12-06 v0.1 新規作成(デバッグログ付き)

## ライセンス

MIT License(リポジトリ直下の LICENSE を参照)
