from __future__ import annotations

import json
import math
import os
import subprocess
import sys
from pathlib import Path
from typing import NamedTuple

RESET = '\033[0m'
BOLD = '\033[1m'
DIM = '\033[2m'
BLUE = '\033[34m'
CYAN = '\033[36m'
MAGENTA = '\033[35m'
YELLOW = '\033[33m'
WHITE = '\033[97m'
BRIGHT_GREEN = '\033[92m'
BRIGHT_RED = '\033[91m'
BRIGHT_YELLOW = '\033[93m'

SEPARATOR = f' {DIM}|{RESET} '
BAR_WIDTH = 10
GIT_TIMEOUT_SECONDS = 1


class Checkout(NamedTuple):
    folder: str
    branch: str
    main_repository: str | None


def main() -> None:
    try:
        session = json.load(sys.stdin.buffer)
    except ValueError:
        return

    status_line = f'{_format_first_line(session)}\n{_format_second_line(session)}\n'
    # print() fails on the bar when the locale is not UTF-8.
    sys.stdout.buffer.write(status_line.encode())


def _format_first_line(session: object) -> str:
    model = _read_text(session, 'model', 'display_name') or 'Unknown'
    effort = _read_text(session, 'effort', 'level')
    directory = _read_text(session, 'workspace', 'current_dir') or _read_text(session, 'cwd')
    lines_added = int(_read_number(session, 'cost', 'total_lines_added') or 0)
    lines_removed = int(_read_number(session, 'cost', 'total_lines_removed') or 0)

    effort_suffix = f'{DIM}:{RESET}{YELLOW}{effort}{RESET}' if effort else ''
    model_label = f'{DIM}[{RESET}{CYAN}{model}{RESET}{effort_suffix}{DIM}]{RESET}'
    changed_lines = f'{BRIGHT_GREEN}+{lines_added}{RESET} {BRIGHT_RED}-{lines_removed}{RESET}'
    return f'{model_label} {_format_location(directory)}{SEPARATOR}{changed_lines}'


def _format_second_line(session: object) -> str:
    cost = _read_number(session, 'cost', 'total_cost_usd') or 0
    duration_ms = _read_number(session, 'cost', 'total_duration_ms') or 0
    input_tokens = int(_read_number(session, 'context_window', 'total_input_tokens') or 0)
    output_tokens = int(_read_number(session, 'context_window', 'total_output_tokens') or 0)

    minutes, seconds = divmod(max(0, int(duration_ms)) // 1000, 60)
    hours, minutes = divmod(minutes, 60)
    parts = [
        _format_context(_read_number(session, 'context_window', 'remaining_percentage')),
        f'{YELLOW}${cost:.2f}{RESET}',
        f'{DIM}{hours}:{minutes:02d}:{seconds:02d}{RESET}',
        f'{CYAN}{input_tokens}{RESET}{DIM} In{RESET}',
        f'{MAGENTA}{output_tokens}{RESET}{DIM} Out{RESET}',
    ]
    return SEPARATOR.join(parts)


def _format_location(directory: str | None) -> str:
    user = f'{WHITE}{os.environ.get("USER", "user")}{RESET}'
    if directory is None:
        return user

    checkout = _find_checkout(directory)
    folder = checkout.folder if checkout else Path(directory).name
    location = f'{user}{DIM}:{RESET}{BOLD}{BLUE}{_remove_control_characters(folder)}{RESET}'
    if checkout is None:
        return location

    branch = f'{MAGENTA}{_remove_control_characters(checkout.branch)}{RESET}'
    if checkout.main_repository is None:
        return f'{location}{DIM}:{RESET}{branch}'

    main_repository = _remove_control_characters(checkout.main_repository)
    return f'{location} {DIM}({RESET}{BLUE}{main_repository}{RESET}{DIM}:{RESET}{branch}{DIM}){RESET}'


def _format_context(remaining_percentage: float | None) -> str:
    if remaining_percentage is None:
        return f'{DIM}{"░" * BAR_WIDTH} ??%{RESET}'

    remaining = max(0, min(100, int(remaining_percentage)))
    filled = remaining * BAR_WIDTH // 100
    color = BRIGHT_GREEN if remaining > 50 else BRIGHT_YELLOW if remaining > 20 else BRIGHT_RED
    return f'{color}{"▓" * filled}{RESET}{DIM}{"░" * (BAR_WIDTH - filled)}{RESET} {color}{remaining}%{RESET}'


def _find_checkout(directory: str) -> Checkout | None:
    paths = _run_git(
        directory, 'rev-parse', '--path-format=absolute', '--show-toplevel', '--git-dir', '--git-common-dir'
    )
    if paths is None or paths.count('\n') != 2:
        return None

    top_level, git_directory, common_directory = paths.split('\n')
    reference = _run_git(directory, 'symbolic-ref', '--quiet', 'HEAD')
    branch = reference.removeprefix('refs/heads/') if reference else _run_git(directory, 'rev-parse', '--short', 'HEAD')
    is_linked_worktree = git_directory != common_directory
    return Checkout(
        folder=Path(top_level).name,
        branch=branch or 'unknown',
        main_repository=Path(common_directory).parent.name if is_linked_worktree else None,
    )


def _run_git(directory: str, *arguments: str) -> str | None:
    command = ['git', '-C', directory, *arguments]
    try:
        result = subprocess.run(
            command, capture_output=True, encoding='utf-8', errors='replace', timeout=GIT_TIMEOUT_SECONDS
        )
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return None

    return result.stdout.rstrip('\n') if result.returncode == 0 else None


def _read_text(session: object, *path: str) -> str | None:
    value = _read_value(session, *path)
    return _remove_control_characters(value) if isinstance(value, str) else None


def _read_number(session: object, *path: str) -> float | None:
    value = _read_value(session, *path)
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None

    return value if math.isfinite(value) else None


def _read_value(session: object, *path: str) -> object:
    value = session
    for key in path:
        value = value.get(key) if isinstance(value, dict) else None
    return value


def _remove_control_characters(text: str) -> str:
    return ''.join(character for character in text if character.isprintable())


if __name__ == '__main__':
    main()
