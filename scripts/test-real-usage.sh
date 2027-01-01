#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ODT="${ODT:-$ROOT/dist/OpenDevTools.app/Contents/MacOS/odt}"

if [[ ! -x "$ODT" ]]; then
  echo "ERROR: $ODT not found or not executable. Run scripts/build-app.sh first."
  exit 1
fi

python3 - "$ODT" <<'PY'
import json
import subprocess
import sys

ODT = sys.argv[1]
passed = 0
failed = 0

def run_eval(payload):
    proc = subprocess.run(
        [ODT, "eval"],
        input=json.dumps(payload),
        text=True,
        capture_output=True,
    )
    try:
        return json.loads(proc.stdout), proc.returncode
    except Exception as e:
        raise AssertionError(f"Non-JSON output (rc={proc.returncode}): stdout={proc.stdout!r} stderr={proc.stderr!r}") from e

def check(name, cond, detail=""):
    global passed, failed
    if cond:
        passed += 1
    else:
        failed += 1
        print(f"FAIL [{name}]: {detail}")

# --- 1. Connection Strings: All 5 Dialects & Real-World Edge Cases ---

# 1.1 Built-in Postgres preset
r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "postgres://prod_admin:p@ss#99%raw@db-primary.acme.internal:5432/billing_prod?connect_timeout=10"})
check("pg-preset-parse", r["ok"] and r["password"] == "p@ss#99%raw" and r["database"] == "billing_prod" and len(r["diagnostics"]) == 4, r)
check("pg-preset-jdbc", r["outputs"]["jdbc"].startswith("jdbc:postgresql://db-primary.acme.internal:5432/billing_prod") and "connect_timeout=10" in r["outputs"]["jdbc"], r["outputs"]["jdbc"])
check("pg-preset-prisma", 'provider = "postgresql"' in r["outputs"]["prisma"] and ";" not in r["outputs"]["prisma"], r["outputs"]["prisma"])
check("pg-preset-redact", "p@ss" not in r["outputs"]["redacted"] and "__ODT_SEC_1__" in r["outputs"]["redacted"], r["outputs"]["redacted"])

# 1.2 Built-in MongoDB SRV preset (P0-1 regression)
r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "mongodb+srv://app_svc:m@ngo/key?v=1@cluster0.xyz99.mongodb.net:27017/orders?retryWrites=true"})
check("mongo-preset-fields", r["username"] == "app_svc" and r["password"] == "m@ngo/key?v=1" and r["hosts"][0]["host"] == "cluster0.xyz99.mongodb.net" and r["database"] == "orders" and r["params"][0]["key"] == "retryWrites", r)
check("mongo-preset-redact-safe", "ngo/key" not in r["outputs"]["redacted"] and "__ODT_SEC_1__" in r["outputs"]["redacted"], r["outputs"]["redacted"])
check("mongo-exports-valid", 'provider = "mongodb"' in r["outputs"]["prisma"] and r["outputs"]["jdbc"] == "" and r["outputs"]["sqlalchemy"] == "" and r["outputs"]["libpq"] == "", r["outputs"])
rf, _ = run_eval({"tool": "connstr", "action": "fix", "input": "mongodb+srv://app_svc:m@ngo/key?v=1@cluster0.xyz99.mongodb.net:27017/orders?retryWrites=true"})
check("mongo-preset-fix", len(rf["diagnostics"]) == 0 and ":27017" not in rf["outputs"]["uri"] and rf["hosts"][0]["host"] == "cluster0.xyz99.mongodb.net", rf)

# 1.3 Bad-port / empty-host / Prisma sqlserver:// redaction safety (P0-2 regression)
r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "postgresql://user:SUPERSECRET@host:abc/db"})
check("bad-port-redact", "SUPERSECRET" not in r["outputs"]["redacted"] and any(d["code"] == "invalid_port" for d in r["diagnostics"]), r)

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "postgresql://user:SUPERSECRET@:5432/db"})
check("empty-host-redact", "SUPERSECRET" not in r["outputs"]["redacted"] and any(d["code"] == "missing_host" for d in r["diagnostics"]), r)

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "postgresql://user:pass@host:99999/db"})
check("port-range-check", any(d["code"] == "invalid_port" for d in r["diagnostics"]), r["diagnostics"])

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "sqlserver://myserver.database.windows.net:1433;database=mydb;user=admin;password=MyTopSecret;encrypt=true"})
check("prisma-sqlserver-redact", r["dialect"] == "mssql" and r["password"] == "MyTopSecret" and "MyTopSecret" not in r["outputs"]["redacted"], r)

# 1.4 .env / export paste stripping (P0-3 regression)
r, _ = run_eval({"tool": "connstr", "action": "parse", "input": 'export DATABASE_URL="postgres://u:p@ss@db.example.com:5432/app"'})
check("env-paste-strip", r["scheme"] == "postgres" and r["database"] == "app" and r["password"] == "p@ss", r)

# 1.5 Postgres Unix socket & multi-host
r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "postgresql:///mydb?host=/var/run/postgresql"})
check("pg-unix-socket", len(r["hosts"]) == 0 and "host=localhost" not in r["outputs"]["libpq"] and r["outputs"]["uri"] == "postgresql:///mydb?host=%2Fvar%2Frun%2Fpostgresql", r)

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "postgres://u:p@h1:5432,h2/db?pgbouncer=true"})
check("pg-multihost-libpq-sa", "port=5432,5432" in r["outputs"]["libpq"] and "pgbouncer" not in r["outputs"]["libpq"] and "pgbouncer" not in r["outputs"]["cli"] and "?host=h1&port=5432&host=h2" in r["outputs"]["sqlalchemy"], r["outputs"])

# 1.6 Upstash Redis & MySQL/MariaDB
r, _ = run_eval({"tool": "connstr", "action": "fix", "input": "rediss://:s3cr@t%tok@us1-cat.upstash.io:6379/0"})
check("redis-exports", r["username"] == "default" and r["outputs"]["prisma"] == "" and r["outputs"]["sqlalchemy"] == "" and r["outputs"]["jdbc"] == "" and r["outputs"]["libpq"] == "", r["outputs"])

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "mariadb://app_user:p@ss@db.internal:3306/shop?charset=utf8mb4"})
check("mariadb-exports", r["outputs"]["jdbc"].startswith("jdbc:mariadb://") and "mysql://" in r["outputs"]["prisma"] and r["outputs"]["cli"].startswith("mariadb "), r["outputs"])

# 1.7 SQL Server ADO.NET (tcp:, named instance, single-quoted password, Prisma/SQLAlchemy/JDBC/sqlcmd)
r, _ = run_eval({"tool": "connstr", "action": "fix", "input": 'Server=tcp:myserver.database.windows.net,1433;Initial Catalog=mydb;User ID=admin;Password=pa;ss"26;Encrypt=False;'})
check("adonet-tcp-and-exports", r["hosts"][0]["host"] == "myserver.database.windows.net" and "sqlserver://myserver.database.windows.net:1433" in r["outputs"]["prisma"] and "driver=ODBC+Driver+18+for+SQL+Server" in r["outputs"]["sqlalchemy"] and "Encrypt=True" in r["outputs"]["jdbc"] and "sqlcmd -S 'myserver.database.windows.net,1433'" in r["outputs"]["cli"], r["outputs"])

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": r"Server=myhost\SQLEXPRESS;Database=app;Trusted_Connection=True;"})
check("adonet-named-instance", r["hosts"][0]["port"] == "" and " -E" in r["outputs"]["cli"], r)

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "Server=db.local,1433;Database=app;User Id=sa;Password='a;b''c=d';Encrypt=True;"})
check("adonet-single-quote", r["password"] == "a;b'c=d" and len(r["diagnostics"]) == 0, r)

# 1.8 Garbage input rejected with error diagnostic & Auto-Fix deduplicates duplicate params
r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "hello world"})
check("garbage-host-error", any(d["sev"] == "err" for d in r["diagnostics"]), r["diagnostics"])

r, _ = run_eval({"tool": "connstr", "action": "fix", "input": "postgres://u:p@db.example.com:5432/app?connect_timeout=10&sslmode=require&connect_timeout=15"})
check("autofix-dedup-params", len(r["diagnostics"]) == 0 and len(r["params"]) == 2 and "connect_timeout=15" in r["outputs"]["uri"], r)

# --- 2. Escaper & .env Audit/Diff ---
r, _ = run_eval({"tool": "escape", "input": "line1\r\n$HOME'q\""})
check("escape-crlf", "\\r\\n" in r["docker_env"] and "\\r\\n" in r["single_line"] and "$$HOME" in r["docker_env"], r)

r, _ = run_eval({
    "tool": "env_diff",
    "example": "DB_URL=\nREDIS_URL=\nPRIVATE_KEY=\n",
    "local": 'export DB_URL="postgres://localhost/app"\nREDIS_URL=\nPRIVATE_KEY="-----BEGIN KEY-----\nMIIE==\n-----END KEY-----"\nREACT_APP_SECRET=sk-proj-1234567890abcdef12345678\n'
})
rows_by_key = {row["key"]: row["kind"] for row in r["rows"]}
check("env-diff-multiline-leak-empty", rows_by_key.get("REACT_APP_SECRET") == "leak" and rows_by_key.get("REDIS_URL") == "empty" and "MIIE" not in rows_by_key, r)

# --- 3. Secret Scrubber ---
r, _ = run_eval({"tool": "scrub", "input": "https://registry.npmjs.org:443/@scope/pkg http://localhost:3000/users/alice@example.com sk-production-cluster-01"})
check("scrub-no-false-positives", len(r["findings"]) == 0 and "@scope/pkg" in r["scrubbed"] and "alice@example.com" in r["scrubbed"], r)

r, _ = run_eval({"tool": "scrub", "input": "-----BEGIN RSA PRIVATE KEY-----\nMIIEowIBAAKCAQEA123456\n-----END RSA PRIVATE KEY-----\nAWS_SECRET_ACCESS_KEY=wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY\nDB_PASSWORD=\"s3cr3tPass!\"\n{\"api_key\":\"live_secret_987654321\"}\ngithub_pat_11ABCDEFG0123456789_abcdefghij\nxoxb-123456789012-1234567890123-AbCdEfGh"})
check("scrub-modern-secrets", len(r["findings"]) == 6 and "MIIEowIBAAKCAQEA" not in r["scrubbed"] and "wJalrXUtnFEMI" not in r["scrubbed"] and "s3cr3tPass" not in r["scrubbed"] and "live_secret_987654321" not in r["scrubbed"] and "github_pat_" not in r["scrubbed"] and "xoxb-" not in r["scrubbed"], r)

# --- 4. JWT & Auth ---
r, _ = run_eval({"tool": "auth", "input": "Authorization: Basic dXNlcjpwYXNz"})
check("auth-basic-redact-both", r["ok"] and '"user"' not in r["redacted_json"] and '"pass"' not in r["redacted_json"], r)

# --- 5. K8s Secret ---
r, _ = run_eval({"tool": "k8s", "action": "decode", "input": "apiVersion: v1\nkind: ConfigMap\ndata:\n  TOKEN: aGVsbG8="})
check("k8s-configmap-untouched", r["converted"] == 0 and "stringData:" not in r["output"], r)

r, _ = run_eval({"tool": "k8s", "action": "encode", "input": "apiVersion: v1\nkind: Secret\nstringData:\n  PEM: |-\n    line1\n    line2"})
check("k8s-block-scalar-encode", r["converted"] == 1 and "PEM: bGluZTEKbGluZTI=" in r["output"], r)

r, _ = run_eval({"tool": "k8s", "action": "decode", "input": "apiVersion: v1\nkind: Secret\ndata:\n  BAD: @@@not-base64@@@"})
check("k8s-invalid-b64-untouched", r["converted"] == 0 and "stringData:" not in r["output"], r)

# --- 6. JSON Diff ---
r, _ = run_eval({"tool": "json", "action": "diff", "a": '{"id": 9007199254740992}', "b": '{"id": 9007199254740993}'})
check("json-64bit-int-diff", r["ok"] and len(r["diffs"]) == 1, r)

r, _ = run_eval({"tool": "json", "action": "diff", "a": '{"a.b": 1}', "b": '{"a.b": 2}'})
check("json-dotted-key-path", r["ok"] and r["diffs"][0]["path"] == '$["a.b"]', r)

r, _ = run_eval({"tool": "json", "action": "diff", "a": '{bad', "b": '{}'})
check("json-specific-error-a", not r["ok"] and "Payload A" in r["error"], r)

# --- 7. v1.1.0 Security & Parser Audit Regressions ---
# 7.1 Scrubber URI passwords with #, /, ? (no plaintext leaks!)
r, _ = run_eval({"tool": "scrub", "input": "ERROR: postgres://prod_admin:p@ss#99%raw@db.internal:5432/billing"})
check("scrub-uri-hash-password", len(r["findings"]) == 1 and "ss#99" not in r["scrubbed"] and "<DB_PASS_1>@db.internal" in r["scrubbed"], r)

r, _ = run_eval({"tool": "scrub", "input": "postgres://prod_admin:pass#99raw@db.internal:5432/billing"})
check("scrub-uri-hash-only-password", len(r["findings"]) == 1 and "pass#99raw" not in r["scrubbed"], r)

r, _ = run_eval({"tool": "scrub", "input": "mongodb+srv://app_svc:m@ngo/key?v=1@cluster0.xyz99.mongodb.net:27017/orders"})
check("scrub-mongo-slash-q-password", len(r["findings"]) == 1 and "ngo/key" not in r["scrubbed"] and "<DB_PASS_1>@cluster0.xyz99.mongodb.net" in r["scrubbed"], r)

# 7.2 Scrubber JSON Authorization, escaped quotes, spaced KV, single-line JSON PEM
r, _ = run_eval({"tool": "scrub", "input": '{"Authorization": "Basic dXNlcjpwYXNzMTIz"}'})
check("scrub-json-authorization", len(r["findings"]) == 1 and "dXNlcjpwYXNzMTIz" not in r["scrubbed"], r)

r, _ = run_eval({"tool": "scrub", "input": r'DB_PASSWORD="prefix123\"bar_secret_99"'})
check("scrub-kv-escaped-quote", len(r["findings"]) == 1 and "bar_secret_99" not in r["scrubbed"], r)

r, _ = run_eval({"tool": "scrub", "input": 'DB_PASSWORD = "super_secret_password_123"'})
check("scrub-kv-spaced-eq", len(r["findings"]) == 1 and "super_secret_password_123" not in r["scrubbed"], r)

r, _ = run_eval({"tool": "scrub", "input": r'{"key": "-----BEGIN RSA PRIVATE KEY-----\nMIIEowIBAAKCAQEA\n-----END RSA PRIVATE KEY-----"}'})
check("scrub-json-singleline-pem", len(r["findings"]) == 1 and "MIIEowIBAAKCAQEA" not in r["scrubbed"], r)

# 7.3 Malformed JWT payload starting with '{' must fail closed (never leak raw claims)
import base64
b64u = lambda s: base64.urlsafe_b64encode(s.encode()).decode().rstrip("=")
bad_jwt = f"{b64u('{bad')}.{b64u('{\"email\":\"alice@secret.com\", BROKEN}')}.sig"
r, _ = run_eval({"tool": "auth", "input": bad_jwt})
check("jwt-malformed-fail-closed", (not r["ok"]) and "alice@secret.com" not in r.get("redacted_json", ""), r)

# 7.4 Prisma brace password, ADO.NET password with ://, build_from_fields(adonet, hosts=[])
r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "sqlserver://db.internal:1433;database=app;user=sa;password={pa;ss=leak};encrypt=true"})
check("prisma-brace-password-redact", r["password"] == "pa;ss=leak" and "ss=leak" not in r["outputs"]["redacted"], r)

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": 'Server=db.internal,1433;Database=app;User Id=sa;Password="http://mysecret";Encrypt=True'})
check("adonet-scheme-in-password-redact", r["is_ado_net"] and "mysecret" not in r["outputs"]["redacted"], r)

r, _ = run_eval({"tool": "connstr", "action": "build", "scheme": "adonet", "username": "sa", "password": "MySecretPassword", "hosts": [], "database": "app", "params": []})
check("adonet-build-empty-host-redact", r["is_ado_net"] and "MySecretPassword" not in r["outputs"]["redacted"], r)

# 7.5 URI @ in fragment / path / query & IPv6 Prisma sqlserver
r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "postgres://user:pass@db.example.com:5432/mydb#owner@team.com"})
check("uri-at-in-fragment", r["hosts"][0]["host"] == "db.example.com" and r["database"] == "mydb", r)

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "postgres://user:pass@db.example.com:5432/db@v2"})
check("uri-at-in-path", r["hosts"][0]["host"] == "db.example.com" and r["database"] == "db@v2", r)

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "postgres://user:pass@db.example.com:5432/mydb?callback=alice@example.com/hook"})
check("uri-at-in-query", r["hosts"][0]["host"] == "db.example.com" and r["database"] == "mydb", r)

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "sqlserver://[::1];database=app;user=sa;password=secret"})
check("prisma-ipv6-host", r["hosts"][0]["host"] == "[::1]" and r["hosts"][0]["port"] == "", r)

# 7.6 .env diff no false-positive on "asia" / "akia"
r, _ = run_eval({
    "tool": "env_diff",
    "example": "NEXT_PUBLIC_REGION=\nNEXT_PUBLIC_TIMEZONE=\nNEXT_PUBLIC_COUNTRY=",
    "local": "NEXT_PUBLIC_REGION=asia-east1\nNEXT_PUBLIC_TIMEZONE=Asia/Tokyo\nNEXT_PUBLIC_COUNTRY=Slovakia"
})
check("env-diff-no-asia-fp", r["issues"] == 0, r)

# 7.7 K8s ConfigMap order, quoted kind, List, and |- with blank line
r, _ = run_eval({"tool": "k8s", "action": "decode", "input": "apiVersion: v1\ndata:\n  TOKEN: aGVsbG8=\nkind: ConfigMap\n"})
check("k8s-configmap-data-before-kind", r["converted"] == 0 and "stringData:" not in r["output"], r)

r, _ = run_eval({"tool": "k8s", "action": "decode", "input": 'apiVersion: v1\nkind: "Secret"\ndata:\n  API_KEY: c2VjcmV0\n'})
check("k8s-quoted-secret-kind", r["converted"] == 1 and "stringData:" in r["output"], r)

r, _ = run_eval({"tool": "k8s", "action": "decode", "input": "apiVersion: v1\nkind: List\nitems:\n- apiVersion: v1\n  kind: Secret\n  data:\n    API_KEY: c2VjcmV0\n"})
check("k8s-list-secret-decode", r["converted"] == 1 and "stringData:" in r["output"], r)

r, _ = run_eval({"tool": "k8s", "action": "encode", "input": "apiVersion: v1\nkind: Secret\nstringData:\n  KEY1: |-\n    hello\n\n  KEY2: world\n"})
check("k8s-strip-chomp-blank-sep", r["converted"] == 2 and "KEY1: aGVsbG8=" in r["output"], r)

# --- 8. Dynamic Parsing: libpq, CLI Wrappers, JDBC, and Raw Special Chars + Flags ---
# 8.1 libpq key=value with sslmode & quoted password
r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "host=db.internal port=5432 dbname=app_db user=app_user password='p@ss5432' sslmode=require connect_timeout=10"})
p_map = {p["key"]: p["value"] for p in r["params"] if p["enabled"]}
check("libpq-single-host-params", r["ok"] and r["dialect"] == "postgres" and r["hosts"][0]["host"] == "db.internal" and r["hosts"][0]["port"] == "5432" and r["database"] == "app_db" and r["username"] == "app_user" and r["password"] == "p@ss5432" and p_map.get("sslmode") == "require" and p_map.get("connect_timeout") == "10" and "p@ss5432" not in r["outputs"]["redacted"], r)

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "host=h1.internal,h2.internal port=5432,5433 dbname=app user=svc password='a\\'b\\\\c' sslmode=verify-full"})
p_map = {p["key"]: p["value"] for p in r["params"] if p["enabled"]}
check("libpq-multihost-escapes", r["ok"] and len(r["hosts"]) == 2 and r["hosts"][1]["port"] == "5433" and r["password"] == "a'b\\c" and p_map.get("sslmode") == "verify-full", r)

# 8.2 CLI command wrappers (psql URI, psql libpq, mongosh, redis-cli -u)
r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "psql 'postgresql://app_user:p%40ss5432@db.internal:5432/app_db?sslmode=require'"})
p_map = {p["key"]: p["value"] for p in r["params"] if p["enabled"]}
check("cli-psql-uri", r["ok"] and r["username"] == "app_user" and r["password"] == "p@ss5432" and r["hosts"][0]["host"] == "db.internal" and p_map.get("sslmode") == "require", r)

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": 'psql "host=db.internal port=5432 dbname=app_db user=app_user sslmode=require"'})
p_map = {p["key"]: p["value"] for p in r["params"] if p["enabled"]}
check("cli-psql-libpq", r["ok"] and r["hosts"][0]["host"] == "db.internal" and r["database"] == "app_db" and p_map.get("sslmode") == "require", r)

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "mongosh 'mongodb+srv://app_svc:secret@cluster0.xyz99.mongodb.net/orders?retryWrites=true'"})
p_map = {p["key"]: p["value"] for p in r["params"] if p["enabled"]}
check("cli-mongosh", r["ok"] and r["dialect"] == "mongo" and r["hosts"][0]["host"] == "cluster0.xyz99.mongodb.net" and p_map.get("retryWrites") == "true", r)

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "redis-cli -u 'rediss://default:s3cr3t@redis.internal:6379/0'"})
check("cli-redis-u", r["ok"] and r["dialect"] == "redis" and r["username"] == "default" and r["password"] == "s3cr3t" and r["hosts"][0]["port"] == "6379", r)

# 8.3 JDBC URLs (PostgreSQL & SQL Server)
r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "jdbc:postgresql://db.internal:5432/app_db?user=app_user&password=secret&sslmode=require"})
p_map = {p["key"]: p["value"] for p in r["params"] if p["enabled"]}
check("jdbc-postgres-promote-creds", r["ok"] and r["dialect"] == "postgres" and r["username"] == "app_user" and r["password"] == "secret" and "user" not in p_map and "password" not in p_map and p_map.get("sslmode") == "require" and "secret" not in r["outputs"]["redacted"], r)

r, _ = run_eval({"tool": "connstr", "action": "parse", "input": "jdbc:sqlserver://myhost:1433;databaseName=mydb;user=sa;password={p;w};encrypt=true"})
p_map = {p["key"].lower(): p["value"] for p in r["params"] if p["enabled"]}
check("jdbc-sqlserver-dbname", r["ok"] and r["dialect"] == "mssql" and r["database"] == "mydb" and r["username"] == "sa" and r["password"] == "p;w" and p_map.get("encrypt") == "true" and "p;w" not in r["outputs"]["redacted"], r)

# 8.4 Raw password special chars (@, #, ?, /, :) + query flags
for label, pw in [("at", "p@ss5432"), ("hash", "p#ss5432"), ("q", "p?ss5432"), ("slash", "p/ss5432"), ("colon", "p:ss5432")]:
    r, _ = run_eval({"tool": "connstr", "action": "parse", "input": f"postgresql://app_user:{pw}@db.internal:5432/app_db?sslmode=require&connect_timeout=10"})
    p_map = {p["key"]: p["value"] for p in r["params"] if p["enabled"]}
    check(f"raw-pw-{label}-with-flags", r["ok"] and r["password"] == pw and r["hosts"][0]["host"] == "db.internal" and p_map.get("sslmode") == "require" and p_map.get("connect_timeout") == "10", r)

# --- 9. Smart Clipboard Auto-Detector (`odt detect`) ---
r, _ = run_eval({"tool": "detect", "input": "postgresql://app_user:p@ss5432@db.internal:5432/app_db?sslmode=require"})
check("detect-connstr-pg", r["ok"] and r["tool"] == "connstr", r)

r, _ = run_eval({"tool": "detect", "input": "Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ1c3JfMSJ9.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c"})
check("detect-jwt-bearer", r["ok"] and r["tool"] == "jwt", r)

r, _ = run_eval({"tool": "detect", "input": "apiVersion: v1\nkind: Secret\ndata:\n  TOKEN: c2VjcmV0\n"})
check("detect-k8s-decode", r["ok"] and r["tool"] == "k8s" and r["subtool"] == "decode", r)

r, _ = run_eval({"tool": "detect", "input": "apiVersion: v1\nkind: Secret\nstringData:\n  TOKEN: secret\n"})
check("detect-k8s-encode", r["ok"] and r["tool"] == "k8s" and r["subtool"] == "encode", r)

r, _ = run_eval({"tool": "detect", "input": '{"service":"billing","ok":true}'})
check("detect-json", r["ok"] and r["tool"] == "json", r)

r, _ = run_eval({"tool": "detect", "input": "ERROR db=postgres://admin:pw@db.internal:5432/app\nGH=ghp_DemoTokenValue1234567890abcdef"})
check("detect-scrub-multiline-log", r["ok"] and r["tool"] == "scrub", r)

r, _ = run_eval({"tool": "detect", "input": "DATABASE_URL=postgres://localhost/app\nREDIS_URL=redis://localhost:6379\n"})
check("detect-env-file", r["ok"] and r["tool"] == "env" and r["subtool"] == "diff", r)

r, _ = run_eval({"tool": "detect", "input": "   \n  "})
check("detect-empty-false", not r["ok"], r)

print(f"REAL-USAGE TEST SUITE: passed={passed} failed={failed}")
sys.exit(0 if failed == 0 else 1)
PY
