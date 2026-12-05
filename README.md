# スケジュール管理アプリ（Go + JavaScript + Swift）

Go（REST API / SQLite / JWT認証）、JavaScript（Web UI）、Swift（SwiftUI / iOS UI）で構成されたマルチクライアント対応のスケジュール管理アプリです。

## システム構成

* **Backend（Go）**: `net/http` 標準ライブラリによるREST APIサーバー。SQLite（`modernc.org/sqlite`）にユーザー情報と予定データを永続化し、`bcrypt` と JWT（`golang-jwt/jwt/v5`）でユーザーごとの予定を分離します。
* **Web Frontend（JavaScript / HTML）**: 単一HTMLファイル（`index.html`）から `fetch` APIでGoサーバーと通信し、ログイン／新規登録および予定の追加・編集・削除を行います。
* **iOS Frontend（Swift / SwiftUI）**: `URLSession`（`async/await`）でGoサーバーと通信し、ログイン画面、予定一覧、編集シート（`.sheet`）、スワイプ削除（`.swipeActions`）を提供します。

## ディレクトリ構成例

```text
schedule-app/
├── go.mod
├── go.sum
├── main.go         # Go APIサーバー・DB初期化・JWT認証・CRUD
├── schedules.db    # 起動時に自動生成されるSQLiteデータベース
└── index.html      # Webフロントエンド（JavaScript）
※ iOSアプリ側はXcodeプロジェクト内の ContentView.swift にコードを配置してください。
セットアップと起動手順
1. Goバックエンドの起動
go.mod の作成と依存パッケージのインストールを行います。
go mod init schedule-app
go get modernc.org/sqlite
go get golang.org/x/crypto/bcrypt
go get [github.com/golang-jwt/jwt/v5](https://github.com/golang-jwt/jwt/v5)
環境変数（任意）を設定してサーバーを起動します。
export JWT_SECRET="your-secret-key"
go run main.go
Server running on http://localhost:8080 と表示され、schedules.db が自動作成されます。
2. Webフロントエンド（JavaScript）の利用
index.html をブラウザで開くか、簡易HTTPサーバー経由でアクセスします。
メールアドレスとパスワード（6文字以上）で「新規登録」または「ログイン」を行います。
ログイン後、予定の追加・編集・削除・ログアウトが可能です。
3. iOSアプリ（Swift / SwiftUI）の利用
XcodeでiOS App（SwiftUI）プロジェクトを作成し、ContentView.swift を置き換えます。
ローカル環境の http://localhost:8080 に接続する場合、Info.plist で App Transport Security Settings の Allow Arbitrary Loads を YES に設定します（iOS実機からPCのGoサーバーへ接続する場合は、localhost をPCのローカルIPアドレスに変更してください）。
シミュレータまたは実機でビルド・実行します。
APIエンドポイント一覧
メソッド	パス	認証	説明
POST	/api/register	不要	ユーザー登録（{"email": "...", "password": "..."}）
POST	/api/login	不要	ログインしてJWTトークンを取得
GET	/api/schedules	必須（Bearer）	ログインユーザーの予定一覧を取得
POST	/api/schedules	必須（Bearer）	新しい予定を作成（{"title": "...", "date": "YYYY-MM-DD HH:mm"}）
PUT	/api/schedules/{id}	必須（Bearer）	指定IDの予定を更新
DELETE	/api/schedules/{id}	必須（Bearer）	指定IDの予定を削除
運用・拡張時の注意点
スキーマ変更時: 以前のバージョンで作成した schedules.db がある場合は、削除してから main.go を起動し直してください。
本番環境向け改善:
JWT_SECRET は必ず強力なランダム文字列を環境変数から渡してください。
CORSの Access-Control-Allow-Origin は本番ドメインに限定してください。
iOSアプリのトークン保存は @AppStorage ではなく Keychain の利用を推奨します。
同時接続数や本番運用規模に応じて、SQLiteからPostgreSQLへ移行できます。
