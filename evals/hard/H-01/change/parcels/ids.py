def parse_id(text):
    """Return the number in an id such as "P-12", or None when it is not one."""
    if not text.startswith("P-") or not text[2:].isdigit():
        return None
    return int(text[2:])
