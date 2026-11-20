#!/usr/bin/env python3
"""SessionEnd hook: save the last interactions of this session to .dev/session/last_session.md.

Reads the JSON passed by Claude Code on stdin (including transcript_path) and
extracts the last few text messages of the user and Claude from the transcript.
Errors must never block Claude Code from exiting, so the hook always exits with 0.
"""
import datetime
import json
import os
import subprocess
import sys

MAX_MESSAGES = 16
MAX_CHARS = 800


def text_of(content):
    """Return the plain text of a message (tool calls and tool results are skipped)."""
    if isinstance(content, str):
        return content.strip()
    parts = []
    if isinstance(content, list):
        for block in content:
            if isinstance(block, dict) and block.get("type") == "text":
                parts.append(str(block.get("text", "")))
    return "\n".join(parts).strip()


def read_messages(path):
    messages = []
    try:
        with open(path, encoding="utf-8") as fh:
            for line in fh:
                try:
                    entry = json.loads(line)
                except ValueError:
                    continue
                if not isinstance(entry, dict):
                    continue
                if entry.get("isMeta") or entry.get("isSidechain"):
                    continue
                role = entry.get("type")
                if role not in ("user", "assistant"):
                    continue
                message = entry.get("message")
                if not isinstance(message, dict):
                    continue
                text = text_of(message.get("content"))
                if not text or text.startswith("<"):
                    continue
                if len(text) > MAX_CHARS:
                    text = text[:MAX_CHARS] + " ... (truncated)"
                messages.append((role, text))
    except OSError:
        pass
    return messages[-MAX_MESSAGES:]


def run(cmd, cwd):
    try:
        out = subprocess.run(
            cmd, cwd=cwd, capture_output=True, text=True, timeout=5, check=False
        )
        return out.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def read_status(path):
    try:
        with open(path, encoding="utf-8") as fh:
            return " ".join(fh.read().split())
    except OSError:
        return "not run yet"


def main():
    try:
        data = json.load(sys.stdin)
    except ValueError:
        data = {}
    project = os.environ.get("CLAUDE_PROJECT_DIR") or data.get("cwd") or os.getcwd()
    session_dir = os.path.join(project, ".dev", "session")
    log_dir = os.path.join(project, ".dev", "logs")
    os.makedirs(session_dir, exist_ok=True)

    now = datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    session_id = data.get("session_id", "")
    transcript = data.get("transcript_path", "")
    messages = read_messages(transcript) if transcript else []

    lines = [
        f"Ended: {now}",
        f"Reason: {data.get('reason', '')}",
        f"Session ID: {session_id} (resume the full conversation with `claude --resume {session_id}`)",
        f"Transcript: {transcript}",
        f"analyze: {read_status(os.path.join(log_dir, 'analyze-latest.status'))}",
        f"test: {read_status(os.path.join(log_dir, 'test-latest.status'))}",
        "",
        "Uncommitted changes:",
        run(["git", "status", "--short"], project) or "(none, or not a git repository)",
        "",
        f"Last {len(messages)} interactions:",
    ]
    for role, text in messages:
        who = "User" if role == "user" else "Claude"
        lines.append(f"\n[{who}]\n{text}")
    if not messages:
        lines.append("(no text messages to extract)")

    with open(os.path.join(session_dir, "last_session.md"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")
    with open(os.path.join(session_dir, "history.log"), "a", encoding="utf-8") as fh:
        fh.write(f"{now}\t{session_id}\t{transcript}\n")


if __name__ == "__main__":
    try:
        main()
    except Exception:  # noqa: BLE001 - the hook must never make exiting fail
        pass
    sys.exit(0)
