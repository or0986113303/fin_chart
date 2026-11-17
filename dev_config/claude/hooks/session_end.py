#!/usr/bin/env python3
"""SessionEnd hook：把這次工作階段最後的互動紀錄存到 .dev/session/last_session.md。

從 stdin 讀取 Claude Code 傳入的 JSON（含 transcript_path），
擷取對話紀錄檔中最後幾則使用者與 Claude 的文字訊息。
任何錯誤都不應影響 Claude Code 結束，因此一律以 0 結束。
"""
import datetime
import json
import os
import subprocess
import sys

MAX_MESSAGES = 16
MAX_CHARS = 800


def text_of(content):
    """取出訊息中的純文字（略過工具呼叫與工具結果）。"""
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
                    text = text[:MAX_CHARS] + " …（略）"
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
        return "尚未執行"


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
        f"結束時間：{now}",
        f"結束原因：{data.get('reason', '')}",
        f"工作階段 ID：{session_id}（可用 `claude --resume {session_id}` 接續完整對話）",
        f"完整對話紀錄檔：{transcript}",
        f"analyze：{read_status(os.path.join(log_dir, 'analyze-latest.status'))}",
        f"test：{read_status(os.path.join(log_dir, 'test-latest.status'))}",
        "",
        "未提交的變更：",
        run(["git", "status", "--short"], project) or "（無，或尚未初始化 git）",
        "",
        f"最後 {len(messages)} 則互動：",
    ]
    for role, text in messages:
        who = "使用者" if role == "user" else "Claude"
        lines.append(f"\n【{who}】\n{text}")
    if not messages:
        lines.append("（沒有可擷取的文字訊息）")

    with open(os.path.join(session_dir, "last_session.md"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")
    with open(os.path.join(session_dir, "history.log"), "a", encoding="utf-8") as fh:
        fh.write(f"{now}\t{session_id}\t{transcript}\n")


if __name__ == "__main__":
    try:
        main()
    except Exception:  # noqa: BLE001 - hook 不可讓結束流程失敗
        pass
    sys.exit(0)
