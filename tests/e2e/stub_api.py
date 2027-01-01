#!/usr/bin/env python3
"""stub_api.py — a stand-in for the Anthropic Messages API, for tests/e2e/run.sh.

It lets the real Claude Code run without an account and without a model. The first answer of a
session calls the Bash tool with the command that the prompt names, the answer to the tool result
ends the session. Every request body is appended to DIR/requests.jsonl.

Usage: stub_api.py DIR   — writes the chosen port to DIR/port and serves until it is killed.
"""
import json
import re
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

DIR = Path(sys.argv[1])


def answer(body):
    """Return (content block, stop reason) for one request."""
    messages = json.dumps(body.get("messages", []))
    command = re.search(r"RUN<<(.*?)>>", messages)
    has_bash = any(t.get("name") == "Bash" for t in body.get("tools", []))
    if command and has_bash and '"tool_result"' not in messages:
        return {"type": "tool_use", "id": "toolu_stub", "name": "Bash",
                "input": {"command": json.loads(f'"{command.group(1)}"'), "description": "run"}}, "tool_use"
    return {"type": "text", "text": "done"}, "end_turn"


def events(body):
    block, stop = answer(body)
    usage = {"input_tokens": 1, "output_tokens": 1}
    message = {"id": "msg_stub", "type": "message", "role": "assistant", "model": body.get("model", "stub"),
               "content": [], "stop_reason": None, "stop_sequence": None, "usage": usage}
    if block["type"] == "tool_use":
        start = {**block, "input": {}}
        delta = {"type": "input_json_delta", "partial_json": json.dumps(block["input"])}
    else:
        start = {"type": "text", "text": ""}
        delta = {"type": "text_delta", "text": block["text"]}
    yield {"type": "message_start", "message": message}
    yield {"type": "content_block_start", "index": 0, "content_block": start}
    yield {"type": "content_block_delta", "index": 0, "delta": delta}
    yield {"type": "content_block_stop", "index": 0}
    yield {"type": "message_delta", "delta": {"stop_reason": stop, "stop_sequence": None}, "usage": usage}
    yield {"type": "message_stop"}


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        raw = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        body = json.loads(raw or b"{}")
        with open(DIR / "requests.jsonl", "a", encoding="utf-8") as log:
            log.write(json.dumps({"path": self.path, "body": body}) + "\n")
        if not self.path.startswith("/v1/messages") or "count_tokens" in self.path:
            self.reply("application/json", b'{"input_tokens": 1}')
        elif body.get("stream"):
            self.reply("text/event-stream", "".join(
                f"event: {e['type']}\ndata: {json.dumps(e)}\n\n" for e in events(body)).encode())
        else:
            block, stop = answer(body)
            self.reply("application/json", json.dumps({
                "id": "msg_stub", "type": "message", "role": "assistant", "model": body.get("model", "stub"),
                "content": [block], "stop_reason": stop, "stop_sequence": None,
                "usage": {"input_tokens": 1, "output_tokens": 1}}).encode())

    def do_GET(self):
        self.reply("application/json", b"{}")

    def reply(self, kind, data):
        self.send_response(200)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass


server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
(DIR / "port").write_text(str(server.server_port), encoding="utf-8")
server.serve_forever()
