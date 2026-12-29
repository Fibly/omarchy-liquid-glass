import base64
import re
import sys
from http.client import HTTPException
from urllib.request import HTTPRedirectHandler, ProxyHandler, Request, build_opener


MAX_BYTES = 512 * 1024
SPOTIFY_COVER = re.compile(r"https://i\.scdn\.co/image/[0-9a-f]{40}")


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, message, headers, new_url):
        return None


def fetch_cover(url):
    if not SPOTIFY_COVER.fullmatch(url):
        return ""

    opener = build_opener(ProxyHandler({}), NoRedirect())
    request = Request(url, headers={"Accept": "image/jpeg, image/png"})
    try:
        with opener.open(request, timeout=3) as response:
            image_type = response.headers.get_content_type()
            image = response.read(MAX_BYTES + 1)
    except (OSError, HTTPException):
        return ""

    signatures = {"image/jpeg": b"\xff\xd8\xff", "image/png": b"\x89PNG\r\n\x1a\n"}
    signature = signatures.get(image_type)
    if signature is None or not image.startswith(signature) or len(image) > MAX_BYTES:
        return ""
    return f"data:{image_type};base64,{base64.b64encode(image).decode('ascii')}"


if __name__ == "__main__" and len(sys.argv) == 2:
    sys.stdout.write(fetch_cover(sys.argv[1]))
