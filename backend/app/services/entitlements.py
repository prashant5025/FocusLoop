"""Server-side verification of StoreKit 2 signed transactions (JWS).

The client sends the `jwsRepresentation` of its current entitlement. We verify, on the server:
  1. the x5c certificate chain (each cert signed by the next; validity dates),
  2. that the chain roots in a trusted Apple root CA (configurable; enforced in prod),
  3. the JWS ES256 signature over the header+payload using the leaf certificate,
  4. the decoded payload (product id, expiry, revocation).

This replaces trusting a client-sent `is_premium` boolean, which is spoofable.

In production set `APPLE_ROOT_CA_PATH` to AppleRootCA-G3 (PEM) and `ALLOW_UNVERIFIED_PREMIUM=0`.
Apple's own `app-store-server-library` is a fuller alternative; this is a self-contained verifier.
"""
from __future__ import annotations

import base64
import json
import time
from dataclasses import dataclass
from datetime import datetime, timezone

from cryptography import x509
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.asymmetric.utils import encode_dss_signature
from cryptography.hazmat.primitives.serialization import Encoding
from cryptography.hazmat.primitives import hashes

from ..config import get_settings

PREMIUM_PRODUCT_IDS = {
    "com.prashantsingh.focusloop.plus.monthly",
    "com.prashantsingh.focusloop.plus.annual",
}


@dataclass
class EntitlementResult:
    verified: bool = False
    is_premium: bool = False
    product_id: str | None = None
    reason: str = ""


def _b64url(data: str) -> bytes:
    return base64.urlsafe_b64decode(data + "=" * (-len(data) % 4))


def verify_signed_transaction(jws: str, trusted_root_pem: bytes | None) -> EntitlementResult:
    """Verify a StoreKit signed transaction JWS. Never raises — failures return verified=False."""
    try:
        header_b64, payload_b64, sig_b64 = jws.split(".")
        header = json.loads(_b64url(header_b64))
        x5c = header.get("x5c") or []
        if not x5c:
            return EntitlementResult(reason="missing x5c")

        certs = [x509.load_der_x509_certificate(base64.b64decode(c)) for c in x5c]
        leaf = certs[0]
        now = datetime.now(timezone.utc)

        # 1. validity windows
        for cert in certs:
            if not (cert.not_valid_before_utc <= now <= cert.not_valid_after_utc):
                return EntitlementResult(reason="certificate expired or not yet valid")

        # 2. each cert is signed by the next (chain integrity)
        for i in range(len(certs) - 1):
            issuer = certs[i + 1]
            issuer.public_key().verify(
                certs[i].signature,
                certs[i].tbs_certificate_bytes,
                ec.ECDSA(certs[i].signature_hash_algorithm),
            )

        # 3. root trust (enforced when a trusted root is configured)
        if trusted_root_pem:
            trusted = x509.load_pem_x509_certificate(trusted_root_pem)
            if certs[-1].public_bytes(Encoding.DER) != trusted.public_bytes(Encoding.DER):
                return EntitlementResult(reason="untrusted root certificate")

        # 4. JWS ES256 signature over "header.payload" (raw r||s -> DER for cryptography)
        signing_input = f"{header_b64}.{payload_b64}".encode()
        raw = _b64url(sig_b64)
        if len(raw) != 64:
            return EntitlementResult(reason="bad signature length")
        der_sig = encode_dss_signature(
            int.from_bytes(raw[:32], "big"), int.from_bytes(raw[32:], "big")
        )
        leaf.public_key().verify(der_sig, signing_input, ec.ECDSA(hashes.SHA256()))

        payload = json.loads(_b64url(payload_b64))
        product_id = payload.get("productId")
        expires_ms = payload.get("expiresDate")
        revoked = payload.get("revocationDate")
        now_ms = time.time() * 1000

        premium = (
            product_id in PREMIUM_PRODUCT_IDS
            and revoked is None
            and (expires_ms is None or float(expires_ms) > now_ms)
        )
        return EntitlementResult(
            verified=True, is_premium=premium, product_id=product_id, reason="ok"
        )
    except Exception as exc:  # noqa: BLE001 — verification must fail safe
        return EntitlementResult(reason=f"verification error: {type(exc).__name__}")


def _trusted_root() -> bytes | None:
    path = get_settings().apple_root_ca_path
    if not path:
        return None
    try:
        with open(path, "rb") as f:
            return f.read()
    except OSError:
        return None


def resolve_premium(entitlement_jws: str | None, fallback_is_premium: bool) -> bool:
    """Decide premium for a request. Prefers the verified JWS; the client boolean is only honored
    when ALLOW_UNVERIFIED_PREMIUM is on (dev/local StoreKit testing)."""
    settings = get_settings()
    if entitlement_jws:
        result = verify_signed_transaction(entitlement_jws, _trusted_root())
        if result.verified:
            return result.is_premium
        # Verification failed: only trust the client flag in permissive (dev) mode.
        return fallback_is_premium if settings.allow_unverified_premium else False
    # No signed transaction supplied.
    return fallback_is_premium if settings.allow_unverified_premium else False
