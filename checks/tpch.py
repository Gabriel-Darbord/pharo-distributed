# /// script
# requires-python = ">=3.10,<3.14"
# dependencies = ["duckdb==1.3.2"]
# ///
"""Write the TPC-H tables and the answers of DuckDB, for DsTpch to compare with.

    uv run checks/tpch.py <directory> [scale]

The tables go to <directory>/<table>.csv, separated by |, without a header.
The answers go to <directory>/q01.csv ... q22.csv, with a header.
"""
import pathlib
import sys

import duckdb

directory = pathlib.Path(sys.argv[1])
scale = float(sys.argv[2]) if len(sys.argv) > 2 else 0.1
directory.mkdir(parents=True, exist_ok=True)
base = duckdb.connect()
base.execute("INSTALL tpch; LOAD tpch;")
base.execute(f"CALL dbgen(sf = {scale})")
for (table,) in base.execute("SHOW TABLES").fetchall():
    path = directory / f"{table}.csv"
    base.execute(f"COPY {table} TO '{path}' (HEADER false, DELIMITER '|')")
    print(table, base.execute(f"SELECT count(*) FROM {table}").fetchone()[0])
for number, query in base.execute("FROM tpch_queries()").fetchall():
    path = directory / f"q{number:02}.csv"
    base.execute(f"COPY ({query.rstrip().rstrip(';')}) TO '{path}' (HEADER true, DELIMITER '|')")
    (directory / f"q{number:02}.sql").write_text(query)
print("DuckDB", duckdb.__version__, "scale", scale)
