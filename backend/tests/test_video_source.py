import pytest
from app.services.video_source import validate_direct_mp4_url


def test_rejects_social_url():
    with pytest.raises(ValueError, match="direct MP4"):
        validate_direct_mp4_url("https://www.youtube.com/watch?v=abc")


def test_requires_https():
    with pytest.raises(ValueError, match="HTTPS"):
        validate_direct_mp4_url("http://example.com/video.mp4")


def test_rejects_private_host():
    with pytest.raises(ValueError, match="publicly reachable"):
        validate_direct_mp4_url("https://127.0.0.1/video.mp4")
