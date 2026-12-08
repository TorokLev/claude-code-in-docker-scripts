#!/bin/bash
# claude_in_docker_login.sh
# Attaches to the shared Claude Code session. Every login, from any terminal or
# machine, sees the same session. The session is created on the first login.
# Arguments are passed to claude when the session is created, for example:
#   ./claude_in_docker_login.sh --remote-control
#   ./claude_in_docker_login.sh --continue
# Detach with Ctrl+B then D. Ctrl+C interrupts Claude for everyone attached.

set -e

# readlink -f resolves symlinks, so the scripts also work when linked into a PATH folder.
SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=claude_in_docker_config.sh
source "$SCRIPT_DIR/claude_in_docker_config.sh"

require_running

if docker exec "$CONTAINER_NAME" tmux has-session -t "$TMUX_SESSION" 2>/dev/null; then
    if [ $# -gt 0 ]; then
        echo "Note: the session is already running, so these arguments are ignored: $*"
        echo "      Type /exit in Claude to end the session, then log in again with the arguments."
        sleep 2
    fi
else
    docker exec "$CONTAINER_NAME" \
        tmux new-session -d -s "$TMUX_SESSION" -c /workspace claude "$@"
fi

exec docker exec -it "$CONTAINER_NAME" tmux attach-session -t "$TMUX_SESSION"
