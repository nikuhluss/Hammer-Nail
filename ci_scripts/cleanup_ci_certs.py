#!/usr/bin/env python3
"""Manage Apple signing certificates for ephemeral GitHub Actions runners.

Every macos-latest runner starts with an empty keychain, so
`xcodebuild … -allowProvisioningUpdates` mints new Apple Development /
Distribution certificates on each Release run. Apple accounts cap the number of
active certificates; after enough runs archive fails with
"Choose a certificate to revoke".

This script uses the same App Store Connect API key already written for archive
(`API_KEY_PATH`, `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`)
and depends only on the Python standard library plus `openssl` (present on
macos-latest). It never logs private keys or JWTs.

Subcommands:
  preflight --snapshot PATH
      List certificates, revoke excess CI-managed types (keep the oldest 1 per
      type so a local MacBook cert is preserved), write remaining IDs to PATH.
  cleanup --snapshot PATH
      Revoke certificates created during this CI run (IDs not in the snapshot),
      limited to CI-managed development/distribution types. Transient API
      errors are logged as warnings and do not fail the process.
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Callable, Optional

API_BASE = "https://api.appstoreconnect.apple.com"
JWT_LIFETIME_SECONDS = 15 * 60

# Types that Xcode CI commonly mints (and that hit Apple's per-type caps).
# Never touch Mac-only, Push / APNs, PassKit, etc.
CI_MANAGED_CERTIFICATE_TYPES = frozenset(
    {
        "DEVELOPMENT",
        "IOS_DEVELOPMENT",
        "DISTRIBUTION",
        "IOS_DISTRIBUTION",
    }
)


class ASCError(Exception):
    """App Store Connect API error with optional HTTP status / body."""

    def __init__(self, message: str, *, status: Optional[int] = None, body: Any = None):
        super().__init__(message)
        self.status = status
        self.body = body


@dataclass(frozen=True)
class CertificateInfo:
    id: str
    certificate_type: str
    name: str
    display_name: str
    expiration_date: str  # ISO-8601 from Apple

    @property
    def sort_key(self) -> str:
        """Oldest cert first: Apple certs last ~1 year, so earliest expiry == oldest."""
        return self.expiration_date or ""


def parse_expiration(value: str) -> Optional[datetime]:
    """Apple returns UTC timestamps; fractional seconds and offset are dropped."""
    try:
        return datetime.strptime(value[:19], "%Y-%m-%dT%H:%M:%S").replace(tzinfo=timezone.utc)
    except ValueError:
        return None


def b64url_encode(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def normalize_private_key(raw: str) -> str:
    """Accept raw PEM or base64-encoded PEM (with optional escaped newlines)."""
    text = (raw or "").strip().strip('"').strip("'")
    if not text:
        raise ValueError("API key PEM is empty")

    expanded = text.replace("\\n", "\n")
    if "-----BEGIN" in expanded:
        return expanded.strip()

    cleaned = "".join(text.split())
    try:
        decoded_bytes = base64.b64decode(cleaned, validate=False)
        decoded = decoded_bytes.decode("utf-8").strip().replace("\\n", "\n")
    except (ValueError, UnicodeDecodeError) as exc:
        raise ValueError("API key must be raw PEM or base64-encoded PEM") from exc

    if "-----BEGIN" not in decoded:
        raise ValueError("API key decoded successfully but is not a PEM key")
    return decoded.strip()


def _read_der_length(data: bytes, offset: int) -> tuple[int, int]:
    if offset >= len(data):
        raise ValueError("Truncated DER length")
    first = data[offset]
    if first < 0x80:
        return first, offset + 1
    count = first & 0x7F
    start = offset + 1
    end = start + count
    if count == 0 or end > len(data):
        raise ValueError("Invalid DER length")
    value = int.from_bytes(data[start:end], "big")
    return value, end


def _read_der_integer(data: bytes, offset: int) -> tuple[bytes, int]:
    if offset >= len(data) or data[offset] != 0x02:
        raise ValueError("Expected DER INTEGER")
    length, pos = _read_der_length(data, offset + 1)
    end = pos + length
    if end > len(data):
        raise ValueError("Truncated DER INTEGER")
    return data[pos:end], end


def der_ecdsa_to_jose(der_sig: bytes, *, size: int = 32) -> bytes:
    """Convert OpenSSL ECDSA DER signature to JWT ES256 raw R||S (64 bytes)."""
    if not der_sig or der_sig[0] != 0x30:
        raise ValueError("Expected DER SEQUENCE for ECDSA signature")
    _seq_len, pos = _read_der_length(der_sig, 1)
    r_bytes, pos = _read_der_integer(der_sig, pos)
    s_bytes, pos = _read_der_integer(der_sig, pos)
    # Strip sign-extension zero bytes, then left-pad to curve size.
    r_int = int.from_bytes(r_bytes, "big")
    s_int = int.from_bytes(s_bytes, "big")
    return r_int.to_bytes(size, "big") + s_int.to_bytes(size, "big")


def openssl_es256_sign(signing_input: bytes, private_key_pem: str) -> bytes:
    """Sign with ES256 via openssl (no PyJWT / cryptography dependency)."""
    with tempfile.TemporaryDirectory(prefix="asc-jwt-") as tmp:
        key_path = Path(tmp) / "AuthKey.p8"
        key_path.write_text(private_key_pem, encoding="utf-8")
        key_path.chmod(0o600)
        result = subprocess.run(
            ["openssl", "dgst", "-sha256", "-sign", str(key_path)],
            input=signing_input,
            capture_output=True,
            check=False,
        )
        if result.returncode != 0:
            err = (result.stderr or b"").decode("utf-8", errors="replace").strip()
            raise RuntimeError(f"openssl ES256 sign failed: {err or 'unknown error'}")
        return der_ecdsa_to_jose(result.stdout)


def generate_token(
    *,
    key_id: str,
    issuer_id: str,
    private_key_pem: str,
    now: Optional[int] = None,
    sign_fn: Optional[Callable[[bytes, str], bytes]] = None,
) -> str:
    issued_at = int(now if now is not None else time.time())
    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    payload = {
        "iss": issuer_id,
        "iat": issued_at,
        "exp": issued_at + JWT_LIFETIME_SECONDS,
        "aud": "appstoreconnect-v1",
    }
    signing_input = (
        f"{b64url_encode(json.dumps(header, separators=(',', ':')).encode('utf-8'))}."
        f"{b64url_encode(json.dumps(payload, separators=(',', ':')).encode('utf-8'))}"
    ).encode("ascii")
    signer = sign_fn or openssl_es256_sign
    signature = signer(signing_input, private_key_pem)
    return f"{signing_input.decode('ascii')}.{b64url_encode(signature)}"


def format_apple_errors(body: Any) -> str:
    if not isinstance(body, dict):
        return str(body)
    errors = body.get("errors")
    if not isinstance(errors, list) or not errors:
        return json.dumps(body, sort_keys=True)[:500]
    parts = []
    for err in errors:
        if not isinstance(err, dict):
            parts.append(str(err))
            continue
        code = err.get("code", "?")
        title = err.get("title", "")
        detail = err.get("detail", "")
        parts.append(f"[{code}] {title}: {detail}".strip())
    return "; ".join(parts)


class ASCClient:
    def __init__(
        self,
        *,
        token: str,
        request_fn: Optional[Callable[..., Any]] = None,
    ):
        self.token = token
        self._request_fn = request_fn

    def _headers(self) -> dict[str, str]:
        return {
            "Authorization": f"Bearer {self.token}",
            "Content-Type": "application/json",
            "Accept": "application/json",
        }

    def request(
        self,
        method: str,
        path: str,
        *,
        allow_statuses: Optional[set[int]] = None,
    ) -> tuple[int, Any]:
        method_u = method.upper()
        url = path if path.startswith("http") else f"{API_BASE}{path}"
        headers = self._headers()

        if self._request_fn is not None:
            status, body = self._request_fn(method_u, url, headers)
            allowed = allow_statuses or set()
            if status >= 400 and status not in allowed:
                raise ASCError(
                    f"{method_u} {path} failed ({status}): {format_apple_errors(body)}",
                    status=status,
                    body=body,
                )
            return status, body

        req = urllib.request.Request(url, method=method_u, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                raw = resp.read()
                status = resp.getcode()
                body: Any = json.loads(raw.decode("utf-8")) if raw else None
                return status, body
        except urllib.error.HTTPError as exc:
            raw = exc.read()
            try:
                body = json.loads(raw.decode("utf-8")) if raw else None
            except ValueError:
                body = raw.decode("utf-8", errors="replace") if raw else None
            allowed = allow_statuses or set()
            if exc.code in allowed:
                return exc.code, body
            raise ASCError(
                f"{method_u} {path} failed ({exc.code}): {format_apple_errors(body)}",
                status=exc.code,
                body=body,
            ) from exc


def parse_certificate(item: dict[str, Any]) -> CertificateInfo:
    attrs = item.get("attributes") or {}
    return CertificateInfo(
        id=str(item["id"]),
        certificate_type=str(attrs.get("certificateType") or ""),
        name=str(attrs.get("name") or ""),
        display_name=str(attrs.get("displayName") or attrs.get("name") or ""),
        expiration_date=str(attrs.get("expirationDate") or ""),
    )


def list_certificates(client: ASCClient, *, limit: int = 200) -> list[CertificateInfo]:
    """GET /v1/certificates with pagination via links.next."""
    items: list[CertificateInfo] = []
    next_url: Optional[str] = f"/v1/certificates?limit={limit}"
    while next_url:
        _status, body = client.request("GET", next_url)
        data = (body or {}).get("data") or []
        if isinstance(data, list):
            for raw in data:
                if isinstance(raw, dict) and "id" in raw:
                    items.append(parse_certificate(raw))
        links = (body or {}).get("links") or {}
        nxt = links.get("next")
        next_url = str(nxt) if nxt else None
    return items


def cert_label(cert: CertificateInfo) -> str:
    label = cert.display_name or cert.name or "(unnamed)"
    exp = cert.expiration_date or "unknown-expiry"
    return f"id={cert.id} type={cert.certificate_type} name={label!r} expires={exp}"


def revoke_certificate(client: ASCClient, cert_id: str) -> str:
    """DELETE /v1/certificates/{id}. Returns 'revoked', 'already-gone', or raises."""
    status, _body = client.request(
        "DELETE",
        f"/v1/certificates/{cert_id}",
        allow_statuses={404},
    )
    if status == 404:
        return "already-gone"
    # Success is typically 204 No Content.
    return "revoked"


def group_by_type(certs: list[CertificateInfo]) -> dict[str, list[CertificateInfo]]:
    grouped: dict[str, list[CertificateInfo]] = {}
    for cert in certs:
        if cert.certificate_type not in CI_MANAGED_CERTIFICATE_TYPES:
            continue
        grouped.setdefault(cert.certificate_type, []).append(cert)
    for cert_type, group in grouped.items():
        group.sort(key=lambda c: (c.sort_key, c.id))
    return grouped


def select_excess_to_revoke(
    certs: list[CertificateInfo],
    *,
    keep_per_type: int = 1,
    now: Optional[datetime] = None,
) -> tuple[list[CertificateInfo], list[CertificateInfo]]:
    """Keep the oldest `keep_per_type` certs per CI-managed type; revoke newer excess.

    Returns (to_revoke, to_keep_among_managed).
    Unrelated certificate types are ignored entirely. Expired or undated certs are
    never revoked and never fill the "oldest" slot, which would otherwise cause the
    valid local certificate to be revoked as excess.
    """
    current = now or datetime.now(timezone.utc)
    to_revoke: list[CertificateInfo] = []
    to_keep: list[CertificateInfo] = []
    grouped = group_by_type(certs)
    for cert_type, group in sorted(grouped.items()):
        active: list[CertificateInfo] = []
        for cert in group:
            expires = parse_expiration(cert.expiration_date)
            if expires is not None and expires > current:
                active.append(cert)
            else:
                to_keep.append(cert)
        keep = active[:keep_per_type]
        excess = active[keep_per_type:]
        to_keep.extend(keep)
        to_revoke.extend(excess)
        if excess:
            print(
                f"  type {cert_type}: {len(active)} active → "
                f"keep {len(keep)} oldest, revoke {len(excess)} newer"
            )
    return to_revoke, to_keep


def write_snapshot(path: Path, certificate_ids: list[str]) -> None:
    payload = {
        "certificate_ids": sorted(set(certificate_ids)),
        "captured_at": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    }
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def read_snapshot(path: Path) -> set[str]:
    data = json.loads(path.read_text(encoding="utf-8"))
    if isinstance(data, list):
        return {str(x) for x in data}
    ids = data.get("certificate_ids") or []
    return {str(x) for x in ids}


def load_auth_from_env() -> tuple[str, str, str]:
    key_id = os.environ.get("APP_STORE_CONNECT_API_KEY_ID", "").strip()
    issuer_id = os.environ.get("APP_STORE_CONNECT_ISSUER_ID", "").strip()
    key_path = os.environ.get("API_KEY_PATH", "").strip()
    missing = []
    if not key_id:
        missing.append("APP_STORE_CONNECT_API_KEY_ID")
    if not issuer_id:
        missing.append("APP_STORE_CONNECT_ISSUER_ID")
    if not key_path:
        missing.append("API_KEY_PATH")
    if missing:
        raise SystemExit(
            "Missing required environment variable(s): "
            + ", ".join(f"`{m}`" for m in missing)
        )
    pem_path = Path(key_path)
    if not pem_path.is_file():
        raise SystemExit(f"API_KEY_PATH does not exist or is not a file: {key_path}")
    private_key = normalize_private_key(pem_path.read_text(encoding="utf-8"))
    return key_id, issuer_id, private_key


def build_client_from_env(
    *,
    request_fn: Optional[Callable[..., Any]] = None,
    sign_fn: Optional[Callable[[bytes, str], bytes]] = None,
) -> ASCClient:
    key_id, issuer_id, private_key = load_auth_from_env()
    token = generate_token(
        key_id=key_id,
        issuer_id=issuer_id,
        private_key_pem=private_key,
        sign_fn=sign_fn,
    )
    return ASCClient(token=token, request_fn=request_fn)


def run_preflight(client: ASCClient, snapshot_path: Path) -> int:
    print("Certificate preflight (revoke excess, snapshot remaining IDs)")
    certs = list_certificates(client)
    print(f"Fetched {len(certs)} certificate(s) from App Store Connect")

    managed = [c for c in certs if c.certificate_type in CI_MANAGED_CERTIFICATE_TYPES]
    other = len(certs) - len(managed)
    print(
        f"CI-managed development/distribution: {len(managed)}; "
        f"ignored other types: {other}"
    )

    to_revoke, kept_managed = select_excess_to_revoke(managed, keep_per_type=1)
    for cert in to_revoke:
        print(f"  revoking excess: {cert_label(cert)}")
        result = revoke_certificate(client, cert.id)
        print(f"    → {result}")

    for cert in kept_managed:
        print(f"  keeping: {cert_label(cert)}")

    # Snapshot IDs that remain after preflight (all types; cleanup filters by type).
    remaining_ids = {c.id for c in certs} - {c.id for c in to_revoke}
    # Re-list is more accurate if some revokes were already-gone; use computed set.
    write_snapshot(snapshot_path, sorted(remaining_ids))
    print(f"Wrote snapshot ({len(remaining_ids)} id(s)) → {snapshot_path}")
    return 0


def run_cleanup(client: Optional[ASCClient], snapshot_path: Path) -> int:
    """Revoke certs minted this run. Always returns 0.

    A failure here, after a successful upload, would make auto-rerun-release.yml
    retry the release with an already-used build number.
    """
    print("Certificate cleanup (revoke ephemeral certs minted this CI run)")
    try:
        if not snapshot_path.is_file():
            print(
                f"WARNING: snapshot missing at {snapshot_path}; skipping cleanup",
                file=sys.stderr,
            )
            return 0
        preexisting = read_snapshot(snapshot_path)
        print(f"Snapshot contains {len(preexisting)} pre-existing certificate id(s)")

        client = client or build_client_from_env()
        certs = list_certificates(client)
        print(f"Fetched {len(certs)} certificate(s) after archive")

        ephemeral = [
            c
            for c in certs
            if c.certificate_type in CI_MANAGED_CERTIFICATE_TYPES
            and c.id not in preexisting
        ]
        if not ephemeral:
            print("No ephemeral CI certificates to revoke.")
            return 0

        for cert in ephemeral:
            print(f"  revoking ephemeral: {cert_label(cert)}")
            try:
                result = revoke_certificate(client, cert.id)
                print(f"    → {result}")
            except Exception as exc:  # noqa: BLE001 - still try the remaining certs
                print(
                    f"WARNING: failed to revoke {cert.id}: {exc}",
                    file=sys.stderr,
                )
        print("Cleanup finished.")
        return 0
    except ASCError as exc:
        print(f"WARNING: certificate cleanup hit API error (ignored): {exc}", file=sys.stderr)
        return 0
    except (Exception, SystemExit) as exc:  # noqa: BLE001 - never fail the release job
        print(
            f"WARNING: certificate cleanup failed unexpectedly (ignored): "
            f"{type(exc).__name__}: {exc}",
            file=sys.stderr,
        )
        return 0


def parse_args(argv: Optional[list[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Preflight/cleanup Apple CI signing certificates via App Store Connect API."
    )
    sub = parser.add_subparsers(dest="command", required=True)

    pre = sub.add_parser(
        "preflight",
        help="Revoke excess CI certs (keep oldest 1 per type) and write snapshot JSON.",
    )
    pre.add_argument(
        "--snapshot",
        required=True,
        type=Path,
        help="Path to write remaining certificate IDs (JSON).",
    )

    clean = sub.add_parser(
        "cleanup",
        help="Revoke certificates created this run (not in snapshot).",
    )
    clean.add_argument(
        "--snapshot",
        required=True,
        type=Path,
        help="Path to pre-existing certificate IDs JSON from preflight.",
    )
    return parser.parse_args(argv)


def main(
    argv: Optional[list[str]] = None,
    *,
    client: Optional[ASCClient] = None,
) -> int:
    args = parse_args(argv)
    if args.command == "preflight":
        return run_preflight(client or build_client_from_env(), args.snapshot)
    if args.command == "cleanup":
        return run_cleanup(client, args.snapshot)
    raise SystemExit(f"Unknown command: {args.command}")


if __name__ == "__main__":
    raise SystemExit(main())
