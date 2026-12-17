# SPDX-FileCopyrightText: 2026 Haru Motoyama
# SPDX-License-Identifier: BSD-3-Clause

import math
import sys

from rcl_interfaces.msg import ParameterDescriptor
import rclpy
from rclpy.executors import ExternalShutdownException
from rclpy.node import Node
from std_msgs.msg import Int32, String
from std_srvs.srv import Trigger


class PomodoroTimer(Node):

    def __init__(self):
        super().__init__('pomodoro_timer')
        any_type = ParameterDescriptor(dynamic_typing=True)
        self.declare_parameter('work_minutes', 25.0, any_type)
        self.declare_parameter('break_minutes', 5.0, any_type)
        self.declare_parameter('long_break_minutes', 15.0, any_type)
        self.declare_parameter('cycles_before_long_break', 4, any_type)

        self.ok = self.load_parameters()
        if not self.ok:
            return

        self.pub_phase = self.create_publisher(String, 'pomodoro/phase', 10)
        self.pub_remaining = self.create_publisher(
            Int32, 'pomodoro/remaining', 10)
        self.create_service(Trigger, 'pomodoro/pause', self.on_pause)
        self.create_service(Trigger, 'pomodoro/reset', self.on_reset)

        self.paused = False
        self.done_works = 0
        self.start('work')
        self.create_timer(1.0, self.tick)
        self.publish()

    def load_parameters(self):
        """パラメータを読み、各フェーズの秒数を決める。不正なら False"""
        self.seconds = {}
        names = {'work': 'work_minutes', 'break': 'break_minutes',
                 'long_break': 'long_break_minutes'}
        for phase, name in names.items():
            value = self.get_parameter(name).value
            try:
                minutes = float(value)
            except (TypeError, ValueError):
                minutes = float('nan')
            if not math.isfinite(minutes) or minutes <= 0:
                self.get_logger().error(
                    f'{name} must be a positive number: {value}')
                return False
            self.seconds[phase] = max(1, round(minutes * 60))

        value = self.get_parameter('cycles_before_long_break').value
        try:
            cycles = float(value)
        except (TypeError, ValueError):
            cycles = float('nan')
        if not math.isfinite(cycles) or cycles < 1 or cycles != int(cycles):
            self.get_logger().error(
                f'cycles_before_long_break must be an integer >= 1: {value}')
            return False
        self.cycles = int(cycles)
        return True

    def start(self, phase):
        self.phase = phase
        self.remaining = self.seconds[phase]
        if phase == 'work':
            n = self.done_works % self.cycles + 1
            self.get_logger().info(
                f'work started ({n}/{self.cycles}, {self.remaining} s)')
        else:
            self.get_logger().info(f'{phase} started ({self.remaining} s)')

    def next_phase(self):
        if self.phase == 'work':
            self.done_works += 1
            if self.done_works % self.cycles == 0:
                self.start('long_break')
            else:
                self.start('break')
        else:
            self.start('work')

    def tick(self):
        if not self.paused:
            self.remaining -= 1
            if self.remaining <= 0:
                self.next_phase()
        self.publish()

    def publish(self):
        self.pub_phase.publish(String(data=self.phase))
        self.pub_remaining.publish(Int32(data=self.remaining))

    def on_pause(self, request, response):
        self.paused = not self.paused
        response.success = True
        response.message = 'paused' if self.paused else 'resumed'
        self.get_logger().info(response.message)
        self.publish()
        return response

    def on_reset(self, request, response):
        self.done_works = 0
        self.start('work')
        self.paused = True
        response.success = True
        response.message = 'reset (paused)'
        self.get_logger().info(response.message)
        self.publish()
        return response


def main():
    rclpy.init()
    node = PomodoroTimer()
    if node.ok:
        try:
            rclpy.spin(node)
        except (KeyboardInterrupt, ExternalShutdownException):
            pass
    status = 0 if node.ok else 1
    node.destroy_node()
    rclpy.try_shutdown()
    return status


if __name__ == '__main__':
    sys.exit(main())
