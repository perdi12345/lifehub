# LifeHub AWS低コスト運用・改修設計書

- 作成日: 2026-12-14 (JST)
- 状態: 設計案。アプリケーションコード・AWS環境には未適用
- 対象: 直近の「静的フロント + API Gateway/Lambda + Aurora Serverless v2」案を、DB起動抑制と月額上限防衛を加えて具体化
- 前提: 過去のEC2/S3/RDS環境は閉鎖済み。今回の設計は新しいAWS環境を作る

## 1. 目的と決定

LifeHubを転職活動中は最大で約100訪問/日、終了後はほぼ自分だけで継続利用する。通常時は月$1前後を目標にし、活動中はAWSクレジットを利用しながら月$30を超えないよう強く制御する。

推奨する第一段階は、静的配信 + Lambda Rails API + Aurora Serverless v2を維持し、次の原則を実装すること。

1. ブラウザーが画面を開いているだけではAPI通信を発生させず、Auroraを起こさない。
2. DB接続を要求単位で閉じ、アイドル後300秒でAuroraが自動停止できるようにする。
3. DBに触れるリクエストは、DB接続より前に月次の「5分利用枠」を取得する。枠が尽きたらDBへ接続せず拒否する。
4. Auroraの最大容量を0.5 ACUに固定し、通常運用中のDB計算費を抑える。性能不足時だけ、月額への影響を理解したうえで上限を変更する。
5. 予算通知、APIレート制限、CloudFront/WAFを重ねる。ただしAWS Budgetsやレート制限はそれ自体では請求額の厳密な上限ではない。

月$30を請求書上で絶対保証するAWSサービス設定はない。以下の利用枠は主な変動費であるAurora計算時間を制限するフェイルクローズ設計であり、リージョン料金、ログ、データ転送、AWS側の障害や設定ミスまで含む全請求額の絶対保証ではない。月額の厳密な上限が必須ならAuroraを採用せず、別のデータ設計にする必要がある（「10. 上限の限界と判断条件」参照）。

## 2. 現在のコードを調査した結果

### フロントエンド

- `frontend/next.config.ts`: `output: "standalone"` とAPI rewriteを使う。S3静的ホスティング向けのexportではない。
- `frontend/src/middleware.ts`: 認証cookieを使って画面遷移を判定する。静的exportにNext middlewareは含められないので、クライアント側の画面ガードへ移す必要がある。
- `frontend/src/components/QueryProvider.tsx`: TanStack Queryの`staleTime`は1分。`refetchOnWindowFocus`と`refetchOnReconnect`は未指定のため既定値が使われ、古い画面に戻る/ネットワーク復帰する操作がAPI再取得につながり得る。`retry: 1`もエラー時に余分な呼び出しを行う。
- `frontend/src/components/auth/AuthProvider.tsx`: 認証状態を復元する際、永続化しているユーザー情報がないため、ページ再読み込み時に`GET /me`を呼ぶ。
- `frontend/src/app/dashboard/page.tsx`: 初回表示に資産・全スナップショット・メモ・ファイルの4 query hookを使う。各hookが別API endpointを呼ぶ。ページ内の60秒intervalは表示日付を更新するだけで、API pollingではない。
- `frontend/src/hooks/useApi.ts`: CRUDはAPIを使い、成功後に関連queryをinvalidateする。検索入力は`q`ごとに別queryとなり、キー入力ごとに検索通信が増える可能性がある。
- `frontend/src/stores/preferencesStore.ts`と`activityLogStore.ts`: テーマ、メモ文字サイズ、最近の操作履歴はすでにlocalStorage保存であり、DBを使わない。

### Rails API / DB

- 通常APIは`ApplicationController`で`authenticate_user!`を実行し、JWTのユーザーをDBから特定する。認証済みの読み取りでもDB接続は必要。
- production DB poolの既定は5。Lambdaでは並列実行環境ごとに最大5接続を持ち得るため過大。Lambda同時実行数と合わせて縮小する。
- Devise JWTは7日有効で、`jti`による失効状態をDBに保存する。ログアウトも失効APIを呼ぶ。
- Railsの`/up`はDBを呼ばない簡易応答。ただし外部監視から常時Lambdaを呼ぶ必要はない。将来ヘルスチェックを追加する場合もDB queryはさせない。
- FilesはActive Storageの添付メタデータをPostgreSQLに保存し、現在はファイル本体もRails multipart API経由。
- `/api/v1/transactions`はフロント画面から利用されていない旧API。モデル、関連、初期化分岐が残っている。
- 登録、プロフィール変更、パスワード変更、ログアウトの失効APIが存在する。個人運用には登録公開を続ける必要がない。

## 3. 推奨するデプロイ構成

```text
Browser
  └─ CloudFront Free plan (HTTPS, static cache, WAF/rate rules)
       ├─ /*       → private S3 frontend bucket (Next static export)
       └─ /api/*   → API Gateway HTTP API → Rails Lambda
                                                ├─ DynamoDB (monthly DB-window gate)
                                                ├─ Aurora PostgreSQL Serverless v2
                                                └─ S3 files bucket

Lambda is in private subnets; Aurora has no public endpoint.
S3/DynamoDB Gateway VPC endpoints; no NAT Gateway, ALB, RDS Proxy, or reader.
```

- `infra/`にAWS CDK (TypeScript)を追加し、CloudFront、S3、API Gateway、Lambda、VPC、Aurora、DynamoDB、IAM、CloudWatch/Budgetsをコードで一元管理する。
- `/api/*`はCloudFrontからAPI Gatewayに転送する。同一オリジン配信にしてCORSを狭め、CloudFront/WAFを通さないAPI Gateway直アクセスはLambda側のオリジン共有ヘッダー検査で拒否する。オリジン共有ヘッダーはフロントJavaScriptや応答に出さない。
- CloudFrontのキャッシュ対象は静的ファイルのみ。認証済みAPIの応答・JWT・個人データはCloudFrontでキャッシュしない。
- S3のWebバケットは非公開にし、CloudFront OACのみから読む。ユーザーファイルは別バケットまたは別prefixで分離し、Block Public Accessを有効にする。
- LambdaはAuroraと同じVPC内に置く。S3/DynamoDBはGateway Endpointを使う。NAT Gatewayを作らない。
- DBはAurora Serverless v2のWriter 1台、`MinCapacity=0`、`MaxCapacity=0.5`、`SecondsUntilAutoPause=300`から開始。自動停止対応のAurora PostgreSQL engine versionを選ぶ。Reader、常時稼働RDS Proxy、定期DB health checkは作らない。
- Lambda reserved concurrencyは初期値2〜3。reserved concurrencyは同時DB接続数を抑え、設定自体に追加料金はない。
- LambdaはRuby 3.3 Rails APIをLambda Web AdapterまたはLamby相当で動かす方式を採用候補とする。採用前にRails 7.2、pg、Active Storage、画像処理gem、起動時間、DB接続後処理の実機検証が必要。

CloudFrontの現行Free planは月100万リクエスト・100GB転送を標準利用枠とし、静的配信の低コスト化に向く。ただし、利用枠・プラン条件はデプロイ時に確認する。[CloudFront flat-rate plan](https://docs.aws.amazon.com/us_en/AmazonCloudFront/latest/DeveloperGuide/flat-rate-pricing-plan.html)

## 4. Auroraを起動・停止させる処理フロー

### 通常の画面アクセス

1. チュートリアル、ログイン画面、JS/CSSはS3/CloudFrontから返す。この通信だけではLambdaもAuroraも起動しない。
2. 認証済みデータがブラウザーキャッシュにあれば、古いタブを開く/画面を放置するだけではAPIを呼ばない。
3. 新規ログインや未キャッシュデータの読み込み、ユーザーの明示操作があると`/api/*`を呼ぶ。
4. Rails LambdaはDB接続前に月次DB利用枠を取得する。枠が取得できない場合は503/429相当を返し、Auroraへの接続を試みない。
5. 利用枠がある場合にだけ、Auroraへの接続を開いて認証・データ読み書きを行う。
6. Lambda request終了時の`ensure`相当の処理でActive Record接続をcheckout返却だけでなく切断し、Lambda実行環境内にDBソケットを残さない。poolは1、Web adapterの並列性も小さく保つ。
7. すべてのユーザー起点DB接続がなくなった後、Auroraが300秒アイドルになると0 ACUへ自動停止する。次のDB queryで自動再開するが、初回レスポンスは遅くなる可能性がある。

Auroraの自動停止は「開いているブラウザー」ではなく「Auroraへのユーザー接続」の有無で決まる。ユーザー接続が1つでも残ると停止しない。停止中のinstance capacity課金は止まるが、ストレージ等の費用は残る。自動停止は0 ACUと300秒以上のアイドル設定が必要。[Aurora auto-pause仕様](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/aurora-serverless-v2-auto-pause.html)、[300秒の下限](https://docs.aws.amazon.com/AmazonRDS/latest/APIReference/API_ServerlessV2ScalingConfigurationInfo.html)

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
- 1か月の初期上限は3,000 slot。Aurora max 0.5 ACU、300秒pauseと組み合わせ、1 ACU-hour単価を約$0.15と置く概算で、3,000 × 5分 × 0.5 ACU = 125 ACU-hour、約$18.75のDB計算枠となる。リージョン単価はCDK確定前にAWS Pricing Calculator/Price Listで再確認する。
- 3,000 slotを使い切った後は、ログイン、一覧、CRUDを含め、Auroraを必要とするAPIを翌月まで閉じる。静的ページは引き続き閲覧可能にする。必要なら管理者が手動で月枠を増やすが、変更履歴を残す。
- `/up`等のDBを使わない応答はDB枠を消費させない。ただし外部から常時pollしない。
- 全DB接続endpointは同じgateを通す。認証前のsign-in/signupも例外にしない。login APIのみ別rate ruleを追加する。
- 競合するLambdaがslotを同時取得するため、DynamoDB transaction/conditional writeにより重複カウントと上限超過を防ぐ。単なる「読む→書く」処理は使わない。
- DynamoDB Gateway Endpointを使うため、gate目的でNAT Gatewayを追加しない。

この枠は「DBを起こす機会」を抑える設計で、単にAPI request数を数えるより、Dashboardの複数API呼び出しをひとつの5分利用区間として扱える。Lambdaの接続切断が失敗してAuroraが停止しない場合までは、この枠だけで自動強制停止できない。そのため接続切断検証、Auroraメトリクス監視、緊急遮断手順も必須。

## 6. 攻撃・費用急増を防ぐ層

### エッジとAPI

- CloudFront/WAFに全API経路のIP単位rate-based ruleを設定し、`/api/v1/auth/sign_in`と`/api/v1/auth`（登録を残す間）にはより厳しい個別閾値を設定する。
- API Gateway HTTP APIのstage/route throttleを低めのrateとburstで設定。まずrate 5 req/sec、burst 10程度を試験値とし、通常利用で429にならないか確認して調整する。
- Lambda reserved concurrency 2〜3、timeout 30秒程度、DB pool 1を初期値にする。高い負荷はスロットルし、Aurora接続数を限定する。
- CloudFrontからのorigin共有ヘッダーがないAPI Gateway直接呼び出しはLambdaのDB接続前に拒否する。共有ヘッダーだけに認証を頼らず、ユーザーAPIはJWT認証を維持する。
- request bodyの最大サイズ、JSON配列件数、検索文字列長、ページサイズ、アップロードサイズを制限する。無制限の検索/一括更新は受け付けない。
- 不正なJWT、存在しないID、パラメータ不正をDBより前に可能な範囲で拒否する。Rubyの認証処理は必要だが、未知のroute/HTTP methodはDBを開く前に404/405にする。
- APIレスポンスの無限retryを避ける。429/503をクライアントで自動連打しない。

AWS WAF rate ruleはIP等の集約キーで高頻度リクエストを抑えるが、正確な回数上限を保証する機能ではない。[WAF rate rule caveat](https://docs.aws.amazon.com/waf/latest/developerguide/waf-rule-statement-type-rate-based-caveats.html) API Gateway throttleもbest effortであり、確実な月間request上限ではない。[HTTP API throttling](https://docs.aws.amazon.com/us_en/apigateway/latest/developerguide/http-api-throttling.html) Lambda reserved concurrencyは実行数の上限として使えるが、API Gateway等の呼び出し料金を0にする機能ではない。[Lambda reserved concurrency](https://docs.aws.amazon.com/lambda/latest/dg/configuration-concurrency.html)

### 監視と緊急遮断

- AWS Budgets通知: 実費$10、$20、$25、予測$25でメール/SNS通知。Billingデータ反映は遅れることがあるため、リアルタイム遮断装置として扱わない。
- CloudWatch alarm: `ServerlessDatabaseCapacity`が0より大きい状態が想定外に続く、Lambda throttles/errorsが増える、DynamoDB slot上限が近づく、API 4xx/5xxが急増する場合に通知。
- 緊急遮断手順を運用runbookに記載: API Gateway routeをdisable、またはLambda reserved concurrencyを0へ変更し、DBを必要とする新規requestを止める。reserved concurrency 0は関数の処理を止める機能として提供される。
- 月次DB利用枠を自動でリセットする日時とタイムゾーンはUTCで固定し、画面/通知ではJSTで表示する。
- CloudWatch Logs保持期間を7日。ログ本文にJWT、個人資産、メモ本文、署名付きS3 URLを記録しない。

Budgets通知が実際に届く前に急増料金が発生する可能性がある。必要ならBudgets actionは補助的に設定できるが、主な遮断はAPIの月次枠とLambda concurrencyで行う。

## 7. 機能削減・DBアクセス削減の変更候補

### 第一優先: DB wake回数を減らす

1. `frontend/src/components/QueryProvider.tsx`
   - `staleTime`を1分から15〜30分へ延長。
   - `refetchOnWindowFocus: false`、`refetchOnReconnect: false`を明示。
   - 読み取りデータは失敗時に自動retryしないか、最大1回のままbackoffを長くする。
   - `refetchInterval`は導入しない。
2. `frontend/src/components/auth/AuthProvider.tsx`と`authStore.ts`
   - UI表示用の`user`も永続化し、通常の再読み込みで`GET /me`を必須にしない。
   - JWT期限とAPIの401を認証判定に使う。キャッシュのユーザー名/emailは表示用に限り、アクセス権判断は常にAPI側で行う。
   - 現行のJWTはlocalStorage保存のため、user payload保存を増やす前に共有端末リスクを文書化する。より安全なHttpOnly cookie方式へ移す場合はセキュリティ改善とDB接続回数削減を別々に評価する。
3. `frontend/src/app/dashboard/page.tsx`と`frontend/src/hooks/useApi.ts`
   - Dashboardで`useFiles()`を常時呼ばない。ファイル数が必要ならFilesページを開いた時に取得するか、ローカルcacheから表示する。
   - 資産、snapshot、memoの必要な初期データをひとつの`GET /dashboard`にまとめる案を検討し、RailsのDB接続/Lambda cold startを一回にまとめる。API統合でSQL query数そのものがなくなるわけではない。
   - メモ検索はdebounce 300〜500ms、最小文字数、前回検索queryの再利用を設定する。
4. query cacheをIndexedDBへ永続化する案は、端末再起動後も表示できDB起動を抑える。ただし資産/メモを端末に残すプライバシーリスクと、複数端末の古いデータ表示を許容できる場合にのみ採用する。初期実装はsession内cacheを優先する。

### 第二優先: 公開面・不要APIを減らす

- 新規ユーザー登録は公開停止し、必要なアカウントは管理者が一度だけ作成する。`/auth/register`画面、Rails registration route/controllerを廃止または管理用に閉じる。
- ログアウトはブラウザーのtoken/user cacheを消すだけに変更する案を検討する。サーバーのJWT失効を捨てると、盗難済みtokenが最大7日有効になるため、JWT寿命を短くする（例: 1〜8時間）かHttpOnly cookie/refresh tokenに置き換える。これは明確なセキュリティ低下なので合意後に実施する。
- 現在のUIで使われていない旧`transactions` API/model/tableとreset対象を廃止候補にする。削除前に本番データ移行・バックアップを確認し、tableはmigrationで削除する。既存テーブルをschema.rb手編集で消さない。
- テーマ、文字サイズ、最近の操作履歴はすでにブラウザー保存なのでDBへ移さない。
- profile/password変更を不要と判断すればSettings画面とAPIを縮小する。アカウント復旧が必要かを先に判断する。

### Filesの扱い

- ファイルが転職活動の証憑/資料として必要なら機能を残し、Active Storage経由のmultipartをやめてS3 presigned upload/downloadにする。ファイル本体の転送はS3へ直結させる。
- Active StorageはDBにblob/attachment metadataを保存するため、presigned uploadだけではAuroraアクセスがなくならない。DBを使わないことを優先する場合は、Files機能を一旦削除するか、専用のS3 object key + metadata manifestに置換する必要がある。
- S3 manifest方式では、ユーザーprefixの分離、所有者確認、署名URLの短い有効期限、最大ファイル数/総byte quota、削除整合性を別途実装する。Rails/DBの利用を完全に外す場合は、JWTのstateless検証に伴う失効・アカウント停止の弱体化を受け入れる必要がある。
- Uploadを残す場合は1ファイル10MB程度の上限、許可content-type、短時間のpresigned URL、private bucket、ユーザー単位容量枠を設定する。大きいファイル転送は無料枠/月額予算を超える要因になる。

## 8. Auroraの停止を邪魔しない実装要件

- Rails/Lambdaの各request完了後にActive Recordの全connectionを確実にclose/disconnectする。Lambda環境のfreeze/thawでpool接続が残る構成を禁止する。
- `RAILS_MAX_THREADS=1`、DB pool=1を起点にし、reserved concurrencyと接続数を一致させる。Rails/Puma/Web Adapterのworker/thread数を必要最小限にする。
- Lambda外の定期処理、スケジュール実行、外形監視、SQL health probeからDBへ接続しない。
- RDS Proxyを初期構成に加えない。DB proxyがDB connectionを保持する構成は自動pause条件を阻害し得るうえ、追加料金も生む。
- DB接続先をpublicにしない。Lambda security groupからAurora security groupの5432/TCPだけ許可する。
- Aurora auto-pause対応engine version、min 0 ACU、300 secondsをCloudFormation/CDK synth後に確認する。デプロイ後、APIアクセス→接続切断→300秒超→`ServerlessDatabaseCapacity=0`になることを確認する。
- Pause中の最初のqueryは遅延またはtimeoutの可能性がある。フロントに「データベースを起動中です。少し待って再試行してください」と案内し、指数backoffで最大2〜3回まで再試行する。短い間隔の連打はしない。

## 9. 概算料金とquota初期値

仮定: 100訪問/日 × 30日、訪問が別々の利用区間になり、DB接続が閉じてから最大300秒でpause。Aurora PostgreSQL東京の参考単価は約$0.15/ACU-hourとして概算し、Writer 1台、max 0.5 ACU。

| 費目 | 月額の初期目安 | 制御方法 |
|---|---:|---|
| Aurora compute | 約$18.75 (3000 × 5分 × 0.5 ACU) | 月3000 slot、max 0.5 ACU、300秒pause |
| Aurora storage/I/O/backup | 数十セント〜数ドル程度の想定。データ量依存 | 不要データ整理、バックアップ保持を確認 |
| Lambda | 想定API量なら少額または無料枠内見込み | reserved concurrency、timeout、Lambda無料枠 |
| API Gateway | 3万request/月程度なら小さいがリージョン価格/既存アカウント条件で確認 | WAF/API throttle、DB slot gate |
| CloudFront + S3 static | Free plan内なら$0/月を目標 | 1M req / 100GB利用枠を監視 |
| S3 files、ログ、転送 | 利用内容次第 | upload上限、private bucket、7日ログ保持 |

従って通常予測は月$20〜25、転職活動3か月で$60〜75。これは使用量ベースの概算であり、料金の確定値ではない。100 visits/dayを「ページビュー」と数えるか「利用セッション」と数えるか、セッションが連続して何度DB queryをするかで実額は異なる。最初の1週間の実測からDynamoDB slot上限、ACU上限、Budget通知を調整する。

運用終了後に1日1回、ひとつの5分slotで使うならcomputeは約1.25 ACU-hour/月（30日 × 5分 × 0.5 ACU）、概算$0.19/月相当。実際はAurora storage、I/O、S3、ログ等が残るので、全体月$1前後はデータ量・CloudFront plan条件・ドメイン料金に依存する。ドメイン登録料や税、未停止の他AWSリソースは上の表に含めない。

## 10. 月$30の絶対保証に関する判断

### この設計で強く抑えられるもの

- Aurora接続がある間だけDB computeを課金させ、5分無接続で停止する。
- 月3000の5分DB利用slotを使い切ったら、追加APIのAurora接続をfail-closedで拒否する。
- 0.5 ACU maxでDBの瞬間的なcompute rateを抑える。
- 同時Lambda数、API rate、payload size、S3 object容量を制限し、単純な連打・巨大upload・parallel spikeの影響を下げる。
- open browser/client pollingを無くす。

### それでも請求額を完全に保証できない理由

- Budget通知には反映遅延がある。API Gateway throttlingとWAF rate-based ruleはbest effortで、厳密な上限ではない。
- Lambda connection cleanupが壊れた場合、Auroraは想定より長く起動したままになり得る。
- S3転送、既存AWSリソース、CloudWatch Logs、税、リージョン単価/価格変更等はDB slot countだけでは制御しない。
- 分散攻撃はIP単位rate ruleを回避し、許可枠を先に使い切って正規ユーザーの利用を止められる。これは「クレジット防衛を優先してサイトを閉じる」fail-closedの動作。

よって本番開始前に、初期DB枠を設けた状態でAWS Budgets通知とCloudWatch監視を設定し、管理者の緊急停止runbookを用意する。月$30が絶対上限であり、枠消費後のサービス停止も許容できない場合、Auroraの自動停止だけを安全装置にしない。Auroraを外し、DynamoDBの固定capacity/上限制御、または個人端末主体のIndexedDB + S3バックアップに設計を変える選択肢を比較する。

## 11. 実装の順序

1. 現行画面/APIのアクセス要件を棚卸しし、transactions、register、profile/password、Filesを残すか決める。データ削除を伴う判断はバックアップしてから行う。
2. フロント query defaults、`/me`再取得抑制、Dashboardの不要query、メモ検索debounceを変更する。まず既存Rails環境でもAPI呼び出し数が減ったことをNetworkで確認する。
3. Rails Lambda adapter、production build、Active Record pool=1、request終了時connection切断を検証する。Aurora auto-pause非対応の動作があればAWS deploy前に解決する。
4. CDKでVPC endpoint、Aurora min0/max0.5/300s、Lambda、HTTP API、CloudFront/S3を作る。NAT/ALB/Proxyを含めない。
5. DynamoDB monthly-window gateを全DB routeの前に実装し、競合テスト、上限超過時のfail-closed、月替わり処理を確認する。
6. JWT/tokenを含めたCORS/CloudFront/API Gateway経路とorigin secretを設定。API cacheは無効化し、WAF、route throttle、Lambda reserved concurrencyを設定する。
7. DB migrationをdeploy時に一度だけ実行し、ファイルはpresigned URL upload/downloadに移す（またはFiles機能を外す）。
8. 初回/再訪問/refresh/フォーカス復帰/タブ放置/不正連打/利用枠枯渇/DB pause後の再開を検証する。Aurora metricsが0へ戻ること、枠枯渇後にAuroraが再開しないことを確認する。
9. AWS Budgets $10/$20/$25とCloudWatch alarmを有効化し、7〜14日の実測をもとにslot枠を調整する。

## 12. エージェント向け変更対象一覧

### フロント

- `frontend/next.config.ts`: standalone/rewriteからstatic exportへ。
- `frontend/src/middleware.ts`: middleware認証を撤去し、クライアントguardへ移す。
- `frontend/src/components/QueryProvider.tsx`: 長いstaleTime、focus/reconnect refetch無効、retry調整。
- `frontend/src/components/auth/AuthProvider.tsx`, `frontend/src/stores/authStore.ts`: user profile永続化と`/me`起動query抑制。
- `frontend/src/app/dashboard/page.tsx`, `frontend/src/hooks/useApi.ts`: Dashboard fetch集約・Files query削減・検索debounce。
- `frontend/src/app/auth/register/page.tsx`, `frontend/src/app/settings/page.tsx`: 登録/設定機能を残すか決定後に縮小。
- `frontend/src/hooks/useApi.ts`, `frontend/src/app/files/page.tsx`: presigned upload/download API契約へ変更する場合に同期更新。

### Rails

- `backend/Gemfile`, `backend/config/application.rb`, `backend/config/database.yml`, `backend/Dockerfile`: Lambda runtime/adapter、pool/thread縮小、requestごとの接続切断。
- `backend/config/initializers/cors.rb`, `backend/config/environments/production.rb`: CloudFront origin、API Gateway host、認証付きrequestの設定。
- `backend/config/storage.yml`, `backend/app/controllers/api/v1/files_controller.rb`: IAM role、presigned S3、またはFiles feature撤去。
- `backend/config/routes.rb`, `backend/app/controllers/api/v1/auth/registrations_controller.rb`: 公開登録停止。
- `backend/app/controllers/api/v1/transactions_controller.rb`, `backend/app/models/transaction.rb`, `User`関連、reset API: 未使用legacy resourceの削除候補。テーブルはmigrationで削除。
- Lambda handler/middleware: Aurora接続前のDynamoDB DB-window gate、request後のconnection cleanup、攻撃origin拒否。

### 新規インフラ

- `infra/` CDK stack: private frontend S3 + OAC、CloudFront Free plan、API Gateway HTTP API、Rails Lambda、private Aurora PostgreSQL Serverless v2、DynamoDB gate table、VPC S3/DynamoDB Gateway endpoints、security groups、WAF、budgets/alarms。
- GitHub Actions OIDCによるCDK deployは基本動作確認後の第二段階。初回はローカルから同じCDK stackをdeployし、環境ドリフトを避ける。

## 13. AWS参照資料

- [Aurora Serverless v2 auto-pause / open connection条件](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/aurora-serverless-v2-auto-pause.html)
- [Aurora Serverless v2 min/max/300秒設定](https://docs.aws.amazon.com/AmazonRDS/latest/APIReference/API_ServerlessV2ScalingConfigurationInfo.html)
- [Aurora料金（ACU-second課金、リージョン別）](https://aws.amazon.com/rds/aurora/pricing/)
- [Lambda料金/free tier](https://aws.amazon.com/lambda/pricing/)
- [API Gateway HTTP API throttlingはbest effort](https://docs.aws.amazon.com/us_en/apigateway/latest/developerguide/http-api-throttling.html)
- [Lambda reserved concurrencyは最大同時実行数を制御](https://docs.aws.amazon.com/lambda/latest/dg/configuration-concurrency.html)
- [AWS WAF rate-based ruleの精度上の注意](https://docs.aws.amazon.com/waf/latest/developerguide/waf-rule-statement-type-rate-based-caveats.html)
- [CloudFront Free flat-rate plan](https://docs.aws.amazon.com/us_en/AmazonCloudFront/latest/DeveloperGuide/flat-rate-pricing-plan.html)
- [Aurora Serverless v2東京リージョン参考価格](https://www.issoh.co.jp/tech/details/17844/) — AWS Price List由来の二次資料。実装前にAWS公式Pricing Calculator/Price Listで再計算する。
