# pomodoro_timer

![test](https://github.com/otamesi0000/pomodoro_timer/actions/workflows/test.yml/badge.svg)

ポモドーロ・テクニック（25分作業して5分休憩、を繰り返す時間管理の方法）のタイマーを、ROS 2 のノードにしたパッケージです。
今が「作業中」か「休憩中」かと、残り時間を、1秒ごとにトピックに流します。
一時停止とリセットは、サービスで操作できます。

## こんなときに使えます

- 勉強や作業の時間を区切りたい
- ロボットや LED、ブザーなどのノードと組み合わせて、休憩の合図を出したい
- ROS 2 のトピックとサービスの動きを、身近な例で確かめたい

## 用語

- **トピック**: ROS 2 のノード同士がデータをやりとりする通り道です。このパッケージは、トピックに状態と残り時間を流します。
- **サービス**: ノードに「これをやって」と頼んで、返事を受け取る仕組みです。このパッケージでは、一時停止とリセットに使います。
- **パラメータ**: ノードの外から設定値を渡す仕組みです。作業や休憩の長さを変えるときに使います。

## 動作環境

- Ubuntu 24.04
- ROS 2 Jazzy

GitHub Actions で、上記の環境（`ros:jazzy` コンテナ）を使ってテストしています。

## 準備

ROS 2 Jazzy がインストールされている必要があります。
次のコマンドでヘルプが表示されれば、インストールされています。

```
$ ros2 --help
```

パッケージを置くワークスペース `~/ros2_ws` がない場合は、先に作ります。

```
$ mkdir -p ~/ros2_ws/src
```

## インストール

1. ワークスペースの `src` に、このリポジトリをダウンロードします。

    ```
    $ cd ~/ros2_ws/src
    $ git clone https://github.com/otamesi0000/pomodoro_timer.git
    ```

2. 必要なパッケージが足りているかを確認し、足りなければインストールします。

    ```
    $ cd ~/ros2_ws
    $ rosdep install -i --from-path src --rosdistro jazzy -y
    ```

3. ビルドします。

    ```
    $ colcon build
    ```

4. ビルドしたパッケージを使えるようにします。

    ```
    $ source ~/ros2_ws/install/setup.bash
    ```

手順4の `source` は、端末を開くたびに必要です。
毎回入力するのが面倒な場合は、`~/.bashrc` の最後に同じ行を書いておくと、端末を開いたときに自動で実行されます。

## はじめて使ってみる

端末を3つ使います。

端末1でタイマーを起動します。起動するとすぐに作業が始まります。

```
$ ros2 run pomodoro_timer pomodoro_timer
[INFO] [1797500000.123456789] [pomodoro_timer]: work started (1/4, 1500 s)
```

`(1/4, 1500 s)` は「4回のうち1回目の作業で、長さは1500秒（25分）」という意味です。

端末2で、残り時間を表示します。1秒ごとに1つずつ減っていきます。

```
$ ros2 topic echo /pomodoro/remaining
data: 1497
---
data: 1496
---
```

端末3で、一時停止します。

```
$ ros2 service call /pomodoro/pause std_srvs/srv/Trigger
requester: making request: std_srvs.srv.Trigger_Request()

response:
std_srvs.srv.Trigger_Response(success=True, message='paused')
```

端末2の数字が止まります。同じコマンドをもう一度実行すると `message='resumed'` と返ってきて、再開します。
終わるときは、それぞれの端末で Ctrl+C を押します。

## 時間を変える

作業や休憩の長さは、パラメータで変えられます（単位は分、小数も使えます）。
例えば、作業50分・休憩10分にするには、次のように起動します。

```
$ ros2 run pomodoro_timer pomodoro_timer --ros-args -p work_minutes:=50 -p break_minutes:=10
```

launch ファイルからも、同じ名前の引数で起動できます。

```
$ ros2 launch pomodoro_timer pomodoro_timer.launch.py work_minutes:=50 break_minutes:=10
```

## タイマーの進み方

既定値では、次の順に繰り返します。

1. 作業（25分）→ 休憩（5分）
2. 作業（25分）→ 休憩（5分）
3. 作業（25分）→ 休憩（5分）
4. 作業（25分）→ 長い休憩（15分）

作業を `cycles_before_long_break` 回（既定値は4回）終えるごとに、休憩が長い休憩になります。

## ノード

### pomodoro_timer

タイマーを動かし、状態と残り時間を1秒ごとにパブリッシュします。

#### パブリッシュするトピック

| トピック | 型 | 内容 |
|---|---|---|
| `/pomodoro/phase` | `std_msgs/msg/String` | 今の状態。`work`（作業中）、`break`（休憩中）、`long_break`（長い休憩中）のどれか |
| `/pomodoro/remaining` | `std_msgs/msg/Int32` | 今の状態の残り時間（秒） |

#### サービス

| サービス | 型 | 内容 |
|---|---|---|
| `/pomodoro/pause` | `std_srvs/srv/Trigger` | 一時停止と再開を切り替える。返事の `message` は `paused`（止めた）か `resumed`（再開した） |
| `/pomodoro/reset` | `std_srvs/srv/Trigger` | 1回目の作業の最初に戻して、一時停止した状態にする。返事の `message` は `reset (paused)`。`/pomodoro/pause` を呼ぶと始まる |

#### パラメータ

| 名前 | 型 | 既定値 | 説明 |
|---|---|---|---|
| `work_minutes` | 数値 | `25` | 作業の長さ（分） |
| `break_minutes` | 数値 | `5` | 休憩の長さ（分） |
| `long_break_minutes` | 数値 | `15` | 長い休憩の長さ（分） |
| `cycles_before_long_break` | 整数 | `4` | 何回の作業ごとに長い休憩にするか |

長さは秒に直して、四捨五入した値を使います。1秒より短くなる場合は1秒にします。

## 困ったとき

| 状態 | 原因と対処 |
|---|---|
| `Package 'pomodoro_timer' not found` と出る | `source ~/ros2_ws/install/setup.bash` を実行していません。[インストール](#インストール) の手順4を実行してください。 |
| `ros2 topic echo` で何も表示されない | タイマーのノードが動いていません。端末1で起動しているか確かめてください。 |
| `waiting for service to become available...` と出たまま進まない | タイマーのノードが動いていないか、サービス名のつづりが違います。 |
| 起動してすぐ `must be a positive number` と出て止まる | パラメータの値が正しくありません。[パラメータ](#パラメータ) の表を見て、0 より大きい数を指定してください。 |

## エラー

次の場合は、エラーをログに出して終了ステータス 1 で終了します。

- `work_minutes`、`break_minutes`、`long_break_minutes` が 0 以下、または数値でない
- `cycles_before_long_break` が 1 より小さい、または整数でない

## 注意

- 時間は、ノードの中で1秒ごとに数えています。長時間動かすと、実際の時計と少しずれることがあります。
- ノードを止めると、タイマーの状態は残りません。次に起動したときは、1回目の作業から始まります。

## テスト

`test/test.bash` で、時間を短くしたタイマーを起動し、トピックとサービスの動きを確かめています。
確認している内容は次のとおりです。

- 作業 → 休憩 → 作業 → 長い休憩 の順に切り替わる
- 残り時間が1秒ずつ減る
- 一時停止すると残り時間が止まり、もう一度呼ぶと再開する
- リセットすると、作業の最初に戻って止まる
- launch ファイルで、既定値（作業25分）のまま起動でき、引数で時間を変えられる
- 各フェーズの長さと作業の回数、トピックとサービスの型が正しい
- 1秒より短い時間を指定すると1秒になる
- 不正なパラメータを渡すとエラーで終了する

```
$ bash ~/ros2_ws/src/pomodoro_timer/test/test.bash
```

## ライセンス・著作権

- このソフトウェアパッケージは、3条項BSDライセンスの下、再頒布および使用が許可されます。
- © 2026 Haru Motoyama
