"use strict";

const http = require("node:http");

const host = process.env.HOST || "127.0.0.1";
const port = Number(process.env.PORT || 3000);

const server = http.createServer((req, res) => {
  if (req.url === "/health") {
    res.writeHead(200, { "content-type": "text/plain" });
    res.end("ok\n");
    return;
  }
  res.writeHead(200, { "content-type": "application/json" });
  res.end(JSON.stringify({ service: "web", path: req.url, request_id: req.headers["x-request-id"] || null }));
});

// nginx keeps upstream connections alive (keepalive 16): stay open longer than it does.
server.keepAliveTimeout = 75_000;
server.listen(port, host, () => console.log(JSON.stringify({ msg: "listening", host, port })));

// ECS sends SIGTERM on stop: finish in-flight requests, then exit.
process.on("SIGTERM", () => server.close(() => process.exit(0)));
