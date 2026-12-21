#!/bin/bash
# Container entry point: setup, then every service under supervisord.
set -e
mkdir -p /var/log/full-computer
/usr/local/lib/full-computer/init.sh
exec /usr/bin/supervisord -c /etc/supervisor/full-computer.conf
