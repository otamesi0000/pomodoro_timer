# SPDX-FileCopyrightText: 2026 Haru Motoyama
# SPDX-License-Identifier: BSD-3-Clause

import launch
from launch.actions import DeclareLaunchArgument
from launch.substitutions import LaunchConfiguration
import launch_ros.actions
from launch_ros.parameter_descriptions import ParameterValue


def generate_launch_description():
    args = {
        'work_minutes': '25',
        'break_minutes': '5',
        'long_break_minutes': '15',
        'cycles_before_long_break': '4',
    }
    declares = [DeclareLaunchArgument(k, default_value=v)
                for k, v in args.items()]

    timer = launch_ros.actions.Node(
        package='pomodoro_timer',
        executable='pomodoro_timer',
        parameters=[{
            k: ParameterValue(LaunchConfiguration(k), value_type=str)
            for k in args
        }],
        output='screen',
    )

    return launch.LaunchDescription(declares + [timer])
