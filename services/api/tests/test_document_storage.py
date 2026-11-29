"""Tests for disabled-by-default durable document storage configuration."""

import pytest

from app.core.config import Settings
from app.services.document_storage import build_redacted_document_store


def make_settings(
    *,
    document_storage_backend: str,
    document_storage_s3_bucket: str | None = None,
) -> Settings:
    """Create isolated settings without loading the real local environment."""
    return Settings(
        database_url="postgresql+psycopg://example",
        redis_url="redis://example",
        document_storage_backend=document_storage_backend,
        document_storage_s3_bucket=document_storage_s3_bucket,
    )


def test_build_redacted_document_store_returns_none_when_disabled() -> None:
    store = build_redacted_document_store(
        make_settings(document_storage_backend="disabled"),
    )

    assert store is None


def test_build_redacted_document_store_requires_bucket_when_s3_is_enabled() -> None:
    with pytest.raises(ValueError, match="DOCUMENT_STORAGE_S3_BUCKET"):
        build_redacted_document_store(
            make_settings(document_storage_backend="s3"),
        )


def test_build_redacted_document_store_uses_configured_s3_bucket(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    captured: dict[str, object] = {}
    expected_store = object()

    def build_store(*, bucket_name: str, settings: Settings) -> object:
        captured["bucket_name"] = bucket_name
        captured["settings"] = settings
        return expected_store

    monkeypatch.setattr(
        "app.services.document_storage.S3RedactedDocumentStore",
        build_store,
    )
    settings = make_settings(
        document_storage_backend="s3",
        document_storage_s3_bucket="secure-cloudops-staging-documents-test",
    )

    store = build_redacted_document_store(settings)

    assert store is expected_store
    assert captured == {
        "bucket_name": "secure-cloudops-staging-documents-test",
        "settings": settings,
    }
