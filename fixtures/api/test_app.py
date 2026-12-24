import os

import pytest
from fastapi.testclient import TestClient

from app import app


def test_hello(monkeypatch: pytest.MonkeyPatch) -> None:
    # The self-test passes database-env: FIXTURE_DATABASE_URL.
    monkeypatch.setenv("DATABASE_URL", os.environ["FIXTURE_DATABASE_URL"])
    assert TestClient(app).get("/api/hello").json() == {
        "message": "hello from postgres"
    }
