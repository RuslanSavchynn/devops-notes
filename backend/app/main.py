"""Notes API: a minimal stateful service used as the deployment target of the DevOps project."""

import os
import time
from contextlib import asynccontextmanager

import psycopg
from fastapi import FastAPI, HTTPException, Response
from psycopg.rows import dict_row
from pydantic import BaseModel, Field

APP_VERSION = os.getenv("APP_VERSION", "dev")


def database_url() -> str:
    if url := os.getenv("DATABASE_URL"):
        return url
    return (
        f"postgresql://{os.getenv('POSTGRES_USER', 'notes')}:{os.getenv('POSTGRES_PASSWORD', 'notes')}"
        f"@{os.getenv('POSTGRES_HOST', 'db')}:{os.getenv('POSTGRES_PORT', '5432')}"
        f"/{os.getenv('POSTGRES_DB', 'notes')}"
    )


def connect() -> psycopg.Connection:
    return psycopg.connect(database_url(), row_factory=dict_row, connect_timeout=3)


SCHEMA = """
CREATE TABLE IF NOT EXISTS notes (
    id         SERIAL PRIMARY KEY,
    title      TEXT NOT NULL,
    body       TEXT NOT NULL DEFAULT '',
    done       BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
"""


def init_db(attempts: int = 10, delay: float = 2.0) -> None:
    """Create the schema, waiting for Postgres for a while instead of crash-looping at boot."""
    for attempt in range(1, attempts + 1):
        try:
            with connect() as conn:
                conn.execute(SCHEMA)
            return
        except psycopg.OperationalError:
            if attempt == attempts:
                raise  # give up: the container exits and Docker's restart policy takes over
            time.sleep(delay)


@asynccontextmanager
async def lifespan(_: FastAPI):
    init_db()
    yield


app = FastAPI(title="Notes API", version=APP_VERSION, lifespan=lifespan)


class NoteIn(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    body: str = Field(default="", max_length=5000)
    done: bool = False


class Note(NoteIn):
    id: int


@app.get("/health")
def health(response: Response):
    """Liveness + DB readiness. Used by Docker HEALTHCHECK and the CD smoke test."""
    try:
        with connect() as conn:
            conn.execute("SELECT 1")
        return {"status": "ok", "db": "ok", "version": APP_VERSION}
    except psycopg.Error as exc:
        response.status_code = 503
        return {"status": "degraded", "db": "error", "detail": str(exc), "version": APP_VERSION}


@app.get("/notes", response_model=list[Note])
def list_notes():
    with connect() as conn:
        return conn.execute("SELECT id, title, body, done FROM notes ORDER BY id DESC").fetchall()


@app.post("/notes", response_model=Note, status_code=201)
def create_note(note: NoteIn):
    with connect() as conn:
        return conn.execute(
            "INSERT INTO notes (title, body, done) VALUES (%s, %s, %s) RETURNING id, title, body, done",
            (note.title, note.body, note.done),
        ).fetchone()


@app.put("/notes/{note_id}", response_model=Note)
def update_note(note_id: int, note: NoteIn):
    with connect() as conn:
        row = conn.execute(
            "UPDATE notes SET title=%s, body=%s, done=%s WHERE id=%s RETURNING id, title, body, done",
            (note.title, note.body, note.done, note_id),
        ).fetchone()
    if row is None:
        raise HTTPException(status_code=404, detail="Note not found")
    return row


@app.delete("/notes/{note_id}", status_code=204)
def delete_note(note_id: int):
    with connect() as conn:
        deleted = conn.execute("DELETE FROM notes WHERE id=%s", (note_id,)).rowcount
    if not deleted:
        raise HTTPException(status_code=404, detail="Note not found")
    return Response(status_code=204)
