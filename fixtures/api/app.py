"""One endpoint that reads from Postgres; the self-test runs the reusable workflows on it."""

import os

import psycopg
from fastapi import FastAPI

app = FastAPI()


@app.get("/api/hello")
def hello() -> dict[str, str]:
    # psycopg does not understand SQLAlchemy's "+driver" suffix.
    url = os.environ["DATABASE_URL"].replace("+psycopg", "")
    with psycopg.connect(url) as conn:
        row = conn.execute("SELECT 'hello from postgres'").fetchone()
    assert row
    return {"message": row[0]}
