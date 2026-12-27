"""Extract the main text of a publisher page."""

from trafilatura import extract


def article_text(session, url):
    # Raise HTTP errors before extraction so a 404 page cannot become news.
    response = session.get(url, timeout=30)
    response.raise_for_status()
    # Pass raw bytes for encoding detection and the final URL after redirects.
    # Exclude reader comments from the article body.
    text = extract(response.content, url=response.url, include_comments=False)
    # A successful request can still return a page with no usable body.
    # The orchestrator records this failure alongside the original URL.
    if not text or not text.strip():
        raise ValueError("No article text extracted")
    return text.strip()
