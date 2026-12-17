# SPDX-FileCopyrightText: 2026 Haru Motoyama
# SPDX-License-Identifier: BSD-3-Clause

import os
from glob import glob

from setuptools import find_packages, setup

package_name = 'pomodoro_timer'

setup(
    name=package_name,
    version='0.1.0',
    packages=find_packages(exclude=['test']),
    data_files=[
        ('share/ament_index/resource_index/packages',
            ['resource/' + package_name]),
        ('share/' + package_name, ['package.xml']),
        (os.path.join('share', package_name, 'launch'),
            glob('launch/*.launch.py')),
    ],
    install_requires=['setuptools'],
    zip_safe=True,
    maintainer='Haru Motoyama',
    maintainer_email='s23c1139pj@chibatech.ac.jp',
    description='Pomodoro timer node publishing the phase and remaining time',
    license='BSD-3-Clause',
    entry_points={
        'console_scripts': [
            'pomodoro_timer = pomodoro_timer.pomodoro_timer:main',
        ],
    },
)
