"""Database initialization and access module using SQLite."""

import os
import sqlite3

import bcrypt

DB_PATH = os.getenv("SQLITE_DB_PATH", "/data/sqlite.db")


def get_connection() -> sqlite3.Connection:
    """Return a new connection to the SQLite database."""
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn


def init_db() -> None:
    """Create the users table and seed a demo user if the table is empty."""
    os.makedirs(os.path.dirname(DB_PATH), exist_ok=True)
    conn = get_connection()
    cur = conn.cursor()

    cur.execute(
        """
        CREATE TABLE IF NOT EXISTS users (
            id          INTEGER PRIMARY KEY AUTOINCREMENT,
            username    TEXT    NOT NULL UNIQUE,
            password_hash TEXT  NOT NULL,
            created_at  TEXT    NOT NULL DEFAULT (datetime('now'))
        )
        """
    )
    conn.commit()

    # Seed demo user if no users exist
    cur.execute("SELECT COUNT(*) AS cnt FROM users")
    count = cur.fetchone()["cnt"]
    if count == 0:
        hashed = bcrypt.hashpw("demo123".encode(), bcrypt.gensalt()).decode()
        cur.execute(
            "INSERT INTO users (username, password_hash) VALUES (?, ?)",
            ("demo", hashed),
        )
        conn.commit()
        print("[db] Seeded demo user (demo / demo123)")

    conn.close()
    print(f"[db] Database ready at {DB_PATH}")
