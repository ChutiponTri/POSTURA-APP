"""Apply supabase/migrations/*.sql to a throwaway local Postgres with minimal
Supabase stubs (auth schema, roles) and run supabase/tests/rls_test.sql.

Setup (once):  python3 -m venv .venv && .venv/bin/pip install pgserver
Run:           .venv/bin/python -I tools/test_migration.py
"""
import pathlib
import sys
import tempfile

import pgserver

ROOT = pathlib.Path(__file__).resolve().parent.parent

STUBS = """
create role anon nologin;
create role authenticated nologin;
create role service_role nologin bypassrls;
create schema auth;
create table auth.users (id uuid primary key, email text);
create function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;
grant usage on schema auth, public to anon, authenticated;
grant execute on function auth.uid() to anon, authenticated;
"""


def main() -> int:
    with tempfile.TemporaryDirectory() as d:
        srv = pgserver.get_server(d, cleanup_mode="delete")
        srv.psql("create database t;")

        def run(sql: str) -> str:
            path = pathlib.Path(d) / "q.sql"
            path.write_text(sql)
            return srv.psql(f"\\c t\n\\set ON_ERROR_STOP 1\n\\i {path}\n")

        run(STUBS)
        for mig in sorted((ROOT / "supabase" / "migrations").glob("*.sql")):
            out = run(mig.read_text())
            if "ERROR" in out:
                print(f"--- {mig.name} FAILED\n{out}")
                return 1
            print(f"applied {mig.name}")
        out = run((ROOT / "supabase" / "tests" / "rls_test.sql").read_text())
        print(out[-1500:])
        return 0 if "ALL RLS TESTS PASSED" in out and "ERROR" not in out else 1


if __name__ == "__main__":
    sys.exit(main())
