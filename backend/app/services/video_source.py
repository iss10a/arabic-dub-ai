import ipaddress
import socket
from urllib.parse import urlparse


def validate_direct_mp4_url(url: str) -> None:
    parsed = urlparse(url)
    if parsed.scheme != "https" or not parsed.hostname:
        raise ValueError("Video URL must use HTTPS.")
    if not parsed.path.lower().endswith(".mp4"):
        raise ValueError("Only direct MP4 links are supported. Upload this video instead.")
    try:
        addresses = {item[4][0] for item in socket.getaddrinfo(parsed.hostname, 443, type=socket.SOCK_STREAM)}
    except OSError as exc:
        raise ValueError("The video host could not be resolved.") from exc
    if not addresses or any(not ipaddress.ip_address(address).is_global for address in addresses):
        raise ValueError("This video host is not publicly reachable.")
