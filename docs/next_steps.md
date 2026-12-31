# 積み残しと次の進め方

更新日: 2026-12-31

`godot-3d-integration-v6`で一区切りとし、次の2つを積み残しとする。
どちらも変更が大きいため、新しいプロジェクトとして始める。

1. Athrill3に対応する
2. macOS、Windows、Ubuntu x86_64（Intel/AMD）に対応する

この文書の内容は、2026-12-31に公開されていた文書とソースを読んで確認した
ものである。**Athrill3での実行は、まだ試していない。**

## 現在の版が使っているもの

- Athrill2（`athrill-target-v850e2m`の`dff01d7`）
- V850向けにビルドしたEV3RT（`ev3rt-athrill-v850e2m`の`eaa870b`）
- VDEV MMAPによるGodotとの通信

固定したコミットを使っているので、Athrill3が公開されても、現在の版は
そのまま動かせる。依存リポジトリを`git pull`で更新しないこと。

## Athrill3で変わったこと

| 項目 | Athrill2（現在の版） | Athrill3 |
|---|---|---|
| 公開 | - | v3.0.0が2026-11-04、v3.3.0が2026-12-31 |
| 本体 | C | C++。CPUごとにリポジトリが分かれる |
| ビルド | Make | CMake |
| ホスト | Ubuntu 24.04 ARM64で確認 | macOS（arm64）、Linux（x64、arm64）、Windows 11（x64） |
| EV3RTの動かし方 | V850向けにビルドし直す | V850版に加え、EV3のCPU（ARM926）版がある |

このプロジェクトに関係する点:

- V850版のCMakeでは、VDEVは未対応である。`ATHRILL_ENABLE_VDEV`をONにすると
  エラーで止まる。VDEVのソースは残っている。
- ARM926版は、改造していないEV3RT（TOPPERS/HRP3）のプログラムを動かせると
  説明されている。
- ARM926版の仮想デバイスには、EV3の液晶、ボタン、モーター、タッチ、カラー、
  超音波、ジャイロの各センサーがある。液晶はVNCで表示できる。

## 積み残し1: Athrill3への対応

進め方は2つある。

### 案A: V850版のまま移行する

今のEV3RTとGodotの通信を残し、Athrillだけを入れ替える。

- VDEVをCMakeのビルドに組み込む必要がある
- V850用コンパイラとEV3RTのパッチは、引き続き必要になる
- Godot側の変更は少ない見込み

### 案B: ARM926版へ移行する

実機用にビルドしたEV3RTのプログラムを、そのままAthrill3で動かす。

- 実機とシミュレータで、ソースだけでなく実行ファイルも同じにできる見込み
- V850用コンパイラの構築と、V850向けEV3RTのパッチが不要になる見込み
- Godotとの通信は作り直しになる。用意されているロボット用プラグインは
  Hakoniwa Robot Runtimeとつなぐもので、VDEV MMAPではない。Godotとつなぐ
  プラグインを作るか、Hakoniwaを経由するかを決める
- モーターは、power値ではなくPWMとエンコーダーの信号でつながる。
  速度の換算を見直す
- 状態名の表示は、液晶の文字列をコンソールへ出すパッチに頼っている。
  代わりの読み取り方が必要になる

このプロジェクトの目的（実機とシミュレータで同じアプリケーションを使う）には
案Bのほうが合う。まず案Bを小さく試し、難しければ案Aを検討する。

### 最初に試すこと

1. ARM926版のAthrill3を、MacまたはUbuntuで用意する
2. 同梱の`hello`を動かす
3. 実機用にビルドした`sample04-01-stm`を起動し、液晶に
   `P_WAIT_FOR_LOADING`が出るか確認する
4. タッチセンサーの入力を与え、`P_TRANSPORTING`へ進むか確認する
5. Godotとの通信方法を決める

3と4は、Godotをつながずに確認できる。

## 積み残し2: ホストの追加

Athrill3は対応ホストが広がっているため、積み残し1を先に行う。
Athrill2のまま各ホストへ移植すると、Athrill3で不要になる作業が多い。

| ホスト | 見通し |
|---|---|
| macOS（Appleシリコン） | ARM926版の実行ファイルが配布されている。Ubuntuを使わずMacだけで動かせる可能性がある |
| Ubuntu x86_64 | Athrill3の対応ホストである。ARM926版はソースからビルドする |
| Windows 11 | Athrill3本体は対応している。ARM926版は、v0.1.0ではWindows用の配布がなく、手順もmacOSとLinuxのみ |
| macOS（Intel） | 対応ホストに挙がっていない |

ホストごとに、起動スクリプト（`taskset`、`stdbuf`）、Godotとの通信方法、
実時間との同期も確認する。

Athrill2を前提にした以前の検討は
[`host_platform_portability.md`](host_platform_portability.md)にある。

## 引き継ぐもの

Athrillを替えても、次のものは使える。

- 走行体、コース、壁、荷物のモデルと画像
- 実機の測定値（[`physical_model.md`](physical_model.md)）
- 走行、センサー、バンパー、荷台の計算
- 状態名と操作キーの画面表示、状態に合わせたキーの制限
- `sample04-01-stm`の制御ロジック

作り直しの中心になるのは、Athrillとの通信
（`godot/scripts/vdev_adapter.gd`、`godot/vdev_monitor.gd`）と、
状態名の読み取り（`godot/scripts/athrill_state.gd`）である。

## 参照先

- Athrill本体: <https://github.com/toppers/athrill>
- V850版: <https://github.com/toppers/athrill-target-v850e2m>
- ARM926（EV3）版: <https://github.com/hakoniwalab/athrill-target-arm926>
- EV3の仮想デバイス: <https://github.com/hakoniwalab/athrill-device>の`boards/lego-ev3`
