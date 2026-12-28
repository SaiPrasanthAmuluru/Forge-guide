import logging

log = logging.getLogger(__name__)


def with_retry(call, wait, attempts=3):
    """Run call, trying again after a growing pause when the server cannot be reached."""
    for attempt in range(attempts):
        try:
            return call()
        except OSError as error:
            log.info("attempt %d failed: %s", attempt + 1, error)
            if attempt < attempts - 1:
                wait(2 ** attempt)
