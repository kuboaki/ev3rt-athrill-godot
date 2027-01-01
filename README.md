# EV3RT + Athrill + Godot

EV3RTアプリケーションをAthrill上で実行し、Godotの走行体シミュレータと
VDEV MMAPでセンサー値・モーター値を交換するための統合プロジェクト。

制御ロジックと状態機械はEV3RT/Athrill上のCコードで実行する。
Godotは走行体、荷物、コース、壁、センサー、VDEVアダプターを担当するため、
実機とシミュレータで同じEV3RTアプリケーションコードを使用できる。

## 動作環境

現在の版（`godot-3d-integration-v6`）を動かせることを確認した環境は、
Ubuntu 24.04 ARM64だけである（Apple シリコンのMacでは、Parallels Desktopなどの
仮想マシン上のUbuntuで動かせる）。

macOS、Windows、Ubuntu x86_64で直接動かすことには、まだ対応していない。
macOSのGodotでは、プロジェクトの編集と画面の確認はできるが、Athrillと
つないだ走行はできない。今後の進め方は
[`docs/next_steps.md`](docs/next_steps.md)を参照。

## 動画

現在のバージョン（3D版、`godot-3d-integration-v6`） <br />
<a href="https://youtu.be/x6cw2t6qJdA"><img width="2032" height="850" alt="image" src="https://github.com/user-attachments/assets/b8b6a3ee-9af7-48e5-ad18-34bcd8543ab1" /></a>

現在のバージョン（2D版、`godot-3d-integration-v6`） <br />
<a href="https://youtu.be/Zluls7XrFzg"><img width="2032" height="850" alt="image" src="https://github.com/user-attachments/assets/0c5cacde-f492-463d-8cf5-7d6fdd55bd34" /></a>

以前のバージョン（`godot-3d-integration-v2`の頃） <br />
<a href="https://youtu.be/DyehFg6uKNM"><img width="320" height="180" alt="image" src="https://github.com/user-attachments/assets/d4ee454c-d4b7-4b0e-8789-adedd0ba4c68" /></a>

## 現在の到達点

Ubuntu 24.04 ARM64上で以下を確認済み。

- Athrill v850e2mターゲットをARM64ネイティブビルド
- GNUV850 v14.01（GCC 4.9.2）をARM64ホスト向けにビルド
- EV3RT sample03によるVDEV MMAP双方向通信
- EV3RT sample04-01-stmの荷物運搬ステートマシン
- EV3 LCD文字列のAthrillコンソール出力
- Godot 4.7.1 ARM64版による2D版と3D版での、完全な荷物運搬シーケンス

2D版と3D版に共通:

- 実寸を基準にした車体、車輪、センサー、コース、壁の配置
- 実機の測定に合わせた走行速度、旋回の向き、モーターの応答
  （power 20で10.5 cm/s、1周約39秒）
- カラーセンサーによる角丸矩形コースのライントレース
- 右向き超音波センサーによる配達先側壁の検出
- 前方バンパーによる車庫正面壁の検出
- 積み込み場所、荷台、配達先の間での荷物の移動と、運搬中の荷ずれ
- EV3RTの状態名と、その状態で使える操作キーの画面表示

3D版のみ:

- BrickLink StudioのモデルをBlenderで変換した、実寸の3D走行体と荷物
- 走行に合わせた左右の車輪の回転
- 台形状に近似したバンパー前面による斜め接触判定
- 壁に当たったバンパーの後退とタッチセンサーの爪の動き
- 荷物の有無による荷台の傾きとタッチセンサーの爪の動き

## バージョン（タグ）

動作を確認した時点ごとに、Gitのタグを付けている。

| タグ | 日付 | 内容 |
|---|---|---|
| `godot-3d-integration-v6` | 2026-12-31 | 荷物の移動、状態名とキーの表示、状態に合わせたキーの制限（2D版、3D版） |
| `godot-3d-integration-v5` | 2026-12-31 | 車輪、バンパー、荷台の動き（3D版） |
| `godot-3d-integration-v4` | 2026-12-30 | Athrillの実時間での動作と、モーターの応答の調整 |
| `godot-3d-integration-v3` | 2026-12-30 | 走行速度を実機に合わせ、3D版の旋回の向きを修正 |
| `godot-3d-integration-v2` | 2026-08-14 | 3D版に荷物とバンパーの形を追加 |
| `godot-3d-integration-v1` | 2026-08-14 | 3D版とAthrillの最初の統合 |

特定のバージョンを動かすときは、タグを指定して切り替える。

```bash
git fetch --tags
git switch --detach godot-3d-integration-v6
```

最新の状態へ戻すときは`git switch main`を実行する。

`v2`時点の3D統合の記録は
[`docs/godot_3d_integration_v2_handoff.md`](docs/godot_3d_integration_v2_handoff.md)
にある。

## 確認済みの動作

荷物運搬シーケンスでは次の状態遷移を確認済み。

```text
P_INIT
P_WAIT_FOR_LOADING
P_TRANSPORTING
P_WAIT_FOR_UNLOADING
P_RETURNING
P_ARRIVED
```

運搬中に荷物を下ろすと`P_CARGO_SHIFTING`へ移り、載せ直すと`P_TRANSPORTING`へ
戻ることも確認した。

配達先と車庫では、いずれも次の停止出力を確認した。

```text
POWER_A(left)=0
POWER_C(right)=0
```

sample03による反射値とモーター出力の基本確認結果は次のとおり。

```text
REFLECT=5  -> POWER_A=0,  POWER_C=20
REFLECT=50 -> POWER_A=20, POWER_C=0
```

## 依存リポジトリと固定コミット

- `athrill-target-v850e2m`
  - `dff01d79d13a4625dab6c86e82710e7eaebed4ef`
- `ev3rt-athrill-v850e2m`
  - `eaa870b4e68413649d50e1b6d09d832b7de3af78`
- `athrill-gcc-v850e2m`
  - `181a8e08fbbe452311c577057078fe7cc5a6a678`
- `ev3rt-athrill-mujoco`（VDEV資料の出典）
  - `ff15e101917ed44ed72ee45d78b5d1068b542e17`

既定では、このリポジトリと依存リポジトリを同じ親ディレクトリに配置する。

```text
ev3rt_godot/
├── ev3rt-athrill-godot/
├── athrill-target-v850e2m/
├── ev3rt-athrill-v850e2m/
├── athrill-gcc-v850e2m/
└── ev3rt-athrill-mujoco/
```

別の配置を使う場合は`EV3RT_GODOT_DEPS_DIR`で依存リポジトリの親を指定する。

## このリポジトリのディレクトリ

- `patches/`
  - AthrillのARM64対応、EV3RTのRuby 3対応、LCDコンソール出力用パッチ
- `toolchain/`
  - Ubuntu ARM64用GNUV850 v14.01ビルドスクリプト
- `workspace/sample03/`
  - VDEV双方向通信の基本確認用EV3RTアプリケーション
- `uml_seminar_ev3/sample04-01-stm/`
  - 荷物運搬ステートマシンのEV3RTアプリケーション
- `uml_seminar_ev3/speed-test-01/`、`uml_seminar_ev3/turn-test-01/`
  - 実機の走行速度と旋回を測るためのEV3RTアプリケーション
- `uml_seminar_ev3/util/`
  - 演習用タイマー、LCD表示、ホーンのユーティリティ
- `godot/`
  - Godot側の走行体、荷物、コース、センサー、VDEVアダプター
- `studio_model/`
  - Blender、BrickLink Studio、LDrawの走行体・Cargoモデル
- `docs/`
  - VDEV仕様、物理モデル、実機の測定結果、コース資料、3D統合、ホスト移植方針
- `scripts/`
  - パッチ準備、ビルド、起動、VDEV確認スクリプト

## GNUV850ツールチェーンの構築

Ubuntu 24.04 ARM64上で、GNUV850 v14.01（GCC 4.9.2）を
クリーン状態から構築できることを確認済み。

```bash
./toolchain/build_gcc_rh850_arm64.sh
```

スクリプトはTOPPERSのv1.1リリースから改修済みBinutils 2.24を取得し、
GCC 4.9.2とNewlib 2.1.0をC言語用に構築する。生成先は次のとおり。

```text
toolchain/work/install/v850-elf-gcc-linux-arm64
```

Parallelsの2コアARM64 VMでの初回構築時間は約22分。
`toolchain/work/`はGit管理対象外である。

## Athrillのビルド

```bash
./scripts/build_athrill.sh
```

このスクリプトはARM64でEOFを正しく検出するため、Athrillコアの
`file_getline()`で`fgetc()`の戻り値を`int`として保持するパッチを適用する。

EV3RT公式手順に基づき`timer32=true`および`etrobo_optimize=true`を
有効にする。MMAP VDEVを使うため`vdev_disable=true`は指定しない。

## sample03のビルドと起動

```bash
./scripts/build_sample03.sh
./scripts/run_sample03.sh
```

生成された`asp`は依存リポジトリ側の
`sdk/workspace/sample03/asp`へ配置される。

既定のタイムアウトクロックは`12000000000`（400 MHz換算で約30秒）。
変更例（約10分）:

```bash
ATHRILL_TIMEOUT_CLOCKS=240000000000 \
  ./scripts/run_sample03.sh
```

Athrillはタイムアウト終了時にも終了コード`1`を返す。

## 荷物運搬ステートマシン

`uml_seminar_ev3/`は、EV3RT SDK内で標準の`workspace/`と並べて使う
別ワークスペースである。`sample04-01-stm`は次のセンサーを使用する。

| ポート | センサー | 用途 |
|---|---|---|
| 1 | タッチセンサー | 前方バンパーによる車庫正面壁の検出 |
| 2 | タッチセンサー | 左側荷台の荷物搭載確認 |
| 3 | カラーセンサー | ライントレース |
| 4 | 超音波センサー | 右側の配達先側壁の検出 |

元の演習ソースでは初期状態`P_INIT`の処理が欠落していたため、移植版では
`porter_init()`を実行して`P_WAIT_FOR_LOADING`へ遷移する処理を追加している。

ビルド:

```bash
./scripts/build_sample04_stm.sh
```

起動:

```bash
ATHRILL_TIMEOUT_CLOCKS=240000000000 \
  ./scripts/run_sample04_stm.sh
```

起動した端末はAthrillの実行中に占有される。停止するときは、その端末で
`Ctrl+C`を押す。別の端末から停止する場合は次を使う。

```bash
pkill -TERM -x athrill2
```

停止確認:

```bash
pgrep -a athrill2
echo "athrill_pgrep_exit=$?"
```

`athrill_pgrep_exit=1`なら停止している。

## Godotの起動

正しいプロジェクトは、このリポジトリ内の`godot/`である。

```bash
~/Applications/Godot-4.7.1/Godot_v4.7.1-stable_linux.arm64 \
  --editor \
  --path ~/Projects/ev3rt_godot/ev3rt-athrill-godot/godot \
  --rendering-method gl_compatibility
```

古い`auto-transporter-godot`プロジェクトを開くと、現在の画像やスクリプトを
参照できないので注意する。

既定では、VDEVファイルを次の場所から読み書きする。

```text
../ev3rt-athrill-v850e2m/sdk/uml_seminar_ev3/sample04-01-stm
```

別の場所を使用する場合は、Godot起動前に`EV3RT_VDEV_DIR`を設定する。

Godotプロジェクトには2D版と3D版の両方を保持している。

| シーン | 用途 | 実行方法 |
|---|---|---|
| `godot/Main.tscn` | 動作基準となる2D版 | メインシーンとして`F5` |
| `godot/Main3D.tscn` | Blenderモデルを使う3D版 | シーンを開いて`F6` |

3D版の主要ファイル:

- `godot/assets/auto_transporter_godot.glb`
- `godot/assets/cuboid_godot.glb`
- `godot/scripts/transporter_3d.gd`
- `godot/scripts/course_line_3d.gd`
- `godot/scripts/vdev_adapter.gd`
- `godot/scripts/cargo_controller.gd`
- `godot/scripts/athrill_state.gd`（2D版と共通）
- `godot/scripts/hud_3d.gd`（2D版と共通）

2D版の主要ファイル:

- `godot/vdev_monitor.gd`
- `godot/scripts/cargo_controller_2d.gd`
- `godot/assets/robot_top_empty.png`、`godot/assets/cargo_top.png`
  （荷物の載った元画像`robot_top.png`を、走行体と荷物に分けたもの）

Godot 4の`<asset>.import`にはUIDなどのインポート情報が含まれるため、
`.godot/`キャッシュとは異なりGit管理する。

## Godotの操作

| 操作 | 動作 |
|---|---|
| `L` | 荷物の積載・荷下ろしを切り替える |
| `Space` | Godot側の走行体と荷物を最初の位置へ戻す |

操作は2D版と3D版で同じである。荷物は積み込み場所（黄色の目印）、荷台、
配達先（水色の目印）の間を移動する。運搬中に下ろすと、荷ずれとして
走行体のすぐ後ろに置かれる。

キーは、EV3RTの状態に合わせて使えるときだけ画面左下に表示される。

| 操作 | 受け付ける状態 |
|---|---|
| `L`（載せる） | `P_WAIT_FOR_LOADING`、`P_TIMEDOUT`、`P_CARGO_SHIFTING` |
| `L`（下ろす） | `P_TRANSPORTING`、`P_WAIT_FOR_UNLOADING` |
| `Space`（最初の位置へ戻す） | `P_ARRIVED` |

Athrillを起動し直すと、走行体と荷物は自動で最初の位置へ戻る。
状態を読み取れない場合は、どの操作も受け付ける。

画面左上には、EV3RTアプリの状態名が表示される。状態名は、
`run_sample04_stm.sh`がAthrillの出力を保存する`athrill_console.log`から読み取る。
このスクリプトを使わずにAthrillを起動した場合は「状態不明」と表示される。

完全に最初から繰り返す場合は、Athrillを停止して再起動する。`Space`は
EV3RTカーネル、アプリ状態、タイマーをリセットしない。

完全動作の操作順は次のとおり。

1. Athrillを起動する。
2. Godotで2D版（`F5`）または3D版（`F6`）を実行する。
3. 実行画面をクリックしてキーボードフォーカスを与える。
4. 画面左上が`P_WAIT_FOR_LOADING`になったら、`L`を押して荷物を積載する。
5. 配達先側壁を検出して停止するまで待つ。
6. `L`を押して荷物を下ろす。
7. 回送後、車庫正面壁を検出して停止することを確認する。

## EV3 LCDのコンソールエミュレーション

実機とシミュレータで同じアプリケーションコードを使用できるように、
EV3RTアプリは通常どおり`ev3_lcd_draw_string()`を呼び出す。

Athrill向けEV3APIではLCD文字列をAthrillの標準出力へ転送する。
LCDの行ごとに直前の文字列を保持し、内容が変化した場合だけ出力するため、
50ms周期で同じ状態を表示してもログが増え続けない。

`sample04-01-stm`は現在状態を状態名で表示する。

```text
P_INIT
P_WAIT_FOR_LOADING
P_TRANSPORTING
P_WAIT_FOR_UNLOADING
P_RETURNING
P_ARRIVED
```

この変更は次のパッチとして管理する。

```text
patches/ev3rt-athrill-v850e2m/0002-emulate-lcd-on-console.patch
```

`build_sample03.sh`と`build_sample04_stm.sh`はビルド前に
`prepare_ev3rt.sh`を呼び出し、EV3RT用パッチを未適用の場合だけ適用する。

## 実時間同期

MMAP用設定では次を有効化している。

```text
DEVICE_CPU_FREQ              400
DEBUG_FUNC_ENABLE_SKIP_CLOCK 1
DEBUG_FUNC_ENABLE_SYNC_TIME  1
```

`DEVICE_CPU_FREQ`は、`DEVICE_CONFIG_TIMER_FD`と同じ`400`にする。省略すると
100 MHzとして実時間へ換算され、Athrillが実時間の約1/4の速さで進む。

2コアのParallels VMでは、Athrillを`taskset -c 1`と`nice -n 15`で
起動すると安定する。起動スクリプトがこの設定を行う。

Godot側の`unity_simtime`を使った正式なシミュレーション時間同期は未実装。

## GodotとVDEV MMAP

Godotは次の値をVDEV RXへ書き込む。

- ライン上・ライン外の反射値
- 配達先側壁までの超音波距離
- 前方バンパーのON/OFF
- 荷台の荷物搭載状態

Athrillからは左右モーターのpower値をVDEV TX経由で読み取る。

Godotで`unity_mmap.bin`を更新した後は、Athrillの共有マッピングへ確実に
反映させるため`FileAccess.flush()`を呼び出す。

走行体は描画周期に依存する`_process()`ではなく、固定時間刻みの
`_physics_process()`で更新する。VDEV交換は物理フレームごとに行う。

Godotエディターを強制終了した場合、実行シーンだけが孤児プロセスとして
残る場合がある。異常時は次で確認する。

```bash
pgrep -a -f Godot_v4.7.1
```

## 物理モデルとコース

走行体・モーター・センサー・コース・壁の寸法と、速度換算の根拠は
[`docs/physical_model.md`](docs/physical_model.md)に記載している。

関連資料:

- [`docs/a1_course_layout.png`](docs/a1_course_layout.png)
- [`docs/a1_course_layout.pdf`](docs/a1_course_layout.pdf)
- [`docs/a1_course_layout.pptx`](docs/a1_course_layout.pptx)
- [`docs/sample04_stm_behavior.png`](docs/sample04_stm_behavior.png)
- [`docs/speed-test-01.md`](docs/speed-test-01.md)
- [`docs/turn-test-01.md`](docs/turn-test-01.md)
- [`docs/architecture.md`](docs/architecture.md)
- [`docs/troubleshooting.md`](docs/troubleshooting.md)
- [`docs/vdev_protocol.md`](docs/vdev_protocol.md)
- [`docs/godot_3d_integration_v2_handoff.md`](docs/godot_3d_integration_v2_handoff.md)
- [`docs/host_platform_portability.md`](docs/host_platform_portability.md)
- [`docs/next_steps.md`](docs/next_steps.md)

ホストプラットフォームの追加対応については、
[`docs/host_platform_portability.md`](docs/host_platform_portability.md)に、
Ubuntu x86_64、macOS、Windows/WSL2、Windowsネイティブの見通しと
受け入れ条件を記載している。

## 制御コードの方針

最終的な制御・状態機械は自動生成したCコードとしてEV3RT/Athrill上で動かす。
GodotのGDScriptは、走行体、荷物、ワールド、センサー表現、VDEVアダプターのみを
担当する。シミュレーションを成立させるためにC側の制御ロジックを変更しない。

## 既知の制約と今後の作業

`godot-3d-integration-v6`で一区切りとした。大きな積み残しは次の2つで、
新しいプロジェクトとして取り組む予定である。

1. Athrill3に対応する（現在の版はAthrill2を使用）
2. macOS、Windows、Ubuntu x86_64（Intel/AMD）に対応する

調べた内容と進め方の案は[`docs/next_steps.md`](docs/next_steps.md)にある。

現在の版に残っている小さな作業:

- power 20以外のpower値と実機速度の対応を測定する
- カラーセンサーの点判定を実際の検出領域へ拡張する
- 超音波センサーの中心レイ1本を必要に応じて検出角付き領域へ拡張する
- 必要性を評価したうえで、車体の慣性、タイヤの滑りを追加する
- 走行体を組み立てた状態の総重量と、重心の高さを測定する
- 必要に応じて3D版の画面へセンサー値を表示する
- Athrillの再起動を含む完全リセット手順を、将来ランチャーへ統合する
- 完全な荷物運搬シーケンスの自動回帰試験を追加する
