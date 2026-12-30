# LifeHub AWS低コスト運用・改修設計書

- 作成日: 2026-12-14 (JST)
- 状態: AWS productionへデプロイ済み（ap-southeast-2）。Aurora auto-pauseは10,800秒
- 対象: 直近の「静的フロント + API Gateway/Lambda + Aurora Serverless v2」案を、DB起動抑制と月額上限防衛を加えて具体化
- 前提: 過去のEC2/S3/RDS環境は閉鎖済み。今回の設計は新しいAWS環境を作る

## 1. 目的と決定

LifeHubを転職活動中は最大で約100訪問/日、終了後はほぼ自分だけで継続利用する。通常時は月$1前後を目標にし、活動中はAWSクレジットを利用しながら月$30を超えないよう強く制御する。

推奨する第一段階は、静的配信 + Lambda Rails API + Aurora Serverless v2を維持し、次の原則を実装すること。

1. ブラウザーが画面を開いているだけではAPI通信を発生させず、Auroraを起こさない。
2. DB接続を要求単位で閉じ、3時間アイドルになった後にAuroraが自動停止できるようにする。
3. DBに触れるリクエストは、DB接続より前に月次の「5分利用枠」を取得する。枠が尽きたらDBへ接続せず拒否する。
4. Auroraの最大容量を1 ACUに制限し、min 0 ACU・10,800秒（3時間）無接続で自動停止させる。
5. 予算通知、APIレート制限、CloudFront/WAFを重ねる。ただしAWS Budgetsやレート制限はそれ自体では請求額の厳密な上限ではない。

このアプリ側の利用枠だけでは月$30を請求上で保証できない。Aurora計算時間を抑える防衛線に加え、対象アカウントで利用できるならAWS SettingsのSpend limitをLifeHubプロジェクトに設定する。Spend limitが使えない既存アカウントでは、Budgets通知と利用枠は警報・抑制策であって絶対上限ではない（「10. 上限の限界と判断条件」参照）。

## 2. 現在のコードを調査した結果

### フロントエンド

- `frontend/next.config.ts`: `output: "standalone"` とAPI rewriteを使う。S3静的ホスティング向けのexportではない。
- `frontend/src/middleware.ts`: 認証cookieを使って画面遷移を判定する。静的exportにNext middlewareは含められないので、クライアント側の画面ガードへ移す必要がある。
- `frontend/src/components/QueryProvider.tsx`: `staleTime`を15分にし、focus/reconnect時の自動再取得を止めた。
- `frontend/src/components/auth/AuthProvider.tsx`と`authStore.ts`: ユーザー表示情報もtokenと一緒に永続化し、通常の再読み込み時に`GET /me`を呼ばない。ログイン/登録routeへ保存済みsessionで移動した場合は、`GET /me`の成功を確認してからdashboardへ移動する。
- `frontend/src/app/dashboard/page.tsx`: 資産・スナップショット・メモ・ファイル件数をひとつのDashboard APIで取得する。既存の60秒intervalはローカル時計表示だけを更新する。
- `frontend/src/app/layout.tsx`: Google Fontsをbuild時に外部取得していたため、system font stackへ変更した。静的buildを外部font配信に依存させない。
- `frontend/src/hooks/useApi.ts`: メモ検索は400ms debounceにし、AWSビルドではファイル本体をS3へ直接アップロードする。
- `frontend/src/stores/preferencesStore.ts`と`activityLogStore.ts`: テーマ、メモ文字サイズ、最近の操作履歴はすでにlocalStorage保存であり、DBを使わない。

### Rails API / DB

- 通常APIは`ApplicationController`で`authenticate_user!`を実行し、JWTのユーザーをDBから特定する。認証済みの読み取りでもDB接続は必要。
- production DB poolを1にする。AWS新規アカウントのLambda quotaを考慮してfunction-level reserved concurrencyは設定しない。各Lambda request完了時に接続poolを切断する。
- Devise JWTは7日有効で、`jti`による失効状態をDBに保存する。ログアウトも失効APIを呼ぶ。
- Railsの`/up`はDBを呼ばない簡易応答。ただし外部監視から常時Lambdaを呼ぶ必要はない。将来ヘルスチェックを追加する場合もDB queryはさせない。
- AWS Filesは短命な署名付きS3 POSTで本体を直接転送し、Railsは所有者・metadata・quotaをDBに保存する。ローカル開発はActive Storage multipartを維持する。
- 未完了のS3 uploadを大量発行して一時保存費用を増やす攻撃を抑えるため、DynamoDBでユーザーあたり10 upload/dayまで署名URLを許可し、pending objectは1日後にLifecycle削除する。
- `/api/v1/transactions`はフロント画面から利用されていない旧API。モデル、関連、初期化分岐が残っている。
- 登録、プロフィール変更、パスワード変更、ログアウトの失効APIが存在する。個人運用には登録公開を続ける必要がない。

## 3. 推奨するデプロイ構成

```text
Browser
  └─ CloudFront (HTTPS, static cache)
       ├─ /*       → private S3 frontend bucket (Next static export)
       └─ /api/*   → API Gateway HTTP API → Rails Lambda
                                                ├─ DynamoDB (monthly DB-window gate)
                                                ├─ Aurora PostgreSQL Serverless v2
                                                └─ S3 files bucket

Lambda is in private subnets; Aurora has no public endpoint.
S3/DynamoDB Gateway VPC endpoints; no NAT Gateway, ALB, RDS Proxy, or reader.
```

- `infra/`のAWS CDK (TypeScript)でCloudFront、S3、API Gateway、Lambda、VPC、Aurora、DynamoDB、IAM、必要な場合のWAFを管理する。Budgets通知とAWS Spend limitはアカウント事情に合わせて別途設定する。
- `/api/*`はCloudFrontからAPI Gatewayに転送する。Lambda側で秘密のorigin headerを定時間比較し、CloudFrontを通さない直接呼び出しを拒否する。headerはブラウザーのJavaScriptへ埋め込まない。
- CloudFrontのキャッシュ対象は静的ファイルのみ。認証済みAPIの応答・JWT・個人データはCloudFrontでキャッシュしない。
- S3のWebバケットは非公開にしCloudFront OACのみから読む。ユーザーファイルは別の非公開bucketとし、`pending/` objectはLifecycle ruleで1日後に削除する。
- LambdaはAuroraと同じVPC内に置く。S3/DynamoDBはGateway Endpointを使う。NAT Gatewayを作らない。
- DBはAurora PostgreSQL Express configurationをVPC内に作成し、自動作成されるServerless writer 1台を使う。`MinCapacity=0`、`MaxCapacity=1.0`、`SecondsUntilAutoPause=10800`、backup retention 1日。Express configurationではAWS/RDS service-owned keyによるstorage encryptionが自動設定されるため、`StorageEncrypted`やcustomer KMS keyは指定しない。Free PlanではExpress configurationが必須で、engine versionはAWSの既定値を使う。Express configurationは初期DB名を指定できないため、初期DB `postgres` に接続してmigration Lambdaが`lifehub_production`を作成してからmigrationを行う。DB subnet groupはSydney Regionの各AZにsubnetを持たせ、Express configurationからVPCへの移行を完了できるようにする。Reader、常時稼働RDS Proxy、定期DB health checkは作らない。
- Lambda function-level reserved concurrencyは設定しない。AWSアカウントには未予約枠を少なくとも10残す必要があり、低いアカウントquotaで予約数2〜3を指定するとfunction作成が拒否される。入口はAPI Gateway throttle、DB接続数はpool=1とDB window gateで抑える。
- LambdaはRuby 3.3 / Rails 7.2をLamby container runtimeで動かす。初回migrationはVPC内の専用Lambdaからdeploy scriptが一度だけ実行する。

新AWS account plan (`FREE`/`PAID`) はproject home Regionの外にregional resourceを作れず、CloudFront + WAFのようなus-east-1を要するcross-Region featureも使えない。deploy scriptはそのaccount planを検知し、全regional resourceとCloudFront stackをhome Regionに置く単一Region構成を使う。このmodeはCloudFront PAYG + WAFなしで、API Gateway throttleとDB window gateが主な抑制策になる。CloudFront Free flat-rate plan/WAFは適用しない。従来型のadvanced accountでは東京にCore、us-east-1にEdgeを作るmulti-Region構成を使え、eligibilityを確認した場合にだけCloudFront Free flat-rate + WAFをopt-inできる。[AWS project Region / CloudFront WAF restrictions](https://docs.aws.amazon.com/accounts/latest/reference/project-regions.html)、[supported services and cross-Region restrictions](https://docs.aws.amazon.com/accounts/latest/reference/supported-services-sign-up-new.html)、[CloudFront flat-rate plan eligibility and included features](https://docs.aws.amazon.com/us_en/AmazonCloudFront/latest/DeveloperGuide/flat-rate-pricing-plan.html)

AWSの現行home Region対応表では、日本の連絡先住所はAsia Pacific (Sydney) (`ap-southeast-2`)に割り当てられる。新しいProject accountで東京Regionを前提にせず、deploy前にAWS Settingsで実際のhome Regionを確認する。東京Regionが必要なら、advanced signup/feature activationの可否を確認する。home Regionの違いはレイテンシーと各サービスの料金試算にも影響する。[AWS project Region assignments](https://docs.aws.amazon.com/accounts/latest/reference/project-regions.html)

## 4. Auroraを起動・停止させる処理フロー

### 通常の画面アクセス

1. チュートリアル、ログイン画面、JS/CSSはS3/CloudFrontから返す。この通信だけではLambdaもAuroraも起動しない。
2. 認証済みデータがブラウザーキャッシュにあれば、古いタブを開く/画面を放置するだけではAPIを呼ばない。
3. 新規ログインや未キャッシュデータの読み込み、ユーザーの明示操作があると`/api/*`を呼ぶ。
4. Rails LambdaはDB接続前に月次DB利用枠を取得する。枠が取得できない場合は503/429相当を返し、Auroraへの接続を試みない。
5. 利用枠がある場合にだけ、Auroraへの接続を開いて認証・データ読み書きを行う。
6. Lambda request終了時の`ensure`相当の処理でActive Record接続をcheckout返却だけでなく切断し、Lambda実行環境内にDBソケットを残さない。poolは1、Web adapterの並列性も小さく保つ。
7. すべてのユーザー起点DB接続がなくなった後、Auroraが10,800秒アイドルになると0 ACUへ自動停止する。次のDB queryで自動再開するが、初回レスポンスは遅くなる可能性がある。

Auroraの自動停止は「開いているブラウザー」ではなく「Auroraへのユーザー接続」の有無で決まる。DBに接続するAPIが3時間以上呼ばれず、ユーザー接続も残っていない場合に停止を試みる。停止中のinstance capacity課金は止まるが、ストレージ等の費用は残る。自動停止の設定範囲は300〜86,400秒で、この構成では10,800秒（3時間）を指定する。[Aurora auto-pause仕様](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/aurora-serverless-v2-auto-pause.html)、[停止時間の設定範囲](https://docs.aws.amazon.com/AmazonRDS/latest/APIReference/API_ServerlessV2ScalingConfigurationInfo.html)

### ブラウザーを開きっぱなしにした場合

- Dashboardの60秒intervalはローカル時計表示の更新だけなので、現状でも単独ではDB queryをしない。
- 変更後はTanStack Queryの`refetchOnWindowFocus=false`、`refetchOnReconnect=false`、十分長い`staleTime`を設定し、画面フォーカスやWi-Fi復帰で勝手にqueryをしない。
- `refetchInterval`を設定しない。ログイン状態の定期確認、DB ping、RDS接続維持、Route53からのDB health queryも行わない。
- 更新はユーザーの明示的な「再読み込み」またはmutation時だけにする。タブを閉じる処理にDB停止を依存させない（ブラウザー終了通知は保証されない）。DB停止は接続切断とAurora auto-pauseに任せる。

## 5. 月次DB利用枠 (費用防衛ブレーカー)

API Gateway throttlingとWAF rate ruleだけでは厳密な月額制限にならない。攻撃者が低速に一回ずつ呼んでDBを5分ごとに起こすことも、複数IPに分散することもできる。DBへ触れる全リクエストをRails前段で遮断できる、アプリケーション固有の月次枠を設ける。

### 仕様案

- DynamoDB on-demandの小さなテーブルに、月ごとの利用slotと利用数を記録する。TTLは90日。
- slotはUTCの5分区間（`floor(epoch_seconds / 300)`）。同一slotの複数requestは同じ許可を再利用する。
- DB接続前に条件付き書き込みで新しいslotを予約する。新slot時は月合計をatomic/conditionalに1加算し、月上限を超えたら拒否。既存slotなら追加枠を消費しない。
- 1か月の既定上限は1,800 slot。これはAPI request数ではなく、DBへ触れるUTC 5分区間の数で、月平均60区間/日。
- 1,800 slotを各5分・1 ACUとして計算する$22.50（東京の参考単価$0.15/ACU-hour）は、5分だけ稼働すると仮定した単純値であり、3時間のpause待ちを反映しない。現在の料金予想や上限として使わない。
- 10,800秒の停止待ちは、5分slotの上限とは別にAuroraを最大3時間稼働させる。DB利用が3時間未満の間隔で続けば停止せず、月1,800 slotの枠だけではACU-hoursを上限化できない。slot枠は「DBを使い始める5分区間」の制限であり、請求額の上限ではない。
- 1,800 slotを使い切った後は、ログイン、一覧、CRUDを含め、Auroraを必要とするAPIを翌月まで閉じる。静的ページは引き続き閲覧可能にする。月$30を守る前提ではSpend limitなしでこの値を増やさない。
- 1日100回の静的ページ閲覧はAurora slotを消費しない。一方、認証済みAPIを異なる5分区間で1日100区間利用すると月3,000 slotとなり、既定1,800を超える。DBを使う操作が1日平均60区間以下なら枠内で動く。100区間/日のDB利用も許容する場合は、Spend limitを設定した上で枠を増やす。
- `/up`等のDBを使わない応答はDB枠を消費させない。ただし外部から常時pollしない。未知のAPI routeとproductionの旧multipart uploadはDB gate前に拒否する。
- 全DB接続endpointは同じgateを通す。認証前のsign-in/signupも例外にしない。login APIのみ別rate ruleを追加する。
- 競合するLambdaがslotを同時取得するため、DynamoDB transaction/conditional writeにより重複カウントと上限超過を防ぐ。単なる「読む→書く」処理は使わない。
- DynamoDB Gateway Endpointを使うため、gate目的でNAT Gatewayを追加しない。

この枠は「新しい5分区間でDBを使える回数」を制限する。10,800秒のpause待ち中に3時間未満の間隔でDB接続が続くとAuroraは起動状態を維持する。そのため、月1,800 slotの枠からAuroraの月額compute上限を計算できない。最大1 ACUで1か月連続稼働した場合のcompute上限目安は、対象Regionの1 ACU-hour単価 × 月の日数 × 24時間である。接続切断失敗・Auroraのpause不可状態・他サービス料金もslotだけでは止められない。100回/日の静的ページ閲覧は枠に影響しないが、100個/日の異なるDB利用区間は月3,000枠となり既定枠を超える。同じ5分区間内のAPI通信は1枠なので、実際の上限到達日はDB利用時刻に依存する。

## 6. 攻撃・費用急増を防ぐ層

### エッジとAPI

- advanced accountでCloudFront Free flat-rateを利用する場合、WAFに全API経路のIP単位rate-based ruleを設定し、loginとファイルupload startは個別に厳しく制限する。新AWS project accountの単一Region modeにはWAFがないため、API Gateway throttleとDB window gateが主な抑制策になる。公開登録はproductionで有効にし、登録リクエストもAPI Gateway throttleと月間DB利用枠の対象にする。
- API Gateway HTTP APIのstage/route throttleを低めのrateとburstで設定。まずrate 5 req/sec、burst 10程度を試験値とし、通常利用で429にならないか確認して調整する。
- Lambda reserved concurrencyは設定せず、API Gateway throttle 5 req/sec・burst 10程度、timeout 30秒、DB pool 1を初期値にする。Lambda account quotaを使い切った場合はLambda側でもthrottleされる。
- CloudFrontからのorigin共有ヘッダーがないAPI Gateway直接呼び出しはLambdaのDB接続前に拒否する。共有ヘッダーだけに認証を頼らず、ユーザーAPIはJWT認証を維持する。
- production API request bodyを1MB、一括スナップショットを100件、メモ検索語を200文字、S3 uploadを1ファイル100MB以下に制限する。無制限の一括更新は受け付けない。読み取り一覧は現在ページネーションしていないため、データが増えたら追加で上限を設ける。
- 未知のroute/HTTP methodとproductionの旧multipart uploadはDB gateより前に拒否する。登録は月間DB利用枠のgateを通す。通常APIのJWT検証にはDB接続が必要。
- APIレスポンスの無限retryを避ける。429/503をクライアントで自動連打しない。

AWS WAF rate ruleはIP等の集約キーで高頻度リクエストを抑えるが、正確な回数上限を保証する機能ではない。[WAF rate rule caveat](https://docs.aws.amazon.com/waf/latest/developerguide/waf-rule-statement-type-rate-based-caveats.html) API Gateway throttleもbest effortであり、確実な月間request上限ではない。[HTTP API throttling](https://docs.aws.amazon.com/us_en/apigateway/latest/developerguide/http-api-throttling.html) Lambda reserved concurrencyは実行数上限に使える一方、アカウントquotaから予約分を差し引くため、AWSは10以上の未予約枠を要求する。この新規アカウントでは予約設定を外す。[Lambda reserved concurrency quotas](https://docs.aws.amazon.com/lambda/latest/dg/configuration-concurrency.html)

### 監視と緊急遮断

- AWS Budgetsは実費$10、$20、$25、予測$25でメール/SNS通知する。CDK stackはbudgetを作らない。Billingデータ反映は遅れるので、リアルタイム遮断装置として扱わない。
- CloudWatch alarm: `ServerlessDatabaseCapacity`が0より大きい状態が想定外に続く、Lambda throttles/errorsが増える、DynamoDB slot上限が近づく、API 4xx/5xxが急増する場合に通知。
- 緊急遮断手順を運用runbookに記載: API Gateway routeをdisableし、DBを必要とする新規requestを止める。
- 月次DB利用枠を自動でリセットする日時とタイムゾーンはUTCで固定し、画面/通知ではJSTで表示する。
- CloudWatch Logs保持期間を7日。ログ本文にJWT、個人資産、メモ本文、署名付きS3 URLを記録しない。

Budgets通知が実際に届く前に急増料金が発生する可能性がある。AWSの現行Spend limitが対象アカウントで使える場合は、LifeHubプロジェクトに月$30を設定する。Spend limitは新しいAWS利用体験で作成された一部アカウント向けで、有料プランが必要。上限到達時にプロジェクトのresourceを停止し、税抜き料金に適用される一方、AWS creditsは上限計算から除外される。90日以内に再開しないとプロジェクトデータが削除されるため、restore/backup手段を確認する。利用できない既存アカウントでは、Budgetsとslot gateを併用しても請求の絶対上限にはならない。

## 7. 実装したDBアクセス削減と機能制限

### 第一優先: DB wake回数を減らす

1. TanStack Queryは`staleTime=15分`、focus/reconnect再取得なし、retryは1回。定期pollingは追加しない。
2. auth storeに画面表示用userをtokenとともに保存する。ユーザー権限の判断とJWT失効確認はRails側で行う。localStorageを使う現在のXSSリスクは残る。
3. Dashboard専用`GET /dashboard`を追加し、初期表示の4 requestを1 requestにまとめる。DB query数や認証queryが消えるわけではない。
4. メモ検索を400ms debounceにする。IndexedDB永続cacheは個人データの端末残存リスクがあるため導入しない。

### 第二優先: 公開面・不要APIを減らす

- 新規ユーザー登録はproductionとdevelopmentの両方で有効にする。公開登録のDB負荷はAPI Gateway throttleと月間DB利用枠で抑制する。
- ログアウトはブラウザーのtoken/user cacheを消すだけに変更する案を検討する。サーバーのJWT失効を捨てると、盗難済みtokenが最大7日有効になるため、JWT寿命を短くする（例: 1〜8時間）かHttpOnly cookie/refresh tokenに置き換える。これは明確なセキュリティ低下なので合意後に実施する。
- 現在のUIで使われていない旧`transactions` API/model/tableとreset対象を廃止候補にする。削除前に本番データ移行・バックアップを確認し、tableはmigrationで削除する。既存テーブルをschema.rb手編集で消さない。
- テーマ、文字サイズ、最近の操作履歴はすでにブラウザー保存なのでDBへ移さない。
- profile/password変更を不要と判断すればSettings画面とAPIを縮小する。アカウント復旧が必要かを先に判断する。

### Filesの扱い

- ファイルが転職活動の証憑/資料として必要なら機能を残し、Active Storage経由のmultipartをやめてS3 presigned upload/downloadにする。ファイル本体の転送はS3へ直結させる。
- Active StorageはDBにblob/attachment metadataを保存するため、presigned uploadだけではAuroraアクセスがなくならない。DBを使わないことを優先する場合は、Files機能を一旦削除するか、専用のS3 object key + metadata manifestに置換する必要がある。
- S3 manifest方式では、ユーザーprefixの分離、所有者確認、署名URLの短い有効期限、最大ファイル数/総byte quota、削除整合性を別途実装する。Rails/DBの利用を完全に外す場合は、JWTのstateless検証に伴う失効・アカウント停止の弱体化を受け入れる必要がある。
- production uploadは署名付きPOSTのpolicyで要求したbyte sizeと一致する1ファイル100MB以下にし、拡張子を限定する。DynamoDBでユーザーあたり署名URL発行を10回/日にし、S3 bucketは非公開、署名POSTは5分、download URLは15分、1ユーザー50ファイル・合計100MBを上限にする。未完了のpending objectは1日後にLifecycle削除する。UI側の検査だけに依存しない。
- productionのActive Storage routesとRails multipart uploadは無効にする。ファイルの一覧・quota・所有者認可・metadataは引き続きAuroraを使うため、この変更だけでFilesをDB-freeにはしない。

## 8. Auroraの停止を邪魔しない実装要件

- API/migration Lambdaの各request/operation完了後にActive Recordの全connectionを確実にclose/disconnectする。Lambda環境のfreeze/thawでpool接続が残る構成を禁止する。
- `RAILS_MAX_THREADS=1`、DB pool=1を起点にする。Lambda reserved concurrencyはAWS新規アカウントのquota制約で設定せず、API Gateway throttleとDB gateを使う。Rails/Puma/Web Adapterのworker/thread数を必要最小限にする。
- Lambda外の定期処理、スケジュール実行、外形監視、SQL health probeからDBへ接続しない。
- RDS Proxyを初期構成に加えない。DB proxyがDB connectionを保持する構成は自動pause条件を阻害し得るうえ、追加料金も生む。
- DB接続先をpublicにしない。Lambda security groupからAurora security groupの5432/TCPだけ許可する。
- Aurora Express configuration、VPC networking有効、Internet access gateway無効、min 0 ACU、10,800 secondsをCloudFormation/CDK synth後に確認する。Express configurationはengine versionを個別指定できない。デプロイ後、DB APIアクセス→接続切断→10,800秒超→`ServerlessDatabaseCapacity=0`になることを確認する。
- Pause中の最初のqueryは遅延またはtimeoutの可能性がある。API応答待ちが3秒を超えたらフロント全体にDB接続中の案内を出し、画面遷移やDB確認用APIを増やさずに待てるようにする。Queryは1回retryし、API Gateway/Lambdaの502/504は再試行案内を表示する。`/me`復元時の一時的な通信失敗ではログイン状態を消さず、手動再試行を表示する。古い認証tokenで送ったrequestの401応答は、新しいログイン状態を消さない。dashboard、memos、filesにもエラー表示を出す。短い間隔の自動連打はしない。

## 9. 概算料金とquota初期値

仮定: 100回/日のサイト閲覧。静的ファイル閲覧だけならDB slotは使わず、DB API利用が平均60区間/日を超える場合は既定quotaに達する。参考計算ではAurora PostgreSQL東京の単価を$0.15/ACU-hour、Writer 1台、max 1 ACUとして使う。この単価は全Region共通ではない。新AWS Project accountはhome RegionがSydneyになる場合があるため、選択したRegionの価格でdeploy直前にAWS Pricing Calculatorを再確認する。

| 費目 | 月額の初期目安 | 制御方法 |
|---|---:|---|
| Aurora compute | DBへの接続頻度次第。1日1回の利用なら最大約90〜93 ACU-hours/月、3時間未満の間隔で利用が続けば1 ACUで月720〜744 ACU-hoursの可能性 | max 1 ACU、10,800秒pause。1,800 slotはcompute時間の上限ではない |
| Aurora storage/I/O/backup | 数十セント〜数ドル程度の想定。データ量依存 | 不要データ整理、バックアップ保持を確認 |
| Secrets Manager | 1 secretで約$0.40/月 + API calls | DB credential 1件。作成後もsecretが残る |
| Lambda | 想定API量なら少額または無料枠内見込み | reserved concurrency、timeout、Lambda無料枠 |
| API Gateway | 数千〜3万request/月程度なら少額の見込み。リージョン価格と既存account条件はCalculatorで確認 | WAF/API throttle、DB slot gate |
| CloudFront + S3 static | advanced accountでFree flat-rateが使えれば$0/月。新AWS project accountはPAYGで低トラフィック料金が発生 | deploy modeとplan eligibilityに応じて選択 |
| S3 files、ログ、転送 | 利用内容次第 | upload上限、private bucket、7日ログ保持 |

表の時間は、Auroraが最大1 ACUで稼働した場合の上限目安であり、Sydneyの実単価を掛けた請求見積もりではない。1日1回の利用で前回の停止後に再利用すると、1回あたり最大3時間のpause待ちが月30〜31回発生する。DB利用を3時間未満の間隔で続ければ、月1,800 slotを消費しきる前でもAuroraをほぼ連続稼働させられる。静的ページ閲覧だけならslotを使わず、同じ5分区間の複数APIは1枠を共有する。AWS Spend limitが設定できない場合、アプリquotaだけで請求額を保証できない。

運用終了後に1日1回使う場合、3時間のpause待ちだけでcomputeは最大約90〜93 ACU-hours/月（30〜31日 × 3時間 × 最大1 ACU）となる。実際の容量と接続時刻によって変わる。Secrets Manager、Aurora storage/I/O、S3、logs、CloudFront PAYG等も加わるため、以前の300秒設定を前提とした「月$1前後」の目標はこの設定では期待できない。ドメイン料、税、他AWS resourceは含めない。

## 10. 月$30の絶対保証に関する判断

### この設計で強く抑えられるもの

- Aurora接続がある間だけDB computeを課金させ、3時間無接続で停止する。
- 月1,800の5分DB利用slotを使い切ったら追加APIのAurora接続を拒否する。これはDBの起動機会制限であり、3時間pauseでは厳密なACU時間制限にならない。
- 1 ACU maxでDBの瞬間的なcompute rateを抑える。
- 同時Lambda数、API rate、payload size、S3 object容量を制限し、単純な連打・巨大upload・parallel spikeの影響を下げる。
- open browser/client pollingを無くす。

### AWS Spend limitが利用可能な場合

AWS SettingsでLifeHub専用projectを作成できるPaid Planなら、月額Spend limitを設定する。Spend limitは税抜き金額に適用され、AWS creditsを上限計算に含めない。最小値は$20またはAWSの保守的な利用額見積もりの大きい方なので、$30を設定できるか確認する。上限到達時はproject全resourceが停止し、アプリも利用停止する。任意設定の「Pause top cost drivers」も有効化し、90日以内に再開しない場合のproject data削除条件を確認してAurora/S3の独立backupを保管する。

この機能は新しいAWS体験のPaid Plan向けで、既存の通常AWS accountでは設定できない。AWS Free Planはcreditsを使い切るか6か月が経過すると閉鎖されるため、長期運用にはPaid Plan等へ移行する。Free Planのcreditsは新しいAWS体験のFree/Paid両Planで提供されるが、Spend limit額の算出には含まれない。

### Spend limitがない場合に請求額を完全に保証できない理由

- Budget通知には反映遅延がある。API Gateway throttlingとWAF rate-based ruleはbest effortで、厳密な上限ではない。
- 月次slotはACU-hoursを直接測っていない。10,800秒pause待ち中にDB接続が続くと、Auroraが連続稼働する可能性がある。
- Lambda connection cleanupが壊れた場合、Auroraは想定より長く起動したままになり得る。
- S3転送、既存AWSリソース、CloudWatch Logs、税、リージョン単価/価格変更等はDB slot countだけでは制御しない。
- 分散攻撃はIP単位rate ruleを回避し、許可枠を先に使い切って正規ユーザーの利用を止められる。これは「クレジット防衛を優先してサイトを閉じる」fail-closedの動作。

本番開始前に、AWS Spend limitが設定できるか確認する。利用できない場合はBudgets通知とCloudWatch監視を追加し、緊急停止runbookを用意する。Budgets、WAF、API throttle、Lambda account concurrency、月次slotのいずれも、アカウント総請求額を単独で完全保証する装置ではない。絶対上限が必要ならSpend limitを必須条件にし、利用できないAWS accountではdeployしない判断が最も安全。

## 11. 実装状態とAWS deploy

コードとCDKは実装済みだが、AWS resourceはまだ作成していない。次の手順はAWSアカウントと請求に影響するため、deploy時に実行する。

1. Docker、Node.js 22以降、AWS CLI v2を用意し、target accountでAWS credentialsを設定する。
2. AWS SettingsでSpend limitを設定できるか確認する。Paid PlanならLifeHub projectに希望する上限を設定し、「Pause top cost drivers」も検討する。最低設定額またはAWSの見積もりが$30を超える場合、Spend limitでは月$30を保証できない。使えないaccountではBudgets通知は硬い上限にならないため、Auroraを使わない設計へ変えるか、$30の保証がないことを受け入れる。
3. deploy scriptの`auto` modeはAWS Free Tier APIからaccount planを取得する。新AWS `FREE`/`PAID` project accountならAWS Settingsのproject home Regionを`LIFEHUB_AWS_REGION`に設定し、単一Region + CloudFront PAYG + WAFなしを使う。従来型accountは`LIFEHUB_AWS_MODE=advanced`を明示し、東京 + us-east-1でdeployする。CloudFront Free flat-rate + WAFはadvanced accountでeligibilityを確認した場合だけopt-inする。
4. `RAILS_MASTER_KEY`と`DEVISE_JWT_SECRET_KEY`を環境変数で用意し、`infra/bin/deploy.sh`を実行する。このリポジトリには暗号化credentials fileがないため、`RAILS_MASTER_KEY`のランダム値をproductionの`SECRET_KEY_BASE`としても使う。secret値をshell historyやGitへ保存しない。
5. scriptは失敗状態のLifeHubCore/LifeHubEdge stackをbuild前に検出する。まだstackがない場合は、以前の失敗deployで残りうるS3 bucket、DynamoDB table、Secrets Manager secret、CloudWatch log group、Aurora clusterの名前衝突をAWS作成前に確認する。Next static export後、CoreとEdgeの各RegionをCDK bootstrapしLifeHubCoreをdeployする。Aurora Express configurationはprivate VPCへの移行が非同期なので、migration Lambdaより前にRDS status=`available`、`VPCNetworkingEnabled=true`、`InternetAccessGatewayEnabled=false`になるまで待つ。条件を満たさない場合はmigrationとEdge deployを止める。migration LambdaはRails `db:create`で`lifehub_production`を作ってから`db:migrate`を実行し、その後LifeHubEdgeをdeployする。既定1,800 slotを超える値は、Spend limit設定後に`LIFEHUB_ALLOW_DB_WINDOW_LIMIT_ABOVE_DEFAULT=true`を明示しないとdeployを拒否する。静的buildはGoogle Fontsへの接続を必要としない。
6. CDK deploy前に`npm ci`とTS build、frontend buildが通ることを確認する。DB変更は既存APIとの互換を保つexpand/contract migrationにする。
7. AWSへdeployした後、CloudFront Free flat-rate + WAFをopt-inしたadvanced modeではWAF/API throttle、それ以外ではAPI throttle、DB-window gate、JWT、file upload/downloadを確認する。Auroraが10,800秒アイドル後に0 ACUへ戻ることをCloudWatch/RDS metricで確認する。
8. AWS Budgets通知、CloudWatch alarm、月次slot枠、Spend limitを見直す。BudgetとalarmはこのCDK codeでは作成されない。

2026-12-24 (JST) に `infra/bin/deploy.sh` で本番更新を完了した。LifeHubCoreとLifeHubEdgeは`UPDATE_COMPLETE`、Auroraは`available`、`MinCapacity=0`、`MaxCapacity=1`、`SecondsUntilAutoPause=3600`。APIとmigration Lambdaは`Active` / `Successful`で、deploy script内のmigrationも完了した。infra TypeScript build、CDK synth、frontend production buildを実行した。RSpec等のテストは未実行。Aurora設定後もDB停止前の最大1時間はcomputeを使う可能性があり、月1,800 slot gateはACU-hoursや請求額の上限ではない。詳細はREADMEの「AWS deploy」を参照。

2026-12-26 (JST) にAurora auto-pauseを10,800秒へ更新した。AWSの変更セットはDatabaseを置換なしで変更し、実行後にLifeHubCoreとLifeHubEdgeは`UPDATE_COMPLETE`、Auroraは`available`、`MinCapacity=0`、`MaxCapacity=1`、`SecondsUntilAutoPause=10800`。今回は本番のCloudFormationテンプレートを起点に停止秒数だけを変えたため、作業中の管理者機能などアプリコードはデプロイしていない。API / migration Lambdaのコード更新とDB migrationも実行していない。1日1回の利用でもpause待ちが最大3時間ずつあり、最大1 ACUなら約90〜93 ACU-hours/月になり得る。

## 12. エージェント向け変更対象一覧

### 実装対象

- Frontend: conditional static export、client-side auth guard、Query caching、Dashboard API consolidation、memo debounce、S3 presigned POST/download UI.
- Rails: DDB monthly DB-window gate、unknown route pre-rejection、Lambda request後connection cleanup、production multipart/ActiveStorage route disable、S3 direct file metadata endpoints、DB migration handler. 公開登録はAPI Gateway throttleとDB window gateにより制限する。
- Infra: private S3 frontend + OAC、アカウント種別に応じたCloudFront Free plan/WAFまたはPAYG、API Gateway HTTP API、Rails/migration Lambdas、isolated VPC、Aurora min0/max1/10800s、DynamoDB window table、Gateway VPC endpoints、secrets, log retention.
- 対象外: AWS resourceの作成、AWS Budget/Spend limitのアカウント設定、既存`transactions` model/tableの削除、GitHub Actions deploy。

## 13. AWS参照資料

- [AWS projectのhome RegionとCloudFront/WAFのcross-Region制限](https://docs.aws.amazon.com/accounts/latest/reference/project-regions.html)
- [AWS新account planで利用可能なservice / cross-Region制限](https://docs.aws.amazon.com/accounts/latest/reference/supported-services-sign-up-new.html)
- [AWS Free/Paid Planのcreditと有効期間](https://docs.aws.amazon.com/us_en/awsaccountbilling/latest/aboutv2/free-tier-plans.html)
- [AWS Spend limitの最低額、creditの扱い、到達時のproject停止](https://docs.aws.amazon.com/accounts/latest/reference/create-spend-limit.html)
- [Aurora Serverless v2 auto-pause / open connection条件](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/aurora-serverless-v2-auto-pause.html)
- [Aurora Serverless v2 min/max/自動停止時間設定](https://docs.aws.amazon.com/AmazonRDS/latest/APIReference/API_ServerlessV2ScalingConfigurationInfo.html)
- [Aurora料金（ACU-second課金、リージョン別）](https://aws.amazon.com/rds/aurora/pricing/)
- [Secrets Manager料金（secret-month + API calls）](https://aws.amazon.com/secrets-manager/pricing/)
- [Lambda料金/free tier](https://aws.amazon.com/lambda/pricing/)
- [API Gateway HTTP API throttlingはbest effort](https://docs.aws.amazon.com/us_en/apigateway/latest/developerguide/http-api-throttling.html)
- [Lambda reserved concurrencyは最大同時実行数を制御](https://docs.aws.amazon.com/lambda/latest/dg/configuration-concurrency.html)
- [AWS WAF rate-based ruleの精度上の注意](https://docs.aws.amazon.com/waf/latest/developerguide/waf-rule-statement-type-rate-based-caveats.html)
- [CloudFront Free flat-rate plan](https://docs.aws.amazon.com/us_en/AmazonCloudFront/latest/DeveloperGuide/flat-rate-pricing-plan.html)
- [CloudFormationでCloudFront flat-rate planを適用](https://docs.aws.amazon.com/AWSCloudFormation/latest/TemplateReference/aws-resource-pricingplanmanager-subscription.html)
- [S3 POST policyのcontent-length-range](https://docs.aws.amazon.com/AmazonS3/latest/developerguide/sigv4-HTTPPOSTConstructPolicy.html)
- [Aurora Serverless v2東京リージョン参考価格](https://www.issoh.co.jp/tech/details/17844/) — AWS Price List由来の二次資料。実装前にAWS公式Pricing Calculator/Price Listで再計算する。
