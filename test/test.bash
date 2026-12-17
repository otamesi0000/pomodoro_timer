#!/bin/bash
# SPDX-FileCopyrightText: 2026 Haru Motoyama
# SPDX-License-Identifier: BSD-3-Clause

dir=~
[ "$1" != "" ] && dir="$1"
cd "$dir/ros2_ws" || exit 1
source /opt/ros/jazzy/setup.bash
colcon build
source install/setup.bash

res=0
ng () {
    echo "NG: ${1}行目"
    res=1
}

out=/tmp/pomodoro_timer_test
rm -rf "$out"
mkdir -p "$out"

# トピックを指定した秒数だけ受信して、data の値だけを1行ずつ取り出す
# 型を指定しておくと、トピックがまだなくても現れるまで待ってくれる
# 引数: トピック名 型 秒数
values () {
    timeout "$3" ros2 topic echo "$1" "$2" 2> /dev/null | awk '/^data:/{print $2}'
}

### テスト用に時間を短くして起動する
### 作業3秒、休憩3秒、長い休憩6秒、2回ごとに長い休憩
timeout 120 ros2 run pomodoro_timer pomodoro_timer --ros-args \
    -p work_minutes:=0.05 -p break_minutes:=0.05 \
    -p long_break_minutes:=0.1 -p cycles_before_long_break:=2 \
    > "$out/timer.log" 2>&1 &
timer_pid=$!

### 作業 → 休憩 → 作業 → 長い休憩 の順に切り替わる
### 受信を始めるまでの時間は環境によって違うので、並びが現れるまで最大60秒待つ
timeout 70 ros2 topic echo /pomodoro/phase std_msgs/msg/String > "$out/phase.log" 2> /dev/null &
echo_pid=$!
phases=""
for _ in $(seq 60); do
    phases=$(awk '/^data:/{print $2}' "$out/phase.log" | uniq | tr '\n' ' ')
    case "$phases" in *"work break work long_break"*) break ;; esac
    sleep 1
done
kill "$echo_pid"
echo "phases: $phases"
case "$phases" in *"work break work long_break"*) ;; *) ng "$LINENO" ;; esac

### 残り時間が 1〜6 秒の範囲で減っていく
remain=$(values /pomodoro/remaining std_msgs/msg/Int32 15 | sort -un | tr '\n' ' ')
echo "remaining: $remain"
for v in $remain; do
    [ "$v" -ge 1 ] && [ "$v" -le 6 ] || ng "$LINENO"
done
[ "$(echo "$remain" | wc -w)" -ge 2 ] || ng "$LINENO"

### 一時停止すると残り時間が止まる
timeout 30 ros2 service call /pomodoro/pause std_srvs/srv/Trigger > "$out/pause.log" 2>&1
cat "$out/pause.log"
grep -q "message='paused'" "$out/pause.log" || ng "$LINENO"
[ "$(values /pomodoro/remaining std_msgs/msg/Int32 15 | sort -u | wc -l)" = 1 ] || ng "$LINENO"

### もう一度呼ぶと再開する
timeout 30 ros2 service call /pomodoro/pause std_srvs/srv/Trigger > "$out/resume.log" 2>&1
cat "$out/resume.log"
grep -q "message='resumed'" "$out/resume.log" || ng "$LINENO"
[ "$(values /pomodoro/remaining std_msgs/msg/Int32 15 | sort -u | wc -l)" -ge 2 ] || ng "$LINENO"

### リセットすると、作業の最初（残り3秒）に戻って止まる
timeout 30 ros2 service call /pomodoro/reset std_srvs/srv/Trigger > "$out/reset.log" 2>&1
cat "$out/reset.log"
grep -q "message='reset (paused)'" "$out/reset.log" || ng "$LINENO"
[ "$(values /pomodoro/phase std_msgs/msg/String 15 | sort -u)" = "work" ] || ng "$LINENO"
[ "$(values /pomodoro/remaining std_msgs/msg/Int32 15 | sort -u)" = "3" ] || ng "$LINENO"

kill "$timer_pid"
wait
cat "$out/timer.log"

### launch ファイルで起動できる（既定値は作業25分 = 1500秒）
### launch の起動にかかる時間は環境によって違うので、受信できるまで最大45秒待つ
timeout 60 ros2 launch pomodoro_timer pomodoro_timer.launch.py > "$out/launch.log" 2>&1 &
launch_pid=$!
timeout 55 ros2 topic echo /pomodoro/remaining std_msgs/msg/Int32 > "$out/launch_remaining.log" 2> /dev/null &
echo_pid=$!
first=""
for _ in $(seq 45); do
    first=$(awk '/^data:/{print $2; exit}' "$out/launch_remaining.log")
    [ -n "$first" ] && break
    sleep 1
done
kill "$echo_pid" "$launch_pid"
wait
cat "$out/launch.log"
echo "launch remaining: $first"
[ -n "$first" ] && [ "$first" -le 1500 ] && [ "$first" -ge 1440 ] || ng "$LINENO"

### 異常系: 不正なパラメータでは終了ステータス 1 で終了する
for p in "work_minutes:=0" "break_minutes:=-1" "work_minutes:=abc" \
         "cycles_before_long_break:=0" "cycles_before_long_break:=1.5"; do
    timeout 15 ros2 run pomodoro_timer pomodoro_timer --ros-args -p "$p"
    [ "$?" = 1 ] || ng "$LINENO ($p)"
done

### ログで、各フェーズの長さと作業の回数が正しいか確かめる
### （作業3秒で1/2と2/2、休憩3秒、長い休憩6秒）
for line in "work started (1/2, 3 s)" "work started (2/2, 3 s)" \
            "break started (3 s)" "long_break started (6 s)"; do
    grep -qF "$line" "$out/timer.log" || ng "$LINENO ($line)"
done

### トピックとサービスの型が README のとおりになっている
timeout 60 ros2 run pomodoro_timer pomodoro_timer > "$out/type.log" 2>&1 &
type_pid=$!
for _ in $(seq 40); do
    [ -n "$(ros2 topic type /pomodoro/remaining 2> /dev/null)" ] && break
    sleep 1
done
[ "$(ros2 topic type /pomodoro/phase)" = "std_msgs/msg/String" ] || ng "$LINENO"
[ "$(ros2 topic type /pomodoro/remaining)" = "std_msgs/msg/Int32" ] || ng "$LINENO"
[ "$(ros2 service type /pomodoro/pause)" = "std_srvs/srv/Trigger" ] || ng "$LINENO"
[ "$(ros2 service type /pomodoro/reset)" = "std_srvs/srv/Trigger" ] || ng "$LINENO"
kill "$type_pid"
wait

### launch の引数で時間を変えられる（作業0.1分 = 6秒）
timeout 60 ros2 launch pomodoro_timer pomodoro_timer.launch.py work_minutes:=0.1 \
    > "$out/launch_arg.log" 2>&1 &
launch_pid=$!
timeout 55 ros2 topic echo /pomodoro/remaining std_msgs/msg/Int32 > "$out/launch_arg_remaining.log" 2> /dev/null &
echo_pid=$!
first=""
for _ in $(seq 45); do
    first=$(awk '/^data:/{print $2; exit}' "$out/launch_arg_remaining.log")
    [ -n "$first" ] && break
    sleep 1
done
kill "$echo_pid" "$launch_pid"
wait
echo "launch_arg remaining: $first"
[ -n "$first" ] && [ "$first" -ge 1 ] && [ "$first" -le 6 ] || ng "$LINENO"

### 1秒より短い時間を指定すると1秒になる
timeout 10 ros2 run pomodoro_timer pomodoro_timer --ros-args -p work_minutes:=0.001 \
    > "$out/short.log" 2>&1
cat "$out/short.log"
grep -qF "work started (1/4, 1 s)" "$out/short.log" || ng "$LINENO"

[ "$res" = 0 ] && echo OK
exit $res
