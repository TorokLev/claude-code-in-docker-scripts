#!/bin/bash
# claude_in_docker_stop.sh
# Stops and removes the container. This ends the Claude session.
# The workspace, login and conversation history stay on the host.

set -e

# readlink -f resolves symlinks, so the scripts also work when linked into a PATH folder.
SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=claude_in_docker_config.sh
source "$SCRIPT_DIR/claude_in_docker_config.sh"

if docker ps -a --format '{{.Names}}' | grep -Fxq "$CONTAINER_NAME"; then
    echo "Stopping and removing container '$CONTAINER_NAME'..."
    docker rm -f "$CONTAINER_NAME" >/dev/null
    echo "Container stopped and removed."
else
    echo "Container '$CONTAINER_NAME' does not exist."
fi
