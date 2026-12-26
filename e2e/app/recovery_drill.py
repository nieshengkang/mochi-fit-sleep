"""Bounded synthetic load and in-memory restore checks for disposable APP-16 databases."""
from concurrent.futures import ThreadPoolExecutor
import math
import subprocess
import time

import pymysql


def benchmark(client, day, headers, expected):
    def read(_):
        start = time.perf_counter()
        res = client.get("/api/v1/home/summary", params={"day": day}, headers=headers)
        if res.status_code != 200 or res.json() != expected:
            raise RuntimeError("Concurrent summary changed or failed")
        return (time.perf_counter() - start) * 1000

    metrics = []
    for workers in (1, 4, 8):
        start = time.perf_counter()
        with ThreadPoolExecutor(max_workers=workers) as pool:
            times = sorted(pool.map(read, range(32)))
        elapsed = time.perf_counter() - start
        metrics.append({"parallel": workers, "count": len(times),
                        "rps": round(len(times) / elapsed, 1),
                        "p50_ms": round(times[15], 1),
                        "p95_ms": round(times[math.ceil(.95 * len(times)) - 1], 1),
                        "max_ms": round(times[-1], 1)})
    return {"case": "OPS-read-summary", "ok": True, "samples": metrics}


def restore(source, target, port, other_port, database, user, password):
    """Run only on containers created by the enclosing isolated harness."""
    if source == target or port == other_port:
        raise ValueError("Restore requires an independent target")

    def tables(db_port):
        result = {}
        with pymysql.connect(host="127.0.0.1", port=db_port, user=user, password=password,
                             database=database, read_timeout=10) as conn, conn.cursor() as cur:
            cur.execute("SHOW TABLES")
            for name, in cur.fetchall():
                if not name.replace("_", "").isalnum():
                    raise ValueError("Unexpected fixture table")
                cur.execute(f"SELECT * FROM `{name}`")
                result[name] = sorted(cur.fetchall(), key=repr)
        return result

    before = tables(port)
    if not before.get("accounts") or tables(other_port):
        raise RuntimeError("Expected populated source and empty target")
    # Never persist account records or print SQL / tool errors containing data.
    def command(container, tool):
        return ["docker", "exec", "-i", container, "sh", "-ec",
                'export MYSQL_PWD="$MYSQL_PASSWORD"; exec ' + tool + ' -u "$MYSQL_USER" "$MYSQL_DATABASE"']

    dump = subprocess.run(command(source, "mysqldump --single-transaction --hex-blob --no-tablespaces "
                                  "--set-gtid-purged=OFF --skip-add-drop-table"),
                          check=True, capture_output=True, timeout=60).stdout
    subprocess.run(command(target, "mysql"), input=dump, capture_output=True, check=True, timeout=60)
    if tables(other_port) != before:
        raise RuntimeError("Restored rows or migration revision differ")
    return {"case": "OPS-restore", "ok": True, "tables_including_alembic": len(before),
            "rows": sum(map(len, before.values()))}
