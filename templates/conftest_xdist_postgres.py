"""One Postgres database per pytest-xdist worker (pattern; Tori's version lands later).

Copy to tests/conftest.py and use with `py-uv.yml` (`postgres: true`, `xdist-workers: auto`).

The controller migrates the TEST_DATABASE_URL database once, before workers start. Each worker then
clones it with CREATE DATABASE ... TEMPLATE and points DATABASE_URL and TEST_DATABASE_URL at the
clone. Tests may commit freely; workers never see each other's rows. Without xdist, tests use the
migrated database itself.

Rules:
- Nothing may hold a connection to the template while workers clone it.
- Read the database URL after this hook runs, not at import time of this file.
- The database role needs CREATEDB.
"""

import os
import subprocess
from urllib.parse import urlsplit

import psycopg
import pytest
from psycopg import sql


def migrate() -> None:
    """Build the schema in DATABASE_URL. Edit this for the project."""
    subprocess.run(["alembic", "upgrade", "head"], check=True)


def pytest_configure(config: pytest.Config) -> None:
    url = os.environ.get("TEST_DATABASE_URL")
    if not url:
        return
    worker = os.environ.get("PYTEST_XDIST_WORKER")
    if worker is None:
        os.environ["DATABASE_URL"] = url
        migrate()
        return

    parts = urlsplit(url)
    template = parts.path.lstrip("/")
    clone = f"{template}_{worker}"
    # psycopg does not understand SQLAlchemy's "+driver" suffix.
    admin = parts._replace(scheme=parts.scheme.split("+")[0], path="/postgres").geturl()
    with psycopg.connect(admin, autocommit=True) as conn:
        conn.execute(
            sql.SQL("DROP DATABASE IF EXISTS {} WITH (FORCE)").format(sql.Identifier(clone))
        )
        conn.execute(
            sql.SQL("CREATE DATABASE {} TEMPLATE {}").format(
                sql.Identifier(clone), sql.Identifier(template)
            )
        )
    cloned = parts._replace(path=f"/{clone}").geturl()
    os.environ["DATABASE_URL"] = os.environ["TEST_DATABASE_URL"] = cloned
