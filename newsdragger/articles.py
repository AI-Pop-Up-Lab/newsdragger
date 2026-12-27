"""Extract the main text of a publisher page."""

from trafilatura import extract


def article_text(session, url):
    response = session.get(url, timeout=30)
    response.raise_for_status()
    text = extract(response.content, url=response.url, include_comments=False)
    if not text or not text.strip():
        raise ValueError("No article text extracted")
    return text.strip()
