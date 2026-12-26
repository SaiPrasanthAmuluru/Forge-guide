def parse_id(text):
    """Return the number in an id such as "P-12"."""
    if not text.startswith("P-") or not text[2:].isdigit():
        raise ValueError("bad id: " + text)
    return int(text[2:])
