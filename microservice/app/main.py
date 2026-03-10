"""User-service — FastAPI application with /login, /verify, /users, /health."""

from fastapi import FastAPI, HTTPException, Header
from pydantic import BaseModel
import bcrypt

from app.database import get_connection, init_db
from app.auth import create_token, verify_token

app = FastAPI(title="User Service", version="1.0.0")


# --------------- Models ---------------
class LoginRequest(BaseModel):
    username: str
    password: str


# --------------- Startup ---------------
@app.on_event("startup")
def startup() -> None:
    init_db()


# --------------- Endpoints ---------------
@app.get("/health")
def health():
    """Public health-check endpoint."""
    return {"status": "ok"}


@app.post("/login")
def login(body: LoginRequest):
    """Authenticate user and return a JWT."""
    conn = get_connection()
    cur = conn.cursor()
    cur.execute(
        "SELECT id, username, password_hash FROM users WHERE username = ?",
        (body.username,),
    )
    row = cur.fetchone()
    conn.close()

    if row is None:
        raise HTTPException(status_code=401, detail="Invalid credentials")

    if not bcrypt.checkpw(body.password.encode(), row["password_hash"].encode()):
        raise HTTPException(status_code=401, detail="Invalid credentials")

    token = create_token(row["username"])
    return {"token": token}


@app.get("/verify")
def verify_jwt(authorization: str = Header(default=None)):
    """Public endpoint to verify a JWT token's validity."""
    if not authorization:
        raise HTTPException(status_code=400, detail="Authorization header missing")

    token = authorization.removeprefix("Bearer ").strip()
    payload = verify_token(token)
    if payload is None:
        raise HTTPException(status_code=401, detail="Invalid or expired token")

    return {"valid": True, "payload": payload}


@app.get("/users")
def list_users():
    """Return list of users. Protected via Kong JWT plugin at gateway level."""
    conn = get_connection()
    cur = conn.cursor()
    cur.execute("SELECT id, username, created_at FROM users ORDER BY id")
    rows = [dict(r) for r in cur.fetchall()]
    conn.close()
    return {"users": rows}
