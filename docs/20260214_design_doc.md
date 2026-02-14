# OCI Always Free ローカルLLM APIサーバー設計書

## 1. 概要

本ドキュメントは、OCI Always Free枠（Arm64アーキテクチャ）のハードウェアリソースを最大限に活用し、実用的な速度と高い推論精度を両立するローカルLLM（Large Language Model）APIサーバーの構築設計書である。

本システムは、Dockerコンテナ上で動作し、外部フロントエンドからのAPIリクエストを受け付けるバックエンドサーバーとして機能する。

## 2. インフラストラクチャ構成

### 2.1 サーバー仕様

- **プロバイダ:** Oracle Cloud Infrastructure (OCI)
- **シェイプ:** VM.Standard.A1.Flex (Arm Ampere Altra)
- **OCPU:** 4 Core
- **メモリ:** 24 GB
- **OS:** Ubuntu 24.04 LTS (Aarch64) または Oracle Linux 9
- **ストレージ:** Block Volume (推奨 100GB以上)

### 2.2 特性分析と戦略

- **強み:** 無料枠としては破格の**24GBメモリ**。通常、コンシューマ向けGPU（16GB〜24GB）でしか動かない中規模モデルをメモリに展開可能。
- **制約:** GPUなし、CPUのみ（4コア）。密結合（Dense）な巨大モデルは計算速度がボトルネックとなる。
- **解決策:** **MoE (Mixture of Experts)** アーキテクチャの採用。メモリ容量を活かして知識量（パラメータ総数）を確保しつつ、推論時の計算量（アクティブパラメータ）を抑えることで、CPUでも実用的な応答速度を実現する。

## 3. ソフトウェアアーキテクチャ

### 3.1 構成図

```mermaid
[Client App / Frontend]
       | (HTTP/JSON)
       v
[OCI Firewall / Security List (Port 11434)]
       |
[Docker Container: Ollama Server]
       |-- [Model: DeepSeek-R1-Lite (MoE)]
       |-- [Inference Engine: llama.cpp (NEON optimized)]
       |-- [API Interface: OpenAI Compatible]
```

### 3.2 採用ソフトウェア

- **Runtime:** **Ollama** (Docker image: `ollama/ollama:latest`)
  - 選定理由: Arm64最適化済、OpenAI互換API標準装備、モデル管理（Pull/Run）の容易さ、サーバーモードでの安定性。

## 4. モデル選定（2026年2月時点推奨）

OCI A1の特性（大メモリ・少コア）に特化したモデルを選定。

| 優先度        | モデル名                       | 構成 (Total / Active) | 特徴                                                                                              |
| :------------ | :----------------------------- | :-------------------- | :------------------------------------------------------------------------------------------------ |
| **Primary**   | **DeepSeek-R1-Lite (16B MoE)** | 16B / 2.4B            | **推論・コード特化。** 思考プロセス(CoT)を持ち、論理的タスクに強い。計算量が軽いためCPUでも高速。 |
| **Secondary** | **Qwen 3 MoE (A2.7B)**         | 14B / 2.7B            | **日本語・汎用特化。** 自然な会話や創作向け。安定した日本語性能。                                 |

## 5. 実装詳細

### 5.1 ディレクトリ構成

ホストOS上の配置（例: `/opt/llm-server` または `~/llm-server`）。

```text
llm-server/
├── docker-compose.yml   # 構成定義
└── ollama_data/         # モデルデータ永続化用ボリューム
```

### 5.2 Docker Compose 定義

`docker-compose.yml` の記述内容。

```yaml
services:
  ollama:
    image: ollama/ollama:latest
    container_name: ollama-api
    restart: always
    ports:
      - "11434:11434"
    volumes:
      - ./ollama_data:/root/.ollama
    environment:
      - OLLAMA_HOST=0.0.0.0
      # OCI A1の物理コア数に合わせる（オーバーヘッド回避）
      - OLLAMA_NUM_PARALLEL=2
      # モデルをメモリからアンロードしない（APIレスポンス向上: -1は無期限）
      - OLLAMA_KEEP_ALIVE=-1
      # 同時ロードモデル数制限（メモリ溢れ防止）
      - OLLAMA_MAX_LOADED_MODELS=1
    deploy:
      resources:
        limits:
          memory: 20G # OS領域4GBを残し、20GBをコンテナに割り当て
    # スワップ発生防止のためのメモリロック設定
    ulimits:
      memlock:
        soft: -1
        hard: -1
```

### 5.3 セットアップ手順

1.  **ディレクトリ作成**

    ```bash
    mkdir -p ~/llm-server/ollama_data
    cd ~/llm-server
    ```

2.  **docker-compose.yml 作成**
    上記5.2の内容でファイルを作成。

3.  **コンテナ起動**

    ```bash
    docker compose up -d
    ```

4.  **モデルのダウンロード（初回のみ）**
    コンテナ内でモデルをPullする。
    ```bash
    # DeepSeek-R1-Lite (MoE 16B) の導入
    docker exec -it ollama-api ollama pull deepseek-r1-lite
    ```

## 6. API利用仕様

OllamaはOpenAI互換のエンドポイントを提供する。

### 6.1 エンドポイント情報

- **Base URL:** `http://<OCI_Public_IP>:11434/v1`
- **Authentication:** 不要（または任意の文字列をBearer Tokenとして設定可能）

### 6.2 リクエスト例 (Chat Completions)

**パラメータ推奨設定:**

- `model`: `deepseek-r1-lite` (pullしたモデル名)
- `temperature`: `0.6` (論理タスク向け) 〜 `0.8` (創造タスク向け)
- `num_ctx`: `8192` (メモリ不足防止のため、コンテキスト長を明示的に制限)

**cURLによる実行:**

```bash
curl http://localhost:11434/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "deepseek-r1-lite",
    "messages": [
      { "role": "system", "content": "あなたは優秀なアシスタントです。" },
      { "role": "user", "content": "Dockerのメリットを3行で教えて。" }
    ],
    "stream": false
  }'
```

### 6.3 クライアント接続設定 (例: Dify, LangChain)

- **Model Provider:** OpenAI-API-compatible
- **API Endpoint URL:** `http://<Your-IP>:11434/v1`
- **API Key:** `ollama` (ダミーキー)
- **Model Name:** `deepseek-r1-lite`

## 7. 運用・保守

### 7.1 パフォーマンスチューニング

応答速度が遅い、または不安定な場合の調整項目。

1.  **スレッド数固定:**
    APIリクエストのbody内 `options` にて指定。
    ```json
    "options": {
      "num_thread": 4
    }
    ```
2.  **モデル切り替え:**
    速度を最優先する場合、モデルを `deepseek-r1-lite` から `qwen2.5:7b` 等へ変更する。

### 7.2 セキュリティ設定 (必須)

Ollamaはデフォルトで認証機能を持たないため、OCIのセキュリティリスト（ファイアウォール）でアクセス元を制限する必要がある。

- **VCN Security List:**
  - Ingress Rule: Source CIDR `<あなたの拠点のIP>/32`, Protocol `TCP`, Port `11434`
- **Reverse Proxy (推奨):**
  - 本番運用時は、Nginx等を前段に置き、Basic認証やSSL化を行うことを推奨する。

### 7.3 バックアップ

`ollama_data` ディレクトリを定期的にバックアップすることで、ダウンロード済みモデルを保護可能。
