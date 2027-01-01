# LifeHub

資産の記録、メモ、ファイルの保存を一か所で扱う個人向け Web アプリケーションです。Next.js のフロントエンドと Rails API を分離し、Docker Compose でローカル環境を起動できます。

## 主な機能

- **資産管理** — 資産項目の登録・編集・削除、日付ごとの残高記録、複数項目の一括記録
- **メモ** — 作成・編集・削除・検索、通常メモと締切付きメモの管理
- **ファイル管理** — ファイルのアップロード、一覧表示、削除
- **アカウント** — ユーザー登録、ログイン・ログアウト、プロフィールとパスワードの変更
- **データ管理** — 資産・メモ・ファイルの種別ごとの記録初期化

## 技術スタック

| 領域 | 技術 |
| --- | --- |
| Frontend | Next.js 15, TypeScript, Tailwind CSS |
| Client state / Data fetching | Zustand, TanStack Query |
| Backend | Ruby on Rails 7.2 (API mode) |
| Authentication | Devise, devise-jwt |
| Database | PostgreSQL 16 |
| File storage | Local: Active Storage / AWS: private S3 signed upload |
| Development environment | Docker, Docker Compose |

## セットアップ

### Docker Compose

**必要なもの:** Docker Desktop または Docker Engine と Docker Compose

```bash
# リポジトリのルートで実行
docker compose up --build
```

起動後、[http://localhost:3000](http://localhost:3000) にアクセスしてください。

現在の起動構成では、初回セットアップ時に DB の作成・マイグレーション・シード投入を実行します。

開発用アカウント（シードデータ）は `rails db:seed` の実行時に作成され、初回または旧来の共通パスワードからの更新時にランダムな一時パスワードがコンソールへ一度だけ表示されます。控えてからログインしてください。

```text
Email: test@example.com
```

このアカウントはローカル開発専用です。公開環境では使用しないでください。既存の開発DBで Chrome がパスワード変更を警告する場合は `cd backend && bin/rails db:seed` を実行し、表示された一時パスワードでログインしてください。

停止する場合:

```bash
docker compose down
```

### Docker を使わずに起動する場合

必要なバージョン: Ruby 3.3.0、Node.js 20 以降、PostgreSQL 16。

バックエンド:

```bash
cd backend
bundle install
# 環境変数はローカル環境に合わせて設定してください
rails db:create db:migrate db:seed
rails server -p 3001
```

フロントエンド（別ターミナル）:

```bash
cd frontend
npm install
npm run dev
```

フロントエンドは http://localhost:3000、API は http://localhost:3001 で起動します。DB 接続や API 接続先などの環境変数は、それぞれのローカル環境に合わせて設定してください。

## AWS deploy

AWS productionはAsia Pacific (Sydney) (`ap-southeast-2`) にデプロイ済みです。構成はCloudFront + private S3 static site、API Gateway HTTP API + Rails Lambda、private Aurora PostgreSQL Serverless v2、DynamoDBのDB利用枠です。新account planの単一home Region内で運用し、CloudFront WAF/flat-rate planは使いません。詳細は[設計書](docs/architecture/aws-cost-controlled-serverless.md)を参照してください。

Auroraが停止している間にAPIへ接続すると、再開まで初回応答が遅れることがあります。APIの応答待ちが5秒に達すると、フロントエンドにデータベース接続中の案内を表示し、接続までの目安を10秒からカウントダウンします。0秒になった後も接続処理中の案内とスピナーを表示し、API応答が返ると表示を閉じます。このカウントダウンは待ち時間の目安で、実際の接続時間を保証するものではありません。最後のDB接続から3時間後にAuroraが自動停止します。DBへの接続が3時間以内に再び発生すると停止タイマーが延長されます。

### AWSアカウントの月額上限を先に確認

AWS SettingsにSpend limitを設定できるアカウントでは、LifeHub専用projectに月$30を設定してください。Spend limitは上限到達時にprojectのresourceを停止します。これは一部の新しいAWSアカウントでのみ利用でき、既存のAWSアカウントでは表示されない場合があります。Spend limitを設定できない場合、Budgets通知・WAF (利用可能なaccount planの場合)・Lambda concurrency・アプリ内利用枠を組み合わせても、請求額の絶対上限にはなりません。

### 初回deploy

必要なもの: Docker、Node.js 22以降、AWS CLI v2、AWS credentials。標準の`auto` modeはFree Tier APIでAWS新account planを検知し、`LIFEHUB_AWS_REGION`に指定したhome Regionだけを使います。従来型accountでは`LIFEHUB_AWS_MODE=advanced`を選ぶと東京 (`ap-northeast-1`) とCloudFront用の米国東部 (`us-east-1`) を使います。deploy scriptの事前確認には`freetier:GetAccountPlanState`、`cloudformation:ListStacks`、`sts:GetCallerIdentity`、`rds:DescribeDBClusters`、`dynamodb:DescribeTable`、`secretsmanager:DescribeSecret`、`logs:DescribeLogGroups`、対象S3 bucketへの`s3:ListBucket`が必要です。独自ドメインを設定する場合は追加で `us-east-1` の `acm:DescribeCertificate` が必要です。Aurora ExpressをVPC内に作る権限としてAWS公式資料にある`rds:CreateDBCluster`、`rds:CreateDBInstance`、`rds:EnableVpcNetworking`、`rds:EnableInternetAccessGateway`、`ec2:DescribeAvailabilityZones`、`iam:CreateServiceLinkedRole`も必要です。CDK resource作成に必要な他の権限も付与してください。advanced modeでCloudFront flat-rate/WAFを有効にする場合は、追加で`pricingplanmanager:ListSubscriptions`が必要です。AuroraやSecrets Manager等の有料resourceが作成されるため、AWSアカウント側のSpend limit/Budgetを確認した後に実行してください。

Rails/JWT secretsは一度生成して安全な場所に保管し、再deploy時にも同じ値を使います。値をGitへcommitしないでください。次の環境変数設定はBashで実行してください（zshの場合は先に`bash`を起動）。

```bash
openssl rand -hex 32
# 上のコマンドを別々に2回実行し、結果を安全なsecret managerへ保存する。
read -r -s -p "Rails master key: " RAILS_MASTER_KEY; printf '\n'
read -r -s -p "JWT secret: " DEVISE_JWT_SECRET_KEY; printf '\n'
export RAILS_MASTER_KEY DEVISE_JWT_SECRET_KEY
# AWS新account plan: AWS Settings > Project > Overview > Additional Info に表示される実際のhome Regionを使う。
export LIFEHUB_AWS_MODE=single-region
export LIFEHUB_AWS_REGION="<AWS Settings に表示されたRegion>"
# 従来型accountを使う場合は上記を advanced / ap-northeast-1 にし、
# 必要ならaccount eligibilityを確認した上で下記を有効にする。
# export LIFEHUB_AWS_MODE=advanced
# export LIFEHUB_AWS_REGION=ap-northeast-1
# export LIFEHUB_CLOUDFRONT_FREE_PLAN=true
# 既定1800は月間の異なる5分DB利用区間数 (平均60区間/日)。
# 静的閲覧は数えないが、認証済みDB APIがこれを超えると翌月まで停止する。
export LIFEHUB_DB_WINDOW_LIMIT=1800
# 1800を超える場合はSpend limit設定後に明示opt-inする。
# export LIFEHUB_ALLOW_DB_WINDOW_LIMIT_ABOVE_DEFAULT=true
bash infra/bin/deploy.sh
```

### `lifehubs.jp` をCloudFrontへ接続

ルートドメイン (`lifehubs.jp`) は通常のCNAMEにできないため、Route 53のAlias A/AAAAレコードを使います。ドメイン登録と更新はお名前.comに残し、DNSだけRoute 53へ切り替えます。

1. ACM公開証明書を `us-east-1` でリクエストし、ACMが表示するDNS検証用CNAMEを現在のDNS管理画面へ追加します。証明書が `ISSUED` になるまで待ちます。
2. 証明書が発行されたら、次を設定して通常のdeployを実行します。

```bash
export LIFEHUB_CUSTOM_DOMAIN_NAME=lifehubs.jp
export LIFEHUB_CLOUDFRONT_CERTIFICATE_ARN="arn:aws:acm:us-east-1:<AWS account ID>:certificate/<certificate ID>"
bash infra/bin/deploy.sh
```

3. `LifeHubEdge` stackが出力する `CustomDomainNameServers` に記載された4つのネームサーバーを、お名前.comのネームサーバー設定へ登録します。切り替え前に、今のDNSレコード（特にメールのMX/TXT）とACM検証用CNAMEをRoute 53の新しいホストゾーンへコピーしてください。
4. DNS反映後、`https://lifehubs.jp` を確認します。画面とAPIは同じドメインの下で動くため、API用の別ドメインは不要です。

Route 53の公開ホストゾーンは月額料金がかかります。CloudFront用証明書は `us-east-1` に必要です。AWSアカウントのリージョン制限で証明書を参照できない場合、deploy scriptはCloudFormation変更前に停止します。

deploy scriptはCore/Edge両stackの失敗状態をbuild前に検出し、stackがない場合は過去の失敗deployで残った名前付きbucket/table/secret/log group/Aurora clusterもAWS作成前に確認します。Core deploy後にはAuroraがprivate VPC内でavailableになったことを確認してからDB migration Lambdaを実行し、最後にCloudFront/Edge stackをdeployします。AWS Free planはcreditsを使い切るか6か月が経過すると閉鎖されます。月$30を強く制御したい場合はPaid account planのLifeHub projectでSpend limitを設定します。Spend limitは税抜きでcreditsを計算に含めず、最小値は$20またはAWSの保守的な見積もりの大きい方のため、$30が設定できるかAWS Settingsで確認してください。CDKのS3 bucket、Aurora、Secrets Managerはdata safetyのためretain設定です。CDK stackをdestroyしてもこれらが残って課金される場合があるため、停止時にはRDS/S3/SecretをAWS Consoleで確認して個別に削除する必要があります。

初回ユーザーは公開登録を開けず、IAMで認証したAWS CLIから専用Lambdaを呼び出して作成します。

```bash
bash infra/bin/create-user.sh
```

このscriptはemail/nameを通常入力、passwordを非表示で読み取り、短命な一時payloadから`lifehub-production-migrate` Lambdaを実行します。passwordはCloudWatch logに出力しません。Lambda invoke権限が必要です。

## 構成

```text
.
├── docker-compose.yml
├── frontend/
│   ├── src/
│   │   ├── app/                 # auth, dashboard, money, memos, files
│   │   ├── components/          # layout, money, memos, files
│   │   ├── lib/api.ts           # API クライアント
│   │   ├── stores/              # Zustand ストア
│   │   └── types/               # TypeScript 型定義
│   └── package.json
└── backend/
    ├── app/
    │   ├── controllers/api/v1/  # 認証・資産・メモ・ファイル API
    │   └── models/              # User, AssetItem, AssetSnapshot, Memo, UserFile
    ├── config/
    │   ├── routes.rb
    │   └── initializers/        # Devise, CORS など
    └── db/migrate/
```

フロントエンドは表示と操作を担当し、Rails API がデータ操作と認証を受け持ちます。資産の時系列記録には `AssetSnapshot` を使います。ファイル本体はローカル環境では Active Storage、AWS環境ではS3へ直接保存し、Rails/PostgreSQLにはmetadataを保存します。

## API

API のベースパスは `/api/v1` です。

### 認証・ユーザー

| Method | Path | 内容 |
| --- | --- | --- |
| POST | `/auth` | ユーザー登録 |
| POST | `/auth/sign_in` | ログイン |
| DELETE | `/auth/sign_out` | ログアウト |
| GET | `/me` | ログインユーザー取得 |
| PATCH | `/me` | 表示名変更 |
| PATCH | `/me/password` | パスワード変更 |

ログイン時の JWT は `Authorization: Bearer <token>` 形式で扱います。トークンの保持期間や保存方法は認証設定・クライアント実装に依存します。
ログイン画面を開いた場合は、保存済みJWTの検証結果による自動ログインを行いません。ログイン後はヘッダーのユーザーアイコンから、現在のアカウント名・メールアドレス・権限を確認できます。
AWS productionでも新規登録できます。登録APIはAPI Gatewayのレート制限と月間DB利用枠の対象です。DB利用枠に達した場合は、翌月の枠更新まで登録を含むDB利用APIが利用できなくなります。

`admin@lifehubs.jp` で通常のユーザー登録を完了すると、そのアカウントには `super_admin` 権限が自動付与されます。パスワードは登録フォームで設定します。現在の登録フローにはメール所有確認がないため、このメールアドレスを先に登録した人がスーパー管理者になる可能性があります。公開登録を使う前にメール所有確認の追加を検討してください。

### 資産管理

| Method | Path | 内容 |
| --- | --- | --- |
| GET | `/dashboard` | ダッシュボード用の資産・メモ・ファイル件数 |
| GET / POST | `/assets` | 資産項目の一覧・作成 |
| PUT / DELETE | `/assets/:id` | 資産項目の更新・削除 |
| GET | `/asset_snapshots` | 資産記録の一覧 |
| POST | `/asset_snapshots` | 資産記録の作成（同日分は上書き） |
| PUT / DELETE | `/asset_snapshots/:id` | 資産記録の更新・削除 |
| POST | `/asset_snapshots/bulk_create` | 複数資産の同日一括記録 |

### メモ

| Method | Path | 内容 |
| --- | --- | --- |
| GET / POST | `/memos` | 一覧・作成（`GET` は `?q=` で検索可能） |
| GET | `/memos/:id` | 詳細 |
| PUT / DELETE | `/memos/:id` | 更新・削除 |

`memo_type` は `normal`（通常）または `deadline`（締切付き）です。`deadline` の場合は `deadline_at` が必須です。既存の通常メモは `memo_type=normal`、`deadline_at=null` として扱います。

### ファイル・データ初期化

| Method | Path | 内容 |
| --- | --- | --- |
| GET / POST | `/files` | ファイル一覧・アップロード（`multipart/form-data`） |
| POST | `/files/direct_upload` | AWS: 署名付きS3 uploadを開始（1ファイル・アカウント合計ともに1GB以下） |
| POST | `/files/complete` | AWS: S3 uploadを確認してmetadataを保存 |
| GET | `/files/:id/download` | 署名付きdownload URLを取得 |
| DELETE | `/files/:id` | ファイル削除 |
| DELETE | `/records/assets` | 資産項目・記録の初期化 |
| DELETE | `/records/memos` | メモの初期化 |
| DELETE | `/records/files` | ファイルの初期化 |

### 管理者

管理 API はすべて `/api/v1/admin` 配下で、Rails 側で管理者権限を検証します。一般ユーザーは利用できません。`admin` は一般ユーザーの停止・再開・削除を行え、`super_admin` は管理者の管理とロール変更も行えます。スーパー管理者自身は停止・削除・降格できません。

| Method | Path | 内容 |
| --- | --- | --- |
| GET | `/admin/overview` | 全体のユーザー・資産・取引・メモ・ファイル件数と保存容量 |
| GET | `/admin/users` | ユーザー一覧、名前・メール検索、ページング、オンライン状態・最終接続時刻 |
| GET | `/admin/users/:id` | ユーザー詳細とデータ件数・保存容量 |
| POST | `/admin/users/:id/suspend` | ユーザー停止と JWT 失効 |
| POST | `/admin/users/:id/reactivate` | ユーザー再開 |
| PATCH | `/admin/users/:id/role` | スーパー管理者による `member` / `admin` の変更 |
| DELETE | `/admin/users/:id` | ユーザーと関連データ・保存ファイルの削除 |
| GET | `/admin/user_operation_logs` | 登録や変更などのユーザー操作ログ |
| GET | `/admin/access_counts` | GET を含む API アクセス数の日別・endpoint 別集計 |
| GET | `/admin/visitors` | 過去3年間の日別訪問者数と、選択日のアカウント別API request集計 |

ユーザー操作ログにはリクエスト本文を保存せず、管理 API の操作も含みません。アクセスログは日付・HTTP メソッド・endpoint ごとに集計し、管理 API を含みますが OPTIONS preflight は含みません。認証済みアカウントから同じ日に1件以上のAPI requestがあれば、request数にかかわらず訪問者1人として数えます。訪問者ページでは選択日のアカウント名・メールアドレスごとにHTTPメソッド・endpoint・status・件数をまとめます。このアカウント別集計は公開後に記録を開始するため、それ以前の訪問者数は復元できません。管理ページは `/admin`、ログページは `/admin/logs`、訪問者ページは `/admin/visitors` です。

ユーザー一覧のオンライン状態は、直近5分以内にAPI通信があったアカウントをオンラインとして表示します。ログイン中の画面は表示中に60秒ごとに接続を更新し、一覧は30秒ごとに再取得します。オフラインの場合は最終接続時刻を表示します。既存アカウントの過去の最終接続時刻は復元できないため、初回アクセス後に記録されます。

> 表中の各パスには `/api/v1` を付けてアクセスしてください。初期化 API はデータを削除するため、実行時には注意してください。

AWSの署名upload URLは5分、download URLは15分で期限切れになります。基本ユーザーは全員、PDF、画像（SVGを含む）、CSV、テキスト、Office文書を1ファイル1GB以下・合計1GB・最大50ファイルまで保存できます。署名URL発行は1日10回までです。ローカル環境の`POST /files`も1ファイル・合計1GBの制限を適用し、multipart uploadを使用します。

## 今後の改善候補

- カレンダー形式のスケジュール管理
- 予算設定とアラート
- メモの Markdown プレビュー
- ファイルのフォルダ管理
- PWA 対応
- CSV / PDF エクスポート

## 補足

この README はアプリケーションの概要とローカルでの起動方法をまとめたものです。実際の API 仕様や環境変数の詳細は `backend/config/routes.rb`、認証設定、各サービスの設定ファイルを参照してください。
