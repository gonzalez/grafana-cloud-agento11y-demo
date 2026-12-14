// Forwards to Ollama and totals the token usage it reports, so a session can be priced at the
// notional local rate. Handles the three wire formats the agents use: chat completions, the
// Anthropic messages API and the responses API, streamed or not.
import http from 'node:http';
import { writeFileSync } from 'node:fs';

const target = new URL(process.env.REAL_URL);
const out = process.env.USAGE_FILE;
const totals = { input: 0, output: 0, requests: 0 };
const last = (text, names) => {
  const matches = [...text.matchAll(new RegExp(`"(?:${names})"\\s*:\\s*(\\d+)`, 'g'))];
  return matches.length ? Number(matches.at(-1)[1]) : 0;
};

http.createServer((req, res) => {
  const upstream = http.request({ host: target.hostname, port: target.port, path: req.url, method: req.method, headers: { ...req.headers, host: target.host } }, (reply) => {
    res.writeHead(reply.statusCode, reply.headers);
    let tail = '';
    reply.on('data', (chunk) => { res.write(chunk); tail = (tail + chunk.toString('utf8')).slice(-8192); });
    reply.on('end', () => {
      res.end();
      const input = last(tail, 'prompt_tokens|input_tokens');
      const output = last(tail, 'completion_tokens|output_tokens');
      if (input || output) { totals.input += input; totals.output += output; totals.requests += 1; writeFileSync(out, JSON.stringify(totals)); }
    });
  });
  upstream.on('error', (error) => { res.writeHead(502); res.end(String(error)); });
  req.pipe(upstream);
}).listen(Number(process.env.PROXY_PORT ?? 11435), '127.0.0.1');
