# MonetMemo (MEMO) — Frictionless Idea Capture & Triage App

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.13+-0175C2?logo=dart&logoColor=white)
![SQLite](https://img.shields.io/badge/SQLite-v2_Schema-003B57?logo=sqlite&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)

**「思いついた瞬間のゼロ摩擦なメモ記録」と「あとから落ち着いて整理・追記する体験」を分離した、モネ（印象派）配色のローカルファースト・メモ＆思考整理アプリです。**

> *A minimalist, offline-first Android memo application built with Flutter and SQLite, designed around a three-stage cognitive funnel (Capture → Triage → Progressive Threading) with 1:1 gesture-interpolated Monet color transitions.*

---

## 1. 開発背景・設計コンセプト（Concept & Problem Statement）

一般的なメモアプリでは、メモを書く瞬間に「タイトル入力」や「フォルダ・タグ選択」を求められることが多く、思いついたアイデアを書き留める前に心理的な摩擦（フリクション）が生じます。一方で、タグ無しで書き続けると後から見返せないゴミ溜めになってしまいます。

本アプリでは、認知負荷を下げるため **「書く瞬間」と「整理する瞬間」を明確に分離した3段階のワークフロー** を採用しました。

1. **新規作成（Capture）**：アプリを開いた瞬間にプレーンテキスト入力へフォーカス。タイトルや分類を一切求めず、1タップで「未分類プール」へ即座に保存。
2. **未分類の仕分け（Triage）**：時間があるときに未分類カードを1枚ずつ眺め、画面下部のモネ配色パレットをタップするだけで直感的にカテゴリ分類（ワンタップUndo対応）。
3. **一覧・進捗追記（Library & Threading）**：分類済みメモを色別フィルタと全文検索で素早く参照。各メモの詳細画面では、時系列に沿って縦方向に **「進捗・補足（Follow-ups）」** を追記でき、単発のメモを継続的な思考ログへと育てられます。

---

## 2. 実機スクリーンショット（Screenshots）

| 1. 未分類の仕分け（Triage） | 2. モネ配色カード一覧＆フィルタ | 3. 詳細画面＆時系列の進捗追記 |
| :---: | :---: | :---: |
| <img src="docs/screenshots/1_triage.png" width="250" alt="Triage"/> | <img src="docs/screenshots/2_library.png" width="250" alt="Library"/> | <img src="docs/screenshots/3_thread.png" width="250" alt="Thread"/> |

---

## 3. 主な機能とUI/UXの工夫（Key Features & UX Polish）

* **ジェスチャー連動の1:1カラー補間ナビゲーション**
  * `PageView` のスワイプ位置に連動し、下部ナビゲーションバーのインジケータ座標とモネ配色が連続的に線形補間（Lerp）される滑らかな画面遷移を実装。
* **マイクロインタラクション設計**
  * タップ時のスケール反発（`ScaleTap`）、保存時のカード浮き上がり＆未分類バッジのバウンス、仕分けタップ時のリアルタイムカード染色スライドアウトなど、手触りの良さを重視したアニメーションを構築。
* **印象派（モネ）8色パレットによる柔軟なカテゴリ管理**
  * 8種類の厳選した低彩度カラーパレットを内蔵し、カテゴリの追加・名称変更・並び替えに対応。**カテゴリ削除時は配下のメモを削除せず自動的に「未分類」へ安全に退避**するデータ保護設計を採用。
* **完全オフラインSQLite永続化＆2系統のJSONバックアップ**
  * ネットワーク通信を一切行わないローカル完結設計。JSONファイルとしての書き出し・共有（`share_plus` / `file_picker`）に加え、**クリップボード経由のJSONテキスト貼り付け復元**にも対応。

---

## 4. アーキテクチャとデータベース設計（Architecture & Database Schema）

```mermaid
erDiagram
    CATEGORIES ||--o{ MEMOS : "classifies (NULL = uncategorized)"
    MEMOS ||--o{ MEMO_FOLLOWUPS : "has chronological updates"

    CATEGORIES {
        TEXT id PK
        TEXT name
        INTEGER palette_index
        INTEGER sort_order
        INTEGER created_at
    }
    MEMOS {
        TEXT id PK
        TEXT content
        TEXT category_id FK
        INTEGER created_at
        INTEGER updated_at
    }
    MEMO_FOLLOWUPS {
        TEXT id PK
        TEXT memo_id FK
        TEXT content
        INTEGER created_at
    }
```

* **レイヤード構成**：`models`（不変データモデル） / `data`（シングルトンSQLite管理＋マイグレーション） / `state`（`MemoController` による状態一元管理） / `screens` & `widgets`（UI層）に責務を分離。
* **テスタビリティの確保**：`MemoDatabase.openInMemoryForTest()` を用意し、`sqflite_common_ffi` によってデスクトップ環境でもインメモリSQLiteを用いた高速・独立な単体テストが可能な設計としています。

> より詳細なUX設計・線形補間ナビゲーション・データ保護仕様については **[docs/ARCHITECTURE_JA.md](docs/ARCHITECTURE_JA.md)** をご参照ください。

---

## 5. ディレクトリ構成（Project Structure）

```text
lib/
├── data/                # SQLite v2 データベース層・マイグレーション・JSON入出力 (memo_database.dart)
├── models/              # データモデル定義 (memo_models.dart)
├── state/               # アプリ状態管理コントローラ (memo_controller.dart)
├── screens/             # 3タブ画面＋メモ詳細・追記画面 (capture / triage / library / memo_detail)
├── theme/               # モネ8色カラーパレット・タイポグラフィ定義 (monet_theme.dart)
├── widgets/             # マイクロインタラクション・カテゴリ管理・バックアップUI
└── main.dart            # エントリポイント・PageView補間ナビゲーション
```

---

## 6. セットアップとビルド手順（Getting Started）

### 必要環境
* Flutter SDK (Dart `^3.13.7`)
* Android SDK / 実機またはエミュレータ

### 実行コマンド

```bash
# 依存パッケージの取得
flutter pub get

# 静的解析（Lintチェック）
flutter analyze

# テストの実行
flutter test

# Android実機またはエミュレータでの起動
flutter run

# リリース用APKのビルド
flutter build apk --release
```
