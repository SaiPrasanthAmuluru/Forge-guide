# Fake Azure DevOps pull-request API for the review-post-ado.sh test in .github/workflows/checks.yml.
# Serves one PR (5), records every call in $FAKE_LOG, and fails the Nth POST when FAKE_FAIL_POST=N.
# Also serves work item 7 and its comments for the work-item-links.sh test, the token's identity
# (connectionData, user "forge-id") and threads preloaded from the JSON file $FAKE_THREADS.
import json, os, sys, http.server, threading
state = {"head": os.environ.get("FAKE_HEAD", ""), "target": os.environ.get("FAKE_BASE", ""), "threads": [], "fail_post": int(os.environ.get("FAKE_FAIL_POST", "0")), "posts": 0}
if os.environ.get("FAKE_THREADS"): state["threads"] = json.load(open(os.environ["FAKE_THREADS"]))
log = open(os.environ["FAKE_LOG"], "a")
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def send(self, obj, code=200):
        b = json.dumps(obj).encode(); self.send_response(code); self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def do_GET(self):
        p = self.path.split("?")[0]; log.write("GET %s\n" % p); log.flush()
        if p.endswith("/_apis/connectionData"): return self.send({"authenticatedUser": {"id": "forge-id"}})
        if p.endswith("/pullRequests/5"): return self.send({"lastMergeSourceCommit": {"commitId": open(os.environ["FAKE_HEADFILE"]).read().strip()}, "lastMergeTargetCommit": {"commitId": state["target"]}})
        if p.endswith("/iterations"): return self.send({"value": [{"id": 1}, {"id": 2}]})
        if p.endswith("/iterations/2/changes"): return self.send({"changeEntries": [{"item": {"path": "/src/a.txt"}, "changeTrackingId": 7}]})
        if p.endswith("/threads"): return self.send({"value": state["threads"]})
        if p.endswith("/wit/workItems/7"): return self.send({"fields": {"System.Description": "PRD: https://docs.example.test/prd/a"}, "System.Title": "requirements cleanup", "relations": [{"url": "https://www.figma.com/file/z", "attributes": {"name": "Hyperlink"}}, {"rel": "AttachedFile", "url": "https://dev.azure.com/org/_apis/wit/attachments/1?fileName=spec.pdf", "attributes": {"name": "tech spec.pdf"}}], "_links": {"self": {"href": "https://dev.azure.com/org/_apis/wit/workItems/7"}}})
        if p.endswith("/wit/workItems/7/comments"): return self.send({"comments": [{"text": "API spec https://wiki.example.test/openapi.json"}]})
        self.send({}, 404)
    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0)); body = json.loads(self.rfile.read(n))
        state["posts"] += 1
        log.write("POST %s %s\n" % (self.path.split("?")[0], json.dumps(body))); log.flush()
        if state["fail_post"] and state["posts"] == state["fail_post"]: return self.send({"message": "boom"}, 500)
        tid = 100 + len(state["threads"]); state["threads"].append({"id": tid, "comments": [{"id": 1, "content": body["comments"][0]["content"]}]})
        self.send({"id": tid})
    def do_PATCH(self):
        n = int(self.headers.get("Content-Length", 0)); body = self.rfile.read(n).decode()
        log.write("PATCH %s %s\n" % (self.path.split("?")[0], body)); log.flush(); self.send({})
s = http.server.HTTPServer(("127.0.0.1", 0), H)
open(os.environ["FAKE_PORT"], "w").write(str(s.server_address[1]))
s.serve_forever()
