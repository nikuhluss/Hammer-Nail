#!/usr/bin/env python3
"""Unit tests for cleanup_ci_certs.py (no live App Store Connect calls)."""

from __future__ import annotations

import base64
import json
import sys
import tempfile
import unittest
import urllib.error
from pathlib import Path
from unittest import mock
from urllib.parse import urlparse

sys.path.insert(0, str(Path(__file__).resolve().parent))

import cleanup_ci_certs as certs  # noqa: E402


def _fake_sign(signing_input: bytes, private_key_pem: str) -> bytes:
    # Deterministic 64-byte stand-in for ES256 R||S (tests never hit Apple).
    digest = (signing_input + private_key_pem.encode("utf-8"))[:64]
    return digest.ljust(64, b"\0")


def _cert(
    cert_id: str,
    cert_type: str,
    *,
    name: str = "Dev",
    expiration: str,
) -> dict:
    return {
        "type": "certificates",
        "id": cert_id,
        "attributes": {
            "certificateType": cert_type,
            "name": name,
            "displayName": name,
            "expirationDate": expiration,
        },
    }


class DerJoseTests(unittest.TestCase):
    def test_der_ecdsa_to_jose_pads_r_and_s(self):
        # SEQUENCE { INTEGER 1, INTEGER 2 } → 32-byte R || 32-byte S
        der = bytes.fromhex("3006020101020102")
        raw = certs.der_ecdsa_to_jose(der, size=32)
        self.assertEqual(len(raw), 64)
        self.assertEqual(int.from_bytes(raw[:32], "big"), 1)
        self.assertEqual(int.from_bytes(raw[32:], "big"), 2)

    def test_der_with_leading_zero_sign_byte(self):
        # INTEGER with high bit set is DER-encoded with a leading 0x00.
        # R = 0x80 followed by 31 zero bytes → needs sign-extension byte in DER.
        r_value = bytes([0x80]) + bytes(31)
        r_der = bytes([0x00]) + r_value  # leading 0x00 so high bit is clear in DER
        s_der = bytes([0x01])
        content = bytes([0x02, len(r_der)]) + r_der + bytes([0x02, len(s_der)]) + s_der
        der = bytes([0x30, len(content)]) + content
        raw = certs.der_ecdsa_to_jose(der, size=32)
        self.assertEqual(len(raw), 64)
        self.assertEqual(raw[:32], r_value)
        self.assertEqual(int.from_bytes(raw[32:], "big"), 1)


class JwtTests(unittest.TestCase):
    def test_generate_token_claims_without_openssl(self):
        pem = "-----BEGIN PRIVATE KEY-----\nTEST\n-----END PRIVATE KEY-----"
        token = certs.generate_token(
            key_id="KEY1234567",
            issuer_id="ISSUER-UUID",
            private_key_pem=pem,
            now=1_700_000_000,
            sign_fn=_fake_sign,
        )
        header_b64, payload_b64, sig_b64 = token.split(".")
        header = json.loads(
            base64.urlsafe_b64decode(header_b64 + "=" * (-len(header_b64) % 4))
        )
        claims = json.loads(
            base64.urlsafe_b64decode(payload_b64 + "=" * (-len(payload_b64) % 4))
        )
        self.assertEqual(header["alg"], "ES256")
        self.assertEqual(header["kid"], "KEY1234567")
        self.assertEqual(claims["iss"], "ISSUER-UUID")
        self.assertEqual(claims["aud"], "appstoreconnect-v1")
        self.assertEqual(claims["iat"], 1_700_000_000)
        self.assertEqual(claims["exp"], 1_700_000_000 + 15 * 60)
        self.assertTrue(sig_b64)


class PemNormalizeTests(unittest.TestCase):
    def test_normalize_raw_and_escaped(self):
        pem = "-----BEGIN PRIVATE KEY-----\nABC\n-----END PRIVATE KEY-----"
        self.assertIn("BEGIN PRIVATE KEY", certs.normalize_private_key(pem))
        escaped = pem.replace("\n", "\\n")
        self.assertNotIn("\\n", certs.normalize_private_key(escaped))

    def test_normalize_base64(self):
        pem = "-----BEGIN PRIVATE KEY-----\nABC\n-----END PRIVATE KEY-----"
        encoded = base64.b64encode(pem.encode("utf-8")).decode("ascii")
        self.assertEqual(certs.normalize_private_key(encoded).strip(), pem.strip())


class SelectExcessTests(unittest.TestCase):
    def test_keeps_oldest_one_per_type_revokes_newer(self):
        parsed = [
            certs.parse_certificate(
                _cert("old-dev", "IOS_DEVELOPMENT", name="MacBook", expiration="2099-01-01T00:00:00Z")
            ),
            certs.parse_certificate(
                _cert("new-dev-1", "IOS_DEVELOPMENT", name="CI-1", expiration="2099-06-01T00:00:00Z")
            ),
            certs.parse_certificate(
                _cert("new-dev-2", "IOS_DEVELOPMENT", name="CI-2", expiration="2099-12-01T00:00:00Z")
            ),
            certs.parse_certificate(
                _cert("only-dist", "IOS_DISTRIBUTION", name="Dist", expiration="2099-03-01T00:00:00Z")
            ),
        ]
        revoke, keep = certs.select_excess_to_revoke(parsed, keep_per_type=1)
        self.assertEqual({c.id for c in keep}, {"old-dev", "only-dist"})
        self.assertEqual({c.id for c in revoke}, {"new-dev-1", "new-dev-2"})

    def test_ignores_unrelated_certificate_types(self):
        parsed = [
            certs.parse_certificate(
                _cert("apns", "APPLE_PUSH_SERVICES", name="Push", expiration="2099-01-01T00:00:00Z")
            ),
            certs.parse_certificate(
                _cert("pass", "PASS_TYPE_ID", name="Pass", expiration="2099-02-01T00:00:00Z")
            ),
            certs.parse_certificate(
                _cert("dev-a", "DEVELOPMENT", name="A", expiration="2099-01-01T00:00:00Z")
            ),
            certs.parse_certificate(
                _cert("dev-b", "DEVELOPMENT", name="B", expiration="2099-08-01T00:00:00Z")
            ),
        ]
        revoke, keep = certs.select_excess_to_revoke(parsed, keep_per_type=1)
        self.assertEqual([c.id for c in keep], ["dev-a"])
        self.assertEqual([c.id for c in revoke], ["dev-b"])
        # APNs / PassKit never appear in keep or revoke lists.
        all_ids = {c.id for c in keep} | {c.id for c in revoke}
        self.assertNotIn("apns", all_ids)
        self.assertNotIn("pass", all_ids)

    def test_single_cert_per_type_revokes_nothing(self):
        parsed = [
            certs.parse_certificate(
                _cert("d1", "DISTRIBUTION", expiration="2099-05-01T00:00:00Z")
            ),
            certs.parse_certificate(
                _cert("i1", "IOS_DEVELOPMENT", expiration="2099-05-01T00:00:00Z")
            ),
        ]
        revoke, keep = certs.select_excess_to_revoke(parsed, keep_per_type=1)
        self.assertEqual(revoke, [])
        self.assertEqual({c.id for c in keep}, {"d1", "i1"})


    def test_expired_or_undated_cert_does_not_displace_valid_oldest(self):
        parsed = [
            certs.parse_certificate(_cert(cert_id, "IOS_DEVELOPMENT", expiration=expiration))
            for cert_id, expiration in [
                ("expired", "2020-01-01T00:00:00.000+00:00"),
                ("undated", ""),
                ("mac", "2099-01-01T00:00:00.000+00:00"),
                ("ci", "2099-06-01T00:00:00.000+00:00"),
            ]
        ]
        revoke, keep = certs.select_excess_to_revoke(parsed)
        self.assertEqual([c.id for c in revoke], ["ci"])
        self.assertEqual({c.id for c in keep}, {"expired", "undated", "mac"})

    def test_mac_only_types_are_not_managed(self):
        parsed = [
            certs.parse_certificate(
                _cert(f"{cert_type}-{i}", cert_type, expiration=f"2099-0{i}-01T00:00:00Z")
            )
            for cert_type in ("MAC_APP_DEVELOPMENT", "MAC_APP_DISTRIBUTION")
            for i in (1, 2)
        ]
        self.assertEqual(certs.select_excess_to_revoke(parsed), ([], []))


class FakeClientTests(unittest.TestCase):
    def setUp(self):
        self.calls: list[tuple[str, str]] = []
        self.pages: list[dict] = []
        self.delete_results: dict[str, tuple[int, object]] = {}

    def _client(self) -> certs.ASCClient:
        def request_fn(method, url, headers):
            parsed = urlparse(url)
            path = parsed.path
            self.calls.append((method, path if not parsed.query else f"{path}?{parsed.query}"))
            if method == "GET" and path.startswith("/v1/certificates"):
                if self.pages:
                    return 200, self.pages.pop(0)
                return 200, {"data": [], "links": {}}
            if method == "DELETE" and path.startswith("/v1/certificates/"):
                cert_id = path.rsplit("/", 1)[-1]
                if cert_id in self.delete_results:
                    return self.delete_results[cert_id]
                return 204, None
            self.fail(f"Unexpected {method} {url}")

        return certs.ASCClient(token="test-token", request_fn=request_fn)

    def test_list_certificates_paginates_via_links_next(self):
        self.pages = [
            {
                "data": [
                    _cert("c1", "IOS_DEVELOPMENT", expiration="2099-01-01T00:00:00Z"),
                ],
                "links": {
                    "next": "https://api.appstoreconnect.apple.com/v1/certificates?cursor=abc&limit=200"
                },
            },
            {
                "data": [
                    _cert("c2", "IOS_DISTRIBUTION", expiration="2099-02-01T00:00:00Z"),
                    _cert("push", "APPLE_PUSH_SERVICES", expiration="2099-03-01T00:00:00Z"),
                ],
                "links": {},
            },
        ]
        client = self._client()
        listed = certs.list_certificates(client)
        self.assertEqual([c.id for c in listed], ["c1", "c2", "push"])
        self.assertEqual(len(self.calls), 2)
        self.assertTrue(self.calls[0][1].startswith("/v1/certificates"))
        self.assertIn("cursor=abc", self.calls[1][1])

    def test_preflight_revokes_excess_and_writes_snapshot(self):
        self.pages = [
            {
                "data": [
                    _cert(
                        "keep-mac",
                        "IOS_DEVELOPMENT",
                        name="MacBook Pro",
                        expiration="2099-01-15T00:00:00Z",
                    ),
                    _cert(
                        "ci-new",
                        "IOS_DEVELOPMENT",
                        name="CI Runner",
                        expiration="2099-11-01T00:00:00Z",
                    ),
                    _cert(
                        "apns",
                        "APPLE_PUSH_SERVICES",
                        name="Push",
                        expiration="2099-04-01T00:00:00Z",
                    ),
                ],
                "links": {},
            }
        ]
        client = self._client()
        with tempfile.TemporaryDirectory() as tmp:
            snapshot = Path(tmp) / "pre_existing_cert_ids.json"
            code = certs.run_preflight(client, snapshot)
            self.assertEqual(code, 0)
            data = json.loads(snapshot.read_text(encoding="utf-8"))
            ids = set(data["certificate_ids"])
            # Excess CI cert revoked; MacBook + APNs remain in snapshot.
            self.assertIn("keep-mac", ids)
            self.assertIn("apns", ids)
            self.assertNotIn("ci-new", ids)
        delete_calls = [c for c in self.calls if c[0] == "DELETE"]
        self.assertEqual(delete_calls, [("DELETE", "/v1/certificates/ci-new")])

    def test_cleanup_revokes_only_newly_minted_managed_ids(self):
        preexisting = {"keep-mac", "apns", "dist-old"}
        self.pages = [
            {
                "data": [
                    _cert("keep-mac", "IOS_DEVELOPMENT", expiration="2099-01-15T00:00:00Z"),
                    _cert("apns", "APPLE_PUSH_SERVICES", expiration="2099-04-01T00:00:00Z"),
                    _cert("dist-old", "IOS_DISTRIBUTION", expiration="2099-02-01T00:00:00Z"),
                    _cert("ephemeral-dev", "IOS_DEVELOPMENT", expiration="2100-01-01T00:00:00Z"),
                    _cert("ephemeral-dist", "IOS_DISTRIBUTION", expiration="2100-01-01T00:00:00Z"),
                    # New but unrelated type must never be revoked.
                    _cert("new-push", "APPLE_PUSH_SERVICES", expiration="2100-01-01T00:00:00Z"),
                ],
                "links": {},
            }
        ]
        client = self._client()
        with tempfile.TemporaryDirectory() as tmp:
            snapshot = Path(tmp) / "snap.json"
            certs.write_snapshot(snapshot, sorted(preexisting))
            code = certs.run_cleanup(client, snapshot)
            self.assertEqual(code, 0)

        deleted = sorted(c[1] for c in self.calls if c[0] == "DELETE")
        self.assertEqual(
            deleted,
            [
                "/v1/certificates/ephemeral-dev",
                "/v1/certificates/ephemeral-dist",
            ],
        )
        # Unrelated new push cert and pre-existing IDs were not deleted.
        self.assertNotIn("/v1/certificates/new-push", deleted)
        self.assertNotIn("/v1/certificates/keep-mac", deleted)
        self.assertNotIn("/v1/certificates/apns", deleted)

    def test_cleanup_handles_404_and_never_fails_on_api_error(self):
        self.pages = [
            {
                "data": [
                    _cert("ephemeral", "DEVELOPMENT", expiration="2100-01-01T00:00:00Z"),
                ],
                "links": {},
            }
        ]
        self.delete_results["ephemeral"] = (404, {"errors": [{"status": "404"}]})
        client = self._client()
        with tempfile.TemporaryDirectory() as tmp:
            snapshot = Path(tmp) / "snap.json"
            certs.write_snapshot(snapshot, [])
            self.assertEqual(certs.run_cleanup(client, snapshot), 0)

        # Listing failure should also return 0 with a warning.
        broken = certs.ASCClient(
            token="t",
            request_fn=lambda method, url, headers: (_ for _ in ()).throw(
                certs.ASCError("boom", status=500)
            ),
        )
        with tempfile.TemporaryDirectory() as tmp:
            snapshot = Path(tmp) / "snap.json"
            certs.write_snapshot(snapshot, [])
            self.assertEqual(certs.run_cleanup(broken, snapshot), 0)

    def test_cleanup_continues_after_network_error_on_one_revoke(self):
        deleted = []

        def request_fn(method, url, headers):
            if method == "GET":
                return 200, {
                    "data": [
                        _cert("a", "DEVELOPMENT", expiration="2099-01-01T00:00:00Z"),
                        _cert("b", "DISTRIBUTION", expiration="2099-01-01T00:00:00Z"),
                    ]
                }
            deleted.append(url.rsplit("/", 1)[-1])
            if deleted[-1] == "a":
                raise urllib.error.URLError("timed out")
            return 204, None

        with tempfile.TemporaryDirectory() as tmp:
            snapshot = Path(tmp) / "snap.json"
            certs.write_snapshot(snapshot, [])
            client = certs.ASCClient(token="t", request_fn=request_fn)
            self.assertEqual(certs.run_cleanup(client, snapshot), 0)
        self.assertEqual(deleted, ["a", "b"])

    def test_cleanup_exits_zero_when_auth_setup_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            snapshot = Path(tmp) / "snap.json"
            certs.write_snapshot(snapshot, [])
            args = ["cleanup", "--snapshot", str(snapshot)]
            for error in (SystemExit("missing key"), RuntimeError("openssl failed")):
                with mock.patch.object(certs, "build_client_from_env", side_effect=error):
                    self.assertEqual(certs.main(args), 0)

    def test_revoke_already_gone_is_ok(self):
        self.delete_results["gone"] = (404, None)
        client = self._client()
        self.assertEqual(certs.revoke_certificate(client, "gone"), "already-gone")


class SnapshotIOTests(unittest.TestCase):
    def test_round_trip(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "ids.json"
            certs.write_snapshot(path, ["b", "a", "a"])
            self.assertEqual(certs.read_snapshot(path), {"a", "b"})


if __name__ == "__main__":
    unittest.main()
