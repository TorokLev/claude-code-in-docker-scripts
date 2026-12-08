#!/bin/bash
# claude_in_docker_bash.sh
# Opens a bash shell in the running container, for checks and maintenance.

set -e

# readlink -f resolves symlinks, so the scripts also work when linked into a PATH folder.
SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=claude_in_docker_config.sh
source "$SCRIPT_DIR/claude_in_docker_config.sh"

require_running

echo "Opening a shell in '$CONTAINER_NAME'. Type exit to leave."
exec docker exec -it -w /workspace "$CONTAINER_NAME" /bin/bash
