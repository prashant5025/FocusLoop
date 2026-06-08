"""Tests for server-side StoreKit JWS verification, using a synthetic ES256 cert chain
(stand-in for Apple's root → intermediate → leaf)."""
import base64
import datetime
import json
from types import SimpleNamespace

from cryptography import x509
from cryptography.x509.oid import NameOID
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature

from app.services import entitlements

MONTHLY = "com.prashantsingh.focusloop.plus.monthly"


def _key():
    return ec.generate_private_key(ec.SECP256R1())


def _name(cn):
    return x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, cn)])


def _cert(subject_cn, issuer_name, issuer_key, subject_key, ca, valid_days=365, started_days=1):
    now = datetime.datetime.now(datetime.timezone.utc)
    builder = (
        x509.CertificateBuilder()
        .subject_name(_name(subject_cn))
        .issuer_name(issuer_name)
        .public_key(subject_key.public_key())
        .serial_number(x509.random_serial_number())
        .not_valid_before(now - datetime.timedelta(days=started_days))
        .not_valid_after(now + datetime.timedelta(days=valid_days))
    )
    if ca:
        builder = builder.add_extension(x509.BasicConstraints(ca=True, path_length=None), True)
    return builder.sign(issuer_key, hashes.SHA256())


def build_chain():
    root_key = _key()
    root = _cert("Test Apple Root", _name("Test Apple Root"), root_key, root_key, ca=True)
    int_key = _key()
    inter = _cert("Test Intermediate", _name("Test Apple Root"), root_key, int_key, ca=True)
    leaf_key = _key()
    leaf = _cert("Test Leaf", _name("Test Intermediate"), int_key, leaf_key, ca=False)
    return root, leaf_key, [leaf, inter, root]


def _b64u(b: bytes) -> str:
    return base64.urlsafe_b64encode(b).rstrip(b"=").decode()


def make_jws(payload: dict, leaf_key, certs) -> str:
    x5c = [base64.b64encode(c.public_bytes(serialization.Encoding.DER)).decode() for c in certs]
    header = {"alg": "ES256", "x5c": x5c}
    h = _b64u(json.dumps(header).encode())
    p = _b64u(json.dumps(payload).encode())
    der = leaf_key.sign(f"{h}.{p}".encode(), ec.ECDSA(hashes.SHA256()))
    r, s = decode_dss_signature(der)
    raw = r.to_bytes(32, "big") + s.to_bytes(32, "big")
    return f"{h}.{p}.{_b64u(raw)}"


def _future_ms(days=30):
    return (datetime.datetime.now(datetime.timezone.utc).timestamp() + days * 86400) * 1000


def _past_ms(days=1):
    return (datetime.datetime.now(datetime.timezone.utc).timestamp() - days * 86400) * 1000


def root_pem(root):
    return root.public_bytes(serialization.Encoding.PEM)


# ---- crypto verification --------------------------------------------------------------
def test_valid_transaction_is_premium():
    root, leaf_key, certs = build_chain()
    jws = make_jws({"productId": MONTHLY, "expiresDate": _future_ms()}, leaf_key, certs)
    res = entitlements.verify_signed_transaction(jws, root_pem(root))
    assert res.verified is True
    assert res.is_premium is True
    assert res.product_id == MONTHLY


def test_expired_subscription_not_premium():
    root, leaf_key, certs = build_chain()
    jws = make_jws({"productId": MONTHLY, "expiresDate": _past_ms()}, leaf_key, certs)
    res = entitlements.verify_signed_transaction(jws, root_pem(root))
    assert res.verified is True
    assert res.is_premium is False


def test_revoked_not_premium():
    root, leaf_key, certs = build_chain()
    jws = make_jws(
        {"productId": MONTHLY, "expiresDate": _future_ms(), "revocationDate": _past_ms()},
        leaf_key, certs,
    )
    res = entitlements.verify_signed_transaction(jws, root_pem(root))
    assert res.is_premium is False


def test_unknown_product_not_premium():
    root, leaf_key, certs = build_chain()
    jws = make_jws({"productId": "com.someone.else", "expiresDate": _future_ms()}, leaf_key, certs)
    res = entitlements.verify_signed_transaction(jws, root_pem(root))
    assert res.verified is True
    assert res.is_premium is False


def test_tampered_payload_rejected():
    root, leaf_key, certs = build_chain()
    jws = make_jws({"productId": MONTHLY, "expiresDate": _future_ms()}, leaf_key, certs)
    h, p, s = jws.split(".")
    forged = json.dumps({"productId": MONTHLY, "expiresDate": _future_ms() * 2}).encode()
    tampered = f"{h}.{_b64u(forged)}.{s}"
    res = entitlements.verify_signed_transaction(tampered, root_pem(root))
    assert res.verified is False


def test_untrusted_root_rejected():
    root, leaf_key, certs = build_chain()
    other_root, _, _ = build_chain()
    jws = make_jws({"productId": MONTHLY, "expiresDate": _future_ms()}, leaf_key, certs)
    res = entitlements.verify_signed_transaction(jws, root_pem(other_root))
    assert res.verified is False
    assert "root" in res.reason


def test_no_root_pinning_still_verifies_signature():
    # Dev mode (no trusted root): chain + signature still verified.
    root, leaf_key, certs = build_chain()
    jws = make_jws({"productId": MONTHLY, "expiresDate": _future_ms()}, leaf_key, certs)
    res = entitlements.verify_signed_transaction(jws, None)
    assert res.verified is True and res.is_premium is True


# ---- resolve_premium policy -----------------------------------------------------------
def test_resolve_rejects_spoofed_flag_in_strict_mode(monkeypatch):
    monkeypatch.setattr(entitlements, "get_settings",
                        lambda: SimpleNamespace(allow_unverified_premium=False, apple_root_ca_path=None))
    # No signed transaction, but client claims premium → denied in strict mode.
    assert entitlements.resolve_premium(None, True) is False


def test_resolve_accepts_verified_jws_in_strict_mode(monkeypatch):
    root, leaf_key, certs = build_chain()
    monkeypatch.setattr(entitlements, "_trusted_root", lambda: root_pem(root))
    monkeypatch.setattr(entitlements, "get_settings",
                        lambda: SimpleNamespace(allow_unverified_premium=False, apple_root_ca_path="x"))
    jws = make_jws({"productId": MONTHLY, "expiresDate": _future_ms()}, leaf_key, certs)
    assert entitlements.resolve_premium(jws, False) is True


def test_resolve_allows_flag_in_dev_mode(monkeypatch):
    monkeypatch.setattr(entitlements, "get_settings",
                        lambda: SimpleNamespace(allow_unverified_premium=True, apple_root_ca_path=None))
    assert entitlements.resolve_premium(None, True) is True
