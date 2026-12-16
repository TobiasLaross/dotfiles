#!/usr/bin/env python3
"""Wake the agent to send a native push once the user has left it waiting 30 minutes.

Only the agent itself can send Claude's native mobile push (the PushNotification
tool), and nothing outside the session can call it. So this runs as an
`asyncRewake` Stop hook: it sits in the background after the turn ends, and if
the user still has not replied when the delay is up it exits 2, which wakes the
model with the stderr text as its instruction.

  arm     Stop (async, asyncRewake): wait, then wake the agent.
  disarm  UserPromptSubmit, SessionEnd: the user answered, cancel the wait.

A marker file per session holds the token of the current wait. A waiting hook
gives up as soon as the marker no longer carries its token, so a later turn or
a reply always wins, and no process has to be killed.

The wake turn ends with a Stop of its own. The marker is left as "alerted" so
that Stop does not arm another wait: one push per wait, not one every 30 min.
The wake also fires UserPromptSubmit, so disarm leaves a fresh "alerted"
marker alone; clearing it there is what made the wake repeat every 30 min.

A turn whose last line starts with "Done" (the closing state line: "Done, no code
fix", "Done: <fix>") left nothing for the user, so it arms no wait at all: the
wake would only end in silence ("Why did you have this reminder if you didnt plan
on sending a push", 2026-12-15). A last line "Not done: <what is open>" arms one,
and its wake hands the agent that line to push as it is, so there is nothing
left to judge.
"""

import json
import os
import sys
import time
import uuid
from pathlib import Path

STATE_DIR = Path.home() / ".claude" / "wait-alert"
DELAY_MINUTES = float(os.environ.get("CLAUDE_WAIT_ALERT_MINUTES", "30"))
POLL_SECONDS = 15
# The wake itself fires UserPromptSubmit; a disarm this soon after the alert is that, not a reply.
WAKE_GRACE_SECONDS = 120

WAKE_MESSAGE = (
    "wait-alert: the user has not replied for {minutes} minutes since your last message. "
    "Call PushNotification with one line (under 200 characters) saying what you are waiting on them for. "
    "Then end your turn with no other output. "
    "If your last message asked them nothing and left nothing for them to decide, skip the push and end the turn silently."
)
NOT_DONE_WAKE_MESSAGE = (
    "wait-alert: the user has not replied for {minutes} minutes since your last message, which ended on: {line}\n"
    "Call PushNotification with that line as the message (cut to under 200 characters if longer). "
    "Then end your turn with no other output."
)


def marker_path(session_id: str) -> Path:
    return STATE_DIR / f"{session_id}.json"


def read_marker(session_id: str) -> dict:
    try:
        return json.loads(marker_path(session_id).read_text())
    except (OSError, ValueError):
        return {}


def write_marker(session_id: str, marker: dict) -> None:
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    marker_path(session_id).write_text(json.dumps(marker))


def last_assistant_text(payload: dict) -> str:
    """The text of the turn's last message: from the payload when Claude Code sends it, else from the transcript."""
    text = payload.get("last_assistant_message")
    if isinstance(text, str):
        return text
    transcript = payload.get("transcript_path")
    if not transcript:
        return ""
    try:
        lines = Path(transcript).read_text().splitlines()
    except OSError:
        return ""
    for line in reversed(lines):
        try:
            entry = json.loads(line)
        except ValueError:
            continue
        if entry.get("type") != "assistant":
            continue
        content = entry.get("message", {}).get("content", [])
        texts = [block.get("text", "") for block in content if isinstance(block, dict) and block.get("type") == "text"]
        if any(part.strip() for part in texts):
            return "\n".join(texts)
    return ""


def state_line(payload: dict) -> str:
    """The last non-empty line of the turn's last message, markdown emphasis stripped."""
    lines = [line.strip().strip("*_`> ").strip() for line in last_assistant_text(payload).splitlines()]
    return next((line for line in reversed(lines) if line), "")


def arm(payload: dict) -> int:
    session_id = payload.get("session_id")
    if not session_id or DELAY_MINUTES <= 0:
        return 0
    # A `claude -p` run (entrypoint sdk-cli) has nobody to push to, and a pending async hook keeps it from exiting.
    if os.environ.get("CLAUDE_CODE_ENTRYPOINT", "").startswith("sdk"):
        return 0
    if read_marker(session_id).get("alerted"):
        # This Stop ends the wake turn itself; the next wait starts after a reply.
        marker_path(session_id).unlink(missing_ok=True)
        return 0
    line = state_line(payload)
    if line.startswith("Done"):
        marker_path(session_id).unlink(missing_ok=True)
        return 0
    token = uuid.uuid4().hex
    write_marker(session_id, {"token": token})
    deadline = time.monotonic() + DELAY_MINUTES * 60
    while time.monotonic() < deadline:
        time.sleep(min(POLL_SECONDS, max(0.0, deadline - time.monotonic())))
        if read_marker(session_id).get("token") != token:
            return 0
    write_marker(session_id, {"alerted": True, "at": time.time()})
    minutes = f"{DELAY_MINUTES:g}"
    if line.lower().startswith("not done"):
        print(NOT_DONE_WAKE_MESSAGE.format(minutes=minutes, line=line), file=sys.stderr)
    else:
        print(WAKE_MESSAGE.format(minutes=minutes), file=sys.stderr)
    return 2


def disarm(payload: dict) -> int:
    session_id = payload.get("session_id")
    if not session_id:
        return 0
    marker = read_marker(session_id)
    if marker.get("alerted") and time.time() - marker.get("at", 0) < WAKE_GRACE_SECONDS:
        return 0
    marker_path(session_id).unlink(missing_ok=True)
    return 0


def main() -> int:
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    try:
        payload = json.load(sys.stdin)
    except ValueError:
        payload = {}
    if mode == "arm":
        return arm(payload)
    if mode == "disarm":
        return disarm(payload)
    return 0


if __name__ == "__main__":
    sys.exit(main())
